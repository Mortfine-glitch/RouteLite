-- AH Charts: the window. RouteLite's Market view (0.54 clean look), on Auctionator's prices: one bar on top (search,
-- sort, category, status, Refresh), the list with prices in gold / silver / copper columns and the week's move, the
-- item's price once and big, one quiet line of numbers, the chart, and the switches under it (style, days, Export).
-- Shown in a "Charts" tab of the auction house window and in a window of its own (/ahc).
local _, GF = ...
GF.Charts = GF.Charts or {}
local NS = GF.Charts      -- AH Charts, merged into Gold Farm & Calculator 1.6.0 (its own namespace, unchanged)

local ROWH = 16
local LISTW = 320
local SPARKW = 48
local WEEK = 7
local views = {}
function NS.ViewsForTest() return views end
local function Visible(v) local f = v and v.frame; return f and (f.IsVisible and f:IsVisible() or (not f.IsVisible and f:IsShown())) and true or false end
function NS.ViewsShown() for _, v in ipairs(views) do if Visible(v) then return true end end return false end
local QCOL = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "e6cc80" }
local Coins = NS.Coins

local function DB() return NS.DB() end

local function DayLabel(d)
  if type(date) == "function" then
    local ok, s = pcall(date, "!%b %d", d * 86400)
    if ok and type(s) == "string" then return s end
  end
  return "day " .. (d % 1000)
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

-- categories, as the auction house sorts items (item class, and for trade goods their kind)
local CATS = {
  { "All items" },
  { "Weapons", 2 }, { "Armor", 4 }, { "Containers", 1 }, { "Consumables", 0 },
  { "Trade Goods (all)", 7 },
  { "   Metal and Stone (ore, bars)", 7, 7 }, { "   Herbs", 7, 9 }, { "   Cloth", 7, 5 }, { "   Leather", 7, 6 },
  { "   Elemental", 7, 10 }, { "   Enchanting", 7, 12 }, { "   Meat", 7, 8 }, { "   Parts and devices", 7, 1 },
  { "Ammo", 6 }, { "Recipes", 9 }, { "Reagents", 5 }, { "Quest Items", 12 }, { "Miscellaneous", 15 },
}
NS.CATS = CATS

local function InCat(it, cat)
  local c = CATS[cat or 1]
  if not c or not c[2] then return true end
  if it.cls ~= c[2] then return false end
  if c[3] and not (it.sub == c[3] or (c[3] == 1 and (it.sub == 2 or it.sub == 3))) then return false end
  return true
end

function NS.List(text, sort, cat)
  local out = {}
  text = (text or ""):lower()
  for _, it in ipairs(NS.Data()) do
    if (text == "" or it.name:lower():find(text, 1, true) or tostring(it.id) == text) and InCat(it, cat) then out[#out + 1] = it end
  end
  table.sort(out, SORTS[sort] or SORTS.name)
  return out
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

-- a tiny line of the item's week, newest on the right; green when it went up, red when down
function NS.Spark(f, it)
  f.segs = f.segs or {}
  local days = it and it.week or {}
  local n = #days
  local lo, hi = math.huge, 0
  for _, d in ipairs(days) do lo = math.min(lo, d[5]); hi = math.max(hi, d[5]) end
  local W, H = SPARKW, ROWH - 4
  local r, g, b = 0.15, 0.76, 0.5
  if it and it.pct < 0 then r, g, b = 0.94, 0.33, 0.31 end
  local function P(i)
    local x = (WEEK - n + i - 1) * W / (WEEK - 1)
    local y = hi > lo and (days[i][5] - lo) / (hi - lo) * (H - 2) + 1 or H / 2
    return x, y
  end
  local lines = f.CreateLine ~= nil
  for i = 1, WEEK do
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

-- ===== Chart styles and options =====
local STYLES = { "line", "range", "candle", "table" }
local STYLE_LABEL = { line = "Line", range = "Range", candle = "Candle", table = "Table" }
local STYLE_TIP = { line = "Each day's price, joined up.", range = "Each day's lowest to highest price, and its price.",
                    candle = "Each day's price against the day before, with its lowest and highest.",
                    table = "The days one under the other, with every number." }
local DAY_CHOICES = { 3, 7, 21 }
function NS.ChartStyle() local s = DB().chartStyle; return STYLE_LABEL[s or ""] and s or "line" end
function NS.ChartOn(k)
  local db = DB()
  if k == "vol" then return db.chartVol == true end
  if k == "avg" then return db.chartAvg ~= false end
  if k == "band" then return db.chartBand == true end
  if k == "spark" then return db.spark == true end
  return false
end
function NS.ChartDays()
  local d = tonumber(DB().chartDays)
  for _, n in ipairs(DAY_CHOICES) do if n == d then return d end end
  return WEEK
end
local function RedrawAll() for _, v in ipairs(views) do NS.Draw(v) end end
function NS.ChartSet(k, val)
  local db = DB()
  if k == "style" then db.chartStyle = (STYLE_LABEL[val or ""] and val ~= "line") and val or nil
  elseif k == "days" then db.chartDays = (val ~= WEEK) and tonumber(val) or nil end
  RedrawAll()
end
function NS.ChartToggle(k)
  local db = DB()
  if k == "vol" then db.chartVol = (not NS.ChartOn("vol")) or nil
  elseif k == "avg" then if NS.ChartOn("avg") then db.chartAvg = false else db.chartAvg = nil end
  elseif k == "band" then db.chartBand = (not NS.ChartOn("band")) or nil
  elseif k == "spark" then db.spark = (not NS.ChartOn("spark")) or nil end
  RedrawAll()
  return NS.ChartOn(k)
end

-- the flat buttons of RouteLite 0.54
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
NS.Flat = Flat

local SORT_ORDER = { "name", "moves", "price" }
local SORT_LABEL = { name = "Sort: A-Z", moves = "Sort: moves", price = "Sort: price" }
function NS.Sort(v, key)
  if not key then
    for i, s in ipairs(SORT_ORDER) do if s == v.sort then key = SORT_ORDER[i % #SORT_ORDER + 1] end end
  end
  v.sort = SORT_LABEL[key or ""] and key or "name"; v.offset = 0
  NS.Draw(v)
end

function NS.MoveText(it)
  if not it then return "" end
  if it.thin then return "|cff7fb8e0" .. (it.thin == true and "new" or it.thin) .. "|r" end
  local p = math.floor(math.abs(it.pct) + 0.5) * (it.pct < 0 and -1 or 1)
  local col = math.abs(it.pct) < 5 and "|cff6f6858" or (it.pct > 0 and "|cff7ee07e" or "|cffe07a6a")
  return ("%s%s%d%%|r"):format(col, p > 0 and "+" or "", p)
end

-- the status at the top right: how many items, how fresh, or what is missing
function NS.StatusText()
  local st = NS.AtrState()
  if st == "missing" then return "|cffff8060Auctionator is not installed|r" end
  if st == "off" then return "|cffff8060Auctionator is turned off|r" end
  local list = NS.Data()
  local ago = NS.NewestAgo()
  local fresh = (not ago and "no scans yet") or (ago <= 0 and "prices from today") or (ago == 1 and "newest prices yesterday")
    or ("newest prices " .. ago .. " days ago")
  local names = NS.NameQueueSize()
  return ("|cff9d9d9d%d items  .  %s%s|r"):format(#list, fresh, names > 0 and ("  .  names " .. names .. " to load") or "")
end

function NS.EmptyText()
  local st = NS.AtrState()
  if st == "missing" then
    return "|cffff8060No prices: Auctionator is not installed.|r\n\n|cff9d9d9dCharts draws the prices Auctionator saves when it scans. Install Auctionator, scan once at the auction house, then come back.|r"
  elseif st == "off" then
    return "|cffff8060No prices: Auctionator is turned off.|r\n\n|cff9d9d9dTurn it on in the AddOns list (character select screen), then /reload.|r"
  end
  if #NS.Data() == 0 then
    return "|cff9d9d9dNo prices yet for this realm. Open the auction house and run Auctionator's Full Scan (or search a few items), then click Refresh.|r"
  end
  return "|cff9d9d9dClick an item on the left for its days.|r"
end

local function BuildView(parent, w, h)
  local v = { frame = parent, w = w, h = h, offset = 0, sort = "name", search = "" }
  local top = 6
  v.edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  v.edit:SetSize(150, 20); v.edit:SetPoint("TOPLEFT", 16, -top)
  v.edit:SetAutoFocus(false)
  v.edit:SetScript("OnTextChanged", function(self) v.search = self:GetText() or ""; v.offset = 0; NS.Draw(v) end)
  v.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  NS.Tip(v.edit, "Search", "Type part of an item's name (or its ID).")
  v.sortBtn = Flat(parent, "Sort: A-Z", 100, function() NS.Sort(v) end, "Sort",
    "Click to change: by name, biggest moves of the week first, or most expensive first.")
  v.sortBtn:SetPoint("TOPLEFT", 172, -top)
  v.catSel = 1
  v.catBtn = Flat(parent, "All items  v", 150, function() NS.CatMenu(v) end, "Category",
    "Show one kind of item only: weapons, armor, ore and bars, herbs, cloth, leather...")
  v.catBtn:SetPoint("TOPLEFT", 278, -top)
  v.refresh = Flat(parent, "Refresh", 70, function() NS.dirty = true; NS.Refresh(); NS.Print("prices read again from Auctionator.") end,
    "Refresh", "Reads Auctionator's prices again. To get new prices, scan with Auctionator at the auction house (its Full Scan, or any search).")
  v.refresh:SetPoint("TOPRIGHT", -10, -top)
  v.status = Text(parent, "GameFontHighlightSmall", math.max(80, w - 440 - 90), "RIGHT")
  v.status:SetPoint("TOPRIGHT", -88, -top - 4)
  v.bar = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.bar:SetSize(w - 16, 1); v.bar:SetPoint("TOPLEFT", 8, -(top + 26))
  local bodyTop = top + 30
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
    b:SetScript("OnClick", function(self)
      if not self.id then return end
      -- Shift-click: the item's link in the chat box, like a bag item
      if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
        local ok, _, link = pcall(_G.GetItemInfo or (C_Item and C_Item.GetItemInfo), self.id)
        if ok and link and ChatEdit_InsertLink(link) then return end
      end
      v.sel = self.id; NS.Draw(v)
    end)
    b:SetScript("OnEnter", function(self)
      if not (self.id and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.id) else GameTooltip:SetText(self.text:GetText() or "") end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    v.rows[i] = b
  end
  v.split = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.split:SetSize(1, h - bodyTop - 4)
  v.split:SetPoint("TOPLEFT", LISTW + 16, -bodyTop)
  v.count = Text(parent, "GameFontHighlightSmall", LISTW)
  v.count:SetPoint("BOTTOMLEFT", 12, 6)
  parent:EnableMouseWheel(true)
  parent:SetScript("OnMouseWheel", function(_, delta)
    v.offset = math.max(0, v.offset - delta * 3)
    NS.Draw(v)
  end)

  local cx, cw = LISTW + 30, w - LISTW - 40
  v.cx, v.cw = cx, cw
  v.name = Text(parent, "GameFontNormalLarge", cw); v.name:SetPoint("TOPLEFT", cx, -(bodyTop + 6))
  v.price = Text(parent, "GameFontNormalHuge"); v.price:SetPoint("TOPLEFT", cx, -(bodyTop + 30))
  v.change = Text(parent, "GameFontHighlight", 220); v.change:SetPoint("BOTTOMLEFT", v.price, "BOTTOMRIGHT", 14, 1)
  v.stats = Text(parent, "GameFontHighlightSmall", cw); v.stats:SetPoint("TOPLEFT", cx, -(bodyTop + 60))
  local chartTop = bodyTop + 84
  local ROWT = 18
  v.cols = { { "Day", 0, 0.22, "LEFT" }, { "Lowest", 0.22, 0.42 }, { "Price", 0.42, 0.62 }, { "Highest", 0.62, 0.80 },
             { "Change", 0.80, 0.90 }, { "Listed", 0.90, 1 } }
  v.head = {}
  for k, c in ipairs(v.cols) do
    local f = Text(parent, "GameFontNormalSmall", (c[3] - c[2]) * cw - 4, c[4] or "RIGHT")
    f:SetPoint("TOPLEFT", cx + c[2] * cw, -chartTop); f:SetText(c[1])
    v.head[k] = f
  end
  v.headLine = Tex(parent, 1, 0.82, 0, 0.35); v.headLine:SetSize(cw, 1)
  v.headLine:SetPoint("TOPLEFT", cx, -(chartTop + 16))
  v.slots = {}
  local nslots = math.max(3, math.min(NS.DAYS_MAX, math.floor((h - chartTop - 20 - 40) / ROWT)))
  for i = 1, nslots do
    local y = chartTop + 20 + (i - 1) * ROWT
    local s = { cells = {} }
    s.stripe = Tex(parent, 1, 1, 1, 0.04); s.stripe:SetSize(cw, ROWT - 2)
    s.stripe:SetPoint("TOPLEFT", cx, -y); s.stripe:SetShown(i % 2 == 0)
    for k, c in ipairs(v.cols) do
      local f = Text(parent, "GameFontHighlightSmall", (c[3] - c[2]) * cw - 4, c[4] or "RIGHT")
      f:SetPoint("TOPLEFT", cx + c[2] * cw + 2, -(y + 3))
      s.cells[k] = f
    end
    s.hit = CreateFrame("Button", nil, parent)
    s.hit:SetSize(cw, ROWT); s.hit:SetPoint("TOPLEFT", cx, -y)
    s.hit:SetScript("OnEnter", function(self) NS.DayTip(self, self.d) end)
    s.hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    v.slots[i] = s
  end
  v.empty = Text(parent, "GameFontHighlight", cw, "CENTER")
  v.empty:SetPoint("TOPLEFT", cx, -(chartTop + 60))
  v.empty:SetWordWrap(true)
  v.gh = math.max(120, h - chartTop - 40)
  v.gw = cw
  v.gf = CreateFrame("Frame", nil, parent)
  v.gf:SetPoint("TOPLEFT", cx, -chartTop); v.gf:SetSize(cw, v.gh)
  v.pool = { tex = {}, line = {}, text = {}, hit = {} }
  -- the switches under it: style, days, (when there is room) listed / average / band, and Export
  v.foot = Tex(parent, 0.29, 0.25, 0.19, 0.6); v.foot:SetSize(cw, 1); v.foot:SetPoint("BOTTOMLEFT", cx, 32)
  v.opt = {}
  local ox = cx
  for _, s in ipairs(STYLES) do
    local b = Flat(parent, STYLE_LABEL[s], 56, function() NS.ChartSet("style", s) end, "Chart style", STYLE_TIP[s])
    b:SetPoint("BOTTOMLEFT", ox, 6)
    v.opt[s] = b
    ox = ox + 56
  end
  ox = ox + 10
  for _, n in ipairs(DAY_CHOICES) do
    local b = Flat(parent, n .. "d", 36, function() NS.ChartSet("days", n) end, "Days shown",
      (n == 3 and "Only the last 3 days.") or (n == WEEK and "The last week.") or "Every day Auctionator kept (about three weeks).")
    b:SetPoint("BOTTOMLEFT", ox, 6)
    v.opt["d" .. n] = b
    ox = ox + 36
  end
  if cw >= 540 then
    ox = ox + 10
    local extras = { { "vol", "Listed", "Bars of how many were listed each day." }, { "avg", "Avg", "The average price as a dashed line." },
                     { "band", "Band", "Each day's lowest to highest, behind the line." } }
    for _, e in ipairs(extras) do
      local b = Flat(parent, e[2], 44, function() NS.ChartToggle(e[1]) end, e[2], e[3])
      b:SetPoint("BOTTOMLEFT", ox, 6)
      v.opt[e[1]] = b
      ox = ox + 44
    end
  end
  v.export = Flat(parent, "Export", 62, function() NS.Export() end, "Export",
    "The prices as text, to paste into RouteLite-Market.html (the chart page that comes with RouteLite).")
  v.export:SetPoint("BOTTOMRIGHT", -10, 6)
  views[#views + 1] = v
  return v
end
NS.BuildView = BuildView

function NS.DayTip(owner, d)
  if not (d and GameTooltip) then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(DayLabel(d[1]), 1, 0.82, 0)
  GameTooltip:AddDoubleLine("Lowest", Coins(d[4]), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Highest", Coins(d[3]), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Price", Coins(d[5]), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Listed", tostring(d[6]), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine("Cheapest buyout for one, from Auctionator's scans that day.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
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
      o:SetScript("OnEnter", function(self) NS.DayTip(self, self.d) end)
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
  if not l then return nil end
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

-- the day under each point: its name for a week or less, else the date every few days
local function DayShort(d, n, i)
  if n <= WEEK and type(date) == "function" then
    local ok, s = pcall(date, "!%a", d * 86400)
    if ok and type(s) == "string" then return s end
  end
  local every = math.ceil(n / 7)
  if (n - i) % every ~= 0 then return "" end
  return DayLabel(d)
end

-- the days shown (the last 3, 7 or 21)
function NS.Shown(it)
  local all = it and it.days or {}
  local n0 = math.min(#all, NS.ChartDays())
  local days = {}
  for i = #all - n0 + 1, #all do days[#days + 1] = all[i] end
  return days
end

local function DrawGraph(v, it, style)
  PoolReset(v)
  local days = NS.Shown(it)
  if #days == 0 or style == "table" then v.gf:Hide(); return end
  v.gf:Show()
  local n, W, H = #days, v.gw, v.gh
  local L, B = 58, 18
  local volH = NS.ChartOn("vol") and 28 or 0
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
  local up = days[n][5] >= days[1][5]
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
      local hh = math.max(1, (d[6] or 0) / mx * (volH - 2))
      Rect(v, X(i) - step * 0.22, B + 2, step * 0.44, hh, 0.55, 0.45, 0.25, 0.55)
    end
  end
  local dot = n > 14 and 4 or 6
  for i, d in ipairs(days) do
    local lab = DayShort(d[1], n, i)
    if lab ~= "" then Label(v, lab, X(i) - 45, 2, "CENTER") end
    local x = X(i)
    if style == "line" and NS.ChartOn("band") then
      Rect(v, x - step * 0.3, Y(d[4]), step * 0.6, Y(d[3]) - Y(d[4]), 0.79, 0.64, 0.15, 0.16)
    elseif style == "range" then
      local bw = math.min(8, step * 0.5)
      Rect(v, x - bw / 2, Y(d[4]), bw, Y(d[3]) - Y(d[4]), 0.55, 0.45, 0.25, 0.9)
      local prev = days[i - 1] and days[i - 1][5] or d[2]
      local gg = d[5] >= prev
      Rect(v, x - bw / 2, Y(d[5]) - bw / 2, bw, bw, gg and 0.49 or 0.88, gg and 0.88 or 0.48, gg and 0.49 or 0.42, 1)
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
      Rect(v, x - dot / 2, y - dot / 2, dot, dot, r, g, b, 1)
    end
  end
  if NS.ChartOn("avg") then
    local avg = sum / n
    for x = L, W - 8, 12 do Rect(v, x, Y(avg), 7, 1, 0.79, 0.64, 0.15, 0.7) end
    Label(v, "avg", W - 60, Y(avg) + 3, "RIGHT", 0.79, 0.64, 0.15)
  end
end

-- lowest, highest, average price and listed on the newest day, over the days shown
function NS.Stats(it)
  local days = NS.Shown(it)
  if #days == 0 then return nil end
  local lo, hi, sum = math.huge, 0, 0
  for _, d in ipairs(days) do lo = math.min(lo, d[4]); hi = math.max(hi, d[3]); sum = sum + d[5] end
  return lo, hi, math.floor(sum / #days), days[#days][6] or 0
end

local function DrawChart(v, it)
  local style = NS.ChartStyle()
  local show = it ~= nil and style == "table"
  for _, s in ipairs(STYLES) do if v.opt[s] then v.opt[s]:SetOn(s == style) end end
  for _, n in ipairs(DAY_CHOICES) do if v.opt["d" .. n] then v.opt["d" .. n]:SetOn(NS.ChartDays() == n) end end
  for _, k in ipairs({ "vol", "avg", "band" }) do if v.opt[k] then v.opt[k]:SetOn(NS.ChartOn(k)) end end
  DrawGraph(v, it, style)
  for _, f in ipairs(v.head) do f:SetShown(show) end
  v.headLine:SetShown(show)
  local days = NS.Shown(it)
  if not it then
    v.name:SetText(""); v.price:SetText(""); v.change:SetText(""); v.stats:SetText("")
    v.empty:SetText(NS.EmptyText())
  else
    v.empty:SetText("")
    v.name:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
    v.price:SetText(Coins(it.last))
    if #days > 1 then
      local first, last = days[1][5], days[#days][5]
      local wp = first > 0 and (last - first) * 100 / first or 0
      local col = wp >= 0 and "|cff7ee07e+" or "|cffe07a6a"
      v.change:SetText(("%s%.1f%%|r |cff9d9d9d%s|r"):format(col, wp, (#days == WEEK and "this week") or ("over " .. #days .. " days")))
    else
      v.change:SetText("|cff9d9d9done day so far|r")
    end
    if it.seen and it.seen > 0 then
      v.change:SetText(v.change:GetText() .. ("  |cffe0b060(seen %s)|r"):format(it.seen == 1 and "yesterday" or (it.seen .. " days ago")))
    end
    local lo, hi, avg, listed = NS.Stats(it)
    v.stats:SetText(("|cff9d9d9dLow|r %s  |cff6f6858.|r  |cff9d9d9dHigh|r %s  |cff6f6858.|r  |cff9d9d9dAvg|r %s  |cff6f6858.|r  %d |cff9d9d9dlisted last scan|r")
      :format(Coins(lo), Coins(hi), Coins(avg), listed))
  end
  -- the table: the newest days that fit, oldest first
  local nslots = #v.slots
  local first = math.max(0, #days - nslots)
  for i, s in ipairs(v.slots) do
    local d = show and days[first + i] or nil
    s.hit.d = d
    if d then
      local prev = days[first + i - 1]
      local base = prev and prev[5] or d[2]
      local pct = base > 0 and (d[5] - base) * 100 / base or 0
      local cc = pct > 0.05 and "|cff7ee07e+" or (pct < -0.05 and "|cffe07a6a" or "|cff9d9d9d")
      s.cells[1]:SetText(DayLabel(d[1])); s.cells[2]:SetText(Coins(d[4])); s.cells[3]:SetText(Coins(d[5]))
      s.cells[4]:SetText(Coins(d[3])); s.cells[5]:SetText(("%s%.1f%%|r"):format(cc, pct)); s.cells[6]:SetText(tostring(d[6]))
      s.stripe:SetShown(i % 2 == 0)
    else
      for _, f in ipairs(s.cells) do f:SetText("") end
      s.stripe:Hide()
    end
  end
end

local catMenu
function NS.CatMenu(v)
  if not catMenu then
    catMenu = CreateFrame("Frame", "GoldFarmCalcChartsCats", UIParent, "BackdropTemplate")
    catMenu:SetFrameStrata("TOOLTIP")
    NS.Style(catMenu)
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
        if view then view.catSel = i; view.offset = 0; NS.Draw(view) end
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

function NS.Draw(v)
  if not Visible(v) then return end
  v.catBtn:SetText((CATS[v.catSel or 1][1]:gsub("^%s+", "")) .. "  v")
  v.sortBtn:SetText(SORT_LABEL[v.sort] or SORT_LABEL.name)
  v.status:SetText(NS.StatusText())
  local spark = NS.ChartOn("spark")
  local list = NS.List(v.search, v.sort, v.catSel)
  local maxOff = math.max(0, #list - v.nrows)
  if v.offset > maxOff then v.offset = maxOff end
  -- names: the rows shown first, then every other item (so search finds them)
  for i = 1, #list do
    local it = list[i]
    if it.noname then NS.AskName(it.id, i > v.offset and i <= v.offset + v.nrows) end
  end
  for i, b in ipairs(v.rows) do
    local it = list[i + v.offset]
    b.id = it and it.id or nil
    if it then
      b.text:SetWidth(LISTW - 164 - (spark and SPARKW + 4 or 0))
      b.text:SetText(("|cff%s%s|r"):format(QCOL[it.q] or "ffffff", it.name))
      local g, s, c = NS.CoinParts(it.last)
      b.cg:SetText(g); b.cs:SetText(s); b.cc:SetText(c)
      b.pct:SetText(#it.week > 1 and NS.MoveText(it) or NS.MoveText({ thin = true }))
      NS.Spark(b.spark, spark and it or nil)
      b.spark:SetShown(spark)
      b.hl:SetShown(it.id == v.sel)
      b:Show()
    else
      b.text:SetText(""); b.cg:SetText(""); b.cs:SetText(""); b.cc:SetText(""); b.pct:SetText("")
      NS.Spark(b.spark, nil)
      b.hl:Hide()
    end
  end
  NS.AskResume()
  v.count:SetText(("|cff9d9d9d%d of %d items  .  wheel to scroll  .  Shift-click: link|r"):format(#list, #NS.Data()))
  DrawChart(v, v.sel and NS.Find(v.sel) or nil)
end

local drawErr
function NS.Refresh()
  for _, v in ipairs(views) do
    local ok, err = pcall(NS.Draw, v)
    if not ok and not drawErr then drawErr = true; NS.Print("drawing the list failed: " .. tostring(err)) end
  end
end

-- ===== The "Charts" tab at the bottom of the auction house =====
-- With LibAHTab (Auctionator brings it) the tab goes through it, so the tabs line up. Without it, the game's own display
-- is cleared while the Charts tab is open, and comes back as soon as another tab is clicked.
local tabView, tabBtn, tabHow = nil, nil, "none"
local TAB_ID = "GoldFarmCalcCharts"

function NS.TabSelect()
  local ah = rawget(_G, "AuctionHouseFrame")
  if not (ah and tabView) then return end
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  if lib and lib.DoesIDExist and lib:DoesIDExist(TAB_ID) then lib:SetSelected(TAB_ID); return end
  if ah.SetDisplayMode then pcall(ah.SetDisplayMode, ah, {}) end
  ah.displayMode = nil
  for _, t in ipairs(ah.Tabs or {}) do if t ~= tabBtn and PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(t) end end
  if PanelTemplates_SelectTab then PanelTemplates_SelectTab(tabBtn) end
  if ah.SetTitle then pcall(ah.SetTitle, ah, "Gold Farm: Charts") end
  tabView.frame:Show()
  NS.Draw(tabView)
end

function NS.TabSetup()
  local ah = rawget(_G, "AuctionHouseFrame")
  if not ah or tabView then return tabView end
  local w, h = ah:GetWidth() or 0, ah:GetHeight() or 0
  if w < 600 then w = 800 end
  if h < 400 then h = 538 end
  local content = CreateFrame("Frame", "GoldFarmCalcChartsTabFrame", ah)
  content:SetPoint("TOPLEFT", ah, "TOPLEFT", 6, -24)
  content:SetSize(w - 12, h - 52)
  content:SetFrameLevel((ah.GetFrameLevel and ah:GetFrameLevel() or 1) + 60)
  if content.SetToplevel then content:SetToplevel(true) end
  content:EnableMouse(true)
  content.bg = content:CreateTexture(nil, "BACKGROUND")
  content.bg:SetAllPoints(content)
  if content.bg.SetColorTexture then content.bg:SetColorTexture(0, 0, 0, 1) end
  tabView = BuildView(content, w - 12, h - 52)
  content:SetScript("OnShow", function()
    local ok, err = pcall(NS.Draw, tabView)
    if not ok and not drawErr then drawErr = true; NS.Print("drawing the list failed: " .. tostring(err)) end
  end)
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  if lib and lib.CreateTab then
    local ok = pcall(lib.CreateTab, lib, TAB_ID, content, "Charts", "Gold Farm: Charts")
    if ok then tabBtn = lib.GetButton and lib:GetButton(TAB_ID); tabHow = "LibAHTab"; return tabView end
  end
  content:Hide()
  local last = ah.Tabs and ah.Tabs[#ah.Tabs]
  local holder = CreateFrame("Frame", "GoldFarmCalcChartsTabHolder", ah)
  holder:SetSize(10, 10)
  if last then holder:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0) else holder:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 300, 2) end
  local okTab, b = pcall(CreateFrame, "Button", "GoldFarmCalcChartsTab", holder, "AuctionHouseFrameDisplayModeTabTemplate")
  if not okTab or not b then b = CreateFrame("Button", "GoldFarmCalcChartsTab", holder, "UIPanelButtonTemplate"); b:SetSize(90, 24) end
  tabBtn = b
  tabHow = okTab and "own tab" or "own button"
  b:SetText("Charts")
  if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 20, nil, 70) end
  b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
  if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, b) end
  b:SetScript("OnClick", function() NS.TabSelect() end)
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
function NS.TabView() return tabView end
function NS.TabHow() return tabHow end

-- ===== The same in a window of its own =====
local win, winView
local WIN_W, WIN_H = 900, 500
function NS.Open(id, search)
  if not win then
    win = CreateFrame("Frame", "GoldFarmCalcChartsWindow", UIParent, "BackdropTemplate")
    win:SetSize(WIN_W, WIN_H); win:SetPoint("CENTER", UIParent, "CENTER", 0, 40); win:SetFrameStrata("DIALOG")
    if win.SetToplevel then win:SetToplevel(true) end             -- a click on it brings it in front (1.10.4)
    NS.Style(win)
    win:SetMovable(true); win:EnableMouse(true); win:SetClampedToScreen(true); win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.title:SetPoint("TOPLEFT", 10, -8); win.title:SetText("Charts: Auctionator prices")
    NS.CloseX(win, function() win:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "GoldFarmCalcChartsWindow") end      -- Escape closes it
    -- the inside (list + chart) is built for a size; on a new size (corner grip, 1.10.0) it is built again
    local inner
    local function Inside(w, h)
      local old = winView
      if inner then inner:Hide() end
      if old then for i = #views, 1, -1 do if views[i] == old then table.remove(views, i) end end end
      inner = CreateFrame("Frame", nil, win)
      inner:SetPoint("TOPLEFT", 0, -22); inner:SetSize(w, h - 22)
      inner.bg = inner:CreateTexture(nil, "BACKGROUND"); inner.bg:SetPoint("TOPLEFT", 4, 0); inner.bg:SetPoint("BOTTOMRIGHT", -4, 4)
      if inner.bg.SetColorTexture then inner.bg:SetColorTexture(0, 0, 0, 1) end
      winView = BuildView(inner, w, h - 22)
      if old then
        winView.sel, winView.sort, winView.catSel, winView.offset = old.sel, old.sort, old.catSel, old.offset
        if old.search and old.search ~= "" then winView.edit:SetText(old.search); winView.search = old.search end
        NS.dirty = true
        NS.Draw(winView)
      end
    end
    Inside(WIN_W, WIN_H)
    if GF and GF.AddResizeGrip then
      GF.AddResizeGrip(win, "charts", nil, { w = WIN_W, h = WIN_H, apply = Inside })
    end
  end
  if id then winView.sel = tonumber(id) or id end
  if search then winView.edit:SetText(search); winView.search = search end
  NS.dirty = true
  win:Show()
  NS.Draw(winView)
  return win, winView
end
function NS.Toggle()
  if win and win:IsShown() then win:Hide(); return end
  NS.Open()
end

-- ===== /ahc =====
local HELP = {
  "/ahc  opens or closes the charts.",
  "/ahc <item name>  opens them on a search.",
  "/ahc refresh  reads Auctionator's prices again.",
  "/ahc export  the prices as text for the chart page.",
  "/ahc spark | listed | avg | band  turns a chart extra on or off.",
  "/ahc status  where the prices come from.",
}
function NS.Command(msg)
  msg = tostring(msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd = msg:lower()
  if cmd == "" then NS.Toggle()
  elseif cmd == "help" then for _, l in ipairs(HELP) do NS.Print(l) end
  elseif cmd == "refresh" then NS.dirty = true; NS.Refresh(); NS.Print("prices read again: " .. #NS.Data() .. " items.")
  elseif cmd == "export" then NS.Export()
  elseif cmd == "spark" or cmd == "listed" or cmd == "avg" or cmd == "band" then
    local key = cmd == "listed" and "vol" or cmd
    NS.Print(cmd .. (NS.ChartToggle(key) and " on." or " off."))
  elseif cmd == "status" then
    local st = NS.AtrState()
    local list, from = NS.Data()
    NS.Print(("Auctionator %s; prices from %s; %d items; newest %s; auction house tab: %s.")
      :format(st == "ok" and "found" or (st == "off" and "turned off" or "not installed"), tostring(from or "nowhere"), #list,
              NS.NewestAgo() and (NS.NewestAgo() .. " day(s) ago") or "none", tabHow))
  else
    NS.Open(nil, msg)
  end
end
-- /ahc stays (and /gfc charts). When the old standalone AH Charts addon is still on, it keeps /ahc and its own tab
-- (Core.lua says once to turn it off); ours waits.
function NS.OldAddonOn()
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or rawget(_G, "IsAddOnLoaded")
  if not f then return false end
  local ok, on = pcall(f, "AHCharts")
  return ok and on and true or false
end
if not NS.OldAddonOn() then
  SLASH_GOLDFARMCALCAHC1 = "/ahc"
  SLASH_GOLDFARMCALCAHC2 = "/ahcharts"
  SlashCmdList["GOLDFARMCALCAHC"] = NS.Command
end
