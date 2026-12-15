-- A small stand-in for the game, enough to load RouteLite and look at its windows.
FRAMES = {}
PRINTED = {}
LEVEL = 35
MAPNOW = 1456
TIME = 1000

for _, n in ipairs({ "GameFontNormal", "GameFontHighlight", "GameFontHighlightLarge", "GameFontNormalLarge", "GameFontNormalSmall", "GameFontHighlightSmall" }) do
  _G[n] = _G[n] or { _name = n, GetName = function() return n end }
end

local function fs(parent)
  local t = { _parent = parent, _text = "", _shown = true, _w = 0, _wrap = true, _col = nil }
  function t:SetText(s) self._text = tostring(s or "") end
  function t:GetText() return self._text end
  function t:SetPoint(...) self._pt = { ... } end
  function t:ClearAllPoints() self._pt = nil end
  function t:SetWidth(w) self._w = w end
  function t:SetHeight(h) self._h = h end
  function t:SetJustifyH() end
  function t:SetJustifyV() end
  function t:SetWordWrap(v) self._wrap = v end
  function t:SetFontObject(o) if type(o) == "string" then self._font = o elseif type(o) == "table" and o._name then self._font = o._name end; self._fpath, self._fsize, self._fflags = nil, nil, nil end   -- 0.53.1: like the game, the object's font replaces a SetFont
  function t:SetTextColor(r, g, b) self._col = { r, g, b } end
  -- 0.45: fonts (skins)
  function t:GetFont() return self._fpath or "Fonts\\FRIZQT__.TTF", self._fsize or 12, self._fflags or "" end
  function t:SetFont(p, sz, fl) self._fpath, self._fsize, self._fflags = p, sz, fl; return true end
  function t:GetFontObject() local n = self._font; return n and (_G[n] or { _name = n, GetName = function() return n end }) end
  function t:SetShadowOffset(x, y) self._shadow = { x, y } end
  function t:SetShadowColor() end
  function t:GetObjectType() return "FontString" end
  -- 0.47.1: a rough width: 0.55 of the size per letter, the pixel font (PressStart2P) a full size per letter
  function t:GetStringWidth()
    local plain = self._text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local k = (self._fpath and self._fpath:find("PressStart2P")) and 1.0 or 0.55
    return #plain * (self._fsize or 12) * k
  end
  function t:SetAlpha(a) self._alpha = a end
  function t:Show() self._shown = true end
  function t:Hide() self._shown = false end
  function t:IsShown() return self._shown end
  function t:SetShown(v) self._shown = v and true or false end
  -- one line is 13 tall, wrapping every 48 characters
  function t:GetStringHeight()
    local plain = self._text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local n = 0
    for line in (plain .. "\n"):gmatch("([^\n]*)\n") do
      n = n + math.max(1, math.ceil(#line / 48))
    end
    return n * 13
  end
  return t
end

local function texture(parent)
  local t = { _parent = parent, _shown = true }
  function t:SetTexture(v) self._tex = v end
  function t:SetColorTexture(r, g, b, a) self._col = { r, g, b, a } end
  function t:SetSize(w, h) self._w, self._h = w, h end
  function t:SetWidth(w) self._w = w end
  function t:SetHeight(h) self._h = h end
  function t:SetPoint(...) self._pt = { ... } end
  function t:ClearAllPoints() self._pt = nil end
  function t:SetVertexColor(r, g, b, a) self._vcol = { r, g, b, a }; self._col = { r, g, b, a } end
  function t:SetAlpha(a) self._alpha = a end
  function t:Show() self._shown = true end
  function t:Hide() self._shown = false end
  function t:IsShown() return self._shown end
  function t:SetDrawLayer() end
  function t:SetTexCoord(...) self._tc = { ... } end
  function t:GetTexCoord() if self._tc then return unpack(self._tc) end return 0, 0, 0, 1, 1, 0, 1, 1 end
  function t:SetBlendMode(m) self._blend = m end
  function t:SetShown(v) self._shown = v and true or false end
  function t:SetAllPoints(rel) self._pt = { "ALL", rel } end
  function t:SetDesaturated(v) self._desat = v and true or false end
  function t:GetTexture() return self._tex end
  function t:SetHorizTile(v) self._htile = v end
  function t:GetObjectType() return "Texture" end
  return t
end

function CreateFrame(kind, name, parent, template)
  local f = {
    _kind = kind, _name = name, _parent = parent, _template = template,
    _shown = false, _s = {}, _hooks = {}, _pt = nil, _h = 0, _w = 0, _children = {},
  }
  FRAMES[#FRAMES + 1] = f
  if name then _G[name] = f end
  function f:SetSize(w, h) self._w, self._h = w, h end
  function f:SetWidth(w) self._w = w end
  function f:SetHeight(h) self._h = h end
  function f:GetHeight() return self._h or 0 end
  function f:GetWidth() return self._w or 0 end
  function f:SetPoint(...) self._pt = { ... } end
  function f:GetPoint()
    local p = self._pt or {}
    return p[1], p[2], p[3], p[4], p[5]
  end
  function f:ClearAllPoints() self._pt = nil end
  function f:SetMovable() end
  function f:SetResizable() end
  function f:EnableMouse() end
  function f:EnableMouseWheel() end
  function f:SetClampedToScreen() end
  function f:RegisterForDrag() end
  function f:RegisterForClicks() end
  function f:RegisterEvent(e) self._ev = self._ev or {}; self._ev[e] = true end
  function f:UnregisterEvent(e) if self._ev then self._ev[e] = nil end end
  function f:UnregisterAllEvents() self._ev = {} end
  function f:SetScript(k, fn) self._s[k] = fn end
  function f:GetScript(k) return self._s[k] end
  function f:HookScript(k, fn) self._hooks[k] = self._hooks[k] or {}; table.insert(self._hooks[k], fn) end
  function f:RunScript(k, ...) if self._s[k] then self._s[k](self, ...) end end
  function f:Show()
    self._shown = true
    if self._s.OnShow then self._s.OnShow(self) end
    for _, fn in ipairs(self._hooks.OnShow or {}) do fn(self) end
  end
  function f:Hide()
    self._shown = false
    if self._s.OnHide then self._s.OnHide(self) end
    for _, fn in ipairs(self._hooks.OnHide or {}) do fn(self) end
  end
  function f:SetShown(v) if v then self:Show() else self:Hide() end end
  function f:IsShown() return self._shown end
  function f:IsVisible() return self._shown end
  function f:Raise() self._raised = true end
  function f:SetFrameStrata(s) self._strata = s end
  function f:SetFrameLevel(n) self._level = n end
  function f:SetAllPoints(rel) self._pt = { "ALL", rel } end
  function f:GetFrameLevel() return self._level or 1 end
  function f:GetEffectiveScale() return self._scale or 1 end
  function f:GetTop() return self._top or 600 end
  function f:SetAlpha(a) self._alpha = a end
  function f:GetAlpha() return self._alpha or 1 end
  function f:SetBackdrop() end
  function f:SetBackdropColor(...) self._bdc = { ... } end
  function f:SetBackdropBorderColor(...) end
  function f:StartMoving() self._moving = true end
  function f:StopMovingOrSizing() self._moving = false end
  function f:SetText(s) self._text = tostring(s or "") end
  function f:GetText() return self._text or "" end
  function f:SetNormalFontObject() end
  function f:SetHighlightFontObject() end
  function f:SetDisabledFontObject() end
  function f:Enable() self._enabled = true end
  function f:Disable() self._enabled = false end
  function f:SetEnabled(v) self._enabled = v end
  function f:IsEnabled() return self._enabled ~= false end
  function f:GetFontString() self._fsobj = self._fsobj or fs(self); self._fsobj._text = self._text or ""; return self._fsobj end
  function f:CreateFontString(layer, _, font) local t = fs(self); t._font = font or "GameFontNormal"; self._children[#self._children + 1] = t; return t end
  function f:CreateTexture(...) local t = texture(self); self._children[#self._children + 1] = t; return t end
  function f:SetParent(p) self._parent = p end
  function f:GetParent() return self._parent end
  function f:GetName() return self._name end
  function f:GetObjectType() return self._kind end
  function f:SetAutoFocus() end
  function f:SetAttribute(k, v) self._attr = self._attr or {}; self._attr[k] = v end
  function f:GetAttribute(k) return self._attr and self._attr[k] end
  function f:GetFrameStrata() return self._strata or 'MEDIUM' end
  function f:SetMaxLetters() end
  function f:SetFontObject() end
  function f:SetTextInsets() end
  function f:ClearFocus() end
  function f:SetFocus() end
  function f:SetCursorPosition() end
  function f:SetMinMaxValues() end
  function f:SetValue() end
  function f:SetValueStep() end
  function f:SetScale(s) self._scale = s end
  function f:GetScale() return self._scale or 1 end
  function f:SetHitRectInsets() end
  -- 0.48.0: cooldown rings (Camp.lua)
  function f:SetCooldown(s, d) self._cd = { s, d } end
  function f:SetHideCountdownNumbers() end
  function f:SetDrawEdge() end
  function f:GetCenter() return 500, 400 end
  function f:SetPropagateKeyboardInput() end
  function f:GetChildren() return table.unpack(self._kids or {}) end
  function f:GetRegions() return table.unpack(self._children or {}) end
  function f:GetNormalTexture() self._ntex = self._ntex or texture(self); return self._ntex end
  function f:GetPushedTexture() self._ptex = self._ptex or texture(self); return self._ptex end
  function f:GetHighlightTexture() self._htex = self._htex or texture(self); return self._htex end
  function f:GetDisabledTexture() self._dtex = self._dtex or texture(self); return self._dtex end
  if parent and type(parent) == "table" then parent._kids = parent._kids or {}; parent._kids[#parent._kids + 1] = f end
  if kind == "Frame" or kind == "Button" then f._shown = true end
  -- the game's panel button: three pieces of red art, Left / Middle / Right
  if template and tostring(template):find("UIPanelButtonTemplate") then
    for _, k in ipairs({ "Left", "Middle", "Right" }) do
      local t = texture(f); t._tex = "Interface\\Buttons\\UI-Panel-Button-Up"; f[k] = t
    end
  end
  return f
end

UIParent = CreateFrame("Frame", "UIParent")
WorldFrame = CreateFrame("Frame", "WorldFrame")

GameTooltip = CreateFrame("Frame", "GameTooltip")
function GameTooltip:SetOwner() end
function GameTooltip:AddLine() end
function GameTooltip:AddDoubleLine() end
function GameTooltip:ClearLines() end
function GameTooltip:SetText() end
GameTooltip.Show = function(self) self._shown = true end
GameTooltip.Hide = function(self) self._shown = false end

SlashCmdList = {}
function print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  PRINTED[#PRINTED + 1] = table.concat(parts, " ")
end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) PRINTED[#PRINTED + 1] = m end }

C_Timer = {
  After = function(_, fn) if fn then fn() end end,
  NewTicker = function() return { Cancel = function() end } end,
  NewTimer = function() return { Cancel = function() end } end,
}
local function pos(x, y) return { GetXY = function() return x / 100, y / 100 end } end
C_Map = {
  GetBestMapForUnit = function() return MAPNOW end,
  GetPlayerMapPosition = function() return pos(50, 50) end,
  GetMapInfo = function(id) return { name = "Map " .. tostring(id), mapID = id, parentMapID = 0 } end,
  SetUserWaypoint = function(p) USERWP = p end,
  GetUserWaypoint = function() return USERWP end,
  HasUserWaypoint = function() return USERWP ~= nil end,
  ClearUserWaypoint = function() USERWP = nil end,
  GetUserWaypointHyperlink = function() return "|Hworldmap:1:2:3|h[Map Pin]|h" end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = pos(x * 100, y * 100) } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end, IsSuperTrackingUserWaypoint = function() return true end }
C_QuestLog = {
  GetNumQuestLogEntries = function() return 0 end,
  GetInfo = function() return nil end,
  GetTitleForQuestID = function() return nil end,
  IsQuestFlaggedCompleted = function() return false end,
  GetQuestObjectives = function() return {} end,
  ReadyForTurnIn = function() return false end,
  GetLogIndexForQuestID = function() return nil end,
}
C_Item = {
  GetItemCount = function() return 0 end,
  GetItemCooldown = function() return 0, 0, 0 end,
  GetItemInfo = function() return nil end,
}
C_TooltipInfo = { GetTrainerService = function() return nil end }
C_LFGList = nil
C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return nil end }

function GetTime() return TIME end
CURSOR_X, CURSOR_Y = 0, 0
function GetCursorPosition() return CURSOR_X, CURSOR_Y end
function UnitLevel() return LEVEL end
function UnitClass() return "Priest", "PRIEST", 5 end
function UnitRace() return "Orc", "Orc", 2 end
function UnitFactionGroup() return "Horde" end
function UnitXP() return 0 end
function UnitXPMax() return 10000 end
function UnitName() return "Tester" end
function GetZoneText() return "Thunder Bluff" end
function GetSubZoneText() return "" end
function GetRealZoneText() return "Thunder Bluff" end
function GetMoney() return 10000 end
function GetItemCount() return 0 end
function GetItemCooldown() return 0, 0, 0 end
function GetItemInfo() return nil end
function IsSpellKnown() return false end
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function IsInInstance() return false, "none" end
function IsAddOnLoaded() return false end
function GetNumQuestLogEntries() return 0, 0 end
function GetQuestLogTitle() return nil end
function GetNumTrainerServices() return 0 end
function GetTrainerServiceInfo() return nil end
function GetBindLocation() return "Razor Hill" end
function GetXPExhaustion() return nil end
function GetSpellInfo() return nil end
function GetContainerNumSlots() return 0 end
function GetContainerItemID() return nil end
function PlaySound() end
function ChatFrame_OpenChat() end
function SendChatMessage() end
function ToggleFrame() end
function ReloadUI() end
function GetBuildInfo() return "1.16.0", "60000", nil, 16001 end
function GetLocale() return "enUS" end
function GetCVar() return "0" end
function hooksecurefunc() end
function strsplit(sep, s) return s end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
Enum = { UIWidgetVisualizationType = {} }
QuestObjectiveTracker = nil
ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame")
BackdropTemplateMixin = {}
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
LE_ITEM_CLASS_PROJECTILE = 6
TAXI = {}
function NumTaxiNodes() return #TAXI end
function TaxiNodeName(i) return TAXI[i] and TAXI[i][1] end
function TaxiNodeGetType(i) return TAXI[i] and TAXI[i][2] end
