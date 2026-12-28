-- Farm and gold, from RouteLite 0.57.2 (same window, same bar, same counting): what a farming session brings in, with
-- the items valued at their Auctionator price (vendor price when Auctionator has none, or is not installed). Ideas taken
-- from KiwiFarm (MiCHaeL, GPLv3), written again in RouteLite: no code of KiwiFarm is used.
--   Session: time, mobs killed, items looted, coin looted, quest gold, item value by quality, total, gold per hour,
--            XP per hour and time to level, and the most valuable items looted.
--   Instances: how many you entered in the last hour (5 per hour) and in the last day (30 per day), and when a slot frees.
-- /gfc farm (the bar), /gfc farm full (the window), /gfc farm [start|pause|new|prices ah|vendor|report].
local _, GF = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local HOUR, DAY = 3600, 86400
local PER_HOUR, PER_DAY = 5, 30
local TOP = 8
local W = 200          -- the bar and the window that drops down under it share this width

local function Now() return (time or os.time)() end

-- 0.37.4: WoW Forever runs on the new client, where some event values are "secret": an addon may pass them on but not
-- read them (comparing or matching one is an error). Every value read here is checked first.
local function Readable(v)
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, v)
    if not ok or secret then return false end
  end
  if canaccessvalue then
    local ok, can = pcall(canaccessvalue, v)
    if not ok or not can then return false end
  end
  return true
end
GF.FarmReadable = Readable

-- ===== Saved data (per character) =====
local function DB()
  local db = GF.DB()
  local f = db.farm
  if type(f) ~= "table" then f = {}; db.farm = f end
  if type(f.s) ~= "table" then f.s = {} end
  if type(f.inst) ~= "table" then f.inst = {} end
  local s = f.s
  s.dur = s.dur or 0; s.cash = s.cash or 0; s.quest = s.quest or 0; s.items = s.items or 0
  s.count = s.count or 0; s.mobs = s.mobs or 0; s.xp = s.xp or 0
  if type(s.byQ) ~= "table" then s.byQ = {} end
  if type(s.loot) ~= "table" then s.loot = {} end
  if type(s.pending) ~= "table" then s.pending = {} end
  return f
end
GF.FarmDB = DB

-- ===== Money =====
function GF.FarmMoney(c)
  c = math.floor(tonumber(c) or 0)
  if c <= 0 then return "0c" end
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
  if s > 0 then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
  if k > 0 and g == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(k) end   -- copper only matters under 1 gold
  if #out == 0 then return ("|cffeda55f%dc|r"):format(k) end
  return table.concat(out, " ")
end
local Money = GF.FarmMoney

-- ===== Prices =====
-- Auctionator's price (Prices.lua), else the vendor's. Returns copper or nil.
function GF.FarmAuctionator() return GF.Auctionator() end
local function AuctionPrice(link, id, name) return GF.AuctionPrice(link, id, name) end

function GF.FarmPriceMode()
  local f = DB()
  return (f and f.price == "vendor") and "vendor" or "ah"
end

-- One item's value: price (copper, each), source ("ah" or "vendor"), quality, name, id.
-- nil while the game has not loaded the item yet. Grey items are always worth their vendor price.
function GF.FarmPrice(item)
  if not item then return nil end
  local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
  local name, link, q, _, _, _, _, _, _, _, sell = GetItemInfo(item)
  if not name then return nil end
  link = link or (type(item) == "string" and item:find("|H") and item) or nil
  local vendor = tonumber(sell) or 0
  q = tonumber(q) or 1
  if q > 0 and GF.FarmPriceMode() == "ah" then
    local ah = AuctionPrice(link, id, name)
    if ah then return ah, "ah", q, name, id end
  end
  return vendor, "vendor", q, name, id
end

-- ===== Chat patterns =====
local function Pattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end
local LOOT
local function LootPatterns()
  if LOOT then return LOOT end
  LOOT = {}
  for _, f in ipairs({
    { LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.", true },
    { LOOT_ITEM_PUSHED_SELF_MULTIPLE or "You receive item: %sx%d.", true },
    { LOOT_ITEM_SELF or "You receive loot: %s.", false },
    { LOOT_ITEM_PUSHED_SELF or "You receive item: %s.", false },
  }) do LOOT[#LOOT + 1] = Pattern(f[1]) end
  return LOOT
end

function GF.FarmParseLoot(msg)
  if not Readable(msg) or type(msg) ~= "string" then return nil end
  for _, p in ipairs(LootPatterns()) do
    local link, n = msg:match(p)
    if link then return link, tonumber(n) or 1 end
  end
  return nil
end

function GF.FarmParseMoney(msg)
  if not Readable(msg) or type(msg) ~= "string" then return 0 end
  local function amount(fmt, word)
    local p = (type(fmt) == "string" and fmt:gsub("%%d", "(%%d+)")) or ("(%d+) " .. word)
    return tonumber(msg:match(p)) or 0
  end
  return amount(GOLD_AMOUNT, "Gold") * 10000 + amount(SILVER_AMOUNT, "Silver") * 100 + amount(COPPER_AMOUNT, "Copper")
end

-- ===== The session =====
function GF.FarmRunning() local f = DB(); return f ~= nil and f.s.start ~= nil end

function GF.FarmElapsed()
  local f = DB()
  if not f then return 0 end
  return f.s.dur + (f.s.start and math.max(0, Now() - f.s.start) or 0)
end

local Refresh

function GF.FarmStart()
  local f = DB()
  if not f or f.s.start then return end
  f.s.start = Now()
  f.s.zone = f.s.zone or (GetRealZoneText and GetRealZoneText()) or nil
  f.s.lastXP = UnitXP and UnitXP("player") or 0
  f.s.lastMax = UnitXPMax and UnitXPMax("player") or 0
  Refresh()
end

function GF.FarmPause()
  local f = DB()
  if not f or not f.s.start then return end
  f.s.dur = f.s.dur + math.max(0, Now() - f.s.start)
  f.s.start = nil
  Refresh()
end

-- a new, empty session (the instance counts and the price setting stay)
function GF.FarmNew()
  local f = DB()
  if not f then return end
  if GF.HistSave then GF.HistSave(f.s, GF.FarmElapsed(), GF.FarmTotal()) end    -- the session goes into the history
  f.s = {}
  DB()
  -- a new session starts clean: the route and the Where to farm pins of the last one come off too
  if GF.RouteActive and GF.RouteActive() and GF.RouteStop then pcall(GF.RouteStop) end
  if GF.RoutePreview then pcall(GF.RoutePreview, nil) end
  if GF.WhereTarget and GF.WhereTarget() and GF.WhereClear then pcall(GF.WhereClear) end
  Refresh()
end

local function AddItem(s, link, n)
  local price, src, q, name, id = GF.FarmPrice(link)
  if not price then
    s.pending[#s.pending + 1] = { link, n }
    return false
  end
  local key = id or name
  local v = price * n
  local e = s.loot[key]
  if not e then e = { n = 0, v = 0 }; s.loot[key] = e end
  e.n = e.n + n; e.v = e.v + v; e.name = name; e.q = q; e.src = src; e.link = link
  s.items = s.items + v
  s.count = s.count + n
  s.byQ[q] = (s.byQ[q] or 0) + v
  if GF.HistNoteLoot then GF.HistNoteLoot(s, e, n, v) end
  return true
end

function GF.FarmLoot(link, n)
  local f = DB()
  if not (f and f.s.start and link) then return end
  AddItem(f.s, link, n or 1)
  Refresh()
end

-- ===== Loot from the loot window (0.57.1) =====
-- On Forever the "You receive loot" and coin chat lines can be secret, and a secret line cannot be read: the window
-- then counted nothing. Loot is now also read from the loot window (each slot you take) and coin from your money going
-- up while you loot. When the chat line can be read too, the same item or coin is counted once (matched within 3 s).
local function Tick() return (GetTime and GetTime()) or Now() end
local recent = {}
local SAME = 3

-- true when this loot is new; false when the other source already counted it
local function Fresh(kind, key, n, src)
  local now = Tick()
  for i = #recent, 1, -1 do
    local r = recent[i]
    if now - r.t > SAME then table.remove(recent, i)
    elseif r.kind == kind and r.key == key and r.n == n and r.src ~= src then
      table.remove(recent, i)
      return false
    end
  end
  recent[#recent + 1] = { kind = kind, key = key, n = n, src = src, t = now }
  return true
end

local function ItemKey(link)
  return tonumber(link) or tonumber(tostring(link):match("item:(%d+)")) or tostring(link)
end

function GF.FarmLootFrom(link, n, src)
  local f = DB()
  if not (f and f.s.start and link) then return end
  n = n or 1
  if Fresh("item", ItemKey(link), n, src) then GF.FarmLoot(link, n) end
end

function GF.FarmCoinFrom(c, src)
  local f = DB()
  c = math.floor(tonumber(c) or 0)
  if not (f and f.s.start and c > 0) then return end
  if Fresh("coin", "coin", c, src) then f.s.cash = f.s.cash + c; Refresh() end
end

local slots = {}          -- slot -> { link, n } while a loot window is open
local looting, closedAt, moneyBase = false, nil, nil

local function PlayerMoney()
  if not GetMoney then return nil end
  local ok, m = pcall(GetMoney)
  if ok and Readable(m) and type(m) == "number" then return m end
  return nil
end

-- what each slot holds, read when the window opens (autoloot takes the slots right after)
function GF.FarmLootReady()
  looting, closedAt = true, nil
  moneyBase = moneyBase or PlayerMoney()
  if not (GetNumLootItems and GetLootSlotLink) then return end
  local okN, n = pcall(GetNumLootItems)
  if not (okN and Readable(n) and type(n) == "number") then return end
  for slot = 1, n do
    local okL, link = pcall(GetLootSlotLink, slot)
    if okL and Readable(link) and type(link) == "string" and link:find("item:") then
      local qty = 1
      if GetLootSlotInfo then
        local okI, _, _, q = pcall(GetLootSlotInfo, slot)
        if okI and Readable(q) and tonumber(q) and tonumber(q) > 0 then qty = tonumber(q) end
      end
      slots[slot] = { link, qty }
    end
  end
end

-- you took a slot: its item counts
function GF.FarmLootSlotCleared(slot)
  if not Readable(slot) then return end
  local e = slots[slot]
  slots[slot] = nil
  if e then GF.FarmLootFrom(e[1], e[2], "window") end
end

function GF.FarmLootClosed()
  looting, closedAt = false, Tick()
  slots = {}
end

-- money that came in while looting (or just after the window closed) is looted coin
function GF.FarmMoneyChanged()
  local m = PlayerMoney()
  if not m then return end
  local base = moneyBase
  moneyBase = m
  if not base then return end
  if not (looting or (closedAt and Tick() - closedAt <= SAME)) then return end
  if m > base then GF.FarmCoinFrom(m - base, "window") end
end

-- items the game had not loaded yet when they were looted
function GF.FarmRetryPending()
  local f = DB()
  if not f or #f.s.pending == 0 then return end
  local list = f.s.pending
  f.s.pending = {}
  for _, p in ipairs(list) do AddItem(f.s, p[1], p[2]) end
end

-- the price setting changed, or Auctionator learned new prices: every looted item is valued again
function GF.FarmRevalue()
  local f = DB()
  if not f then return end
  local s = f.s
  s.items, s.byQ = 0, {}
  for _, e in pairs(s.loot) do
    local price, src, q = GF.FarmPrice(e.link or e.name)
    if price then e.v = price * e.n; e.src = src; e.q = q or e.q end
    s.items = s.items + e.v
    s.byQ[e.q or 1] = (s.byQ[e.q or 1] or 0) + e.v
  end
end

function GF.FarmSetPrices(mode)
  local f = DB()
  if not f then return end
  f.price = (mode == "vendor") and "vendor" or nil
  GF.FarmRevalue()
  Refresh()
end

function GF.FarmTotal()
  local f = DB()
  if not f then return 0 end
  return f.s.cash + f.s.quest + f.s.items
end

function GF.FarmPerHour(v)
  local t = GF.FarmElapsed()
  if t < 60 then return 0 end
  return math.floor(v * HOUR / t)
end

local function Better(a, b) if a.v ~= b.v then return a.v > b.v end return (a.name or "") < (b.name or "") end
-- the items worth the most, best first: { {name, n, v, q, src}, ... }
function GF.FarmTop(n)
  local f = DB()
  local out = {}
  if not f then return out end
  n = n or TOP
  if n <= 0 then return out end
  -- 1.10.5: the best few are picked in one pass (the window asks every second): no list of all the loot, no sort
  for _, e in pairs(f.s.loot) do
    local k = #out
    if k < n or Better(e, out[k]) then
      if k >= n then out[k] = nil; k = k - 1 end
      local i = k + 1
      while i > 1 and Better(e, out[i - 1]) do out[i] = out[i - 1]; i = i - 1 end
      out[i] = e
    end
  end
  return out
end

-- XP gained while the session runs (a level up is followed across)
local function TrackXP()
  local f = DB()
  if not (f and f.s.start and UnitXP) then return end
  local s = f.s
  local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 0
  local last = s.lastXP or cur
  if cur >= last then s.xp = s.xp + (cur - last)
  else s.xp = s.xp + math.max(0, (s.lastMax or max) - last) + cur end
  s.lastXP, s.lastMax = cur, max
end
GF.FarmTrackXP = TrackXP

-- ===== Instances: 5 per hour, 30 per day =====
-- An instance counts once, when you enter it; you enter a new one after a reset (or after an hour).
function GF.FarmEnterInstance(zone)
  local f = DB()
  if not (f and zone and zone ~= "") then return end
  local now = Now()
  for i = #f.inst, 1, -1 do
    local e = f.inst[i]
    if e.zone == zone and not e.reset and now - e.t < HOUR then return end    -- the same instance, still yours
  end
  f.inst[#f.inst + 1] = { t = now, zone = zone }
  Refresh()
end

function GF.FarmReset(zone)
  local f = DB()
  if not f then return end
  for _, e in ipairs(f.inst) do
    if (zone == nil or e.zone == zone) then e.reset = true end
  end
  Refresh()
end

-- in the last hour, in the last day, and the seconds until a slot of the hour frees (nil when none is used)
function GF.FarmInstances()
  local f = DB()
  if not f then return 0, 0, nil end
  local now = Now()
  local hour, day, oldest, old = 0, 0, nil, false
  for _, e in ipairs(f.inst) do
    local age = now - e.t
    if age < DAY then
      day = day + 1
      if age < HOUR then
        hour = hour + 1
        if not oldest or e.t < oldest then oldest = e.t end
      end
    else old = true end
  end
  -- 1.10.5: the list is copied without the old ones only when one is more than a day old (this runs every second)
  if old then
    local keep = {}
    for _, e in ipairs(f.inst) do if now - e.t < DAY then keep[#keep + 1] = e end end
    f.inst = keep
  end
  return hour, day, oldest and (oldest + HOUR - now) or nil
end

-- long names are cut so they never spill out of their column
local function Short(t, n)
  t = tostring(t or "")
  if #t <= n then return t end
  return t:sub(1, n - 3) .. "..."
end
GF.FarmShort = Short

local function Clock(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%02d:%02d"):format(m, s)
end
GF.FarmClock = Clock

-- ===== The window =====
local frame
local QUALITY = {
  [0] = { "Poor", "9d9d9d" }, [1] = { "Common", "ffffff" }, [2] = { "Uncommon", "1eff00" },
  [3] = { "Rare", "0070dd" }, [4] = { "Epic", "a335ee" },
}
-- the rows the window shows (the others, kills, quest gold, value by quality, XP, stay in /gfc farm report and the
-- bar's tooltip): the session, then what it brought in, then the instance tracker
local ROWS = { "session", "zone", "count", "cash", "items", "total", "gph", "inst" }
local GAP_AFTER = { zone = true, gph = true }
-- the drop-down is narrow: one-word labels (the report and the tooltips keep the long ones)
local SHORT = { session = "Time", zone = "Zone", count = "Looted", cash = "Coin", items = "Items", total = "Total",
  gph = "Per hour", inst = "Dungeons" }
local WIN_TOP = 1          -- the window shows the single best item looted
local LABELS = {
  session = "Session", zone = "Zone", mobs = "Mobs killed", count = "Items looted", cash = "Coin looted",
  quest = "Quest gold", items = "Items worth", total = "Total", gph = "Gold per hour", xph = "XP per hour",
  hour = "Instances this hour", day = "Instances today",
}
for q, d in pairs(QUALITY) do LABELS["q" .. q] = ("   |cff%s%s|r"):format(d[2], d[1]) end

-- the lines as text, for the window and for /gfc farm report: { {key, label, value}, ... }
function GF.FarmLines()
  local f = DB()
  local out = {}
  if not f then return out end
  local s = f.s
  local t = GF.FarmElapsed()
  local function add(k, v) out[#out + 1] = { k, LABELS[k], v } end
  local state = s.start and "|cff40ff40" or (t > 0 and "|cffff9933" or "|cff9d9d9d")
  add("session", state .. Clock(t) .. (s.start and "" or (t > 0 and " (paused)" or " (not started)")) .. "|r")
  add("zone", Short(s.zone or ((GetRealZoneText and GetRealZoneText()) or "-"), 24))
  add("mobs", tostring(s.mobs))
  add("count", tostring(s.count))
  add("cash", Money(s.cash))
  add("quest", Money(s.quest))
  add("items", Money(s.items))
  for q = 0, 4 do add("q" .. q, Money(s.byQ[q] or 0)) end
  local total = GF.FarmTotal()
  add("total", Money(total))
  add("gph", Money(GF.FarmPerHour(total)))
  local xph = GF.FarmPerHour(s.xp)
  local xp = "-"
  if xph > 0 and UnitXPMax then
    local left = math.max(0, (UnitXPMax("player") or 0) - (UnitXP("player") or 0))
    xp = ("%.1fk (lvl %s)"):format(xph / 1000, Clock(left / xph * HOUR))
  end
  add("xph", xp)
  local hour, day, free = GF.FarmInstances()
  local hc = hour >= PER_HOUR and "|cffff5050" or (hour >= PER_HOUR - 1 and "|cffff9933" or "|cff40ff40")
  add("hour", ("%s%d of %d|r%s"):format(hc, hour, PER_HOUR, free and (" |cff9d9d9d(" .. Clock(free) .. ")|r") or ""))
  local dc = day >= PER_DAY and "|cffff5050" or "|cff40ff40"
  add("day", ("%s%d of %d|r"):format(dc, day, PER_DAY))
  return out
end

local PricesText
function GF.FarmPricesText() return PricesText() end
function PricesText()
  local mode = GF.FarmPriceMode()
  if mode == "vendor" then return "Prices: vendor only" end
  return "Prices: auction house, else vendor"
end

function GF.FarmStatusText()
  local a = GF.FarmAuctionator()
  if GF.FarmPriceMode() == "vendor" then return "|cff9d9d9dItems are valued at what a vendor pays.|r" end
  if a then return "|cff40ff40Auctionator prices.|r |cff9d9d9dScan the auction house with Auctionator to refresh them.|r" end
  return "|cffff9933Auctionator not found: vendor prices for now. Install Auctionator for auction prices.|r"
end

function Refresh()
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
  if not (frame and frame:IsShown()) then return end
  local lines, val = GF.FarmLines(), {}
  for _, l in ipairs(lines) do val[l[1]] = l[3] end
  -- the dungeons on one line: "2 of 5 (41:10)  7/30" -> this hour, its timer, today
  local day = (val.day or ""):gsub(" of ", "/")
  val.inst = (val.hour or "") .. "  " .. day
  val.zone = Short((val.zone or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), 18)
  for key, r in pairs(frame.rows) do r.label:SetText(SHORT[key] or key); r.value:SetText(val[key] or "") end
  local top = GF.FarmTop(WIN_TOP)
  for i = 1, WIN_TOP do
    local e, r = top[i], frame.top[i]
    if e then
      local color = (QUALITY[e.q or 1] or QUALITY[1])[2]
      r.label:SetText(("|cff%s%s|r x%d"):format(color, Short(e.name or "?", 14), e.n))
      r.value:SetText(Money(e.v) .. (e.src == "ah" and " |cff66bbffAH|r" or " |cff9d9d9dV|r"))
    else
      r.label:SetText(i == 1 and "|cff9d9d9dNothing looted yet.|r" or ""); r.value:SetText("")
    end
  end
end
GF.FarmRefresh = function() Refresh() end

local function Line(y)
  local r = {}
  r.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.label:SetPoint("TOPLEFT", 12, y); r.label:SetWidth(70); r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(false)
  r.value = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.value:SetPoint("TOPRIGHT", -12, y); r.value:SetWidth(W - 24 - 30); r.value:SetJustifyH("RIGHT"); r.value:SetWordWrap(false)
  return r
end

local TIPS = {
  start = { "Start, pause, resume", "Counts mobs, loot, coin and quest gold only while the session runs." },
  new = { "New session", "Empties the counts and starts over. The instance counts stay." },
  price = { "How items are valued", "Auction house, else vendor: Auctionator's price from your last scans, or what a vendor pays when Auctionator has none (or is not installed) (grey items always go to a vendor). Vendor only: what a vendor pays. Click to switch." },
}

-- The full window drops down from the bar: one piece, the bar is its title. It is a child of the bar, so it moves,
-- sizes and hides with it. The bar keeps Start/Pause, New session and the x.
local bar
local function Build()
  frame = CreateFrame("Frame", "GoldFarmCalcFarm", bar, "BackdropTemplate")
  frame:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 1)
  if GF.Style then GF.Style(frame, 0.95) end
  frame:EnableMouse(true)

  frame.rows = {}
  local y = -8
  for i = 1, #ROWS do
    frame.rows[ROWS[i]] = Line(y)
    y = y - 14
    if GAP_AFTER[ROWS[i]] then y = y - 4 end
  end
  y = y - 6
  frame.topHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.topHeader:SetPoint("TOPLEFT", 10, y); frame.topHeader:SetWidth(W - 20); frame.topHeader:SetJustifyH("LEFT")
  frame.topHeader:SetText("Best loot")
  y = y - 18
  frame.top = {}
  for i = 1, WIN_TOP do
    frame.top[i] = Line(y); y = y - 14
    frame.top[i].label:SetWidth(W - 24 - 50); frame.top[i].value:SetWidth(90)
  end
  y = y - 6
  frame.menuBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.menuBtn:SetSize(W - 20, 20); frame.menuBtn:SetPoint("TOPLEFT", 10, y); frame.menuBtn:SetText("Menu")
  frame.menuBtn:SetScript("OnClick", function() if GF.MenuToggle then GF.MenuToggle() end end)
  if GF.AddTooltip then GF.AddTooltip(frame.menuBtn, "Menu", "History (zones, sessions, chart, notable loot), settings (prices, look, bar and minimap, XP bar) and the calculator. Right-click the bar does the same.") end
  y = y - 28
  frame:SetSize(W, -y)

  -- the clock and the instance timer move every second while the window is open
  local acc = 0
  frame:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc >= 1 then acc = 0; GF.FarmRetryPending(); Refresh() end
  end)
  if GF.AddResizeGrip then GF.AddResizeGrip(frame, "farm", bar) end
  frame:Hide()
end

function GF.FarmFrame() return frame end

local BuildBar, BarRefresh
-- the full window, dropped down under the bar (a click on the bar, or /gfc farm full); it stays open after a reload
function GF.FarmWindowToggle(open)
  if not bar then BuildBar() end
  if not bar:IsShown() then bar:Show(); GF.DB().barShown = true end
  if not frame then Build() end
  if open == nil then open = not frame:IsShown() end
  if open then frame:Show(); Refresh() else frame:Hide() end
  GF.DB().farmOpen = open and true or nil
  if GameTooltip then GameTooltip:Hide() end
  BarRefresh()
end

-- ===== The bar (0.57.2, Jacob picked B) =====
-- One line you leave on screen while farming: gold per hour, gold earned, kills and the time, with pause/resume and
-- new session buttons. Hover it for the rest; click it for the full window; drag it to move it.
local BAR_W, BAR_H = W, 24
local ICON = {
  play = "Interface\\TimeManager\\PlayButton",
  pause = "Interface\\TimeManager\\PauseButton",
  reset = "Interface\\TimeManager\\ResetButton",
}

-- compact money for the bar: whole gold from 1g up, else silver, else copper
local function MoneyShort(c)
  c = math.floor(tonumber(c) or 0)
  if c >= 10000 then return ("|cffffd100%dg|r"):format(math.floor(c / 10000)) end
  if c >= 100 then return ("|cffc7c7cf%ds|r"):format(math.floor(c / 100)) end
  return ("|cffeda55f%dc|r"):format(math.max(0, c))
end

-- the bar's line, kept short: the dot (green running, orange paused), gold per hour, total, time.
-- Kills and the rest are in the window and the bar's tooltip.
function GF.FarmBarText()
  local f = DB()
  if not f then return "" end
  local s, t = f.s, GF.FarmElapsed()
  -- the time is green while the session runs, orange paused, grey before it starts (the icon shows it too)
  local tc = s.start and "|cff40ff40" or (t > 0 and "|cffff9933" or "|cff9d9d9d")
  -- a targeted farm (Where to farm) shows its goal in place of the time: 23/40, gold once reached
  local goal = (GF.WhereBarCount and GF.WhereBarCount()) or (GF.RouteBarText and GF.RouteBarText()) or (GF.ProfBarText and GF.ProfBarText())
  if goal then return ("%s|cffffd100/h|r %s"):format(MoneyShort(GF.FarmPerHour(GF.FarmTotal())), goal) end
  return ("%s|cffffd100/h|r %s%s|r"):format(MoneyShort(GF.FarmPerHour(GF.FarmTotal())), tc, Clock(t))
end

function GF.FarmNewAsk()
  if not GF.Confirm then GF.FarmNew(); return end
  GF.Confirm("Start a new farm session?\nThe counts go back to zero, and the route and spawn pins come off.", "New session", function()
    GF.FarmNew()
    if GF.Print then GF.Print("New farm session: the counts are empty.") end
  end)
end

local function BarTip(self)
  if not GameTooltip or (frame and frame:IsShown()) then return end   -- the window is open: it already says all this
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:AddLine("Farm and gold")
  local keep = { mobs = true, cash = true, quest = true, items = true, xph = true, zone = true, hour = true, day = true, count = true }
  for _, l in ipairs(GF.FarmLines()) do
    if keep[l[1]] then GameTooltip:AddDoubleLine(l[2]:gsub("^%s+", ""), l[3], 0.8, 0.8, 0.8, 1, 1, 1) end
  end
  local top = GF.FarmTop(3)
  if #top > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Best loot")
    for _, e in ipairs(top) do
      local color = (QUALITY[e.q or 1] or QUALITY[1])[2]
      GameTooltip:AddDoubleLine(("|cff%s%s|r x%d"):format(color, Short(e.name or "?", 22), e.n), Money(e.v), 1, 1, 1, 1, 1, 1)
    end
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Click: the window under the bar. Right-click: the menu. Drag: move it.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

function BarRefresh()
  if not (bar and bar:IsShown()) then return end
  bar.text:SetText(GF.FarmBarText())
  bar.chev:SetText((frame and frame:IsShown()) and "|cffffd100v|r" or "|cffffd100>|r")
  local running = GF.FarmRunning()
  bar.pauseBtn.icon:SetTexture(running and ICON.pause or ICON.play)
  bar.pauseBtn.tipTitle = running and "Pause" or (GF.FarmElapsed() > 0 and "Resume" or "Start")
end
GF.FarmBarRefresh = BarRefresh
GF.FarmMoneyShort = function(c) return MoneyShort(c) end

-- The bar's icon buttons (Jacob picked 3: the icons inside the bar, no text): a small square with a gold edge, and
-- in it a picture: the game's play / pause / reset art, or one drawn here (the calculator's keys, the menu's lines, an x).
local ICON_SIZE, ICON_GAP = 16, 2
local function Paint(t, r, g, b, a) if t.SetColorTexture then t:SetColorTexture(r, g, b, a) else t:SetTexture(r, g, b, a) end end
local function SmallButton(kind, title, body, onClick)
  local b = CreateFrame("Button", nil, bar)
  b:SetSize(ICON_SIZE, ICON_SIZE)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); Paint(b.bg, 0.11, 0.095, 0.06, 1)
  b.edges = {}
  for _, sd in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                        { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = b:CreateTexture(nil, "BORDER")
    e:SetPoint(sd[1], b, sd[1], 0, 0); e:SetPoint(sd[2], b, sd[2], 0, 0)
    if sd[3] then e:SetWidth(sd[3]) else e:SetHeight(sd[4]) end
    b.edges[#b.edges + 1] = e
  end
  local function edge(a) for _, e in ipairs(b.edges) do Paint(e, 0.76, 0.65, 0.43, a) end end
  edge(0.6)
  local gold = { 1, 0.82, 0, 1 }
  if kind == "calc" then                         -- four keys
    b.pieces = {}
    for i = 0, 3 do
      local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(4, 4)
      t:SetPoint("TOPLEFT", 3 + (i % 2) * 6, -3 - math.floor(i / 2) * 6); Paint(t, unpack(gold))
      b.pieces[#b.pieces + 1] = t
    end
  elseif kind == "menu" then                     -- three lines
    b.pieces = {}
    for i = 0, 2 do
      local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(10, 2)
      t:SetPoint("TOPLEFT", 3, -4 - i * 3); Paint(t, unpack(gold))
      b.pieces[#b.pieces + 1] = t
    end
  elseif kind == "x" then
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.label:SetPoint("CENTER", 0, 1); b.label:SetText("x")
  else                                           -- a texture of the game's
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1); b.icon:SetTexture(kind)
  end
  b.kind = kind
  b.tipTitle, b.tipBody = title, body
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    edge(1)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tipTitle)
    if self.tipBody then GameTooltip:AddLine(self.tipBody, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() edge(0.6); if GameTooltip then GameTooltip:Hide() end end)
  return b
end

function BuildBar()
  bar = CreateFrame("Button", "GoldFarmCalcBar", UIParent, "BackdropTemplate")
  bar:SetSize(BAR_W, BAR_H)
  bar:SetFrameStrata("MEDIUM")
  if GF.Style then GF.Style(bar, 0.9) end
  local pos = GF.DB().farmBarPos
  if type(pos) == "table" then bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else bar:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  bar:SetMovable(true); bar:SetClampedToScreen(true); bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function(self) self._dragged = true; self:StartMoving() end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    if type(p) == "string" then GF.DB().farmBarPos = { p, rp, x, y } end
  end)
  bar._gfSavePos = function(self)
    local p, _, rp, x, y = self:GetPoint()
    if type(p) == "string" then GF.DB().farmBarPos = { p, rp, x, y } end
  end
  if bar.RegisterForClicks then bar:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
  bar:SetScript("OnClick", function(self, which)
    if self._dragged then self._dragged = nil; return end
    if which == "RightButton" then if GF.MenuToggle then GF.MenuToggle() end; return end
    GF.FarmWindowToggle()
  end)
  bar:SetScript("OnEnter", BarTip)
  bar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.chev = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  bar.chev:SetPoint("LEFT", 7, 0); bar.chev:SetWidth(10); bar.chev:SetText(">")
  bar.text:SetPoint("LEFT", 18, 0); bar.text:SetWidth(BAR_W - 18 - 4 - 5 * (ICON_SIZE + ICON_GAP) - 2); bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)

  -- right to left: x, menu, new session, start/pause, calculator
  bar.closeBtn = SmallButton("x", "Close", "The session keeps counting. /gfc farm or the minimap coin brings the bar back.",
    function() bar:Hide(); GF.DB().barShown = nil end)
  bar.closeBtn:SetPoint("RIGHT", -4, 0)
  bar.menuBtn = SmallButton("menu", "Menu", "History (zones, sessions, chart, notable loot) and settings.",
    function() if GF.MenuToggle then GF.MenuToggle() end end)
  bar.menuBtn:SetPoint("RIGHT", bar.closeBtn, "LEFT", -ICON_GAP, 0)
  bar.resetBtn = SmallButton(ICON.reset, "New session", "Saves this session in the history and starts over (asks first).", function() GF.FarmNewAsk() end)
  bar.resetBtn:SetPoint("RIGHT", bar.menuBtn, "LEFT", -ICON_GAP, 0)
  bar.pauseBtn = SmallButton(ICON.play, "Start", "Counts loot, coin and quest gold only while the session runs.",
    function() if GF.FarmRunning() then GF.FarmPause() else GF.FarmStart() end end)
  bar.pauseBtn:SetPoint("RIGHT", bar.resetBtn, "LEFT", -ICON_GAP, 0)
  bar.calcBtn = SmallButton("calc", "Calculator", "Opens or closes the calculator.", function() if GF.CalcToggle then GF.CalcToggle() end end)
  bar.calcBtn:SetPoint("RIGHT", bar.pauseBtn, "LEFT", -ICON_GAP, 0)

  local acc = 0
  bar:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 1 then return end
    acc = 0
    if frame and frame:IsShown() then return end     -- 1.10.5: the open window's own second does the bar too
    GF.FarmRetryPending(); BarRefresh()
  end)
  bar:Hide()
end

function GF.FarmBar() return bar end

-- /gfc farm: the bar (it comes back after a /reload or the next login while it was open)
function GF.FarmToggle()
  if not bar then BuildBar() end
  if bar:IsShown() then bar:Hide(); GF.DB().barShown = nil
  else
    bar:Show(); GF.DB().barShown = true
    if GF.DB().farmOpen then GF.FarmWindowToggle(true) end
    BarRefresh()
  end
end

-- /gfc farm [start|pause|new|prices ah|vendor|report]
function GF.FarmCommand(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local P = GF.Print or print
  if arg == "" then GF.FarmToggle()
  elseif arg == "full" or arg == "window" then GF.FarmWindowToggle()
  elseif arg == "start" or arg == "resume" then GF.FarmStart(); P("Farm session running.")
  elseif arg == "pause" or arg == "stop" then GF.FarmPause(); P("Farm session paused.")
  elseif arg == "new" or arg == "reset" then GF.FarmNew(); P("New farm session: the counts are empty.")
  elseif arg:match("^prices?") then
    local m = arg:match("^prices?%s+(%a+)")
    if m == "vendor" or m == "ah" or m == "auctionator" then GF.FarmSetPrices(m == "vendor" and "vendor" or "ah") end
    P(PricesText() .. ". " .. (GF.FarmAuctionator() and "Auctionator found." or "Auctionator not found: vendor prices."))
  elseif arg == "report" then
    for _, l in ipairs(GF.FarmLines()) do P(l[2]:gsub("^%s+", "") .. ": " .. l[3]) end
  else
    P("/gfc farm [full|start|pause|new|prices ah|prices vendor|report]")
  end
end

-- ===== Events =====
local ev = CreateFrame("Frame")
-- Kills (0.37.4): the combat log (COMBAT_LOG_EVENT_UNFILTERED) is closed to addons on the Forever client; registering
-- it was "ADDON_ACTION_FORBIDDEN". A creature is now yours when it fought you (UNIT_COMBAT on a unit that has threat
-- on you), and its death comes from UNIT_DIED. Inside a dungeon every death of a creature counts.
local hit = {}

local function MarkFoe(unit)
  if not (UnitGUID and unit) then return end
  local guid = UnitGUID(unit)
  if not (Readable(guid) and type(guid) == "string") then return end
  if hit[guid] then return end          -- 1.10.5: already yours (UNIT_COMBAT comes with every hit)
  if not guid:match("^Creature") and not guid:match("^Vehicle") then return end
  local threat = UnitThreatSituation and UnitThreatSituation("player", unit)
  if threat ~= nil or (UnitAffectingCombat and UnitAffectingCombat(unit) and UnitIsUnit and UnitIsUnit(unit .. "target", "player")) then
    hit[guid] = true
  end
end
GF.FarmMarkFoe = MarkFoe

function GF.FarmUnitDied(guid)
  local f = DB()
  if not (f and f.s.start) then return end
  local readable = Readable(guid) and type(guid) == "string"
  if readable and not guid:match("^Creature") and not guid:match("^Vehicle") then return end   -- a player or a pet
  local inside, kind = false, nil
  if IsInInstance then inside, kind = IsInInstance() end
  local dungeon = inside and (kind == "party" or kind == "raid")
  if (readable and hit[guid]) or dungeon then
    if readable then hit[guid] = nil end
    f.s.mobs = f.s.mobs + 1
  end
end

-- kept for the tests and for clients that still have the combat log (never registered here)
function GF.FarmCombatLog(sub, srcGUID, dstGUID)
  if sub == "UNIT_DIED" then GF.FarmUnitDied(dstGUID); return end
  local me = UnitGUID and UnitGUID("player")
  if srcGUID and srcGUID == me and dstGUID and dstGUID:match("^Creature") then hit[dstGUID] = true end
end

local function Instance()
  if not IsInInstance then return end
  local inside, kind = IsInInstance()
  if inside and (kind == "party" or kind == "raid") then
    local name = GetInstanceInfo and GetInstanceInfo() or (GetRealZoneText and GetRealZoneText())
    GF.FarmEnterInstance(name)
  end
end

local RESET_OK
local function ResetPattern()
  RESET_OK = RESET_OK or Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
  return RESET_OK
end

ev:SetScript("OnEvent", function(_, e, a1, a2, a3)
  if e == "CHAT_MSG_LOOT" then
    local link, n = GF.FarmParseLoot(a1)
    if link then GF.FarmLootFrom(link, n, "chat") end
  elseif e == "CHAT_MSG_MONEY" then
    GF.FarmCoinFrom(GF.FarmParseMoney(a1), "chat")
  elseif e == "LOOT_READY" or e == "LOOT_OPENED" then
    GF.FarmLootReady()
  elseif e == "LOOT_SLOT_CLEARED" then
    GF.FarmLootSlotCleared(a1)
  elseif e == "LOOT_CLOSED" then
    GF.FarmLootClosed()
  elseif e == "PLAYER_MONEY" then
    GF.FarmMoneyChanged()
  elseif e == "QUEST_TURNED_IN" then
    local f = DB()
    if f and f.s.start and Readable(a3) and tonumber(a3) then f.s.quest = f.s.quest + tonumber(a3); Refresh() end
  elseif e == "PLAYER_XP_UPDATE" or e == "PLAYER_LEVEL_UP" then
    TrackXP()
  elseif e == "CHAT_MSG_SYSTEM" then
    local zone = Readable(a1) and type(a1) == "string" and a1:match(ResetPattern())
    if zone then GF.FarmReset(zone) end
  elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
    moneyBase = PlayerMoney() or moneyBase
    Instance()
  elseif e == "GET_ITEM_INFO_RECEIVED" then
    GF.FarmRetryPending()
  elseif e == "UNIT_COMBAT" then
    MarkFoe(a1)
  elseif e == "PLAYER_TARGET_CHANGED" then
    MarkFoe("target")
  elseif e == "UNIT_DIED" then
    GF.FarmUnitDied(a1)
  end
end)
for _, e in ipairs({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "QUEST_TURNED_IN", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
  "CHAT_MSG_SYSTEM", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED",
  "UNIT_COMBAT", "PLAYER_TARGET_CHANGED", "UNIT_DIED",
  "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "PLAYER_MONEY" }) do
  pcall(ev.RegisterEvent, ev, e)
end

-- the gold curve for the history chart: a point a minute while the session runs
if C_Timer and C_Timer.NewTicker then
  C_Timer.NewTicker(20, function()
    local f = DB()
    if f and f.s.start and GF.HistTick then GF.HistTick(f.s, GF.FarmElapsed(), GF.FarmTotal()) end
  end)
end
