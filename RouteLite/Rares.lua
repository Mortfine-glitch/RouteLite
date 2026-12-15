-- Rare alerts (0.39): a small box when a rare mob or a treasure shows up near you, from what the Forever client tells
-- addons: the minimap's vignettes (C_VignetteInfo: a creature behind one is a rare, a game object a treasure) and the
-- nameplates (UnitClassification "rare" or "rareelite"). Click the box to put the arrow on it. One alert per rare every
-- few minutes; never for a unit on your side. Ideas from Polestar (GPLv3); the code is RouteLite's own.
local _, RL = ...

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end
local function Now() return (GetTime and GetTime()) or 0 end

local AGAIN = 300          -- seconds before the same rare alerts again
local SHOW = 12            -- seconds the box stays
local lastSeen = {}
local box

local function Box()
  if box then return box end
  box = CreateFrame("Button", "RouteLiteRareAlert", UIParent, "BackdropTemplate")
  box:SetSize(300, 52)
  box:SetPoint("TOP", UIParent, "TOP", 0, -150)
  box:SetFrameStrata("HIGH")
  if RL.Style then RL.Style(box, 0.95) end
  box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  box.title:SetPoint("TOPLEFT", 12, -9); box.title:SetWidth(276); box.title:SetJustifyH("LEFT"); box.title:SetWordWrap(false)
  box.sub = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  box.sub:SetPoint("TOPLEFT", 12, -28); box.sub:SetWidth(276); box.sub:SetJustifyH("LEFT"); box.sub:SetWordWrap(false)
  box:SetScript("OnClick", function(self)
    local t = self.target
    if t and RL.SetManualWaypoint then RL.SetManualWaypoint(t.map, t.x, t.y, t.name, "rare") end
    self:Hide()
  end)
  box:Hide()
  return box
end
function RL.RareBox() return box end

-- what = { name, kind = "rare" | "treasure", level, elite, map, x, y (0-100) }; returns true when an alert was shown
function RL.RareAlert(what)
  if not (RL.HelperOn("rares") and type(what) == "table" and type(what.name) == "string" and what.name ~= "") then return false end
  local key = (what.kind or "rare") .. ":" .. what.name
  if lastSeen[key] and Now() - lastSeen[key] < AGAIN then return false end
  lastSeen[key] = Now()
  local b = Box()
  if what.kind == "treasure" then
    b.title:SetText("|cffffd100Treasure nearby:|r " .. what.name)
  else
    b.title:SetText("|cffc0c0ffRare nearby:|r " .. what.name)
  end
  local sub = {}
  -- 0.49: what ForeverDB knows of this rare (Data\ForeverPlaces.lua): its level when the unit gave none, its respawn
  local fr = what.kind ~= "treasure" and RL.FRareByName and RL.FRare and RL.FRare(RL.FRareByName(what.name))
  if not what.level and fr then what.level, what.elite = (fr[2] ~= fr[3] and fr[3] > 0) and (fr[2] .. "-" .. fr[3]) or fr[2], fr[4] == 1 end
  if what.level then sub[#sub + 1] = ("Level %s%s"):format(what.level, what.elite and " elite" or "") end
  local rs = fr and RL.FRareRespawnText(fr, true)
  if rs then sub[#sub + 1] = rs end
  b.target = (what.map and what.x and what.y) and { map = what.map, x = what.x, y = what.y, name = what.name } or nil
  sub[#sub + 1] = b.target and "Click: put the arrow on it" or "Look around you"
  b.sub:SetText(table.concat(sub, "  |  "))
  b.shownAt = Now()
  b:Show()
  if RL.HelperOn("rareSound") and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959) end
  if C_Timer and C_Timer.After then C_Timer.After(SHOW, function() if b.shownAt and Now() - b.shownAt >= SHOW - 0.1 then b:Hide() end end) end
  return true
end

function RL.RaresForget() lastSeen = {} end

-- a vignette on the minimap
function RL.RareFromVignette(guid)
  if not (C_VignetteInfo and C_VignetteInfo.GetVignetteInfo) then return false end
  local ok, info = pcall(C_VignetteInfo.GetVignetteInfo, guid)
  if not ok or type(info) ~= "table" or Readable(info.isDead) then return false end
  local name, obj = Readable(info.name), Readable(info.objectGUID)
  if type(name) ~= "string" then return false end
  local kind = "rare"
  if type(obj) == "string" and obj:find("^GameObject") then kind = "treasure"
  elseif type(obj) == "string" and not obj:find("^Creature") and not obj:find("^Vehicle") then return false end
  local what = { name = name, kind = kind }
  local map = C_Map and C_Map.GetBestMapForUnit and Readable(C_Map.GetBestMapForUnit("player"))
  if map and C_VignetteInfo.GetVignettePosition then
    local okP, pos = pcall(C_VignetteInfo.GetVignettePosition, guid, map)
    if okP and pos then
      local x, y = pos.x, pos.y
      if pos.GetXY then x, y = pos:GetXY() end
      x, y = Readable(x), Readable(y)
      if x and y then what.map, what.x, what.y = map, x * 100, y * 100 end
    end
  end
  return RL.RareAlert(what)
end

-- a unit (nameplate, target, mouseover)
function RL.RareFromUnit(unit)
  if not (UnitClassification and UnitExists and UnitExists(unit)) then return false end
  local class = Readable(UnitClassification(unit))
  if class ~= "rare" and class ~= "rareelite" then return false end
  if UnitIsDead and Readable(UnitIsDead(unit)) then return false end
  if UnitCanAttack and Readable(UnitCanAttack("player", unit)) == false then return false end
  local name = Readable(UnitName and UnitName(unit))
  if type(name) ~= "string" then return false end
  local level = Readable(UnitLevel and UnitLevel(unit))
  if level == -1 then level = "??" end
  return RL.RareAlert({ name = name, kind = "rare", level = level, elite = class == "rareelite" })
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "VIGNETTE_MINIMAP_UPDATED", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if not RL.HelperOn("rares") then return end
  if event == "VIGNETTE_MINIMAP_UPDATED" then
    if a2 ~= false then pcall(RL.RareFromVignette, a1) end
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    pcall(RL.RareFromUnit, a1)
  elseif event == "PLAYER_TARGET_CHANGED" then
    pcall(RL.RareFromUnit, "target")
  end
end)
