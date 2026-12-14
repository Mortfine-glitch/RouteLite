-- Market charts (0.41): every item RouteLite priced, with a search box and a sparkline of its week, and the item's
-- last 7 days as a table (0.41.4: lowest, highest and last cheapest buyout, change, how many were listed). Shown in a
-- "RouteLite" tab at the bottom of the auction house window (with the scan buttons), and in a window of its own
-- (Menu > Market > Charts, or /rlite market chart). Drawn with plain textures: no web page needed.
local _, RL = ...

local DAYS = 7
local ROWH = 16
local LISTW = 300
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
        if n and n ~= "" then
          name, q = n, qq or q
          realm.items[id] = RL.MarketEncode(name, q, days)
        else
          known = false
        end
      end
      data[#data + 1] = { id = id, name = known and name or ("item " .. id), noname = not known or nil, q = q or 1, days = days,
                          cls = cls, sub = sub,
                          last = last, pct = (#days > 1 and first > 0) and (last - first) * 100 / first or 0 }
    end
  end
  return data
end

local SORTS = {
  name = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end,
  moves = function(a, b)
    local x, y = math.abs(a.pct), math.abs(b.pct)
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
local function Button(parent, text, w, fn, tipTitle, tip)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22); b:SetText(text)
  b:SetScript("OnClick", fn)
  if RL.AddTooltip and tipTitle then RL.AddTooltip(b, tipTitle, tip) end
  return b
end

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

local function BuildView(parent, w, h, withScans)
  local v = { frame = parent, w = w, h = h, offset = 0, sort = "name", search = "" }
  local top = 6
  if withScans then
    v.status = Text(parent, "GameFontHighlightSmall", w - 420)
    v.status:SetPoint("TOPLEFT", 10, -10)
    v.full = Button(parent, "Full scan", 130, function() RL.MarketScan() end, "Full scan",
      "Reads every auction at once. The game allows it about every 15 minutes. If the server refuses it, use Scan by category.")
    v.full:SetPoint("TOPRIGHT", -196, -6)
    v.cat = Button(parent, "Scan by category", 120, function()
      if RL.MarketCatScanning() then RL.MarketCatStop() else RL.MarketCatScan() end
    end, "Scan by category", "Searches each category, page after page. Slower, but works whenever searching works. Click again to stop.")
    v.cat:SetPoint("TOPRIGHT", -72, -6)
    v.export = Button(parent, "Export", 62, function() RL.MarketExport() end, "Export",
      "The prices as text, to paste into RouteLite-Market.html.")
    v.export:SetPoint("TOPRIGHT", -8, -6)
    top = 34
  end

  -- list
  v.edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  v.edit:SetSize(150, 20); v.edit:SetPoint("TOPLEFT", 16, -top - 2)
  v.edit:SetAutoFocus(false)
  v.edit:SetScript("OnTextChanged", function(self) v.search = self:GetText() or ""; v.offset = 0; RL.MarketViewDraw(v) end)
  v.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  if RL.AddTooltip then RL.AddTooltip(v.edit, "Search", "Type part of an item's name (or its ID).") end
  v.sorts = {}
  local x = 172
  for _, s in ipairs({ { "name", "A-Z", "By name" }, { "moves", "Moves", "Biggest price change of the week first" },
                       { "price", "Price", "Most expensive first" } }) do
    local b = Button(parent, s[2], 42, function() v.sort = s[1]; v.offset = 0; RL.MarketViewDraw(v) end, s[2], s[3])
    b:SetSize(42, 20); b:SetPoint("TOPLEFT", x, -top - 2)
    v.sorts[s[1]] = b
    x = x + 44
  end
  -- 0.41.2: the category picker, under the search box
  v.catSel = 1
  v.catBtn = Button(parent, "All items", LISTW - 10, function() RL.MarketCatMenu(v) end, "Category",
    "Show one kind of item only: weapons, armor, ore and bars, herbs, cloth, leather...")
  v.catBtn:SetSize(LISTW - 10, 20); v.catBtn:SetPoint("TOPLEFT", 14, -top - 26)
  local listTop = top + 52
  v.nrows = math.max(5, math.floor((h - listTop - 22) / ROWH))
  v.rows = {}
  for i = 1, v.nrows do
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(LISTW, ROWH); b:SetPoint("TOPLEFT", 10, -listTop - (i - 1) * ROWH)
    b.hl = Tex(b, 1, 0.82, 0, 0.18); b.hl:SetAllPoints(b); b.hl:Hide()
    b.text = Text(b, "GameFontHighlightSmall", 126); b.text:SetPoint("LEFT", 4, 0)
    -- 0.41.4: a sparkline of the item's week, its price, and its change over the week
    b.spark = CreateFrame("Frame", nil, b); b.spark:SetSize(SPARKW, ROWH - 4); b.spark:SetPoint("LEFT", 134, 0)
    b.right = Text(b, "GameFontHighlightSmall", 80, "RIGHT"); b.right:SetPoint("RIGHT", -46, 0)
    b.pct = Text(b, "GameFontHighlightSmall", 42, "RIGHT"); b.pct:SetPoint("RIGHT", -2, 0)
    b:SetScript("OnClick", function(self) if self.id then v.sel = self.id; RL.MarketViewDraw(v) end end)
    v.rows[i] = b
  end
  v.count = Text(parent, "GameFontHighlightSmall", LISTW)
  v.count:SetPoint("BOTTOMLEFT", 12, 6)
  parent:EnableMouseWheel(true)
  parent:SetScript("OnMouseWheel", function(_, delta)
    v.offset = math.max(0, v.offset - delta * 3)
    RL.MarketViewDraw(v)
  end)

  -- 0.41.4: the item's week as a table, one line per day (Jacob's pick, mockup 5), instead of candles
  local cx, cw = LISTW + 30, w - LISTW - 40
  v.cx, v.cw = cx, cw
  v.name = Text(parent, "GameFontNormalLarge", cw); v.name:SetPoint("TOPLEFT", cx, -top - 2)
  v.price = Text(parent, "GameFontHighlight", cw); v.price:SetPoint("TOPLEFT", cx, -top - 24)
  v.stats = Text(parent, "GameFontHighlightSmall", cw); v.stats:SetPoint("TOPLEFT", cx, -top - 42)
  local chartTop = top + 68
  local ROWT = 24
  -- column right edges (the day column is left-aligned), as parts of the width
  -- 0.41.6: "Typical" (full scans) in place of the day's highest cheapest price, which is still in the hover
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
  -- 0.53: the drawn chart (every style but the table) and the options under it
  v.gf = CreateFrame("Frame", nil, parent)
  v.gf:SetPoint("TOPLEFT", cx, -chartTop); v.gf:SetSize(cw, math.max(120, h - chartTop - 34))
  v.gw, v.gh = cw, math.max(120, h - chartTop - 34)
  v.pool = { tex = {}, line = {}, text = {}, hit = {} }
  v.big = Text(parent, "GameFontNormalHuge", cw); v.big:SetPoint("TOPLEFT", cx, -(chartTop + 4))
  local opts = {
    { "style", 104, function() RL.MarketChartOpt("style") end, "Chart style",
      "Price line, range bars, candles, day by day table or ticker card. Also in Settings > Market." },
    { "vol", 54, function() RL.MarketChartOpt("vol") end, "How many were listed", "Bars at the bottom: how many were listed each day." },
    { "avg", 62, function() RL.MarketChartOpt("avg") end, "Average price line", "A dashed line at the average last price of the days shown." },
    { "band", 50, function() RL.MarketChartOpt("band") end, "Low to high band", "Price line only: a soft bar from each day's lowest to highest price." },
    { "days", 64, function() RL.MarketChartOpt("days") end, "Days shown", "The whole week, or only the last 3 days." },
  }
  v.opt = {}
  local ox = cx
  for _, o in ipairs(opts) do
    local b = Button(parent, "", o[2], o[3], o[4], o[5])
    b:SetSize(o[2], 20); b:SetPoint("BOTTOMLEFT", ox, 6)
    local fs = b.GetFontString and b:GetFontString()
    if fs and fs.SetWidth then fs:SetWidth(o[2] - 8) end
    v.opt[o[1]] = b
    ox = ox + o[2] + 4
  end
  views[#views + 1] = v
  return v
end

-- ===== 0.53: chart styles and options (Settings > Market, or the buttons under the chart) =====
local STYLES = { "table", "line", "range", "candle", "ticker" }
local STYLE_LABEL = { line = "Price line", range = "Range bars", candle = "Candles", table = "Day by day", ticker = "Ticker card" }
function RL.MarketChartStyle()
  local s = RouteLiteDB and RouteLiteDB.chartStyle
  return STYLE_LABEL[s or ""] and s or "table"          -- the table stays the default (Jacob's pick in 0.41.4)
end
function RL.MarketChartStyleLabel() return STYLE_LABEL[RL.MarketChartStyle()] end
function RL.MarketChartOn(k)
  local db = RouteLiteDB or {}
  if k == "vol" then return db.chartVol ~= false end
  if k == "avg" then return db.chartAvg == true end
  if k == "band" then return db.chartBand ~= false end
  return false
end
function RL.MarketChartDays() return (RouteLiteDB and RouteLiteDB.chartDays == 3) and 3 or DAYS end
function RL.MarketChartOpt(k)
  RouteLiteDB = RouteLiteDB or {}
  local db = RouteLiteDB
  if k == "style" then
    local cur, nxt = RL.MarketChartStyle(), STYLES[1]
    for i, s in ipairs(STYLES) do if s == cur then nxt = STYLES[i % #STYLES + 1] end end
    db.chartStyle = (nxt ~= "table") and nxt or nil
  elseif k == "vol" then db.chartVol = (not RL.MarketChartOn("vol")) and true or false; if db.chartVol then db.chartVol = nil end
  elseif k == "avg" then db.chartAvg = (not RL.MarketChartOn("avg")) or nil
  elseif k == "band" then db.chartBand = (not RL.MarketChartOn("band")) and true or false; if db.chartBand then db.chartBand = nil end
  elseif k == "days" then db.chartDays = (RL.MarketChartDays() == DAYS) and 3 or nil end
  for _, v in ipairs(views) do RL.MarketViewDraw(v) end
  if RL.SettingsRefresh then RL.SettingsRefresh() end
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
local function DrawGraph(v, it, style)
  PoolReset(v)
  v.big:SetText("")
  local all = it and it.days or {}
  local n0 = math.min(#all, RL.MarketChartDays())
  if n0 == 0 or style == "table" then v.gf:Hide(); return end
  v.gf:Show()
  local days = {}
  for i = #all - n0 + 1, #all do days[#days + 1] = all[i] end
  local n, W, H = #days, v.gw, v.gh
  local ticker = style == "ticker"
  local L, B = ticker and 4 or 58, 18                 -- room for the price labels on the left, the day names under
  local volH = (RL.MarketChartOn("vol") and not ticker) and 28 or 0
  local top = ticker and H - 70 or H - 6
  local bot = B + volH + 6
  if ticker then bot = 70 end
  local lo, hi, sum = math.huge, 0, 0
  for _, d in ipairs(days) do lo = math.min(lo, d[4], d[5]); hi = math.max(hi, d[3], d[5]); sum = sum + d[5] end
  if hi <= lo then hi = lo + 1 end
  local pad = (hi - lo) * 0.08
  lo, hi = math.max(0, lo - pad), hi + pad
  local function Y(p) return bot + (p - lo) / (hi - lo) * (top - bot) end
  local step = (W - L) / n
  local function X(i) return L + (i - 0.5) * step end
  local up = it.pct >= 0
  -- grid and price labels
  if not ticker then
    for k = 0, 2 do
      local p = lo + (hi - lo) * (0.15 + k * 0.35)
      Rect(v, L, Y(p), W - L, 1, 1, 1, 1, 0.07)
      Label(v, Coins(math.floor(p)), 0, Y(p) - 6, "LEFT")
    end
  end
  -- how many were listed, as bars along the bottom
  if volH > 0 then
    local mx = 1
    for _, d in ipairs(days) do mx = math.max(mx, d[6] or 0) end
    for i, d in ipairs(days) do
      local h = math.max(1, (d[6] or 0) / mx * (volH - 2))
      Rect(v, X(i) - step * 0.22, B + 2, step * 0.44, h, 0.55, 0.45, 0.25, 0.55)
    end
  end
  for i, d in ipairs(days) do
    if not ticker then Label(v, DayLabel(d[1]), X(i) - 45, 2, "CENTER") end
    local x = X(i)
    if style == "line" and RL.MarketChartOn("band") then
      Rect(v, x - step * 0.3, Y(d[4]), step * 0.6, Y(d[3]) - Y(d[4]), 0.79, 0.64, 0.15, 0.16)
    elseif style == "range" then
      Rect(v, x - 4, Y(d[4]), 8, Y(d[3]) - Y(d[4]), 0.55, 0.45, 0.25, 0.9)
      local prev = days[i - 1] and days[i - 1][5] or d[2]
      local g = d[5] >= prev
      Rect(v, x - 4, Y(d[5]) - 4, 8, 8, g and 0.25 or 1, g and 1 or 0.31, g and 0.25 or 0.31, 1)
    elseif style == "candle" then
      local o, c = d[2], d[5]
      local g = c >= o
      local r1, g1, b1 = g and 0.25 or 1, g and 1 or 0.31, g and 0.25 or 0.31
      Rect(v, x - 1, Y(d[4]), 2, Y(d[3]) - Y(d[4]), r1, g1, b1, 1)
      Rect(v, x - step * 0.2, Y(math.min(o, c)), step * 0.4, math.max(2, math.abs(Y(o) - Y(c))), r1, g1, b1, 1)
    end
    -- the day's hover box
    local hb = Pool(v, "hit")
    hb.d = d; hb:SetSize(step, top - B); hb:SetPoint("BOTTOMLEFT", v.gf, "BOTTOMLEFT", x - step / 2, B)
  end
  if style == "line" or ticker then
    local r, g, b = 1, 0.82, 0
    if ticker then r, g, b = up and 0.25 or 1, up and 1 or 0.31, up and 0.25 or 0.31 end
    for i = 1, n do
      local x, y = X(i), Y(days[i][5])
      if i < n then Seg(v, x, y, X(i + 1), Y(days[i + 1][5]), r, g, b, 1, ticker and 2.5 or 2) end
      if not ticker then Rect(v, x - 3, y - 3, 6, 6, r, g, b, 1) end
    end
  end
  if RL.MarketChartOn("avg") and not ticker then
    local avg = sum / n
    for x = L, W - 8, 12 do Rect(v, x, Y(avg), 7, 1.5, 0.71, 0.55, 1, 0.9) end
    Label(v, "average " .. Coins(math.floor(avg)), W - 90, Y(avg) + 3, "RIGHT", 0.77, 0.71, 0.99)
  end
  if ticker then
    local col = up and "|cff40ff40+" or "|cffff5050"
    v.big:SetText(Coins(it.last) .. ("   %s%.1f%%|r"):format(col, it.pct))
    local dlo, dhi = math.huge, 0
    for _, d in ipairs(days) do dlo = math.min(dlo, d[4]); dhi = math.max(dhi, d[3]) end
    local stats = { { "Lowest", Coins(dlo) }, { "Highest", Coins(dhi) }, { "Average", Coins(math.floor(sum / n)) },
                    { "Listed now", tostring(days[n][6] or 0) } }
    for k, s in ipairs(stats) do
      local x = (k - 1) * (W / 4)
      Rect(v, x + 2, 6, W / 4 - 8, 44, 1, 1, 1, 0.05)
      Label(v, s[1], x + 8, 30, "LEFT")
      Label(v, s[2], x + 8, 12, "LEFT", 1, 1, 1)
    end
  end
end

local function DrawChart(v, it)
  local style = RL.MarketChartStyle()
  local show = it ~= nil and style == "table"
  if v.opt then
    v.opt.style:SetText(STYLE_LABEL[style])
    v.opt.vol:SetText(RL.MarketChartOn("vol") and "|cff40ff40Listed|r" or "|cff9d9d9dListed|r")
    v.opt.avg:SetText(RL.MarketChartOn("avg") and "|cff40ff40Average|r" or "|cff9d9d9dAverage|r")
    v.opt.band:SetText(RL.MarketChartOn("band") and "|cff40ff40Band|r" or "|cff9d9d9dBand|r")
    v.opt.days:SetText(RL.MarketChartDays() == 3 and "Last 3 days" or "Week")
    v.opt.band:SetShown(style == "line"); v.opt.avg:SetShown(style ~= "table" and style ~= "ticker")
    v.opt.vol:SetShown(style ~= "ticker")
  end
  if v.gf then DrawGraph(v, it, style) end
  for _, f in ipairs(v.head) do f:SetShown(show) end
  v.headLine:SetShown(show)
  local days = it and it.days or {}
  if not it then
    v.name:SetText(""); v.price:SetText(""); v.stats:SetText("")
    v.empty:SetText(#RL.MarketViewData() == 0 and "|cff9d9d9dNo prices yet: scan the auction house, or browse a few lists.|r"
      or "|cff9d9d9dClick an item on the left for its week, day by day.|r")
  else
    v.empty:SetText("")
    v.name:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
    local col = it.pct >= 0 and "|cff40ff40+" or "|cffff5050"
    v.price:SetText(Coins(it.last) .. (#days > 1 and ("   %s%.1f%%|r |cff9d9d9dover %d days|r"):format(col, it.pct, #days) or "   |cff9d9d9done day so far|r"))
    local lo, hi = math.huge, 0
    for _, d in ipairs(days) do lo = math.min(lo, d[4]); hi = math.max(hi, d[3]) end
    local typ
    for i = #days, 1, -1 do if days[i][7] then typ = days[i][7]; break end end
    v.stats:SetText(("|cff9d9d9dWeek low|r %s   |cff9d9d9dhigh|r %s   |cff9d9d9dlisted|r %d%s"):format(Coins(lo), Coins(hi), days[#days][6],
      typ and ("   |cff9d9d9dtypical|r " .. Coins(typ)) or ""))
  end
  -- oldest day on top, like a diary; the change is from the day before's last price (the first day: from its first)
  local first = math.max(0, #days - RL.MarketChartDays())
  for i, s in ipairs(v.slots) do
    local d = show and days[first + i] or nil
    s.hit.d = d
    if d then
      local prev = days[first + i - 1]
      local base = prev and prev[5] or d[2]
      local pct = base > 0 and (d[5] - base) * 100 / base or 0
      local cc = pct > 0.05 and "|cff40ff40+" or (pct < -0.05 and "|cffff5050" or "|cff9d9d9d")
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
  if v.status then
    local realm, key = RL.MarketRealm()
    local t = realm.lastFull
    local ago = t and (math.floor(((time and time() or 0) - t) / 60) .. " min ago") or "never"
    local ci, cn, cname = RL.MarketCatProgress()
    local run = RL.MarketScanning() and "  |cff40ff40Full scan running...|r"
      or (ci and ("  |cff40ff40%s (%d/%d)...|r"):format(cname, ci, cn) or "")
    v.status:SetText(("|cffffd100%s|r  %d items  |cff9d9d9dlast full scan: %s|r%s"):format(key, RL.MarketCount(), ago, run))
    local can, why = RL.MarketCanScan()
    v.full:SetEnabled(can and true or false)
    v.full:SetText(can and "Full scan" or (tostring(why or ""):match("in (%d+ min)") and ("Full scan in " .. tostring(why):match("in (%d+ min)")) or "Full scan"))
    v.cat:SetText(ci and "Stop" or "Scan by category")
  end
  for key, b in pairs(v.sorts) do if b.SetEnabled then b:SetEnabled(key ~= v.sort) end end
  local list = RL.MarketViewList(v.search, v.sort, v.catSel)
  local maxOff = math.max(0, #list - v.nrows)
  if v.offset > maxOff then v.offset = maxOff end
  for i, b in ipairs(v.rows) do
    local it = list[i + v.offset]
    b.id = it and it.id or nil
    if it then
      if it.noname then RL.MarketAskName(it.id) end
      b.text:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
      b.right:SetText(Coins(it.last))
      b.pct:SetText(#it.days > 1 and ("%s%d%%|r"):format(it.pct >= 0 and "|cff40ff40+" or "|cffff5050", math.floor(it.pct + (it.pct >= 0 and 0.5 or -0.5))) or "")
      RL.MarketSpark(b.spark, it)
      if b.hl then b.hl:SetShown(it.id == v.sel) end
      b:Show()
    else
      b.text:SetText(""); b.right:SetText(""); b.pct:SetText("")
      RL.MarketSpark(b.spark, nil)
      if b.hl then b.hl:Hide() end
    end
  end
  local all = #RL.MarketViewData()
  local bad = (RL.MarketCount and RL.MarketCount() or all) - all
  v.count:SetText(("|cff9d9d9d%d of %d items. Mouse wheel to scroll.%s|r"):format(#list, all,
    bad > 0 and ("  |cffff6060(" .. bad .. " unreadable)|r") or ""))
  DrawChart(v, v.sel and Find(v.sel) or nil)
end

-- 0.41.3: names the game sends later (GET_ITEM_INFO_RECEIVED): one redraw half a second after the last one comes in
local asked, nameWait = {}, false
function RL.MarketAskName(id)
  if asked[id] then return end
  asked[id] = true
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id)
  elseif GetItemInfo then GetItemInfo(id) end
end
local nameEv = CreateFrame("Frame")
pcall(nameEv.RegisterEvent, nameEv, "GET_ITEM_INFO_RECEIVED")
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
