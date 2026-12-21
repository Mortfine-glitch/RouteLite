-- AH Charts: the prices come from Auctionator's own scans. This file finds them and turns each item into the same
-- list of days RouteLite's Market uses: { day, first, highest, lowest, last, listed }.
-- Nothing is copied from Auctionator (All Rights Reserved): it is only read, as it sits in the game's memory.
--
-- What Auctionator keeps (read, not documented by Auctionator, so every step below is guarded):
--   AUCTIONATOR_PRICE_DATABASE = { __dbversion = n, [realm] = { [key] = { m = last price, h = { [day] = highest },
--                                   l = { [day] = lowest }, a = { [day] = how many listed } } } }
--   * realm: the realm name, no faction. On newer clients a realm may be saved as one packed string (CBOR) until
--     Auctionator unpacks it.
--   * key: the item ID as text ("2770"), "g:<id>:<item level>" for gear (also kept under the plain ID) and "p:<species>"
--     for pets (skipped here).
--   * day: days since 1 Jan 2020 (local time). About 21 days are kept.
--   * prices in copper, for one item. "h" is the highest cheapest-buyout seen that day, "l" the lowest (only kept when
--     it differs), "m" the newest scan's cheapest buyout.
local _, GF = ...
GF.Charts = GF.Charts or {}
local NS = GF.Charts      -- AH Charts, merged into Gold Farm & Calculator 1.6.0 (its own namespace, unchanged)
NS.DAYS_MAX = 21

local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end
local function Now() return (time and time()) or 0 end
NS.Now = Now
function NS.Print(msg) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Gold Farm & Calc|r Charts: " .. tostring(msg)) else print("Gold Farm & Calc Charts: " .. tostring(msg)) end end

function NS.DB()
  GoldFarmCalcCharts = type(GoldFarmCalcCharts) == "table" and GoldFarmCalcCharts or {}
  GoldFarmCalcCharts.names = type(GoldFarmCalcCharts.names) == "table" and GoldFarmCalcCharts.names or {}
  return GoldFarmCalcCharts
end

-- ===== Coins (the game's own gold, silver and copper icons) =====
local ICON = { g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
               c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
function NS.Coins(c)
  c = math.floor(tonumber(c) or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. ICON.g end
  if s > 0 then t[#t + 1] = s .. ICON.s end
  if k > 0 or #t == 0 then t[#t + 1] = k .. ICON.c end
  return table.concat(t, " ")
end
function NS.CoinParts(c)
  c = math.floor(tonumber(c) or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  return g > 0 and (g .. ICON.g) or "", s > 0 and (s .. ICON.s) or "",
         (k > 0 or (g == 0 and s == 0)) and (k .. ICON.c) or ""
end

-- ===== Days =====
local day0
local function Day0()
  if not day0 then
    local ok, t = pcall(time, { year = 2020, month = 1, day = 1, hour = 0 })
    day0 = (ok and type(t) == "number") and t or 1577836800
  end
  return day0
end
-- Auctionator's day number -> the day number used for labels (days since 1970, like RouteLite)
function NS.UnixDay(aday) return math.floor((Day0() + aday * 86400 + 43200) / 86400) end
function NS.Today() return math.floor((Now() - Day0()) / 86400) end      -- Auctionator's day number for today

-- ===== Is Auctionator here? =====
local function AddOnCall(name, ...)
  local f = (C_AddOns and C_AddOns[name]) or rawget(_G, name)
  if not f then return nil end
  local ok, a, b, c, d, e = pcall(f, ...)
  if ok then return a, b, c, d, e end
end
-- "ok" | "missing" (not installed) | "off" (installed, not turned on or not loaded)
function NS.AtrState()
  if type(rawget(_G, "Auctionator")) == "table" or type(rawget(_G, "AUCTIONATOR_PRICE_DATABASE")) == "table" then return "ok" end
  if AddOnCall("IsAddOnLoaded", "Auctionator") then return "ok" end
  local name, _, _, _, reason = AddOnCall("GetAddOnInfo", "Auctionator")
  if not name or reason == "MISSING" then return "missing" end
  return "off"
end

-- ===== The realm's prices =====
local unpacked = { src = nil, tbl = nil }
local function Unpack(v)
  if type(v) == "table" then return v end
  if type(v) ~= "string" then return nil end
  if unpacked.src == v then return unpacked.tbl end
  local t
  if C_EncodingUtil and C_EncodingUtil.DeserializeCBOR then
    local ok, r = pcall(C_EncodingUtil.DeserializeCBOR, v)
    if ok and type(r) == "table" then t = r end
  end
  unpacked.src, unpacked.tbl = v, t
  return t
end
NS.Unpack = Unpack

local function LooksLikePrices(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for k, e in pairs(t) do
    if type(e) == "table" and type(e.h) == "table" then return true end
    if type(e) == "string" then return true end        -- packed entries: let the item reader try
    n = n + 1
    if n > 20 then break end
  end
  return next(t) == nil
end

function NS.RealmNames()
  local out, seen = {}, {}
  local function add(s) if type(s) == "string" and s ~= "" and not seen[s] then seen[s] = true; out[#out + 1] = s end end
  local atr = rawget(_G, "Auctionator")
  if type(atr) == "table" and type(atr.Variables) == "table" and atr.Variables.GetConnectedRealmRoot then
    local ok, r = pcall(atr.Variables.GetConnectedRealmRoot); if ok then add(r) end
  end
  if GetRealmName then local ok, r = pcall(GetRealmName); if ok then add(r) end end
  if GetNormalizedRealmName then local ok, r = pcall(GetNormalizedRealmName); if ok then add(r) end end
  return out
end

-- the table of this realm's items, and where it came from (realm name, or "Auctionator" for its live copy)
function NS.PriceTable()
  local atr = rawget(_G, "Auctionator")
  local live = type(atr) == "table" and type(atr.Database) == "table" and rawget(atr.Database, "db") or nil
  if type(live) == "table" and next(live) and LooksLikePrices(live) then return live, "Auctionator" end
  local root = rawget(_G, "AUCTIONATOR_PRICE_DATABASE")
  if type(root) ~= "table" then return nil end
  for _, name in ipairs(NS.RealmNames()) do
    local t = Unpack(root[name])
    if t and LooksLikePrices(t) then return t, name end
  end
  -- no realm by that name (a renamed or connected realm): the realm with the most items
  local best, bestName, bestN = nil, nil, 0
  for name, v in pairs(root) do
    if type(name) == "string" and not name:find("^__") then
      local t = Unpack(v)
      if t and LooksLikePrices(t) then
        local n = 0
        for _ in pairs(t) do n = n + 1 end
        if n > bestN then best, bestName, bestN = t, name, n end
      end
    end
  end
  return best, bestName
end

local function At(t, k)
  if type(t) ~= "table" then return nil end
  local v = t[k]
  if v == nil then v = t[tostring(k)] end
  if v == nil then v = t[tonumber(k)] end
  return tonumber(v)
end

-- one Auctionator entry -> days oldest first: { unixDay, first, highest, lowest, last, listed, aday = n }
function NS.DaysOf(e)
  if type(e) == "string" then e = Unpack(e) end
  if type(e) ~= "table" or type(e.h) ~= "table" then return nil end
  local days = {}
  for k, hi in pairs(e.h) do
    local ad = tonumber(k)
    hi = tonumber(hi)
    if ad and hi and hi > 0 then
      local lo = At(e.l, k) or hi
      if lo <= 0 then lo = hi end
      days[#days + 1] = { NS.UnixDay(ad), hi, math.max(hi, lo), math.min(hi, lo), hi, At(e.a, k) or 0, aday = ad }
    end
  end
  table.sort(days, function(a, b) return a.aday < b.aday end)
  -- the newest day ends on the newest scan's price; each day opens on the day before's price (for the candles)
  local last, m = days[#days], tonumber(e.m)
  if last and m and m > 0 then
    last[5] = m
    if m > last[3] then last[3] = m end
    if m < last[4] then last[4] = m end
  end
  for i, d in ipairs(days) do d[2] = days[i - 1] and days[i - 1][5] or d[5] end
  while #days > NS.DAYS_MAX do table.remove(days, 1) end
  return days
end

-- ===== Item names (Auctionator keeps none: asked from the game, kept in GoldFarmCalcCharts.names) =====
local QMAX = 7
function NS.NameOf(id)
  local s = NS.DB().names[id]
  if type(s) == "string" then
    local name, q = s:match("^(.-)|(%d+)$")
    if name and name ~= "" then return name, tonumber(q) end
  end
  local cached = not (C_Item and C_Item.IsItemDataCachedByID) or C_Item.IsItemDataCachedByID(id)
  if cached then
    local ok, n, _, q = pcall(GetItemInfo, id)
    if ok and type(n) == "string" and n ~= "" then
      q = tonumber(q) or 1
      if q < 0 or q > QMAX then q = 1 end
      NS.DB().names[id] = n:gsub("|", "") .. "|" .. q
      return n, q
    end
  end
  return nil
end

local queue, queued, asking = {}, {}, false
-- names are asked only while a chart is on screen (1.6.0: was every 0.25 s until all were known, charts open or not)
function NS.AnyShown() return NS.ViewsShown and NS.ViewsShown() or false end
local function AskSome()
  if not NS.AnyShown() then asking = false; return end
  local n = 0
  while #queue > 0 and n < 20 do
    local id = table.remove(queue)
    if not NS.NameOf(id) then
      if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) else pcall(GetItemInfo, id) end
      if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
        pcall(C_AuctionHouse.GetItemKeyInfo, { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 })
      end
      n = n + 1
    end
  end
  if #queue > 0 and C_Timer and C_Timer.After then C_Timer.After(0.5, AskSome) else asking = false end
end
function NS.AskResume()
  if asking or #queue == 0 then return end
  asking = true; if C_Timer and C_Timer.After then C_Timer.After(0, AskSome) else AskSome() end
end
function NS.AskName(id, first)
  if queued[id] then return end
  queued[id] = true
  if first then queue[#queue + 1] = id else table.insert(queue, 1, id) end     -- shown rows first (asked from the end)
  if not asking then asking = true; if C_Timer and C_Timer.After then C_Timer.After(0, AskSome) else AskSome() end end
end
function NS.NameQueueSize() return #queue end

-- names that arrive later: one redraw half a second after the last one
local nameWait = false
local function NameArrived(id, info)
  id = tonumber(id)
  if not (id and queued[id]) then return end
  if type(info) == "table" and type(info.itemName) == "string" and info.itemName ~= "" then
    NS.DB().names[id] = info.itemName:gsub("|", "") .. "|" .. (tonumber(info.quality) or 1)
  end
  local name, q = NS.NameOf(id)
  if not name then return end
  queued[id] = nil
  local it = NS.ById and NS.ById(id)
  if it then it.name, it.q, it.noname = name, q or 1, nil end
  if nameWait or not NS.AnyShown() then return end
  nameWait = true
  local function later() nameWait = false; if NS.Refresh then NS.Refresh() end end
  if C_Timer and C_Timer.After then C_Timer.After(1, later) else later() end
end

-- ===== Every item, ready for the list =====
NS.dirty = true
local data, dataFrom, builtAt, byId = nil, nil, 0, {}
local WEEK = 7

function NS.Data()
  if data and not NS.dirty then return data, dataFrom end
  NS.dirty = false
  data, builtAt, byId = {}, Now(), {}
  local t, from = NS.PriceTable()
  dataFrom = from
  local instant = rawget(_G, "GetItemInfoInstant") or (C_Item and C_Item.GetItemInfoInstant)
  for key, e in pairs(t or {}) do
    local id = type(key) == "number" and key or (type(key) == "string" and key:match("^%d+$") and tonumber(key)) or nil
    local days = id and NS.DaysOf(e)
    if days and #days > 0 then
      local name, q = NS.NameOf(id)
      local cls, sub
      if instant then local ok, _, _, _, _, _, c, sc = pcall(instant, id); if ok then cls, sub = c, sc end end
      -- the moves: this week only (Auctionator keeps three); from the middle price of the days before, so one odd
      -- cheap day does not make +400%
      local wk = {}
      for i = math.max(1, #days - WEEK + 1), #days do wk[#wk + 1] = days[i] end
      local first, last = wk[1][5], wk[#wk][5]
      local prev = {}
      for i = 1, #wk - 1 do prev[#prev + 1] = wk[i][5] end
      table.sort(prev)
      local base = #prev > 0 and prev[math.floor((#prev + 1) / 2)] or first
      local pct = (#wk > 1 and base > 0) and (last - base) * 100 / base or 0
      local listed = {}
      for _, d in ipairs(wk) do listed[#listed + 1] = d[6] or 0 end
      table.sort(listed)
      local midListed = listed[math.floor((#listed + 1) / 2)] or 0
      local thin = (#wk < 3 and "new") or (midListed < 3 and "rare") or (math.abs(pct) >= 300 and "spike") or nil
      data[#data + 1] = { id = id, name = name or ("item " .. id), noname = not name or nil, q = q or 1, days = days, week = wk,
                          cls = cls, sub = sub, last = last, pct = pct, thin = thin,
                          seen = NS.Today() - days[#days].aday }
      byId[id] = data[#data]
    end
  end
  return data, dataFrom
end
function NS.Find(id) NS.Data(); return byId[tonumber(id) or id] end
function NS.ById(id) return data and byId[id] or nil end
-- how many days ago the newest price was seen, over every item (nil when none)
function NS.NewestAgo()
  local best
  for _, it in ipairs(NS.Data()) do if not best or it.seen < best then best = it.seen end end
  return best
end

-- ===== Export: the same text as RouteLite's ("RLM1 realm", then "id|name|q|d,o,h,l,c,n;..."), for the chart page =====
local EXPORT_MAX = 6000
function NS.ExportText()
  local list, from = NS.Data()
  local ids = {}
  for _, it in ipairs(list) do ids[#ids + 1] = it end
  table.sort(ids, function(a, b) return a.id < b.id end)
  local out, cut = { "RLM1 " .. tostring(from or "Auctionator") }, false
  for i, it in ipairs(ids) do
    if i > EXPORT_MAX then cut = true; break end
    local parts = {}
    for k, d in ipairs(it.days) do parts[k] = table.concat({ d[1], d[2], d[3], d[4], d[5], d[6] }, ",") end
    out[#out + 1] = it.id .. "|" .. tostring(it.name):gsub("[|;]", " ") .. "|" .. (it.q or 1) .. "|" .. table.concat(parts, ";")
  end
  return table.concat(out, "\n"), #ids, cut
end

local box
function NS.CopyBox(title, text, hint)
  if not box then
    box = CreateFrame("Frame", "GoldFarmCalcChartsCopyBox", UIParent, "BackdropTemplate")
    box:SetSize(460, 150); box:SetPoint("CENTER", UIParent, "CENTER", 0, 120); box:SetFrameStrata("DIALOG")
    NS.Style(box)
    box:SetMovable(true); box:EnableMouse(true); box:SetClampedToScreen(true); box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", box.StopMovingOrSizing)
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.title:SetPoint("TOPLEFT", 10, -8); box.title:SetWidth(400); box.title:SetJustifyH("LEFT")
    NS.CloseX(box, function() box:Hide() end)
    box.edit = CreateFrame("EditBox", "GoldFarmCalcChartsCopyBoxEdit", box, "InputBoxTemplate")
    box.edit:SetSize(430, 22); box.edit:SetPoint("TOPLEFT", 16, -34)
    box.edit:SetAutoFocus(false)
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    box.edit:SetScript("OnEditFocusGained", function(self) if self.HighlightText then self:HighlightText() end end)
    box.edit:SetScript("OnTextChanged", function(self, user)
      if user and box.text and self:GetText() ~= box.text then self:SetText(box.text); if self.HighlightText then self:HighlightText() end end
    end)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.hint:SetPoint("TOPLEFT", 12, -64); box.hint:SetWidth(436); box.hint:SetJustifyH("LEFT")
  end
  box.text = tostring(text or "")
  box.title:SetText(title or "Copy")
  box.edit:SetText(box.text)
  box.hint:SetText(hint or "Press Ctrl+C to copy. Escape closes this box.")
  box:Show()
  if box.edit.SetFocus then box.edit:SetFocus() end
  if box.edit.HighlightText then box.edit:HighlightText() end
  return box
end

function NS.Export()
  local text, n, cut = NS.ExportText()
  local hint = ("%d item%s. Press Ctrl+C, then in RouteLite-Market.html click Paste and press Ctrl+V."):format(n, n == 1 and "" or "s")
  if cut then hint = hint .. (" Only the first %d fit here."):format(EXPORT_MAX) end
  return NS.CopyBox("Auctionator prices for the chart page", text, hint)
end

-- ===== Window look: dark, thin brown edge (RouteLite's default look), and its small "x" =====
function NS.Style(f)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.05, 0.04, 0.97)
    f:SetBackdropBorderColor(0.29, 0.25, 0.19, 1)
  end
end
function NS.Tip(frame, title, body)
  frame:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(title, 1, 0.82, 0)
    if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
function NS.CloseX(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16); b:SetPoint("TOPRIGHT", -4, -4)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", 0, 0); b.label:SetText("x"); b.label:SetTextColor(0.85, 0.75, 0.5)
  b:SetScript("OnClick", onClick)
  NS.Tip(b, "Close")
  parent.closeX = b
  return b
end

-- ===== Events: names, and fresh prices after Auctionator scans =====
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GET_ITEM_INFO_RECEIVED", "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
local hooked = false
function NS.HookAuctionator()
  if hooked then return true end
  local atr = rawget(_G, "Auctionator")
  local api = type(atr) == "table" and type(atr.API) == "table" and atr.API.v1
  if type(api) == "table" and api.RegisterForDBUpdate then
    hooked = pcall(api.RegisterForDBUpdate, "GoldFarmCalc Charts", function() NS.dirty = true; if NS.Refresh and NS.AnyShown() then NS.Refresh() end end)
  end
  return hooked
end
ev:SetScript("OnEvent", function(_, e, a1, a2)
  if e == "GET_ITEM_INFO_RECEIVED" then NameArrived(a1)
  elseif e == "ITEM_KEY_ITEM_INFO_RECEIVED" then
    local info
    if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
      local ok, r = pcall(C_AuctionHouse.GetItemKeyInfo, { itemID = tonumber(a1) or 0, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 })
      if ok then info = r end
    end
    NameArrived(a1, info)
  elseif e == "PLAYER_LOGIN" then
    NS.DB()
    NS.HookAuctionator()
    if NS.OldAddonOn and NS.OldAddonOn() and not NS.DB().toldOld then
      NS.DB().toldOld = true
      NS.Print("AH Charts is now part of Gold Farm (Menu > Tools > Charts). You can turn the old AH Charts addon off; until then it keeps /ahc and its own auction house tab.")
    end
  else
    -- the auction house opened or closed: Auctionator may have scanned since
    NS.HookAuctionator()
    NS.dirty = true
    if NS.Refresh and C_Timer and C_Timer.After then C_Timer.After(1, function() if NS.AnyShown() then NS.Refresh() end end) end
    if e == "AUCTION_HOUSE_SHOW" and NS.TabSetup and not (NS.OldAddonOn and NS.OldAddonOn()) then
      local function setup() pcall(NS.TabSetup) end
      if C_Timer and C_Timer.After then C_Timer.After(0, setup) else setup() end
    end
  end
end)
