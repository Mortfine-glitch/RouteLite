-- Gold Farm & Calculator: the shared look and window helpers, taken from RouteLite (Theme.lua, Panels.lua, Resize.lua,
-- Core.lua) so the two windows look and behave the same as they do there: a dark warm background with a thin line and
-- clipped corners, flat buttons in the skin's colour, a "?" and an x on the title bar, drag to move (the place is kept),
-- and a grip in the corner to resize (60% to 160%, double-click for the normal size).
-- The look follows your side unless you pick a colour: /gfc skin [auto|gold|alliance|blue|minimal|undead|moonwood|magma]
local ADDON, GF = ...

-- ===== Saved data =====
-- GoldFarmCalcDB is per character in the .toc, but a client can still hand one character another's (a shared or
-- copied WTF folder, a client that saves it account-wide). So the table remembers whose it is. When another character
-- logs in with it, what belongs to the last one (running session, route, Where to farm target, skill overrides, speed,
-- history filter) is put away under its name in db.chars, and this character's own is taken back out (or starts
-- clean). Looks and positions stay shared.
local owned = false
local function Swap(db, from, to)
  db.chars = type(db.chars) == "table" and db.chars or {}
  local w, r = type(db.where) == "table" and db.where or {}, type(db.routes) == "table" and db.routes or {}
  db.chars[from] = { farm = db.farm, farmOpen = db.farmOpen, histChar = db.histChar, target = w.target,
    active = r.active, skill = r.skill, speed = r.speed }
  local mine = db.chars[to] or {}
  db.chars[to] = nil
  db.farm, db.farmOpen, db.histChar = mine.farm, mine.farmOpen, mine.histChar
  if type(db.where) == "table" then db.where.target = mine.target end
  if type(db.routes) == "table" then db.routes.active, db.routes.skill, db.routes.speed = mine.active, mine.skill, mine.speed end
end
local function Owner(db)
  if owned then return end
  local n = UnitName and UnitName("player")
  if type(n) ~= "string" or n == "" or n == UNKNOWNOBJECT or (GF.FarmReadable and not GF.FarmReadable(n)) then return end
  local r = GetRealmName and GetRealmName()
  -- early in loading the realm can still be unknown: wait for it, or the same character could look like another one
  -- and have its route put away
  if type(r) ~= "string" or r == "" then return end
  local me = n .. "-" .. r     -- the same as GF.CharName()
  owned = true
  local was = db.owner
  -- 1.5.1 could save the name without its realm: that is still this character
  if was and was ~= me and was ~= n then Swap(db, was, me); GF.OwnerReset = was end
  db.owner = me
end
local loggedIn = false
function GF.DBLoggedIn() loggedIn = true; GF.DB() end
function GF.DB()
  if type(GoldFarmCalcDB) ~= "table" then GoldFarmCalcDB = {} end
  if loggedIn then Owner(GoldFarmCalcDB) end     -- whose it is: checked once the player is in the world
  return GoldFarmCalcDB
end
function GF.DBOwnerRecheck() owned = false end

function GF.Print(msg) print("|cffffd100Gold Farm & Calc|r: " .. tostring(msg)) end

function GF.Version()
  local ok, v = pcall(function()
    return (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
      or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version"))
  end)
  return (ok and type(v) == "string") and v or ""
end

-- Hover tooltip for any button: a short title and a plain-language explanation.
function GF.AddTooltip(btn, title, text)
  btn:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- A yes/no box before anything that removes something (the game's own box). Without one, it just runs.
function GF.Confirm(text, yes, fn)
  if not (StaticPopupDialogs and StaticPopup_Show) then return fn() end
  StaticPopupDialogs.GOLDFARMCALC_CONFIRM = {
    text = text, button1 = yes or "Yes", button2 = "Cancel", timeout = 0, whileDead = true, hideOnEscape = true,
    showAlert = false, preferredIndex = 3,
    OnAccept = function() pcall(fn) end,
  }
  StaticPopup_Show("GOLDFARMCALC_CONFIRM")
end

-- ===== Skins (RouteLite's colour skins) =====
local CUT = 3
local THEMES = {
  gold     = { border = { 0.76, 0.65, 0.43, 1 }, fill = { 0.07, 0.065, 0.055 }, title = { 1, 0.82, 0 } },
  alliance = { border = { 0.76, 0.65, 0.43, 1 }, fill = { 0.07, 0.065, 0.055 }, title = { 1, 0.82, 0 } },
  blue     = { border = { 0.25, 0.62, 1, 1 },    fill = { 0, 0, 0 },             title = { 0.55, 0.80, 1 } },
  minimal  = { border = { 0.36, 0.36, 0.36, 1 }, fill = { 0.02, 0.02, 0.02 },    title = { 0.85, 0.85, 0.85 } },
  undead   = { border = { 0.48, 0.74, 0.38, 1 }, fill = { 0.035, 0.05, 0.035 },  title = { 0.78, 0.60, 1.0 } },
  moonwood = { border = { 0.72, 0.80, 0.96, 1 }, fill = { 0.03, 0.05, 0.08 },    title = { 0.60, 1.0, 0.80 } },
  magma    = { border = { 1.0, 0.46, 0.10, 1 },  fill = { 0.08, 0.03, 0.02 },    title = { 1.0, 0.70, 0.35 } },
}
-- Alliance keeps the warm gold window, only its buttons take the crest's blue
THEMES.alliance.title = { 0.45, 0.70, 1.0 }
GF.SKINS = { "auto", "gold", "alliance", "blue", "minimal", "undead", "moonwood", "magma" }

local function SideTheme()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  return (side == "Alliance") and "alliance" or "gold"
end
function GF.Theme()
  local n = GF.DB().theme
  return THEMES[n] and n or SideTheme()
end

local function Paint(t, r, g, b, a)
  if t.SetColorTexture then t:SetColorTexture(r, g, b, a) else t:SetTexture(r, g, b, a) end
end
local function Neg(v) return v == 0 and 0 or -v end

local styled = {}

-- Flat buttons (RouteLite 0.54's clean look): the game's art hidden, a dark fill a little lighter than the window,
-- a thin border in the skin's colour, the label in the skin's title colour, lighter under the mouse.
local function ButtonPieces(b)
  if b.Left and b.Middle and b.Right then return { b.Left, b.Middle, b.Right } end
  local n = b.GetNormalTexture and b:GetNormalTexture()
  local path = n and n.GetTexture and n:GetTexture()
  if type(path) == "string" and path:lower():find("ui%-panel%-button") then
    local out = { n }
    for _, get in ipairs({ "GetPushedTexture", "GetDisabledTexture" }) do
      local t = b[get] and b[get](b)
      if t then out[#out + 1] = t end
    end
    return out
  end
  return nil
end
local function FlatPaint(b, hover)
  local f = b._gfFlat
  if not f then return end
  local th = THEMES[GF.Theme()]
  local fill, bc = th.fill, th.border
  -- b._gfOn: the picked one of a row of tabs (lit); b._gfSeg: a tab, its label grey until picked
  local on = b._gfOn
  local up = (on and 0.16) or (hover and 0.10) or 0.05
  Paint(f.bg, math.min(1, fill[1] + up), math.min(1, fill[2] + up), math.min(1, fill[3] + up * 0.8), 0.95)
  local a = (on or hover) and 0.95 or 0.55
  for _, e in ipairs(f.edges) do Paint(e, bc[1], bc[2], bc[3], a) end
  local fs = b.GetFontString and b:GetFontString()
  if fs and fs.SetTextColor then
    local c = th.title
    if b._gfSeg and not on and not hover then pcall(fs.SetTextColor, fs, 0.75, 0.75, 0.75)
    else pcall(fs.SetTextColor, fs, c[1], c[2], c[3]) end
  end
end
local function FlatButton(b)
  if not (b.GetObjectType and b:GetObjectType() == "Button") then return end
  local pieces = ButtonPieces(b)
  if not pieces then return end
  for _, t in ipairs(pieces) do if t.SetAlpha then pcall(t.SetAlpha, t, 0) end end
  if not b._gfFlat and b.CreateTexture then
    local f = { edges = {} }
    f.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    if f.bg.SetAllPoints then f.bg:SetAllPoints(b) end
    for _, sd in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                          { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
      local e = b:CreateTexture(nil, "BORDER", nil, 1)
      e:SetPoint(sd[1], b, sd[1], 0, 0); e:SetPoint(sd[2], b, sd[2], 0, 0)
      if sd[3] then e:SetWidth(sd[3]) else e:SetHeight(sd[4]) end
      f.edges[#f.edges + 1] = e
    end
    b._gfFlat = f
    local hl = b.GetHighlightTexture and b:GetHighlightTexture()
    if hl and hl.SetAlpha then pcall(hl.SetAlpha, hl, 0) end
    if b.HookScript then
      pcall(b.HookScript, b, "OnEnter", function(self) FlatPaint(self, true) end)
      pcall(b.HookScript, b, "OnLeave", function(self) FlatPaint(self, false) end)
    end
  end
  FlatPaint(b, false)
end
GF.FlatButton = function(b) pcall(FlatButton, b) end
-- a tab (seg) of a row: lit when picked
function GF.FlatOn(b, on) b._gfSeg = true; b._gfOn = on and true or nil; FlatPaint(b, false) end
local function FlatButtons(frame, depth)
  if (depth or 0) > 6 then return end
  local ok, kids = pcall(function() return { frame:GetChildren() } end)
  if not ok then return end
  for _, c in ipairs(kids or {}) do
    if type(c) == "table" then pcall(FlatButton, c); FlatButtons(c, (depth or 0) + 1) end
  end
end

local function Recolor(frame)
  local th = THEMES[GF.Theme()]
  local alpha = type(frame._gfAlpha) == "number" and frame._gfAlpha or 0.9
  for _, t in ipairs(frame._gfFill) do Paint(t, th.fill[1], th.fill[2], th.fill[3], alpha) end
  local bc = th.border
  for _, t in ipairs(frame._gfLine) do Paint(t, bc[1], bc[2], bc[3], bc[4] or 1) end
  FlatButtons(frame)
end

-- GF.Style(frame, alpha): the background and border, drawn with plain coloured textures (no game art)
function GF.Style(frame, alpha)
  if type(frame._gfLine) == "table" then if alpha then frame._gfAlpha = alpha end; Recolor(frame); return end
  if frame.SetBackdrop then frame:SetBackdrop(nil) end
  frame._gfAlpha, frame._gfFill, frame._gfLine = alpha or 0.9, {}, {}
  local F, B = frame._gfFill, frame._gfLine
  local function tex(list, layer, x1, y1, p2, x2, y2, w, h, p1)
    local t = frame:CreateTexture(nil, layer, nil, layer == "BACKGROUND" and -8 or 0)
    t:SetPoint(p1, x1, y1)
    if p2 then t:SetPoint(p2, x2, y2) end
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    list[#list + 1] = t
  end
  -- background: the middle, plus one row per pixel of the corner at the top and at the bottom, shorter towards it
  tex(F, "BACKGROUND", 0, Neg(CUT), "BOTTOMRIGHT", 0, CUT, nil, nil, "TOPLEFT")
  for i = 0, CUT - 1 do
    local inset = CUT - i
    tex(F, "BACKGROUND", inset, Neg(i), "TOPRIGHT", -inset, Neg(i), nil, 1, "TOPLEFT")
    tex(F, "BACKGROUND", inset, i, "BOTTOMRIGHT", -inset, i, nil, 1, "BOTTOMLEFT")
  end
  -- the four sides, one pixel thick, and the clipped corners stepping diagonally
  tex(B, "BORDER", CUT, 0, "TOPRIGHT", -CUT, 0, nil, 1, "TOPLEFT")
  tex(B, "BORDER", CUT, 0, "BOTTOMRIGHT", -CUT, 0, nil, 1, "BOTTOMLEFT")
  tex(B, "BORDER", 0, Neg(CUT), "BOTTOMLEFT", 0, CUT, 1, nil, "TOPLEFT")
  tex(B, "BORDER", 0, Neg(CUT), "BOTTOMRIGHT", 0, CUT, 1, nil, "TOPRIGHT")
  for i = 0, CUT - 1 do
    local a, b = CUT - 1 - i, i
    tex(B, "BORDER", a, Neg(b), nil, nil, nil, 1, 1, "TOPLEFT")
    tex(B, "BORDER", Neg(a), Neg(b), nil, nil, nil, 1, 1, "TOPRIGHT")
    tex(B, "BORDER", a, b, nil, nil, nil, 1, 1, "BOTTOMLEFT")
    tex(B, "BORDER", Neg(a), b, nil, nil, nil, 1, 1, "BOTTOMRIGHT")
  end
  styled[#styled + 1] = frame
  Recolor(frame)
  -- the window's buttons exist only once it is built: colour them on the next frame, and every time it opens
  if C_Timer and C_Timer.After then C_Timer.After(0, function() Recolor(frame) end) end
  if frame.HookScript then frame:HookScript("OnShow", function(self) Recolor(self) end) end
end

function GF.StyleAlpha(frame, a)
  if a and type(frame._gfLine) == "table" then frame._gfAlpha = a; Recolor(frame) end
  return type(frame._gfAlpha) == "number" and frame._gfAlpha or nil
end

function GF.ThemeSet(name)
  local db = GF.DB()
  if name == "auto" then db.theme = nil
  elseif THEMES[name] then db.theme = name
  else return false end
  for _, f in ipairs(styled) do Recolor(f) end
  return true
end

-- switches a text to another game font
function GF.SetFontObj(fs, obj)
  if fs and obj and fs.SetFontObject then fs:SetFontObject(obj) end
end

-- ===== The title bar's x and ? =====
GF.WINDOW_HELP = {
  farm = { "Farm and gold", "What this farming session brings in, and gold per hour.",
    "Start, pause or start a new session at the top. Prices: Auctionator's, else a vendor's." },
  calc = { "Calculator", "Type or click a sum, Enter for the result.", "In chat: /calc 12*(3+4)" },
}

function GF.AddHelpQ(parent, key, x)
  local h = GF.WINDOW_HELP[key]
  if not (parent and h) or parent.helpQ then return parent and parent.helpQ end
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16)
  b:SetPoint("TOPRIGHT", type(x) == "number" and x or -22, -4)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", 0, 0); b.label:SetText("?"); b.label:SetTextColor(0.85, 0.75, 0.5)
  b:SetScript("OnEnter", function(self)
    self.label:SetTextColor(1, 0.9, 0.6)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(h[1], 1, 0.82, 0)
      for i = 2, #h do GameTooltip:AddLine(h[i], 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(0.85, 0.75, 0.5); if GameTooltip then GameTooltip:Hide() end end)
  b.key = key
  parent.helpQ = b
  return b
end

function GF.AddCloseX(parent, onClick, tipTitle, tipBody)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16)
  b:SetPoint("TOPRIGHT", -4, -4)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", 0, 0); b.label:SetText("x"); b.label:SetTextColor(0.85, 0.75, 0.5)
  b:SetScript("OnClick", onClick)
  GF.AddTooltip(b, tipTitle or "Close", tipBody)
  -- AddTooltip set OnEnter/OnLeave: hook the colour change on top
  if b.HookScript then
    b:HookScript("OnEnter", function(self) self.label:SetTextColor(1, 0.9, 0.6) end)
    b:HookScript("OnLeave", function(self) self.label:SetTextColor(0.85, 0.75, 0.5) end)
  end
  parent.closeX = b
  return b
end

-- ===== Sizes (the grip in the corner) =====
local MIN, MAX = 0.6, 1.6
local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
local scaled = {}          -- key -> frame

local function Scales()
  local db = GF.DB()
  if type(db.scale) ~= "table" then db.scale = {} end
  return db.scale
end

function GF.WindowScale(key)
  local v = tonumber(Scales()[key])
  if not v then return 1 end
  return math.max(MIN, math.min(MAX, v))
end

-- the new size from a drag: the window's right edge follows the mouse, its top-left corner stays put
function GF.ScaleFromDrag(start, width, dx)
  if not (start and width and width > 0) then return start or 1 end
  local s = start * (width * start + (dx or 0)) / (width * start)
  s = math.floor(s * 100 + 0.5) / 100
  return math.max(MIN, math.min(MAX, s))
end

local function ScaleInPlace(f, s)
  if not (f and f.SetScale) then return end
  local old = (f.GetScale and f:GetScale()) or 1
  if math.abs(old - s) < 0.001 then return end
  local left, top = f.GetLeft and f:GetLeft(), f.GetTop and f:GetTop()
  f:SetScale(s)
  if left and top and f.ClearAllPoints then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / s, top * old / s)
    if f._gfSavePos then f._gfSavePos(f) end
  end
end

function GF.SetWindowScale(key, s, keep)
  local f = scaled[key]
  if not f then return false end
  s = math.max(MIN, math.min(MAX, tonumber(s) or 1))
  Scales()[key] = (math.abs(s - 1) < 0.001) and nil or s
  if keep then ScaleInPlace(f, s) elseif f.SetScale then f:SetScale(s) end
  return true
end

-- target: the frame the grip sizes (the window itself, or the bar its window hangs from)
function GF.AddResizeGrip(win, key, target)
  if not win or win._gfGrip then return end
  target = target or win
  scaled[key] = target
  local g = CreateFrame("Button", nil, win)
  g:SetSize(14, 14)
  g:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -1, 1)
  if g.SetFrameLevel and win.GetFrameLevel then g:SetFrameLevel(win:GetFrameLevel() + 10) end
  if g.SetNormalTexture then
    pcall(g.SetNormalTexture, g, GRIP .. "Up")
    pcall(g.SetHighlightTexture, g, GRIP .. "Highlight")
    pcall(g.SetPushedTexture, g, GRIP .. "Down")
  end
  local dragging
  g:SetScript("OnMouseDown", function(self)
    if not (GetCursorPosition and UIParent.GetEffectiveScale) then return end
    local x = GetCursorPosition()
    dragging = { x = x / UIParent:GetEffectiveScale(), start = GF.WindowScale(key), width = target:GetWidth() }
    self:SetScript("OnUpdate", function()
      if not dragging then return end
      local cx = GetCursorPosition() / UIParent:GetEffectiveScale()
      local s = GF.ScaleFromDrag(dragging.start, dragging.width, cx - dragging.x)
      if s ~= GF.WindowScale(key) then GF.SetWindowScale(key, s, true) end
    end)
  end)
  g:SetScript("OnMouseUp", function(self) dragging = nil; self:SetScript("OnUpdate", nil) end)
  g:SetScript("OnDoubleClick", function() GF.SetWindowScale(key, 1, true) end)
  GF.AddTooltip(g, "Resize", "Drag to make this window bigger or smaller. Double-click: normal size.")
  win._gfGrip = g
  if target.SetScale then target:SetScale(GF.WindowScale(key)) end
  return g
end

-- ===== Windows: drag to move, the place is kept, an x and a ? on the title bar, a size grip =====
local order = 0
function GF.PanelBind(name, frame)
  local step = order; order = order + 1
  local function savePos(self)
    local db = GF.DB()
    db.winPos = type(db.winPos) == "table" and db.winPos or {}
    local p, _, rp, x, y = self:GetPoint()
    if type(p) == "string" then db.winPos[name] = { p, rp, x, y } end
  end
  frame._gfSavePos = savePos
  frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos(self) end)
  frame:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)
  local function onShow()
    local db = GF.DB()
    local p = type(db.winPos) == "table" and db.winPos[name]
    frame:ClearAllPoints()
    if type(p) == "table" and type(p[1]) == "string" then
      frame:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
    else
      frame:SetPoint("CENTER", UIParent, "CENTER", -step * 22, -step * 22)
    end
    GF.StyleAlpha(frame, 1)                   -- fully opaque: no ghost of what is behind
    if frame.Raise then frame:Raise() end
  end
  if frame.HookScript then frame:HookScript("OnShow", onShow) else frame:SetScript("OnShow", onShow) end
  if not frame.closeX then
    GF.AddCloseX(frame, function() frame:Hide() end, "Close", "Closes this window. The others stay open.")
  end
  local HELP_X = { farm = -164, calc = -92 }
  GF.AddHelpQ(frame, name, HELP_X[name])
  GF.AddResizeGrip(frame, name)
  -- Escape closes it, like the game's own windows
  if UISpecialFrames and frame.GetName and frame:GetName() then table.insert(UISpecialFrames, frame:GetName()) end
end

-- A layer drawn on the world map canvas must sit above every other child of that canvas: the map tiles and Blizzard's
-- own pins get frame levels well above the canvas's, so a layer only a few levels up ends up hidden under the map.
-- Checked when the layer is attached and then once a second (map addons such as Leatrix Maps add frames later).
function GF.MapLayerTop(layer, canvas, force)
  if not (layer and canvas and layer.SetFrameLevel) then return end
  local now = (GetTime and GetTime()) or 0
  if not force and layer._gfTop and now - layer._gfTop < 1 then return end
  layer._gfTop = now
  if layer.SetFrameStrata and canvas.GetFrameStrata then pcall(layer.SetFrameStrata, layer, canvas:GetFrameStrata()) end
  local top = (canvas.GetFrameLevel and canvas:GetFrameLevel()) or 1
  local ok, kids = pcall(function() return { canvas:GetChildren() } end)
  if ok then
    for _, c in ipairs(kids) do
      if c ~= layer and type(c) == "table" and c.GetFrameLevel then
        local lv = c:GetFrameLevel() or 0
        if lv > top then top = lv end
      end
    end
  end
  local want = math.min(top + 10, 9000)
  if (layer:GetFrameLevel() or 0) < want - 10 or (layer:GetFrameLevel() or 0) > want then layer:SetFrameLevel(want) end
end

-- The game's map pin (user waypoint) that routes and Where to farm set. It stays on the map and the minimap until it
-- is cleared, so we remember the one we put and take it off when the route stops or the pins are cleared, but only
-- if it is still ours (the player may have set their own since).
local ourPin
function GF.SetWaypoint(map, x, y)
  if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and map and x and y) then return false end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(map) then return false end
  local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x, y))
  if not ok then return false end
  ourPin = { map = map, x = x, y = y }
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
  return true
end
function GF.ClearWaypoint()
  if not ourPin then return end
  local pin = ourPin
  ourPin = nil
  if not (C_Map and C_Map.ClearUserWaypoint) then return end
  local cur = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
  if cur and cur.position then
    local okX, cx, cy = pcall(function()
      if cur.position.GetXY then return cur.position:GetXY() end
      return cur.position.x, cur.position.y
    end)
    if cur.uiMapID ~= pin.map or not okX or type(cx) ~= "number" or math.abs(cx - pin.x) > 0.001 or math.abs(cy - pin.y) > 0.001 then return end
  elseif C_Map.HasUserWaypoint and not C_Map.HasUserWaypoint() then return end
  pcall(C_Map.ClearUserWaypoint)
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false) end
end
