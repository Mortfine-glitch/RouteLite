-- Farm and gold (0.36): a window that counts what a farming session brings in, with the items valued at their auction
-- price (0.40: RouteLite's own Market scans first, then Auctionator; vendor price when neither has one). Ideas taken from KiwiFarm (MiCHaeL, GPLv3), written
-- again here: no code of KiwiFarm is used.
--   Session: time, mobs killed, items looted, coin looted, quest gold, item value by quality, total, gold per hour,
--            XP per hour and time to level, and the most valuable items looted.
--   Instances: how many you entered in the last hour (5 per hour) and in the last day (30 per day), and when a slot frees.
-- Menu > Farm and gold, or /rlite farm [start|pause|new|prices ah|vendor|report].
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local HOUR, DAY = 3600, 86400
local PER_HOUR, PER_DAY = 5, 30
local TOP = 8
local W = 300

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
RL.FarmReadable = Readable

-- ===== Saved data (per character) =====
local function DB()
  if not RouteLiteDB then return nil end
  local f = RouteLiteDB.farm
  if type(f) ~= "table" then f = {}; RouteLiteDB.farm = f end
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
RL.FarmDB = DB

-- ===== Money =====
function RL.FarmMoney(c)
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
local Money = RL.FarmMoney

-- ===== Prices =====
-- Auctionator: the current API (Auctionator.API.v1, by item link then by item ID), else the old Classic fork's
-- Atr_GetAuctionPrice(name). Returns copper or nil.
function RL.FarmAuctionator()
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if type(api) == "table" and (api.GetAuctionPriceByItemLink or api.GetAuctionPriceByItemID) then return "api" end
  if type(Atr_GetAuctionPrice) == "function" then return "legacy" end
  return nil
end

local function AuctionPrice(link, id, name)
  -- 0.40: RouteLite's own auction house prices (Market) first
  if id and RL.MarketPrice then
    local own = RL.MarketPrice(id)
    if own and own > 0 then return own end
  end
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if type(api) == "table" then
    if link and type(api.GetAuctionPriceByItemLink) == "function" then
      local ok, v = pcall(api.GetAuctionPriceByItemLink, "RouteLite", link)
      if ok and type(v) == "number" and v > 0 then return v end
    end
    if id and type(api.GetAuctionPriceByItemID) == "function" then
      local ok, v = pcall(api.GetAuctionPriceByItemID, "RouteLite", id)
      if ok and type(v) == "number" and v > 0 then return v end
    end
  end
  if name and type(Atr_GetAuctionPrice) == "function" then
    local ok, v = pcall(Atr_GetAuctionPrice, name)
    if ok and type(v) == "number" and v > 0 then return v end
  end
  return nil
end

function RL.FarmPriceMode()
  local f = DB()
  return (f and f.price == "vendor") and "vendor" or "ah"
end

-- One item's value: price (copper, each), source ("ah" or "vendor"), quality, name, id.
-- nil while the game has not loaded the item yet. Grey items are always worth their vendor price.
function RL.FarmPrice(item)
  if not item then return nil end
  local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
  local name, link, q, _, _, _, _, _, _, _, sell = GetItemInfo(item)
  if not name then return nil end
  link = link or (type(item) == "string" and item:find("|H") and item) or nil
  local vendor = tonumber(sell) or 0
  q = tonumber(q) or 1
  if q > 0 and RL.FarmPriceMode() == "ah" then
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

function RL.FarmParseLoot(msg)
  if not Readable(msg) or type(msg) ~= "string" then return nil end
  for _, p in ipairs(LootPatterns()) do
    local link, n = msg:match(p)
    if link then return link, tonumber(n) or 1 end
  end
  return nil
end

function RL.FarmParseMoney(msg)
  if not Readable(msg) or type(msg) ~= "string" then return 0 end
  local function amount(fmt, word)
    local p = (type(fmt) == "string" and fmt:gsub("%%d", "(%%d+)")) or ("(%d+) " .. word)
    return tonumber(msg:match(p)) or 0
  end
  return amount(GOLD_AMOUNT, "Gold") * 10000 + amount(SILVER_AMOUNT, "Silver") * 100 + amount(COPPER_AMOUNT, "Copper")
end

-- ===== The session =====
function RL.FarmRunning() local f = DB(); return f ~= nil and f.s.start ~= nil end

function RL.FarmElapsed()
  local f = DB()
  if not f then return 0 end
  return f.s.dur + (f.s.start and math.max(0, Now() - f.s.start) or 0)
end

local Refresh

function RL.FarmStart()
  local f = DB()
  if not f or f.s.start then return end
  f.s.start = Now()
  f.s.zone = f.s.zone or (GetRealZoneText and GetRealZoneText()) or nil
  f.s.lastXP = UnitXP and UnitXP("player") or 0
  f.s.lastMax = UnitXPMax and UnitXPMax("player") or 0
  Refresh()
end

function RL.FarmPause()
  local f = DB()
  if not f or not f.s.start then return end
  f.s.dur = f.s.dur + math.max(0, Now() - f.s.start)
  f.s.start = nil
  Refresh()
end

-- a new, empty session (the instance counts and the price setting stay)
function RL.FarmNew()
  local f = DB()
  if not f then return end
  f.s = {}
  DB()
  Refresh()
end

local function AddItem(s, link, n)
  local price, src, q, name, id = RL.FarmPrice(link)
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
  return true
end

function RL.FarmLoot(link, n)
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

function RL.FarmLootFrom(link, n, src)
  local f = DB()
  if not (f and f.s.start and link) then return end
  n = n or 1
  if Fresh("item", ItemKey(link), n, src) then RL.FarmLoot(link, n) end
end

function RL.FarmCoinFrom(c, src)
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
function RL.FarmLootReady()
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
function RL.FarmLootSlotCleared(slot)
  if not Readable(slot) then return end
  local e = slots[slot]
  slots[slot] = nil
  if e then RL.FarmLootFrom(e[1], e[2], "window") end
end

function RL.FarmLootClosed()
  looting, closedAt = false, Tick()
  slots = {}
end

-- money that came in while looting (or just after the window closed) is looted coin
function RL.FarmMoneyChanged()
  local m = PlayerMoney()
  if not m then return end
  local base = moneyBase
  moneyBase = m
  if not base then return end
  if not (looting or (closedAt and Tick() - closedAt <= SAME)) then return end
  if m > base then RL.FarmCoinFrom(m - base, "window") end
end

-- items the game had not loaded yet when they were looted
function RL.FarmRetryPending()
  local f = DB()
  if not f or #f.s.pending == 0 then return end
  local list = f.s.pending
  f.s.pending = {}
  for _, p in ipairs(list) do AddItem(f.s, p[1], p[2]) end
end

-- the price setting changed, or Auctionator learned new prices: every looted item is valued again
function RL.FarmRevalue()
  local f = DB()
  if not f then return end
  local s = f.s
  s.items, s.byQ = 0, {}
  for _, e in pairs(s.loot) do
    local price, src, q = RL.FarmPrice(e.link or e.name)
    if price then e.v = price * e.n; e.src = src; e.q = q or e.q end
    s.items = s.items + e.v
    s.byQ[e.q or 1] = (s.byQ[e.q or 1] or 0) + e.v
  end
end

function RL.FarmSetPrices(mode)
  local f = DB()
  if not f then return end
  f.price = (mode == "vendor") and "vendor" or nil
  RL.FarmRevalue()
  Refresh()
end

function RL.FarmTotal()
  local f = DB()
  if not f then return 0 end
  return f.s.cash + f.s.quest + f.s.items
end

function RL.FarmPerHour(v)
  local t = RL.FarmElapsed()
  if t < 60 then return 0 end
  return math.floor(v * HOUR / t)
end

-- the items worth the most, best first: { {name, n, v, q, src}, ... }
function RL.FarmTop(n)
  local f = DB()
  local out = {}
  if not f then return out end
  for _, e in pairs(f.s.loot) do out[#out + 1] = e end
  table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end return (a.name or "") < (b.name or "") end)
  while #out > (n or TOP) do table.remove(out) end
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
RL.FarmTrackXP = TrackXP

-- ===== Instances: 5 per hour, 30 per day =====
-- An instance counts once, when you enter it; you enter a new one after a reset (or after an hour).
function RL.FarmEnterInstance(zone)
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

function RL.FarmReset(zone)
  local f = DB()
  if not f then return end
  for _, e in ipairs(f.inst) do
    if (zone == nil or e.zone == zone) then e.reset = true end
  end
  Refresh()
end

-- in the last hour, in the last day, and the seconds until a slot of the hour frees (nil when none is used)
function RL.FarmInstances()
  local f = DB()
  if not f then return 0, 0, nil end
  local now = Now()
  local keep, hour, day, oldest = {}, 0, 0, nil
  for _, e in ipairs(f.inst) do
    local age = now - e.t
    if age < DAY then
      keep[#keep + 1] = e
      day = day + 1
      if age < HOUR then
        hour = hour + 1
        if not oldest or e.t < oldest then oldest = e.t end
      end
    end
  end
  f.inst = keep
  return hour, day, oldest and (oldest + HOUR - now) or nil
end

-- long names are cut so they never spill out of their column
local function Short(t, n)
  t = tostring(t or "")
  if #t <= n then return t end
  return t:sub(1, n - 3) .. "..."
end
RL.FarmShort = Short

local function Clock(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m, s = math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%02d:%02d"):format(m, s)
end
RL.FarmClock = Clock

-- ===== The window =====
local frame
local QUALITY = {
  [0] = { "Poor", "9d9d9d" }, [1] = { "Common", "ffffff" }, [2] = { "Uncommon", "1eff00" },
  [3] = { "Rare", "0070dd" }, [4] = { "Epic", "a335ee" },
}
local ROWS = {
  "session", "zone", "mobs", "count", "cash", "quest", "items", "q0", "q1", "q2", "q3", "q4", "total", "gph", "xph",
  "hour", "day",
}
local LABELS = {
  session = "Session", zone = "Zone", mobs = "Mobs killed", count = "Items looted", cash = "Coin looted",
  quest = "Quest gold", items = "Items worth", total = "Total", gph = "Gold per hour", xph = "XP per hour",
  hour = "Instances this hour", day = "Instances today",
}
for q, d in pairs(QUALITY) do LABELS["q" .. q] = ("   |cff%s%s|r"):format(d[2], d[1]) end

-- the lines as text, for the window and for /rlite farm report: { {key, label, value}, ... }
function RL.FarmLines()
  local f = DB()
  local out = {}
  if not f then return out end
  local s = f.s
  local t = RL.FarmElapsed()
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
  local total = RL.FarmTotal()
  add("total", Money(total))
  add("gph", Money(RL.FarmPerHour(total)))
  local xph = RL.FarmPerHour(s.xp)
  local xp = "-"
  if xph > 0 and UnitXPMax then
    local left = math.max(0, (UnitXPMax("player") or 0) - (UnitXP("player") or 0))
    xp = ("%.1fk, level in %s"):format(xph / 1000, Clock(left / xph * HOUR))
  end
  add("xph", xp)
  local hour, day, free = RL.FarmInstances()
  local hc = hour >= PER_HOUR and "|cffff5050" or (hour >= PER_HOUR - 1 and "|cffff9933" or "|cff40ff40")
  add("hour", ("%s%d of %d|r%s"):format(hc, hour, PER_HOUR, free and (" |cff9d9d9d(" .. Clock(free) .. ")|r") or ""))
  local dc = day >= PER_DAY and "|cffff5050" or "|cff40ff40"
  add("day", ("%s%d of %d|r"):format(dc, day, PER_DAY))
  return out
end

local function PricesText()
  local mode = RL.FarmPriceMode()
  if mode == "vendor" then return "Prices: vendor only" end
  return "Prices: auction house, else vendor"
end

local function StatusText()
  local a = RL.FarmAuctionator()
  if RL.FarmPriceMode() == "vendor" then return "|cff9d9d9dItems are valued at what a vendor pays.|r" end
  local own = RL.MarketCount and RL.MarketCount() or 0
  if own > 0 then return ("|cff40ff40RouteLite market prices: %d items.|r |cff9d9d9dScan the auction house to refresh them.|r"):format(own) end
  if a then return "|cff40ff40Auctionator found.|r |cff9d9d9dScan the auction house to refresh prices.|r" end
  return "|cffff9933No auction prices yet: vendor prices for now. Menu > Market to scan.|r"
end

function Refresh()
  if RL.FarmBarRefresh then RL.FarmBarRefresh() end
  if not (frame and frame:IsShown()) then return end
  local lines = RL.FarmLines()
  for i, l in ipairs(lines) do
    local r = frame.rows[i]
    if r then r.label:SetText(l[2]); r.value:SetText(l[3]) end
  end
  local top = RL.FarmTop(TOP)
  for i = 1, TOP do
    local e, r = top[i], frame.top[i]
    if e then
      local color = (QUALITY[e.q or 1] or QUALITY[1])[2]
      r.label:SetText(("|cff%s%s|r x%d"):format(color, Short(e.name or "?", 19), e.n))
      r.value:SetText(Money(e.v) .. (e.src == "ah" and " |cff66bbffAH|r" or " |cff9d9d9dV|r"))
    else
      r.label:SetText(i == 1 and "|cff9d9d9dNothing looted yet.|r" or ""); r.value:SetText("")
    end
  end
  frame.startBtn:SetText(RL.FarmRunning() and "Pause" or (RL.FarmElapsed() > 0 and "Resume" or "Start"))
  frame.priceBtn:SetText(PricesText())
  frame.status:SetText(StatusText())
end
RL.FarmRefresh = function() Refresh() end

local function Line(y)
  local r = {}
  r.label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.label:SetPoint("TOPLEFT", 12, y); r.label:SetWidth(150); r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(false)
  r.value = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.value:SetPoint("TOPRIGHT", -12, y); r.value:SetWidth(W - 24 - 150 + 40); r.value:SetJustifyH("RIGHT"); r.value:SetWordWrap(false)
  return r
end

local TIPS = {
  start = { "Start, pause, resume", "Counts mobs, loot, coin and quest gold only while the session runs." },
  new = { "New session", "Empties the counts and starts over. The instance counts stay." },
  price = { "How items are valued", "Auction house, else vendor: the price from your RouteLite Market scans (Auctionator's when RouteLite has none), or what a vendor pays when neither has one (grey items always go to a vendor). Vendor only: what a vendor pays. Click to switch." },
}

local function Build()
  frame = CreateFrame("Frame", "RouteLiteFarm", UIParent, "BackdropTemplate")
  frame:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(frame, 0.95) end

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 10, -8); frame.title:SetWidth(110); frame.title:SetJustifyH("LEFT"); frame.title:SetWordWrap(false)
  frame.title:SetText("Farm and gold")

  frame.startBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.startBtn:SetSize(66, 18); frame.startBtn:SetPoint("TOPRIGHT", -94, -5); frame.startBtn:SetText("Start")
  frame.startBtn:SetScript("OnClick", function() if RL.FarmRunning() then RL.FarmPause() else RL.FarmStart() end end)
  frame.newBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.newBtn:SetSize(64, 18); frame.newBtn:SetPoint("TOPRIGHT", -26, -5); frame.newBtn:SetText("New")
  frame.newBtn:SetScript("OnClick", function() RL.FarmNew() end)
  if RL.AddTooltip then
    RL.AddTooltip(frame.startBtn, TIPS.start[1], TIPS.start[2])
    RL.AddTooltip(frame.newBtn, TIPS.new[1], TIPS.new[2])
  end

  frame.rows = {}
  local y = -30
  for i = 1, #ROWS do
    frame.rows[i] = Line(y)
    y = y - 14
    if ROWS[i] == "zone" or ROWS[i] == "count" or ROWS[i] == "xph" then y = y - 4 end
  end
  y = y - 6
  frame.topHeader = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.topHeader:SetPoint("TOPLEFT", 10, y); frame.topHeader:SetWidth(W - 20); frame.topHeader:SetJustifyH("LEFT")
  frame.topHeader:SetText("Best loot")
  y = y - 18
  frame.top = {}
  for i = 1, TOP do frame.top[i] = Line(y); y = y - 14 end
  y = y - 6
  frame.priceBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.priceBtn:SetSize(W - 20, 20); frame.priceBtn:SetPoint("TOPLEFT", 10, y); frame.priceBtn:SetText(PricesText())
  local pfs = frame.priceBtn.GetFontString and frame.priceBtn:GetFontString()
  if pfs and pfs.SetWidth then pfs:SetWidth(W - 30) end
  frame.priceBtn:SetScript("OnClick", function()
    RL.FarmSetPrices(RL.FarmPriceMode() == "ah" and "vendor" or "ah")
  end)
  if RL.AddTooltip then RL.AddTooltip(frame.priceBtn, TIPS.price[1], TIPS.price[2]) end
  y = y - 24
  -- 0.47: the farm planner
  frame.planBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.planBtn:SetSize(W - 20, 20); frame.planBtn:SetPoint("TOPLEFT", 10, y); frame.planBtn:SetText("What do you want to farm today?")
  local qfs = frame.planBtn.GetFontString and frame.planBtn:GetFontString()
  if qfs and qfs.SetWidth then qfs:SetWidth(W - 30) end
  frame.planBtn:SetScript("OnClick", function() if RL.GoldPlanOpen then RL.GoldPlanOpen() end end)
  if RL.AddTooltip then RL.AddTooltip(frame.planBtn, "What do you want to farm today?",
    "Gold or an item (cloth, leather...): the best spots near you per hour, an arrow there, the spots lit on the world map and a goal countdown. Also /rlite want silk cloth 40.") end
  y = y - 24
  frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.status:SetPoint("TOPLEFT", 10, y); frame.status:SetWidth(W - 20); frame.status:SetJustifyH("LEFT")
  frame.status:SetWordWrap(true)
  y = y - 30
  frame:SetSize(W, -y)

  -- the clock and the instance timer move every second while the window is open
  local acc = 0
  frame:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc >= 1 then acc = 0; RL.FarmRetryPending(); Refresh() end
  end)
  if RL.PanelBind then RL.PanelBind("farm", frame) end
  frame:Hide()
end

function RL.FarmFrame() return frame end

-- the full window (0.57.2: opened from the bar, or /rlite farm full)
function RL.FarmWindowToggle()
  if not frame then Build() end
  if frame:IsShown() then frame:Hide() else frame:Show(); Refresh() end
end

-- ===== The bar (0.57.2, Jacob picked B) =====
-- One line you leave on screen while farming: gold per hour, gold earned, kills and the time, with pause/resume and
-- new session buttons. Hover it for the rest; click it for the full window; drag it to move it.
local bar
local BAR_W, BAR_H = 360, 24
local ICON = {
  play = "Interface\\TimeManager\\PlayButton",
  pause = "Interface\\TimeManager\\PauseButton",
  reset = "Interface\\TimeManager\\ResetButton",
}

function RL.FarmBarText()
  local f = DB()
  if not f then return "" end
  local s, t = f.s, RL.FarmElapsed()
  local dot = s.start and "|cff40ff40*|r" or (t > 0 and "|cffff9933*|r" or "|cff9d9d9d*|r")
  local total = RL.FarmTotal()
  return ("%s %s|cffffd100/h|r  %s  %s kill%s  |cff9d9d9d%s|r"):format(dot, Money(RL.FarmPerHour(total)), Money(total),
    tostring(s.mobs), s.mobs == 1 and "" or "s", Clock(t) .. (s.start and "" or (t > 0 and " paused" or "")))
end

function RL.FarmNewAsk()
  if not RL.Confirm then RL.FarmNew(); return end
  RL.Confirm("Start a new farm session?\nThe counts go back to zero.", "New session", function()
    RL.FarmNew()
    if RL.Print then RL.Print("New farm session: the counts are empty.") end
  end)
end

local function BarTip(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:AddLine("Farm and gold")
  local keep = { cash = true, quest = true, items = true, xph = true, zone = true, hour = true, day = true, count = true }
  for _, l in ipairs(RL.FarmLines()) do
    if keep[l[1]] then GameTooltip:AddDoubleLine(l[2]:gsub("^%s+", ""), l[3], 0.8, 0.8, 0.8, 1, 1, 1) end
  end
  local top = RL.FarmTop(3)
  if #top > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Best loot")
    for _, e in ipairs(top) do
      local color = (QUALITY[e.q or 1] or QUALITY[1])[2]
      GameTooltip:AddDoubleLine(("|cff%s%s|r x%d"):format(color, Short(e.name or "?", 22), e.n), Money(e.v), 1, 1, 1, 1, 1, 1)
    end
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Click: the full window. Drag: move the bar.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function BarRefresh()
  if not (bar and bar:IsShown()) then return end
  bar.text:SetText(RL.FarmBarText())
  local running = RL.FarmRunning()
  bar.pauseBtn.icon:SetTexture(running and ICON.pause or ICON.play)
  bar.pauseBtn.tipTitle = running and "Pause" or (RL.FarmElapsed() > 0 and "Resume" or "Start")
end
RL.FarmBarRefresh = BarRefresh

local function SmallButton(icon, title, body, onClick)
  local b = CreateFrame("Button", nil, bar)
  b:SetSize(18, 18)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(icon)
  b.tipTitle, b.tipBody = title, body
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tipTitle)
    if self.tipBody then GameTooltip:AddLine(self.tipBody, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end

local function BuildBar()
  bar = CreateFrame("Button", "RouteLiteFarmBar", UIParent, "BackdropTemplate")
  bar:SetSize(BAR_W, BAR_H)
  bar:SetFrameStrata("MEDIUM")
  if RL.Style then RL.Style(bar, 0.9) end
  local pos = RouteLiteDB and RouteLiteDB.farmBarPos
  if type(pos) == "table" then bar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else bar:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  bar:SetMovable(true); bar:SetClampedToScreen(true); bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function(self) self._dragged = true; self:StartMoving() end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    if RouteLiteDB and type(p) == "string" then RouteLiteDB.farmBarPos = { p, rp, x, y } end
  end)
  bar:SetScript("OnClick", function(self)
    if self._dragged then self._dragged = nil; return end
    RL.FarmWindowToggle()
  end)
  bar:SetScript("OnEnter", BarTip)
  bar:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.text:SetPoint("LEFT", 8, 0); bar.text:SetWidth(BAR_W - 82); bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)

  bar.closeBtn = SmallButton("Interface\\Buttons\\UI-StopButton", "Close", "The session keeps counting. Menu > Farm and gold or /rlite farm brings the bar back.",
    function() bar:Hide() end)
  bar.closeBtn:SetPoint("RIGHT", -4, 0)
  bar.resetBtn = SmallButton(ICON.reset, "New session", "Empties the counts and starts over (asks first).", function() RL.FarmNewAsk() end)
  bar.resetBtn:SetPoint("RIGHT", bar.closeBtn, "LEFT", -4, 0)
  bar.pauseBtn = SmallButton(ICON.play, "Start", "Counts mobs, loot, coin and quest gold only while the session runs.",
    function() if RL.FarmRunning() then RL.FarmPause() else RL.FarmStart() end end)
  bar.pauseBtn:SetPoint("RIGHT", bar.resetBtn, "LEFT", -4, 0)

  local acc = 0
  bar:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc >= 1 then acc = 0; RL.FarmRetryPending(); BarRefresh() end
  end)
  bar:Hide()
end

function RL.FarmBar() return bar end

-- Menu > Farm and gold and /rlite farm: the bar
function RL.FarmToggle()
  if not bar then BuildBar() end
  if bar:IsShown() then bar:Hide() else bar:Show(); BarRefresh() end
end

-- /rlite farm [start|pause|new|prices ah|vendor|report]
function RL.FarmCommand(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local P = RL.Print or print
  if arg == "" then RL.FarmToggle()
  elseif arg == "full" or arg == "window" then RL.FarmWindowToggle()
  elseif arg == "start" or arg == "resume" then RL.FarmStart(); P("Farm session running.")
  elseif arg == "pause" or arg == "stop" then RL.FarmPause(); P("Farm session paused.")
  elseif arg == "new" or arg == "reset" then RL.FarmNew(); P("New farm session: the counts are empty.")
  elseif arg:match("^prices?") then
    local m = arg:match("^prices?%s+(%a+)")
    if m == "vendor" or m == "ah" or m == "auctionator" then RL.FarmSetPrices(m == "vendor" and "vendor" or "ah") end
    P(PricesText() .. ". " .. (RL.FarmAuctionator() and "Auctionator found." or "Auctionator not found."))
  elseif arg == "report" then
    for _, l in ipairs(RL.FarmLines()) do P(l[2]:gsub("^%s+", "") .. ": " .. l[3]) end
  else
    P("/rlite farm [full|start|pause|new|prices ah|prices vendor|report]")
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
  if not guid:match("^Creature") and not guid:match("^Vehicle") then return end
  local threat = UnitThreatSituation and UnitThreatSituation("player", unit)
  if threat ~= nil or (UnitAffectingCombat and UnitAffectingCombat(unit) and UnitIsUnit and UnitIsUnit(unit .. "target", "player")) then
    hit[guid] = true
  end
end
RL.FarmMarkFoe = MarkFoe

function RL.FarmUnitDied(guid)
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
function RL.FarmCombatLog(sub, srcGUID, dstGUID)
  if sub == "UNIT_DIED" then RL.FarmUnitDied(dstGUID); return end
  local me = UnitGUID and UnitGUID("player")
  if srcGUID and srcGUID == me and dstGUID and dstGUID:match("^Creature") then hit[dstGUID] = true end
end

local function Instance()
  if not IsInInstance then return end
  local inside, kind = IsInInstance()
  if inside and (kind == "party" or kind == "raid") then
    local name = GetInstanceInfo and GetInstanceInfo() or (GetRealZoneText and GetRealZoneText())
    RL.FarmEnterInstance(name)
  end
end

local RESET_OK
local function ResetPattern()
  RESET_OK = RESET_OK or Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
  return RESET_OK
end

ev:SetScript("OnEvent", function(_, e, a1, a2, a3)
  if e == "CHAT_MSG_LOOT" then
    local link, n = RL.FarmParseLoot(a1)
    if link then RL.FarmLootFrom(link, n, "chat") end
  elseif e == "CHAT_MSG_MONEY" then
    RL.FarmCoinFrom(RL.FarmParseMoney(a1), "chat")
  elseif e == "LOOT_READY" or e == "LOOT_OPENED" then
    RL.FarmLootReady()
  elseif e == "LOOT_SLOT_CLEARED" then
    RL.FarmLootSlotCleared(a1)
  elseif e == "LOOT_CLOSED" then
    RL.FarmLootClosed()
  elseif e == "PLAYER_MONEY" then
    RL.FarmMoneyChanged()
  elseif e == "QUEST_TURNED_IN" then
    local f = DB()
    if f and f.s.start and Readable(a3) and tonumber(a3) then f.s.quest = f.s.quest + tonumber(a3); Refresh() end
  elseif e == "PLAYER_XP_UPDATE" or e == "PLAYER_LEVEL_UP" then
    TrackXP()
  elseif e == "CHAT_MSG_SYSTEM" then
    local zone = Readable(a1) and type(a1) == "string" and a1:match(ResetPattern())
    if zone then RL.FarmReset(zone) end
  elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
    moneyBase = PlayerMoney() or moneyBase
    Instance()
  elseif e == "GET_ITEM_INFO_RECEIVED" then
    RL.FarmRetryPending()
  elseif e == "UNIT_COMBAT" then
    MarkFoe(a1)
  elseif e == "PLAYER_TARGET_CHANGED" then
    MarkFoe("target")
  elseif e == "UNIT_DIED" then
    RL.FarmUnitDied(a1)
  end
end)
for _, e in ipairs({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "QUEST_TURNED_IN", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
  "CHAT_MSG_SYSTEM", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GET_ITEM_INFO_RECEIVED",
  "UNIT_COMBAT", "PLAYER_TARGET_CHANGED", "UNIT_DIED",
  "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "PLAYER_MONEY" }) do
  pcall(ev.RegisterEvent, ev, e)
end
