-- The Gold Farm menu: one window with a sidebar.
--   Farm       Session (the running session in full, with its buttons) and History: Zones, Sessions, Chart, Loot
--   Settings   Prices, Look, Bar & minimap, XP bar
--   Tools      Calculator (opens its own window)
-- Opened by the Menu button under the farm bar, a right-click on the bar, a shift-click on the minimap coin, or /gfc menu.
local _, GF = ...

local W, H, SIDE = 540, 330, 120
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
local function Table(parent, y, cols)
  local t = { cols = cols, rows = {}, page = 1 }
  t.head = {}
  for i, c in ipairs(cols) do
    local fs = Text(parent, c[2], y, c[3], "GameFontHighlightSmall", c[4])
    fs:SetText("|cff9d9d9d" .. c[1] .. "|r")
    t.head[i] = fs
  end
  t.rule = parent:CreateTexture(nil, "ARTWORK")
  t.rule:SetPoint("TOPLEFT", 0, y - 14); t.rule:SetSize(W - SIDE - 24, 1); t.rule:SetColorTexture(0.76, 0.65, 0.43, 0.4)
  for r = 1, ROWS do
    local row = { cells = {} }
    row.hl = parent:CreateTexture(nil, "BACKGROUND")
    row.hl:SetPoint("TOPLEFT", -2, y - 16 - (r - 1) * 15 + 1); row.hl:SetSize(W - SIDE - 20, 15)
    row.hl:SetColorTexture(1, 0.82, 0, 0.08); row.hl:Hide()
    for i, c in ipairs(cols) do row.cells[i] = Text(parent, c[2], y - 18 - (r - 1) * 15, c[3], "GameFontHighlightSmall", c[4]) end
    t.rows[r] = row
  end
  t.foot = Text(parent, 0, y - 22 - ROWS * 15, 300, "GameFontHighlightSmall")
  t.prev = Button(parent, "<", W - SIDE - 70, y - 20 - ROWS * 15, 22, 16, function() t.page = math.max(1, t.page - 1); t:Draw() end)
  t.next = Button(parent, ">", W - SIDE - 44, y - 20 - ROWS * 15, 22, 16, function() t.page = t.page + 1; t:Draw() end)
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
  p.Refresh = function()
    p:SyncWho()
    local data = {}
    for _, l in ipairs(GF.HistLoot()) do
      data[#data + 1] = { lit = l.now, cells = { QName(l.name, l.q, l.n), GF.FarmShort(l.zone or "?", 17), GF.HistWhen(l.t, l.now),
        Money(l.v) .. (l.src == "ah" and " |cff66bbffAH|r" or " |cff9d9d9dV|r") } }
    end
    p.t:Set(data, ("Kept: blue and better, or worth %s or more."):format(GF.FarmMoney(GF.NotableMin()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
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
  p.hint:SetText("|cff9d9d9dA window's size applies once it has been opened. You can also drag the grip in its corner.|r")
  p.Refresh = function() p.bar:Sync(); p.mm:Sync(); p.sizeFarm:Sync(); p.sizeCalc:Sync() end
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

-- ===== The window =====
local SIDEBAR = {
  { head = "FARM" },
  { key = "session", label = "Session" },
  { key = "zones", label = "History", group = "history" },
  { key = "zones", label = "Zones", sub = true },
  { key = "sessions", label = "Sessions", sub = true },
  { key = "chart", label = "Chart", sub = true },
  { key = "loot", label = "Loot", sub = true },
  { head = "SETTINGS" },
  { key = "prices", label = "Prices" },
  { key = "look", label = "Look" },
  { key = "bar", label = "Bar & minimap" },
  { key = "xp", label = "XP bar" },
  { head = "TOOLS" },
  { key = "calc", label = "Calculator", action = function() GF.CalcToggle() end },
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
