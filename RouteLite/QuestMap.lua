-- Quest icons on the world map (0.43), the idea of Questie's map icons, drawn by RouteLite with the game's own icons:
--   yellow !  a quest giver you can take a quest from now (the quests "Quests here" lists, too hard ones left out)
--   ?         where to turn in a quest of your log that is complete
--   dot       where the objectives of a quest of your log can be done (a few spots per quest)
-- Hover: the quest's name and level. Click: the arrow goes there. Settings > Quest list > Quest icons on the world map.
-- Turned off by itself while Questie runs, so its icons are not drawn twice.
local _, RL = ...

local ICON_AVAIL = "Interface\\GossipFrame\\AvailableQuestIcon"
local ICON_TURNIN = "Interface\\GossipFrame\\ActiveQuestIcon"
local MAX_PINS, OBJ_PER_QUEST = 120, 8
local AREA_R = 6        -- map percent: spawn points closer than this to an area's first point are that area

function RL.QuestieRunning()
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    local ok, on = pcall(C_AddOns.IsAddOnLoaded, "Questie")
    if ok and on then return true end
  end
  if IsAddOnLoaded then local ok, on = pcall(IsAddOnLoaded, "Questie"); if ok and on then return true end end
  return false
end

function RL.QuestMapOn() return not (RouteLiteDB and RouteLiteDB.questMap == false) end
function RL.QuestMapActive() return RL.QuestMapOn() and not RL.QuestieRunning() end
function RL.QuestMapToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.questMap = not RL.QuestMapOn()
  if RL.QuestMapRefresh then RL.QuestMapRefresh(true) end
end

-- What to draw on one map: { { kind = "avail" | "turnin" | "obj", x, y, id, title, level } }
function RL.QuestMapPins(map)
  local out = {}
  if not map then return out end
  if RL.AvailGather and RL.AvailIndexReady and RL.AvailIndexReady() then
    for _, it in ipairs(RL.AvailGather("now", true, map)) do
      if not it.hard and not it.locked and it.e.x and it.e.y and not (RL.QuestTooLow and RL.QuestTooLow(it.e)) then
        out[#out + 1] = { kind = "avail", x = it.e.x, y = it.e.y, id = it.e.id, level = RL.QuestLevelOf(it.e),
                          title = RL.QuestNameById and RL.QuestNameById(it.e.id) or ("Quest " .. it.e.id) }
      end
    end
  end
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    if q.complete then
      local t = RL.QuestTurnIn and RL.QuestTurnIn(q.id, map)
      local p = t and t.pts and t.pts[1]
      if p then out[#out + 1] = { kind = "turnin", x = p[1], y = p[2], id = q.id, title = q.title, level = q.level, npc = t.npc } end
    else
      local spots = RL.QuestSpots and RL.QuestSpots(q.id, map)
      if type(spots) == "table" then
        -- 0.51: one marker per spawn area (points close together are one area), biggest areas first, so a mob that
        -- stands in several places shows every place, not only its first spawns
        local n = 0
        for _, kind in ipairs({ "slay", "loot", "object" }) do
          local s = spots[kind]
          for _, c in ipairs((s and s.areas) or RL.SpotAreas((s and s.pts) or {})) do
            if n >= OBJ_PER_QUEST then break end
            n = n + 1
            out[#out + 1] = { kind = "obj", obj = kind, x = c[1], y = c[2], id = q.id, title = q.title, level = q.level, what = s.label,
                              objectives = q.objectives, count = c.n }
          end
        end
      end
    end
  end
  -- 0.49: Forever's rares (Data\ForeverPlaces.lua), under the quest icons
  if RL.HelperOn and RL.HelperOn("rareMap") and RL.FRaresOnMap then
    for _, r in ipairs(RL.FRaresOnMap(map)) do
      out[#out + 1] = { kind = "rare", x = r.x, y = r.y, id = r.npc, title = r.name, npc = r.npc }
    end
  end
  return out
end

-- 0.51: spawn points grouped into areas: { { x, y, n = points }, ... } biggest first; x, y the middle of the area
function RL.SpotAreas(pts, r)
  r = r or AREA_R
  local areas = {}
  for _, p in ipairs(pts) do
    local best, bd
    for _, a in ipairs(areas) do
      local d = math.max(math.abs(a.sx / a.n - p[1]), math.abs(a.sy / a.n - p[2]))
      if d <= r and (not bd or d < bd) then best, bd = a, d end
    end
    if best then best.sx, best.sy, best.n = best.sx + p[1], best.sy + p[2], best.n + 1
    else areas[#areas + 1] = { sx = p[1], sy = p[2], n = 1 } end
  end
  table.sort(areas, function(a, b) return a.n > b.n end)
  local out = {}
  for i, a in ipairs(areas) do out[i] = { a.sx / a.n, a.sy / a.n, n = a.n } end
  return out
end

-- 0.43.4: the tooltip of a spot lists every icon under the mouse (they often sit on top of each other), one block per
-- quest: its name, then what to do there. Objectives show their progress ("Vilebranch Scalper slain: 4/30").
function RL.QuestMapTipLines(list)
  local out, seen = {}, {}
  for _, d in ipairs(list) do
    local key = d.kind .. ":" .. (d.id or 0)
    if not seen[key] then
      seen[key] = true
      if d.kind == "rare" then
        out[#out + 1] = { text = d.title or "Rare", r = 0.75, g = 0.75, b = 1 }
        for _, l in ipairs(RL.FRareLines and RL.FRareLines(d.npc) or {}) do out[#out + 1] = { text = "  " .. l, r = 1, g = 1, b = 1 } end
      else
      out[#out + 1] = { text = ("[%d] %s"):format(d.level or 0, d.title or ""), r = 1, g = 0.82, b = 0 }
      local hint = RL.QuestHint and RL.QuestHint(d.id)
      if d.kind == "avail" then
        out[#out + 1] = { text = "  " .. ((RL.ForeverStartText and RL.ForeverStartText(d.id)) or "Quest to pick up"), r = 1, g = 1, b = 1 }
      elseif d.kind == "turnin" then out[#out + 1] = { text = "  Turn in" .. (d.npc and (": " .. d.npc) or ""), r = 0.25, g = 1, b = 0.25 }
      else
        local verb = (d.obj == "loot" and "Loot from: ") or (d.obj == "object" and "Use: ") or "Kill: "
        if d.what then out[#out + 1] = { text = "  " .. verb .. d.what, r = 1, g = 1, b = 1 } end
        for _, o in ipairs(d.objectives or {}) do
          if o.text and o.text ~= "" then
            out[#out + 1] = { text = "  " .. o.text, r = o.finished and 0.5 or 0.9, g = o.finished and 0.8 or 0.9, b = o.finished and 0.5 or 0.9 }
          end
        end
      end
      if hint then out[#out + 1] = { text = "  Hint: " .. hint, r = 0.55, g = 0.8, b = 1, wrap = true } end
      end
    end
  end
  out[#out + 1] = { text = "Click: arrow here", r = 0.6, g = 0.6, b = 0.6 }
  return out
end

-- ===== Drawing =====
local layer, pins, shownKey = nil, {}, nil
local keyVals = {}

local function Canvas()
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return nil, nil end
  return wm, (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
end

local function Pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, layer)
  p.tex = p:CreateTexture(nil, "OVERLAY")
  p.tex:SetAllPoints(p)
  p:SetScript("OnEnter", function(self)
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local lines = RL.QuestMapTipLines(RL.QuestMapPinsAt(self))
    for i, l in ipairs(lines) do
      if i == 1 then GameTooltip:SetText(l.text, l.r, l.g, l.b) else GameTooltip:AddLine(l.text, l.r, l.g, l.b, l.wrap) end
    end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  p:SetScript("OnClick", function(self)
    local d = self.data
    if d and RL.GoToPoint then RL.GoToPoint(self.map, d.x, d.y, d.title) end
  end)
  pins[i] = p
  return p
end

function RL.QuestMapRefresh(force)
  local wm, canvas = Canvas()
  if not (wm and canvas) then return end
  if not layer then
    layer = CreateFrame("Frame", "RouteLiteQuestMapLayer", canvas)
    layer:SetAllPoints(canvas)
    if layer.SetFrameLevel and canvas.GetFrameLevel then layer:SetFrameLevel((canvas:GetFrameLevel() or 1) + 10) end
  end
  local map = wm.GetMapID and wm:GetMapID()
  local on = RL.QuestMapActive() and wm.IsShown and wm:IsShown() and map ~= nil
  local scaleKey = (canvas.GetEffectiveScale and math.floor((canvas:GetEffectiveScale() or 1) * 100)) or 0
  local same
  if on then same = RL.SameKey(keyVals, map, RL.LogVersion and RL.LogVersion() or 0, scaleKey, RL.LowQuestMode())
  else same = RL.SameKey(keyVals, false) end
  if same and not force then return end
  shownKey = on or nil
  for _, p in ipairs(pins) do p:Hide() end
  if not on then layer:Hide(); return end
  layer:Show()
  local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
  if w <= 0 or h <= 0 then keyVals.n = nil; return end   -- 0.43.9: not laid out yet: try again on the next check
  local list = RL.QuestMapPins(map)
  -- objectives first, so the ! and ? are drawn over them
  table.sort(list, function(a, b)
    local ra = (a.kind == "rare") and 0 or (a.kind == "obj") and 1 or 2
    local rb = (b.kind == "rare") and 0 or (b.kind == "obj") and 1 or 2
    if ra ~= rb then return ra < rb end
    return (a.id or 0) < (b.id or 0)
  end)
  local size = RL.MapPinSize(canvas, 18)
  for i, d in ipairs(list) do
    if i > MAX_PINS then break end
    local p = Pin(i)
    p.data, p.map = d, map
    p:ClearAllPoints()
    if d.kind == "rare" then
      p:SetSize(size * 0.8, size * 0.8)
      p.tex:SetTexture(RL.RARE_ICON)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.95) end
    elseif d.kind == "obj" then
      p:SetSize(size * 0.75, size * 0.75)
      p.tex:SetTexture(RL.IconPath and RL.IconPath(d.obj or "slay") or nil)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.9) end
    else
      p:SetSize(size, size)
      p.tex:SetTexture(d.kind == "avail" and ICON_AVAIL or ICON_TURNIN)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 1) end
    end
    p.cx, p.cy = d.x / 100 * w, d.y / 100 * h
    p:SetPoint("CENTER", layer, "TOPLEFT", p.cx, -p.cy)
    if p.SetFrameLevel and layer.GetFrameLevel then p:SetFrameLevel((layer:GetFrameLevel() or 1) + (d.kind == "obj" and 1 or 2)) end
    p:Show()
  end
end
function RL.QuestMapPinFrames() return pins end

-- the shown icons whose centre is within one icon of this one (itself first)
function RL.QuestMapPinsAt(pin)
  local out = { pin.data }
  local px, py = pin.cx or 0, pin.cy or 0
  local r = (pin:GetWidth() or 12)
  for _, o in ipairs(pins) do
    if o ~= pin and o:IsShown() and o.data and math.abs((o.cx or 0) - px) <= r and math.abs((o.cy or 0) - py) <= r then
      out[#out + 1] = o.data
    end
  end
  return out
end

-- 0.43.4: icons keep the same size on screen whatever the map's size (small, fullscreen) or zoom: the map image is
-- scaled, so a size in its own units is divided by its scale
function RL.MapPinSize(canvas, base)
  local ue = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
  local ce = canvas and canvas.GetEffectiveScale and canvas:GetEffectiveScale()
  if ue and ce and ce > 0 then return base * ue / ce end
  local w = canvas and canvas:GetWidth() or 1000
  return math.max(base, w / 64)
end

RL.MapWatchAdd(function() RL.QuestMapRefresh() end, 0.25)   -- 0.43.5: the shared watcher (Grind.lua)
