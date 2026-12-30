-- Where to farm: type an item, get every mob that drops it, ranked by how many you'd get an hour, with their spawn
-- points as pins on the world map and the minimap, and a targeted farm with a goal
-- ("40 Mageweave Cloth") counted on the farm bar.
-- Data: Data/Drops.lua (every mob drop, from the CMaNGOS Classic-DB), Data/Mobs.lua (levels, from RouteLite) and
-- Data/Spawns.lua (QuestieDB, through RouteLite), all GPLv3.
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
  [2482] = "Mount Hyjal", [2521] = "Zephras Isle", [2548] = "Riverglades", [2652] = "Shen'dralas",   -- new on Forever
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
function GF.LootItemName(id)
  local n = Readable((GetItemInfo(id)))
  if type(n) == "string" then return n end
  local d = D().DROPITEM and D().DROPITEM[id]
  return d and d[1] or ("item " .. tostring(id))
end
function GF.LootItemQuality(id)
  local _, _, q = GetItemInfo(id)
  q = tonumber(Readable(q))
  if q then return q end
  local d = D().DROPITEM and D().DROPITEM[id]
  return d and d[3] or 1
end
-- what one is worth: Auctionator (or vendor, by the Prices setting) once the game knows the item, else the vendor price
-- An ore or herb the game has not loaded yet (never seen this session) has no item info, so FarmPrice gives nothing:
-- ask Auctionator by item ID straight away (it needs no item info) and have the game load it for next time.
-- vendor prices of the ores and herbs (CMaNGOS Classic-DB item_template SellPrice), for before the game loads them
local VENDOR = { [765] = 10, [785] = 20, [2447] = 10, [2449] = 20, [2450] = 25, [2453] = 25, [2770] = 5, [2771] = 25, [2772] = 150,
  [2775] = 75, [2776] = 500, [3340] = 31, [3355] = 50, [3356] = 30, [3357] = 75, [3358] = 175, [3369] = 25, [3818] = 125, [3819] = 100,
  [3820] = 100, [3821] = 150, [3858] = 250, [4278] = 25, [4625] = 250, [7911] = 500, [8831] = 300, [8836] = 95, [8838] = 60,
  [8839] = 375, [8845] = 375, [8846] = 250, [10620] = 250, [11370] = 500, [13463] = 100, [13464] = 100, [13465] = 150, [13466] = 250,
  [13467] = 250, [13468] = 1000 }
function GF.WhereItemValue(id)
  local ok, v, src = pcall(GF.FarmPrice, id)
  if ok and type(v) == "number" then return v, src end
  if GF.FarmPriceMode and GF.FarmPriceMode() == "ah" and GF.AuctionPrice then
    local okA, ah = pcall(GF.AuctionPrice, nil, id, nil)
    if okA and type(ah) == "number" then return ah, "ah" end
  end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  local d = D().DROPITEM and D().DROPITEM[id]
  return (d and d[2]) or VENDOR[id] or 0, "vendor"
end

-- item -> { { mob, p, skin } }: Data/Drops.lua keeps them per item as "mob,n,mob,ns,..." (n: how many a kill x10000,
-- s: from skinning); read once per item
local byItem = setmetatable({}, { __mode = "v" })
function GF.WhereDrops(item)
  item = tonumber(item)
  local raw = item and D().DROP and D().DROP[item]
  if type(raw) ~= "string" then return nil end
  local t = byItem[item]
  if t then return t end
  t = {}
  local a = {}
  for v in raw:gmatch("[^,]+") do a[#a + 1] = v end
  for k = 1, #a - 1, 2 do
    local n, sk = a[k + 1]:match("^(%d+)(s?)$")
    t[#t + 1] = { mob = tonumber(a[k]), p = (tonumber(n) or 0) / 10000, skin = sk == "s" }
  end
  byItem[item] = t
  return t
end
-- the item a search means: an id, an item link, or a name (exact, then the start of a name, then any part; shortest wins)
local function Lower(s) return type(s) == "string" and s:lower() or "" end
-- every item whose name has the text in it: the exact name first, then names that start with it, then the rest;
-- shorter names first in each. n: how many at most (default 8)
function GF.WhereMatches(q, n)
  n = n or 8
  q = Lower(q):gsub("^%s+", ""):gsub("%s+$", "")
  local out = {}
  if q == "" then return out end
  local found = {}
  for item, d in pairs(D().DROPITEM or {}) do
    local name = Lower(d[1])
    local rank = (name == q and 0) or (name:sub(1, #q) == q and 1) or (name:find(" " .. q, 1, true) and 2) or (name:find(q, 1, true) and 3)
    if rank then found[#found + 1] = { id = item, rank = rank, len = #name, name = d[1], q = d[3] } end
  end
  table.sort(found, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.len ~= b.len then return a.len < b.len end
    return a.id < b.id
  end)
  for i = 1, math.min(n, #found) do out[i] = found[i] end
  return out, #found
end
function GF.WhereFind(q)
  if q == nil then return nil end
  local id = tonumber(q) or (type(q) == "string" and tonumber(q:match("item:(%d+)")))
  if id then return id end
  local m = GF.WhereMatches(q, 1)
  return m[1] and m[1].id or nil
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

-- kills an hour on a camp of n spawn points
function GF.WhereKph(n, elite) return math.min(KPH, (n or 0) * PER_SPAWN) / (elite and ELITE_SLOW or 1) end

-- every place to farm one item: one row per mob and zone
--   { mob, name, map, zone, n (spawn points), lo, hi, elite, p (per kill), kph, per (an hour), value (copper an hour) }
-- and how many mobs drop it with no open-world spawn (dungeons, events)
function GF.WhereRows(item, sort)
  item = tonumber(item)
  local rows, hidden = {}, 0
  if not item then return rows, 0 end
  local price = GF.WhereItemValue(item)
  local seen = {}
  for _, e in ipairs(GF.WhereDrops(item) or {}) do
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
    r.kph = GF.WhereKph(r.n, r.elite)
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
  if issecretvalue and ((select(2, pcall(issecretvalue, x)) == true) or (select(2, pcall(issecretvalue, y)) == true)) then return nil end
  if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
  return x * 100, y * 100
end

GF.WherePlayerXY = PlayerXY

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

-- a targeted farm: pins, the goal on the bar, and the farm session running
function GF.WhereStart(row, need)
  if not row then return end
  need = tonumber(need) or Opt().need
  Opt().target = { item = row.item, mob = row.mob, map = row.map, need = need, at = Count(row.item), done = nil }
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
local drawn = {}          -- what the world map pins were last placed for
local miniDrawn = {}      -- and the minimap pins
local cached = { key = nil, pts = {}, row = nil }

local function TargetPoints()
  local t = GF.WhereTarget()
  if not t then return nil end
  local key = t.mob .. ":" .. t.map .. ":" .. tostring(t.item)
  if cached.key ~= key then
    local p = 0
    for _, e in ipairs((t.item and GF.WhereDrops(t.item)) or {}) do if e.mob == t.mob then p = p + e.p end end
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
    local w, h = GF.WhereMapYards(t.map)
    local zoom = (mm.GetZoom and mm:GetZoom()) or 0
    local yards = ((IsIndoors and IsIndoors()) and IN_YARDS or OUT_YARDS)[zoom] or OUT_YARDS[0]
    local radius = (mm:GetWidth() or 140) / 2
    local facing = (GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()) or nil
    if type(facing) ~= "number" or (issecretvalue and select(2, pcall(issecretvalue, facing)) == true) then facing = nil end
    local shape = rawget(_G, "GetMinimapShape")
    local square = type(shape) == "function" and select(2, pcall(shape)) == "SQUARE"
    -- 1.10.5: standing still, the pins stay where they are: not placed again
    local m = miniDrawn
    if mini:IsShown() and m.pts == pts and m.row == row and m.px == px and m.py == py and m.zoom == zoom and m.yards == yards
      and m.radius == radius and m.facing == facing and m.square == square then return end
    m.pts, m.row, m.px, m.py, m.zoom, m.yards, m.radius, m.facing, m.square = pts, row, px, py, zoom, yards, radius, facing, square
    mini:Show()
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
    mini:Hide(); miniDrawn.pts = nil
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
        world:SetParent(canvas); world:SetAllPoints(canvas); drawn.pts = nil
        GF.MapLayerTop(world, canvas, true)
      end
      GF.MapLayerTop(world, canvas)
      local cw, ch = canvas:GetWidth() or 0, canvas:GetHeight() or 0
      local size = 16 / ((canvas.GetScale and canvas:GetScale()) or 1)
      -- 1.10.5: the same pins on the same map are not placed again 20 times a second
      if world:IsShown() and drawn.pts == pts and drawn.cw == cw and drawn.ch == ch and drawn.size == size and drawn.row == row then return end
      drawn.pts, drawn.cw, drawn.ch, drawn.size, drawn.row = pts, cw, ch, size, row
      world:Show()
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
  if world and n == 0 then world:Hide(); drawn.pts = nil end
  for i = n + 1, #worldPins do worldPins[i]:Hide() end
end

-- a refresh that fails half way takes its pins off rather than leaving them frozen
local function WipePins(layer, pins)
  if layer == world then drawn.pts = nil end
  if layer == mini then miniDrawn.pts = nil end
  if layer then layer:Hide() end
  for _, p in ipairs(pins) do p:Hide() end
end
function GF.WherePinsRefresh()
  local okT, t, pts, row = pcall(TargetPoints)
  if not okT then t, pts, row = nil, nil, nil end
  if not pcall(MiniRefresh, t, pts or {}, row) then pcall(WipePins, mini, miniPins) end
  if not pcall(WorldRefresh, t, pts or {}, row) then pcall(WipePins, world, worldPins) end
end
function GF.WherePinFrames() return miniPins, worldPins end

-- /gfc where debug: what the spawn pins see (for Leatrix Maps and other map addons)
function GF.WhereDebug()
  local P = GF.Print
  local t, pts = TargetPoints()
  P(("Target: %s%s, %d spawn points."):format(t and (GF.WhereMobName and GF.WhereMobName(t.mob) or tostring(t.mob)) or "none (pick a row, then Show spawns)",
    t and (" in " .. tostring(GF.WhereZoneName(t.map)) .. " (map " .. t.map .. ")") or "", pts and #pts or 0))
  P(("Options: pins on the world map %s, on the minimap %s."):format(tostring(Opt().mapPins), tostring(Opt().miniPins)))
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then P("WorldMapFrame: missing."); return end
  local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
  local top = 0
  if canvas then
    local ok, kids = pcall(function() return { canvas:GetChildren() } end)
    for _, c in ipairs(ok and kids or {}) do if c ~= world and c.GetFrameLevel then top = math.max(top, c:GetFrameLevel() or 0) end end
  end
  P(("WorldMapFrame: shown %s, map %s, canvas %s %sx%s, top map frame level %d."):format(tostring(wm:IsShown()), tostring(wm.GetMapID and wm:GetMapID()),
    canvas and "found" or "MISSING", canvas and math.floor(canvas:GetWidth() or 0) or "-", canvas and math.floor(canvas:GetHeight() or 0) or "-", top))
  local nw, nm = 0, 0
  for _, p in ipairs(worldPins) do if p:IsShown() then nw = nw + 1 end end
  for _, p in ipairs(miniPins) do if p:IsShown() then nm = nm + 1 end end
  P(("Pins shown: %d on the map%s, %d on the minimap."):format(nw, world and (" (layer " .. (world:IsShown() and "shown" or "hidden") ..
    ", level " .. tostring(world:GetFrameLevel()) .. ")") or " (no layer yet)", nm))
end

-- Open the world map on a zone (1.13.1). Only the game may turn its own map: ToggleWorldMap, Show or SetMapID called
-- from an addon leave the map marked as touched by it, and the game then blocks its own quest pins ("GoldFarmCalc tried
-- to call the protected function Button:SetPassThroughButtons"). C_Map.OpenWorldMap asks the game to do it instead, but
-- not in combat. Returns true when the map is on that zone.
function GF.OpenMap(map)
  if not map then return false end
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) == "table" and wm:IsShown() and wm.GetMapID and wm:GetMapID() == map then return true end
  if InCombatLockdown and InCombatLockdown() then
    GF.Print("In combat the game does not let an addon open the map. Open it yourself (M): it is drawn there.")
    return false
  end
  if not (C_Map and C_Map.OpenWorldMap) then
    GF.Print("Open the world map yourself (M): it is drawn there.")
    return false
  end
  return (pcall(C_Map.OpenWorldMap, map))
end

-- open the world map on the target's zone
function GF.WhereOpenMap(row)
  GF.OpenMap(row and row.map)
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
