-- Where to farm: type an item, get every mob that drops it, ranked by how many you'd get an hour, with their spawn
-- points as pins on the world map and the minimap, a waypoint on the nearest one, and a targeted farm with a goal
-- ("40 Mageweave Cloth") counted on the farm bar.
-- Data: Data/Loot.lua and Data/Mobs.lua (CMaNGOS Classic-DB) and Data/Spawns.lua (QuestieDB), all GPLv3, from RouteLite.
-- The page itself is in Menu.lua; the pins and the goal live here.
local _, GF = ...

local KPH = 50            -- kills an hour on a camp with plenty of mobs
local PER_SPAWN = 12      -- kills an hour one spawn point gives (about a 5 minute respawn)
local ELITE_SLOW = 3      -- an elite takes about three times as long
local MAX_MINI, MAX_MAP = 60, 120
local PIN_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"   -- the skull: a mob to kill

local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end
local function Readable(v) if GF.FarmReadable and not GF.FarmReadable(v) then return nil end; return v end

-- uiMapID -> zone name (open world; dungeons have no spawn points here)
local ZONE = {
  [1411] = "Durotar", [1412] = "Mulgore", [1413] = "The Barrens", [1438] = "Teldrassil", [1439] = "Darkshore",
  [1442] = "Stonetalon", [1440] = "Ashenvale", [1441] = "Thousand Needles", [1443] = "Desolace", [1445] = "Dustwallow",
  [1446] = "Tanaris", [1444] = "Feralas", [1447] = "Azshara", [1449] = "Un'Goro", [1448] = "Felwood", [1451] = "Silithus",
  [1452] = "Winterspring", [1420] = "Tirisfal", [1421] = "Silverpine", [1429] = "Elwynn", [1426] = "Dun Morogh",
  [1436] = "Westfall", [1432] = "Loch Modan", [1433] = "Redridge", [1431] = "Duskwood", [1437] = "Wetlands",
  [1424] = "Hillsbrad", [1417] = "Arathi", [1416] = "Alterac", [1434] = "Stranglethorn", [1435] = "Swamp of Sorrows",
  [1418] = "Badlands", [1425] = "Hinterlands", [1427] = "Searing Gorge", [1419] = "Blasted Lands",
  [1422] = "W. Plaguelands", [1428] = "Burning Steppes", [1430] = "Deadwind Pass", [1423] = "E. Plaguelands",
}
function GF.WhereZoneName(map) return ZONE[map] or ("map " .. tostring(map)) end

local function Opt()
  local db = GF.DB()
  if type(db.where) ~= "table" then db.where = {} end
  local w = db.where
  if w.mapPins == nil then w.mapPins = true end
  if w.miniPins == nil then w.miniPins = true end
  w.need = tonumber(w.need) or 20
  w.sort = w.sort or "hour"
  return w
end
GF.WhereOpt = Opt

-- ===== Data =====
local D = function() return GF.DATA or {} end
local lootCache = {}
local function List(s)
  local a, o = {}, {}
  for v in (s or ""):gmatch("[^,]+") do a[#a + 1] = tonumber(v) end
  for k = 1, #a - 1, 2 do o[#o + 1] = { id = a[k], p = a[k + 1] / 1000 } end
  return o
end
-- one mob's loot table: { coin, junk, items = { { id, p } }, skin = { { id, p } } } (p: how many per kill)
function GF.LootOf(id)
  id = tonumber(id)
  local raw = id and D().LOOT and D().LOOT[id]
  if type(raw) ~= "string" then return nil end
  if lootCache[id] then return lootCache[id] end
  local head, it, sk = raw:match("^([^|]*)|([^|]*)|(.*)$")
  local h = {}
  for v in (head or ""):gmatch("[^,]+") do h[#h + 1] = tonumber(v) or 0 end
  local c = { coin = h[1] or 0, junk = h[2] or 0, items = List(it), skin = List(sk) }
  lootCache[id] = c
  return c
end

function GF.LootItemName(id)
  local n = Readable((GetItemInfo(id)))
  if type(n) == "string" then return n end
  local d = D().LOOTITEM and D().LOOTITEM[id]
  return d and d[1] or ("item " .. tostring(id))
end
function GF.LootItemQuality(id)
  local _, _, q = GetItemInfo(id)
  q = tonumber(Readable(q))
  if q then return q end
  local d = D().LOOTITEM and D().LOOTITEM[id]
  return d and d[3] or 1
end
-- what one is worth: Auctionator (or vendor, by the Prices setting) once the game knows the item, else the vendor price
function GF.WhereItemValue(id)
  local ok, v, src = pcall(GF.FarmPrice, id)
  if ok and type(v) == "number" then return v, src end
  local d = D().LOOTITEM and D().LOOTITEM[id]
  return d and d[2] or 0, "vendor"
end

-- item -> { { mob, p, skin } }, built once on the first search
local byItem
local function Index()
  if byItem then return byItem end
  byItem = {}
  for mob in pairs(D().LOOT or {}) do
    local l = GF.LootOf(mob)
    if l then
      for _, e in ipairs(l.items) do
        local t = byItem[e.id] or {}; byItem[e.id] = t
        t[#t + 1] = { mob = mob, p = e.p }
      end
      for _, e in ipairs(l.skin) do
        local t = byItem[e.id] or {}; byItem[e.id] = t
        t[#t + 1] = { mob = mob, p = e.p, skin = true }
      end
    end
  end
  return byItem
end

-- the item a search means: an id, an item link, or a name (exact, then the start of a name, then any part; shortest wins)
local function Lower(s) return type(s) == "string" and s:lower() or "" end
function GF.WhereFind(q)
  if q == nil then return nil end
  local id = tonumber(q) or (type(q) == "string" and tonumber(q:match("item:(%d+)")))
  if id then return id end
  q = Lower(q):gsub("^%s+", ""):gsub("%s+$", "")
  if q == "" then return nil end
  local names, idx = D().LOOTITEM or {}, Index()
  local exact, prefix, part
  local function better(cur, item, d) return not cur or #names[cur][1] > #d[1] or (#names[cur][1] == #d[1] and item < cur) end
  for item, d in pairs(names) do
    if idx[item] then
      local n = Lower(d[1])
      if n == q then if not exact or item < exact then exact = item end
      elseif n:sub(1, #q) == q then if better(prefix, item, d) then prefix = item end
      elseif n:find(q, 1, true) then if better(part, item, d) then part = item end end
    end
  end
  return exact or prefix or part
end

function GF.WhereSpawns(mob, map)
  local s = D().SPAWN and D().SPAWN[mob]
  local raw = s and s[2] and s[2][map]
  local out = {}
  if type(raw) ~= "string" then return out end
  local a = {}
  for v in raw:gmatch("%d+") do a[#a + 1] = tonumber(v) / 100 end
  for k = 1, #a - 1, 2 do out[#out + 1] = { x = a[k], y = a[k + 1] } end
  return out
end
function GF.WhereMobName(mob)
  local s = D().SPAWN and D().SPAWN[mob]
  return s and s[1] or ("mob " .. tostring(mob))
end
function GF.WhereMobLevel(mob)
  local l = D().MOBLVL and D().MOBLVL[mob]
  if not l then return nil end
  return l[1], l[2], l[3] == 1
end

-- every place to farm one item: one row per mob and zone
--   { mob, name, map, zone, n (spawn points), lo, hi, elite, p (per kill), kph, per (an hour), value (copper an hour) }
-- and how many mobs drop it with no open-world spawn (dungeons, events)
function GF.WhereRows(item, sort)
  item = tonumber(item)
  local rows, hidden = {}, 0
  if not item then return rows, 0 end
  local price = GF.WhereItemValue(item)
  local seen = {}
  for _, e in ipairs(Index()[item] or {}) do
    local key = e.mob
    local p = e.p
    if seen[key] then seen[key].p = seen[key].p + p else
      local s = D().SPAWN and D().SPAWN[e.mob]
      local lo, hi, elite = GF.WhereMobLevel(e.mob)
      local any = false
      for map in pairs((s and s[2]) or {}) do
        local n = #GF.WhereSpawns(e.mob, map)
        if n > 0 then
          any = true
          local r = { mob = e.mob, name = s[1], map = map, zone = GF.WhereZoneName(map), n = n, lo = lo, hi = hi, elite = elite,
                      p = p, skin = e.skin }
          rows[#rows + 1] = r
          seen[key] = seen[key] or { p = p, rows = {} }
          table.insert(seen[key].rows, r)
        end
      end
      if not any then hidden = hidden + 1 end
    end
  end
  for _, s in pairs(seen) do for _, r in ipairs(s.rows) do r.p = s.p end end   -- a mob listed twice (loot and skinning)
  for _, r in ipairs(rows) do
    r.kph = math.min(KPH, r.n * PER_SPAWN) / (r.elite and ELITE_SLOW or 1)
    r.per = r.p * r.kph
    r.value = r.per * price
  end
  sort = sort or Opt().sort
  local here = C_Map and C_Map.GetBestMapForUnit and Readable(C_Map.GetBestMapForUnit("player"))
  table.sort(rows, function(a, b)
    if sort == "drop" and a.p ~= b.p then return a.p > b.p end
    if sort == "level" and (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
    if sort == "here" and (a.map == here) ~= (b.map == here) then return a.map == here end
    if a.per ~= b.per then return a.per > b.per end
    return a.mob < b.mob
  end)
  return rows, hidden
end

local SORTS = { "hour", "drop", "level", "here" }
GF.WHERE_SORT_LABEL = { hour = "Per hour", drop = "Drop chance", level = "Level", here = "My zone first" }
function GF.WhereSortCycle()
  local o, i = Opt(), 1
  for k, v in ipairs(SORTS) do if v == o.sort then i = k end end
  o.sort = SORTS[i % #SORTS + 1]
  return o.sort
end

function GF.WhereChance(p)
  if p >= 1 then return ("%.1f"):format(p) end
  local pct = p * 100
  if pct >= 10 then return ("%d%%"):format(math.floor(pct + 0.5)) end
  return ("%.1f%%"):format(pct)
end

-- ===== Target, waypoint, goal =====
-- db.where.target = { item, mob, map, need, at } while pins are up; need is set by a targeted farm
function GF.WhereTarget() local t = Opt().target; return type(t) == "table" and t or nil end

function GF.WhereShow(row)
  if not row then Opt().target = nil else
    local t = GF.WhereTarget()
    Opt().target = { item = row.item or (t and t.item), mob = row.mob, map = row.map, need = t and t.need, at = t and t.at }
  end
  GF.WherePinsRefresh(true)
end
function GF.WhereClear()
  Opt().target = nil
  GF.WherePinsRefresh(true)
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
end

local function PlayerXY(map)
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local here = Readable(C_Map.GetBestMapForUnit("player"))
  if here ~= map then return nil end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return nil end
  local x, y = pos:GetXY()
  return x * 100, y * 100
end

-- the spawn to go to: the nearest one when you are in that zone, else the one with the most others around it
function GF.WhereBestSpawn(mob, map)
  local pts = GF.WhereSpawns(mob, map)
  if #pts == 0 then return nil end
  local px, py = PlayerXY(map)
  local best, bestD
  for _, a in ipairs(pts) do
    local d
    if px then d = (a.x - px) ^ 2 + (a.y - py) ^ 2
    else
      d = 0
      for _, b in ipairs(pts) do d = d - (((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) < 36 and 1 or 0) end
    end
    if not bestD or d < bestD then best, bestD = a, d end
  end
  return best
end

function GF.WhereWaypoint(row)
  if not row then return nil end
  local s = GF.WhereBestSpawn(row.mob, row.map)
  if not s then return nil end
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
    local can = not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(row.map)
    if can then
      pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(row.map, s.x / 100, s.y / 100))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    end
  end
  if GF.Print then GF.Print(("Waypoint: %s, %s (%d, %d)."):format(GF.WhereMobName(row.mob), GF.WhereZoneName(row.map), math.floor(s.x), math.floor(s.y))) end
  return s
end

local function Count(id)
  if C_Item and C_Item.GetItemCount then local ok, n = pcall(C_Item.GetItemCount, id); if ok then return tonumber(Readable(n)) or 0 end end
  if GetItemCount then local ok, n = pcall(GetItemCount, id); if ok then return tonumber(Readable(n)) or 0 end end
  return 0
end
GF.WhereItemCount = Count

function GF.WhereNeedStep(d)
  local o = Opt()
  local steps = { 5, 10, 20, 40, 60, 100, 200 }
  local i = 3
  for k, v in ipairs(steps) do if v == o.need then i = k end end
  i = math.max(1, math.min(#steps, i + d))
  o.need = steps[i]
  return o.need
end

-- a targeted farm: pins, the waypoint, the goal on the bar, and the farm session running
function GF.WhereStart(row, need)
  if not row then return end
  need = tonumber(need) or Opt().need
  Opt().target = { item = row.item, mob = row.mob, map = row.map, need = need, at = Count(row.item), done = nil }
  GF.WhereWaypoint(row)
  if GF.FarmRunning and not GF.FarmRunning() and GF.FarmStart then GF.FarmStart() end
  local b = GF.FarmBar and GF.FarmBar()
  if b and not b:IsShown() and GF.FarmToggle then GF.FarmToggle() end
  GF.WherePinsRefresh(true)
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
  if GF.Print then GF.Print(("Targeted farm: %d %s at %s."):format(need, GF.LootItemName(row.item), GF.WhereZoneName(row.map))) end
end
function GF.WhereStop()
  local t = GF.WhereTarget()
  if t then t.need = nil end
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
end

-- have/need in your bags, for the bar; gold once the goal is reached (said once in chat, with a sound)
function GF.WhereGoal()
  local t = GF.WhereTarget()
  if not (t and t.need and t.item) then return nil end
  local have = Count(t.item)
  local done = have >= t.need
  if done and not t.done then
    t.done = true
    if GF.Print then GF.Print(("Goal reached: %d %s."):format(t.need, GF.LootItemName(t.item))) end
    if PlaySound then pcall(PlaySound, 888) end
  end
  return have, t.need, done
end
function GF.WhereBarCount()
  local have, need, done = GF.WhereGoal()
  if not have then return nil end
  return ("%s%d/%d|r"):format(done and "|cffffd100" or "|cffffffff", math.min(have, 99999), need)
end

-- ===== Pins =====
local function PinTip(self)
  if not (GameTooltip and self.row) then return end
  local t, r = GF.WhereTarget(), self.row
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(GF.WhereMobName(r.mob), 1, 0.82, 0)
  local lo, hi, elite = GF.WhereMobLevel(r.mob)
  if lo then GameTooltip:AddLine(("Level %s%s"):format(lo == hi and lo or (lo .. "-" .. hi), elite and " elite" or ""), 1, 1, 1) end
  if t and t.item then
    GameTooltip:AddLine(("%s: %s a kill"):format(GF.LootItemName(t.item), GF.WhereChance(r.p or 0)), 0.25, 1, 0.25)
  end
  GameTooltip:AddLine("Gold Farm: where to farm", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end
local function MakePin(parent, size)
  local p = CreateFrame("Button", nil, parent)
  p:SetSize(size, size)
  p.tex = p:CreateTexture(nil, "OVERLAY"); p.tex:SetAllPoints(p); p.tex:SetTexture(PIN_TEX)
  p:SetScript("OnEnter", PinTip)
  p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return p
end

-- where a map point goes on the minimap, from its middle in pixels (x right, y up), or nil past the edge; and how far out
-- (0 middle, 1 edge). Map points are 0-100; w, h the map's size in yards; yards what the minimap shows across.
-- square: a square minimap (Leatrix Plus, ElvUI and others say so through GetMinimapShape), clipped at its sides
function GF.WhereMiniPlace(px, py, x, y, w, h, yards, radius, facing, square)
  local dx = (x - px) / 100 * w
  local dy = (py - y) / 100 * h
  local k = (radius * 2) / yards
  local sx, sy = dx * k, dy * k
  if facing then
    local c, s = math.cos(facing), math.sin(facing)
    sx, sy = sx * c + sy * s, -sx * s + sy * c
  end
  local r = square and math.max(math.abs(sx), math.abs(sy)) / radius or (sx * sx + sy * sy) ^ 0.5 / radius
  if r > 1 then return nil end
  return sx, sy, r
end

local OUT_YARDS = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 }
local IN_YARDS = { [0] = 300, 240, 180, 120, 80, 50 }
local dims = {}
local function WorldXY(map, x, y)
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local ok, _, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if ok and pos then if pos.GetXY then return pos:GetXY() end; return pos.x, pos.y end
  end
end
function GF.WhereMapYards(map)
  local d = dims[map]
  if not d then
    local x0, y0 = WorldXY(map, 0, 0)
    local x1, y1 = WorldXY(map, 1, 0)
    local x2, y2 = WorldXY(map, 0, 1)
    local w, h
    if x0 and x1 and x2 then
      w = ((x1 - x0) ^ 2 + (y1 - y0) ^ 2) ^ 0.5
      h = ((x2 - x0) ^ 2 + (y2 - y0) ^ 2) ^ 0.5
    end
    d = (w and h and w > 0 and h > 0) and { w, h } or { 1500, 1000 }
    dims[map] = d
  end
  return d[1], d[2]
end

local mini, miniPins = nil, {}
local world, worldPins = nil, {}
local cached = { key = nil, pts = {}, row = nil }

local function TargetPoints()
  local t = GF.WhereTarget()
  if not t then return nil end
  local key = t.mob .. ":" .. t.map .. ":" .. tostring(t.item)
  if cached.key ~= key then
    local p = 0
    local l = GF.LootOf(t.mob)
    if l and t.item then
      for _, e in ipairs(l.items) do if e.id == t.item then p = p + e.p end end
      for _, e in ipairs(l.skin) do if e.id == t.item then p = p + e.p end end
    end
    cached = { key = key, pts = GF.WhereSpawns(t.mob, t.map), row = { mob = t.mob, map = t.map, p = p } }
  end
  return t, cached.pts, cached.row
end

local function MiniRefresh(t, pts, row)
  local mm = rawget(_G, "Minimap")
  if not (type(mm) == "table" and mm.GetWidth) then return end
  if not mini then
    mini = CreateFrame("Frame", "GoldFarmCalcMiniPins", mm)
    mini:SetAllPoints(mm)
    if mini.SetFrameLevel and mm.GetFrameLevel then mini:SetFrameLevel((mm:GetFrameLevel() or 1) + 5) end
  end
  local n = 0
  local px, py = nil, nil
  if t and Opt().miniPins then px, py = PlayerXY(t.map) end
  if px then
    mini:Show()
    local w, h = GF.WhereMapYards(t.map)
    local zoom = (mm.GetZoom and mm:GetZoom()) or 0
    local yards = ((IsIndoors and IsIndoors()) and IN_YARDS or OUT_YARDS)[zoom] or OUT_YARDS[0]
    local radius = (mm:GetWidth() or 140) / 2
    local facing = (GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()) or nil
    local shape = rawget(_G, "GetMinimapShape")
    local square = type(shape) == "function" and select(2, pcall(shape)) == "SQUARE"
    for _, s in ipairs(pts) do
      if n >= MAX_MINI then break end
      local sx, sy, r = GF.WhereMiniPlace(px, py, s.x, s.y, w, h, yards, radius, facing, square)
      if sx then
        n = n + 1
        local p = miniPins[n] or MakePin(mini, 12); miniPins[n] = p
        p.row = row
        p:ClearAllPoints(); p:SetPoint("CENTER", mini, "CENTER", sx, sy)
        p:SetAlpha(r > 0.8 and (1 - (r - 0.8) * 3) or 1)
        p:Show()
      end
    end
  else
    mini:Hide()
  end
  for i = n + 1, #miniPins do miniPins[i]:Hide() end
end

-- The pins sit on the world map's own canvas, so they move, scale and zoom with it. That is what keeps them right with
-- Leatrix Maps (a smaller movable map, its own scale, faded while moving, revealed areas): it changes the frame around
-- the canvas, never the canvas's coordinates. The pin size is divided by the canvas scale so a zoom keeps them small.
local function WorldRefresh(t, pts, row)
  local wm = rawget(_G, "WorldMapFrame")
  local n = 0
  if t and Opt().mapPins and type(wm) == "table" and wm.IsShown and wm:IsShown() then
    local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
    local shown = wm.GetMapID and wm:GetMapID()
    if canvas and shown == t.map then
      if not world or world:GetParent() ~= canvas then
        world = world or CreateFrame("Frame", "GoldFarmCalcMapPins", canvas)
        world:SetParent(canvas); world:SetAllPoints(canvas)
        if world.SetFrameLevel and canvas.GetFrameLevel then world:SetFrameLevel((canvas:GetFrameLevel() or 1) + 20) end
      end
      world:Show()
      local cw, ch = canvas:GetWidth() or 0, canvas:GetHeight() or 0
      local size = 16 / ((canvas.GetScale and canvas:GetScale()) or 1)
      for _, s in ipairs(pts) do
        if n >= MAX_MAP then break end
        n = n + 1
        local p = worldPins[n] or MakePin(world, size); worldPins[n] = p
        p.row = row
        p:SetSize(size, size)
        p:ClearAllPoints(); p:SetPoint("CENTER", world, "TOPLEFT", s.x / 100 * cw, -s.y / 100 * ch)
        p:Show()
      end
    end
  end
  if world and n == 0 then world:Hide() end
  for i = n + 1, #worldPins do worldPins[i]:Hide() end
end

function GF.WherePinsRefresh()
  local t, pts, row = TargetPoints()
  MiniRefresh(t, pts or {}, row)
  WorldRefresh(t, pts or {}, row)
end
function GF.WherePinFrames() return miniPins, worldPins end

-- open the world map on the target's zone
function GF.WhereOpenMap(row)
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return end
  if not wm:IsShown() then
    if ToggleWorldMap then pcall(ToggleWorldMap) else wm:Show() end
  end
  if wm.SetMapID and row then pcall(wm.SetMapID, wm, row.map) end
  GF.WherePinsRefresh()
end

do
  local f, acc, goalAcc = CreateFrame("Frame"), 0, 0
  f:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.05 then return end     -- 20 times a second: the minimap pins follow you smoothly
    goalAcc = goalAcc + acc
    acc = 0
    if not GF.WhereTarget() then
      if mini and mini:IsShown() then pcall(GF.WherePinsRefresh) end
      if world and world:IsShown() then pcall(GF.WherePinsRefresh) end
      return
    end
    pcall(GF.WherePinsRefresh)
    if goalAcc >= 1 then goalAcc = 0; pcall(GF.WhereGoal) end
  end)
end
