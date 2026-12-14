-- Mob grinding map (0.43): where mobs give the most XP for your level. Built from what RouteLite already has: every
-- hostile mob's spawn points (Data/Npcs.lua) and level range (Data/Kills.lua, Data/Mobs.lua). For your level it keeps
-- the mobs that give XP (your level -2 to +3 by default, no elites unless asked), and adds up their XP per kill in a
-- 20 x 20 grid on each map. It measures how many mobs stand there, not how fast they come back or who else is around.
--   Settings > Guide: Mob grinding map (on / off), elites, mob levels, opacity.
--   On the world map: coloured squares (green some, yellow good, orange best); hover one for its mob, click it for the arrow.
--   /rlite grind: the best spots near you.
local _, RL = ...

-- 0.43.5: "did any of these values change since last time?" without building a string key every check.
-- t keeps the last values; returns true when they are the same as before (and remembers the new ones otherwise).
function RL.SameKey(t, ...)
  local n = select("#", ...)
  local same = t.n == n
  for i = 1, n do
    local v = select(i, ...)
    if t[i] ~= v then same = false; t[i] = v end
  end
  t.n = n
  return same
end

-- 0.55.5: our map layers sit with the map's own points of interest, not just above the map image: the game draws some
-- of its art (explored areas, highlights) on frames above canvas + 10, and our dots and squares faded under it (Jacob)
function RL.MapLayerLevel(wm, canvas, extra)
  local base = (canvas and canvas.GetFrameLevel and canvas:GetFrameLevel()) or 1
  local lv = base + 10
  local mgr = wm and ((wm.GetPinFrameLevelsManager and wm:GetPinFrameLevelsManager()) or wm.pinFrameLevelsManager)
  if mgr and mgr.GetValidFrameLevel then
    local ok, v = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_AREA_POI")
    if ok and type(v) == "number" and v > lv then lv = v end
  end
  return lv + (extra or 0)
end
-- set a layer's level, and its children's by the same step (they keep their order)
function RL.MapLayerPlace(layer, wm, canvas, extra)
  if not (layer and layer.SetFrameLevel and layer.GetFrameLevel) then return end
  local want, have = RL.MapLayerLevel(wm, canvas, extra), layer:GetFrameLevel() or 0
  if want == have then return end
  layer:SetFrameLevel(want)
  if layer.GetChildren then
    for _, c in ipairs({ layer:GetChildren() }) do
      if c.SetFrameLevel and c.GetFrameLevel then c:SetFrameLevel(math.max(want + 1, (c:GetFrameLevel() or 0) - have + want)) end
    end
  end
end

-- ===== One shared world map watcher (0.43.5) =====
-- The grind squares, the quest icons and the zone box follow the world map while it is open (zoom, another zone).
-- Before 0.43.5 each had its own frame checking every frame of the game, map open or not. Now one watcher runs
-- their checks, only while the map is shown: when it closes, each gets one last call (to hide), and the watcher
-- sleeps until the map opens again (an OnShow hook). Without the hook it keeps a single cheap check per frame.
do
  local entries, wasShown, hookedFrame, asleep = {}, false, nil, false
  local watcher = CreateFrame("Frame")
  local function Map() local wm = rawget(_G, "WorldMapFrame"); if type(wm) == "table" and wm.IsShown then return wm end end
  local function Tick(_, elapsed)
    local wm = Map()
    if wm and wm:IsShown() then
      wasShown = true
      for _, e in ipairs(entries) do
        e.t = e.t + (elapsed or 0)
        if e.t >= e.every then e.t = 0; pcall(e.fn) end
      end
      return
    end
    if wasShown then wasShown = false; for _, e in ipairs(entries) do e.t = 0; pcall(e.fn) end end
    if hookedFrame and hookedFrame == wm then asleep = true; watcher:SetScript("OnUpdate", nil) end   -- asleep until OnShow
  end
  local function Wake() asleep = false; watcher:SetScript("OnUpdate", Tick) end
  local function TryHook()
    local wm = Map()
    if wm and wm ~= hookedFrame and wm.HookScript then
      if pcall(wm.HookScript, wm, "OnShow", Wake) then hookedFrame = wm end
    end
  end
  Wake()
  TryHook()
  local hev = CreateFrame("Frame")
  hev:RegisterEvent("PLAYER_LOGIN"); hev:RegisterEvent("ADDON_LOADED")
  hev:SetScript("OnEvent", function() TryHook(); Wake() end)
  -- fn is called every `every` seconds while the map is open, and once when it closes
  function RL.MapWatchAdd(fn, every) entries[#entries + 1] = { fn = fn, every = every or 0.25, t = 0 } end
  RL.MapWatchTick = Tick
  function RL.MapWatchAsleep() return asleep end
end

local GRID = 20                         -- cells per side: 5% of the map each
local RANGES = { { -2, 3 }, { -4, 2 }, { 0, 4 } }
local ALPHAS = { 0.35, 0.55, 0.75 }

local function DB() return RouteLiteDB or {} end
function RL.GrindOn() return DB().grindMap == true end
function RL.GrindToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.grindMap = not RL.GrindOn()
  if RL.GrindMapRefresh then RL.GrindMapRefresh(true) end
end
function RL.GrindElites() return DB().grindElites == true end
function RL.GrindElitesToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.grindElites = not RL.GrindElites()
  RL.GrindReset()
end
function RL.GrindRange()
  local r = RANGES[DB().grindRange or 1] or RANGES[1]
  return r[1], r[2]
end
function RL.GrindRangeLabel()
  local lo, hi = RL.GrindRange()
  local function s(n) return (n > 0 and "+" or "") .. n end
  return s(lo) .. " to " .. s(hi)
end
function RL.GrindRangeCycle()
  if not RouteLiteDB then return end
  RouteLiteDB.grindRange = ((RouteLiteDB.grindRange or 1) % #RANGES) + 1
  RL.GrindReset()
end
function RL.GrindAlpha() return ALPHAS[DB().grindAlpha or 2] or ALPHAS[2] end
function RL.GrindAlphaLabel() return ("%d%%"):format(math.floor(RL.GrindAlpha() * 100 + 0.5)) end
function RL.GrindAlphaCycle()
  if not RouteLiteDB then return end
  RouteLiteDB.grindAlpha = ((RouteLiteDB.grindAlpha or 2) % #ALPHAS) + 1
  if RL.GrindMapRefresh then RL.GrindMapRefresh(true) end
end

-- ===== Mobs by map (built once) =====
local byMap                              -- [map] = { { id, pts }, ... }
local function Index()
  if byMap then return byMap end
  byMap = {}
  local lib = RL.Lib and RL.Lib()
  local lv = RL.DATA and RL.DATA.MOBLVL
  if not (lib and lib.Npc and lib.Npc.spawns and lv and RL.AREA_TO_MAP) then byMap = nil; return {} end
  for id, m in pairs(lv) do
    if type(m) == "table" and m[3] ~= 0 then
      local ok, spawns = pcall(lib.Npc.spawns, id)
      if ok and type(spawns) == "table" then
        for area, pts in pairs(spawns) do
          local map = RL.AREA_TO_MAP[area]
          if map and type(pts) == "table" and #pts > 0 then
            local l = byMap[map]
            if not l then l = {}; byMap[map] = l end
            l[#l + 1] = { id = id, pts = pts }
          end
        end
      end
    end
  end
  return byMap
end

local cache = {}
function RL.GrindReset() cache = {}; if RL.GrindMapRefresh then RL.GrindMapRefresh(true) end end

local function MobName(id)
  local lib = RL.Lib and RL.Lib()
  if lib and lib.Npc and lib.Npc.name then
    local ok, n = pcall(lib.Npc.name, id)
    if ok and type(n) == "string" then return n end
  end
  return "mob " .. id
end
RL.GrindMobName = MobName

-- The grid of one map for a level: { cells = { [key] = cell }, max, list = { cells, best first } }
--   cell = { cx, cy, xp (sum of XP per kill of the mobs there), n (mobs), mob (most common), lo, hi, each (its XP) }
-- 0.47: focus = { key, value = function(mobId, level, elite, lo, hi) -> value per kill, lo, hi } ranks the cells by
-- another value than XP (gold per kill, the chance of an item); nil = XP as before
function RL.GrindCells(map, level, focus)
  level = level or UnitLevel("player")
  local lo, hi = RL.GrindRange()
  if focus then lo, hi = focus.lo or lo, focus.hi or hi end
  local elites = RL.GrindElites()
  local key = map .. ":" .. level .. ":" .. lo .. ":" .. hi .. ":" .. (elites and 1 or 0) .. ":" .. (focus and focus.key or "xp")
  if cache[key] then return cache[key] end
  local lv = RL.DATA and RL.DATA.MOBLVL or {}
  local cells, list, max = {}, {}, 0
  for _, mob in ipairs(Index()[map] or {}) do
    local m = lv[mob.id]
    local mlo, mhi = m[1] or 1, m[2] or m[1] or 1
    local elite = m[3] == 1
    if mhi >= level + lo and mlo <= level + hi and (elites or not elite) then
      local each
      if focus then each = focus.value(mob.id, level, elite, mlo, mhi) or 0
      else each = RL.MobXP(math.floor((mlo + mhi) / 2), level, elite) end
      if each > 0 then
        for _, p in ipairs(mob.pts) do
          local x, y = tonumber(p[1]), tonumber(p[2])
          if x and y and x >= 0 and y >= 0 then
            local cx, cy = math.min(GRID - 1, math.floor(x / (100 / GRID))), math.min(GRID - 1, math.floor(y / (100 / GRID)))
            local k = cy * GRID + cx
            local c = cells[k]
            if not c then c = { cx = cx, cy = cy, xp = 0, n = 0, per = {} }; cells[k] = c; list[#list + 1] = c end
            c.xp, c.n = c.xp + each, c.n + 1
            c.per[mob.id] = (c.per[mob.id] or 0) + 1
            if c.xp > max then max = c.xp end
          end
        end
      end
    end
  end
  for _, c in ipairs(list) do
    local best, bn = nil, 0
    for id, n in pairs(c.per) do if n > bn or (n == bn and best and id < best) then best, bn = id, n end end
    local m = lv[best] or {}
    c.mob, c.lo, c.hi, c.elite = best, m[1], m[2], m[3] == 1
    if focus then c.each = focus.value(best, level, c.elite, m[1] or 1, m[2] or m[1] or 1) or 0
    else c.each = RL.MobXP(math.floor(((m[1] or 1) + (m[2] or m[1] or 1)) / 2), level, c.elite) end
    c.x, c.y = (c.cx + 0.5) * (100 / GRID), (c.cy + 0.5) * (100 / GRID)
    c.tier = (c.xp >= max * 0.66) and 3 or ((c.xp >= max * 0.33) and 2 or 1)
    c.per = nil
  end
  table.sort(list, function(a, b) if a.xp ~= b.xp then return a.xp > b.xp end return a.cx * GRID + a.cy < b.cx * GRID + b.cy end)
  -- a cell worth less than a tenth of the best is not shown (one stray spawn)
  local shown = {}
  for _, c in ipairs(list) do if c.xp >= max * 0.1 then shown[#shown + 1] = c end end
  local r = { cells = cells, list = shown, max = max, grid = GRID, focus = focus }
  cache[key] = r
  return r
end

-- The best spots: cells that are not next to a better one already picked. { { map, x, y, xp, n, mob, lo, hi, each } }
function RL.GrindSpots(map, level, n, focus)
  local g = RL.GrindCells(map, level, focus)
  local out = {}
  for _, c in ipairs(g.list) do
    local near = false
    for _, o in ipairs(out) do if math.abs(o.cx - c.cx) <= 1 and math.abs(o.cy - c.cy) <= 1 then near = true; break end end
    if not near then
      out[#out + 1] = { map = map, cx = c.cx, cy = c.cy, x = c.x, y = c.y, xp = c.xp, n = c.n, mob = c.mob, lo = c.lo, hi = c.hi, each = c.each, elite = c.elite }
      if #out >= (n or 5) then break end
    end
  end
  return out
end

local function Dist(map, x, y)
  if not RL.PlayerPos then return nil end
  local px, py = RL.PlayerPos(map)
  if not (px and py) then return nil end
  local w, h = 1000, 667
  if RL.MapSize then w, h = RL.MapSize(map) end
  return (((x / 100 - px) * w) ^ 2 + ((y / 100 - py) * h) ^ 2) ^ 0.5
end

-- Spots near you: the zone you stand in, then the zones suggested for your level
function RL.GrindNear(n, focus)
  local level = UnitLevel("player")
  local here = C_Map.GetBestMapForUnit("player")
  local maps, seen = {}, {}
  local function add(m) if m and not seen[m] then seen[m] = true; maps[#maps + 1] = m end end
  add(here)
  for _, z in ipairs((RL.RecommendedZones and RL.RecommendedZones(level, 3)) or {}) do add(z.map) end
  local all = {}
  for _, m in ipairs(maps) do
    for _, s in ipairs(RL.GrindSpots(m, level, 3, focus)) do
      s.dist = (m == here) and Dist(m, s.x, s.y) or nil
      all[#all + 1] = s
    end
  end
  table.sort(all, function(a, b)
    if (a.map == here) ~= (b.map == here) then return a.map == here end
    return a.xp > b.xp
  end)
  local out = {}
  for i = 1, math.min(n or 6, #all) do out[i] = all[i] end
  return out
end

function RL.GrindSpotText(s)
  local lv = (s.lo and s.hi and s.lo ~= s.hi) and (s.lo .. "-" .. s.hi) or tostring(s.lo or "?")
  return ("%s %s%s"):format(MobName(s.mob), lv, s.elite and " elite" or "")
end

local function GrindLines()
  local level = UnitLevel("player")
  local lo, hi = RL.GrindRange()
  local lines = { { text = ("|cff9d9d9dLevel %d: mobs %d-%d%s. Click a spot: arrow there.|r"):format(level, level + lo, level + hi,
    RL.GrindElites() and ", elites too" or ", no elites") } }
  local list = RL.GrindNear(8)
  if #list == 0 then lines[#lines + 1] = { text = "|cff9d9d9dNo mob of your level is known around here.|r" } end
  local lastMap
  for _, s in ipairs(list) do
    if s.map ~= lastMap then
      lastMap = s.map
      lines[#lines + 1] = { text = "|cffffd100" .. ((RL.MapName and RL.MapName(s.map)) or ("map " .. s.map)) .. "|r" }
    end
    local right = ("|cffc080ff~%s XP|r"):format(RL.XPShort(s.xp))
    if s.dist then right = right .. ("  |cff9d9d9d%s|r"):format(s.dist >= 1000 and ("%.1fk yd"):format(s.dist / 1000) or ("%d yd"):format(math.floor(s.dist))) end
    lines[#lines + 1] = {
      text = ("  %s |cff9d9d9d(%d, %d)|r"):format(RL.GrindSpotText(s), math.floor(s.x), math.floor(s.y)),
      right = right,
      tip = ("About %d mobs here, %s XP each. XP for one clear: about %s."):format(s.n, RL.XPShort(s.each), RL.XPShort(s.xp)),
      onClick = function() if RL.GoToPoint then RL.GoToPoint(s.map, s.x, s.y, "Grind: " .. MobName(s.mob)) end end,
    }
  end
  lines[#lines + 1] = { text = RL.GrindOn() and "|cff9d9d9dThe world map shows these as coloured squares.|r"
    or "|cff9d9d9dSettings > Guide > Mob grinding map: show them on the world map.|r" }
  return lines
end
RL.GrindLines = GrindLines

function RL.GrindCommand()
  if RL.WindowOpen then return RL.WindowOpen("grind", "Grind spots near you", GrindLines) end
end

-- ===== World map squares =====
local layer, squares, shownKey = nil, {}, nil
local keyVals = {}

local function Canvas()
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return nil, nil end
  local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
  return wm, canvas
end

local COLORS = { { 0.24, 0.70, 0.35 }, { 0.94, 0.78, 0.16 }, { 0.90, 0.31, 0.16 } }
local FOCUS_COLORS = { { 0.35, 0.55, 0.85 }, { 0.55, 0.45, 0.95 }, { 0.95, 0.40, 0.95 } }   -- farm target: blue to magenta

function RL.GrindMapRefresh(force)
  local wm, canvas = Canvas()
  if not (wm and canvas) then return end
  if not layer then
    layer = CreateFrame("Frame", "RouteLiteGrindLayer", canvas)
    layer:SetAllPoints(canvas)
  end
  RL.MapLayerPlace(layer, wm, canvas, 0)
  local map = wm.GetMapID and wm:GetMapID()
  local focus = RL.GrindFocus and RL.GrindFocus() or nil          -- 0.47: the farm planner's target lights its own spots
  local on = (RL.GrindOn() or focus ~= nil) and wm.IsShown and wm:IsShown() and map ~= nil
  local level = UnitLevel("player")
  local same
  if on then same = RL.SameKey(keyVals, map, level, RL.GrindAlpha(), RL.GrindRangeLabel(), RL.GrindElites(), focus and focus.key or "xp")
  else same = RL.SameKey(keyVals, false) end
  if same and not force then return end
  shownKey = on or nil
  for _, sq in ipairs(squares) do sq:Hide() end
  if not on then layer:Hide(); return end
  layer:Show()
  local g = RL.GrindCells(map, level, focus)
  local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
  if w <= 0 or h <= 0 then keyVals.n = nil; return end   -- 0.43.9: not laid out yet: try again on the next check
  local cw, ch = w / g.grid, h / g.grid
  local alpha = RL.GrindAlpha()
  for i, c in ipairs(g.list) do
    local sq = squares[i]
    if not sq then
      sq = CreateFrame("Button", nil, layer)
      sq.tex = sq:CreateTexture(nil, "OVERLAY")
      sq.tex:SetAllPoints(sq)
      sq:SetScript("OnEnter", function(self)
        local s = self.cell
        if not (s and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.focus and RL.GoldSpotTip then
          GameTooltip:SetText(self.focus.title or "Farm spot", 1, 0.82, 0)
          for _, l in ipairs(RL.GoldSpotTip(s, self.focus)) do GameTooltip:AddLine(l, 1, 1, 1, true) end
          GameTooltip:AddLine("Click: arrow here", 0.6, 0.6, 0.6)
          GameTooltip:Show()
          return
        end
        GameTooltip:SetText("Grind spot", 1, 0.82, 0)
        GameTooltip:AddLine(RL.GrindSpotText(s), 1, 1, 1)
        GameTooltip:AddLine(("About %d mobs here, %s XP per kill"):format(s.n, RL.XPShort(s.each)), 1, 1, 1)
        GameTooltip:AddLine(("About %s XP for one clear"):format(RL.XPShort(s.xp)), 0.75, 0.5, 1)
        GameTooltip:AddLine("Click: arrow here", 0.6, 0.6, 0.6)
        GameTooltip:Show()
      end)
      sq:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      sq:SetScript("OnClick", function(self)
        local s = self.cell
        if s and RL.GoToPoint then RL.GoToPoint(self.map, s.x, s.y, (self.focus and "Farm: " or "Grind: ") .. MobName(s.mob)) end
      end)
      squares[i] = sq
    end
    local col = (focus and FOCUS_COLORS or COLORS)[c.tier]
    sq.tex:SetColorTexture(col[1], col[2], col[3], alpha * (0.6 + 0.2 * c.tier))
    sq:ClearAllPoints()
    sq:SetSize(cw - 1, ch - 1)
    sq:SetPoint("TOPLEFT", layer, "TOPLEFT", c.cx * cw, -c.cy * ch)
    sq.cell, sq.map, sq.focus = c, map, focus
    sq:Show()
  end
end
function RL.GrindSquares() return squares end

-- the map can change while it is open (zoom out, another zone): checked 4 times a second while it is shown
do
  RL.MapWatchAdd(function() RL.GrindMapRefresh() end, 0.25)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LEVEL_UP")
  ev:SetScript("OnEvent", function() cache = {} end)
end
