-- Quest icons on the world map (0.43), the idea of Questie's map icons, drawn by RouteLite with the game's own icons:
--   yellow !  a quest giver you can take a quest from now (the quests "Quests here" lists, too hard ones left out)
--   ?         where to turn in a quest of your log that is complete
--   pins      where the objectives of a quest of your log can be done: 0.55.4 (an idea of pfQuest's) a big pin in the
--             middle of each thing's biggest camp, a small dot in the quest's colour at every other spawn
-- Hover: the quest's name and level, and the other quests' pins fade. Click: the arrow goes there. Settings > Quest list > Quest icons on the world map.
-- Turned off by itself while Questie runs, so its icons are not drawn twice.
local _, RL = ...

local ICON_AVAIL = "Interface\\GossipFrame\\AvailableQuestIcon"
local ICON_TURNIN = "Interface\\GossipFrame\\ActiveQuestIcon"
local MAX_PINS, OBJ_PER_QUEST = 400, 8
local AREA_R = 6        -- map percent: spawn points closer than this to an area's first point are that area
-- 0.55.4 (Jacob: like pfQuest): a small dot at every spawn of a thing, a big pin in the middle of its biggest camp
local DOTS_PER_THING, DOT_GAP, CAMP_R = 40, 1, 5
-- one colour per quest of the log, so two quests' dots are told apart at a glance
local QUEST_COLORS = { { 1, 0.82, 0.2 }, { 0.35, 0.75, 1 }, { 1, 0.42, 0.35 }, { 0.45, 0.95, 0.45 },
                       { 0.85, 0.5, 1 }, { 1, 0.6, 0.2 }, { 0.3, 0.95, 0.9 }, { 1, 0.5, 0.8 } }
function RL.QuestMapColor(i) return QUEST_COLORS[((i or 1) - 1) % #QUEST_COLORS + 1] end

-- 0.55.4: Settings > World map "Pin size"
local PIN_SCALES = { small = 0.8, normal = 1, large = 1.25 }
local PIN_ORDER = { "small", "normal", "large" }
function RL.MapPinScaleName() local v = RouteLiteDB and RouteLiteDB.mapPinScale; return PIN_SCALES[v or ""] and v or "normal" end
function RL.MapPinScale() return PIN_SCALES[RL.MapPinScaleName()] end
function RL.MapPinScaleCycle()
  if not RouteLiteDB then return end
  local cur, nxt = RL.MapPinScaleName(), PIN_ORDER[1]
  for i, m in ipairs(PIN_ORDER) do if m == cur then nxt = PIN_ORDER[i % #PIN_ORDER + 1] end end
  RouteLiteDB.mapPinScale = (nxt ~= "normal") and nxt or nil
  if RL.QuestMapRefresh then RL.QuestMapRefresh(true) end
end

-- the spawn with the most others close to it: the middle of the biggest camp (an idea of pfQuest's)
function RL.SpotCamp(pts, r)
  r = r or CAMP_R
  local best, bn = 1, -1
  for i, p in ipairs(pts) do
    local n = 0
    for _, q in ipairs(pts) do
      if math.abs(q[1] - p[1]) < r and math.abs(q[2] - p[2]) < r then n = n + 1 end
    end
    if n > bn then best, bn = i, n end
  end
  return best, bn
end
-- every spawn but near-copies (closer than DOT_GAP to one kept), nearest the camp first, at most DOTS_PER_THING
function RL.SpotDots(pts, camp)
  local c = pts[camp]
  if not c then return {} end
  local order = {}
  for i, p in ipairs(pts) do if i ~= camp then order[#order + 1] = p end end
  table.sort(order, function(a, b)
    return (a[1] - c[1]) ^ 2 + (a[2] - c[2]) ^ 2 < (b[1] - c[1]) ^ 2 + (b[2] - c[2]) ^ 2
  end)
  local kept, out = { c }, {}
  for _, p in ipairs(order) do
    if #out >= DOTS_PER_THING then break end
    local near = false
    for _, k in ipairs(kept) do
      if math.abs(k[1] - p[1]) < DOT_GAP and math.abs(k[2] - p[2]) < DOT_GAP then near = true; break end
    end
    if not near then kept[#kept + 1] = p; out[#out + 1] = p end
  end
  return out
end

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
-- 0.55.3: WoW-like (Jacob): the game's own art only, so nothing new for the game to load.
-- 0.55.6 (Jacob: better pins): WoW's own cursor art, the sword you attack with and the cog you use things with, and
-- the vendor's bag for loot, on a dark disc ringed in the quest's colour (the colour of its dots)
local PIN_ICON = { slay = "Interface\\Cursor\\Attack", object = "Interface\\Cursor\\Interact",
                   loot = "Interface\\GossipFrame\\VendorGossipIcon" }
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
  for qi, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    if q.complete then
      local t = RL.QuestTurnIn and RL.QuestTurnIn(q.id, map)
      local p = t and t.pts and t.pts[1]
      if p then out[#out + 1] = { kind = "turnin", x = p[1], y = p[2], id = q.id, title = q.title, level = q.level, npc = t.npc } end
    else
      local spots = RL.QuestSpots and RL.QuestSpots(q.id, map)
      local each = RL.MapPinsEach() and RL.QuestSpotsEach and RL.QuestSpotsEach(q.id, map) or nil
      if each and #each > 0 then
        -- 0.55.2: pins per thing (Jacob: like Questie); an objective already done has none, the tooltip shows its own line.
        -- 0.55.4 (like pfQuest): one big pin in the middle of the thing's biggest camp, a small dot in the quest's
        -- colour at every other spawn
        local color = RL.QuestMapColor(qi)
        for _, e in ipairs(each) do
          local o = RL.QuestMapObjectiveFor(q.objectives, e.label)
          local pts = e.pts or {}
          if not (o and o.finished) and #pts > 0 then
            local camp, near = RL.SpotCamp(pts)
            local base = { kind = "obj", obj = e.kind, id = q.id, title = q.title, level = q.level, what = e.label,
                           objective = o, one = true, color = color }
            local big = {}
            for k, v in pairs(base) do big[k] = v end
            big.x, big.y, big.count = pts[camp][1], pts[camp][2], near
            out[#out + 1] = big
            for _, p in ipairs(RL.SpotDots(pts, camp)) do
              local d = {}
              for k, v in pairs(base) do d[k] = v end
              d.x, d.y, d.dot = p[1], p[2], true
              out[#out + 1] = d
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
local lastSig, lastScale, shownCount, shownMap = nil, nil, 0, nil
local trace = 0          -- 0.55.4: /rlite pins: until this time, say in chat each time the pins are drawn again

local function Canvas()
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return nil, nil end
  return wm, (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
end

local function Trace(msg)
  if trace > 0 and GetTime and GetTime() <= trace and RL.Print then RL.Print("Map pins: " .. msg) end
end

-- 0.55.4 (like pfQuest): hovering a pin of a quest fades the other quests' pins
local function Focus(id)
  for _, o in ipairs(pins) do
    if o:IsShown() and o.data then
      local other = id and o.data.kind == "obj" and o.data.id ~= id
      o:SetAlpha(other and 0.3 or 1)
    end
  end
end

local function Pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, layer)
  p.tex = p:CreateTexture(nil, "OVERLAY")
  p.tex:SetAllPoints(p)
  -- 0.55.6: the cursor art of a big pin, over its dark disc (no round mask: the art has its own shape)
  p.icon = p:CreateTexture(nil, "OVERLAY", nil, 2)
  p.ring = p:CreateTexture(nil, "OVERLAY")
  p.ring:SetTexture(PIN_RING)
  -- 0.55.6: the quest's colour around the big pin
  p.rim = p:CreateTexture(nil, "BACKGROUND")
  -- 0.55.4: a spawn dot: the round mask art is a white disc, dark under, the quest's colour over
  p.dot = p:CreateTexture(nil, "OVERLAY", nil, 1)
  p.dot:SetTexture(PIN_MASK)
  p.icon:Hide(); p.ring:Hide(); p.dot:Hide()
  p:SetScript("OnEnter", function(self)
    if not (self.data and GameTooltip) then return end
    if self.data.kind == "obj" then Focus(self.data.id) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local lines = RL.QuestMapTipLines(RL.QuestMapPinsAt(self))
    for i, l in ipairs(lines) do
      if i == 1 then GameTooltip:SetText(l.text, l.r, l.g, l.b) else GameTooltip:AddLine(l.text, l.r, l.g, l.b, l.wrap) end
    end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() Focus(nil); if GameTooltip then GameTooltip:Hide() end end)
  p:SetScript("OnClick", function(self)
    local d = self.data
    if d and RL.GoToPoint then RL.GoToPoint(self.map, d.x, d.y, d.title) end
  end)
  pins[i] = p
  return p
end

-- a pin's size and look for one size on screen (size = 18 on screen in map units)
local function Look(p, d, size)
  size = size * RL.MapPinScale()
  p.icon:Hide(); p.ring:Hide(); p.dot:Hide()
  if p.rim then p.rim:Hide() end
  if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 1) end
  if d.kind == "rare" then
    p:SetSize(size * 0.8, size * 0.8)
    p.tex:SetTexture(RL.RARE_ICON)
    if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.95) end
  elseif d.kind == "obj" then
    p:SetSize(size * 0.75, size * 0.75)
    if d.dot then
      local s = size * 0.5
      p:SetSize(s, s)
      p.tex:SetTexture(PIN_MASK)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(0, 0, 0, 0.85) end
      local c = d.color or QUEST_COLORS[1]
      p.dot:ClearAllPoints(); p.dot:SetPoint("CENTER", p, "CENTER", 0, 0); p.dot:SetSize(s * 0.7, s * 0.7)
      if p.dot.SetVertexColor then p.dot:SetVertexColor(c[1], c[2], c[3], 1) end
      p.dot:Show()
    elseif d.one then
      -- 0.55.6: a dark disc, the quest's colour around it, the cursor art inside
      local s = size * 0.9
      local c = d.color or QUEST_COLORS[1]
      p:SetSize(s, s)
      p.tex:SetTexture(PIN_MASK)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(0.08, 0.07, 0.06, 0.92) end
      if p.rim then
        p.rim:SetTexture(PIN_MASK); p.rim:ClearAllPoints(); p.rim:SetPoint("CENTER", p, "CENTER", 0, 0)
        p.rim:SetSize(s * 1.28, s * 1.28)
        if p.rim.SetVertexColor then p.rim:SetVertexColor(c[1], c[2], c[3], 1) end
        p.rim:Show()
      end
      p.icon:SetTexture(PIN_ICON[d.obj or "slay"] or PIN_ICON.slay)
      p.icon:ClearAllPoints(); p.icon:SetPoint("CENTER", p, "CENTER", 0, 0); p.icon:SetSize(s * 0.72, s * 0.72)
      p.icon:Show()
    else
      p.tex:SetTexture(RL.IconPath and RL.IconPath(d.obj or "slay") or nil)
      if p.tex.SetVertexColor then p.tex:SetVertexColor(1, 1, 1, 0.9) end
    end
  else
    p:SetSize(size, size)
    p.tex:SetTexture(d.kind == "avail" and ICON_AVAIL or ICON_TURNIN)
  end
end

RL.QuestPinLook = Look   -- 0.55.6: the minimap pins look the same

-- what is drawn, in a few words, to tell a real change from the same pins again
local function Signature(list)
  local o = {}
  for i, d in ipairs(list) do
    o[i] = (d.kind or "") .. (d.dot and "." or "") .. (d.id or 0) .. "@" .. math.floor((d.x or 0) * 10) .. "," .. math.floor((d.y or 0) * 10)
           .. (d.objective and d.objective.text or "")
  end
  return table.concat(o, ";")
end

-- the drawing order: dots at the bottom, then rares, big pins, ! and ? on top. Over MAX_PINS: the farthest dots go.
local function Order(list)
  local rank = function(d) return (d.dot and 0) or (d.kind == "rare" and 1) or (d.kind == "obj" and 2) or 3 end
  local nodot = 0
  for _, d in ipairs(list) do if not d.dot then nodot = nodot + 1 end end
  local room = MAX_PINS - nodot
  local out, dots = {}, 0
  for _, d in ipairs(list) do
    if d.dot then dots = dots + 1 end
    if not d.dot or dots <= room then out[#out + 1] = d end
  end
  for i, d in ipairs(out) do d._i = i end
  table.sort(out, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    return a._i < b._i
  end)
  return out
end

function RL.QuestMapRefresh(force)
  local wm, canvas = Canvas()
  if not (wm and canvas) then return end
  if not layer then
    layer = CreateFrame("Frame", "RouteLiteQuestMapLayer", canvas)
    layer:SetAllPoints(canvas)
  end
  RL.MapLayerPlace(layer, wm, canvas, 4)
  local map = wm.GetMapID and wm:GetMapID()
  local on = RL.QuestMapActive() and wm.IsShown and wm:IsShown() and map ~= nil
  local scaleKey = (canvas.GetEffectiveScale and math.floor((canvas:GetEffectiveScale() or 1) * 100)) or 0
  local same
  if on then same = RL.SameKey(keyVals, map, RL.LogVersion and RL.LogVersion() or 0, RL.LowQuestMode(), RL.MapPinsEach(), RL.MapPinScale())
  else same = RL.SameKey(keyVals, false) end
  local size = on and RL.MapPinSize(canvas, 18)
  if same and not force then
    -- 0.55.4: zooming only resizes the pins, they are not taken off and drawn again
    if on and shownKey and scaleKey ~= lastScale then
      lastScale = scaleKey
      for _, p in ipairs(pins) do if p:IsShown() and p.data then Look(p, p.data, size) end end
    end
    return
  end
  if not on then
    shownKey, lastSig, shownCount, shownMap = nil, nil, 0, nil
    for _, p in ipairs(pins) do p:Hide() end
    layer:Hide()
    return
  end
  local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
  if w <= 0 or h <= 0 then keyVals.n = nil; return end   -- 0.43.9: not laid out yet: try again on the next check
  local list = Order(RL.QuestMapPins(map))
  local sig = map .. "|" .. Signature(list)
  -- 0.55.4: the game says the quest log changed every few seconds, often for nothing: the same pins stay as they are
  if sig == lastSig and shownKey and not force then
    if scaleKey ~= lastScale then
      lastScale = scaleKey
      for _, p in ipairs(pins) do if p:IsShown() and p.data then Look(p, p.data, size) end end
    end
    return
  end
  Trace(("%d drawn (was %d)%s"):format(#list, shownCount, force and ", asked" or ""))
  shownKey, lastSig, lastScale, shownCount, shownMap = true, sig, scaleKey, #list, map
  layer:Show()
  for i, d in ipairs(list) do
    local p = Pin(i)
    p.data, p.map = d, map
    p:ClearAllPoints()
    Look(p, d, size)
    p.cx, p.cy = d.x / 100 * w, d.y / 100 * h
    p:SetPoint("CENTER", layer, "TOPLEFT", p.cx, -p.cy)
    if p.SetFrameLevel and layer.GetFrameLevel then
      p:SetFrameLevel((layer:GetFrameLevel() or 1) + ((d.dot and 1) or (d.kind == "obj" and 2) or 3))
    end
    p:SetAlpha(1)
    p:Show()
  end
  for i = #list + 1, #pins do pins[i]:Hide() end
end

-- /rlite pins: how many pins the open map shows, and for a minute a chat line each time they are drawn again
function RL.QuestMapPinsCommand()
  local wm = Canvas()
  local n = { obj = 0, dot = 0, avail = 0, turnin = 0, rare = 0 }
  for _, p in ipairs(pins) do
    if p:IsShown() and p.data then
      local k = p.data.dot and "dot" or p.data.kind
      n[k] = (n[k] or 0) + 1
    end
  end
  local say = RL.Print or print
  if not RL.QuestMapOn() then say("Map pins: off (Settings > World map > Quest icons on the world map)."); return end
  if RL.QuestieRunning() then say("Map pins: off while Questie runs."); return end
  if not (wm and wm.IsShown and wm:IsShown()) then
    say("Map pins: open the world map, then type /rlite pins again."); return
  end
  say(("Map pins on map %s: %d big, %d spawn dots, %d to pick up, %d to turn in, %d rares."):format(
    tostring(shownMap or "?"), n.obj, n.dot, n.avail, n.turnin, n.rare))
  trace = (GetTime and GetTime() or 0) + 60
  say("For one minute, a line here each time they are drawn again.")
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
