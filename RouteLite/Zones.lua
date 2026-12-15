-- Zone picker + travel guide.
--   1. You choose the zone you want to quest in (Zones button, or the three suggestions in the guide window).
--   2. The Route tab of the quest window lists the steps to get there (run, zeppelin, boat...) and a map waypoint is set.
--   3. When you arrive, the zone quest tracker starts: the "Available Now" window, the tracker and the route.
-- Level ranges: Warcraft Wiki "World of Warcraft: Forever" (in-game Looking For Group tool).
-- Transport links: same page (Horde and neutral connections). Walking links are the usual zone layout, they are
-- listed in EDGES below and are easy to correct if one is wrong for your client.
local _, RL = ...

local K, E = "Kalimdor", "Eastern Kingdoms"

-- map (uiMapID), name, short name, min level, max level, continent, side ("H" Horde, "A" Alliance, nil contested)
-- Zones of one side are offered to that side only: an Alliance character is never sent to Durotar or the Barrens, a
-- Horde one never to Westfall. Contested zones are offered to both. Alliance ranges: same Looking For Group spread as the
-- Horde ones (a 1-10 start zone reads 1-14, a 10-20 zone 8-24), from the Icy Veins Forever zone list.
local ZONES = {
  { 1411, "Durotar", "Durotar", 1, 14, K, "H" }, { 1412, "Mulgore", "Mulgore", 1, 14, K, "H" }, { 1413, "The Barrens", "Barrens", 8, 30, K, "H" },
  { 1438, "Teldrassil", "Teldrassil", 1, 14, K, "A" }, { 1439, "Darkshore", "Darkshore", 8, 24, K, "A" },
  { 1442, "Stonetalon Mountains", "Stonetalon", 13, 32, K }, { 1440, "Ashenvale", "Ashenvale", 18, 34, K },
  { 1441, "Thousand Needles", "Needles", 23, 40, K }, { 1443, "Desolace", "Desolace", 28, 44, K },
  { 1445, "Dustwallow Marsh", "Dustwallow", 33, 50, K }, { 1446, "Tanaris", "Tanaris", 38, 54, K }, { 1444, "Feralas", "Feralas", 38, 54, K },
  { 1447, "Azshara", "Azshara", 43, 60, K }, { 1449, "Un'Goro Crater", "Un'Goro", 45, 60, K }, { 1448, "Felwood", "Felwood", 46, 60, K },
  { 1451, "Silithus", "Silithus", 53, 60, K }, { 1452, "Winterspring", "Winterspring", 53, 63, K }, { 2482, "Mount Hyjal", "Hyjal", 55, 60, K },
  { 1420, "Tirisfal Glades", "Tirisfal", 1, 14, E, "H" }, { 1421, "Silverpine Forest", "Silverpine", 8, 24, E, "H" },
  { 1429, "Elwynn Forest", "Elwynn", 1, 14, E, "A" }, { 1426, "Dun Morogh", "Dun Morogh", 1, 14, E, "A" },
  { 1436, "Westfall", "Westfall", 8, 24, E, "A" }, { 1432, "Loch Modan", "Loch Modan", 8, 24, E, "A" },
  { 1433, "Redridge Mountains", "Redridge", 13, 30, E, "A" }, { 1431, "Duskwood", "Duskwood", 18, 34, E, "A" },
  { 1437, "Wetlands", "Wetlands", 18, 34, E, "A" },
  { 1424, "Hillsbrad Foothills", "Hillsbrad", 18, 34, E }, { 1417, "Arathi Highlands", "Arathi", 28, 44, E },
  { 1416, "Alterac Mountains", "Alterac", 28, 44, E }, { 1434, "Stranglethorn Vale", "Stranglethorn", 28, 50, E },
  { 1435, "Swamp of Sorrows", "Swamp", 33, 50, E }, { 1418, "Badlands", "Badlands", 33, 50, E }, { 2548, "Riverglades", "Riverglades", 33, 54, E },
  { 1425, "The Hinterlands", "Hinterlands", 38, 54, E }, { 1427, "Searing Gorge", "Searing Gorge", 43, 60, E },
  { 1419, "Blasted Lands", "Blasted Lands", 43, 60, E }, { 1422, "Western Plaguelands", "W. Plaguelands", 48, 60, E },
  { 1428, "Burning Steppes", "Burning Steppes", 48, 60, E }, { 1430, "Deadwind Pass", "Deadwind", 50, 60, E },
  { 1423, "Eastern Plaguelands", "E. Plaguelands", 53, 63, E },
}
local ZONE_BY_MAP, NAME = {}, { [1454] = "Orgrimmar", [1458] = "Undercity", [1456] = "Thunder Bluff", [2521] = "Zephras Isle",
  [1453] = "Stormwind City", [1455] = "Ironforge", [1457] = "Darnassus" }
for _, z in ipairs(ZONES) do
  local entry = { map = z[1], name = z[2], short = z[3], min = z[4], max = z[5], cont = z[6], side = z[7] }
  ZONE_BY_MAP[z[1]] = entry
  NAME[z[1]] = z[2]
end
local ZONE_LIST = {}
for _, z in ipairs(ZONES) do ZONE_LIST[#ZONE_LIST + 1] = ZONE_BY_MAP[z[1]] end
local CITY = {
  [1454] = { map = 1454, name = "Orgrimmar", short = "Orgrimmar", min = 1, max = 60, side = "H" },
  [1458] = { map = 1458, name = "Undercity", short = "Undercity", min = 1, max = 60, side = "H" },
  [1456] = { map = 1456, name = "Thunder Bluff", short = "Thunder Bluff", min = 1, max = 60, side = "H" },
  [1453] = { map = 1453, name = "Stormwind City", short = "Stormwind", min = 1, max = 60, side = "A" },
  [1455] = { map = 1455, name = "Ironforge", short = "Ironforge", min = 1, max = 60, side = "A" },
  [1457] = { map = 1457, name = "Darnassus", short = "Darnassus", min = 1, max = 60, side = "A" },
}

-- ===== Your side =====
-- "A" for an Alliance character, "H" for a Horde one, nil while the game says neither (a Skyborne before choosing).
function RL.SideLetter()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  if side == "Alliance" then return "A" elseif side == "Horde" then return "H" end
  return nil
end
-- true when something tagged for one side ("A", "H" or nil for both) is for you
function RL.ForMySide(tag)
  if tag == nil then return true end
  local me = RL.SideLetter()
  return me == nil or me == tag
end
function RL.ZoneForMe(z) return z ~= nil and RL.ForMySide(z.side) end

-- name, min, max, map of the zone (or city) that holds the entrance, new in Forever, side whose city it is under
-- (Warcraft Tavern Forever dungeon list). A dungeon under the other side's capital is not offered: an Alliance character
-- does not walk through the Undercity, a Horde one through Stormwind.
local DUNGEONS = {
  { "Ragefire Chasm", 13, 19, 1454, false, "H" }, { "Hall of Thanes", 13, 20, 1455, true, "A" },
  { "Ruins of Lordaeron", 15, 22, 1458, true, "H" }, { "Wailing Caverns", 15, 24, 1413 }, { "The Deadmines", 17, 26, 1436 },
  { "Shadowfang Keep", 20, 30, 1421 }, { "Blackfathom Deeps", 24, 32, 1440 }, { "The Stockade", 24, 32, 1453, false, "A" },
  { "Excavation Site", 26, 33, 1437, true }, { "City of Dalaran", 28, 35, 1416, true },
  { "Razorfen Kraul", 29, 38, 1413 }, { "Gnomeregan", 29, 38, 1426 }, { "Scarlet Graveyard", 30, 38, 1420 }, { "Scarlet Library", 33, 41, 1420 },
  { "The Drowned City", 35, 42, 1434, true }, { "Scarlet Armory", 36, 44, 1420 }, { "Razorfen Downs", 37, 46, 1413 },
  { "Scarlet Cathedral", 38, 46, 1420 }, { "Krol'dok Stronghold", 40, 47, 2548, true }, { "Uldaman", 41, 51, 1418 },
  { "Zul'Farrak", 44, 54, 1446 }, { "Maraudon", 46, 55, 1443 }, { "Alcaz Prison", 48, 55, 1445, true },
  { "Sunken Temple", 50, 60, 1435 }, { "Dire Maul", 54, 60, 1444 }, { "Blackmaw Hold", 55, 60, 1447, true },
  { "Shaper's Terrace", 58, 60, 1449, true }, { "Stratholme", 58, 60, 1423 }, { "Scholomance", 58, 60, 1422 },
}
-- the dungeons for this level that are for your side: { name, min, max, map, new }
function RL.DungeonsForLevel(lvl)
  local out = {}
  for _, dun in ipairs(DUNGEONS) do
    if lvl >= dun[2] - 2 and lvl <= dun[3] and RL.ForMySide(dun[6]) then out[#out + 1] = dun end
  end
  return out
end

-- ===== Travel graph =====
local RUN, ZEP, BOAT, SKY, TRAM = "run", "zeppelin", "boat", "transport", "tram"
local WEIGHT = { run = 100, zeppelin = 160, boat = 160, transport = 110, tram = 90, fly = 70 }
local ORG, UC, TB = 1454, 1458, 1456
local SW, IF, DN = 1453, 1455, 1457
-- { mapA, mapB, kind, name at A, name at B, how, side = "H" / "A" when only that side can use it }
-- (every link works in both directions). A link through a capital or on a faction transport is for that side only.
local EDGES = {
  -- walking, Kalimdor
  { 1411, 1413, RUN, nil, nil, "follow the road past Orgrimmar" }, { ORG, 1411, RUN, side = "H" }, { ORG, 1413, RUN, nil, nil, "out of the west gate", side = "H" },
  { 1412, 1413, RUN, nil, nil, "north to Camp Taurajo" }, { TB, 1412, RUN, side = "H" },
  { 1413, 1442, RUN }, { 1413, 1440, RUN }, { 1413, 1441, RUN }, { 1413, 1445, RUN },
  { 1442, 1440, RUN }, { 1442, 1443, RUN }, { 1440, 1447, RUN }, { 1440, 1448, RUN }, { 1448, 1452, RUN },
  { 1441, 1444, RUN }, { 1441, 1446, RUN }, { 1443, 1444, RUN }, { 1446, 1449, RUN }, { 1449, 1451, RUN },
  { 1439, 1440, RUN, nil, nil, "south along the coast" }, { DN, 1438, RUN, side = "A" },
  -- walking, Eastern Kingdoms
  { UC, 1420, RUN, side = "H" }, { 1420, 1421, RUN }, { 1420, 1424, RUN }, { 1420, 1422, RUN }, { 1422, 1423, RUN },
  { 1424, 1417, RUN }, { 1424, 1416, RUN }, { 1417, 1425, RUN }, { 1424, 1425, RUN },
  { SW, 1429, RUN, side = "A" }, { 1429, 1436, RUN }, { 1429, 1433, RUN }, { 1429, 1431, RUN }, { 1436, 1431, RUN },
  { 1431, 1434, RUN }, { 1431, 1430, RUN }, { 1430, 1435, RUN }, { 1435, 1419, RUN }, { 1433, 1428, RUN }, { 1428, 1427, RUN },
  { IF, 1426, RUN, side = "A" }, { 1426, 1432, RUN }, { 1432, 1437, RUN, nil, nil, "north through Dun Algaz" }, { 1432, 1418, RUN },
  { 1437, 1417, RUN, nil, nil, "over the Thandol Span" },
  -- transport (Warcraft Wiki, "World of Warcraft: Forever"): Horde zeppelins, Alliance boats and tram, neutral boats
  { ORG, UC, ZEP, "Orgrimmar", "Undercity", side = "H" },
  { ORG, 1434, ZEP, "Orgrimmar", "Grom'gol Base Camp", side = "H" },
  { UC, 1434, ZEP, "Undercity", "Grom'gol Base Camp", side = "H" },
  { SW, IF, TRAM, "Stormwind City", "Ironforge", side = "A" },
  { 1437, 1439, BOAT, "Menethil Harbor", "Auberdine", side = "A" },
  { 1439, 1438, BOAT, "Auberdine", "Rut'theran Village", side = "A" },
  { 1437, 1445, BOAT, "Menethil Harbor", "Theramore Isle", side = "A" },
  { 1434, 1413, BOAT, "Booty Bay", "Ratchet" },
  { 1446, 2548, BOAT, "Gadgetzan", "Powderfuse Port" },
  { 1412, 2521, SKY, "Skywatcher Plateau", "Valanaar Skydocks" },
}
local ADJ = {}
for _, e in ipairs(EDGES) do
  local a, b, kind, na, nb, how = e[1], e[2], e[3], e[4], e[5], e[6]
  ADJ[a] = ADJ[a] or {}; ADJ[b] = ADJ[b] or {}
  ADJ[a][#ADJ[a] + 1] = { to = b, kind = kind, fromName = na, toName = nb, how = how, w = WEIGHT[kind], side = e.side }
  ADJ[b][#ADJ[b] + 1] = { to = a, kind = kind, fromName = nb, toName = na, how = how, w = WEIGHT[kind], side = e.side }
end
RL.TravelEdges = EDGES

local function StepText(from, e)
  local fromN, toN = NAME[from] or "?", NAME[e.to] or "?"
  if e.kind == "fly" then
    local secs = e.secs and RL.Clock and (" (" .. RL.Clock(e.secs) .. ")") or ""
    return ("Fly from %s to %s%s"):format(e.fromName or fromN, e.toName or toN, secs)
  elseif e.kind == "hearth" then
    local wait = (e.wait and e.wait > 5) and (" (cooldown: %d s left)"):format(math.floor(e.wait)) or ""
    return ("Use your Hearthstone to go to %s%s"):format(e.bindName or toN, wait)
  end
  if e.kind == RUN then
    return ("Run from %s to %s%s"):format(fromN, toN, e.how and (" (" .. e.how .. ")") or "")
  end
  if e.kind == TRAM then return ("Take the Deeprun Tram from %s to %s"):format(e.fromName or fromN, e.toName or toN) end
  local vehicle = (e.kind == ZEP and "zeppelin") or (e.kind == BOAT and "boat") or "transport"
  local landing = e.toName or toN
  return ("Take the %s from %s to %s%s"):format(vehicle, e.fromName or fromN, landing, landing ~= toN and (" (" .. toN .. ")") or "")
end

-- Links that exist only for you: the flight paths you know, and the Hearthstone from the spot where you stand
local function Extra(node, start)
  local out
  local fl = RL.FlightEdgesFrom and RL.FlightEdgesFrom(node)
  if fl and #fl > 0 then out = fl end
  if node == start and start == C_Map.GetBestMapForUnit("player") and RL.HearthEdge then
    local h = RL.HearthEdge()
    if h then
      local copy = {}
      if out then for _, e in ipairs(out) do copy[#copy + 1] = e end end
      copy[#copy + 1] = h
      out = copy
    end
  end
  return out
end
local function Linked(m)
  for _, e in ipairs(ADJ[m] or {}) do if RL.ForMySide(e.side) then return true end end
  local fl = RL.FlightEdgesFrom and RL.FlightEdgesFrom(m)
  return fl ~= nil and #fl > 0
end

-- Shortest path from one map to another, by the weights of the links (nil when no path is known)
local function Shortest(fromMap, toMap)
  if not (Linked(fromMap) and Linked(toMap)) then return nil end
  local dist, prev, done = { [fromMap] = 0 }, {}, {}
  while true do
    local cur, cd
    for node, d in pairs(dist) do
      if not done[node] and (not cd or d < cd) then cur, cd = node, d end
    end
    if not cur then break end
    if cur == toMap then break end
    done[cur] = true
    local function relax(e)
      local nd = cd + e.w
      if not dist[e.to] or nd < dist[e.to] then dist[e.to] = nd; prev[e.to] = { from = cur, edge = e } end
    end
    for _, e in ipairs(ADJ[cur] or {}) do if RL.ForMySide(e.side) then relax(e) end end
    local ex = Extra(cur, fromMap)
    if ex then for _, e in ipairs(ex) do relax(e) end end
  end
  if not dist[toMap] then return nil end
  return dist, prev
end

-- Shortest path from one map to another: a list of { text, to } steps (empty when already there, nil when no known path)
function RL.TravelPlan(fromMap, toMap)
  if not (fromMap and toMap) then return nil end
  if fromMap == toMap then return {} end
  local dist, prev = Shortest(fromMap, toMap)
  if not dist then return nil end
  local steps, node = {}, toMap
  while node ~= fromMap do
    local p = prev[node]
    table.insert(steps, 1, { text = StepText(p.from, p.edge), to = node, kind = p.edge.kind, from = p.from, fromName = p.edge.fromName })
    node = p.from
  end
  return steps
end

-- How long the trip takes, in the same rough seconds as walking (0 when already there, nil when no known path)
function RL.TravelCost(fromMap, toMap)
  if not (fromMap and toMap) then return nil end
  if fromMap == toMap then return 0 end
  local dist = Shortest(fromMap, toMap)
  return dist and dist[toMap] or nil
end

-- ===== Stats of a zone for this character =====
local statCache = {}
local function Now() return (GetTime and GetTime()) or 0 end

function RL.ZoneInfo(map) return ZONE_BY_MAP[map] end
-- 0.57: the zones of your side, then the dungeons, whose name holds the text (near: a close spelling, RL.SearchMatch),
-- for the tracker's search box. A dungeon comes as { name, min, max, dungeon = its catalog entry }.
function RL.ZoneSearch(text, near)
  local out = {}
  text = type(text) == "string" and text:lower() or ""
  if text == "" then return out end
  local function hit(s) return RL.SearchMatch and RL.SearchMatch(s, text, near) or (s or ""):lower():find(text, 1, true) ~= nil end
  for _, z in ipairs(ZONE_LIST) do
    if RL.ZoneForMe(z) and (hit(z.name) or hit(z.short)) then out[#out + 1] = z end
  end
  for _, d in ipairs(RL.DungeonCatalog or {}) do
    if RL.ForMySide(d.side) and hit(d.name) then out[#out + 1] = { name = d.name, min = d.min, max = d.max, dungeon = d } end
  end
  return out
end

local REV
-- "Durotar", "The Barrens", "Orgrimmar"... -> map id (nil when unknown)
function RL.MapByName(n)
  if type(n) ~= "string" then return nil end
  if not REV then REV = {}; for map, name in pairs(NAME) do REV[name:lower()] = map end end
  return REV[n:lower()]
end

function RL.MapName(map)
  if not map then return "?" end
  if NAME[map] then return NAME[map] end
  if C_Map and C_Map.GetMapInfo then
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if ok and type(info) == "table" and info.name then return info.name end
  end
  return "map " .. map
end
function RL.ZoneStatsReset() statCache = {} end   -- call when a setting changes the numbers (difficulty, XP on/off)

-- 0.42: the quests ALREADY in your log, by zone. Before, a zone only counted the quests you could still pick up, so a
-- zone where you had just taken the last quest said "little left for you (0 quests)". A log quest belongs to a zone when
-- the quest log files it under that zone, or when it still has work there: an objective spot (not finished yet) or its
-- turn-in (once complete). { [map] = { n, xp, good, ids } }, rebuilt at most every 5 s or when the log changes.
local logCache
local questMaps = {}   -- "id:complete:header" -> the maps that quest works in
local function LogWorkIn(q, z)
  if q.zone and q.zone == z.name then return true end
  if q.complete then return RL.QuestTurnIn ~= nil and RL.QuestTurnIn(q.id, z.map) ~= nil end
  local spots = RL.QuestSpots and RL.QuestSpots(q.id, z.map)
  return type(spots) == "table" and next(spots) ~= nil
end

function RL.LogZones()
  local ver = RL.LogVersion and RL.LogVersion() or 0
  -- QUEST_LOG_UPDATE fires on every kill: a changed log is read again after 1 s at most, an unchanged one every 5 s
  if logCache then
    local age = Now() - logCache.t
    if age < 1 or (logCache.ver == ver and age < 5) then return logCache.v end
  end
  local byMap, level = {}, UnitLevel("player")
  local quests = (RL.TrackerQuests and RL.TrackerQuests()) or {}
  -- 0.43.5: the zones a quest works in come from fixed data, so each quest's list is worked out once (zone by zone,
  -- in the same order as before) and kept until the quest is complete, its log header changes or the cache is reset
  for _, q in ipairs(quests) do
    local qk = q.id .. ":" .. (q.complete and 1 or 0) .. ":" .. (q.zone or "")
    local maps = questMaps[qk]
    if not maps then
      maps = {}
      for _, z in ipairs(ZONE_LIST) do
        if LogWorkIn(q, z) then maps[#maps + 1] = z.map end
      end
      questMaps[qk] = maps
    end
    for _, m in ipairs(maps) do
      local b = byMap[m]
      if not b then b = { n = 0, xp = 0, good = 0, ids = {}, lvl = {} }; byMap[m] = b end
      b.n = b.n + 1
      b.ids[#b.ids + 1] = q.id
      b.lvl[q.id] = q.level
      b.xp = b.xp + (RL.QuestXPRaw and RL.QuestXPRaw(q.id, q.level, level) or 0)
      if (q.level or 0) == 0 or q.level >= level - 4 then b.good = b.good + 1 end
    end
  end
  logCache = { ver = ver, t = Now(), v = byMap }
  return byMap
end
function RL.LogZonesReset() logCache = nil; questMaps = {} end

-- 0.47.9: for the "From my log" route (LogRoute.lua): the zones AND cities where each log quest still needs you
-- (objectives, or the turn-in once it is complete). { [map] = { map, zone, n, turnins, grey, xp, ids } }, plus the log
-- quests that could be placed nowhere. Kept like LogZones: read again 1 s after a log change, every 5 s otherwise.
local tourCache, PLACES
function RL.LogTourMaps()
  local ver = RL.LogVersion and RL.LogVersion() or 0
  if tourCache then
    local age = Now() - tourCache.t
    if age < 1 or (tourCache.ver == ver and age < 5 and tourCache.here == C_Map.GetBestMapForUnit("player")) then return tourCache.v, tourCache.lost end
  end
  if not PLACES then
    PLACES = {}
    for _, z in ipairs(ZONE_LIST) do PLACES[#PLACES + 1] = z end
    for _, m in ipairs({ 1454, 1458, 1456, 1453, 1455, 1457 }) do PLACES[#PLACES + 1] = CITY[m] end
  end
  local byMap, lost, level = {}, {}, UnitLevel("player")
  local here = RL.ZoneOfMap(C_Map.GetBestMapForUnit("player"))
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    local qk = "T" .. q.id .. ":" .. (q.complete and 1 or 0) .. ":" .. (q.zone or "")
    local maps = questMaps[qk]
    if not maps then
      maps = {}
      for _, z in ipairs(PLACES) do
        if RL.ForMySide(z.side) and LogWorkIn(q, z) then maps[#maps + 1] = z.map end
      end
      questMaps[qk] = maps
    end
    if #maps == 0 then lost[#lost + 1] = q end
    -- one zone per quest: a mob or an item found all over the world would put it in every zone. The zone you are in
    -- when it works there, else the zone of its log header, else the zone with the most spots for it.
    local pick
    for _, m in ipairs(maps) do if m == here then pick = m end end
    if not pick and q.zone then
      local hm = RL.MapByName(q.zone)
      for _, m in ipairs(maps) do if m == hm then pick = m end end
    end
    if not pick and #maps > 0 then
      local pk = "P" .. qk
      pick = questMaps[pk]
      if not pick then
        local best = -1
        for _, m in ipairs(maps) do
          local n = 0
          if q.complete then
            local t = RL.QuestTurnIn and RL.QuestTurnIn(q.id, m)
            n = t and t.pts and #t.pts or 0
          else
            for _, sp in pairs((RL.QuestSpots and RL.QuestSpots(q.id, m)) or {}) do n = n + ((type(sp) == "table" and sp.pts and #sp.pts) or 0) end
          end
          if n > best then best, pick = n, m end
        end
        questMaps[pk] = pick
      end
    end
    local grey = RL.QuestIsGrey ~= nil and (q.level or 0) > 0 and RL.QuestIsGrey(q.level, level)
    for _, m in ipairs(pick and { pick } or {}) do
      local b = byMap[m]
      if not b then b = { map = m, zone = ZONE_BY_MAP[m] or CITY[m], n = 0, turnins = 0, grey = 0, xp = 0, ids = {} }; byMap[m] = b end
      if grey then b.grey = b.grey + 1
      else
        b.n = b.n + 1
        b.ids[#b.ids + 1] = q.id
        if q.complete then b.turnins = b.turnins + 1 end
        b.xp = b.xp + (RL.QuestXPRaw and RL.QuestXPRaw(q.id, q.level, level) or 0)
      end
    end
  end
  tourCache = { ver = ver, t = Now(), v = byMap, lost = lost, here = C_Map.GetBestMapForUnit("player") }
  return byMap, lost
end
function RL.LogTourReset() tourCache = nil end

-- the zone or city a map belongs to (a cave, a building or a town with a map of its own reports its own map ID)
function RL.ZoneOfMap(map)
  local m, hops = map, 0
  while m and m ~= 0 and hops < 8 do
    if ZONE_BY_MAP[m] or CITY[m] then return m end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    m = info and info.parentMapID
    hops = hops + 1
  end
  return map
end
function RL.PlaceInfo(map) return ZONE_BY_MAP[map] or CITY[map] end
function RL.LogInZone(map) return map and RL.LogZones()[map] or nil end

-- "(2 in log)" after a zone's name
local function LogTag(map)
  local b = RL.LogInZone(map)
  if not (b and b.n > 0) then return "" end
  return ("  |cff66ccff(%d in log)|r"):format(b.n)
end
RL.ZoneLogTag = LogTag

-- What this zone offers YOU right now, counting only the quests you can really do (see "too hard"):
--   n        number of quests          xp       their XP at your current level
--   simXp    XP once you level up while doing them (quests shrink as you out-level them)
--   levels   levels gained (0.38 = 38% of a level)       endLevel   where you would be after them
--   fit      share of the quests that are not grey for you (the real level is within 4 below your level or higher)
--   x, y     the busiest quest hub (where to head first)
--   coin     copper the quests give            worth    vendor value of their reward items (best pick)
--   unpriced quests with no known reward figure (mostly the ones newer than 1.12)
--   killXp   XP of the mobs those quests have you kill (at your level)   kills  how many   killQuests  quests with kills
--   (simXp, levels and endLevel count the kills too, unless RouteLiteDB.killXP is false)
-- "Quest rewards: about 4g 20s in coin and 1g 10s in items (vendor price). 3 quests have no known figure."
function RL.ZoneGoldText(st)
  local t = ("Quest rewards: about %s in coin and %s in items (vendor price)."):format(RL.GoldText(st.coin or 0), RL.GoldText(st.worth or 0))
  if (st.unpriced or 0) > 0 then t = t .. (" %d quest%s with no known figure."):format(st.unpriced, st.unpriced == 1 and "" or "s") end
  return t
end

-- "Quest XP about 21.4k, kills about 7.5k more (140 mobs for 12 quests)."
function RL.ZoneKillText(st)
  if not st or (st.kills or 0) == 0 then return "" end
  local nq = st.killQuests or 0
  return ("Quest XP about %s, kills about %s more (%d mobs for %d quest%s)."):format(RL.XPShort(st.xp or 0), RL.XPShort(st.killXp or 0), st.kills, nq, nq == 1 and "" or "s")
end
function RL.KillsEnabled() return not (RouteLiteDB and RouteLiteDB.killXP == false) end

-- Quest gold in the zone tooltips is on unless RouteLiteDB.showGold is false (no Menu switch yet).
function RL.GoldEnabled() return not (RouteLiteDB and RouteLiteDB.showGold == false) end

function RL.ZoneStats(map)
  local c = statCache[map]
  if c and Now() - c.t < 5 then return c.v end
  if not (RL.AvailGather and RL.AvailIndexReady and RL.AvailIndexReady()) then return nil end
  local level = UnitLevel("player")
  local doable = {}
  for _, it in ipairs(RL.AvailGather("now", true, map)) do
    if not it.hard then doable[#doable + 1] = it end
  end
  local v = { n = #doable, xp = 0, simXp = 0, levels = 0, endLevel = level, fit = 0, coin = 0, worth = 0, unpriced = 0, killXp = 0, kills = 0, killQuests = 0,
              log = 0, logXp = 0 }
  local items, good = {}, 0
  for _, it in ipairs(doable) do
    local e = it.e
    local q = RL.QuestLevelOf(e)
    v.xp = v.xp + (RL.QuestXPRaw and RL.QuestXPRaw(e.id, q, level) or 0)
    if RL.QuestReward then
      local coin, worth, known = RL.QuestReward(e.id)
      v.coin, v.worth = v.coin + coin, v.worth + worth
      if not known then v.unpriced = v.unpriced + 1 end
    end
    items[#items + 1] = { id = e.id, qlvl = q, lvl = e.lvl, kills = RL.KillsEnabled() }
    if RL.QuestKills then
      local kx, kn = RL.QuestKills(e.id, level)
      if kx then v.killXp, v.kills, v.killQuests = v.killXp + kx, v.kills + kn, v.killQuests + 1 end
    end
    if q >= level - 4 then good = good + 1 end
  end
  -- 0.42: the quests already in your log count too (log = how many, logXp = their XP; simXp and levels include them)
  local lg = RL.LogInZone and RL.LogInZone(map)
  if lg and lg.n > 0 then
    local seen = {}
    for _, it in ipairs(doable) do seen[it.e.id] = true end
    for _, id in ipairs(lg.ids) do
      if not seen[id] then items[#items + 1] = { id = id, lvl = lg.lvl[id], kills = false } end
    end
    v.log, v.logXp, good = lg.n, lg.xp, good + lg.good
  end
  if v.n + v.log > 0 then v.fit = good / (v.n + v.log) end
  if RL.ProjectXP then
    local p = RL.ProjectXP(items)
    v.simXp, v.levels, v.endLevel = p.xp, p.levels, p.endLevel
  end
  local best, bestScore
  for _, it in ipairs(doable) do
    local e, score = it.e, 0
    for _, o in ipairs(doable) do
      if math.abs(o.e.x - e.x) < 8 and math.abs(o.e.y - e.y) < 8 then score = score + 1 end
    end
    if not best or score > bestScore then best, bestScore = e, score end
  end
  if best then v.x, v.y = best.x, best.y end
  statCache[map] = { t = Now(), v = v }
  return v
end

-- Start zones of the other races are not suggested: an Orc has no reason to go back to Tirisfal at level 12.
local START = { [1411] = true, [1412] = true, [1420] = true, [1429] = true, [1426] = true, [1438] = true }
local HOME = { Orc = 1411, Troll = 1411, Tauren = 1412, Scourge = 1420, Human = 1429, Dwarf = 1426, Gnome = 1426, NightElf = 1438 }

local function Home()
  local _, file = UnitRace("player")
  return HOME[file]
end

-- true for the starting zone of ANOTHER race (its trainers, quests and so on are not for you unless you stand there)
function RL.IsOtherStartZone(map)
  return START[map] == true and map ~= Home() and map ~= C_Map.GetBestMapForUnit("player")
end

local MIN_QUESTS, MIN_FIT = 3, 0.3

-- Every zone worth looking at for your level, best first. A zone is RECOMMENDED when it has enough quests you can do
-- and most of them fit your level (not grey). Score = XP you would really get there (levelling included), reduced by
-- the length of the trip (about 35% per travel step).
local Candidates
function RL.ZoneCandidates(level) return Candidates(level) end

function Candidates(level)
  local out, here, home = {}, C_Map.GetBestMapForUnit("player"), Home()
  for _, z in ipairs(ZONE_LIST) do
    if (z.map == here or (RL.ZoneForMe(z) and (not START[z.map] or z.map == home))) and level >= z.min - 2 and level <= z.max + 2 then
      local st = RL.ZoneStats(z.map)
      local plan = RL.TravelPlan(here, z.map)
      local steps = plan and #plan or 4
      local rec
      if st then rec = st.n + (st.log or 0) >= MIN_QUESTS and st.fit >= MIN_FIT else rec = (level >= z.min and level <= z.max) end
      local value = st and ((st.simXp > 0) and st.simXp or st.n * 100) or 0
      out[#out + 1] = { zone = z, stats = st, rec = rec, score = value / (1 + 0.35 * steps) }
    end
  end
  table.sort(out, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return (a.zone.min + a.zone.max) / 2 > (b.zone.min + b.zone.max) / 2
  end)
  return out
end

function RL.RecommendedZones(level, n)
  local out = {}
  for _, c in ipairs(Candidates(level)) do
    if #out >= n then break end
    if c.rec then out[#out + 1] = c.zone end
  end
  return out
end

-- ===== Journey =====
local function Dest() return RouteLiteDB and RouteLiteDB.dest end
function RL.JourneyActive() return Dest() ~= nil end

local function HubWaypoint(d)
  -- a trip made to reach one precise spot (a quest giver of a chain) points there instead of the zone's quest hub
  if d.target and d.target.x and RL.SetWaypoint then
    RL.SetWaypoint({ map = d.target.map or d.map, x = d.target.x, y = d.target.y })
    return
  end
  -- first leg a flight: the waypoint leads to the flight master you take it from
  local steps = RL.TravelPlan(C_Map.GetBestMapForUnit("player"), d.map)
  local first = steps and steps[1]
  if first and first.kind == "fly" and RL.NearestFlightMaster and RL.SetWaypoint then
    local fm = RL.NearestFlightMaster(first.from)
    if fm then RL.SetWaypoint(fm); return end
  end
  local st = RL.ZoneStats(d.map)
  if st and st.x and RL.SetWaypoint then RL.SetWaypoint({ map = d.map, x = st.x, y = st.y }) end
end

local function Arrive(d)
  RouteLiteDB.dest = nil
  RouteLiteDB.zoneMode = d.map
  if d.target and d.target.x and RL.SetWaypoint then
    local tmap = d.target.map or d.map
    if RL.SetManualWaypoint then RL.SetManualWaypoint(tmap, d.target.x, d.target.y, d.target.label or "Your next step")
    else RL.SetWaypoint({ map = tmap, x = d.target.x, y = d.target.y }) end
    RL.Print(("Arrived in %s. Next: %s (waypoint set)."):format(d.name, d.target.label or "your next step"))
  else
    RL.Print(("Arrived in %s. Zone quest tracker started."):format(d.name))
  end
  if RL.AvailSetShown then RL.AvailSetShown(true) end
  if RL.TrackerShow then RL.TrackerShow("route") end
  if RL.RouteRebuild then RL.RouteRebuild() end
  if RL.ArrowRetarget then RL.ArrowRetarget() end
  if RL.Refresh then RL.Refresh() end
end

-- You are there when the map you stand on is the destination, the map of the spot the trip leads to, or a map inside the
-- destination (a cave, a building or a town with a map of its own reports its own map ID, not the zone's).
local function InDestination(map, d)
  if not (map and d) then return false end
  local tmap = d.target and d.target.map
  local m, hops = map, 0
  while m and m ~= 0 and hops < 8 do
    if m == d.map or (tmap and m == tmap) then return true end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    m = info and info.parentMapID
    hops = hops + 1
  end
  return false
end
RL.InDestination = InDestination

local lastMap
function RL.JourneyUpdate(force)
  local d = Dest()
  if not d then return end
  local map = C_Map.GetBestMapForUnit("player")
  if not map then return end
  if InDestination(map, d) then Arrive(d); return end
  if force or map ~= lastMap then
    lastMap = map
    HubWaypoint(d)
    if RL.ArrowRetarget then RL.ArrowRetarget() end
    if RL.Refresh then RL.Refresh() end
  end
end

function RL.SetDestination(z, target)
  if not (RouteLiteDB and z) then return end
  RouteLiteDB.dest = { map = z.map, name = z.name, min = z.min, max = z.max, target = target }
  RouteLiteDB.zoneMode = nil
  lastMap = nil
  if RL.AvailSetShown then RL.AvailSetShown(false) end   -- it comes back on arrival
  RL.JourneyUpdate(true)
  -- the travel steps live in the Route tab of the quest window (the guide only says a trip is on)
  if Dest() and RL.TrackerShow then RL.TrackerShow("route") end
  if RL.Refresh then RL.Refresh() end
end

-- Takes you to one precise spot: a waypoint when it is on this map, otherwise the travel steps to its zone, ending with a
-- waypoint on the spot. Returns "waypoint" or "trip".
function RL.GoToPoint(map, x, y, label)
  if map == C_Map.GetBestMapForUnit("player") then
    if RL.SetManualWaypoint then RL.SetManualWaypoint(map, x, y, label)          -- the arrow follows it, route or not
    elseif RL.SetWaypoint then RL.SetWaypoint({ map = map, x = x, y = y }) end
    return "waypoint"
  end
  local z = ZONE_BY_MAP[map] or CITY[map] or { map = map, name = RL.MapName(map), min = 1, max = 60 }
  RL.SetDestination(z, { map = map, x = x, y = y, label = label })
  return "trip"
end

function RL.CancelDestination()
  if not Dest() then return end
  RouteLiteDB.dest = nil
  if RL.AvailSetShown then RL.AvailSetShown(true) end
  if RL.ArrowRetarget then RL.ArrowRetarget() end
  if RL.Refresh then RL.Refresh() end
  if RL.TrackerRefresh then RL.TrackerRefresh() end
  RL.Print("Trip cancelled.")
end

-- The trip, line by line, for the Route tab of the quest window: { text = ..., onClick = ... }
function RL.JourneyLines()
  local d = Dest()
  if not d then return {} end
  -- 0.54: the clean look: the trip on one line with its levels on the right, numbered steps with the flight time on
  -- the right (the step to do now in gold), quiet notes, Cancel at the end
  local lines = { { text = ("|cffffd100Trip to %s|r"):format(d.name), right = ("|cff9d9d9dlevels %d-%d|r"):format(d.min, d.max) } }
  local map = C_Map.GetBestMapForUnit("player")
  local steps = RL.TravelPlan(map, d.map)
  if steps == nil then
    lines[#lines + 1] = { text = "No known path from here." }
    lines[#lines + 1] = { text = "|cff9d9d9dA waypoint to the zone is on your map.|r" }
  else
    for i, s in ipairs(steps) do
      local txt, t = s.text, nil
      local a, b = txt:match("^(.-)%s*%((%d+:%d%d)%)$")
      if a then txt, t = a, b end
      lines[#lines + 1] = { text = (i == 1 and "|cffffd100" or "|cffc8c0aa") .. i .. ".  " .. txt .. "|r",
                            right = t and ("|cff9d9d9d" .. t .. "|r") or "" }
    end
    lines[#lines + 1] = { text = ("|cff9d9d9dThen: %s|r"):format((d.target and d.target.label) or ("quests in " .. d.name)) }
  end
  -- what the route could not know: flights you have not opened a flight master for, a Hearthstone not recognised
  if RL.FlightsNote then
    for _, note in ipairs(RL.FlightsNote(steps)) do lines[#lines + 1] = { text = "|cff8a826f" .. note .. "|r" } end
  end
  lines[#lines + 1] = { text = "|cffe07a6aCancel trip|r", onClick = function() RL.CancelDestination() end }
  return lines
end

-- The same trip as one block of text (chat, older callers)
function RL.JourneyText()
  local out = {}
  for _, l in ipairs(RL.JourneyLines()) do out[#out + 1] = l.text end
  return table.concat(out, "\n")
end

-- The one line the guide window keeps while a trip is on: the steps themselves are in the quest window's Route tab
function RL.JourneyGuideLine()
  local d = Dest()
  if not d then return nil end
  return ("|cffffd100Trip to %s|r: see the Route tab"):format(d.name)
end

-- What the arrow shows during a trip
function RL.JourneyTarget()
  local d = Dest()
  if not d then return nil end
  local steps = RL.TravelPlan(C_Map.GetBestMapForUnit("player"), d.map)
  local first = steps and steps[1]
  return { key = "journey", kind = "talk", travel = true, l1 = first and first.text or ("Head to " .. d.name), l2 = ("Trip to %s"):format(d.name) }
end

-- ===== Guide window: text and the three suggested zones =====
-- 0.43: for 3 minutes after a level-up, the guide says what the new level opened
local levelUpAt, levelUpTo
function RL.NoteLevelUp(newLevel) levelUpAt, levelUpTo = Now(), tonumber(newLevel) end
function RL.LevelUpText()
  if not (levelUpAt and Now() - levelUpAt < 180 and levelUpTo and RL.QuestsOpeningAt) then return nil end
  local o = RL.QuestsOpeningAt(levelUpTo)
  if o.n == 0 then return nil end
  return ("|cff40ff40Level %d:|r %d new quest%s opened (%s)."):format(levelUpTo, o.n, o.n == 1 and "" or "s", RL.OpeningZonesText(o, 3))
end

function RL.PickText()
  local lvl = UnitLevel("player")
  local up = RL.LevelUpText()
  if up then return up end
  -- 0.43.3: inside a dungeon
  local dIn = RL.CurrentDungeon and RL.CurrentDungeon()
  if dIn then
    local n = #(RL.DungeonLogQuests and RL.DungeonLogQuests(dIn) or {})
    if n > 0 then return ("In |cffffd100%s|r: %d of your quests %s here. The tracker lists them."):format(dIn.name, n, n == 1 and "is" or "are") end
    return ("In |cffffd100%s|r: none of your quests are for this dungeon."):format(dIn.name)
  end
  local map = C_Map.GetBestMapForUnit("player")
  local z = map and ZONE_BY_MAP[map]
  local st = z and RL.ZoneStats(map)
  local nlog = st and st.log or 0
  if z and st and st.n + nlog >= MIN_QUESTS and st.fit >= MIN_FIT then
    local text = ("Questing in |cffffd100%s|r (levels %d-%d): %d quests for you here"):format(z.name, z.min, z.max, st.n)
    if nlog > 0 then text = text .. (" + %d in your log"):format(nlog) end
    if RL.XPEnabled() and st.simXp > 0 then
      text = text .. (", %s (%s)"):format(RL.XPText(math.floor(st.simXp)), RL.LevelsText(st.levels))
    end
    return text .. "."
  end
  if z and st and nlog > 0 then
    return ("|cffffd100%s|r: %d %s in your log, %d to pick up. Then pick your next zone:"):format(z.name, nlog, nlog == 1 and "quest" or "quests", st.n)
  end
  if z and st and st.n < MIN_QUESTS then
    return ("|cffffd100%s|r has little left for you (%d quests). Pick your next zone:"):format(z.name, st.n)
  end
  return ("Level %d: |cffffd100choose where to quest next|r. Pick a zone and you get the steps to get there."):format(lvl)
end

local quick = {}
local function EnsureQuick()
  if quick[1] or not RL.frame then return end
  for i = 1, 3 do
    local b = CreateFrame("Button", nil, RL.frame, "UIPanelButtonTemplate")
    b:SetSize(98, 20)
    b:SetScript("OnClick", function(self) if self.zone then RL.SetDestination(self.zone) end end)
    b:Hide()
    quick[i] = b
  end
end

-- Called from the guide window on every refresh. Returns the extra height it needs.
function RL.GuideButtons(show, textHeight)
  EnsureQuick()
  if not quick[1] then return 0 end
  local recs = show and RL.RecommendedZones(UnitLevel("player"), 3) or {}
  for i, b in ipairs(quick) do
    local z = recs[i]
    if z then
      local st = RL.ZoneStats(z.map)
      b.zone = z
      b:SetText(z.short .. (st and st.n > 0 and (" " .. st.n) or ""))
      b:SetPoint("TOPLEFT", RL.frame, "TOPLEFT", 8 + (i - 1) * 102, -(32 + textHeight))
      if RL.AddTooltip then
        local info = ""
        if st then
          info = (" %d quests you can do now, %d%% of them fit your level."):format(st.n, math.floor(st.fit * 100 + 0.5))
          if RL.XPEnabled() and st.simXp > 0 then
            info = info .. (" About %s XP: %s, you would reach level %.1f."):format(RL.XPShort(st.simXp), RL.LevelsText(st.levels), st.endLevel)
          end
          if RL.XPEnabled() and RL.KillsEnabled() and (st.kills or 0) > 0 then info = info .. " " .. RL.ZoneKillText(st) end
          if RL.GoldEnabled() and (st.coin or 0) + (st.worth or 0) > 0 then info = info .. " " .. RL.ZoneGoldText(st) end
        end
        RL.AddTooltip(b, z.name, ("Levels %d-%d.%s Click to get the steps to travel there; the zone quest tracker starts when you arrive."):format(z.min, z.max, info))
      end
      b:Show()
    else
      b.zone = nil; b:Hide()
    end
  end
  return (#recs > 0) and 26 or 0
end

-- ===== Picker window =====
local picker, prows, poffset = nil, nil, 0
local PROWS = 14

local function PickerLines()
  local lines = {}
  local lvl = UnitLevel("player")
  local here = C_Map.GetBestMapForUnit("player")
  local d = Dest()
  local showXP = RL.XPEnabled()
  if d then
    lines[#lines + 1] = { text = "|cffff7070Cancel the trip to " .. d.name .. "|r", action = function() RL.CancelDestination() end }
  end
  -- right-hand column: quests, XP and the share of a level they are worth, e.g. "16q  +28.9k XP  +38%"
  local function zoneLine(c, grey)
    local z, st = c.zone, c.stats
    local right = ""
    if st and st.n > 0 then
      right = ("%dq"):format(st.n)
      if showXP and st.simXp > 0 then
        right = right .. ("  %s+%s XP|r  %s"):format(grey and "|cff9d9d9d" or RL.XP_COLOR, RL.XPShort(st.simXp), RL.LevelsShort(st.levels))
      end
    end
    local tip
    if st and st.n > 0 then
      local parts = {}
      if showXP and RL.KillsEnabled() and (st.kills or 0) > 0 then parts[#parts + 1] = RL.ZoneKillText(st) end
      if RL.GoldEnabled() then parts[#parts + 1] = RL.ZoneGoldText(st) end
      if #parts > 0 then tip = table.concat(parts, "\n") end
    end
    return {
      tip = tip, tipTitle = z.name,
      text = ("%s%s|r  |cff9d9d9d%d-%d|r%s%s"):format(grey and "|cff9d9d9d" or "|cffffffff", z.name, z.min, z.max, LogTag(z.map), (z.map == here) and "  |cff40ff40(you are here)|r" or ""),
      right = right, action = function() RL.ZonePreview(z) end, keep = true, travel = function() RL.SetDestination(z) end,
    }
  end
  local prog = RL.PlayerProgress()
  local header = ("|cffffd100Best zones for level %d|r"):format(lvl)
  if not prog.cap then header = header .. ("  |cff9d9d9d(%d%% of the level done)|r"):format(math.floor(prog.pct * 100 + 0.5)) end
  lines[#lines + 1] = { text = header }
  local cands = Candidates(lvl)
  local nRec = 0
  for _, c in ipairs(cands) do if c.rec then nRec = nRec + 1; lines[#lines + 1] = zoneLine(c, false) end end
  if nRec == 0 then lines[#lines + 1] = { text = "|cff9d9d9dNo zone has enough quests that fit your level.|r" } end
  -- 0.42: a reminder of every zone where quests of your log still wait, even a zone that is not suggested
  local logZ = {}
  for map, b in pairs(RL.LogZones()) do
    local z = ZONE_BY_MAP[map]
    if z and b.n > 0 then logZ[#logZ + 1] = { zone = z, log = b } end
  end
  if #logZ > 0 then
    table.sort(logZ, function(a, b)
      if a.log.n ~= b.log.n then return a.log.n > b.log.n end
      return a.zone.name < b.zone.name
    end)
    lines[#lines + 1] = { text = "|cffffd100Quests in your log|r (zones where they still wait)" }
    for _, it in ipairs(logZ) do
      local z, b = it.zone, it.log
      local right = ("%d in log"):format(b.n)
      if showXP and b.xp > 0 then right = right .. ("  %s+%s XP|r"):format(RL.XP_COLOR, RL.XPShort(b.xp)) end
      lines[#lines + 1] = {
        text = ("|cff66ccff%s|r  |cff9d9d9d%d-%d|r%s"):format(z.name, z.min, z.max, (z.map == here) and "  |cff40ff40(you are here)|r" or ""),
        right = right, action = function() RL.ZonePreview(z) end, keep = true, travel = function() RL.SetDestination(z) end,
      }
    end
  end
  local other = {}
  for _, c in ipairs(cands) do if not c.rec and c.stats and (c.stats.n > 0 or (c.stats.log or 0) > 0) then other[#other + 1] = c end end
  if #other > 0 then
    lines[#lines + 1] = { text = "|cffffd100Little left for you here|r (few quests, or mostly too easy)" }
    for _, c in ipairs(other) do lines[#lines + 1] = zoneLine(c, true) end
  end
  local soon = {}
  for _, z in ipairs(ZONE_LIST) do if z.min > lvl + 2 and z.min <= lvl + 6 and RL.ZoneForMe(z) then soon[#soon + 1] = z end end
  if #soon > 0 then
    lines[#lines + 1] = { text = "|cffffd100Coming up|r" }
    for _, z in ipairs(soon) do lines[#lines + 1] = { text = ("|cff9d9d9d%s  %d-%d|r"):format(z.name, z.min, z.max), action = function() RL.ZonePreview(z) end, keep = true, travel = function() RL.SetDestination(z) end } end
  end
  local dg = RL.DungeonsForLevel(lvl)
  if #dg > 0 then
    lines[#lines + 1] = { text = "|cffffd100Dungeons for your level|r (click: travel to the entrance zone)" }
    for _, dun in ipairs(dg) do
      local zone = ZONE_BY_MAP[dun[4]] or CITY[dun[4]]
      lines[#lines + 1] = {
        text = ("|cffffffff%s|r%s  |cff9d9d9d%d-%d|r"):format(dun[1], dun[5] and " |cff66ccff(new)|r" or "", dun[2], dun[3]),
        right = zone and zone.short or "", action = zone and function() RL.SetDestination(zone) end or nil,
      }
    end
  end
  return lines
end

RL.ZonePickerLines = PickerLines   -- for the tests

function RL.ZonesRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (picker and picker:IsShown()) then return end
  local lines = PickerLines()
  local maxOffset = math.max(0, #lines - PROWS)
  if poffset > maxOffset then poffset = maxOffset end
  if picker and picker.scrollBar then picker.scrollBar.Update(poffset, #lines) end
  for i, row in ipairs(prows) do
    local l = lines[poffset + i]
    if l then
      -- a heading has no figures on the right, so it gets the whole row rather than being cut short
      row.text:SetWidth((l.right and l.right ~= "") and 232 or 414)
      row.text:SetText(l.text); row.right:SetText(l.right or ""); row.action = l.action; row.tip = l.tip; row.tipTitle = l.tipTitle; row.keep = l.keep; row.travel = l.travel; row:Show()
    else
      row:Hide(); row.action = nil; row.tip = nil; row.keep = nil; row.travel = nil
    end
  end
end

local function EnsurePicker()
  if picker then return end
  picker = CreateFrame("Frame", "RouteLiteZones", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("zones", picker) end
  picker:SetSize(440, 78 + PROWS * 16)
  picker:SetFrameStrata("DIALOG")
  -- to the left of the guide: the quest window is docked under it, and the game's own tracker owns the right side
  if RL.frame then picker:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -6, 0) else picker:SetPoint("CENTER") end
  if RL.Style then RL.Style(picker, 0.92) end
  local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -8); title:SetText("Where do you want to quest?")
  local hint = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  -- two short lines inside the window (one long line ran past the right edge in 0.32)
  hint:SetPoint("BOTTOMLEFT", 10, 8); hint:SetWidth(420); hint:SetJustifyH("LEFT")
  hint:SetText("|cff9d9d9dq = quests you can do. XP and level gain are estimates.|r\n|cff9d9d9dClick a zone: its quests. Shift-click: travel (flights you opened).|r")
  picker.hint = hint
  picker:EnableMouseWheel(true)
  picker:SetScript("OnMouseWheel", function(_, delta) poffset = math.max(0, poffset - delta); RL.ZonesRefresh() end)
  if RL.ScrollBarAdd then RL.ScrollBarAdd(picker, 26, PROWS, 16) end
  prows = {}
  for i = 1, PROWS do
    local b = CreateFrame("Button", nil, picker)
    b:SetSize(422, 16); b:SetPoint("TOPLEFT", 8, -26 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(232); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT"); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(186)
    b:SetScript("OnClick", function(self)
      -- 0.57: a zone opens its quest preview and the list stays open (compare zones); Shift-click travels at once
      if self.travel and IsShiftKeyDown and IsShiftKeyDown() then self.travel(); picker:Hide()
      elseif self.action then self.action(); if not self.keep then picker:Hide() end end
    end)
    b:SetScript("OnEnter", function(self)
      if self.tip and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tipTitle or "", 1, 0.82, 0)
        GameTooltip:AddLine(self.tip, 1, 1, 1, true)
        if self.travel then GameTooltip:AddLine("Click: its quests. Shift-click: travel there.", 0.62, 0.62, 0.62, true) end
        GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    prows[i] = b
  end
  picker:Hide()
end

function RL.ZonesFrame() return picker end

function RL.ZonesToggle()
  EnsurePicker()
  if picker:IsShown() then picker:Hide() else poffset = 0; picker:Show(); RL.ZonesRefresh() end
end

-- /rlite zone            open the picker
-- /rlite zone cancel     cancel the trip
-- /rlite zone <name>     travel to the zone whose name contains <name>
function RL.ZonesCommand(arg)
  arg = (arg or ""):lower()
  if arg == "" then RL.ZonesToggle(); return end
  if arg == "cancel" then RL.CancelDestination(); return end
  -- your side's zones first: "dun" finds Dun Morogh for a Dwarf before anything else
  for pass = 1, 2 do
    for _, z in ipairs(ZONE_LIST) do
      if (pass == 2 or RL.ZoneForMe(z)) and (z.name:lower():find(arg, 1, true) or z.short:lower():find(arg, 1, true)) then
        RL.SetDestination(z); return
      end
    end
  end
  RL.Print("No zone matches '" .. arg .. "'. Type /rlite zone to open the list.")
end

-- ===== Triggers =====
local prevReady = RL.OnQuestieReady
function RL.OnQuestieReady()
  if prevReady then prevReady() end
  if Dest() and RL.AvailSetShown then RL.AvailSetShown(false) end   -- trip in progress: the quest window waits for arrival
  RL.JourneyUpdate(true)
  if RL.Refresh then RL.Refresh() end
end

-- Arrival is checked every 3 seconds from login, whether or not the quest database is ready, and on every change of
-- area (a boat, a loading screen and a cave entrance each fire a different event).
local ticking = false
local function StartTicker()
  if ticking then return end
  ticking = true
  C_Timer.NewTicker(3, function() RL.JourneyUpdate() end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "PLAYER_LOGIN" then StartTicker(); return end
  if event == "PLAYER_LEVEL_UP" then RL.NoteLevelUp(arg1) end
  if event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(0.5, function() RL.JourneyUpdate() end)
    return
  end
  statCache = {}
  C_Timer.After(0.5, function()
    RL.JourneyUpdate(event == "ZONE_CHANGED_NEW_AREA")
    if RL.Refresh then RL.Refresh() end
    RL.ZonesRefresh()
  end)
end)
