-- AH Lite (0.40): auction house prices, kept small. Ideas from Auctionator (All Rights Reserved: nothing copied, the code
-- is RouteLite's own).
--   * Every auction house page you look at is read; "Scan the whole auction house" reads it all at once (the game
--     allows that every 15 minutes or so).
--   * For each item, one line of text: its name, quality and up to 7 days of prices. Each day holds the first, highest,
--     lowest and last "cheapest buyout" seen that day, and how many were listed: a market candle.
--   * The price shows on item tooltips; the auction house sell box is filled with the cheapest price minus 1 copper.
--   * The prices live in their own account-wide save file (RouteLiteMarketDB, in SavedVariables\RouteLite.lua), which
--     RouteLite-Market.html reads to draw a chart of every item. /rlite market export gives the same as text to copy.
-- Menu > Market, or /rlite market [scan|category|export|chart]. 0.41: a RouteLite tab in the auction house window\n-- (MarketChart.lua) with the scans, the item list and a chart of each item's week.
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local DAYS = 7
local BATCH = 1000                 -- auctions read per frame during a full scan, so the game never freezes long
local EXPORT_MAX = 6000            -- items in the copy box (the save file has them all)

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end
local function Money(c) return RL.GoldText and RL.GoldText(c) or tostring(c) end
-- 0.41.2: coins drawn with the game's own gold, silver and copper icons, like the vendor "Sell Price" line. Built here
-- (GetCoinTextureString is not on every client, and on Forever it fell back to plain text).
local ICON = { g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
               c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
local function Coins(c)
  c = math.floor(tonumber(c) or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. ICON.g end
  if s > 0 then t[#t + 1] = s .. ICON.s end
  if k > 0 or #t == 0 then t[#t + 1] = k .. ICON.c end
  return table.concat(t, " ")
end
RL.MarketCoins = Coins
local function Now() return (time and time()) or 0 end
function RL.MarketDay(t) return math.floor((t or Now()) / 86400) end

-- ===== Storage =====
-- RouteLiteMarketDB = { v = 1, realms = { ["Realm-Horde"] = { items = { [id] = "name|q|d,o,h,l,c,n;..." },
--                       lastFull = time, lastSeen = time } } }
function RL.MarketRealmKey()
  local realm = GetRealmName and Readable(GetRealmName()) or nil
  if type(realm) ~= "string" or realm == "" then realm = "Forever" end
  local faction = UnitFactionGroup and Readable(UnitFactionGroup("player")) or nil
  return realm .. "-" .. (type(faction) == "string" and faction ~= "" and faction or "Neutral")
end

function RL.MarketRealm()
  RouteLiteMarketDB = type(RouteLiteMarketDB) == "table" and RouteLiteMarketDB or {}
  local db = RouteLiteMarketDB
  db.v = 1
  db.realms = db.realms or {}
  local key = RL.MarketRealmKey()
  db.realms[key] = db.realms[key] or { items = {} }
  db.realms[key].items = db.realms[key].items or {}
  return db.realms[key], key
end

-- "name|q|d,o,h,l,c,n;..." -> name, quality, days { {d,o,h,l,c,n}, ... } oldest first
function RL.MarketDecode(s)
  if type(s) ~= "string" then return nil end
  -- 0.41.3: the quality may be any text ("-1" when the game had not loaded the item yet): that used to make the
  -- whole item unreadable, so it vanished from the list and the tooltip
  local name, q, rest = s:match("^(.-)|([^|]*)|(.*)$")
  if not name then return nil end
  q = math.floor(tonumber(q) or 1)
  if q < 0 or q > 7 then q = 1 end
  local days = {}
  for chunk in rest:gmatch("[^;]+") do
    local d = {}
    for n in chunk:gmatch("[^,]+") do d[#d + 1] = tonumber(n) or 0 end
    if #d >= 6 then days[#days + 1] = d end
  end
  table.sort(days, function(a, b) return a[1] < b[1] end)
  return name, q, days
end

function RL.MarketEncode(name, q, days)
  local parts = {}
  for i, d in ipairs(days) do
    parts[i] = table.concat({ d[1], d[2], d[3], d[4], d[5], d[6] }, ",") .. (d[7] and ("," .. math.floor(d[7])) or "")
  end
  name = tostring(name or ""):gsub("[|;]", " ")
  q = math.floor(tonumber(q) or 1)
  if q < 0 or q > 7 then q = 1 end
  return name .. "|" .. tostring(q) .. "|" .. table.concat(parts, ";")
end

-- one scan's result for one item: the cheapest buyout of one item, and how many were listed
function RL.MarketRecord(id, name, q, price, count, t, typical)
  id, price = tonumber(id), tonumber(price)
  if not id or not price or price <= 0 then return end
  local realm = RL.MarketRealm()
  local day = RL.MarketDay(t)
  local oldName, oldQ, days = RL.MarketDecode(realm.items[id])
  days = days or {}
  if (not name or name == "") then name = oldName end
  q = q or oldQ
  local last = days[#days]
  if last and last[1] == day then
    last[3] = math.max(last[3], price)
    last[4] = math.min(last[4], price)
    last[5] = price
    last[6] = math.max(last[6], count or 0)
    if typical then last[7] = typical end
  else
    days[#days + 1] = { day, price, price, price, price, count or 0, typical }
  end
  while #days > 0 and days[1][1] <= day - DAYS do table.remove(days, 1) end
  realm.items[id] = RL.MarketEncode(name, q, days)
  RL.marketVersion = (RL.marketVersion or 0) + 1      -- 0.41.2: the chart list rebuilds itself after any new price
end

-- the latest price of one item (copper, one item), and how many days ago it was seen; nil when never seen
function RL.MarketPrice(id)
  local realm = RouteLiteMarketDB and RouteLiteMarketDB.realms and RouteLiteMarketDB.realms[RL.MarketRealmKey()]
  local s = realm and realm.items and realm.items[tonumber(id) or id]
  local _, _, days = RL.MarketDecode(s)
  local last = days and days[#days]
  if not last then return nil end
  return last[5], RL.MarketDay() - last[1], days
end

-- 0.41.6: the typical price of the newest day that has one (full scans only), and how many days ago
function RL.MarketTypical(id)
  local _, _, days = RL.MarketPrice(id)
  for i = #(days or {}), 1, -1 do
    if days[i][7] then return days[i][7], RL.MarketDay() - days[i][1] end
  end
  return nil
end

function RL.MarketCount()
  local realm = RouteLiteMarketDB and RouteLiteMarketDB.realms and RouteLiteMarketDB.realms[RL.MarketRealmKey()]
  local n = 0
  for _ in pairs((realm and realm.items) or {}) do n = n + 1 end
  return n
end

-- ===== Reading the auction house =====
-- GetAuctionItemInfo("list", i) and C_AuctionHouse.GetReplicateItemInfo(i): name, texture, count, quality, canUse, level, levelColHeader, minBid, minIncrement,
-- buyoutPrice, bidAmount, highBidder, bidderFullName, owner, ownerFullName, saleStatus, itemId, hasAllInfo
local function ReadRow(i, acc, read)
  local name, _, count, quality, _, _, _, _, _, buyout, _, _, _, _, _, _, id = read(i)
  id, count, buyout = Readable(id), Readable(count), Readable(buyout)
  if not id or not buyout or buyout <= 0 then return end
  count = (count and count > 0) and count or 1
  local each = math.floor(buyout / count)
  if each <= 0 then return end
  local a = acc[id]
  if not a then a = { name = Readable(name), q = Readable(quality), price = each, n = 0, rows = {} }; acc[id] = a end
  if each < a.price then a.price = each end
  if not a.name or a.name == "" then a.name = Readable(name) end
  a.n = a.n + count
  if a.rows then a.rows[#a.rows + 1] = { each, count } end
end

-- 0.41.6: a "typical" price beside the cheapest one: what the cheapest quarter of all the units listed cost on average.
-- One cheap listing of 1 no longer sets the price alone; silly prices at the top of the list do not count either.
local TYPICAL_PART = 0.25
function RL.MarketTypicalOf(rows)
  if not rows or #rows == 0 then return nil end
  table.sort(rows, function(x, y) return x[1] < y[1] end)
  local total = 0
  for _, r in ipairs(rows) do total = total + r[2] end
  local want = math.max(1, math.ceil(total * TYPICAL_PART))
  local got, sum = 0, 0
  for _, r in ipairs(rows) do
    local take = math.min(r[2], want - got)
    got, sum = got + take, sum + take * r[1]
    if got >= want then break end
  end
  return got > 0 and math.floor(sum / got + 0.5) or nil
end

local function Commit(acc)
  local t, n = Now(), 0
  for id, a in pairs(acc) do RL.MarketRecord(id, a.name, a.q, a.price, a.n, t, RL.MarketTypicalOf(a.rows)); n = n + 1 end
  local realm = RL.MarketRealm()
  realm.lastSeen = t
  return n
end

local scan = nil      -- the full scan running: { wait, total, i, acc, first, read }
local ahOpen = false

-- 0.40.1: WoW Forever has the newer auction house (C_AuctionHouse, like the live game), not the old one: the full scan
-- is C_AuctionHouse.ReplicateItems and its rows start at 0. The old auction house is kept for other clients.
function RL.MarketModern() return type(C_AuctionHouse) == "table" and C_AuctionHouse.ReplicateItems ~= nil end

local function IsOpen()
  if ahOpen then return true end
  local f = rawget(_G, "AuctionHouseFrame") or rawget(_G, "AuctionFrame")
  return f ~= nil and f.IsShown ~= nil and f:IsShown() and true or false
end

local FULL_WAIT = 15 * 60       -- the game allows one full scan about every 15 minutes

function RL.MarketScanning() return scan ~= nil end

-- true, nil when a full scan can start now; false, why otherwise
function RL.MarketCanScan()
  if scan then return false, "a scan is running" end
  if not IsOpen() then return false, "open the auction house first" end
  if RL.MarketModern() then
    local last = RouteLiteMarketDB and RouteLiteMarketDB.lastAsk
    if last and Now() - last < FULL_WAIT then
      return false, ("next full scan in %d min"):format(math.ceil((FULL_WAIT - (Now() - last)) / 60))
    end
    return true
  end
  if not (QueryAuctionItems and CanSendAuctionQuery) then return false, "this game has no full scan" end
  local _, all = CanSendAuctionQuery()
  if not all then return false, "the game allows one full scan every 15 minutes or so" end
  return true
end

function RL.MarketScan()
  local can, why = RL.MarketCanScan()
  if not can then RL.Print("Can't read the auction house now: " .. why .. "."); return false end
  if RL.MarketCatScanning() then RL.MarketCatStop() end
  local this = { wait = true, acc = {}, started = Now() }
  scan = this
  RL.MarketRealm()
  RouteLiteMarketDB.lastAsk = Now()
  RL.Print("Market: scanning the whole auction house. The game may stop for a few seconds.")
  if RL.MarketModern() then
    C_AuctionHouse.ReplicateItems()
  else
    QueryAuctionItems("", nil, nil, 0, nil, nil, true, false, nil)
  end
  -- 0.40.3: the server may never answer (or answer "Internal auction error"): after a minute the scan gives up
  if C_Timer and C_Timer.After then
    C_Timer.After(60, function()
      if scan == this and this.wait and Now() - this.started >= 55 then RL.MarketScanFailed() end
    end)
  end
  RL.MarketChanged()
  return true
end

-- the full scan got no answer: say so, and offer the category scan, which uses ordinary searches
function RL.MarketScanFailed()
  if not (scan and scan.wait) then return end
  scan = nil
  RL.Print("The auction house didn't answer the full scan. Click \"Scan by category\" instead: it reads one category at a time.")
  RL.MarketChanged()
end

local function Finish()
  local n = Commit(scan.acc)
  local realm = RL.MarketRealm()
  realm.lastFull = Now()
  scan = nil
  RL.Print(("Market: scan done, %d item%s priced."):format(n, n == 1 and "" or "s"))
  RL.MarketChanged()
end

local function ScanStep()
  if not scan then return end
  local stop = math.min(scan.last, scan.i + BATCH - 1)
  for i = scan.i, stop do pcall(ReadRow, i, scan.acc, scan.read) end
  scan.i = stop + 1
  if scan.i <= scan.last then
    if C_Timer and C_Timer.After then C_Timer.After(0, ScanStep) else ScanStep() end
    return
  end
  Finish()
end

local function StartReading(first, last, read)
  scan.wait, scan.i, scan.last, scan.read = nil, first, last, read
  ScanStep()
end

-- the newer auction house: the full scan's answer
function RL.MarketReplicateUpdate()
  if not (scan and scan.wait) then return end
  local n = Readable(C_AuctionHouse.GetNumReplicateItems()) or 0
  StartReading(0, n - 1, C_AuctionHouse.GetReplicateItemInfo)
end

-- the newer auction house: every browse list you look at gives the cheapest price of each item
function RL.MarketBrowseUpdate()
  if scan or not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return end
  local acc = {}
  for _, r in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
    local key = type(r) == "table" and r.itemKey
    local id, price = key and Readable(key.itemID), Readable(r.minPrice)
    -- items with a suffix ("of the Bear") share an id: only the plain item is kept
    if id and price and price > 0 and (not key.itemSuffix or key.itemSuffix == 0) then
      local name, _, q = nil, nil, nil
      if GetItemInfo then name, _, q = GetItemInfo(id) end
      local a = acc[id]
      if not a or price < a.price then acc[id] = { name = name, q = q, price = price, n = Readable(r.totalQuantity) or 0 } end
    end
  end
  local n = Commit(acc)
  if RL.MarketCatNext then RL.MarketCatNext() end
  return n
end

-- ===== Scan by category (0.40.3) =====
-- An ordinary search of each category, page after page, like clicking them one by one. Slower than the full scan but
-- it works whenever searching works. Only the newer auction house (WoW Forever).
local CATS = { { 2, "Weapons" }, { 4, "Armor" }, { 1, "Containers" }, { 0, "Consumables" }, { 7, "Trade Goods" },
               { 6, "Ammo" }, { 9, "Recipes" }, { 12, "Quest Items" }, { 15, "Miscellaneous" } }
local cat = nil      -- { i, pages, asked }

function RL.MarketCatScanning() return cat ~= nil end
function RL.MarketCatStop() cat = nil; RL.MarketChanged() end

function RL.MarketCatCanScan()
  if scan or cat then return false, "a scan is running" end
  if not IsOpen() then return false, "open the auction house first" end
  if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then return false, "only on the newer auction house" end
  return true
end

local function CatAsk()
  if not cat then return end
  local c = CATS[cat.i]
  if not c then
    cat = nil
    RL.Print(("Market: category scan done, %d items priced."):format(RL.MarketCount()))
    RL.MarketChanged()
    return
  end
  cat.pages, cat.asked = 0, Now()
  local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
  local ok = pcall(C_AuctionHouse.SendBrowseQuery, { searchString = "", sorts = { { sortOrder = order, reverseSort = false } },
                                                      filters = {}, itemClassFilters = { { classID = c[1] } } })
  if not ok then cat.i = cat.i + 1; CatAsk(); return end
  local mine = cat
  local i = cat.i
  -- no answer within 15 seconds: on to the next category
  if C_Timer and C_Timer.After then
    C_Timer.After(15, function()
      if cat == mine and cat.i == i and Now() - (cat.asked or 0) >= 14 then cat.i = cat.i + 1; CatAsk() end
    end)
  end
  RL.MarketChanged()
end

function RL.MarketCatScan()
  local can, why = RL.MarketCatCanScan()
  if not can then RL.Print("Can't read the auction house now: " .. why .. "."); return false end
  cat = { i = 1 }
  RL.Print("Market: scanning the auction house category by category.")
  CatAsk()
  return true
end

-- after each list of results: more pages of this category, else the next category (a short pause between asks)
function RL.MarketCatNext()
  if not cat then return end
  local mine = cat
  local function step()
    if cat ~= mine then return end
    cat.asked = Now()
    local full = not C_AuctionHouse.HasFullBrowseResults or C_AuctionHouse.HasFullBrowseResults()
    if not full and cat.pages < 40 and C_AuctionHouse.RequestMoreBrowseResults then
      cat.pages = cat.pages + 1
      pcall(C_AuctionHouse.RequestMoreBrowseResults)
    else
      cat.i = cat.i + 1
      CatAsk()
    end
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.4, step) else step() end
end

function RL.MarketCatProgress()
  if not cat then return nil end
  local c = CATS[cat.i]
  return cat.i, #CATS, c and c[2] or ""
end

-- the old auction house: every list it shows (your own searches too) is read; a full scan is read in batches
function RL.MarketListUpdate()
  if not GetNumAuctionItems then return end
  local shown, total = GetNumAuctionItems("list")
  shown, total = Readable(shown) or 0, Readable(total) or 0
  local function read(i) return GetAuctionItemInfo("list", i) end
  if scan and scan.wait then StartReading(1, math.max(shown, 0), read); return end
  if scan then return end
  local acc = {}
  for i = 1, math.min(shown, 50) do pcall(ReadRow, i, acc, read) end
  Commit(acc)
end

-- ===== Tooltips =====
local pricedTip, pricedId, shiftAdded  -- 0.43.2: the tooltip RouteLite last added a price to, its item, Shift lines in
-- 0.42.1: what a stack is worth. The count of the stack under the mouse comes from the bag slot that owns the tooltip
-- (bag + slot -> C_Container), or the button's own count; the full stack size from GetItemInfo (8th value).
local function Num(v) v = tonumber(Readable(v)); return v end
function RL.MarketHoverCount(tip)
  local owner = tip and tip.GetOwner and select(2, pcall(tip.GetOwner, tip))
  if type(owner) ~= "table" then return nil end
  local bag, slot
  if owner.GetBagID then local ok, b = pcall(owner.GetBagID, owner); if ok then bag = Num(b) end end
  local name = owner.GetName and select(2, pcall(owner.GetName, owner))
  -- old bag buttons (ContainerFrame1Item3): the bag is the parent frame's id
  if bag == nil and type(name) == "string" and name:find("^ContainerFrame%d+Item%d+$") and owner.GetParent then
    local ok, p = pcall(owner.GetParent, owner)
    if ok and type(p) == "table" and p.GetID then local ok2, b = pcall(p.GetID, p); if ok2 then bag = Num(b) end end
  end
  if owner.GetID then local ok, sl = pcall(owner.GetID, owner); if ok then slot = Num(sl) end end
  if bag and slot and slot > 0 and C_Container and C_Container.GetContainerItemInfo then
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if ok and type(info) == "table" and Num(info.stackCount) then return Num(info.stackCount) end
  end
  return Num(owner.count)
end

function RL.MarketStackSize(id)
  local f = GetItemInfo or (C_Item and C_Item.GetItemInfo)
  if not f then return nil end
  local r = { pcall(f, id) }
  if not r[1] then return nil end
  local n = Num(r[9])
  if n and n > 1 then return n end
  return nil
end

local function Shift() return IsShiftKeyDown and IsShiftKeyDown() and true or false end

-- 0.43: Shift lines, at the latest scan price: the stack under the mouse, everything you own (bags + bank), a full
-- stack. { { left, right } }; nothing without Shift.
function RL.MarketStackLines(id, price, here, stack, shift, owned)
  local out = {}
  if not (shift and price) then return out end
  local seen = {}
  local function add(label, n)
    if not n or n < 2 or seen[n] then return end
    seen[n] = true
    out[#out + 1] = { label, Coins(price * n) }
  end
  if here then add(("AH x%d |cff9d9d9d(this stack)|r"):format(here), here) end
  if owned then add(("AH x%d |cff9d9d9d(all you own)|r"):format(owned), owned) end
  if stack then add(("AH x%d |cff9d9d9d(full stack)|r"):format(stack), stack) end
  return out
end

local function AddShiftLines(tip, id, price)
  local here = RL.MarketHoverCount(tip)
  local stack = RL.MarketStackSize(id)
  local owned
  if GetItemCount then local ok, n = pcall(GetItemCount, id, true); if ok then owned = Num(n) end end
  for _, l in ipairs(RL.MarketStackLines(id, price, here, stack, true, owned)) do
    if tip.AddDoubleLine then tip:AddDoubleLine(l[1], l[2], 1, 0.82, 0, 1, 1, 1)
    else tip:AddLine(l[1] .. "  " .. l[2], 1, 1, 1) end
  end
end

-- 0.43: one line, the price of the latest scan and how old it is. Hold Shift: what yours are worth at that price.
-- (The typical price and the week's low / high are in the RouteLite tab of the auction house.)
function RL.MarketTip(tip, id)
  if not (RL.HelperOn and RL.HelperOn("ahtips")) or not tip or not id then return end
  local price, age = RL.MarketPrice(id)
  if not price then return end
  pricedTip = tip
  local when = age <= 0 and "today" or (age == 1 and "yesterday" or (age .. " days ago"))
  if tip.AddDoubleLine then
    tip:AddDoubleLine(("AH |cff9d9d9d(%s)|r"):format(when), Coins(price), 1, 0.82, 0, 1, 1, 1)
  else
    tip:AddLine(("|cffffd100AH:|r %s |cff9d9d9d(%s)|r"):format(Coins(price), when), 1, 1, 1)
  end
  pricedId, shiftAdded = id, false
  if Shift() then shiftAdded = true; AddShiftLines(tip, id, price) end
  if tip.Show then tip:Show() end
end

-- 0.43.3: pressing Shift no longer asks the game to rebuild the tooltip (RefreshData): from an addon that broke the
-- game's own tooltip code ("Secret values are only allowed during untainted execution"), for units and items alike.
-- Instead the Shift lines are added to the item tooltip RouteLite priced, once, while it stays open.
function RL.MarketShiftRefresh(tip)
  if not (tip and tip == pricedTip and pricedId and not shiftAdded and tip.IsShown and tip:IsShown()) then return false end
  if not Shift() then return false end
  local price = RL.MarketPrice(pricedId)
  if not price then return false end
  shiftAdded = true
  AddShiftLines(tip, pricedId, price)
  if tip.Show then tip:Show() end
  return true
end

local function HookTooltips()
  -- pressing or letting go of Shift redraws the item tooltip, so the x5 / x10 lines come and go
  local mod = CreateFrame and CreateFrame("Frame")
  if mod and mod.RegisterEvent then
    pcall(mod.RegisterEvent, mod, "MODIFIER_STATE_CHANGED")
    mod:SetScript("OnEvent", function(_, _, key)
      if not (key == "LSHIFT" or key == "RSHIFT") then return end
      RL.MarketShiftRefresh(GameTooltip)
    end)
  end
  if GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnHide", function() pricedTip, pricedId, shiftAdded = nil, nil, false end)
  end
  local function FromLink(link) return RL.ItemIdFromLink and RL.ItemIdFromLink(link) end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tip, data)
      if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
      local id = type(data) == "table" and Readable(data.id)
      if not id and tip.GetItem then local _, link = tip:GetItem(); id = FromLink(link) end
      pcall(RL.MarketTip, tip, tonumber(id))
    end)
    return
  end
  if GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tip)
      local _, link = tip:GetItem()
      pcall(RL.MarketTip, tip, FromLink(link))
    end)
  end
end

-- ===== Selling: the sell box gets the cheapest price minus 1 copper =====
-- GetAuctionSellItemInfo(): name, texture, count, quality, canUse, price, pricePerUnit, stackCount, totalCount, itemID
function RL.MarketSellPrice(id, count)
  local price = RL.MarketPrice(id)
  if not price then return nil end
  local each = math.max(1, price - 1)
  count = (count and count > 0) and count or 1
  local buyout = each * count
  local bid = math.max(1, math.floor(buyout * 0.95))
  return bid, buyout, each
end

function RL.MarketSellFill()
  if not (RL.HelperOn and RL.HelperOn("ahsell")) or not GetAuctionSellItemInfo then return nil end
  local name, _, count, _, _, _, _, _, _, id = GetAuctionSellItemInfo()
  name, count, id = Readable(name), Readable(count), Readable(id)
  if not name then return nil end
  if not id and GetItemInfoInstant then id = GetItemInfoInstant(name) end
  local bid, buyout, each = RL.MarketSellPrice(id, count)
  if not bid then return nil end
  -- some clients price "per item" (priceType 1), the others per stack
  local perItem = AuctionFrameAuctions and AuctionFrameAuctions.priceType == 1
  if perItem then bid, buyout = math.max(1, math.floor(each * 0.95)), each end
  if MoneyInputFrame_SetCopper and StartPrice and BuyoutPrice then
    MoneyInputFrame_SetCopper(StartPrice, bid)
    MoneyInputFrame_SetCopper(BuyoutPrice, buyout)
  end
  return bid, buyout
end

-- ===== Copy box: text to select and copy with Ctrl+C (also used by the Professions window) =====
local box
function RL.CopyBox(title, text, hint)
  if not box then
    box = CreateFrame("Frame", "RouteLiteCopyBox", UIParent, "BackdropTemplate")
    box:SetSize(460, 150); box:SetPoint("CENTER", UIParent, "CENTER", 0, 120); box:SetFrameStrata("DIALOG")
    if RL.Style then RL.Style(box, 0.97) end
    box:SetMovable(true); box:EnableMouse(true); box:SetClampedToScreen(true); box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", box.StopMovingOrSizing)
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.title:SetPoint("TOPLEFT", 10, -8); box.title:SetWidth(400); box.title:SetJustifyH("LEFT")
    if RL.AddCloseX then RL.AddCloseX(box, function() box:Hide() end, "Close", "Closes this box.") end
    box.edit = CreateFrame("EditBox", "RouteLiteCopyBoxEdit", box, "InputBoxTemplate")
    box.edit:SetSize(430, 22); box.edit:SetPoint("TOPLEFT", 16, -34)
    box.edit:SetAutoFocus(false)
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    box.edit:SetScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
    -- the text can't be changed by typing: it comes back as it was, selected
    box.edit:SetScript("OnTextChanged", function(self, user)
      if user and box.text and self:GetText() ~= box.text then self:SetText(box.text); if self.HighlightText then self:HighlightText() end end
    end)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.hint:SetPoint("TOPLEFT", 12, -64); box.hint:SetWidth(436); box.hint:SetJustifyH("LEFT")
  end
  box.text = tostring(text or "")
  box.title:SetText(title or "Copy")
  box.edit:SetText(box.text)
  box.hint:SetText(hint or "The text is selected: press Ctrl+C to copy it, then paste it where you need it. Escape closes this box.")
  box:Show()
  if box.edit.SetFocus then box.edit:SetFocus() end
  if box.edit.HighlightText then box.edit:HighlightText() end
  return box
end

-- ===== Export (copy box) =====
-- "RLM1 realm" then one line per item: "id|name|q|d,o,h,l,c,n;..."
function RL.MarketExportText()
  local realm, key = RL.MarketRealm()
  local ids = {}
  for id in pairs(realm.items) do ids[#ids + 1] = id end
  table.sort(ids)
  local out, cut = { "RLM1 " .. key }, false
  for i, id in ipairs(ids) do
    if i > EXPORT_MAX then cut = true; break end
    out[#out + 1] = id .. "|" .. realm.items[id]
  end
  return table.concat(out, "\n"), #ids, cut
end

function RL.MarketExport()
  local text, n, cut = RL.MarketExportText()
  local hint = ("%d item%s. Press Ctrl+C, then in RouteLite-Market.html click Paste and press Ctrl+V."):format(n, n == 1 and "" or "s")
  if cut then hint = hint .. (" Only the first %d fit here: load the save file in the page for all of them."):format(EXPORT_MAX) end
  return RL.CopyBox("Market prices for the chart page", text, hint)
end

-- ===== The Market window =====
local function Ago(t)
  if not t then return "never" end
  local s = Now() - t
  if s < 120 then return "just now" end
  if s < 7200 then return math.floor(s / 60) .. " min ago" end
  if s < 172800 then return math.floor(s / 3600) .. " h ago" end
  return math.floor(s / 86400) .. " days ago"
end

-- the items whose price moved most over the days kept: { { id, name, first, last, pct } }
function RL.MarketMovers(n)
  local realm = RL.MarketRealm()
  local list = {}
  for id, s in pairs(realm.items) do
    local name, _, days = RL.MarketDecode(s)
    if days and #days >= 2 and days[1][2] > 0 then
      local first, last = days[1][2], days[#days][5]
      list[#list + 1] = { id = id, name = name ~= "" and name or ("item " .. id), first = first, last = last,
                          pct = (last - first) * 100 / first }
    end
  end
  table.sort(list, function(a, b)
    if math.abs(a.pct) ~= math.abs(b.pct) then return math.abs(a.pct) > math.abs(b.pct) end
    return a.id < b.id
  end)
  while #list > (n or 10) do table.remove(list) end
  return list
end

local function MarketLines()
  local realm, key = RL.MarketRealm()
  local lines = {}
  lines[#lines + 1] = { text = ("|cffffd100%s|r: %d item%s priced."):format(key, RL.MarketCount(), RL.MarketCount() == 1 and "" or "s"),
                        right = "|cff9d9d9dlast full scan: " .. Ago(realm.lastFull) .. "|r" }
  local can, why = RL.MarketCanScan()
  lines[#lines + 1] = {
    text = scan and "|cff40ff40Scanning the auction house...|r" or "Scan the whole auction house",
    right = can and "|cff40ff40click|r" or ("|cff9d9d9d" .. (why or "") .. "|r"),
    onClick = function() if RL.MarketCanScan() then RL.MarketScan() end end,
    tip = { "Full scan", "Reads every auction at once and keeps today's price of each item. The game allows it about every 15 minutes, with the auction house open. Every page you look at is read too, without a scan." },
  }
  local ccan, cwhy = RL.MarketCatCanScan()
  local ci, cn, cname = RL.MarketCatProgress()
  lines[#lines + 1] = {
    text = ci and ("|cff40ff40Scanning by category: %s (%d/%d)...|r"):format(cname, ci, cn) or "Scan by category",
    right = ccan and "|cff40ff40click|r" or ("|cff9d9d9d" .. (cwhy or "") .. "|r"),
    onClick = function() if RL.MarketCatCanScan() then RL.MarketCatScan() end end,
    tip = { "Scan by category", "Searches each category of the auction house, page after page, like clicking them yourself. Slower than the full scan, but it works whenever searching works." },
  }
  lines[#lines + 1] = {
    text = "Charts: every item's week", right = "|cff40ff40click|r",
    onClick = function() if RL.MarketChartOpen then RL.MarketChartOpen() end end,
    tip = { "Charts", "A window with every item you priced: search it, click one for a chart of its last 7 days. The same is in the RouteLite tab at the bottom of the auction house." },
  }
  lines[#lines + 1] = {
    text = "Export the prices (copy box)", right = "|cff9d9d9dfor the chart page|r",
    onClick = function() RL.MarketExport() end,
    tip = { "Export", "Opens a box with the prices as text. Copy it and paste it into RouteLite-Market.html. The page can also read your save file directly: see the next line." },
  }
  lines[#lines + 1] = {
    text = "|cff9d9d9dCharts: open RouteLite-Market.html and load SavedVariables\\RouteLite.lua|r",
    tip = { "The chart page", "RouteLite-Market.html comes with RouteLite. Open it in your browser, click Load file and pick WTF\\Account\\(your account)\\SavedVariables\\RouteLite.lua. The game writes that file when you log out or type /reload. Nothing is uploaded: the page reads it on your computer." },
  }
  -- 0.51.1: what Forever changed, for gold (GearInfo.lua, Forever Gear Database)
  lines[#lines + 1] = {
    text = "Forever items on the auction house", right = "|cff40ff40click|r",
    onClick = function() if RL.ForeverMarketOpen then RL.ForeverMarketOpen() end end,
    tip = { "Forever items", "The items new or changed in Forever that you have a price for, dearest first. Most players still price them from Classic memory." },
  }
  lines[#lines + 1] = {
    text = "Forever crafts for your professions", right = "|cff40ff40click|r",
    onClick = function() if RL.ForeverCraftOpen then RL.ForeverCraftOpen() end end,
    tip = { "Forever crafts", "What your professions can make that is new or changed in Forever, with its auction house price when you have one." },
  }
  local movers = RL.MarketMovers(10)
  if #movers > 0 then
    lines[#lines + 1] = { text = "|cffffd100Biggest moves this week|r" }
    for _, m in ipairs(movers) do
      local col = m.pct >= 0 and "|cff40ff40+" or "|cffff5050"
      lines[#lines + 1] = { text = m.name, right = ("%s  %s%d%%|r"):format(Coins(m.last), col, math.floor(m.pct + 0.5)),
                            onClick = function() if RL.MarketChartOpen then RL.MarketChartOpen(m.id) end end }
    end
  end
  lines[#lines + 1] = { text = "|cff9d9d9dPrices on tooltips and the sell box: Menu > Helpers.|r" }
  return lines
end

function RL.MarketOpen()
  if RL.WindowOpen then return RL.WindowOpen("market", "Market (auction house prices)", MarketLines) end
end

-- /rlite market [scan|export]
function RL.MarketCommand(arg)
  arg = (arg or ""):lower()
  if arg == "scan" then return RL.MarketScan() end
  if arg == "export" then return RL.MarketExport() end
  if arg == "category" or arg == "cat" then return RL.MarketCatScan() end
  if arg == "tab" then return RL.MarketTabDebug and RL.MarketTabDebug() end
  if arg == "chart" or arg == "charts" then return RL.MarketChartOpen and RL.MarketChartOpen() end
  return RL.MarketOpen()
end

-- anything changed: the Market window and the RouteLite tab of the auction house follow (MarketChart.lua)
function RL.MarketChanged()
  if RL.WindowRefresh then RL.WindowRefresh("market") end
  if RL.MarketViewRefresh then RL.MarketViewRefresh() end
end

local ev = CreateFrame("Frame")
-- each event on its own: a client that does not know one (Forever has no AUCTION_ITEM_LIST_UPDATE) just skips it
for _, e in ipairs({ "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE", "AUCTION_HOUSE_SHOW_ERROR",
                     "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
if not RL.MarketModern() then
  pcall(ev.RegisterEvent, ev, "AUCTION_ITEM_LIST_UPDATE")
  pcall(ev.RegisterEvent, ev, "NEW_AUCTION_UPDATE")
end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    HookTooltips()
  elseif e == "REPLICATE_ITEM_LIST_UPDATE" then
    pcall(RL.MarketReplicateUpdate)
  elseif e == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    pcall(RL.MarketBrowseUpdate)
  elseif e == "AUCTION_ITEM_LIST_UPDATE" then
    pcall(RL.MarketListUpdate)
  elseif e == "AUCTION_HOUSE_SHOW_ERROR" then
    -- "Internal auction error" while the full scan waits: the server refused it
    if scan and scan.wait then RL.MarketScanFailed() end
  elseif e == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if scan or cat then scan, cat = nil, nil; RL.Print("Market: the auction house closed, the scan stopped.") end
    RL.MarketChanged()
  elseif e == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
    -- 0.41.1: a moment later, so the game's auction house window has finished building its own tabs; an error is
    -- said in chat (once) instead of being lost
    local function setup()
      if not RL.MarketTabSetup then return end
      local ok, err = pcall(RL.MarketTabSetup)
      if not ok and not RL.marketTabErr then
        RL.marketTabErr = true
        RL.Print("Market: the RouteLite tab could not be added: " .. tostring(err) .. " (/rlite market tab for details)")
      end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.1, setup) else setup() end
    RL.MarketChanged()
  elseif e == "NEW_AUCTION_UPDATE" then
    pcall(RL.MarketSellFill)
  end
end)
