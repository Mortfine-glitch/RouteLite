-- Gathering guides (1.9.0): Mining, Herbalism and Skinning on the Professions page. Like a crafting path, a list of
-- steps from your skill to 300, each one saying what to gather and the best place for it at that skill:
--   Mining, Herbalism: the zone whose herbs or ores give the most skill points an hour (Routes data: Data/Nodes.lua,
--     the loop through the zone's spots, your speed), with the gold an hour; its Route button starts that loop.
--   Skinning: the beast (Data/Drops.lua skinning loot, Data/Mobs.lua levels, Data/Spawns.lua camps) that gives the
--     most points an hour; Farm shows it on the map like Where to farm.
-- A node or a beast needs a skill (a beast: level x 5 from level 21, (level - 10) x 10 from 11 to 20, 1 below), turns
-- yellow 25 points above it, green 50 above, grey 100 above. Orange and yellow always give a point, green less and
-- less towards grey, grey never (the same line as the crafting recipes, from green to grey).
local _, GF = ...

local function D() return GF.DATA or {} end

function GF.GatherColors(req) return req, req + 25, req + 50, req + 100 end
function GF.GatherChance(req, skill)
  if not (req and skill) or skill < req then return 0 end
  local _, _, green, grey = GF.GatherColors(req)
  if skill < green then return 1 end
  if skill >= grey then return 0 end
  return (grey - skill) / (grey - green)
end
function GF.GatherColor(req, skill)
  local o, y, g, gr = GF.GatherColors(req)
  if skill < o then return "red" elseif skill < y then return "orange" elseif skill < g then return "yellow"
  elseif skill < gr then return "green" end
  return "grey"
end
function GF.SkinReq(level)
  level = tonumber(level) or 1
  if level <= 10 then return 1 end
  if level <= 20 then return (level - 10) * 10 end
  return level * 5
end

local function Speed() return (GF.RouteOpt and GF.RouteOpt().speed) or 0 end

-- ===== Herbs and ores: zones =====
-- per kind, the zones with at least 3 spots of it: { map, zone, pts (the spots), len (yards of the loop through all) }
local zoneCache = {}
local function Zones(kind)
  if zoneCache[kind] then return zoneCache[kind] end
  local out = {}
  for map in pairs(D().NODES or {}) do
    local pts = {}
    for _, sp in ipairs(GF.RouteSpots(map)) do
      for _, t in ipairs(sp.types) do
        local ty = GF.RouteType(t)
        if ty and ty[2] == kind then pts[#pts + 1] = sp; break end
      end
    end
    if #pts >= 3 then
      local w, h = GF.RouteZoneYards(map)
      local _, len = GF.RouteLoop(pts, w, h, false)
      out[#out + 1] = { map = map, zone = GF.ZoneName and GF.ZoneName(map) or tostring(map), pts = pts, len = len }
    end
  end
  table.sort(out, function(a, b) return a.map < b.map end)
  zoneCache[kind] = out
  return out
end

-- A spot that can be one of several veins is the rare one far less often (Silver at a Tin spot): the data only lists
-- which ones a spot can be, so the rare ones get this share against 1 for the common ones.
local RARE = { ["Silver Vein"] = 0.1, ["Gold Vein"] = 0.1, ["Truesilver Deposit"] = 0.15, ["Dark Iron Deposit"] = 0.5,
  ["Incendicite Mineral Vein"] = 0.3, ["Lesser Bloodstone Deposit"] = 0.3, ["Indurium Mineral Vein"] = 0.3, ["Black Lotus"] = 0.05 }
local function Share(t) return RARE[GF.RouteGroupName(t) or ""] or 1 end
GF.GatherShare = Share

-- a zone at a skill: points an hour, gold an hour, the herb or ore that gives the most points there
local function ZoneAt(z, kind, skill, speed)
  local pts, val, nodes, by = 0, 0, 0, {}
  for _, sp in ipairs(z.pts) do
    local n = 0
    for _, t in ipairs(sp.types) do n = n + Share(t) end
    for _, t in ipairs(sp.types) do
      local ty = GF.RouteType(t)
      if ty and ty[2] == kind and ty[3] <= skill then
        local w = sp.up * Share(t) / n
        local c = GF.GatherChance(ty[3], skill)
        pts, val, nodes = pts + w * c, val + w * (GF.RouteTypeValue(t) or 0), nodes + w
        local g = GF.RouteGroupName(t)
        by[g] = by[g] or { pts = 0, req = ty[3] }
        by[g].pts = by[g].pts + w * c
      end
    end
  end
  if nodes <= 0 or pts <= 0 then return nil end
  local main, best
  -- the one with the most points; on a tie the commoner one (the lower skill: Tin before Silver)
  for g, v in pairs(by) do
    if not best or v.pts > best + 1e-9 or (math.abs(v.pts - best) <= 1e-9 and (v.req < by[main].req or (v.req == by[main].req and g < main))) then
      main, best = g, v.pts
    end
  end
  local lap = GF.RouteLapTime(z.len, nodes, speed)
  if lap <= 0 then return nil end
  return { map = z.map, zone = z.zone, main = main, req = by[main].req, ph = pts / lap * 3600, gold = val / lap * 3600,
           lap = lap, count = #z.pts }
end

-- the best zones at a skill, most points an hour first
function GF.GatherZones(kind, skill)
  local out, sp = {}, Speed()
  for _, z in ipairs(Zones(kind)) do
    local r = ZoneAt(z, kind, skill, sp)
    if r then out[#out + 1] = r end
  end
  table.sort(out, function(a, b)
    if math.abs(a.ph - b.ph) > 1e-9 then return a.ph > b.ph end
    if a.gold ~= b.gold then return a.gold > b.gold end
    return a.map < b.map
  end)
  return out
end

-- ===== Skinning: beasts =====
-- one row per beast and zone: { mob, name, map, zone, lo, hi, req, n (spawn points), kph, value (copper a kill), item }
local skinRows
function GF.SkinRows()
  if skinRows then return skinRows end
  local mobs = {}
  for item in pairs(D().DROP or {}) do
    for _, e in ipairs(GF.WhereDrops(item) or {}) do
      if e.skin then
        local m = mobs[e.mob] or { items = {} }
        m.items[#m.items + 1] = { id = item, p = e.p }
        mobs[e.mob] = m
      end
    end
  end
  skinRows = {}
  for mob, m in pairs(mobs) do
    local lo, hi, elite = GF.WhereMobLevel(mob)
    local s = D().SPAWN and D().SPAWN[mob]
    if lo and not elite and s then
      local value, item, iv = 0, nil, -1
      for _, it in ipairs(m.items) do
        local v = it.p * (GF.WhereItemValue(it.id) or 0)
        value = value + v
        if v > iv then item, iv = it.id, v end
      end
      for map, raw in pairs(s[2] or {}) do
        local n = math.floor(select(2, tostring(raw):gsub("%d+", "")) / 2)
        if n >= 3 then
          skinRows[#skinRows + 1] = { mob = mob, name = s[1], map = map, zone = GF.ZoneName and GF.ZoneName(map) or tostring(map),
            lo = lo, hi = hi, req = GF.SkinReq(hi), n = n, kph = GF.WhereKph(n), value = value, item = item }
        end
      end
    end
  end
  table.sort(skinRows, function(a, b) if a.mob ~= b.mob then return a.mob < b.mob end; return a.map < b.map end)
  return skinRows
end

-- the best beasts at a skill, most points an hour first
function GF.SkinBeasts(skill)
  local out = {}
  for _, r in ipairs(GF.SkinRows()) do
    local c = GF.GatherChance(r.req, skill)
    if c > 0 then
      out[#out + 1] = { mob = r.mob, name = r.name, map = r.map, zone = r.zone, lo = r.lo, hi = r.hi, req = r.req, item = r.item,
                        main = r.name, ph = r.kph * c, gold = r.kph * r.value, n = r.n }
    end
  end
  table.sort(out, function(a, b)
    if math.abs(a.ph - b.ph) > 1e-9 then return a.ph > b.ph end
    if a.gold ~= b.gold then return a.gold > b.gold end
    if a.mob ~= b.mob then return a.mob < b.mob end
    return a.map < b.map
  end)
  return out
end

-- ===== The path =====
local STEP = 5
local cache, cacheAt = {}, {}
function GF.GatherCacheClear() cache, cacheAt, skinRows = {}, {}, nil end

local function BestAt(kind, skill)
  local list = kind == "s" and GF.SkinBeasts(skill) or GF.GatherZones(kind, skill)
  local best = list[1]
  if not best then return nil end
  -- a second choice worth knowing: another herb, ore or zone close to the best
  for i = 2, #list do
    local a = list[i]
    if a.ph >= best.ph * 0.7 and a.main ~= best.main and a.map ~= best.map then best.alt = a; break end
  end
  return best
end

-- steps from your skill to 300: { kind = "gather", from, to, map, zone, main, req, ph, gold, alt, mob, item, lo, hi }
-- and { kind = "train", at, rank, need, level, key } at each rank you still need
function GF.GatherPath(key, skill, maxRank)
  local kind = GF.ProfGatherKind(key)
  if not kind or kind == "f" then return {} end
  skill = math.max(1, math.floor(tonumber(skill) or 1))
  maxRank = tonumber(maxRank) or 0
  if maxRank < 75 then maxRank = 75 end
  local sig = ("%s:%d:%d:%s:%s"):format(key, skill, maxRank, tostring(Speed()), tostring(GF.FarmPriceMode and GF.FarmPriceMode()))
  local now = (GetTime and GetTime()) or 0
  if cache[sig] and now - (cacheAt[sig] or 0) < 60 then return cache[sig] end
  local out, s, last = {}, skill, nil
  local trains = {}
  for _, rk in ipairs(GF.PROF_RANKS or {}) do if rk.cap >= maxRank then trains[rk.cap] = rk end end
  while s < 300 do
    local nxt = math.min(300, (math.floor(s / STEP) + 1) * STEP)
    local b = BestAt(kind, s)
    if not b then
      if last and last.kind == "none" then last.to = nxt
      else last = { kind = "none", from = s, to = nxt }; out[#out + 1] = last end
    elseif last and last.kind == "gather" and last.map == b.map and last.main == b.main then
      last.to = nxt
    else
      last = { kind = "gather", from = s, to = nxt, map = b.map, zone = b.zone, main = b.main, req = b.req, ph = b.ph, gold = b.gold,
               alt = b.alt, mob = b.mob, name = b.name, item = b.item, lo = b.lo, hi = b.hi, gkind = kind }
      out[#out + 1] = last
    end
    local tr = trains[nxt]
    if tr then
      out[#out + 1] = { kind = "train", at = tr.cap, rank = tr.rank, need = tr.at, level = tr.glevel or tr.level, key = key }
      last = nil
    end
    s = nxt
  end
  cache[sig], cacheAt[sig] = out, now
  return out
end

-- start the step's farm: the route through the zone (herbs, ores) or the beast's pins and waypoint (Skinning)
function GF.GatherGo(st)
  if not (st and st.map) then return nil end
  if st.gkind == "s" then
    if not st.mob then return nil end
    local row = { item = st.item, mob = st.mob, map = st.map }
    GF.WhereShow(row)
    GF.WhereWaypoint(row)
    return "where"
  end
  local o = GF.RouteOpt()
  o.kind = st.gkind
  GF.RouteCacheClear()
  return GF.RouteStart(st.map, st.gkind) and "route" or nil
end
