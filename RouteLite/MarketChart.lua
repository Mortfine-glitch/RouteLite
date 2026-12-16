-- Market charts (0.41): every item RouteLite priced, with a search box and a sparkline of its week, and the item's
-- last 7 days as a table (0.41.4: lowest, highest and last cheapest buyout, change, how many were listed). Shown in a
-- "RouteLite" tab at the bottom of the auction house window (with the scan buttons), and in a window of its own
-- (Menu > Market > Charts, or /rlite market chart). Drawn with plain textures: no web page needed.
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local DAYS = 7
local ROWH = 16
local LISTW = 320
local SPARKW = 48
local views = {}           -- every view built (the tab and the window), refreshed together
function RL.MarketViewsForTest() return views end
local data, dirty, builtAt = nil, true, -1

local function Coins(c) return RL.MarketCoins and RL.MarketCoins(c) or tostring(c) end
local QCOL = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80" }

local function DayLabel(d)
  if type(date) == "function" then
    local ok, s = pcall(date, "!%b %d", d * 86400)
    if ok and type(s) == "string" then return s end
  end
  return "day " .. (d % 1000)
end

-- every priced item of this realm, decoded once until the prices change
function RL.MarketViewData()
  if data and not dirty and builtAt == (RL.marketVersion or 0) then return data end
  data, dirty, builtAt = {}, false, RL.marketVersion or 0
  local realm = RL.MarketRealm and RL.MarketRealm()
  for id, s in pairs((realm and realm.items) or {}) do
    local name, q, days = RL.MarketDecode(s)
    if days and #days > 0 then
      local first, last = days[1][2], days[#days][5]
      local cls, sub
      local instant = rawget(_G, "GetItemInfoInstant") or (C_Item and C_Item.GetItemInfoInstant)
      if instant then local _, _, _, _, _, c, sc = instant(id); cls, sub = c, sc end
      -- 0.41.3: a scan row whose item the game had not loaded yet came without a name: take it from the game now
      -- when it knows the item (and keep it), else the row asks for it when shown
      local known = true
      if (not name or name == "") then
        local cached = not (C_Item and C_Item.IsItemDataCachedByID) or C_Item.IsItemDataCachedByID(id)
        local n, qq
        if cached and GetItemInfo then n, _, qq = GetItemInfo(id) end
        -- 0.54.1: items the game has no name for yet (Forever's own items, like 254034): the auction house knows it
        if (not n or n == "") and C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
          local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 })
          if ok and type(info) == "table" and type(info.itemName) == "string" and info.itemName ~= "" then
            n, qq = info.itemName, info.quality
          end
        end
        if n and n ~= "" then
          name, q = n, qq or q
          realm.items[id] = RL.MarketEncode(name, q, days)
        else
          known = false
        end
      end
      -- 0.54.1: the change is from the middle price of the days before (one odd cheap day no longer makes +400%)
      local prev = {}
      for i = 1, #days - 1 do prev[#prev + 1] = days[i][5] end
      table.sort(prev)
      local base = #prev > 0 and prev[math.floor((#prev + 1) / 2)] or first
      local pct = (#days > 1 and base > 0) and (last - base) * 100 / base or 0
      local listed = {}
      for _, d in ipairs(days) do listed[#listed + 1] = d[6] or 0 end
      table.sort(listed)
      local midListed = listed[math.floor((#listed + 1) / 2)] or 0
      -- too little to trust the change: under 3 days (new), usually under 3 listed (rare), or a jump of 300% or more (spike)
      local thin = (#days < 3 and "new") or (midListed < 3 and "rare") or (math.abs(pct) >= 300 and "spike") or nil
      data[#data + 1] = { id = id, name = known and name or ("item " .. id), noname = not known or nil, q = q or 1, days = days,
                          cls = cls, sub = sub, last = last, pct = pct, thin = thin,
                          weekPct = (#days > 1 and first > 0) and (last - first) * 100 / first or 0 }
    end
  end
  return data
end

local SORTS = {
  name = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end,
  moves = function(a, b)
    local x, y = (a.thin or a.noname) and -1 or math.abs(a.pct), (b.thin or b.noname) and -1 or math.abs(b.pct)
    if x ~= y then return x > y end
    return a.name < b.name
  end,
  price = function(a, b) if a.last ~= b.last then return a.last > b.last end return a.name < b.name end,
}

-- 0.41.2: categories, as the auction house sorts items (item class, and for trade goods their kind)
local CATS = {
  { "All items" },
  { "Weapons", 2 }, { "Armor", 4 }, { "Containers", 1 }, { "Consumables", 0 },
  { "Trade Goods (all)", 7 },
  { "   Metal and Stone (ore, bars)", 7, 7 }, { "   Herbs", 7, 9 }, { "   Cloth", 7, 5 }, { "   Leather", 7, 6 },
  { "   Elemental", 7, 10 }, { "   Enchanting", 7, 12 }, { "   Meat", 7, 8 }, { "   Parts and devices", 7, 1 },
  { "Ammo", 6 }, { "Recipes", 9 }, { "Reagents", 5 }, { "Quest Items", 12 }, { "Miscellaneous", 15 },
}
RL.MarketCats = CATS

local function InCat(it, cat)
  local c = CATS[cat or 1]
  if not c or not c[2] then return true end
  if it.cls ~= c[2] then return false end
  if c[3] and not (it.sub == c[3] or (c[3] == 1 and (it.sub == 2 or it.sub == 3))) then return false end
  return true
end

-- the list a view shows: its search text, category and sort
function RL.MarketViewList(text, sort, cat)
  local out = {}
  text = (text or ""):lower()
  for _, it in ipairs(RL.MarketViewData()) do
    if (text == "" or it.name:lower():find(text, 1, true) or tostring(it.id) == text) and InCat(it, cat) then out[#out + 1] = it end
  end
  table.sort(out, SORTS[sort] or SORTS.name)
  return out
end

local function Find(id)
  for _, it in ipairs(RL.MarketViewData()) do if it.id == id then return it end end
  return nil
end

-- ===== One view: scans on top, the list on the left, the chart on the right =====
local function Tex(parent, r, g, b, a)
  local t = parent:CreateTexture(nil, "ARTWORK")
  if t.SetColorTexture then t:SetColorTexture(r, g, b, a or 1) else t:SetTexture(r, g, b, a or 1) end
  return t
end

local function Text(parent, font, w, justify)
  local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  if w then f:SetWidth(w) end
  f:SetJustifyH(justify or "LEFT"); f:SetWordWrap(false)
  return f
end

-- 0.41.4: a tiny line of an item's last prices, one point per day, newest on the right. Lines where the game has them
-- (CreateLine), dots otherwise. Green when the week went up, red when it went down.
function RL.MarketSpark(f, it)
  f.segs = f.segs or {}
  local days = it and it.days or {}
  local n = #days
  local lo, hi = math.huge, 0
  for _, d in ipairs(days) do lo = math.min(lo, d[5]); hi = math.max(hi, d[5]) end
  local W, H = SPARKW, ROWH - 4
  local r, g, b = 0.15, 0.76, 0.5
  if it and it.pct < 0 then r, g, b = 0.94, 0.33, 0.31 end
  local function P(i)
    local d = days[i]
    local x = (DAYS - n + i - 1) * W / (DAYS - 1)
    local y = hi > lo and (d[5] - lo) / (hi - lo) * (H - 2) + 1 or H / 2
    return x, y
  end
  local lines = f.CreateLine ~= nil
  for i = 1, DAYS do
    local t = f.segs[i]
    if not t then
      if lines then t = f:CreateLine(nil, "ARTWORK"); if t.SetThickness then t:SetThickness(1.5) end
      else t = f:CreateTexture(nil, "ARTWORK"); t:SetSize(3, 3) end
      f.segs[i] = t
    end
    local show
    if lines then
      show = i < n
      if show then
        local x1, y1 = P(i); local x2, y2 = P(i + 1)
        t:SetStartPoint("BOTTOMLEFT", f, x1, y1); t:SetEndPoint("BOTTOMLEFT", f, x2, y2)
      end
    else
      show = i <= n and n > 1
      if show then local x, y = P(i); t:ClearAllPoints(); t:SetPoint("CENTER", f, "BOTTOMLEFT", x, y) end
    end
    if show then
      if t.SetColorTexture then t:SetColorTexture(r, g, b, 1) else t:SetVertexColor(r, g, b, 1) end
      t:Show()
    else
      t:Hide()
    end
  end
end

-- ===== Chart styles and options (the switches under the chart, and Settings > Market) =====
-- 0.54: four styles, the price line first (the clean mockup); the ticker card is gone, its numbers are now the header
local STYLES = { "line", "range", "candle", "table" }
local STYLE_LABEL = { line = "Line", range = "Range", candle = "Candle", table = "Table" }
local STYLE_TIP = { line = "The last price of each day, joined up.", range = "Each day's lowest to highest price, and its last price.",
                    candle = "Each day's first, last, lowest and highest price.", table = "The days one under the other, with every number." }
function RL.MarketChartStyle()
  local s = RouteLiteDB and RouteLiteDB.chartStyle
  return STYLE_LABEL[s or ""] and s or "line"
end
function RL.MarketChartStyleLabel() return STYLE_LABEL[RL.MarketChartStyle()] end
-- listed bars and the low-high band are off unless asked for (Settings > Market); the average line is on
function RL.MarketChartOn(k)
  local db = RouteLiteDB or {}
  if k == "vol" then return db.chartVol == true end
  if k == "avg" then return db.chartAvg ~= false end
  if k == "band" then return db.chartBand == true end
  return false
end
function RL.MarketChartDays() return (RouteLiteDB and RouteLiteDB.chartDays == 3) and 3 or DAYS end
local function RedrawAll()
  for _, v in ipairs(views) do RL.MarketViewDraw(v) end
  if RL.SettingsRefresh then RL.SettingsRefresh() end
end
function RL.MarketChartSet(k, val)
  RouteLiteDB = RouteLiteDB or {}
  if k == "style" then RouteLiteDB.chartStyle = (STYLE_LABEL[val or ""] and val ~= "line") and val or nil
  elseif k == "days" then RouteLiteDB.chartDays = (val == 3) and 3 or nil end
  RedrawAll()
end
function RL.MarketChartOpt(k)
  RouteLiteDB = RouteLiteDB or {}
  local db = RouteLiteDB
  if k == "style" then
    local cur, nxt = RL.MarketChartStyle(), STYLES[1]
    for i, s in ipairs(STYLES) do if s == cur then nxt = STYLES[i % #STYLES + 1] end end
    db.chartStyle = (nxt ~= "line") and nxt or nil
  elseif k == "vol" then db.chartVol = (not RL.MarketChartOn("vol")) or nil
  elseif k == "avg" then if RL.MarketChartOn("avg") then db.chartAvg = false else db.chartAvg = nil end
  elseif k == "band" then db.chartBand = (not RL.MarketChartOn("band")) or nil
  elseif k == "days" then db.chartDays = (RL.MarketChartDays() == DAYS) and 3 or nil end
  RedrawAll()
end

-- ===== 0.54: the clean view. One bar on top (search, sort, category, scan status, Scan), the list with its prices in
-- gold / silver / copper columns, the item's price once (big), one quiet line of numbers, the chart, and small switches
-- under it (style, days, Export). Mockup "Market window: clean", Jacob's go.
local FLAT_BG = { 0.08, 0.07, 0.06 }
local FLAT_ON = { 0.23, 0.19, 0.12 }
local function Flat(parent, text, w, fn, tipTitle, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 20)
  b.bg = Tex(b, FLAT_BG[1], FLAT_BG[2], FLAT_BG[3], 1); b.bg:SetAllPoints(b)
  local edges = { { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                  { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }
  for _, e in ipairs(edges) do
    local t = Tex(b, 0.29, 0.25, 0.19, 1)
    t:SetPoint(e[1], b, e[1], 0, 0); t:SetPoint(e[2], b, e[2], 0, 0)
    if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
  end
  b.label = Text(b, "GameFontHighlightSmall", w - 8, "CENTER"); b.label:SetPoint("CENTER", 0, 0)
  b.SetText = function(self, s) self.label:SetText(s) end
  b.GetText = function(self) return self.label:GetText() end
  b.SetOn = function(self, on)
    self.on = on and true or false
    local c = on and FLAT_ON or FLAT_BG
    if self.bg.SetColorTexture then self.bg:SetColorTexture(c[1], c[2], c[3], 1) end
    if self.label.SetTextColor then
      if on then self.label:SetTextColor(1, 0.82, 0) else self.label:SetTextColor(0.66, 0.62, 0.53) end
    end
  end
  b:SetText(text)
  b:SetScript("OnClick", fn)
  b:SetScript("OnEnter", function(self)
    if self.bg.SetColorTexture and not self.on then self.bg:SetColorTexture(0.16, 0.13, 0.09, 1) end
    if tipTitle and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(tipTitle, 1, 0.82, 0)
      if tip then GameTooltip:AddLine(tip, 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self)
    self:SetOn(self.on)
    if GameTooltip then GameTooltip:Hide() end
  end)
  b:SetOn(false)
  return b
end
RL.MarketFlatButton = Flat

local SORT_ORDER = { "name", "moves", "price" }
local SORT_LABEL = { name = "Sort: A-Z", moves = "Sort: moves", price = "Sort: price" }
function RL.MarketViewSort(v, key)
  if not key then
    for i, s in ipairs(SORT_ORDER) do if s == v.sort then key = SORT_ORDER[i % #SORT_ORDER + 1] end end
  end
  v.sort = SORT_LABEL[key or ""] and key or "name"; v.offset = 0
  RL.MarketViewDraw(v)
end

-- the one Scan button: a full scan when the game allows it, else a scan by category; Stop while that runs.
-- Right-click: always by category.
function RL.MarketScanClick(button)
  if RL.MarketCatScanning() then RL.MarketCatStop(); return "stop" end
  if RL.MarketScanning() then return "busy" end
  if button ~= "RightButton" and RL.MarketCanScan() then RL.MarketScan(); return "full" end
  RL.MarketCatScan(); return "cat"
end

-- the change shown in the list: grey when small; "new" (under 3 days), "rare" (usually under 3 listed) or "spike" (300%
-- or more) when there is too little to trust it. Those go last when sorting by moves.
function RL.MarketMoveText(it)
  if not it then return "" end
  if it.thin then return "|cff7fb8e0" .. (it.thin == true and "new" or it.thin) .. "|r" end
  local p = math.floor(math.abs(it.pct) + 0.5) * (it.pct < 0 and -1 or 1)
  local col = math.abs(it.pct) < 5 and "|cff6f6858" or (it.pct > 0 and "|cff7ee07e" or "|cffe07a6a")
  return ("%s%s%d%%|r"):format(col, p > 0 and "+" or "", p)
end

-- a price cut in three: gold, silver and copper, each with its icon, empty when not needed
local ICON = { g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
               c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
function RL.MarketCoinParts(c)
  c = math.floor(tonumber(c) or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  return g > 0 and (g .. ICON.g) or "", s > 0 and (s .. ICON.s) or "",
         (k > 0 or (g == 0 and s == 0)) and (k .. ICON.c) or ""
end

function RL.MarketSparkOn() return RouteLiteDB and RouteLiteDB.marketSpark == true or false end

local function BuildView(parent, w, h, withScans)
  local v = { frame = parent, w = w, h = h, offset = 0, sort = "name", search = "" }
  local top = 6
  -- the bar on top
  v.edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  v.edit:SetSize(150, 20); v.edit:SetPoint("TOPLEFT", 16, -top)
  v.edit:SetAutoFocus(false)
  v.edit:SetScript("OnTextChanged", function(self) v.search = self:GetText() or ""; v.offset = 0; RL.MarketViewDraw(v) end)
  v.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  if RL.AddTooltip then RL.AddTooltip(v.edit, "Search", "Type part of an item's name (or its ID).") end
  v.sortBtn = Flat(parent, "Sort: A-Z", 100, function() RL.MarketViewSort(v) end, "Sort",
    "Click to change: by name, biggest moves of the week first, or most expensive first.")
  v.sortBtn:SetPoint("TOPLEFT", 172, -top)
  v.catSel = 1
  v.catBtn = Flat(parent, "All items  v", 150, function() RL.MarketCatMenu(v) end, "Category",
    "Show one kind of item only: weapons, armor, ore and bars, herbs, cloth, leather...")
  v.catBtn:SetPoint("TOPLEFT", 278, -top)
  if withScans then
    v.scan = Flat(parent, "Scan", 70, function(_, button) RL.MarketScanClick(button) end, "Scan",
      "Reads the auction house. A full scan when the game allows it (about every 15 minutes), else category by category. Right-click: by category. Click again to stop.")
    if v.scan.RegisterForClicks then v.scan:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    v.scan:SetPoint("TOPRIGHT", -10, -top)
    v.status = Text(parent, "GameFontHighlightSmall", w - 440 - 90, "RIGHT")
    v.status:SetPoint("TOPRIGHT", -88, -top - 4)
  end
  v.bar = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.bar:SetSize(w - 16, 1); v.bar:SetPoint("TOPLEFT", 8, -(top + 26))
  local bodyTop = top + 30
  -- the list
  local listTop = bodyTop + 4
  v.nrows = math.max(5, math.floor((h - listTop - 22) / ROWH))
  v.rows = {}
  for i = 1, v.nrows do
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(LISTW, ROWH); b:SetPoint("TOPLEFT", 10, -listTop - (i - 1) * ROWH)
    b.stripe = Tex(b, 1, 1, 1, 0.03); b.stripe:SetAllPoints(b); b.stripe:SetShown(i % 2 == 0)
    b.hl = Tex(b, 1, 0.82, 0, 0.16); b.hl:SetAllPoints(b); b.hl:Hide()
    b.text = Text(b, "GameFontHighlightSmall", LISTW - 164); b.text:SetPoint("LEFT", 4, 0)
    b.spark = CreateFrame("Frame", nil, b); b.spark:SetSize(SPARKW, ROWH - 4); b.spark:SetPoint("RIGHT", -160, 0)
    b.cg = Text(b, "GameFontHighlightSmall", 46, "RIGHT"); b.cg:SetPoint("RIGHT", -108, 0)
    b.cs = Text(b, "GameFontHighlightSmall", 32, "RIGHT"); b.cs:SetPoint("RIGHT", -76, 0)
    b.cc = Text(b, "GameFontHighlightSmall", 32, "RIGHT"); b.cc:SetPoint("RIGHT", -44, 0)
    b.pct = Text(b, "GameFontHighlightSmall", 40, "RIGHT"); b.pct:SetPoint("RIGHT", -2, 0)
    b:SetScript("OnClick", function(self) if self.id then v.sel = self.id; RL.MarketViewDraw(v) end end)
    v.rows[i] = b
  end
  v.split = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.split:SetSize(1, h - bodyTop - 4)
  v.split:SetPoint("TOPLEFT", LISTW + 16, -bodyTop)
  v.count = Text(parent, "GameFontHighlightSmall", LISTW)
  v.count:SetPoint("BOTTOMLEFT", 12, 6)
  parent:EnableMouseWheel(true)
  parent:SetScript("OnMouseWheel", function(_, delta)
    v.offset = math.max(0, v.offset - delta * 3)
    RL.MarketViewDraw(v)
  end)

  -- the item: name, price once and big, its change, one quiet line of numbers
  local cx, cw = LISTW + 30, w - LISTW - 40
  v.cx, v.cw = cx, cw
  v.name = Text(parent, "GameFontNormalLarge", cw); v.name:SetPoint("TOPLEFT", cx, -(bodyTop + 6))
  v.price = Text(parent, "GameFontNormalHuge"); v.price:SetPoint("TOPLEFT", cx, -(bodyTop + 30))
  v.change = Text(parent, "GameFontHighlight", 200); v.change:SetPoint("BOTTOMLEFT", v.price, "BOTTOMRIGHT", 14, 1)
  v.stats = Text(parent, "GameFontHighlightSmall", cw); v.stats:SetPoint("TOPLEFT", cx, -(bodyTop + 60))
  local chartTop = bodyTop + 84
  local ROWT = 24
  -- the day by day table (style "Table")
  v.cols = { { "Day", 0, 0.20, "LEFT" }, { "Lowest", 0.20, 0.38 }, { "Last", 0.38, 0.56 }, { "Typical", 0.56, 0.74 },
             { "Change", 0.74, 0.88 }, { "Listed", 0.88, 1 } }
  v.head = {}
  for k, c in ipairs(v.cols) do
    local f = Text(parent, "GameFontNormalSmall", (c[3] - c[2]) * cw - 4, c[4] or "RIGHT")
    f:SetPoint("TOPLEFT", cx + c[2] * cw, -chartTop); f:SetText(c[1])
    v.head[k] = f
  end
  v.headLine = Tex(parent, 1, 0.82, 0, 0.35); v.headLine:SetSize(cw, 1)
  v.headLine:SetPoint("TOPLEFT", cx, -(chartTop + 16))
  v.slots = {}
  for i = 1, DAYS do
    local y = chartTop + 20 + (i - 1) * ROWT
    local s = { cells = {} }
    s.stripe = Tex(parent, 1, 1, 1, 0.04); s.stripe:SetSize(cw, ROWT - 2)
    s.stripe:SetPoint("TOPLEFT", cx, -y); s.stripe:SetShown(i % 2 == 0)
    for k, c in ipairs(v.cols) do
      local f = Text(parent, "GameFontHighlightSmall", (c[3] - c[2]) * cw - 4, c[4] or "RIGHT")
      f:SetPoint("TOPLEFT", cx + c[2] * cw + 2, -(y + 6))
      s.cells[k] = f
    end
    s.hit = CreateFrame("Button", nil, parent)
    s.hit:SetSize(cw, ROWT); s.hit:SetPoint("TOPLEFT", cx, -y)
    s.hit:SetScript("OnEnter", function(self)
      local d = self.d
      if not (d and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(DayLabel(d[1]), 1, 0.82, 0)
      GameTooltip:AddDoubleLine("First", Coins(d[2]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Highest", Coins(d[3]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Lowest", Coins(d[4]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Last", Coins(d[5]), 1, 1, 1, 1, 1, 1)
      if d[7] then GameTooltip:AddDoubleLine("Typical", Coins(d[7]), 1, 1, 1, 1, 1, 1) end
      GameTooltip:AddDoubleLine("Listed", tostring(d[6]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddLine("Typical: what the cheapest quarter of everything listed cost on average (full scan only).", 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end)
    s.hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    v.slots[i] = s
  end
  v.empty = Text(parent, "GameFontHighlight", cw, "CENTER")
  v.empty:SetPoint("TOPLEFT", cx, -(chartTop + 60))
  -- the drawn chart
  v.gh = math.max(120, h - chartTop - 40)
  v.gw = cw
  v.gf = CreateFrame("Frame", nil, parent)
  v.gf:SetPoint("TOPLEFT", cx, -chartTop); v.gf:SetSize(cw, v.gh)
  v.pool = { tex = {}, line = {}, text = {}, hit = {} }
  -- the switches under it: style, days, Export
  v.foot = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.foot:SetSize(cw, 1); v.foot:SetPoint("BOTTOMLEFT", cx, 32)
  v.opt = {}
  local ox = cx
  for _, s in ipairs(STYLES) do
    local b = Flat(parent, STYLE_LABEL[s], 56, function() RL.MarketChartSet("style", s) end, "Chart style", STYLE_TIP[s])
    b:SetPoint("BOTTOMLEFT", ox, 6)
    v.opt[s] = b
    ox = ox + 56
  end
  ox = ox + 10
  for _, n in ipairs({ 3, DAYS }) do
    local b = Flat(parent, n .. "d", 36, function() RL.MarketChartSet("days", n) end, "Days shown",
      n == DAYS and "The whole week." or "Only the last 3 days.")
    b:SetPoint("BOTTOMLEFT", ox, 6)
    v.opt["d" .. n] = b
    ox = ox + 36
  end
  v.export = Flat(parent, "Export", 62, function() RL.MarketExport() end, "Export",
    "The prices as text, to paste into RouteLite-Market.html.")
  v.export:SetPoint("BOTTOMRIGHT", -10, 6)
  views[#views + 1] = v
  return v
end

local function Pool(v, kind)
  local p = v.pool[kind]
  p.n = (p.n or 0) + 1
  local o = p[p.n]
  if not o then
    if kind == "tex" then o = v.gf:CreateTexture(nil, "ARTWORK")
    elseif kind == "line" then o = v.gf.CreateLine and v.gf:CreateLine(nil, "ARTWORK") or nil
    elseif kind == "text" then o = Text(v.gf, "GameFontHighlightSmall", 90)
    elseif kind == "hit" then
      o = CreateFrame("Button", nil, v.gf)
      o:SetScript("OnEnter", function(self)
        local d = self.d
        if not (d and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(DayLabel(d[1]), 1, 0.82, 0)
        GameTooltip:AddDoubleLine("Lowest", Coins(d[4]), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("Highest", Coins(d[3]), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("Last", Coins(d[5]), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("Listed", tostring(d[6]), 1, 1, 1, 1, 1, 1)
        GameTooltip:Show()
      end)
      o:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    if not o then p.n = p.n - 1; return nil end
    p[p.n] = o
  end
  if o.ClearAllPoints and kind ~= "line" then o:ClearAllPoints() end
  o:Show()
  return o
end
local function PoolReset(v)
  for _, p in pairs(v.pool) do
    for i = 1, #p do p[i]:Hide() end
    p.n = 0
  end
end
local function Rect(v, x, y, w, h, r, g, b, a)
  local t = Pool(v, "tex")
  if t.SetColorTexture then t:SetColorTexture(r, g, b, a or 1) else t:SetTexture(r, g, b, a or 1) end
  t:SetSize(math.max(1, w), math.max(1, h)); t:SetPoint("BOTTOMLEFT", v.gf, "BOTTOMLEFT", x, y)
  return t
end
local function Seg(v, x1, y1, x2, y2, r, g, b, a, thick)
  local l = Pool(v, "line")
  if not l then return nil end                         -- old client: the dots alone
  if l.SetThickness then l:SetThickness(thick or 2) end
  l:SetStartPoint("BOTTOMLEFT", v.gf, x1, y1); l:SetEndPoint("BOTTOMLEFT", v.gf, x2, y2)
  if l.SetColorTexture then l:SetColorTexture(r, g, b, a or 1) end
  return l
end
local function Label(v, s, x, y, justify, r, g, b)
  local t = Pool(v, "text")
  t:SetJustifyH(justify or "LEFT"); t:SetText(s); t:SetTextColor(r or 0.62, g or 0.62, b or 0.62)
  t:SetPoint("BOTTOMLEFT", v.gf, "BOTTOMLEFT", x, y)
  return t
end

-- draws the item's days in the chosen style on v.gf
local function DayShort(d, n)
  if n <= 7 and type(date) == "function" then
    local ok, s = pcall(date, "!%a", d * 86400)
    if ok and type(s) == "string" then return s end
  end
  return DayLabel(d)
end

-- draws the item's days in the chosen style on v.gf: three light price lines with their prices on the left, the day
-- names under, a dot per day, a faint fill under the price line, the average as a dashed line
local function DrawGraph(v, it, style)
  PoolReset(v)
  local all = it and it.days or {}
  local n0 = math.min(#all, RL.MarketChartDays())
  if n0 == 0 or style == "table" then v.gf:Hide(); return end
  v.gf:Show()
  local days = {}
  for i = #all - n0 + 1, #all do days[#days + 1] = all[i] end
  local n, W, H = #days, v.gw, v.gh
  local L, B = 58, 18
  local volH = RL.MarketChartOn("vol") and 28 or 0
  local top = H - 6
  local bot = B + volH + 6
  local lo, hi, sum = math.huge, 0, 0
  for _, d in ipairs(days) do lo = math.min(lo, d[4], d[5]); hi = math.max(hi, d[3], d[5]); sum = sum + d[5] end
  if hi <= lo then hi = lo + 1 end
  local pad = (hi - lo) * 0.08
  lo, hi = math.max(0, lo - pad), hi + pad
  local function Y(p) return bot + (p - lo) / (hi - lo) * (top - bot) end
  local step = (W - L) / n
  local function X(i) return L + (i - 0.5) * step end
  local up = (it.weekPct or it.pct or 0) >= 0
  local r, g, b = 0.49, 0.88, 0.49
  if not up then r, g, b = 0.88, 0.48, 0.42 end
  for k = 0, 2 do
    local p = lo + (hi - lo) * (0.15 + k * 0.35)
    Rect(v, L, Y(p), W - L, 1, 1, 1, 1, 0.07)
    Label(v, Coins(math.floor(p)), 0, Y(p) - 6, "LEFT")
  end
  if volH > 0 then
    local mx = 1
    for _, d in ipairs(days) do mx = math.max(mx, d[6] or 0) end
    for i, d in ipairs(days) do
      local h = math.max(1, (d[6] or 0) / mx * (volH - 2))
      Rect(v, X(i) - step * 0.22, B + 2, step * 0.44, h, 0.55, 0.45, 0.25, 0.55)
    end
  end
  for i, d in ipairs(days) do
    Label(v, DayShort(d[1], n), X(i) - 45, 2, "CENTER")
    local x = X(i)
    if style == "line" and RL.MarketChartOn("band") then
      Rect(v, x - step * 0.3, Y(d[4]), step * 0.6, Y(d[3]) - Y(d[4]), 0.79, 0.64, 0.15, 0.16)
    elseif style == "range" then
      Rect(v, x - 4, Y(d[4]), 8, Y(d[3]) - Y(d[4]), 0.55, 0.45, 0.25, 0.9)
      local prev = days[i - 1] and days[i - 1][5] or d[2]
      local gg = d[5] >= prev
      Rect(v, x - 4, Y(d[5]) - 4, 8, 8, gg and 0.49 or 0.88, gg and 0.88 or 0.48, gg and 0.49 or 0.42, 1)
    elseif style == "candle" then
      local o, c = d[2], d[5]
      local gg = c >= o
      local r1, g1, b1 = gg and 0.49 or 0.88, gg and 0.88 or 0.48, gg and 0.49 or 0.42
      Rect(v, x - 1, Y(d[4]), 2, Y(d[3]) - Y(d[4]), r1, g1, b1, 1)
      Rect(v, x - step * 0.2, Y(math.min(o, c)), step * 0.4, math.max(2, math.abs(Y(o) - Y(c))), r1, g1, b1, 1)
    end
    local hb = Pool(v, "hit")
    hb.d = d; hb:SetSize(step, top - B); hb:SetPoint("BOTTOMLEFT", v.gf, "BOTTOMLEFT", x - step / 2, B)
  end
  if style == "line" then
    -- the faint fill under the line: thin columns from the bottom up to the line
    for i = 1, n - 1 do
      local x1, y1, x2, y2 = X(i), Y(days[i][5]), X(i + 1), Y(days[i + 1][5])
      local cols = math.max(1, math.floor((x2 - x1) / 6))
      for c = 0, cols - 1 do
        local f = (c + 0.5) / cols
        local yy = y1 + (y2 - y1) * f
        Rect(v, x1 + c * (x2 - x1) / cols, bot, (x2 - x1) / cols, yy - bot, r, g, b, 0.10)
      end
    end
    for i = 1, n do
      local x, y = X(i), Y(days[i][5])
      if i < n then Seg(v, x, y, X(i + 1), Y(days[i + 1][5]), r, g, b, 1, 2) end
      Rect(v, x - 3, y - 3, 6, 6, r, g, b, 1)
    end
  end
  if RL.MarketChartOn("avg") then
    local avg = sum / n
    for x = L, W - 8, 12 do Rect(v, x, Y(avg), 7, 1, 0.79, 0.64, 0.15, 0.7) end
    Label(v, "avg", W - 60, Y(avg) + 3, "RIGHT", 0.79, 0.64, 0.15)
  end
end

-- the numbers of the days shown: lowest, highest, average of the last prices, listed on the last day
function RL.MarketViewStats(it)
  local days = it and it.days or {}
  local n0 = math.min(#days, RL.MarketChartDays())
  local lo, hi, sum = math.huge, 0, 0
  for i = #days - n0 + 1, #days do local d = days[i]; lo = math.min(lo, d[4]); hi = math.max(hi, d[3]); sum = sum + d[5] end
  if n0 == 0 then return nil end
  return lo, hi, math.floor(sum / n0), days[#days][6] or 0
end

local function DrawChart(v, it)
  local style = RL.MarketChartStyle()
  local show = it ~= nil and style == "table"
  if v.opt then
    for _, s in ipairs(STYLES) do if v.opt[s] then v.opt[s]:SetOn(s == style) end end
    if v.opt.d3 then v.opt.d3:SetOn(RL.MarketChartDays() == 3); v.opt["d" .. DAYS]:SetOn(RL.MarketChartDays() == DAYS) end
  end
  if v.gf then DrawGraph(v, it, style) end
  for _, f in ipairs(v.head) do f:SetShown(show) end
  v.headLine:SetShown(show)
  local days = it and it.days or {}
  if not it then
    v.name:SetText(""); v.price:SetText(""); v.change:SetText(""); v.stats:SetText("")
    v.empty:SetText(#RL.MarketViewData() == 0 and "|cff9d9d9dNo prices yet: scan the auction house, or browse a few lists.|r"
      or "|cff9d9d9dClick an item on the left for its week.|r")
  else
    v.empty:SetText("")
    v.name:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
    v.price:SetText(Coins(it.last))
    if #days > 1 then
      local wp = it.weekPct or it.pct
      local col = wp >= 0 and "|cff7ee07e+" or "|cffe07a6a"
      v.change:SetText(("%s%.1f%%|r |cff9d9d9d%s|r"):format(col, wp, #days >= DAYS and "this week" or ("over " .. #days .. " days")))
    else
      v.change:SetText("|cff9d9d9done day so far|r")
    end
    local lo, hi, avg, listed = RL.MarketViewStats(it)
    v.stats:SetText(("|cff9d9d9dLow|r %s  |cff6f6858.|r  |cff9d9d9dHigh|r %s  |cff6f6858.|r  |cff9d9d9dAvg|r %s  |cff6f6858.|r  %d |cff9d9d9dlisted now|r")
      :format(Coins(lo), Coins(hi), Coins(avg), listed))
  end
  local first = math.max(0, #days - RL.MarketChartDays())
  for i, s in ipairs(v.slots) do
    local d = show and days[first + i] or nil
    s.hit.d = d
    if d then
      local prev = days[first + i - 1]
      local base = prev and prev[5] or d[2]
      local pct = base > 0 and (d[5] - base) * 100 / base or 0
      local cc = pct > 0.05 and "|cff7ee07e+" or (pct < -0.05 and "|cffe07a6a" or "|cff9d9d9d")
      s.cells[1]:SetText(DayLabel(d[1])); s.cells[2]:SetText(Coins(d[4])); s.cells[3]:SetText(Coins(d[5]))
      s.cells[4]:SetText(d[7] and Coins(d[7]) or "|cff9d9d9d-|r"); s.cells[5]:SetText(("%s%.1f%%|r"):format(cc, pct)); s.cells[6]:SetText(tostring(d[6]))
      s.stripe:SetShown(i % 2 == 0)
    else
      for _, f in ipairs(s.cells) do f:SetText("") end
      s.stripe:Hide()
    end
  end
end

-- the category list, opened under the category button
local catMenu
function RL.MarketCatMenu(v)
  if not catMenu then
    catMenu = CreateFrame("Frame", "RouteLiteMarketCats", UIParent, "BackdropTemplate")
    catMenu:SetFrameStrata("TOOLTIP")
    if RL.Style then RL.Style(catMenu, 0.97) end
    catMenu:SetSize(230, 12 + #CATS * 18)
    catMenu.rows = {}
    for i, c in ipairs(CATS) do
      local b = CreateFrame("Button", nil, catMenu)
      b:SetSize(214, 18); b:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 18)
      b.text = Text(b, "GameFontHighlightSmall", 210); b.text:SetPoint("LEFT", 2, 0); b.text:SetText(c[1])
      b.hl = Tex(b, 1, 0.82, 0, 0.15); b.hl:SetAllPoints(b); b.hl:Hide()
      b:SetScript("OnEnter", function(self) self.hl:Show() end)
      b:SetScript("OnLeave", function(self) self.hl:Hide() end)
      b:SetScript("OnClick", function()
        local view = catMenu.view
        catMenu:Hide()
        if view then view.catSel = i; view.offset = 0; RL.MarketViewDraw(view) end
      end)
      catMenu.rows[i] = b
    end
  end
  if catMenu:IsShown() and catMenu.view == v then catMenu:Hide(); return end
  catMenu.view = v
  catMenu:ClearAllPoints()
  catMenu:SetPoint("TOPLEFT", v.catBtn, "BOTTOMLEFT", 0, -2)
  for i, b in ipairs(catMenu.rows) do b.text:SetText((i == v.catSel and "|cffffd100" or "") .. CATS[i][1] .. (i == v.catSel and "|r" or "")) end
  catMenu:Show()
  return catMenu
end

function RL.MarketViewDraw(v)
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (v and v.frame and v.frame:IsShown()) then return end
  if v.catBtn then v.catBtn:SetText((CATS[v.catSel or 1][1]:gsub("^%s+", "")) .. "  v") end
  if v.sortBtn then v.sortBtn:SetText(SORT_LABEL[v.sort] or SORT_LABEL.name) end
  if v.status then
    local realm = RL.MarketRealm()
    local t = realm.lastFull
    local now = time and time() or 0
    local ago = t and ("scanned " .. math.floor((now - t) / 60) .. " min ago") or "never scanned"
    local ci, cn, cname = RL.MarketCatProgress()
    local can, why = RL.MarketCanScan()
    local wait = (not can) and tostring(why or ""):match("in (%d+ min)")
    local tail
    if RL.MarketScanning() then tail = "|cff7ee07efull scan running...|r"
    elseif ci then tail = ("|cff7ee07e%s (%d/%d)...|r"):format(cname, ci, cn)
    elseif wait then tail = "full scan in " .. wait
    else tail = "full scan ready" end
    v.status:SetText(("|cff9d9d9d%d items  .  %s  .  %s|r"):format(RL.MarketCount(), ago, tail))
    v.scan:SetText(ci and "Stop" or "Scan")
    if v.scan.SetEnabled then v.scan:SetEnabled(not RL.MarketScanning()) end
  end
  local spark = RL.MarketSparkOn()
  local list = RL.MarketViewList(v.search, v.sort, v.catSel)
  local maxOff = math.max(0, #list - v.nrows)
  if v.offset > maxOff then v.offset = maxOff end
  for i, b in ipairs(v.rows) do
    local it = list[i + v.offset]
    b.id = it and it.id or nil
    if it then
      if it.noname then RL.MarketAskName(it.id) end
      b.text:SetWidth(LISTW - 164 - (spark and SPARKW + 4 or 0))
      b.text:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
      local g, s, c = RL.MarketCoinParts(it.last)
      b.cg:SetText(g); b.cs:SetText(s); b.cc:SetText(c)
      b.pct:SetText(#it.days > 1 and RL.MarketMoveText(it) or RL.MarketMoveText({ thin = true }))
      RL.MarketSpark(b.spark, spark and it or nil)
      b.spark:SetShown(spark)
      if b.hl then b.hl:SetShown(it.id == v.sel) end
      b:Show()
    else
      b.text:SetText(""); b.cg:SetText(""); b.cs:SetText(""); b.cc:SetText(""); b.pct:SetText("")
      RL.MarketSpark(b.spark, nil)
      if b.hl then b.hl:Hide() end
    end
  end
  local all = #RL.MarketViewData()
  local bad = (RL.MarketCount and RL.MarketCount() or all) - all
  v.count:SetText(("|cff9d9d9d%d of %d items  .  wheel to scroll%s|r"):format(#list, all,
    bad > 0 and ("  |cffff6060(" .. bad .. " unreadable)|r") or ""))
  DrawChart(v, v.sel and Find(v.sel) or nil)
end

-- 0.41.3: names the game sends later (GET_ITEM_INFO_RECEIVED): one redraw half a second after the last one comes in
local asked, nameWait = {}, false
function RL.MarketAskName(id)
  if asked[id] then return end
  asked[id] = true
  if C_AuctionHouse and C_AuctionHouse.GetItemKeyInfo then
    pcall(C_AuctionHouse.GetItemKeyInfo, { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 })
  end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id)
  elseif GetItemInfo then GetItemInfo(id) end
end
local nameEv = CreateFrame("Frame")
pcall(nameEv.RegisterEvent, nameEv, "GET_ITEM_INFO_RECEIVED")
pcall(nameEv.RegisterEvent, nameEv, "ITEM_KEY_ITEM_INFO_RECEIVED")      -- 0.54.1: names the auction house sends
nameEv:SetScript("OnEvent", function(_, _, id)
  if not (id and asked[id]) or nameWait then return end
  nameWait = true
  local function later() nameWait = false; asked = {}; RL.MarketViewRefresh() end
  if C_Timer and C_Timer.After then C_Timer.After(0.5, later) else later() end
end)

local drawErr
function RL.MarketViewRefresh()
  dirty = true
  for _, v in ipairs(views) do
    local ok, err = pcall(RL.MarketViewDraw, v)
    if not ok and not drawErr then drawErr = true; RL.Print("Market: drawing the list failed: " .. tostring(err)) end
  end
end

-- ===== The RouteLite tab at the bottom of the auction house =====
-- With LibAHTab (Auctionator brings it) the tab goes through it, so both addons' tabs line up. Without it, RouteLite
-- does the same thing itself: the game's own display is cleared while the RouteLite tab is open, and comes back as soon
-- as another tab is clicked.
local tabView, tabBtn

function RL.MarketTabSelect()
  local ah = rawget(_G, "AuctionHouseFrame")
  if not (ah and tabView) then return end
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  if lib and lib.DoesIDExist and lib:DoesIDExist("RouteLite") then lib:SetSelected("RouteLite"); return end
  if ah.SetDisplayMode then pcall(ah.SetDisplayMode, ah, {}) end
  ah.displayMode = nil
  for _, t in ipairs(ah.Tabs or {}) do if t ~= tabBtn and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(t) end end
  if PanelTemplates_SelectTab then PanelTemplates_SelectTab(tabBtn) end
  if ah.SetTitle then pcall(ah.SetTitle, ah, "RouteLite Market") end
  tabView.frame:Show()
  RL.MarketViewDraw(tabView)
end

function RL.MarketTabSetup()
  local ah = rawget(_G, "AuctionHouseFrame")
  if not ah or tabView then return tabView end
  local w, h = ah:GetWidth() or 0, ah:GetHeight() or 0
  if w < 600 then w = 800 end
  if h < 400 then h = 538 end
  local content = CreateFrame("Frame", "RouteLiteAHTabFrame", ah)
  content:SetPoint("TOPLEFT", ah, "TOPLEFT", 6, -24)
  content:SetSize(w - 12, h - 52)
  -- 0.41.2: an opaque page well above the game's own panels, which catches the mouse: on Forever the game's browse
  -- list stayed visible and clickable under RouteLite's page
  content:SetFrameLevel((ah.GetFrameLevel and ah:GetFrameLevel() or 1) + 60)
  if content.SetToplevel then content:SetToplevel(true) end
  content:EnableMouse(true)
  content.bg = content:CreateTexture(nil, "BACKGROUND")
  content.bg:SetAllPoints(content)
  if content.bg.SetColorTexture then content.bg:SetColorTexture(0, 0, 0, 1) end      -- 0.41.4: plain black
  tabView = BuildView(content, w - 12, h - 52, true)
  content:SetScript("OnShow", function()
    local ok, err = pcall(RL.MarketViewDraw, tabView)
    if not ok and not drawErr then drawErr = true; RL.Print("Market: drawing the list failed: " .. tostring(err)) end
  end)
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  if lib and lib.CreateTab then
    local ok = pcall(lib.CreateTab, lib, "RouteLite", content, "RouteLite", "RouteLite Market")
    if ok then tabBtn = lib.GetButton and lib:GetButton("RouteLite"); tabHow = "LibAHTab"; return tabView end
  end
  content:Hide()
  -- 0.41.2: the game's tab template adds itself to its parent's Tabs list, so the tab gets a holder of its own (else it
  -- would be anchored to itself: "Cannot anchor to itself"), and the last game tab is picked before it is made
  local last = ah.Tabs and ah.Tabs[#ah.Tabs]
  local holder = CreateFrame("Frame", "RouteLiteAHTabHolder", ah)
  holder:SetSize(10, 10)
  if last then holder:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0) else holder:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 300, 2) end
  local okTab, b = pcall(CreateFrame, "Button", "RouteLiteAHTab", holder, "AuctionHouseFrameDisplayModeTabTemplate")
  if not okTab or not b then b = CreateFrame("Button", "RouteLiteAHTab", holder, "UIPanelButtonTemplate"); b:SetSize(90, 24) end
  tabBtn = b
  tabHow = okTab and "own tab" or "own button"
  b:SetText("RouteLite")
  if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 20, nil, 70) end
  b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
  if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, b) end
  b:SetScript("OnClick", function() RL.MarketTabSelect() end)
  -- another tab (Buy, Sell, Auctions) clicked: the RouteLite tab steps aside (their own clicks too, in case the game's
  -- display mode is not called)
  for _, t in ipairs(ah.Tabs or {}) do
    if t ~= b and t.HookScript then
      t:HookScript("OnClick", function()
        content:Hide()
        if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, b) end
      end)
    end
  end
  if hooksecurefunc and ah.SetDisplayMode then
    hooksecurefunc(ah, "SetDisplayMode", function(_, mode)
      if type(mode) == "table" and #mode > 0 then
        content:Hide()
        if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, b) end
      end
    end)
  end
  return tabView
end

function RL.MarketTabView() return tabView end

-- /rlite market tab: what the tab sees, in chat, and opens it (for a report when it does not show)
local tabHow = "none"
function RL.MarketTabDebug()
  local ah = rawget(_G, "AuctionHouseFrame")
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  RL.Print(("Market tab: AH window %s, shown %s, its tabs %s, LibAHTab %s, tab made %s (%s), items %d.")
    :format(ah and "found" or "missing", tostring(ah and ah:IsShown()), tostring(ah and ah.Tabs and #ah.Tabs),
            lib and "yes" or "no", tostring(tabView ~= nil), tabHow, RL.MarketCount and RL.MarketCount() or 0))
  if not ah then RL.Print("Open the auction house first, then type /rlite market tab again."); return end
  local ok, err = pcall(RL.MarketTabSetup)
  if not ok then RL.Print("The price chart couldn't open. Type /reload and try again."); return end
  ok, err = pcall(RL.MarketTabSelect)
  if not ok then RL.Print("The price chart couldn't open. Type /reload and try again."); return end
  local f = tabView and tabView.frame
  RL.Print(("Market tab: page shown %s, size %dx%d, button %s."):format(tostring(f and f:IsShown()),
    f and f:GetWidth() or 0, f and f:GetHeight() or 0, tabBtn and (tabBtn:IsShown() and "shown" or "hidden") or "missing"))
end

-- ===== The same in a window of its own =====
local win, winView
function RL.MarketChartOpen(id)
  if not win then
    win = CreateFrame("Frame", "RouteLiteMarketChart", UIParent, "BackdropTemplate")
    win:SetSize(780, 470); win:SetPoint("CENTER", UIParent, "CENTER", 0, 40); win:SetFrameStrata("DIALOG")
    if RL.Style then RL.Style(win, 0.97) end
    win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true); win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.title:SetPoint("TOPLEFT", 10, -8); win.title:SetText("RouteLite Market: charts")
    if RL.AddCloseX then RL.AddCloseX(win, function() win:Hide() end, "Close", "Closes the charts.") end
    if RL.AddHelpQ then RL.AddHelpQ(win, "charts") end
    local inner = CreateFrame("Frame", nil, win)
    inner:SetPoint("TOPLEFT", 0, -22); inner:SetSize(780, 448)
    inner.bg = inner:CreateTexture(nil, "BACKGROUND"); inner.bg:SetPoint("TOPLEFT", 4, 0); inner.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    if inner.bg.SetColorTexture then inner.bg:SetColorTexture(0, 0, 0, 1) end
    winView = BuildView(inner, 780, 448, false)
  end
  if id then winView.sel = tonumber(id) or id end
  win:Show()
  RL.MarketViewDraw(winView)
  return win, winView
end
