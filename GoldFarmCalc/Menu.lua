-- The Gold Farm menu: one window with a sidebar.
--   Farm       Session (the running session in full, with its buttons) and History: Zones, Sessions, Chart, Loot,
--              Where to farm, Routes, Professions
--   Settings   Prices, Look, Bar & minimap, XP bar, Charts, Mailbox
--   Tools      Calculator (opens its own window)
-- Opened by the Menu button under the farm bar, a right-click on the bar, a click on the minimap coin, or /gfc menu.
local _, GF = ...

local W0, H0, SIDE = 580, 384, 120   -- 1.9.1: taller, so the sidebar (Price charts) fits; wider, so texts have room
-- 1.10.0: the window can be made bigger (corner grip); W, H are its size now, the pages are laid out again for it
local W, H = W0, H0
local ROWS0 = 12
local ROWS = ROWS0
local GROW = 0            -- letters more a name may have before it is cut, on a wider window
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
  local s = ("|cff%s%s|r"):format(QCOL[q or 1] or "ffffff", GF.FarmShort(name or "?", 22 + GROW))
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

-- the width a label needs on a button: measured, so no label runs out of its button (1.9.0)
local function LabelWidth(b, pad)
  local fs = b.GetFontString and b:GetFontString()
  local w = fs and fs.GetStringWidth and fs:GetStringWidth() or 0
  if not w or w <= 0 then w = #((b:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6 end
  return math.ceil(w + (pad or 16))
end
-- a flat button (1.9.0: flat from the start, also on pages built after the window opened). w nil: as wide as its label.
-- tip { title, text }; b.tip can be changed later.
local function Button(parent, label, x, y, w, h, onClick, tip)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 40, h or 18); b:SetPoint("TOPLEFT", x, y); b:SetText(label)
  if not w then b:SetWidth(LabelWidth(b)) end
  b:SetScript("OnClick", onClick)
  b.tip = tip
  b:SetScript("OnEnter", function(self)
    if not (self.tip and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip[1])
    if self.tip[2] then GameTooltip:AddLine(self.tip[2], 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  if GF.FlatButton then GF.FlatButton(b) end
  return b
end
-- set a button's label and make it as wide as the label
local function Relabel(b, label, pad)
  b:SetText(label); b:SetWidth(LabelWidth(b, pad))
  return b:GetWidth()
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
  local t = { cols = cols, rows = {}, page = 1, top = 0 }
  -- the first data line shown: by pages, or (t.scroll, 1.11.0) by the mouse wheel a few lines at a time
  function t:Base() if self.scroll then return self.top else return (self.page - 1) * ROWS end end
  local TW = width or (W - SIDE - 24)
  -- 1.10.0: on a wider window the spare room goes to the name column (the first, or the one marked "grow"),
  -- the columns after it move right
  if not width then
    local right, flex = 0, 1
    for i, c in ipairs(cols) do right = math.max(right, c[2] + c[3]); if c[5] == "grow" then flex = i end end
    local extra = TW - right
    if extra > 0 and #cols > 1 then
      local grown = {}
      for i, c in ipairs(cols) do
        grown[i] = { c[1], c[2] + (i > flex and extra or 0), c[3] + (i == flex and extra or 0), c[4] }
      end
      cols = grown
    end
  end
  t.cols = cols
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
    row.btn:SetScript("OnClick", function(self)
      local d = t.data and t.data[t:Base() + r]
      if d and t.onClick then t.onClick(d, self) end
    end)
    -- hover: t.onEnter(data, button) when the page sets it (a tooltip)
    row.btn:SetScript("OnEnter", function(self)
      local d = t.data and t.data[t:Base() + r]
      if d and t.onEnter then t.onEnter(d, self) end
    end)
    row.btn:SetScript("OnLeave", function() if t.onEnter and GameTooltip then GameTooltip:Hide() end end)
    if row.btn.EnableMouseWheel then row.btn:EnableMouseWheel(true) end
    row.btn:SetScript("OnMouseWheel", function(_, delta) if t.scroll then t:Scroll(-(delta or 0) * 3) end end)
    t.rows[r] = row
  end
  t.foot = Text(parent, 0, y - 22 - ROWS * 15, TW - 52, "GameFontHighlightSmall")
  t.prev = Button(parent, "<", TW - 46, y - 20 - ROWS * 15, 22, 16, function() t.page = math.max(1, t.page - 1); t:Draw() end)
  t.next = Button(parent, ">", TW - 20, y - 20 - ROWS * 15, 22, 16, function() t.page = t.page + 1; t:Draw() end)
  -- data: list of { cells = {...}, lit = bool }
  function t:Set(data, foot)
    self.data, self.footText = data, foot
    self:Draw()
  end
  function t:Scroll(n)
    self.top = math.max(0, math.min(#(self.data or {}) - ROWS, self.top + (n or 0)))
    self:Draw()
  end
  -- scroll so line i shows, with a line or two of what came before it
  function t:ShowIndex(i)
    if self.scroll then self.top = math.max(0, math.min(#(self.data or {}) - ROWS, (i or 1) - 3))
    else self.page = math.max(1, math.ceil((i or 1) / ROWS)) end
  end
  function t:Draw()
    local data = self.data or {}
    local pagesN = math.max(1, math.ceil(#data / ROWS))
    self.page = math.min(self.page, pagesN)
    if self.scroll then
      self.top = math.max(0, math.min(#data - ROWS, self.top))
      pagesN = 1
    end
    local base = self:Base()
    for r = 1, ROWS do
      local d = data[base + r]
      local row = self.rows[r]
      for i = 1, #self.cols do row.cells[i]:SetText(d and d.cells[i] or "") end
      if d and d.lit then row.hl:Show() else row.hl:Hide() end
    end
    if #data == 0 then self.rows[1].cells[1]:SetText("|cff9d9d9d" .. (self.empty or "Nothing yet.") .. "|r") end
    local more = ""
    if self.scroll and #data > ROWS then
      more = base + ROWS < #data and "   |cff9d9d9dscroll for more|r" or "   |cff9d9d9dend of the list|r"
    end
    self.foot:SetText("|cff9d9d9d" .. (self.footText or "") .. (pagesN > 1 and ("   page %d/%d"):format(self.page, pagesN) or "") .. "|r" .. more)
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
    { "Total", 234, 56, "RIGHT" }, { "Best item", 294, W0 - SIDE - 318, "RIGHT" } })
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
      data[#data + 1] = { lit = z.now, cells = { GF.FarmShort(z.zone, 20 + GROW), Hours(z.dur), Money(z.gph), Money(z.total),
        z.best and QName(z.best.name, z.best.q) or "" } }
    end
    p.t:Set(data, ("%d zone%s, %s in all. Click a column title to sort."):format(#data, #data == 1 and "" or "s", Hours(all)))
  end
end

BUILD.sessions = function(p)
  Header(p, "History: sessions")
  CharFilter(p)
  p.t = Table(p, -22, { { "When", 0, 76 }, { "Zone", 78, 110, nil, "grow" }, { "Time", 190, 50, "RIGHT" }, { "Gold/h", 242, 52, "RIGHT" },
    { "Total", 296, 52, "RIGHT" }, { "vs last", 350, W0 - SIDE - 374, "RIGHT" } })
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
      data[#data + 1] = { lit = r.now, cells = { GF.HistWhen(r.t, r.now), GF.FarmShort(r.zone, 17 + GROW), r.now and Clock(r.dur) or Hours(r.dur),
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
  local CW, CH, N = W - SIDE - 30, 190 + (H - H0), 40
  p.area = CreateFrame("Frame", nil, p)
  p.area:SetSize(CW, CH); p.area:SetPoint("TOPLEFT", 0, -40)
  p.base = p.area:CreateTexture(nil, "BORDER"); p.base:SetPoint("BOTTOMLEFT", 0, 0); p.base:SetSize(CW, 1)
  p.base:SetColorTexture(0.5, 0.5, 0.5, 1)
  p.top = Text(p, 0, -26, CW - 140); p.left = Text(p, 0, -40 - CH - 4, 120); p.right = Text(p, CW - 120, -40 - CH - 4, 120, nil, "RIGHT")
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
  p.t = Table(p, -22, { { "Item", 0, 150 }, { "Zone", 152, 106 }, { "When", 260, 70 }, { "Value", 332, W0 - SIDE - 356, "RIGHT" } })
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
    p.t:Set(data, ("Click an item for its chart. Kept: blue and up, or worth %s+."):format(GF.FarmMoney(GF.NotableMin()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
  end
end

BUILD.prices = function(p)
  Header(p, "Settings: prices")
  p.ah = Check(p, "Auction house, else vendor", 0, -24, function() return GF.FarmPriceMode() == "ah" end,
    function() GF.FarmSetPrices("ah") end, "Auctionator's price from your last scans; what a vendor pays when it has none. Grey items always count at the vendor price.")
  p.vendor = Check(p, "Vendor only", 0, -44, function() return GF.FarmPriceMode() == "vendor" end,
    function() GF.FarmSetPrices("vendor") end, "What a vendor pays for each item.")
  p.nlabel = Text(p, 0, -76, 240); p.nlabel:SetText("Notable loot: blue and up, or worth")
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
    function() GF.MinimapToggle() end, "Click: this menu. Right-click: the farm bar and window. Shift-click: the calculator. Drag it around the minimap.")
  p.sizeFarm = Slider(p, "Farm bar size", 0, -76, 60, 160, function() return math.floor(GF.WindowScale("farm") * 100 + 0.5) end,
    function(v) GF.SetWindowScale("farm", v / 100, true) end)
  p.sizeCalc = Slider(p, "Calculator size", 0, -98, 60, 160, function() return math.floor(GF.WindowScale("calc") * 100 + 0.5) end,
    function(v) GF.SetWindowScale("calc", v / 100, true) end)
  p.hint = Text(p, 0, -126, W - SIDE - 30); p.hint:SetWordWrap(true)
  p.mapPins = Check(p, "Where to farm: spawn pins on the world map", 0, -156, function() return GF.WhereOpt().mapPins end,
    function() local o = GF.WhereOpt(); o.mapPins = not o.mapPins; GF.WherePinsRefresh() end)
  p.miniPins = Check(p, "Where to farm: spawn pins on the minimap", 0, -174, function() return GF.WhereOpt().miniPins end,
    function() local o = GF.WhereOpt(); o.miniPins = not o.miniPins; GF.WherePinsRefresh() end)
  p.hint:SetText("|cff9d9d9dDrag a window's corner: a bigger window. Shift + drag: bigger text.|r")
  p.hint:SetWordWrap(false)
  p.resetSize = Button(p, "All windows: normal size", 0, -138, 150, 16, function()
    GF.ResetWindowSizes(); GF.Print("Every Gold Farm window is back to its normal size."); menu.Refresh() end,
    { "Normal size", "Every Gold Farm window back to its normal size and text size. Double-click a window's corner does it for that one." })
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
  p.t = Table(p, -44, { { "Mob", 0, 166 }, { "Lvl", 168, 36 }, { "Zone", 206, 88 }, { "Drop", 294, 34, "RIGHT" },
    { "Spawns", 330, 42, "RIGHT" }, { "Est. /h", 374, 62, "RIGHT" } })
  p.t.empty = "Type an item above: cloth, essences, patterns, leather..."
  local by = -44 - 22 - ROWS * 15 - 22
  local function Sel() return p.sel end
  p.show = Button(p, "Show spawns", 0, by, 92, 20, function()
    local r = Sel(); if not r then return end
    local t = GF.WhereTarget()
    if t and t.mob == r.mob and t.map == r.map then GF.WhereClear() else GF.WhereShow(r); GF.WhereOpenMap(r) end
    p.Refresh() end,
    { "Spawn points", "Skull pins on the world map and the minimap for the picked mob. Click again to take them off." })
  -- 1.10.5: no "Set waypoint" button any more (Jacob: the game's map pin is not used, there is no arrow)
  p.start = Button(p, "Start targeted farm", 96, by, 118, 20, function()
    local t = GF.WhereTarget()
    if t and t.need then GF.WhereStop() else local r = Sel(); if r then GF.WhereStart(r) end end
    p.Refresh() end,
    { "Targeted farm", "Pins, the farm session running, and the bar counts the item in your bags up to the goal." })
  p.minus = Button(p, "-", 218, by + 1, 18, 18, function() GF.WhereNeedStep(-1); p.Refresh() end)
  p.need = Text(p, 238, by - 4, 40, "GameFontHighlightSmall", "CENTER")
  p.plus = Button(p, "+", 280, by + 1, 18, 18, function() GF.WhereNeedStep(1); p.Refresh() end)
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
      local name = GF.FarmShort(r.name, ((r.skin or r.elite) and 20 or 26) + GROW) .. (r.elite and " |cffff9933elite|r" or "") .. (r.skin and " |cff9d9d9d(skin)|r" or "")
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
    local foot = item and (("%d places · up to 50 kills an hour"):format(#data)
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
  local X = W - W0                -- 1.10.0: a wider window gives the zone names the room, the map moves right
  local TW = 232 + X
  p.t = Table(p, -44, { { "Zone", 0, 100 + X }, { "Spots", 102 + X, 36, "RIGHT" }, { "Loop", 140 + X, 44, "RIGHT" }, { "/h", 186 + X, 46, "RIGHT" } }, TW)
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
    p.Refresh() end, { "Route", "Draws the loop on the world map and the minimap, the next spot has a green ring, and the bar counts the spots." })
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
      data[#data + 1] = { z = z, lit = (p.sel == z), cells = { GF.FarmShort(z.zone, 16 + GROW), tostring(z.count), GF.RouteClock(t), GF.FarmMoneyShort(GF.RoutePerHour(z, o.speed)) } }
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
  p.note:SetText("|cff9d9d9dShared by all your characters. Also: /gfc mail add Name.|r")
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
  -- 1.9.0 layout (Jacob's mockup): title and the view tabs + options on one line, your professions as tabs with your
  -- skill, a skill bar, one note line, the table, the total, buttons as wide as their labels. Nothing runs out of
  -- its box: labels are measured, long names shortened to their cell.
  Header(p, "Professions")
  local PW = W - SIDE - 24
  local TY = -66                       -- the table's top
  p.tabs = {}
  local o = function() return GF.ProfOpt() end

  -- options: a small gear at the top right, the box drops under it
  p.opts = Button(p, "", PW - 18, 1, 18, 16, function() if p.optBox:IsShown() then p.optBox:Hide() else p.optBox:Show() end end,
    { "Options", "The panel at the profession window, the chat lines, the farm bar line." })
  p.opts.icon = p.opts:CreateTexture(nil, "ARTWORK")
  p.opts.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); p.opts.icon:SetSize(12, 12); p.opts.icon:SetPoint("CENTER", 0, 0)
  p.opts.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- the two views of a page, as tabs left of the gear: Path | Shopping, or for Mining Gather | Smelting
  p.view1 = Button(p, "Path", 0, 1, nil, 16, function() p.View(1) end)
  p.view2 = Button(p, "Materials", 0, 1, nil, 16, function() p.View(2) end)
  p.viewPath, p.viewShop = p.view1, p.view2         -- older names, for tests and scripts
  local function PlaceViews()
    local x = PW - 22
    for _, b in ipairs({ p.view2, p.view1 }) do x = x - b:GetWidth() + 1; b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, 1) end
  end
  function p.View(n)
    if p.key == "mining" then o().mineView = (n == 2) and "smelt" or "gather"
    else o().view = (n == 2) and "mat" or "path" end
    p.sel, p.pick = nil, nil
    p.Refresh()
  end

  -- the skill bar and the note line
  p.bar = CreateFrame("Frame", nil, p)
  p.bar:SetPoint("TOPLEFT", 0, -37); p.bar:SetSize(PW, 12)
  p.bar.bg = p.bar:CreateTexture(nil, "BACKGROUND"); p.bar.bg:SetAllPoints(); p.bar.bg:SetColorTexture(0, 0, 0, 0.8)
  p.bar.fill = p.bar:CreateTexture(nil, "ARTWORK"); p.bar.fill:SetPoint("TOPLEFT", 0, 0); p.bar.fill:SetSize(1, 12)
  p.bar.fill:SetColorTexture(0.18, 0.42, 0.18, 1)
  p.bar.edge = {}
  for i, sd in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = p.bar:CreateTexture(nil, "BORDER"); e:SetPoint(sd[1], p.bar, sd[1], 0, 0); e:SetPoint(sd[2], p.bar, sd[2], 0, 0)
    if sd[3] then e:SetWidth(sd[3]) else e:SetHeight(sd[4]) end
    e:SetColorTexture(0.42, 0.35, 0.23, 1); p.bar.edge[i] = e
  end
  p.bar.text = p.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.bar.text:SetPoint("CENTER", 0, 0); p.bar.text:SetWidth(PW - 8); p.bar.text:SetWordWrap(false)
  p.status = p.bar.text                               -- older name
  p.note = Text(p, 0, -52, PW, "GameFontHighlightSmall")

  -- three tables share the place: crafting path / shopping, fishing, gathering
  p.pt = Table(p, TY, { { "Skill", 0, 52 }, { "Make", 54, PW - 54 - 150 }, { "How many", PW - 148, 62, "RIGHT" }, { "Cost", PW - 84, 84, "RIGHT" } })
  p.ft = Table(p, TY, { { "Zone", 0, 120 }, { "Lost", 122, 40, "RIGHT" }, { "Worth a catch", 166, 84, "RIGHT" }, { "Most caught", 254, PW - 254, "RIGHT" } })
  p.st = Table(p, TY, { { "Material", 0, PW - 302 }, { "Need", PW - 298, 44, "RIGHT" }, { "Have", PW - 250, 44, "RIGHT" },
    { "Get it", PW - 196, 116 }, { "Cost", PW - 78, 78, "RIGHT" } })
  -- Materials: the range, as small tabs on the note line
  p.range = {}
  for i, rg in ipairs({ "step", "next", "300" }) do
    p.range[i] = Button(p, "", 0, -50, nil, 14, function() GF.ProfOpt().matRange = rg; p.sel = nil; p.Refresh() end,
      { "Materials for", rg == "step" and "Only the step you are on." or rg == "next" and "Every step up to your next trainer."
        or "Every step from your skill to 300." })
    p.range[i]:Hide()
  end
  p.gt = Table(p, TY, { { "Skill", 0, 52 }, { "Mine", 54, 86 }, { "Where", 142, PW - 142 - 126 }, { "Per hour", PW - 124, 66, "RIGHT" }, { "", PW - 56, 56, "RIGHT" } })
  p.t = p.pt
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
    if t ~= p.gt and p.go then p.go:Hide() end
  end
  TShow(p.ft, false); TShow(p.gt, false); TShow(p.st, false)

  -- the buttons under the table, side by side, each as wide as its label
  local BY = TY - 20 - ROWS * 15 - 20
  p.b1 = Button(p, "", 0, BY, nil, 18, function() if p.b1.fn then p.b1.fn() end end)
  p.b2 = Button(p, "", 0, BY, nil, 18, function() if p.b2.fn then p.b2.fn() end end)
  p.b3 = Button(p, "", 0, BY, nil, 18, function() if p.b3.fn then p.b3.fn() end end)
  local function Btn(b, label, fn, tip)
    if not label then b:Hide(); b.fn = nil; return end
    Relabel(b, label); b.fn = fn; b.tip = tip; b:Show()
  end
  local function PlaceButtons()
    local x = 0
    for _, b in ipairs({ p.b1, p.b2, p.b3 }) do
      if b:IsShown() then b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, BY); x = x + b:GetWidth() + 6 end
    end
  end
  -- the gathering row's button: on the picked row, at its right end
  p.go = Button(p, "Route", 0, 0, nil, 14, function() if p.pick then p.Go(p.pick) end end)
  p.go:Hide()

  -- options: a small box under the gear
  p.optBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.optBox:SetPoint("TOPRIGHT", 0, -18); p.optBox:SetSize(276, 92)
  if p.optBox.SetFrameLevel then p.optBox:SetFrameLevel((p:GetFrameLevel() or 1) + 40) end
  GF.Style(p.optBox, 0.98); p.optBox:EnableMouse(true); p.optBox:Hide()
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
  p.optOwn = Check(p.optBox, "What I gather myself counts as free", 6, -60, function() return o().ownFree end,
    function() o().ownFree = not o().ownFree; GF.ProfCacheClear(); p.Refresh(); GF.BenchRefresh() end,
    "Ore and bars you mine, herbs you pick, leather you skin: free in the costs, and the path prefers recipes that use them. Left out of the Auctionator list.")
  for _, c in ipairs({ p.optBench, p.optChat, p.optBar, p.optOwn }) do c:SetWidth(264) end

  local function Cols(t, names)
    for i, n in ipairs(names) do t.head[i]:SetText("|cff9d9d9d" .. n .. "|r") end
  end
  local function Name(k)
    local _, _, n = GF.ProfInfo(GF.ProfIndex(k))
    return n or k
  end

  -- every profession: crafting and gathering first, then Cooking, First Aid, Fishing (Smelting lives in Mining)
  local SECONDARY = { cooking = true, firstaid = true, fishing = true }
  local function AllKeys()
    local main, sec = {}, {}
    for _, d in ipairs(GF.DATA.PROF or {}) do
      if d[1] ~= "smelting" then if SECONDARY[d[1]] then sec[#sec + 1] = d[1] else main[#main + 1] = d[1] end end
    end
    for _, g in ipairs(GF.PROF_GATHER or {}) do main[#main + 1] = g[1] end
    sec[#sec + 1] = "fishing"
    -- keep Cooking, First Aid, Fishing in that order
    for _, k in ipairs(sec) do main[#main + 1] = k end
    return main
  end
  p.AllKeys = AllKeys

  -- the tabs: your professions with your skill; what does not fit, and the ones you don't have, under All...
  p.more = Button(p, "All...", 0, -18, nil, 16, function() p.ShowMore() end, { "Every profession", "See the path of any profession, also one you don't have." })
  local function Tabs()
    local skills = GF.ProfSkills()
    p.skills = skills
    local list = {}
    for _, k in ipairs(AllKeys()) do if skills[k] then list[#list + 1] = k end end
    local sel = o().sel
    if sel == "smelting" then sel = "mining" end
    if not sel or (not skills[sel] and not o().selOther) then sel = list[1] or AllKeys()[1] end
    local shown = {}
    for _, k in ipairs(list) do shown[#shown + 1] = k end
    local inList = false
    for _, k in ipairs(shown) do if k == sel then inList = true end end
    if not inList and sel then table.insert(shown, 1, sel) end
    local room = PW - p.more:GetWidth() - 2
    -- as many as fit, in order; the picked one always: the last ones make room for it (the rest are under All...)
    local function Label(k) local s = skills[k]; return Name(k) .. (s and (" |cff9d9d9d" .. s[1] .. "|r") or "") end
    p.measureB = p.measureB or Button(p, "", 0, 0, nil, 16, nil)
    p.measureB:Hide()
    local widths, fit, used, hasSel = {}, {}, 0, false
    for _, k in ipairs(shown) do
      widths[k] = Relabel(p.measureB, Label(k), 14)
      if used + widths[k] - 1 <= room then fit[#fit + 1] = k; used = used + widths[k] - 1; if k == sel then hasSel = true end end
    end
    if not hasSel and sel then
      while #fit > 0 and used + widths[sel] - 1 > room do used = used - widths[fit[#fit]] + 1; table.remove(fit) end
      fit[#fit + 1] = sel; used = used + widths[sel] - 1
    end
    local x = 0
    for i, k in ipairs(fit) do
      local b = p.tabs[i]
      if not b then
        b = Button(p, "", 0, -18, nil, 16, function(self) o().sel = self.key; o().selOther = not (p.skills or {})[self.key]; p.sel, p.pick = nil, nil; p.Refresh() end)
        p.tabs[i] = b
      end
      local w = Relabel(b, Label(k), 14)
      b.key = k; b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -18); b:Show()
      GF.FlatOn(b, k == sel)
      x = x + w - 1
    end
    for i = #fit + 1, #p.tabs do p.tabs[i]:Hide() end
    p.more:ClearAllPoints(); p.more:SetPoint("TOPLEFT", x + 1, -18)
    GF.FlatOn(p.more, false)
    return sel
  end
  -- All...: every profession, as a pick list, your skill beside the ones you have
  p.moreBox = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.moreBox:SetPoint("TOPLEFT", 0, -36); p.moreBox:SetSize(170, 10 * 15 + 8)
  if p.moreBox.SetFrameLevel then p.moreBox:SetFrameLevel((p:GetFrameLevel() or 1) + 40) end
  GF.Style(p.moreBox, 0.98); p.moreBox:EnableMouse(true); p.moreBox:Hide()
  p.moreBox.rows = {}
  function p.ShowMore()
    if p.moreBox:IsShown() then p.moreBox:Hide(); return end
    local all = AllKeys()
    for i, k in ipairs(all) do
      local b = p.moreBox.rows[i]
      if not b then
        b = CreateFrame("Button", nil, p.moreBox); b:SetSize(162, 15); b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 15)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.15)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.text:SetPoint("LEFT", 4, 0)
        b.text:SetWidth(154); b.text:SetWordWrap(false)
        b:SetScript("OnClick", function(self) o().sel = self.key; o().selOther = not (p.skills or {})[self.key]; p.moreBox:Hide(); p.sel, p.pick = nil, nil; p.Refresh() end)
        p.moreBox.rows[i] = b
      end
      local s = (p.skills or {})[k]
      b.key = k; b.text:SetText(Name(k) .. (s and (" |cff9d9d9d" .. s[1] .. "|r") or "")); b:Show()
    end
    for i = #all + 1, #p.moreBox.rows do p.moreBox.rows[i]:Hide() end
    p.moreBox:SetHeight(#all * 15 + 8)
    p.moreBox:Show()
  end

  -- a cell's text shortened (with ..) until it fits the cell: names never run under the next column
  local function Fit(text, width)
    p.measure = p.measure or Text(p, 0, 0, nil, "GameFontHighlightSmall")
    p.measure:Hide()
    local pre, body, post = text:match("^(|c%x%x%x%x%x%x%x%x)(.-)(|r)$")
    if not pre then pre, body, post = "", text, "" end
    if body:find("|") then return text end           -- several colours in one cell: these are short (money)
    p.measure:SetText(body)
    if p.measure:GetStringWidth() <= width then return text end
    while #body > 3 do
      body = body:sub(1, -2):gsub("%s+$", "")
      p.measure:SetText(body .. "..")
      if p.measure:GetStringWidth() <= width then break end
    end
    return pre .. body .. ".." .. post
  end
  p.Fit = Fit
  local function FitRow(t, cells)
    for i, c in ipairs(t.cols) do if cells[i] and c[3] then cells[i] = Fit(cells[i], c[3] - 2) end end
    return cells
  end
  -- gold an hour, short: 14g 50s, or 75s 20c under a gold
  local function Gold(c)
    c = math.floor(c or 0)
    if c >= 10000 then return ("|cffffd100%dg|r |cffc7c7cf%ds|r"):format(math.floor(c / 10000), math.floor(c / 100) % 100) end
    return GF.FarmMoney(c)
  end

  -- 1.12.0: a row that names an NPC (d.npc) pins them on the map with a click; its tooltip says so
  local function NpcTip(d)
    if not (d.npc and GameTooltip) then return end
    if GF.NpcPinIs(d.npc) then
      GameTooltip:AddLine("Pinned on the world map and the minimap.", 0.25, 1, 0.25)
      GameTooltip:AddLine("Click: take the pin off.", 0.6, 0.6, 0.6)
    else
      GameTooltip:AddLine(("Click: show %s on the map."):format(d.npc.name), 0.6, 0.6, 0.6)
    end
  end
  local function OnEnter(d, btn)
    if d.spell then GF.ProfRecipeTip(btn, d.spell, d.at); NpcTip(d); if GameTooltip then GameTooltip:Show() end
    elseif d.tip and GameTooltip then
      GameTooltip:SetOwner(btn, "ANCHOR_RIGHT"); GameTooltip:SetText(d.tip[1], 1, 0.82, 0)
      for k = 2, #d.tip do GameTooltip:AddLine(d.tip[k], 1, 1, 1, true) end
      NpcTip(d)
      GameTooltip:Show()
    end
  end
  local function OnClick(d, btn)
    if d.npc then GF.NpcPinToggle(d.npc); p.Draw(); if btn and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(btn) then OnEnter(d, btn) end
    elseif d.pick then p.sel = d.pick; p.Draw()
    elseif d.step then p.pick = d.step; p.Draw() end
  end
  -- the small pin at the end of the row's cell while that NPC is pinned
  local function PinMark(r, col)
    if r.npc and GF.NpcPinIs(r.npc) and r.cells[col] then r.cells[col] = r.cells[col] .. " " .. GF.NpcPinMark(r.npc) end
    return r
  end
  for _, t in ipairs({ p.pt, p.ft, p.gt, p.st }) do t.onEnter = OnEnter; t.onClick = OnClick end

  -- a trainer line: "150  Train Expert · any trainer"; in the gathering table the where gets its own column
  local function TrainRow(st, cols)
    local what, where = GF.ProfTrainerShort(st)
    local B = "|cff40c0ff%s|r"
    local cells = { B:format(st.at), B:format(what .. " · " .. where) }
    if cols == 5 then cells[2], cells[3] = B:format(what), B:format(where) end
    for i = #cells + 1, cols do cells[i] = "" end
    local npc = GF.ProfTrainerNpc(st)
    if npc and GF.NpcPinIs(npc) then local c = cols == 5 and 3 or 2; local t = cols == 5 and p.gt or p.pt; cells[c] = Fit(cells[c], t.cols[c][3] - 18) end
    return PinMark({ npc = npc, cells = FitRow(cols == 5 and p.gt or p.pt, cells), tip = { ("Train %s at %d"):format(st.rank, st.at), GF.ProfTrainerText(st) .. ".",
      (st.level or 1) > 1 and ("You can learn it from skill %d and level %d. Until then your skill stops at %d."):format(st.need, st.level, st.at)
        or ("You can learn it from skill %d, at any level. Until then your skill stops at %d."):format(st.need, st.at) } }, cols == 5 and 3 or 2)
  end

  local function DrawFishing(skill, max)
    Use(p.ft)
    local data = {}
    for _, st in ipairs(GF.FishTrainSteps(skill, max)) do
      local r = TrainRow(st, 4)
      local what, where = GF.ProfTrainerShort(st)
      r.cells = FitRow(p.ft, { "|cff40c0ff" .. what .. "|r", "", "", "|cff40c0ff" .. where .. "|r" })
      data[#data + 1] = PinMark(r, 1)
    end
    for _, z in ipairs(GF.FishZones(skill)) do
      local lost = z.catch >= 1 and "|cff40ff40none|r" or ("|cffff9933%d%%|r"):format(math.floor((1 - z.catch) * 100 + 0.5))
      data[#data + 1] = { zone = z, cells = FitRow(p.ft, { z.zone, lost, GF.FarmMoney(z.value),
        z.best and QName(GF.ProfItemName(z.best), GF.ProfItemQuality(z.best)) or "" }),
        tip = { z.zone, ("Fish lost: %s at your skill (none from %d)."):format(z.catch >= 1 and "none" or (math.floor((1 - z.catch) * 100 + 0.5) .. "%"), z.base + 95),
          "Worth a catch: everything the zone gives, at Auctionator prices (vendor without), lost catches counted." } }
    end
    local per = GF.FishSkillChance(skill)
    p.note:SetText(("|cff9d9d9dAt %d: about %s a point. Pools to fish: Routes.|r"):format(skill, per >= 1 and "1 catch" or (("%.0f catches"):format(1 / per))))
    p.t.empty = "No zone found."
    p.t:Set(data, "Worth a catch: Auctionator prices.")
    Btn(p.b1, "Fishing routes", function() GF.RouteOpt().kind = "f"; GF.MenuToggle("routes") end,
      { "Fishing routes", "Loops through the fishing pools (schools, wreckage...) of a zone." })
    Btn(p.b2, nil); Btn(p.b3, nil)
  end

  -- 1.11.0 (Jacob picked layout A): every step has a second line, what one craft takes and what you have of it;
  -- recipes you still have to learn say where (trainer, or the plans and their vendor)
  local function Reagents(r)
    local parts = {}
    for _, rc in ipairs(r.reag) do parts[#parts + 1] = ("%d %s"):format(rc[2], GF.ProfItemName(rc[1]) or "?") end
    return table.concat(parts, ", ")
  end
  -- the reagent that weighs most in a craft (by what it costs), with how many the step needs and you have
  local function MainReagent(r, crafts)
    local main, mv
    for _, rc in ipairs(r.reag) do
      local pr = GF.ProfBuyPrice(rc[1], true) or 1
      if not mv or pr * rc[2] > mv then main, mv = rc, pr * rc[2] end
    end
    if not main then return nil end
    return main[1], main[2] * math.ceil(crafts - 0.001), GF.ProfHave(main[1])
  end
  local function PlansText(v) return ("%s, %s"):format(v[2], GF.ZoneName(v[4])) end
  -- the width of a text without its colours
  local function Wd(text)
    p.measure = p.measure or Text(p, 0, 0, nil, "GameFontHighlightSmall")
    p.measure:Hide()
    p.measure:SetText((tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
    return p.measure:GetStringWidth() or 0
  end

  local function DrawPath(idx, skill, max, name, key)
    Use(p.pt)
    Cols(p.pt, { "Skill", "Make, and what it takes", "How many", "Cost" })
    local path = GF.ProfPath(idx, skill, max)
    p.path = path
    p.rowOf = {}
    local known = GF.ProfKnown(key)
    local data, cur, total = {}, GF.ProfStepAt(path, skill), 0
    local curRow
    local nameW = p.pt.cols[2][3] - 2
    for i, s in ipairs(path) do
      if s.kind == "train" then
        data[#data + 1] = TrainRow(s, 4)
        p.rowOf[i] = #data
      elseif s.kind == "none" then
        data[#data + 1] = { cells = FitRow(p.pt, { ("%d-%d"):format(s.from, s.to), "|cff9d9d9dNo recipe gives a point here|r", "", "" }),
          tip = { "Nothing to make here", "Patterns you know count once your profession window has been open. Without them, the trainer's recipes run out here." } }
        p.rowOf[i] = #data
      else
        local lit = (i == cur)
        local r = GF.ProfRecipe(s.spell)
        local left = s.crafts
        if lit then left = 0; for x = skill, s.to - 1 do left = left + 1 / GF.ProfChance(r, x) end end
        local done = s.to <= skill
        local allOwn = r and #r.reag > 0
        for _, rc in ipairs(r and r.reag or {}) do if not GF.ProfOwnSource(rc[1]) or not GF.ProfOpt().ownFree then allOwn = false end end
        local cost = (s.missing or 0) > 0 and "|cff9d9d9d?|r" or allOwn and "|cffffd100free|r"
          or GF.FarmMoney(lit and math.floor(s.each * math.ceil(left - 0.001)) or s.cost)
        if not done then total = total + ((s.missing or 0) > 0 and 0 or (lit and math.floor(s.each * math.ceil(left - 0.001)) or s.cost)) end
        local nm = GF.ProfRecipeName(s.spell) or "?"
        local v = GF.ProfVendorPattern(r)
        local tag
        if not done then
          if v then tag = ("|cffff9933plans %s|r"):format(GF.FarmMoney(v[7] or 0):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
          elseif known and not known[s.spell] then tag = "|cff9d9d9dlearn at a trainer|r" end
        end
        local after = ""
        if lit then
          local col = GF.ProfColor(r, skill)
          if col and col ~= "orange" then after = (" |cff%s%s|r"):format(GF.PROF_COL[col], col) end
        end
        if tag then after = after .. " " .. tag end
        if after ~= "" then
          if Wd(after) > nameW / 2 then after = "" end
          nm = Fit(nm, nameW - Wd(after) - 4) .. after
        end
        local npc = v and not done and GF.ProfPatternNpc(v, r) or nil
        data[#data + 1] = { spell = s.spell, npc = npc, at = math.max(skill, s.from), lit = lit, cells = FitRow(p.pt, {
          (done and "|cff6f6f6f" or lit and "|cffffd100" or "") .. ("%d-%d"):format(s.from, s.to) .. "|r",
          done and ("|cff6f6f6f" .. nm .. "|r") or nm,
          done and "|cff6f6f6fdone|r" or (lit and ("%d more"):format(math.ceil(left - 0.001)) or ("~%d"):format(math.ceil(s.crafts - 0.001))),
          done and "" or cost }) }
        p.rowOf[i] = #data
        if lit then curRow = #data end
        -- the second line: what one craft takes, and what you have of its main reagent
        if not done and r then
          local id, need, have = MainReagent(r, left)
          local extra = ""
          local own = id and GF.ProfOwnSource(id)
          if v then extra = " · plans: " .. PlansText(v) .. (npc and GF.NpcPinIs(npc) and (" " .. GF.NpcPinMark(npc)) or "")
          elseif own then extra = " · |cffffd100" .. (GF.PROF_OWN_TEXT[own] or "") .. "|r" end
          local status = ""
          if id then status = (have >= need and "|cff40ff40%d/%d|r" or "|cffc0c0c0%d/%d|r"):format(have, need) end
          if extra ~= "" and Wd(extra) > nameW * 0.6 then extra = "" end
          local each = Fit(Reagents(r) .. " each", nameW - Wd("   ") - Wd(extra) - 4)
          data[#data + 1] = { spell = s.spell, npc = npc, at = math.max(skill, s.from), lit = lit, sub = true, cells = FitRow(p.pt, {
            "", "   |cff9d9d9d" .. each .. "|r" .. extra, status, "" }) }
        end
      end
    end
    p.t.scroll = true
    if curRow then p.t:ShowIndex(curRow) end
    -- the note: where you are and what comes next
    local winName = key == "smelting" and "Smelting" or name
    local st = cur and path[cur]
    if not known then p.note:SetText(("|cff9d9d9dOpen your |r%s|cff9d9d9d window once so your patterns count.|r"):format(winName))
    elseif st and st.spell then
      local nextT = path[cur + 1] and path[cur + 1].kind == "train" and path[cur + 1]
      local left = 0
      local r = GF.ProfRecipe(st.spell)
      for x = skill, st.to - 1 do left = left + 1 / GF.ProfChance(r, x) end
      p.note:SetText(("|cff9d9d9dAt %d: about %d more|r %s%s"):format(skill, math.ceil(left - 0.001), Fit(GF.ProfRecipeName(st.spell) or "?", 160),
        nextT and ("|cff9d9d9d, then train %s.|r"):format(nextT.rank) or "|cff9d9d9d. Hover a step for its colours.|r"))
    else p.note:SetText("|cff9d9d9dHover a step for its colours and where to learn it.|r") end
    p.t.empty = "No recipe data for this profession."
    p.t:Set(data, ("To 300: about %s"):format(GF.FarmMoney(total)))
    local _, label = GF.ProfMatRange(skill)
    Btn(p.b1, "Send to Auctionator", function()
      local list, _, lab = GF.ProfMaterials(idx, skill, max)
      GF.ProfToAuctionator(list, ("Gold Farm: %s %d %s"):format(name, skill, lab))
    end, { "Auctionator shopping list", ("The materials you're missing %s (bags and bank counted) as an Auctionator shopping list. Change the range in Materials. Vendor items and what you gather yourself are left out."):format(label) })
    Btn(p.b2, "List to chat", function()
      local list, tot, lab = GF.ProfMaterials(idx, skill, max)
      GF.Print(("%s %d, the materials %s (bags and bank counted), about %s to buy:"):format(name, skill, lab, GF.FarmMoney(tot)))
      for _, e in ipairs(list) do if e.missing > 0 then print(("  %d %s  %s"):format(e.missing, GF.ProfItemName(e.id),
        e.src == "own" and (GF.PROF_OWN_TEXT[GF.ProfOwnSource(e.id)] or "") or e.each and GF.FarmMoney(e.total) or "?")) end end
    end, { "Materials to chat", ("What you're missing %s, in chat."):format(label) })
    Btn(p.b3, nil)
  end

  -- Materials (1.11.0, was Shopping): what the path takes for a range you pick, and how to get each
  local RANGES = { "step", "next", "300" }
  local function DrawMat(idx, skill, max, name)
    Use(p.st)
    local list, total, label = GF.ProfMaterials(idx, skill, max)
    p.list = list
    -- the range buttons sit on the note line
    p.note:SetText("|cff9d9d9dFor:|r")
    local x = 26
    for i, rg in ipairs(RANGES) do
      local b = p.range[i]
      local to = GF.ProfMatRange(skill, rg)
      local lab = rg == "step" and "This step" or rg == "next" and (to and to < 300 and ("To next trainer (%d)"):format(to)) or "To 300"
      if rg == "next" and not (to and to < 300) then b:Hide()
      else
        Relabel(b, lab, 14); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -50); b:Show()
        GF.FlatOn(b, GF.ProfOpt().matRange == rg or (rg == "300" and GF.ProfOpt().matRange == "next" and not (to and to < 300)))
        x = x + b:GetWidth() - 1
      end
    end
    if p.sel then local keep; for _, e in ipairs(list) do if e.id == p.sel.id then keep = e end end; p.sel = keep end
    p.sel = p.sel or list[1]
    local data, ownN = {}, 0
    for _, e in ipairs(list) do
      local farm = GF.ProfFarmRow(e.id)
      local own = e.src == "own" and GF.ProfOwnSource(e.id)
      if own and e.missing > 0 then ownN = ownN + 1 end
      local get = own and ("|cffffd100" .. GF.PROF_OWN_TEXT[own] .. "|r") or e.src == "vendor" and "vendor"
        or e.src == "ah" and "auction house" or e.src == "guess" and "auction house |cff9d9d9d~|r" or "|cff9d9d9d?|r"
      local cost = e.missing == 0 and "|cff40ff40have|r" or own and "|cff9d9d9dfree|r" or e.each and GF.FarmMoney(e.total) or "|cff9d9d9d?|r"
      local tip = { GF.ProfItemName(e.id), ("Need %d, have %d (bags and bank), %d to get."):format(e.need, e.have, e.missing) }
      if own then
        local real, rsrc = GF.ProfBuyPrice(e.id, true)
        tip[#tip + 1] = ("You gather it yourself, so it counts as free%s. Options (the gear) turns that off."):format(
          real and rsrc ~= "vendor" and (" (it sells for about %s each)"):format(GF.FarmMoney(real)) or "")
      elseif e.each then
        tip[#tip + 1] = ("Buy: %s each%s."):format(GF.FarmMoney(e.each), e.src == "vendor" and " from a vendor" or e.src == "guess" and " (a guess: no auction price yet)" or " (Auctionator)")
      else tip[#tip + 1] = "No price: scan the auction house with Auctionator." end
      if farm then
        tip[#tip + 1] = ("Farm: %s, %s: about %d an hour (%s for %d)."):format(farm.name, farm.zone, math.floor(farm.per + 0.5), Hours(e.missing / farm.per * 3600), e.missing)
      end
      local nm = Fit(GF.ProfItemName(e.id) or "?", p.st.cols[1][3] - 2)
      data[#data + 1] = { pick = e, lit = (e == p.sel), cells = FitRow(p.st, { ("|cff%s%s|r"):format(QCOL[GF.ProfItemQuality(e.id) or 1] or "ffffff", nm),
        tostring(e.need), (e.missing == 0 and "|cff40ff40" or "") .. e.have .. "|r", get, cost }), tip = tip }
    end
    p.t.empty = "Nothing to get: the steps need nothing, or there is no path."
    p.t:Set(data, ("To buy %s: about %s%s"):format(label, GF.FarmMoney(total), ownN > 0 and (", plus %d you gather"):format(ownN) or ""))
    local e = p.sel
    local farm = e and GF.ProfFarmRow(e.id)
    Btn(p.b1, "Send to Auctionator", function() GF.ProfToAuctionator(list, ("Gold Farm: %s %d %s"):format(name, skill, label)) end,
      { "Auctionator shopping list", "What you're missing as an Auctionator shopping list (exact names, how many). Vendor items and what you gather yourself are left out." })
    Btn(p.b2, "Where to farm", function()
      if not e then return end
      GF.MenuToggle("where")
      local wp = GF.MenuPageFrame("where")
      if wp then wp.edit:SetText(GF.ProfItemName(e.id)); wp.Search(e.id) end
    end, { "Where to farm", "Opens Where to farm for the picked material." })
    if farm and e.missing > 0 then
      Btn(p.b3, "Farm " .. e.missing, function() GF.WhereStart(farm, math.max(1, math.min(200, e.missing))) end,
        { "Targeted farm", "Pins and the farm session for the best mob, and the bar counts the material up to what you need." })
    else Btn(p.b3, nil) end
    if p.b2.SetEnabled then p.b2:SetEnabled(e and GF.WhereDrops and GF.WhereDrops(e.id) and true or false) end
  end

  -- Mining, Herbalism, Skinning: what to gather at each skill, and where
  function p.Go(st)
    local r = GF.GatherGo(st)
    if r == "where" then
      GF.MenuToggle("where")
      local wp = GF.MenuPageFrame("where")
      if wp and st.item then wp.edit:SetText(GF.ProfItemName(st.item) or ""); wp.Search(st.item) end
    elseif not r then GF.Print("No route there at your skill yet.") end
  end
  -- "Mithril Deposit" -> "Mithril", "Small Thorium Vein" -> "Small Thorium" (the column says Mine)
  local function Short(n) return (tostring(n or "?"):gsub(" Mineral Vein$", ""):gsub(" Vein$", ""):gsub(" Deposit$", "")) end
  local function DrawGather(key, skill, max, name, learned)
    Use(p.gt)
    local kind = GF.ProfGatherKind(key)
    Cols(p.gt, { "Skill", kind == "s" and "Beasts" or kind == "m" and "Mine" or "Herb", "Where", "Per hour", "" })
    local path = GF.GatherPath(key, skill, max)
    local data, cur = {}, nil
    for _, st in ipairs(path) do
      if st.kind == "train" then data[#data + 1] = TrainRow(st, 5)
      elseif st.kind == "none" then
        data[#data + 1] = { cells = { ("%d-%d"):format(st.from, st.to), "|cff9d9d9dnothing found|r", "", "", "" } }
      else
        local isCur = not cur and skill >= st.from and skill < st.to
        local d = { step = st }
        if isCur then cur = d end
        local what = kind == "s" and (st.lo == st.hi and ("lvl %d"):format(st.lo) or ("lvl %d-%d"):format(st.lo, st.hi)) or Short(st.main)
        local where = kind == "s" and (st.zone .. ": " .. st.name) or st.zone
        local o1, y1, g1, gr1 = GF.GatherColors(st.req)
        d.cells = FitRow(p.gt, { ("%d-%d"):format(st.from, st.to), what, where, Gold(st.gold), "" })
        d.tip = { kind == "s" and (st.name .. ", " .. st.zone) or (st.main .. " in " .. st.zone),
          ("|cffff8040%d|r |cffffff00%d|r |cff40c040%d|r |cff808080%d|r: a point every time to %d, then less and less."):format(o1, y1, g1, gr1, g1 - 1),
          ("About %d skill points an hour from %d, %s an hour (%s)."):format(math.floor(st.ph + 0.5), st.from, GF.FarmMoney(st.gold),
            kind == "s" and "skins only, Auctionator prices" or "everything you gather there, Auctionator prices"),
          kind == "s" and "Click to pick it, then Farm: its camps on the map and the minimap." or "Click to pick it, then Route: the loop through the zone's nodes, with dots on the minimap." }
        data[#data + 1] = d
        if st.alt and isCur then          -- another choice, only for the step you are on (the rest stays quiet)
          local a = st.alt
          local alt = { step = { kind = "gather", from = st.from, to = st.to, map = a.map, zone = a.zone, main = a.main, req = a.req, ph = a.ph,
            gold = a.gold, mob = a.mob, item = a.item, lo = a.lo, hi = a.hi, name = a.name, gkind = kind } }
          local aw = kind == "s" and ("lvl %d-%d"):format(a.lo or 0, a.hi or 0) or Short(a.main)
          alt.cells = FitRow(p.gt, { "", "|cff9d9d9dor " .. aw .. "|r", "|cff9d9d9d" .. (kind == "s" and (a.zone .. ": " .. a.name) or a.zone) .. "|r",
            "|cff9d9d9d" .. Gold(a.gold):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r", "" })
          alt.tip = { "Another choice", ("%s: about %d points an hour, %s an hour."):format(a.zone, math.floor(a.ph + 0.5), GF.FarmMoney(a.gold)) }
          data[#data + 1] = alt
        end
      end
    end
    -- the picked step: yours unless you clicked another
    if not p.pick or p.pick.gkind ~= kind then p.pick = cur and cur.step or (data[1] and data[1].step) end
    local at
    for i, d in ipairs(data) do d.lit = d.step ~= nil and d.step == p.pick; if d.lit then at = i end end
    if at then p.t.page = math.max(1, math.ceil(at / ROWS)) end
    -- the note: what is best now
    local now = cur and cur.step
    if kind == "s" then
      -- the highest level you can skin: level x 5 from 100, (level - 10) x 10 from 10
      local top = skill >= 100 and math.floor(skill / 5) or skill >= 10 and (math.floor(skill / 10) + 10) or 10
      p.note:SetText(learned and ("|cff9d9d9dAt %d you can skin beasts up to level %d.|r"):format(skill, top)
        or ("|cff9d9d9dYou don't have %s: shown from 1. Any trainer teaches it.|r"):format(name))
    elseif now then
      local c = GF.GatherColor(now.req, skill)
      p.note:SetText(("|cff9d9d9dBest for you now: |r|cff40c0ff%s in %s|r|cff9d9d9d (%s at %d).|r"):format(Short(now.main), now.zone, c, skill))
    else
      p.note:SetText(learned and "|cff9d9d9dYou are at the top.|r" or ("|cff9d9d9dYou don't have %s: shown from 1.|r"):format(name))
    end
    p.t.empty = "No data for this profession."
    p.t:Set(data, kind == "s" and "Per hour: skins only, Auctionator prices" or "Per hour: what you gather, Auctionator prices")
    -- the button on the picked row
    local shownRow
    if at and math.ceil(at / ROWS) == p.t.page then shownRow = at - (p.t.page - 1) * ROWS end
    if shownRow and p.pick and p.pick.map then
      Relabel(p.go, kind == "s" and "Farm" or "Route", 12)
      p.go:ClearAllPoints(); p.go:SetPoint("TOPRIGHT", p, "TOPLEFT", PW, TY - 16 - (shownRow - 1) * 15)
      p.go.tip = kind == "s" and { "Farm", "Its camps on the map and the minimap, and Where to farm with its skin." }
        or { "Route", "Start the loop through this zone's nodes: dots on the minimap, the next one with a green ring." }
      p.go:Show()
    else p.go:Hide() end
    if kind == "s" then
      Btn(p.b1, "Where to farm", function() GF.MenuToggle("where") end, { "Where to farm", "Every place to farm an item, leather and hides too." })
      Btn(p.b2, nil)
    else
      Btn(p.b1, "Open Routes", function() GF.RouteOpt().kind = kind; GF.RouteCacheClear(); GF.MenuToggle("routes") end,
        { "Routes", "Every zone's loop for herbs and ores, best gold an hour first." })
      Btn(p.b2, nil)
    end
    Btn(p.b3, nil)
  end

  -- 1.11.0: the skill bar is a road from 1 to 300 with its stops: trainers (blue), plans to buy (orange), you (gold).
  -- Hover a mark for what it is; click it and the list goes there.
  p.marks = {}
  local function Mark(i)
    local m = p.marks[i]
    if not m then
      m = CreateFrame("Button", nil, p.bar); m:SetSize(7, 12)
      m.t = m:CreateTexture(nil, "OVERLAY"); m.t:SetSize(2, 5); m.t:SetPoint("BOTTOM", 0, 0)
      m:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.tip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self.tip[1], 1, 0.82, 0)
        for k = 2, #self.tip do GameTooltip:AddLine(self.tip[k], 1, 1, 1, true) end
        GameTooltip:Show()
      end)
      m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      m:SetScript("OnClick", function(self) if self.row and p.t == p.pt then p.t:ShowIndex(self.row); p.t:Draw() end end)
      p.marks[i] = m
    end
    return m
  end
  function p.Road(sel, skill, max)
    local n = 0
    local function Add(at, col, tip, row)
      n = n + 1
      local m = Mark(n)
      m:ClearAllPoints(); m:SetPoint("CENTER", p.bar, "LEFT", math.floor(PW * math.min(300, math.max(1, at)) / 300), 0)
      m.t:SetColorTexture(col[1], col[2], col[3], col[4] or 1); m.tip = tip; m.row = row; m:Show()
    end
    local onPath = p.t == p.pt and p.path
    local trained = {}
    if onPath then
      for i, st in ipairs(p.path) do
        if st.kind == "train" then
          trained[st.at] = true
          Add(st.at, { 0.25, 0.75, 1 }, { ("Train %s at %d"):format(st.rank, st.at), GF.ProfTrainerText(st) .. ".",
            ((st.level or 1) > 1 and "From skill %d and level %d." or "From skill %d."):format(st.need, st.level) }, p.rowOf and p.rowOf[i])
        elseif st.kind == "craft" and st.to > skill then
          local v = GF.ProfVendorPattern(GF.ProfRecipe(st.spell) or {})
          if v then
            Add(st.from, { 1, 0.6, 0.2 }, { "Plans to buy: " .. (GF.ProfRecipeName(st.spell) or "?"),
              ("%s sells them for %s."):format(("%s, %s"):format(v[2], GF.ZoneName(v[4])), GF.FarmMoney(v[7] or 0)) }, p.rowOf and p.rowOf[i])
          end
        end
      end
    end
    for _, rk in ipairs(GF.PROF_RANKS or {}) do
      if not trained[rk.cap] then
        local done = (max or 0) > rk.cap
        Add(rk.cap, done and { 0.25, 0.5, 0.65, 0.6 } or { 0.25, 0.75, 1 },
          { ("%s at %d"):format(rk.rank, rk.cap), done and "Done: you have it." or ("Train %s from skill %d."):format(rk.rank, rk.at) })
      end
    end
    if (p.skills or {})[sel] then Add(skill, { 1, 0.82, 0 }, { ("You: %d"):format(skill), "Your skill now." }) end
    for i = n + 1, #p.marks do p.marks[i]:Hide() end
  end

  function p.Draw()
    local sel = p.key
    local s = (p.skills or {})[sel]
    local skill, max = s and s[1] or 1, s and s[2] or 0
    local name = Name(sel)
    local idx = GF.ProfIndex(sel)
    -- the view tabs
    local smelt = GF.ProfIndex("smelting")
    local v1, v2
    if sel == "mining" and type(smelt) == "number" then v1, v2 = "Gather", "Smelting"
    elseif type(idx) == "number" then v1, v2 = "Path", "Shopping" end
    if v1 then
      Relabel(p.view1, v1, 14); Relabel(p.view2, v2, 14); PlaceViews(); p.view1:Show(); p.view2:Show()
      local second = (sel == "mining") and GF.ProfOpt().mineView == "smelt" or (sel ~= "mining" and GF.ProfOpt().view == "mat")
      GF.FlatOn(p.view1, not second); GF.FlatOn(p.view2, second)
    else p.view1:Hide(); p.view2:Hide() end
    -- the skill bar: your skill of 300, the rank and what to train next
    local rankName = max >= 300 and "Artisan" or max >= 225 and "Expert" or max >= 150 and "Journeyman" or "Apprentice"
    local nextRank
    for _, rk in ipairs(GF.PROF_RANKS or {}) do if max < 300 and rk.cap >= math.max(max, 75) then nextRank = rk; break end end
    p.bar.fill:SetWidth(math.max(1, math.floor(PW * math.min(1, (s and skill or 0) / 300))))
    if s then
      p.bar.text:SetText(("%d / %d · %s%s"):format(skill, max, rankName,
        nextRank and (" · train %s at %d+"):format(nextRank.rank, nextRank.at) or ""))
    else
      p.bar.text:SetText(("%s: not learned · shown from 1"):format(name))
    end
    -- the page
    for _, b in ipairs(p.range) do b:Hide() end
    if sel == "fishing" then DrawFishing(skill, max)
    elseif type(idx) == "string" then
      if sel == "mining" and GF.ProfOpt().mineView == "smelt" and type(smelt) == "number" then
        DrawPath(smelt, skill, max, "Mining", "smelting")
      else DrawGather(sel, skill, max, name, s ~= nil) end
    elseif GF.ProfOpt().view == "mat" then DrawMat(idx, skill, max, name)
    else DrawPath(idx, skill, max, name, sel) end
    PlaceButtons()
    p.optBench:Sync(); p.optChat:Sync(); p.optBar:Sync(); p.optOwn:Sync()
    p.Road(sel, skill, max, idx)
    if type(idx) == "number" then p.optBar:Show() else p.optBar:Hide() end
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

local Show

-- 1.10.0: the window got a new size: the pages are built again for it (each page is built when it is first shown)
local function Relayout(w, h)
  W, H = math.max(W0, w or W0), math.max(H0, h or H0)
  ROWS = ROWS0 + math.floor((H - H0) / 15)
  GROW = math.floor((W - W0) / 7)
  if not menu then return end
  menu.rule:SetSize(1, H - 30)
  for _, p in pairs(pages) do p:Hide() end
  pages = {}
  if current and menu:IsShown() then Show(current) end
end
function GF.MenuSize() return W, H, ROWS end

Show = function(key)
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
  menu._gfSize = { w = W0, h = H0, apply = Relayout }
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
function GF.MenuRefresh() if menu and menu:IsShown() and menu.Refresh then menu.Refresh() end end

function GF.MenuToggle(key)
  if not menu then Build() end
  if menu:IsShown() and not key then menu:Hide(); return end
  menu:Show()
  Show(key or current or GF.DB().menuPage or "session")
end
