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
local PER_THING, OBJ_PER_QUEST_EACH = 6, 24   -- 0.55.2: one pin per thing

-- 0.55.2: Settings > World map "A pin for each objective" (on by default); off: one pin per area for the whole quest
function RL.MapPinsEach() return not (RouteLiteDB and RouteLiteDB.mapPinsEach == false) end
function RL.MapPinsEachToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.mapPinsEach = (not RL.MapPinsEach()) and nil or false
  if RL.QuestMapRefresh then RL.QuestMapRefresh(true) end
end
-- the quest log objective a thing belongs to: its text holds the thing's name ("Tablet of Markri: 0/1")
function RL.QuestMapObjectiveFor(objectives, label)
  if type(objectives) ~= "table" or type(label) ~= "string" or label == "" then return nil end
  local low = label:lower()
  for _, o in ipairs(objectives) do
    if type(o.text) == "string" and o.text:lower():find(low, 1, true) then return o end
  end
  -- "Kill: Bloodsail Swashbuckler" vs "Bloodsail Swashbuckler slain": the same words without an "s" at the end
  local stem = low:gsub("s$", "")
  for _, o in ipairs(objectives) do
    if type(o.text) == "string" and o.text:lower():find(stem, 1, true) then return o end
  end
  return nil
end
-- 0.55.3: WoW-like (Jacob): the game's own icons, made round, in the gold ring of the minimap buttons. Game files only,
-- so nothing new for the game to load.
local PIN_ICON = { slay = "Interface\\Icons\\Ability_DualWield", object = "Interface\\Icons\\INV_Misc_Gear_01",
                   loot = "Interface\\Icons\\INV_Misc_Bag_10" }
local PIN_RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local PIN_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
RL.MAP_PIN_ICON = PIN_ICON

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
      local each = RL.MapPinsEach() and RL.QuestSpotsEach and RL.QuestSpotsEach(q.id, map) or nil
      if each and #each > 0 then
        -- 0.55.2: one pin per thing (Jacob: like Questie), per spawn area of that thing.
        -- An objective already done has no pins; the pin's tooltip shows only its own objective.
        local n = 0
        for _, e in ipairs(each) do
          local o = RL.QuestMapObjectiveFor(q.objectives, e.label)
          if not (o and o.finished) then
            -- spawns close together are one area (a mob camp), a lone object is its own exact spot
            local spots2 = RL.SpotAreas(e.pts)
            local k = 0
            for _, c in ipairs(spots2) do
              if n >= OBJ_PER_QUEST_EACH or k >= PER_THING then break end
              n, k = n + 1, k + 1
              out[#out + 1] = { kind = "obj", obj = e.kind, x = c[1], y = c[2], id = q.id, title = q.title, level = q.level,
                                what = e.label, objective = o, one = true, count = c.n }
            end
          end
        end
      elseif type(spots) == "table" then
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
  local out, seen, head = {}, {}, {}
  for _, d in ipairs(list) do
    local key = d.kind .. ":" .. (d.id or 0) .. (d.one and (":" .. tostring(d.what)) or "")
    if not seen[key] then
      seen[key] = true
      local hk = d.kind .. ":" .. (d.id or 0)
      local again = d.one and head[hk]
      head[hk] = true
      if again then
        -- 0.55.2: another thing of a quest already listed: only its objective line
        local o = d.objective
        out[#out + 1] = { text = "  " .. ((o and o.text and o.text ~= "") and o.text or tostring(d.what or "")), r = 0.9, g = 0.9, b = 0.9 }
      elseif d.kind == "rare" then
        out[#out + 1] = { text = d.title or "Rare", r = 0.75, g = 0.75, b = 1 }
        for _, l in ipairs(RL.FRareLines and RL.FRareLines(d.npc) or {}) do out[#out + 1] = { text = "  " .. l, r = 1, g = 1, b = 1 } end
      else
      out[#out + 1] = { text = ("[%d] %s"):format(d.level or 0, d.title or ""), r = 1, g = 0.82, b = 0 }
      local hint = RL.QuestHint and RL.QuestHint(d.id)
      if d.kind == "avail" then
        out[#out + 1] = { text = "  " .. ((RL.ForeverStartText and RL.ForeverStartText(d.id)) or "Quest to pick up"), r = 1, g = 1, b = 1 }
      elseif d.kind == "turnin" then out[#out + 1] = { text = "  Turn in" .. (d.npc and (": " .. d.npc) or ""), r = 0.25, g = 1, b = 0.25 }
      else
        if d.one then
          -- 0.55.2: a pin of one thing: that thing and its own objective line only
          local verb = (d.obj == "loot" and "Loot from mobs: ") or (d.obj == "object" and "Click: ") or "Kill: "
          local o = d.objective
          out[#out + 1] = { text = "  " .. ((o and o.text and o.text ~= "") and o.text or (verb .. (d.what or ""))), r = 0.9, g = 0.9, b = 0.9 }
          if o and d.what and d.obj ~= "slay" then out[#out + 1] = { text = "  " .. verb .. d.what, r = 0.6, g = 0.6, b = 0.6 } end
        else
        local verb = (d.obj == "loot" and "Loot from: ") or (d.obj == "object" and "Use: ") or "Kill: "
        if d.what then out[#out + 1] = { text = "  " .. verb .. d.what, r = 1, g = 1, b = 1 } end
        for _, o in ipairs(d.objectives or {}) do
          if o.text and o.text ~= "" then
            out[#out + 1] = { text = "  " .. o.text, r = o.finished and 0.5 or 0.9, g = o.finished and 0.8 or 0.9, b = o.finished and 0.5 or 0.9 }
          end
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
  -- 0.55.3: for the pins of one thing: a round icon and the minimap buttons' gold ring around it
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0); p.icon:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
  if p.CreateMaskTexture then
    local ok, m = pcall(p.CreateMaskTexture, p)
    if ok and m then
      m:SetAllPoints(p.icon); m:SetTexture(PIN_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      if p.icon.AddMaskTexture then p.icon:AddMaskTexture(m) end
    end
  end
  p.ring = p:CreateTexture(nil, "OVERLAY")
  p.ring:SetTexture(PIN_RING)
  p.icon:Hide(); p.ring:Hide()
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
  if on then same = RL.SameKey(keyVals, map, RL.LogVersion and RL.LogVersion() or 0, scaleKey, RL.LowQuestMode(), RL.MapPinsEach())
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
    p.icon:Hide(); p.ring:Hide()
    if d.kind == "rare" then
      p:SetSize(size * 0.8, size * 0.8)
      p.tex:SetTexture(RL.RARE_ICON)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.95) end
    elseif d.kind == "obj" then
      p:SetSize(size * 0.75, size * 0.75)
      if d.one then
        local s = size * 0.8
        p:SetSize(s, s)
        p.tex:SetTexture(nil)
        p.icon:SetTexture(PIN_ICON[d.obj or "slay"] or PIN_ICON.slay); p.icon:Show()
        -- the ring art is 52 wide for a 20 wide icon, the icon's corner 6 in from the ring's
        local k = s / 20
        p.ring:ClearAllPoints(); p.ring:SetSize(52 * k, 52 * k); p.ring:SetPoint("TOPLEFT", p, "TOPLEFT", -6 * k, 6 * k); p.ring:Show()
      else
        p.tex:SetTexture(RL.IconPath and RL.IconPath(d.obj or "slay") or nil)
        if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.9) end
      end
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
