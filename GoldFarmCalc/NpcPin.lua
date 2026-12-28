-- 1.12.0: one NPC pinned on the world map and the minimap, from the Professions path (Jacob: "it would be very nice to
-- be able to pin vendor for those books on maps"): the Expert book vendor, an Artisan trainer or quest giver, the vendor
-- of a recipe's plans. One pin at a time, kept per character. Its own layer: Where to farm's skulls and the route
-- rings are left alone. Not the game's own map pin (1.10.5: Jacob asked for none).
--   It comes off when clicked again, with /gfc pin off, when you talk to that NPC, or when the rank or recipe is learned.
-- A pin: { name, map, x, y (0-100), item, icon, what, key, cap, spell, from } (GF.ProfTrainerNpc, GF.ProfPatternNpc)
local _, GF = ...

local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local BOOK = "Interface\\Icons\\INV_Misc_Book_09"
local OUT_YARDS = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 }
local IN_YARDS = { [0] = 300, 240, 180, 120, 80, 50 }

local function DB()
  local db = GF.DB()
  if db.npcPin ~= nil and type(db.npcPin) ~= "table" then db.npcPin = nil end
  return db
end
function GF.NpcPin() return DB().npcPin end
local function Same(a, b) return a and b and a.name == b.name and a.map == b.map end
function GF.NpcPinIs(pin) return Same(GF.NpcPin(), pin) == true end

local function Coords(pin) return ("%s %.1f, %.1f"):format(GF.ZoneName(pin.map), pin.x, pin.y) end

-- the pin's picture: the book's or the plans' own icon, else the trainer or quest mark
function GF.NpcPinIcon(pin)
  if not pin then return BOOK end
  if pin.item then
    local f = (C_Item and C_Item.GetItemIconByID) or rawget(_G, "GetItemIcon")
    local ok, ic = false, nil
    if f then ok, ic = pcall(f, pin.item) end
    if ok and ic and (not GF.FarmReadable or GF.FarmReadable(ic)) then return ic end
    return BOOK
  end
  return pin.icon or BOOK
end
-- the small pin at the end of a row of the path
function GF.NpcPinMark(pin) return ("|T%s:12:12|t"):format(tostring(GF.NpcPinIcon(pin))) end

-- ===== the pin's frames =====
local mapLayer, mapPin, miniLayer, miniPin
local function Tip(self)
  local pin = GF.NpcPin()
  if not (pin and GameTooltip) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(pin.name, 1, 0.82, 0)
  if pin.what then GameTooltip:AddLine(pin.what, 1, 1, 1, true) end
  GameTooltip:AddLine(Coords(pin), 0.6, 0.6, 0.6)
  GameTooltip:AddLine("Gold Farm: " .. (pin.from or "Professions") .. ". /gfc pin off takes it off.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end
local function MakePin(parent)
  local p = CreateFrame("Button", nil, parent)
  p.rim = p:CreateTexture(nil, "BACKGROUND"); p.rim:SetAllPoints(p); p.rim:SetTexture(MASK)
  if p.rim.SetVertexColor then p.rim:SetVertexColor(0.79, 0.64, 0.24, 1) end    -- the gold ring
  p.disc = p:CreateTexture(nil, "BORDER"); p.disc:SetTexture(MASK)
  if p.disc.SetVertexColor then p.disc:SetVertexColor(0, 0, 0, 1) end
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p:SetScript("OnEnter", Tip)
  p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  p:SetScript("OnClick", function() GF.NpcPinOpenMap() end)
  return p
end
local function Look(p, size, pin)
  p:SetSize(size, size)
  local ring = math.max(1, size * 0.1)
  p.disc:ClearAllPoints(); p.disc:SetPoint("TOPLEFT", p, "TOPLEFT", ring, -ring); p.disc:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -ring, ring)
  p.icon:ClearAllPoints(); p.icon:SetPoint("TOPLEFT", p, "TOPLEFT", ring * 2, -ring * 2); p.icon:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -ring * 2, ring * 2)
  local ic = GF.NpcPinIcon(pin)
  if p.iconPath ~= ic then
    p.iconPath = ic
    p.icon:SetTexture(ic)
    if type(ic) == "number" or tostring(ic):find("^Interface\\Icons") then
      if p.icon.SetTexCoord then p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
      if p.icon.SetMask and not p.masked then p.masked = pcall(p.icon.SetMask, p.icon, MASK) end
    elseif p.icon.SetTexCoord then p.icon:SetTexCoord(0, 1, 0, 1) end
  end
end

-- where the pin goes on the minimap: at the NPC when it is in view, else on the rim in its direction (alpha lower)
-- px, py, x, y 0-100; w, h the map in yards; yards what the minimap shows across; returns sx, sy, onRim
function GF.NpcMiniPlace(px, py, x, y, w, h, yards, radius, facing, square)
  local dx = (x - px) / 100 * w
  local dy = (py - y) / 100 * h
  local k = (radius * 2) / yards
  local sx, sy = dx * k, dy * k
  if facing then
    local c, s = math.cos(facing), math.sin(facing)
    sx, sy = sx * c + sy * s, -sx * s + sy * c
  end
  local edge = radius - 6
  local r = square and math.max(math.abs(sx), math.abs(sy)) or (sx * sx + sy * sy) ^ 0.5
  if r <= edge then return sx, sy, false end
  local f = edge / r
  return sx * f, sy * f, true
end

local function MiniRefresh(pin)
  local mm = rawget(_G, "Minimap")
  if not (type(mm) == "table" and mm.GetWidth) then return end
  local px, py
  if pin and GF.WherePlayerXY then px, py = GF.WherePlayerXY(pin.map) end
  if not px then if miniLayer then miniLayer:Hide() end; return end
  if not miniLayer then
    miniLayer = CreateFrame("Frame", "GoldFarmCalcNpcMiniPin", mm)
    miniLayer:SetAllPoints(mm)
    if miniLayer.SetFrameLevel and mm.GetFrameLevel then miniLayer:SetFrameLevel((mm:GetFrameLevel() or 1) + 6) end
    miniPin = MakePin(miniLayer)
  end
  local w, h = GF.WhereMapYards(pin.map)
  local zoom = (mm.GetZoom and mm:GetZoom()) or 0
  local yards = ((IsIndoors and IsIndoors()) and IN_YARDS or OUT_YARDS)[zoom] or OUT_YARDS[0]
  local radius = (mm:GetWidth() or 140) / 2
  local facing = (GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()) or nil
  if type(facing) ~= "number" or (issecretvalue and select(2, pcall(issecretvalue, facing)) == true) then facing = nil end
  local shape = rawget(_G, "GetMinimapShape")
  local square = type(shape) == "function" and select(2, pcall(shape)) == "SQUARE"
  local sx, sy, rim = GF.NpcMiniPlace(px, py, pin.x, pin.y, w, h, yards, radius, facing, square)
  miniLayer:Show()
  Look(miniPin, 14, pin)
  miniPin:ClearAllPoints(); miniPin:SetPoint("CENTER", miniLayer, "CENTER", sx, sy)
  miniPin:SetAlpha(rim and 0.75 or 1)
  miniPin.rim_ = rim
  miniPin:Show()
end

-- on the world map's own canvas, like the spawn pins (so Leatrix Maps' moved, scaled or zoomed map carries it)
local function MapRefresh(pin)
  local wm = rawget(_G, "WorldMapFrame")
  local show = false
  if pin and type(wm) == "table" and wm.IsShown and wm:IsShown() then
    local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
    if canvas and wm.GetMapID and wm:GetMapID() == pin.map then
      if not mapLayer or mapLayer:GetParent() ~= canvas then
        mapLayer = mapLayer or CreateFrame("Frame", "GoldFarmCalcNpcMapPin", canvas)
        mapLayer:SetParent(canvas); mapLayer:SetAllPoints(canvas)
        mapPin = mapPin or MakePin(mapLayer)
        GF.MapLayerTop(mapLayer, canvas, true)
      end
      GF.MapLayerTop(mapLayer, canvas)
      local cw, ch = canvas:GetWidth() or 0, canvas:GetHeight() or 0
      Look(mapPin, 24 / ((canvas.GetScale and canvas:GetScale()) or 1), pin)
      mapPin:ClearAllPoints(); mapPin:SetPoint("CENTER", mapLayer, "TOPLEFT", pin.x / 100 * cw, -pin.y / 100 * ch)
      mapLayer:Show(); mapPin:Show()
      show = true
    end
  end
  if mapLayer and not show then mapLayer:Hide() end
end

function GF.NpcPinRefresh()
  local pin = GF.NpcPin()
  if not pcall(MiniRefresh, pin) and miniLayer then miniLayer:Hide() end
  if not pcall(MapRefresh, pin) and mapLayer then mapLayer:Hide() end
end
function GF.NpcPinFrames() return mapPin, miniPin, mapLayer, miniLayer end

function GF.NpcPinOpenMap()
  local pin = GF.NpcPin()
  local wm = rawget(_G, "WorldMapFrame")
  if not (pin and type(wm) == "table") then return end
  if not wm:IsShown() then
    if ToggleWorldMap then pcall(ToggleWorldMap) else wm:Show() end
  end
  if wm.SetMapID then pcall(wm.SetMapID, wm, pin.map) end
  GF.NpcPinRefresh()
end

-- ===== on, off =====
function GF.NpcPinClear(why)
  local pin = GF.NpcPin()
  DB().npcPin = nil
  GF.NpcPinRefresh()
  if pin and why then GF.Print(why) end
  if GF.MenuRefresh then pcall(GF.MenuRefresh) end
  return pin
end
function GF.NpcPinSet(pin, quiet)
  if not (pin and pin.name and tonumber(pin.map) and tonumber(pin.x) and tonumber(pin.y)) then return false end
  local keep = {}
  for k, v in pairs(pin) do keep[k] = v end
  DB().npcPin = keep
  if not quiet then
    GF.Print(("%s%s pinned: %s. Click the row again to take it off."):format(pin.name,
      pin.what and (" (" .. pin.what:gsub("^%u", string.lower) .. ")") or "", Coords(pin)))
    GF.NpcPinOpenMap()
  end
  GF.NpcPinRefresh()
  return true
end
-- a click on a row of the path
function GF.NpcPinToggle(pin)
  if not pin then return false end
  if GF.NpcPinIs(pin) then GF.NpcPinClear(("%s: pin taken off."):format(pin.name)); return false end
  return GF.NpcPinSet(pin)
end

-- learned what the pin was for: the rank (max skill past its cap) or the recipe
function GF.NpcPinCheckLearned()
  local pin = GF.NpcPin()
  if not (pin and pin.key) then return end
  if pin.cap and GF.ProfSkills then
    local ok, sk = pcall(GF.ProfSkills)
    local s = ok and type(sk) == "table" and sk[pin.key]
    if s and (s[2] or 0) > pin.cap then GF.NpcPinClear(("Learned: %s's pin taken off."):format(pin.name)); return end
  end
  if pin.spell then
    local known = GF.ProfKnown and GF.ProfKnown(pin.key)
    if known and known[pin.spell] then GF.NpcPinClear(("Learned: %s's pin taken off."):format(pin.name)) end
  end
end
-- you talk to the pinned NPC: you are there
function GF.NpcPinTalk()
  local pin = GF.NpcPin()
  if not (pin and UnitName) then return end
  local n = UnitName("npc")
  if GF.FarmReadable and not GF.FarmReadable(n) then return end
  if n == pin.name then GF.NpcPinClear(("You're at %s: pin taken off."):format(pin.name)) end
end

function GF.NpcPinCommand(rest)
  rest = (rest or ""):lower()
  local pin = GF.NpcPin()
  if rest == "off" or rest == "clear" then
    if pin then GF.NpcPinClear(("%s: pin taken off."):format(pin.name)) else GF.Print("No NPC pinned.") end
  elseif pin then
    GF.Print(("Pinned: %s, %s. /gfc pin off takes it off."):format(pin.name, Coords(pin)))
    GF.NpcPinOpenMap()
  else
    GF.Print("No NPC pinned. In Professions (Path), click the Expert book, an Artisan row or a recipe's plans to pin who sells or teaches it.")
  end
end

do
  local f, acc = CreateFrame("Frame"), 0
  f:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.05 then return end    -- 20 times a second, like the spawn pins
    acc = 0
    if GF.NpcPin() or (miniLayer and miniLayer:IsShown()) or (mapLayer and mapLayer:IsShown()) then pcall(GF.NpcPinRefresh) end
  end)
  f:SetScript("OnEvent", function(_, e)
    if e == "SKILL_LINES_CHANGED" or e == "TRADE_SKILL_SHOW" or e == "TRADE_SKILL_UPDATE" or e == "CRAFT_SHOW" then
      pcall(GF.NpcPinCheckLearned)
    else pcall(GF.NpcPinTalk) end
  end)
  for _, e in ipairs({ "MERCHANT_SHOW", "TRAINER_SHOW", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "SKILL_LINES_CHANGED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW" }) do pcall(f.RegisterEvent, f, e) end
end
