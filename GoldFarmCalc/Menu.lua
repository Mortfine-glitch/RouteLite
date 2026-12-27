-- The Gold Farm menu: one window with a sidebar.
--   Farm       Session (the running session in full, with its buttons) and History: Zones, Sessions, Chart, Loot,
--              Where to farm, Routes, Professions
--   Settings   Prices, Look, Bar & minimap, XP bar, Charts, Mailbox
--   Tools      Calculator (opens its own window)
-- Opened by the Menu button under the farm bar, a right-click on the bar, a shift-click on the minimap coin, or /gfc menu.
local _, GF = ...

local W, H, SIDE = 540, 348, 120
local ROWS = 12
local menu
local pages, current = {}, nil
local Money = function(c) return GF.FarmMoney(c) end
local function Clock(sec) return GF.FarmClock(sec) end
local function Hours(sec)
  sec = math.max(0, math.floor(sec or 0))
  return ("%dh %02dm"):format(math.floor(sec / 3600), math.floor(sec / 60) % 60)
end
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local function QName(name, q, n)
  local s = ("|cff%s%s|r"):format(QCOL[q or 1] or "ffffff", GF.FarmShort(name or "?", 22))
  if n and n > 1 then s = s .. " x" .. n end
  return s
end

-- ===== Small widgets =====
local function Text(parent, x, y, w, font, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetPoint("TOPLEFT", x, y); if w then fs:SetWidth(w) end
  fs:SetJustifyH(justify or "LEFT"); fs:SetWordWrap(false)
  return fs
end

local function Button(parent, label, x, y, w, h, onClick, tip)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 18); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
  b:SetScript("OnClick", onClick)
  if tip then GF.AddTooltip(b, tip[1], tip[2]) end
  return b
end

-- a tick box: get() says if it is on, set() flips it
local function Check(parent, label, x, y, get, set, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(260, 16); b:SetPoint("TOPLEFT", x, y)
  b.box = b:CreateTexture(nil, "ARTWORK"); b.box:SetSize(10, 10); b.box:SetPoint("LEFT", 2, 0)
  b.edge = b:CreateTexture(nil, "BORDER"); b.edge:SetSize(12, 12); b.edge:SetPoint("LEFT", 1, 0)
  b.edge:SetColorTexture(0.76, 0.65, 0.43, 1)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.label:SetPoint("LEFT", 18, 0); b.label:SetJustifyH("LEFT"); b.label:SetText(label)
  b.get = get
  function b:Sync()
    if self.get() then self.box:SetColorTexture(1, 0.82, 0, 1) else self.box:SetColorTexture(0.07, 0.065, 0.055, 1) end
  end
  b:SetScript("OnClick", function(self) set(); self:Sync(); if menu and menu.Refresh then menu.Refresh() end end)
  if tip then GF.AddTooltip(b, label, tip) end
  b:Sync()
  return b
end

-- a slider from lo to hi: drag or click on the line; the value shows on the right
local function Slider(parent, label, x, y, lo, hi, get, set)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(300, 18); f:SetPoint("TOPLEFT", x, y)
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.label:SetPoint("LEFT", 0, 0); f.label:SetWidth(120); f.label:SetJustifyH("LEFT"); f.label:SetText(label)
  f.track = CreateFrame("Button", nil, f)
  f.track:SetSize(130, 14); f.track:SetPoint("LEFT", 124, 0)
  f.line = f.track:CreateTexture(nil, "BACKGROUND"); f.line:SetHeight(4)
  f.line:SetPoint("LEFT", 0, 0); f.line:SetPoint("RIGHT", 0, 0)
  f.line:SetColorTexture(0.25, 0.22, 0.15, 1)
  f.fill = f.track:CreateTexture(nil, "ARTWORK"); f.fill:SetHeight(4); f.fill:SetPoint("LEFT", 0, 0)
  f.fill:SetColorTexture(1, 0.82, 0, 1)
  f.knob = f.track:CreateTexture(nil, "OVERLAY"); f.knob:SetSize(6, 12)
  f.knob:SetColorTexture(1, 0.9, 0.5, 1)
  f.value = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.value:SetPoint("LEFT", f.track, "RIGHT", 8, 0); f.value:SetWidth(40); f.value:SetJustifyH("LEFT")
  function f:Sync()
    local v = math.max(lo, math.min(hi, tonumber(get()) or lo))
    local p = (v - lo) / (hi - lo)
    self.fill:SetWidth(math.max(1, 130 * p))
    self.knob:ClearAllPoints(); self.knob:SetPoint("CENTER", self.track, "LEFT", 130 * p, 0)
    self.value:SetText(("%d%%"):format(v))
  end
  function f:SetFromCursor()
    if not (GetCursorPosition and self.track.GetLeft) then return end
    local left = self.track:GetLeft()
    if not left then return end
    local scale = (self.track.GetEffectiveScale and self.track:GetEffectiveScale()) or 1
    local cx = GetCursorPosition() / scale
    local p = math.max(0, math.min(1, (cx - left) / 130))
    set(math.floor(lo + p * (hi - lo) + 0.5)); self:Sync()
  end
  f.track:SetScript("OnMouseDown", function()
    f:SetFromCursor()
    f.track:SetScript("OnUpdate", function() f:SetFromCursor() end)
  end)
  f.track:SetScript("OnMouseUp", function() f.track:SetScript("OnUpdate", nil) end)
  -- the arrows step by 5
  f.minus = Button(f, "-", 274, 0, 18, 16, function() set(math.max(lo, (tonumber(get()) or lo) - 5)); f:Sync() end)
  f.minus:ClearAllPoints(); f.minus:SetPoint("LEFT", f.value, "RIGHT", 0, 0)
  f.plus = Button(f, "+", 294, 0, 18, 16, function() set(math.min(hi, (tonumber(get()) or lo) + 5)); f:Sync() end)
  f.plus:ClearAllPoints(); f.plus:SetPoint("LEFT", f.minus, "RIGHT", 2, 0)
  f:Sync()
  return f
end

-- a table: columns { {title, x, w, justify} }, ROWS lines, a pager when there are more
local function Table(parent, y, cols, width)
  local t = { cols = cols, rows = {}, page = 1 }
  local TW = width or (W - SIDE - 24)
  t.head = {}
  for i, c in ipairs(cols) do
    local fs = Text(parent, c[2], y, c[3], "GameFontHighlightSmall", c[4])
    fs:SetText("|cff9d9d9d" .. c[1] .. "|r")
    t.head[i] = fs
  end
  t.rule = parent:CreateTexture(nil, "ARTWORK")
  t.rule:SetPoint("TOPLEFT", 0, y - 14); t.rule:SetSize(TW, 1); t.rule:SetColorTexture(0.76, 0.65, 0.43, 0.4)
  for r = 1, ROWS do
    local row = { cells = {} }
    row.hl = parent:CreateTexture(nil, "BACKGROUND")
    row.hl:SetPoint("TOPLEFT", -2, y - 16 - (r - 1) * 15 + 1); row.hl:SetSize(TW + 4, 15)
    row.hl:SetColorTexture(1, 0.82, 0, 0.08); row.hl:Hide()
    for i, c in ipairs(cols) do row.cells[i] = Text(parent, c[2], y - 18 - (r - 1) * 15, c[3], "GameFontHighlightSmall", c[4]) end
    -- a click on a row: t.onClick(data) when the page sets it
    row.btn = CreateFrame("Button", nil, parent)
    row.btn:SetPoint("TOPLEFT", -2, y - 16 - (r - 1) * 15 + 1); row.btn:SetSize(TW + 4, 15)
    row.btn:SetScript("OnClick", function()
      local d = t.data and t.data[(t.page - 1) * ROWS + r]
      if d and t.onClick then t.onClick(d) end
    end)
    -- hover: t.onEnter(data, button) when the page sets it (a tooltip)
    row.btn:SetScript("OnEnter", function(self)
      local d = t.data and t.data[(t.page - 1) * ROWS + r]
      if d and t.onEnter then t.onEnter(d, self) end
    end)
    row.btn:SetScript("OnLeave", function() if t.onEnter and GameTooltip then GameTooltip:Hide() end end)
    t.rows[r] = row
  end
  t.foot = Text(parent, 0, y - 22 - ROWS * 15, math.min(300, TW - 52), "GameFontHighlightSmall")
  t.prev = Button(parent, "<", TW - 46, y - 20 - ROWS * 15, 22, 16, function() t.page = math.max(1, t.page - 1); t:Draw() end)
  t.next = Button(parent, ">", TW - 20, y - 20 - ROWS * 15, 22, 16, function() t.page = t.page + 1; t:Draw() end)
  -- data: list of { cells = {...}, lit = bool }
  function t:Set(data, foot)
    self.data, self.footText = data, foot
    self:Draw()
  end
  function t:Draw()
    local data = self.data or {}
    local pagesN = math.max(1, math.ceil(#data / ROWS))
    self.page = math.min(self.page, pagesN)
    for r = 1, ROWS do
      local d = data[(self.page - 1) * ROWS + r]
      local row = self.rows[r]
      for i = 1, #self.cols do row.cells[i]:SetText(d and d.cells[i] or "") end
      if d and d.lit then row.hl:Show() else row.hl:Hide() end
    end
    if #data == 0 then self.rows[1].cells[1]:SetText("|cff9d9d9d" .. (self.empty or "Nothing yet.") .. "|r") end
    self.foot:SetText("|cff9d9d9d" .. (self.footText or "") .. (pagesN > 1 and ("   page %d/%d"):format(self.page, pagesN) or "") .. "|r")
    if pagesN > 1 then self.prev:Show(); self.next:Show() else self.prev:Hide(); self.next:Hide() end
  end
  return t
end

local function Header(p, text)
  p.title = Text(p, 0, 0, W - SIDE - 30, "GameFontNormal")
  p.title:SetText(text)
end

-- the History pages share the character filter at the top right
local function CharFilter(p)
  p.who = Button(p, "", W - SIDE - 170, 2, 146, 16, function() GF.HistFilterCycle(); menu.Refresh() end,
    { "Whose history", "Click to go through your characters, or all of them together." })
  function p:SyncWho() self.who:SetText(GF.HistFilter() and GF.FarmShort(GF.HistFilter(), 20) or "All characters") end
end

-- ===== The pages =====
local BUILD = {}

BUILD.session = function(p)
  Header(p, "Session")
  p.lines = {}
  for i = 1, 17 do
    local y = -22 - (i - 1) * 13
    p.lines[i] = { Text(p, 0, y, 170), Text(p, 170, y, W - SIDE - 200, "GameFontHighlightSmall", "RIGHT") }
  end
  local y = -22 - 17 * 13 - 6
  p.start = Button(p, "Start", 0, y, 90, 20, function() if GF.FarmRunning() then GF.FarmPause() else GF.FarmStart() end; menu.Refresh() end)
  p.new = Button(p, "New session", 96, y, 110, 20, function() GF.FarmNewAsk(); menu.Refresh() end,
    { "New session", "Saves this one in the history and starts over (asks first)." })
  p.report = Button(p, "Report to chat", 212, y, 120, 20, function() GF.FarmCommand("report") end)
  p.Refresh = function()
    local lines = GF.FarmLines()
    for i, l in ipairs(p.lines) do
      local d = lines[i]
      l[1]:SetText(d and d[2] or ""); l[2]:SetText(d and d[3] or "")
    end
    p.start:SetText(GF.FarmRunning() and "Pause" or (GF.FarmElapsed() > 0 and "Resume" or "Start"))
  end
end

BUILD.zones = function(p)
  Header(p, "History: zones")
  CharFilter(p)
  p.sort = "gph"
  p.t = Table(p, -22, { { "Zone", 0, 120 }, { "Time", 122, 56, "RIGHT" }, { "Gold/h", 180, 52, "RIGHT" },
    { "Total", 234, 56, "RIGHT" }, { "Best item", 294, W - SIDE - 318, "RIGHT" } })
  p.t.empty = "No session saved yet: press New on the farm bar to save one."
  -- click a column title to sort by it
  local keys = { "zone", "dur", "gph", "total" }
  for i, key in ipairs(keys) do
    local hb = CreateFrame("Button", nil, p)
    hb:SetSize(p.t.cols[i][3], 14); hb:SetPoint("TOPLEFT", p.t.cols[i][2], -22)
    hb:SetScript("OnClick", function() p.sort = key; p.Refresh() end)
  end
  p.Refresh = function()
    p:SyncWho()
    local data, all = {}, 0
    for _, z in ipairs(GF.HistZones(p.sort)) do
      all = all + z.dur
      data[#data + 1] = { lit = z.now, cells = { GF.FarmShort(z.zone, 20), Hours(z.dur), Money(z.gph), Money(z.total),
        z.best and QName(z.best.name, z.best.q) or "" } }
    end
    p.t:Set(data, ("%d zone%s, %s in all. Click a column title to sort."):format(#data, #data == 1 and "" or "s", Hours(all)))
  end
end

BUILD.sessions = function(p)
  Header(p, "History: sessions")
  CharFilter(p)
  p.t = Table(p, -22, { { "When", 0, 76 }, { "Zone", 78, 110 }, { "Time", 190, 50, "RIGHT" }, { "Gold/h", 242, 52, "RIGHT" },
    { "Total", 296, 52, "RIGHT" }, { "vs last", 350, W - SIDE - 374, "RIGHT" } })
  p.t.empty = "No session saved yet: press New on the farm bar to save one."
  p.Refresh = function()
    p:SyncWho()
    local data = {}
    for _, r in ipairs(GF.HistSessions()) do
      local gph = r.dur > 0 and math.floor(r.total * 3600 / r.dur) or 0
      local vs = "|cff9d9d9d-|r"
      if r.prevGph then
        local d = gph - r.prevGph
        vs = (d >= 0 and "|cff40ff40+" or "|cffff5050-") .. GF.FarmMoney(math.abs(d)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r"
      end
      data[#data + 1] = { lit = r.now, cells = { GF.HistWhen(r.t, r.now), GF.FarmShort(r.zone, 17), r.now and Clock(r.dur) or Hours(r.dur),
        Money(gph), Money(r.total), vs } }
    end
    p.t:Set(data, "A session is saved when you start a new one.")
  end
end

BUILD.chart = function(p)
  Header(p, "History: chart")
  p.mode = "now"
  p.modeBtn = Button(p, "", W - SIDE - 170, 2, 146, 16, function() p.mode = (p.mode == "now") and "sessions" or "now"; p.Refresh() end,
    { "What the chart shows", "This session: gold earned minute by minute. By session: gold per hour of your last sessions." })
  local CW, CH, N = W - SIDE - 30, 190, 40
  p.area = CreateFrame("Frame", nil, p)
  p.area:SetSize(CW, CH); p.area:SetPoint("TOPLEFT", 0, -40)
  p.base = p.area:CreateTexture(nil, "BORDER"); p.base:SetPoint("BOTTOMLEFT", 0, 0); p.base:SetSize(CW, 1)
  p.base:SetColorTexture(0.5, 0.5, 0.5, 1)
  p.top = Text(p, 0, -26, 200); p.left = Text(p, 0, -40 - CH - 4, 120); p.right = Text(p, CW - 120, -40 - CH - 4, 120, nil, "RIGHT")
  p.cols = {}
  local bw = CW / N
  for i = 1, N do
    local c = CreateFrame("Frame", nil, p.area)
    c:SetSize(math.max(1, bw - 2), 1); c:SetPoint("BOTTOMLEFT", (i - 1) * bw + 1, 1)
    c.tex = c:CreateTexture(nil, "ARTWORK"); c.tex:SetAllPoints(); c.tex:SetColorTexture(1, 0.82, 0, 0.85)
    c:EnableMouse(true)
    c:SetScript("OnEnter", function(self)
      if not (GameTooltip and self.tip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip[1], 1, 0.82, 0)
      if self.tip[2] then GameTooltip:AddLine(self.tip[2], 1, 1, 1) end
      GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    p.cols[i] = c
  end
  p.note = Text(p, 0, -40 - CH - 20, CW)
  p.Refresh = function()
    p.modeBtn:SetText(p.mode == "now" and "This session" or "Gold/h by session")
    local vals, tips = {}, {}
    if p.mode == "now" then
      local cur = GF.HistCurrent()
      local curve = (cur and cur.curve) or {}
      local pts = {}
      for _, pt in ipairs(curve) do pts[#pts + 1] = pt end
      if cur then pts[#pts + 1] = { cur.dur, cur.total } end
      -- spread the points over the columns
      local n = math.min(N, #pts)
      for i = 1, n do
        local pt = pts[math.max(1, math.floor(i * #pts / n))]
        vals[i] = pt[2]; tips[i] = { Money(pt[2]), "after " .. Clock(pt[1]) }
      end
      p.top:SetText("|cff9d9d9dGold earned this session|r")
      p.left:SetText("|cff9d9d9d0:00|r"); p.right:SetText("|cff9d9d9d" .. (cur and Clock(cur.dur) or "") .. "|r")
      p.note:SetText(#pts == 0 and "|cff9d9d9dStart a session: a column is added every minute.|r"
        or "|cff9d9d9dA flat stretch means nothing worth looting there. Hover a column for its value.|r")
    else
      local list = GF.HistSessions()
      local n = math.min(N, #list)
      for i = 1, n do                                  -- oldest on the left
        local r = list[n - i + 1]
        local gph = r.dur > 0 and math.floor(r.total * 3600 / r.dur) or 0
        vals[i] = gph; tips[i] = { Money(gph) .. " per hour", GF.HistWhen(r.t, r.now) .. ", " .. r.zone .. ", " .. Hours(r.dur) }
      end
      p.top:SetText("|cff9d9d9dGold per hour, your last sessions|r")
      p.left:SetText("|cff9d9d9dolder|r"); p.right:SetText("|cff9d9d9dnewest|r")
      p.note:SetText(n == 0 and "|cff9d9d9dNo session saved yet.|r" or "|cff9d9d9dHover a column for its zone and date.|r")
    end
    local top = 0
    for i = 1, #vals do top = math.max(top, vals[i]) end
    for i, c in ipairs(p.cols) do
      local v = vals[i]
      if v and top > 0 then
        c:SetHeight(math.max(1, (CH - 4) * v / top)); c.tip = tips[i]; c:Show()
      else c:Hide() end
    end
    if top > 0 then p.top:SetText(p.top:GetText() .. "   |cff9d9d9dtop: " .. GF.FarmMoney(top):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r") end
  end
end

BUILD.loot = function(p)
  Header(p, "History: notable loot")
  CharFilter(p)
  p.t = Table(p, -22, { { "Item", 0, 150 }, { "Zone", 152, 106 }, { "When", 260, 70 }, { "Value", 332, W - SIDE - 356, "RIGHT" } })
  p.t.empty = "Nothing notable looted yet."
  p.clear = Button(p, "Clear", W - SIDE - 124, -22 - 20 - ROWS * 15, 50, 16, function()
    GF.Confirm("Clear the notable loot list?", "Clear", function() GF.HistClearLoot(); menu.Refresh() end)
  end)
  -- a click on an item opens its price chart (Charts window), by item id when the link has one
  p.t.onClick = function(d) if GF.Charts and GF.Charts.Open then GF.Charts.Open(d.id, (not d.id) and d.name or nil) end end
  p.Refresh = function()
    p:SyncWho()
    local data = {}
    for _, l in ipairs(GF.HistLoot()) do
      data[#data + 1] = { lit = l.now, id = tonumber(tostring(l.link or ""):match("item:(%d+)")), name = l.name, cells = { QName(l.name, l.q, l.n), GF.FarmShort(l.zone or "?", 17), GF.HistWhen(l.t, l.now),
        Money(l.v) .. (l.src == "ah" and " |cff66bbffAH|r" or " |cff9d9d9dV|r") } }
    end
    p.t:Set(data, ("Click an item for its price chart. Kept: blue and better, or worth %s or more."):format(GF.FarmMoney(GF.NotableMin()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
  end
end

BUILD.prices = function(p)
  Header(p, "Settings: prices")
  p.ah = Check(p, "Auction house, else vendor", 0, -24, function() return GF.FarmPriceMode() == "ah" end,
    function() GF.FarmSetPrices("ah") end, "Auctionator's price from your last scans; what a vendor pays when it has none. Grey items always count at the vendor price.")
  p.vendor = Check(p, "Vendor only", 0, -44, function() return GF.FarmPriceMode() == "vendor" end,
    function() GF.FarmSetPrices("vendor") end, "What a vendor pays for each item.")
  p.nlabel = Text(p, 0, -76, 240); p.nlabel:SetText("Notable loot: blue and better, or worth at least")
  p.nval = Text(p, 244, -76, 60)
  local function step(d) GF.NotableSet(math.max(0, GF.NotableMin() + d)); p.Refresh() end
  p.nminus = Button(p, "-", 304, -74, 20, 16, function() step(-10000) end)
  p.nplus = Button(p, "+", 326, -74, 20, 16, function() step(10000) end)
  p.status = Text(p, 0, -108, W - SIDE - 30); p.status:SetWordWrap(true)
  p.Refresh = function()
    p.ah:Sync(); p.vendor:Sync()
    p.nval:SetText(GF.FarmMoney(GF.NotableMin()))
    p.status:SetText(GF.FarmStatusText())
  end
end

-- Charts (AH Charts, merged in 1.6.0): the same options as the switches under the chart, like RouteLite's Market
-- settings. The chart itself is one view shown in two places: its own window (Tools > Charts, /ahc, clicking an item)
-- and the Charts tab of the auction house; changing an option here redraws both.
BUILD.charts = function(p)
  Header(p, "Settings: charts")
  local C = GF.Charts
  p.styles = {}
  for i, st in ipairs({ { "line", "Line" }, { "range", "Range" }, { "candle", "Candle" }, { "table", "Table" } }) do
    p.styles[i] = Check(p, "Chart: " .. st[2], 0, -24 - (i - 1) * 18, function() return C.ChartStyle() == st[1] end,
      function() C.ChartSet("style", st[1]) end)
  end
  p.days = {}
  for i, d in ipairs({ 3, 7, 21 }) do
    p.days[i] = Check(p, ("Days shown: %d"):format(d), 200, -24 - (i - 1) * 18, function() return C.ChartDays() == d end,
      function() C.ChartSet("days", d) end, d == 21 and "Everything Auctionator keeps (about three weeks)." or nil)
  end
  p.vol = Check(p, "How many were listed (bars)", 0, -104, function() return C.ChartOn("vol") end, function() C.ChartToggle("vol") end,
    "Bars along the bottom of the chart.")
  p.avg = Check(p, "Average price line", 0, -122, function() return C.ChartOn("avg") end, function() C.ChartToggle("avg") end,
    "A dashed line at the average price of the days shown.")
  p.band = Check(p, "Low to high band", 0, -140, function() return C.ChartOn("band") end, function() C.ChartToggle("band") end,
    "Line chart only: a soft bar from each day's lowest to highest price.")
  p.spark = Check(p, "Small charts in the list", 0, -158, function() return C.ChartOn("spark") end, function() C.ChartToggle("spark") end,
    "A tiny line of each item's days beside its name.")
  p.open = Button(p, "Open the charts", 0, -190, 130, 20, function() C.Open() end, { "Charts", "Every item Auctionator priced, with its days. The same view is in the Charts tab of the auction house, and /ahc opens it anywhere." })
  p.refresh = Button(p, "Read prices again", 136, -190, 130, 20, function() C.dirty = true; C.Refresh(); p.Refresh() end)
  p.status = Text(p, 0, -222, W - SIDE - 30); p.status:SetWordWrap(true)
  p.Refresh = function()
    for _, c in ipairs(p.styles) do c:Sync() end
    for _, c in ipairs(p.days) do c:Sync() end
    p.vol:Sync(); p.avg:Sync(); p.band:Sync(); p.spark:Sync()
    local ok, t = pcall(C.StatusText)
    p.status:SetText(ok and t or "")
  end
end

BUILD.look = function(p)
  Header(p, "Settings: look")
  p.checks = {}
  for i, name in ipairs(GF.SKINS) do
    local label = (name == "auto") and "Auto (your side)" or (name:sub(1, 1):upper() .. name:sub(2))
    p.checks[i] = Check(p, label, 0, -24 - (i - 1) * 18, function()
      if name == "auto" then return GF.DB().theme == nil end
      return GF.DB().theme == name
    end, function() GF.ThemeSet(name) end)
  end
  p.Refresh = function() for _, c in ipairs(p.checks) do c:Sync() end end
end

BUILD.bar = function(p)
  Header(p, "Settings: bar & minimap")
  p.bar = Check(p, "Show the farm bar", 0, -24, function() local b = GF.FarmBar and GF.FarmBar(); return b ~= nil and b:IsShown() end,
    function() GF.FarmToggle() end)
  p.mm = Check(p, "Minimap button (the gold coin)", 0, -44, function() return not GF.DB().minimapHidden end,
    function() GF.MinimapToggle() end, "Left-click: the farm bar. Right-click: the calculator. Shift-click: this menu. Drag it around the minimap.")
  p.sizeFarm = Slider(p, "Farm bar size", 0, -76, 60, 160, function() return math.floor(GF.WindowScale("farm") * 100 + 0.5) end,
    function(v) GF.SetWindowScale("farm", v / 100, true) end)
  p.sizeCalc = Slider(p, "Calculator size", 0, -98, 60, 160, function() return math.floor(GF.WindowScale("calc") * 100 + 0.5) end,
    function(v) GF.SetWindowScale("calc", v / 100, true) end)
  p.hint = Text(p, 0, -126, W - SIDE - 30); p.hint:SetWordWrap(true)
  p.mapPins = Check(p, "Where to farm: spawn pins on the world map", 0, -156, function() return GF.WhereOpt().mapPins end,
    function() local o = GF.WhereOpt(); o.mapPins = not o.mapPins; GF.WherePinsRefresh() end)
  p.miniPins = Check(p, "Where to farm: spawn pins on the minimap", 0, -174, function() return GF.WhereOpt().miniPins end,
    function() local o = GF.WhereOpt(); o.miniPins = not o.miniPins; GF.WherePinsRefresh() end)
  p.hint:SetText("|cff9d9d9dA window's size applies once it has been opened. You can also drag the grip in its corner.|r")
  p.ring = Slider(p, "Route spot size", 0, -200, 6, 20, function() return GF.RouteOpt().ring end,
    function(v) GF.RouteOpt().ring = v; GF.RouteDrawRefresh() end)
  local syncRing = p.ring.Sync
  function p.ring:Sync() syncRing(self); self.value:SetText(GF.RouteOpt().ring .. " px") end
  p.Refresh = function() p.bar:Sync(); p.mm:Sync(); p.sizeFarm:Sync(); p.sizeCalc:Sync(); p.mapPins:Sync(); p.miniPins:Sync(); p.ring:Sync() end
end

BUILD.xp = function(p)
  Header(p, "Settings: XP bar")
  p.on = Check(p, "XP on the game's XP bar", 0, -24, function() return GF.XPOpt("on") end, function() GF.XPToggle("on") end,
    "A green part for the quests ready to turn in, and the line of text. The game's bar itself is never changed.")
  p.text = Check(p, "Text", 0, -42, function() return GF.XPOpt("text") end, function() GF.XPToggle("text") end)
  p.parts = {}
  for i, k in ipairs(GF.XP_PARTS) do
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    p.parts[i] = Check(p, GF.XP_PART_LABEL[k], 16 + col * 200, -62 - row * 18, function() return GF.XPOpt(k) end, function() GF.XPToggle(k) end)
    p.parts[i]:SetWidth(190)
  end
  local y = -62 - math.ceil(#GF.XP_PARTS / 2) * 18 - 8
  p.bg = Slider(p, "Text background", 0, y, 0, 100, function() return GF.XPOpt("bg") end, function(v) GF.XPSet("bg", v) end)
  p.size = Slider(p, "Text size", 0, y - 22, 8, 20, function() return GF.XPOpt("size") end, function(v) GF.XPSet("size", v) end)
  local syncSize = p.size.Sync
  function p.size:Sync() syncSize(self); self.value:SetText(tostring(GF.XPOpt("size"))) end
  p.move = Button(p, "Move the text", 0, y - 50, 120, 20, function() GF.XPUnlock(not GF.XPUnlocked()); p.Refresh() end,
    { "Move the text", "Unlocks the XP text: drag it anywhere on screen, then click Lock." })
  p.reset = Button(p, "Back on the bar", 126, y - 50, 120, 20, function() GF.XPResetPos(); p.Refresh() end)
  p.tip = Check(p, "More lines on the XP bar's tooltip", 0, y - 78, function() return GF.XPOpt("tip") end, function() GF.XPToggle("tip") end)
  p.Refresh = function()
    p.on:Sync(); p.text:Sync(); p.tip:Sync(); p.bg:Sync(); p.size:Sync()
    for _, c in ipairs(p.parts) do c:Sync() end
    p.move:SetText(GF.XPUnlocked() and "Lock" or "Move the text")
  end
end

BUILD.where = function(p)
  Header(p, "Where to farm")
  p.sort = Button(p, "", W - SIDE - 130, 2, 106, 16, function()
    GF.WhereSortCycle(); p.Search() end, { "Sort", "Per hour, drop chance, level, or your zone first." })
  p.edit = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  p.edit:SetSize(190, 18); p.edit:SetPoint("TOPLEFT", 6, -20)
  p.edit:SetAutoFocus(false)
  p.edit:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    local m = p.pick.list and p.pick.list[1]
    if p.pick:IsShown() and m then p.Choose(m) else p.Search() end
  end)
  p.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); p.pick:Hide() end)
  p.edit:SetScript("OnTextChanged", function(self, user) if user then p.ShowPicks() end end)
  -- the pick list: the items whose name has what you typed, best first; click one to search it
  local PICKS = 10
  p.pick = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.pick:SetPoint("TOPLEFT", 0, -40); p.pick:SetSize(260, PICKS * 15 + 18)
  if p.pick.SetFrameLevel then p.pick:SetFrameLevel((p:GetFrameLevel() or 1) + 20) end
  p.pick.bg = p.pick:CreateTexture(nil, "BACKGROUND"); p.pick.bg:SetAllPoints(); p.pick.bg:SetColorTexture(0.05, 0.045, 0.035, 0.97)
  p.pick.edge = p.pick:CreateTexture(nil, "BORDER"); p.pick.edge:SetPoint("TOPLEFT", -1, 1); p.pick.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  p.pick.edge:SetColorTexture(0.76, 0.65, 0.43, 0.8)
  p.pick.rows = {}
  for i = 1, PICKS do
    local b = CreateFrame("Button", nil, p.pick)
    b:SetSize(256, 15); b:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 15)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.15)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.text:SetPoint("LEFT", 4, 0); b.text:SetWidth(248); b.text:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self) if self.m then p.Choose(self.m) end end)
    p.pick.rows[i] = b
  end
  p.pick.more = Text(p.pick, 6, -4 - PICKS * 15, 248)
  p.pick:Hide()
  function p.ShowPicks()
    local list, total = GF.WhereMatches(p.edit:GetText(), PICKS)
    p.pick.list = list
    if #list == 0 then p.pick:Hide(); return end
    for i, b in ipairs(p.pick.rows) do
      local m = list[i]
      b.m = m
      if m then b.text:SetText(("|cff%s%s|r"):format(QCOL[m.q or 1] or "ffffff", m.name)); b:Show() else b:Hide() end
    end
    p.pick.more:SetText(total > #list and ("|cff9d9d9d%d more: type more of the name|r"):format(total - #list) or "")
    p.pick:SetHeight(#list * 15 + (total > #list and 18 or 4))
    p.pick:Show()
  end
  function p.Choose(m)
    p.pick:Hide()
    p.edit:SetText(m.name)
    if p.edit.ClearFocus then p.edit:ClearFocus() end
    p.Search(m.id)
  end
  GF.AddTooltip(p.edit, "Item", "Type part of a name: the matching items drop down, click one. Or shift-click an item from your bags.")
  p.chart = Button(p, "Chart", 200, -20, 44, 18, function()
    if p.item and GF.Charts and GF.Charts.Open then GF.Charts.Open(p.item) end end,
    { "Price chart", "The searched item's Auctionator prices, day by day." })
  p.info = Text(p, 248, -22, W - SIDE - 272, "GameFontHighlightSmall", "RIGHT")
  p.t = Table(p, -44, { { "Mob", 0, 128 }, { "Lvl", 130, 34 }, { "Zone", 166, 88 }, { "Drop", 254, 34, "RIGHT" },
    { "Spawns", 290, 34, "RIGHT" }, { "Est. /h", 326, 70, "RIGHT" } })
  p.t.empty = "Type an item above: cloth, essences, patterns, leather..."
  local by = -44 - 22 - ROWS * 15 - 22
  local function Sel() return p.sel end
  p.show = Button(p, "Show spawns", 0, by, 92, 20, function()
    local r = Sel(); if not r then return end
    local t = GF.WhereTarget()
    if t and t.mob == r.mob and t.map == r.map then GF.WhereClear() else GF.WhereShow(r); GF.WhereOpenMap(r) end
    p.Refresh() end,
    { "Spawn points", "Skull pins on the world map and the minimap for the picked mob. Click again to take them off." })
  p.way = Button(p, "Set waypoint", 96, by, 86, 20, function() local r = Sel(); if r then GF.WhereShow(r); GF.WhereWaypoint(r) end; p.Refresh() end,
    { "Waypoint", "On the nearest spawn when you are in that zone, else on the busiest spot." })
  p.start = Button(p, "Start targeted farm", 186, by, 118, 20, function()
    local t = GF.WhereTarget()
    if t and t.need then GF.WhereStop() else local r = Sel(); if r then GF.WhereStart(r) end end
    p.Refresh() end,
    { "Targeted farm", "Pins, a waypoint, the farm session running, and the bar counts the item in your bags up to the goal." })
  p.minus = Button(p, "-", 308, by + 1, 18, 18, function() GF.WhereNeedStep(-1); p.Refresh() end)
  p.need = Text(p, 328, by - 4, 40, "GameFontHighlightSmall", "CENTER")
  p.plus = Button(p, "+", 370, by + 1, 18, 18, function() GF.WhereNeedStep(1); p.Refresh() end)
  p.t.onClick = function(d) p.sel = d.row; p.Draw() end
  -- shift-click an item (bags, loot, chat) while the box has the cursor: its name goes in the box
  if hooksecurefunc and rawget(_G, "ChatEdit_InsertLink") then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      if not (p:IsVisible() and p.edit.HasFocus and p.edit:HasFocus() and type(link) == "string") then return end
      local id = tonumber(link:match("item:(%d+)"))
      if id then p.edit:SetText(GF.LootItemName(id)); p.Search() end
    end)
  end

  function p.Search(id)
    local q = p.edit:GetText()
    local item = id or GF.WhereFind(q)
    if p.pick then p.pick:Hide() end
    p.item, p.sel = item, nil
    if item then
      p.rows, p.hidden = GF.WhereRows(item)
      for _, r in ipairs(p.rows) do r.item = item end
      p.sel = p.rows[1]
      -- keep the target's row picked when it is in the list
      local t = GF.WhereTarget()
      if t and t.item == item then for _, r in ipairs(p.rows) do if r.mob == t.mob and r.map == t.map then p.sel = r end end end
    else
      p.rows, p.hidden = {}, 0
    end
    p.Draw()
  end
  function p.Draw()
    local data, item = {}, p.item
    local t = GF.WhereTarget()
    for _, r in ipairs(p.rows or {}) do
      local lvl = r.lo and ((r.lo == r.hi) and tostring(r.lo) or (r.lo .. "-" .. r.hi)) or "?"
      local name = GF.FarmShort(r.name, 22) .. (r.elite and " |cffff9933elite|r" or "") .. (r.skin and " |cff9d9d9d(skin)|r" or "")
      if t and t.mob == r.mob and t.map == r.map then name = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:10|t " .. name end
      local est = r.per >= 0.5 and ("|cffffd100~%d|r |cff9d9d9d·|r %s"):format(math.floor(r.per + 0.5), GF.FarmMoneyShort(r.value)) or "|cff9d9d9dfew|r"
      data[#data + 1] = { row = r, lit = (r == p.sel), cells = { name, lvl, GF.FarmShort(r.zone, 16), "|cff40ff40" .. GF.WhereChance(r.p) .. "|r", tostring(r.n), est } }
    end
    if p.chart.SetEnabled then p.chart:SetEnabled(item and true or false) end
    if item then
      local price, src = GF.WhereItemValue(item)
      p.info:SetText(("|cff1eff00%s|r  %s %s"):format(GF.FarmShort(GF.LootItemName(item), 16), src == "ah" and "AH" or "vendor", GF.FarmMoney(price)))
      p.t.empty = "No mob in the open world drops it."
    else
      p.info:SetText("")
      p.t.empty = (p.edit:GetText() or "") ~= "" and "No mob drops an item by that name." or "Type an item above: cloth, essences, patterns, leather..."
    end
    local foot = item and (("%d places · est. at up to 50 kills/h, fewer where spawns are few"):format(#data)
      .. ((p.hidden or 0) > 0 and (", %d more in dungeons"):format(p.hidden) or "")) or ""
    p.t:Set(data, foot)
    p.sort:SetText("Sort: " .. GF.WHERE_SORT_LABEL[GF.WhereOpt().sort])
    p.need:SetText(("Goal %d"):format(GF.WhereOpt().need))
    local on = t and p.sel and t.mob == p.sel.mob and t.map == p.sel.map
    p.show:SetText(on and "Hide spawns" or "Show spawns")
    p.start:SetText((t and t.need) and "Stop targeted farm" or "Start targeted farm")
  end
  p.Refresh = function()
    if not p.rows then
      local t = GF.WhereTarget()
      if t and t.item then p.edit:SetText(GF.LootItemName(t.item)); p.Search(); return end
    end
    p.Draw()
  end
end

BUILD.routes = function(p)
  Header(p, "Routes")
  local KINDS = { { "m", "Mining" }, { "h", "Herbs" }, { "both", "Both" }, { "f", "Fishing" } }
  local KNAME = { m = "Mining", h = "Herbs", both = "Both", f = "Fishing" }
  p.tabs = {}
  for i, k in ipairs(KINDS) do
    p.tabs[i] = Button(p, k[2], (i - 1) * 58, -18, 56, 18, function() GF.RouteOpt().kind = k[1]; p.sel = nil; p.Refresh(); if p.picker:IsShown() then p.ShowPicker() end end)
    p.tabs[i].kind = k[1]
  end
  p.speed = Button(p, "", W - SIDE - 130, 2, 106, 16, function()
    local o, i = GF.RouteOpt(), 1
    for k, v in ipairs(GF.ROUTE_SPEEDS) do if v == o.speed then i = k end end
    o.speed = GF.ROUTE_SPEEDS[i % #GF.ROUTE_SPEEDS + 1]
    p.Refresh() end, { "Your speed", "On foot, or with a 30, 40, 60 or 100% faster mount or boost. Loop times and gold an hour use it; hover a zone for all of them." })
  p.skill = Text(p, 236, -22, 160, "GameFontHighlightSmall")
  local TW = 232
  p.t = Table(p, -44, { { "Zone", 0, 100 }, { "Spots", 102, 36, "RIGHT" }, { "Loop", 140, 44, "RIGHT" }, { "/h", 186, 46, "RIGHT" } }, TW)
  p.t.empty = "No spots you can gather at your skill (or none ticked)."
  p.map = CreateFrame("Frame", nil, p)
  p.map:SetPoint("TOPLEFT", TW + 10, -46); p.map:SetSize(150, 100)
  p.map.bg = p.map:CreateTexture(nil, "BACKGROUND"); p.map.bg:SetAllPoints(); p.map.bg:SetColorTexture(0.29, 0.18, 0.1, 0.9)
  p.mapTitle = Text(p, TW + 10, -150, 150, "GameFontHighlightSmall")
  -- where the route is drawn once started
  p.onMap = Check(p, "Route on the world map", TW + 6, -196, function() return GF.RouteOpt().onMap end,
    function() local o = GF.RouteOpt(); o.onMap = not o.onMap; GF.RouteDrawRefresh() end, "The loop, its spots and the next one, on the zone's world map.")
  p.onMini = Check(p, "Route on the minimap", TW + 6, -214, function() return GF.RouteOpt().onMini end,
    function() local o = GF.RouteOpt(); o.onMini = not o.onMini; GF.RouteDrawRefresh() end, "The loop around you on the minimap, cut to its edge.")
  p.onMap:SetWidth(156); p.onMini:SetWidth(156)
  -- which ores / herbs count: a list of tick boxes over the page
  p.pick = Button(p, "", TW + 10, -234, 150, 18, function() if p.picker:IsShown() then p.picker:Hide() else p.ShowPicker() end end,
    { "Which ones", "Tick only the ores or herbs you want, say Mithril and Truesilver: the zones, loops and gold an hour use only those spots." })
  p.picker = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.picker:SetPoint("TOPLEFT", 96, -16); p.picker:SetSize(296, 100)
  if p.picker.SetFrameLevel then p.picker:SetFrameLevel((p:GetFrameLevel() or 1) + 40) end
  GF.Style(p.picker, 0.98)
  p.picker:EnableMouse(true)
  p.picker:Hide()
  p.picker.title = Text(p.picker, 8, -6, 200, "GameFontNormalSmall")
  p.picker.checks = {}
  p.picker.all = Button(p.picker, "All", 0, 0, 50, 16, function() for _, g in ipairs(p.groups or {}) do GF.RouteSetGroup(g.name, true) end; p.ShowPicker(); p.Refresh() end)
  p.picker.none = Button(p.picker, "None", 0, 0, 50, 16, function() for _, g in ipairs(p.groups or {}) do GF.RouteSetGroup(g.name, false) end; p.ShowPicker(); p.Refresh() end)
  p.picker.done = Button(p.picker, "Done", 0, 0, 60, 16, function() p.picker:Hide() end)
  function p.ShowPicker()
    local o, pk = GF.RouteOpt(), p.picker
    p.groups = GF.RouteGroups(o.kind)
    local rows = math.ceil(#p.groups / 2)
    pk.title:SetText(o.kind == "m" and "Ores in your routes" or o.kind == "h" and "Herbs in your routes" or o.kind == "f" and "Pools in your routes" or "Ores and herbs in your routes")
    for i, g in ipairs(p.groups) do
      local c = pk.checks[i]
      if not c then
        c = Check(pk, "", 0, 0, function() return c and GF.RouteGroupOn(c.group) end, function() GF.RouteSetGroup(c.group, not GF.RouteGroupOn(c.group)); p.Refresh() end)
        c:SetWidth(140); pk.checks[i] = c
      end
      c.group = g.name
      local have = GF.RouteSkill(g.kind)
      local low = have and have < g.skill
      c.label:SetText(GF.FarmShort(g.name:gsub(" Vein$", ""):gsub(" Deposit$", ""):gsub(" Mineral$", ""):gsub(" School$", ""), 17) ..
        (g.kind == "f" and "" or ((low and " |cffff5555" or " |cff9d9d9d") .. g.skill .. "|r")))
      c:ClearAllPoints(); c:SetPoint("TOPLEFT", 6 + ((i > rows) and 146 or 0), -22 - ((i - 1) % rows) * 15)
      c:Sync(); c:Show()
    end
    for i = #p.groups + 1, #pk.checks do pk.checks[i]:Hide() end
    local fy = -22 - rows * 15 - 6
    pk.all:ClearAllPoints(); pk.all:SetPoint("TOPLEFT", 8, fy)
    pk.none:ClearAllPoints(); pk.none:SetPoint("TOPLEFT", 62, fy)
    pk.done:ClearAllPoints(); pk.done:SetPoint("TOPRIGHT", -8, fy)
    pk:SetHeight(-fy + 24)
    pk:Show()
  end
  local by = -44 - 22 - ROWS * 15 - 22
  p.start = Button(p, "Start route", 0, by, 96, 20, function()
    if GF.RouteActive() then GF.RouteStop() elseif p.sel then GF.RouteStart(p.sel.map) end
    p.Refresh() end, { "Route", "Draws the loop on the world map and the minimap, sets the waypoint on the next spot, and the bar counts the spots." })
  p.show = Button(p, "Show on map", 100, by, 96, 20, function()
    local a = GF.RouteActive()
    GF.RouteShowMap((a and a.map) or (p.sel and p.sel.map), GF.RouteOpt().kind) end)
  p.legend = Text(p, 204, by - 4, 190, "GameFontHighlightSmall")
  local ring = "|TInterface\\AddOns\\GoldFarmCalc\\Media\\Ring:12:12:0:0:32:32:0:32:0:32:%d:%d:%d|t"
  p.legend:SetText(ring:format(127, 208, 255) .. " ore " .. ring:format(64, 255, 64) .. " herb " .. ring:format(255, 178, 51) .. " pool  |cff9d9d9dhover: times|r")
  p.t.onClick = function(d) p.sel = d.z; p.Draw() end
  p.t.onEnter = function(d, btn)
    if not GameTooltip then return end
    local z = d.z
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:SetText(z.zone, 1, 0.82, 0)
    GameTooltip:AddLine(("%d spots, %d yards a lap, about %.0f %s up"):format(z.count, z.len, z.up or z.nodes, z.kind == "f" and "pools" or "nodes"), 1, 1, 1)
    for _, sp in ipairs(GF.ROUTE_SPEEDS) do
      local t = GF.RouteLapTime(z.len, z.nodes, sp)
      local mine = sp == GF.RouteOpt().speed
      GameTooltip:AddDoubleLine((mine and "> " or "") .. GF.RouteSpeedLabel(sp), ("%s a lap  %s/h"):format(GF.RouteClock(t), GF.FarmMoneyShort(GF.RoutePerHour(z, sp))),
        mine and 1 or 0.8, mine and 0.82 or 0.8, mine and 0 or 0.8, 1, 1, 1)
    end
    GameTooltip:AddLine(z.kind == "f" and "Lap: running the loop plus about 9 s a catch at each pool." or "Lap: running the loop plus 5 s at each node.", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Gold: everything a node gives (stone, gems, trunks...) at Auctionator prices.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end
  function p.Draw()
    local o = GF.RouteOpt()
    for _, b in ipairs(p.tabs) do b:SetText((b.kind == o.kind and "|cffffd100" or "|cff9d9d9d") .. KNAME[b.kind] .. "|r") end
    p.speed:SetText(GF.RouteSpeedLabel(o.speed))
    local sm, sh = GF.RouteSkill("m"), GF.RouteSkill("h")
    if o.kind == "f" then
      p.skill:SetText(("|cff9d9d9dFishing|r %s"):format(GF.RouteSkill("f") or "?"))
      sm = true      -- pools need no skill of their own
    elseif o.kind == "m" then p.skill:SetText(("|cff9d9d9dMining|r %s"):format(sm or "?")); sh = nil
    elseif o.kind == "h" then p.skill:SetText(("|cff9d9d9dHerbalism|r %s"):format(sh or "?")); sm = nil
    else p.skill:SetText(("|cff9d9d9dMining|r %s  |cff9d9d9dHerb|r %s"):format(sm or "?", sh or "?")) end
    local data = {}
    for _, z in ipairs(p.zones or {}) do
      local t = GF.RouteLapTime(z.len, z.nodes, o.speed)
      data[#data + 1] = { z = z, lit = (p.sel == z), cells = { GF.FarmShort(z.zone, 16), tostring(z.count), GF.RouteClock(t), GF.FarmMoneyShort(GF.RoutePerHour(z, o.speed)) } }
    end
    p.t:Set(data, (sm or sh) and "" or "No skill found: all spots count")
    local a = GF.RouteActive()
    local z = p.sel
    if z then
      z = GF.RouteZone(z.map, o.kind, true)
      p.sel = z
      local w, h = GF.RouteZoneYards(z.map)
      local pw, ph = 150, math.floor(150 * h / w + 0.5)
      p.map:SetSize(pw, ph)
      GF.RouteDrawPreview(p.map, z, pw, ph)
      if not a then GF.RoutePreview(z) end
      p.mapTitle:ClearAllPoints(); p.mapTitle:SetPoint("TOPLEFT", p.map, "BOTTOMLEFT", 0, -3)
      p.mapTitle:SetText(("|cffffd100%s|r |cff9d9d9d· %d spots|r"):format(z.zone, z.count))
      p.map:Show()
    else
      p.map:Hide(); p.mapTitle:SetText("")
    end
    p.start:SetText(a and "Stop route" or "Start route")
    p.onMap:Sync(); p.onMini:Sync()
    local lbl = GF.RouteGroupsLabel(o.kind)
    p.pick:SetText(("%s: %s"):format(o.kind == "m" and "Ores" or o.kind == "h" and "Herbs" or o.kind == "f" and "Pools" or "Ores & herbs", lbl))
    if p.picker:IsShown() then for _, c in ipairs(p.picker.checks) do if c:IsShown() then c:Sync() end end end
  end
  p.Refresh = function()
    p.zones = GF.RouteZones(GF.RouteOpt().kind)
    if p.sel then for _, z in ipairs(p.zones) do if z.map == p.sel.map then p.sel = z end end end
    p.sel = p.sel or p.zones[1]
    p.Draw()
  end
end

-- Settings > Mailbox: the "Send to" list beside the mailbox, and your favourites (up, down, remove, add)
BUILD.mail = function(p)
  Header(p, "Settings: Mailbox")
  local m = function() return GF.MailDB() end
  p.panel = Check(p, "Favourites beside the mailbox", 0, -24, function() return m().panel end,
    function() GF.MailToggle(not m().panel) end, "A \"Send to\" list on the right of the mail window. Click a name to send mail to it.")
  p.alts = Check(p, "List my other characters", 0, -42, function() return m().showAlts end,
    function() m().showAlts = not m().showAlts; GF.MailRefresh() end,
    "Same realm and side. Each one is added the first time you log in on it.")
  p.recent = Check(p, "List the last 5 people I sent mail to", 0, -60, function() return m().showRecent end,
    function() m().showRecent = not m().showRecent; GF.MailRefresh() end)
  p.head = Text(p, 0, -86, 300, "GameFontNormalSmall")
  local FAVS = 8
  p.rows = {}
  for i = 1, FAVS do
    local y = -102 - (i - 1) * 18
    local r = { name = Text(p, 4, y - 2, 200) }
    r.up = Button(p, "up", 220, y, 34, 16, function() if r.who then GF.MailMoveFav(r.who, -1); p.Refresh() end end)
    r.down = Button(p, "down", 258, y, 42, 16, function() if r.who then GF.MailMoveFav(r.who, 1); p.Refresh() end end)
    r.del = Button(p, "remove", 304, y, 56, 16, function()
      local who = r.who
      if who then GF.Confirm(("Take %s off your favourites?"):format(who), "Remove", function() GF.MailRemoveFav(who); p.Refresh() end) end
    end)
    p.rows[i] = r
  end
  local ay = -102 - FAVS * 18 - 6
  p.edit = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  p.edit:SetSize(150, 18); p.edit:SetPoint("TOPLEFT", 6, ay)
  p.edit:SetAutoFocus(false)
  local function AddTyped()
    local n = GF.MailAddFav(p.edit:GetText())
    if n then GF.Print(n .. " is a favourite at the mailbox."); p.edit:SetText("")
    else GF.Print("Type a character name first (no comma or semicolon).") end
    p.edit:ClearFocus(); p.Refresh()
  end
  p.edit:SetScript("OnEnterPressed", AddTyped)
  p.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  p.add = Button(p, "Add", 164, ay, 50, 18, AddTyped, { "Add a favourite", "Type a name on the left, then Add (or Enter)." })
  p.note = Text(p, 0, ay - 26, W - SIDE - 30)
  p.note:SetText("|cff9d9d9dShared by all your characters. Also: /gfc mail add Name, /gfc mail remove Name.|r")
  p.Refresh = function()
    p.panel:Sync(); p.alts:Sync(); p.recent:Sync()
    local favs = GF.MailFavs()
    p.head:SetText(("Favourites on %s"):format((GetRealmName and GetRealmName()) or "this realm")
      .. (#favs == 0 and "   |cff9d9d9dnone yet|r" or (#favs > FAVS and ("   |cff9d9d9d(first %d of %d)|r"):format(FAVS, #favs) or "")))
    for i, r in ipairs(p.rows) do
      local n = favs[i]
      r.who = n
      r.name:SetText(n and (GF.MAIL_STAR .. " " .. n) or "")
      for _, b in ipairs({ r.up, r.down, r.del }) do if n then b:Show() else b:Hide() end end
      if n and r.up.SetEnabled then r.up:SetEnabled(i > 1); r.down:SetEnabled(i < #favs) end
    end
  end
end

-- Professions: the cheapest path from your skill to 300 (Path), what to buy for the next steps (Shopping), and for
-- Fishing the zones to fish at your skill. Logic in Professions.lua.
BUILD.profs = function(p)
  Header(p, "Professions")
  local PW = W - SIDE - 24
  local CHARW = 5.6
  p.tabs = {}
  p.opts = Button(p, "Options", PW - 62, 2, 62, 16, function() if p.optBox:IsShown() then p.optBox:Hide() else p.optBox:Show() end end,
    { "Options", "The panel at the profession window, the chat lines, the farm bar line." })
  p.status = Text(p, 0, -40, PW - 120, "GameFontHighlightSmall")
  p.viewPath = Button(p, "Path", PW - 112, -36, 54, 18, function() GF.ProfOpt().view = "path"; p.Refresh() end,
    { "Path", "Every step from your skill to 300: what to make and how many, at today's prices." })
  p.viewShop = Button(p, "Shopping", PW - 56, -36, 56, 18, function() GF.ProfOpt().view = "shop"; p.Refresh() end,
    { "Shopping", "What the next steps take, less what you have in your bags and bank." })
  p.pt = Table(p, -58, { { "Skill", 0, 52 }, { "Make", 54, 188 }, { "How many", 244, 62, "RIGHT" }, { "Cost", 308, PW - 312, "RIGHT" } })
  p.ft = Table(p, -58, { { "Zone", 0, 110 }, { "Lost", 112, 40, "RIGHT" }, { "Worth a catch", 156, 84, "RIGHT" }, { "Most caught", 244, PW - 248, "RIGHT" } })
  p.t = p.pt
  -- two tables share the place: show one
  local function TShow(t, on)
    local all = { t.foot, t.rule }
    for _, h in ipairs(t.head) do all[#all + 1] = h end
    for _, r in ipairs(t.rows) do
      all[#all + 1] = r.btn; all[#all + 1] = r.hl
      for _, c in ipairs(r.cells) do all[#all + 1] = c end
    end
    for _, f in ipairs(all) do if on then f:Show() else f:Hide() end end
    if not on then t.prev:Hide(); t.next:Hide() end
  end
  local function Use(t)
    if p.t ~= t then TShow(p.t, false); TShow(t, true); p.t = t end
  end
  local by = -58 - 22 - ROWS * 15 - 20
  p.b1 = Button(p, "", 0, by, 150, 20, function() if p.b1.fn then p.b1.fn() end end)
  p.b2 = Button(p, "", 154, by, 110, 20, function() if p.b2.fn then p.b2.fn() end end)
  p.b3 = Button(p, "", 268, by, PW - 268, 20, function() if p.b3.fn then p.b3.fn() end end)
  -- options: a small box over the page
  p.optBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.optBox:SetPoint("TOPRIGHT", 0, -18); p.optBox:SetSize(270, 74)
  if p.optBox.SetFrameLevel then p.optBox:SetFrameLevel((p:GetFrameLevel() or 1) + 40) end
  GF.Style(p.optBox, 0.98); p.optBox:EnableMouse(true); p.optBox:Hide()
  local o = function() return GF.ProfOpt() end
  p.optBench = Check(p.optBox, "Cheapest skill-up at the profession window", 6, -6, function() return o().bench end,
    function() o().bench = not o().bench; GF.BenchRefresh() end, "A small panel beside the game's profession window, ranking the recipes you know by gold a point.")
  p.optChat = Check(p.optBox, "Chat line when a step is done", 6, -24, function() return o().chat end,
    function() o().chat = not o().chat end, "One line: the next step, or the trainer to visit when you can't go higher.")
  p.optBar = Check(p.optBox, "This profession's step on the farm bar", 6, -42, function() return o().bar and o().barKey == p.key end,
    function()
      if o().bar and o().barKey == p.key then o().bar = false else o().bar = true; o().barKey = p.key end
      local b = GF.FarmBar and GF.FarmBar()
      if o().bar and b and not b:IsShown() and GF.FarmToggle then GF.FarmToggle() end
      if GF.FarmBarRefresh then GF.FarmBarRefresh() end end,
    "In place of the session time: Tailoring 142  Bolt of Silk Cloth to 145. A Where to farm goal or a route comes first.")
  for _, c in ipairs({ p.optBench, p.optChat, p.optBar }) do c:SetWidth(258) end

  local function Cols(names)
    for i, n in ipairs(names) do p.t.head[i]:SetText("|cff9d9d9d" .. n .. "|r") end
  end
  -- the professions as tabs: yours first, the rest under More
  local function Tabs()
    local skills = GF.ProfSkills()
    p.skills = skills
    local list = {}
    for i, d in ipairs(GF.DATA.PROF or {}) do if skills[d[1]] then list[#list + 1] = d[1] end end
    if skills.fishing then list[#list + 1] = "fishing" end
    local sel = GF.ProfOpt().sel
    if not sel or (not skills[sel] and not GF.ProfOpt().selOther) then sel = list[1] or (GF.DATA.PROF[1] and GF.DATA.PROF[1][1]) end
    local shown = {}
    for _, k in ipairs(list) do shown[#shown + 1] = k end
    local inList = false
    for _, k in ipairs(shown) do if k == sel then inList = true end end
    if not inList and sel then shown[#shown + 1] = sel end
    local x = 0
    for i, k in ipairs(shown) do
      local b = p.tabs[i]
      if not b then
        b = Button(p, "", 0, -18, 60, 18, function(self) GF.ProfOpt().sel = self.key; GF.ProfOpt().selOther = not (p.skills or {})[self.key]; p.sel = nil; p.Refresh() end)
        p.tabs[i] = b
      end
      local name = k == "fishing" and "Fishing" or select(3, GF.ProfInfo(GF.ProfIndex(k)))
      local w = math.floor(#name * CHARW + 14)
      b.key = k; b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -18)
      b:SetText((k == sel and "|cffffd100" or "|cff9d9d9d") .. name .. "|r"); b:Show()
      x = x + w + 2
    end
    for i = #shown + 1, #p.tabs do p.tabs[i]:Hide() end
    if not p.more then
      p.more = Button(p, "More", 0, -18, 44, 18, function() p.ShowMore() end, { "Other professions", "See the path of a profession you don't have." })
    end
    p.more:ClearAllPoints(); p.more:SetPoint("TOPLEFT", math.min(x, PW - 44), -18)
    return sel
  end
  -- More: every profession, as a pick list
  p.moreBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.moreBox:SetPoint("TOPLEFT", 0, -38); p.moreBox:SetSize(150, 10 * 15 + 8)
  if p.moreBox.SetFrameLevel then p.moreBox:SetFrameLevel((p:GetFrameLevel() or 1) + 40) end
  GF.Style(p.moreBox, 0.98); p.moreBox:EnableMouse(true); p.moreBox:Hide()
  p.moreBox.rows = {}
  function p.ShowMore()
    if p.moreBox:IsShown() then p.moreBox:Hide(); return end
    local all = {}
    for _, d in ipairs(GF.DATA.PROF or {}) do all[#all + 1] = { d[1], d[2] } end
    all[#all + 1] = { "fishing", "Fishing" }
    for i, a in ipairs(all) do
      local b = p.moreBox.rows[i]
      if not b then
        b = CreateFrame("Button", nil, p.moreBox); b:SetSize(142, 15); b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 15)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.15)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.text:SetPoint("LEFT", 4, 0)
        b:SetScript("OnClick", function(self) GF.ProfOpt().sel = self.key; GF.ProfOpt().selOther = not (p.skills or {})[self.key]; p.moreBox:Hide(); p.sel = nil; p.Refresh() end)
        p.moreBox.rows[i] = b
      end
      local s = (p.skills or {})[a[1]]
      b.key = a[1]; b.text:SetText(a[2] .. (s and (" |cff9d9d9d" .. s[1] .. "|r") or ""))
    end
    p.moreBox:SetHeight(#all * 15 + 8)
    p.moreBox:Show()
  end

  local function Btn(b, label, fn, tip)
    if not label then b:Hide(); return end
    b:SetText(label); b.fn = fn; b:Show()
    if tip then GF.AddTooltip(b, tip[1], tip[2]) end
  end

  local function OnEnter(d, btn)
    if d.spell then GF.ProfRecipeTip(btn, d.spell, d.at)
    elseif d.tip and GameTooltip then
      GameTooltip:SetOwner(btn, "ANCHOR_RIGHT"); GameTooltip:SetText(d.tip[1], 1, 0.82, 0)
      for k = 2, #d.tip do GameTooltip:AddLine(d.tip[k], 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end
  local function OnClick(d) if d.pick then p.sel = d.pick; p.Draw() end end
  for _, t in ipairs({ p.pt, p.ft }) do t.onEnter = OnEnter; t.onClick = OnClick end
  TShow(p.ft, false)

  local function DrawFishing(skill, max)
    Use(p.ft)
    local data = {}
    for _, st in ipairs(GF.FishTrainSteps(skill, max)) do
      data[#data + 1] = { lit = false, cells = { "|cff40c0ffTrain at " .. st.at .. "|r", "", "", "|cff40c0ff" .. GF.FarmShort(GF.ProfTrainerText(st), 30) .. "|r" },
        tip = { "Train at " .. st.at, ("Fishing stops at %d until you learn %s."):format(st.at, st.rank) } }
    end
    for _, z in ipairs(GF.FishZones(skill)) do
      local lost = z.catch >= 1 and "|cff40ff40none|r" or ("|cffff9933%d%%|r"):format(math.floor((1 - z.catch) * 100 + 0.5))
      data[#data + 1] = { zone = z, cells = { GF.FarmShort(z.zone, 16), lost, GF.FarmMoney(z.value),
        z.best and QName(GF.ProfItemName(z.best), GF.ProfItemQuality(z.best)) or "" },
        tip = { z.zone, ("Fish lost: %s at your skill (none from %d)."):format(z.catch >= 1 and "none" or (math.floor((1 - z.catch) * 100 + 0.5) .. "%"), z.base + 95),
          "Worth a catch: everything the zone gives, at Auctionator prices (vendor without), lost catches counted." } }
    end
    local per = GF.FishSkillChance(skill)
    p.t.empty = "No zone found."
    p.t:Set(data, ("At %d: about %s a point. Pools: Routes > Fishing."):format(skill, per >= 1 and "1 catch" or (("%.0f catches"):format(1 / per))))
    Btn(p.b1, "Fishing routes", function() GF.RouteOpt().kind = "f"; GF.MenuToggle("routes") end,
      { "Fishing routes", "Loops through the fishing pools (schools, wreckage...) of a zone." })
    Btn(p.b2, nil); Btn(p.b3, nil)
  end

  local function DrawPath(idx, skill, max, name)
    Use(p.pt)
    Cols({ "Skill", "Make", "How many", "Cost" })
    local path = GF.ProfPath(idx, skill, max)
    p.path = path
    local data, cur, total = {}, GF.ProfStepAt(path, skill), 0
    for i, s in ipairs(path) do
      if s.kind == "train" then
        data[#data + 1] = { cells = { "|cff40c0ff" .. s.at .. "|r", "|cff40c0ff" .. GF.FarmShort(GF.ProfTrainerText(s), 34) .. "|r", "", "" },
          tip = { ("Train %s at %d"):format(s.rank, s.at), GF.ProfTrainerText(s) .. ".",
            ("You can learn it from skill %d and level %d. Until then your skill stops at %d."):format(s.need, s.level, s.at) } }
      elseif s.kind == "none" then
        data[#data + 1] = { cells = { ("%d-%d"):format(s.from, s.to), "|cff9d9d9dNo recipe you can learn gives a point|r", "", "" },
          tip = { "Nothing to make here", "Patterns you know count once your profession window has been open. Without them, the trainer's recipes run out here." } }
      else
        local lit = (i == cur)
        local left = s.crafts
        if lit then left = 0; local r = GF.ProfRecipe(s.spell); for x = skill, s.to - 1 do left = left + 1 / GF.ProfChance(r, x) end end
        local done = s.to <= skill
        local cost = (s.missing or 0) > 0 and "|cff9d9d9d?|r" or GF.FarmMoney(lit and math.floor(s.each * math.ceil(left - 0.001)) or s.cost)
        if not done then total = total + ((s.missing or 0) > 0 and 0 or (lit and math.floor(s.each * math.ceil(left - 0.001)) or s.cost)) end
        local nm = GF.FarmShort(GF.ProfRecipeName(s.spell), 30)
        if GF.ProfVendorPattern(GF.ProfRecipe(s.spell)) and not done then nm = GF.FarmShort(GF.ProfRecipeName(s.spell), 22) .. " |cff9d9d9d(pattern)|r" end
        data[#data + 1] = { spell = s.spell, at = math.max(skill, s.from), lit = lit, cells = {
          (done and "|cff6f6f6f" or lit and "|cffffd100" or "") .. ("%d-%d"):format(s.from, s.to) .. "|r",
          done and ("|cff6f6f6f" .. nm .. "|r") or nm,
          done and "|cff6f6f6fdone|r" or (lit and ("%d more"):format(math.ceil(left - 0.001)) or ("~%d"):format(math.ceil(s.crafts - 0.001))),
          done and "" or cost } }
      end
    end
    -- the page that holds your step
    if cur then p.t.page = math.max(1, math.ceil(cur / ROWS)) end
    local known = GF.ProfKnown(p.key)
    p.t.empty = "No recipe data for this profession."
    p.t:Set(data, ("To 300 about %s."):format(GF.FarmMoney(total)) .. (known and "" or (" Open your %s window once for your patterns."):format(name)))
    Btn(p.b1, "Shopping list to chat", function()
      local list, tot = GF.ProfShopping(path, skill)
      GF.Print(("%s %d, the next steps take (bags and bank counted), about %s:"):format(name, skill, GF.FarmMoney(tot)))
      for _, e in ipairs(list) do if e.missing > 0 then print(("  %d %s  %s"):format(e.missing, GF.ProfItemName(e.id), e.each and GF.FarmMoney(e.total) or "?")) end end
    end, { "Shopping list to chat", "What the next 3 steps take, less what you have in your bags and bank." })
    Btn(p.b2, "Send to Auctionator", function()
      local list = GF.ProfShopping(path, skill)
      GF.ProfToAuctionator(list, ("Gold Farm: %s %d"):format(name, skill))
    end, { "Auctionator shopping list", "The missing reagents of the next 3 steps as an Auctionator shopping list (exact names, how many). Search it in Auctionator's Shopping tab." })
    Btn(p.b3, nil)
  end

  local function DrawShop(idx, skill, max, name)
    Use(p.pt)
    Cols({ "Reagent", "Need", "Have", "Buy" })
    local path = GF.ProfPath(idx, skill, max)
    local list, total = GF.ProfShopping(path, skill)
    p.list = list
    if p.sel then local keep; for _, e in ipairs(list) do if e.id == p.sel.id then keep = e end end; p.sel = keep end
    p.sel = p.sel or list[1]
    local data = {}
    for _, e in ipairs(list) do
      local farm = GF.ProfFarmRow(e.id)
      local buy = e.each and (GF.FarmMoney(e.total) .. (e.src == "vendor" and " |cff9d9d9dV|r" or e.src == "guess" and " |cff9d9d9d~|r" or "")) or "|cff9d9d9d?|r"
      local tip = { GF.ProfItemName(e.id), ("Need %d, have %d (bags and bank), %d to get."):format(e.need, e.have, e.missing),
        e.each and ("Buy: %s each%s."):format(GF.FarmMoney(e.each), e.src == "vendor" and " from a vendor" or e.src == "guess" and " (a guess: no auction price yet)" or " (Auctionator)") or "No price: scan the auction house with Auctionator." }
      if farm then
        tip[#tip + 1] = ("Farm: %s, %s: about %d an hour (%s for %d)."):format(farm.name, farm.zone, math.floor(farm.per + 0.5), Hours(e.missing / farm.per * 3600), e.missing)
      end
      data[#data + 1] = { pick = e, lit = (e == p.sel), cells = { QName(GF.ProfItemName(e.id), GF.ProfItemQuality(e.id)), tostring(e.need),
        (e.missing == 0 and "|cff40ff40" or "") .. e.have .. "|r", e.missing == 0 and "|cff40ff40have|r" or buy }, tip = tip }
    end
    p.t.empty = "Nothing to buy: the next steps need nothing, or there is no path."
    p.t:Set(data, ("Next 3 steps: about %s to buy. V vendor, ~ guess. Click a reagent."):format(GF.FarmMoney(total)))
    local e = p.sel
    local farm = e and GF.ProfFarmRow(e.id)
    Btn(p.b1, "Send to Auctionator", function() GF.ProfToAuctionator(list, ("Gold Farm: %s %d"):format(name, skill)) end,
      { "Auctionator shopping list", "The missing reagents as an Auctionator shopping list (exact names, how many). Vendor reagents are left out." })
    Btn(p.b2, "Where to farm", function()
      if not e then return end
      GF.MenuToggle("where")
      local wp = GF.MenuPageFrame("where")
      if wp then wp.edit:SetText(GF.ProfItemName(e.id)); wp.Search(e.id) end
    end, { "Where to farm", "Opens Where to farm for the picked reagent." })
    if farm and e.missing > 0 then
      Btn(p.b3, "Farm " .. e.missing, function() GF.WhereStart(farm, math.max(1, math.min(200, e.missing))) end,
        { "Targeted farm", "Pins, a waypoint and the farm session for the best mob, and the bar counts the reagent up to what you need." })
    else Btn(p.b3, nil) end
    if p.b2.SetEnabled then p.b2:SetEnabled(e and GF.WhereDrops and GF.WhereDrops(e.id) and true or false) end
  end

  function p.Draw()
    local sel = p.key
    local o = GF.ProfOpt()
    p.viewPath:SetText((o.view == "path" and "|cffffd100" or "|cff9d9d9d") .. "Path|r")
    p.viewShop:SetText((o.view == "shop" and "|cffffd100" or "|cff9d9d9d") .. "Shopping|r")
    local s = (p.skills or {})[sel]
    local skill, max = s and s[1] or 1, s and s[2] or 0
    if sel == "fishing" then
      p.viewPath:Hide(); p.viewShop:Hide()
      p.status:SetText(("|cffffd100Fishing|r %s"):format(s and (skill .. " / " .. max) or "|cff9d9d9d(not learned: shown from 1)|r"))
      DrawFishing(skill, max)
    else
      p.viewPath:Show(); p.viewShop:Show()
      local idx = GF.ProfIndex(sel)
      local _, _, name = GF.ProfInfo(idx)
      local nextRank
      for _, st in ipairs(GF.ProfPath(idx, skill, max)) do if st.kind == "train" then nextRank = st; break end end
      p.status:SetText(("|cffffd100%s|r %s%s"):format(name, s and (skill .. " / " .. max) or "|cff9d9d9d(not learned: shown from 1)|r",
        nextRank and ("  |cff9d9d9d· %s at %d+|r"):format(nextRank.rank, nextRank.need) or ""))
      if o.view == "shop" then DrawShop(idx, skill, max, name) else DrawPath(idx, skill, max, name) end
    end
    p.optBench:Sync(); p.optChat:Sync(); p.optBar:Sync()
  end
  p.Refresh = function()
    p.key = Tabs()
    p.Draw()
  end
end

-- ===== The window =====
local SIDEBAR = {
  { head = "FARM" },
  { key = "session", label = "Session" },
  { key = "zones", label = "History", group = "history" },
  { key = "zones", label = "Zones", sub = true },
  { key = "sessions", label = "Sessions", sub = true },
  { key = "chart", label = "Chart", sub = true },
  { key = "loot", label = "Loot", sub = true },
  { key = "where", label = "Where to farm" },
  { key = "routes", label = "Routes" },
  { key = "profs", label = "Professions" },
  { head = "SETTINGS" },
  { key = "prices", label = "Prices" },
  { key = "look", label = "Look" },
  { key = "bar", label = "Bar & minimap" },
  { key = "xp", label = "XP bar" },
  { key = "charts", label = "Charts" },
  { key = "mail", label = "Mailbox" },
  { head = "TOOLS" },
  { key = "calc", label = "Calculator", action = function() GF.CalcToggle() end },
  { key = "chartwin", label = "Price charts", action = function() GF.Charts.Toggle() end },
}
local HISTORY = { zones = true, sessions = true, chart = true, loot = true }

local function Show(key)
  if not BUILD[key] then return end
  if not pages[key] then
    local p = CreateFrame("Frame", nil, menu)
    p:SetPoint("TOPLEFT", SIDE + 12, -30); p:SetSize(W - SIDE - 24, H - 40)
    BUILD[key](p)
    pages[key] = p
  end
  for k, p in pairs(pages) do if k == key then p:Show() else p:Hide() end end
  current = key
  GF.DB().menuPage = key
  for _, b in ipairs(menu.side) do
    local on = (b.item.key == key and not b.item.group) or (b.item.group == "history" and HISTORY[key])
    if b.item.sub and b.item.key ~= key then on = false end
    b.hl:SetShown(on and true or false)
    b.label:SetTextColor(on and 1 or (b.item.sub and 0.62 or 0.87), on and 0.82 or (b.item.sub and 0.62 or 0.87), on and 0 or (b.item.sub and 0.62 or 0.87))
  end
  if pages[key].Refresh then pages[key].Refresh() end
end

local function Build()
  menu = CreateFrame("Frame", "GoldFarmCalcMenu", UIParent, "BackdropTemplate")
  menu:SetSize(W, H)
  menu:SetFrameStrata("DIALOG")
  GF.Style(menu, 0.97)
  menu.title = Text(menu, 12, -8, 200, "GameFontNormal"); menu.title:SetText("Gold Farm")
  menu.rule = menu:CreateTexture(nil, "ARTWORK")
  menu.rule:SetPoint("TOPLEFT", SIDE, -26); menu.rule:SetSize(1, H - 30); menu.rule:SetColorTexture(0.76, 0.65, 0.43, 0.4)
  menu.side = {}
  local y = -28
  for _, item in ipairs(SIDEBAR) do
    if item.head then
      local h = Text(menu, 10, y - 4, SIDE - 14, "GameFontDisableSmall")
      h:SetText("|cff9d9d9d" .. item.head .. "|r")
      y = y - 16
    else
      local b = CreateFrame("Button", nil, menu)
      b:SetSize(SIDE - 2, 16); b:SetPoint("TOPLEFT", 1, y)
      b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.12); b.hl:Hide()
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      b.label:SetPoint("LEFT", item.sub and 22 or 10, 0); b.label:SetText(item.label)
      b.item = item
      b:SetScript("OnClick", function() if item.action then item.action() else Show(item.key) end end)
      menu.side[#menu.side + 1] = b
      y = y - (item.sub and 15 or 17)
    end
  end
  GF.PanelBind("menu", menu)
  function menu.Refresh() if current and pages[current] and pages[current].Refresh then pages[current].Refresh() end end
  local acc = 0
  menu:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc >= 1 then acc = 0; if current == "session" or current == "chart" then menu.Refresh() end end
  end)
  menu:Hide()
end

function GF.MenuFrame() return menu end
function GF.MenuPage() return current end
function GF.MenuPageFrame(key) return pages[key] end

function GF.MenuToggle(key)
  if not menu then Build() end
  if menu:IsShown() and not key then menu:Hide(); return end
  menu:Show()
  Show(key or current or GF.DB().menuPage or "session")
end
