-- 0.55.6: the quest pins of the world map also on the minimap (Jacob: like pfQuest and Questie): the big pins, the
-- spawn dots in the quest's colour, the ! and ?. They follow you and turn with the minimap if it turns; past the edge
-- they are hidden, near it they fade. Hover: the same tooltip as on the world map. Settings > World map.
local _, RL = ...

local MAX_MINI = 150
-- how many yards the minimap shows across, by zoom (0 to 5): the game's own sizes, outdoors and indoors
local OUT_YARDS = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 }
local IN_YARDS = { [0] = 300, 240, 180, 120, 80, 50 }

function RL.MiniPinsOn() return not (RouteLiteDB and RouteLiteDB.miniPins == false) end
function RL.MiniPinsToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.miniPins = (not RL.MiniPinsOn()) and nil or false
  if RL.MiniPinsRefresh then RL.MiniPinsRefresh(true) end
end

-- where a map point goes on the minimap, from its middle in pixels (x right, y up), or nil past the edge; and how
-- far out it is (0 middle, 1 edge)
function RL.MiniPinPlace(px, py, x, y, w, h, yards, radius, facing)
  local dx = (x - px) / 100 * w          -- yards east
  local dy = (py - y) / 100 * h          -- yards north
  local k = (radius * 2) / yards
  local sx, sy = dx * k, dy * k
  if facing then
    local c, s = math.cos(facing), math.sin(facing)
    sx, sy = sx * c + sy * s, -sx * s + sy * c
  end
  local r = (sx * sx + sy * sy) ^ 0.5 / radius
  if r > 1 then return nil end
  return sx, sy, r
end

local holder, pins, list, listMap, listSig = nil, {}, {}, nil, nil
local acc = 0

local function Mini() local m = rawget(_G, "Minimap"); if type(m) == "table" and m.GetWidth then return m end end

local function Pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, holder)
  p.tex = p:CreateTexture(nil, "OVERLAY"); p.tex:SetAllPoints(p)
  p.icon = p:CreateTexture(nil, "OVERLAY", nil, 2)
  p.ring = p:CreateTexture(nil, "OVERLAY")
  p.rim = p:CreateTexture(nil, "BACKGROUND")
  p.dot = p:CreateTexture(nil, "OVERLAY", nil, 1)
  p.icon:Hide(); p.ring:Hide(); p.dot:Hide(); p.rim:Hide()
  p:SetScript("OnEnter", function(self)
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    for k, l in ipairs(RL.QuestMapTipLines({ self.data })) do
      if k == 1 then GameTooltip:SetText(l.text, l.r, l.g, l.b) else GameTooltip:AddLine(l.text, l.r, l.g, l.b, l.wrap) end
    end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  pins[i] = p
  return p
end

local function HideAll() for _, p in ipairs(pins) do p:Hide() end end

-- the list of pins for the zone you are in; built again only when the log or the zone really changed
local function Gather(map, force)
  local v = map .. ":" .. (RL.LogVersion and RL.LogVersion() or 0) .. ":" .. tostring(RL.MapPinsEach()) .. ":" .. tostring(RL.LowQuestMode())
  if v == listSig and not force then return list end
  listSig, listMap = v, map
  list = {}
  for _, d in ipairs(RL.QuestMapPins(map)) do
    if d.kind ~= "rare" then list[#list + 1] = d end
  end
  return list
end

function RL.MiniPinsRefresh(force)
  local mm = Mini()
  if not mm then return end
  if not holder then
    holder = CreateFrame("Frame", "RouteLiteMiniPins", mm)
    holder:SetAllPoints(mm)
    if holder.SetFrameLevel and mm.GetFrameLevel then holder:SetFrameLevel((mm:GetFrameLevel() or 1) + 5) end
  end
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if not (RL.MiniPinsOn() and RL.QuestMapActive() and map and pos) then HideAll(); holder:Hide(); return end
  holder:Show()
  local px, py = pos:GetXY()
  px, py = px * 100, py * 100
  local w, h = RL.MapSizeYards(map)
  local zoom = (mm.GetZoom and mm:GetZoom()) or 0
  local yards = ((IsIndoors and IsIndoors()) and IN_YARDS or OUT_YARDS)[zoom] or OUT_YARDS[0]
  local radius = (mm:GetWidth() or 140) / 2
  local facing = (GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()) or nil
  local n = 0
  for _, d in ipairs(Gather(map, force)) do
    if n >= MAX_MINI then break end
    local sx, sy, r = RL.MiniPinPlace(px, py, d.x, d.y, w, h, yards, radius, facing)
    if sx then
      n = n + 1
      local p = Pin(n)
      if p.data ~= d or force then p.data = d; RL.QuestPinLook(p, d, 16) end
      p:ClearAllPoints()
      p:SetPoint("CENTER", holder, "CENTER", sx, sy)
      p:SetAlpha(r > 0.8 and (1 - (r - 0.8) * 3) or 1)   -- fades from 1 to 0.4 over the outer fifth
      if p.SetFrameLevel then p:SetFrameLevel((holder:GetFrameLevel() or 1) + ((d.dot and 1) or (d.kind == "obj" and 2) or 3)) end
      p:Show()
    end
  end
  for i = n + 1, #pins do pins[i]:Hide() end
end
function RL.MiniPinFrames() return pins end

do
  local f = CreateFrame("Frame")
  f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + (elapsed or 0)
    if acc < 0.05 then return end     -- 20 times a second: smooth while you run, cheap
    acc = 0
    pcall(RL.MiniPinsRefresh)
  end)
end
