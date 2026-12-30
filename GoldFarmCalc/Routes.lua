-- Routes: herb and ore loops. Pick Mining, Herbs or both; the zones you can gather at your skill are ranked by gold an
-- hour (Auctionator, else vendor), each with the shortest loop through its spots. Start a route and it is drawn on the
-- world map and the minimap, the next spot has a green ring, and the farm bar shows "Node 7/47".
-- Data: Data/Nodes.lua (every herb and ore spot players recorded on WoW Forever, from Polestar; 1.13.0, before that Classic's).
local _, GF = ...

local SPEEDS = { 0, 30, 40, 60, 100 }        -- on foot, then mounts and speed boosts (percent faster)
local RUN = 7                                -- yards a second on foot
local GATHER = 5                             -- seconds at a node (cast, loot, back on the mount)
local MINE = 3.5                             -- seconds for every further time a vein is mined (1.13.1)
local CATCH = 9                              -- seconds a catch at a fishing pool (cast, wait for the bite, loot)
local REACH = 25                             -- yards: closer than this and the node counts as visited
local MAX_MINI, MAX_MAP = 80, 400

local function Readable(v) if GF.FarmReadable and not GF.FarmReadable(v) then return nil end; return v end
local D = function() return GF.DATA or {} end

local function Opt()
  local db = GF.DB()
  if type(db.routes) ~= "table" then db.routes = {} end
  local o = db.routes
  o.kind = o.kind or "m"
  o.speed = tonumber(o.speed) or ((Readable(UnitLevel and UnitLevel("player")) or 1) >= 40 and 60 or 0)
  o.ring = tonumber(o.ring) or 10              -- a spot's ring on the minimap, in pixels (Settings > Bar & minimap)
  if o.onMap == nil then o.onMap = true end     -- where the active route is drawn (Routes page tick boxes)
  if o.onMini == nil then o.onMini = true end
  if type(o.off) ~= "table" then o.off = {} end  -- ores and herbs left out of routes, by name
  return o
end
GF.RouteOpt = Opt
GF.ROUTE_SPEEDS = SPEEDS

-- ===== Skills =====
-- your Mining and Herbalism skill (nil when you do not have it); /gfc route skill can set them by hand
function GF.RouteSkill(kind)
  local o = Opt()
  if o.skill and o.skill[kind] then return o.skill[kind] end
  local want = kind == "m" and "mining" or kind == "f" and "fishing" or "herbalism"
  -- the Professions page's reading: it also finds skills under a closed header, or seen in a profession window
  if GF.ProfSkills then
    local s = GF.ProfSkills()[want]
    return s and s[1] or nil
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local ok, n = pcall(GetNumSkillLines)
    for i = 1, (ok and tonumber(n) or 0) do
      local okI, name, header, _, rank = pcall(GetSkillLineInfo, i)
      name = okI and Readable(name)
      if type(name) == "string" and not header and name:lower() == want then return tonumber(Readable(rank)) end
    end
  end
  return nil
end
function GF.RouteSetSkill(kind, n)
  local o = Opt()
  o.skill = o.skill or {}
  o.skill[kind] = tonumber(n)
  GF.RouteCacheClear()
end

-- ===== Data =====
-- every type: the herbs and ores of Data/Nodes.lua, then the fishing pools of Data/Fish.lua (kind "f"), as
-- { name, kind, skill, main item, how many a node (catches a pool), "item:count x1000,..." (all it gives), money = copper }
local TYPES, FISH_BASE
local function Types()
  if TYPES then return TYPES end
  TYPES = {}
  for i, t in ipairs(D().NODETYPE or {}) do TYPES[i] = t end
  FISH_BASE = #TYPES
  for _, f in ipairs(D().FISHTYPE or {}) do TYPES[#TYPES + 1] = { f[1], "f", 0, f[2], f[3], f[4], money = f[5] } end
  return TYPES
end
GF.RouteTypes = Types

local spotCache = {}
local function Parse(raw, out, base)
  if type(raw) ~= "string" then return end
  for x, y, up, t in raw:gmatch("(%d+),(%d+),([%d%.]+),([%d%.]+)") do
    local types, ups, sum = {}, {}, 0
    for v in t:gmatch("%d+") do types[#types + 1] = tonumber(v) + base end
    for v in up:gmatch("%d+") do ups[#ups + 1] = tonumber(v) / 1000; sum = sum + ups[#ups] end
    out[#out + 1] = { x = tonumber(x) / 100, y = tonumber(y) / 100, up = math.min(1, sum), types = types, ups = ups }
  end
end
-- a zone's spots: { x, y (map percent), up (0-1, how often something is there), types = { index, ... }, ups = { how
-- often each of them is there, same order } }
function GF.RouteSpots(map)
  if spotCache[map] then return spotCache[map] end
  Types()
  local out = {}
  Parse(D().NODES and D().NODES[map], out, 0)
  Parse(D().FISH and D().FISH[map], out, FISH_BASE)
  spotCache[map] = out
  return out
end
function GF.RouteType(i) return Types()[i] end
function GF.RouteZoneYards(map)
  local z = D().ZONEYARDS and D().ZONEYARDS[map]
  if z then return z[1], z[2] end
  if GF.WhereMapYards then return GF.WhereMapYards(map) end
  return 3000, 2000
end

-- ===== Which ores and herbs =====
-- The Routes page's "Ores" / "Herbs" list: tick only the ones you want (only Mithril and Truesilver, say). An ooze
-- covered vein, and the small ones of the starting zones, count as the plain one. Kept by name in db.routes.off, so it survives a data update.
function GF.RouteGroupName(i)
  local t = GF.RouteType(i)
  return t and (t[1]:gsub("^Ooze Covered ", ""):gsub("^Poor ", ""):gsub("^Wilted ", ""):gsub("^Stunted ", ""):gsub("^Large Chunk", "Chunk")) or nil
end
function GF.RouteGroupOn(name) return not Opt().off[name] end
function GF.RouteSetGroup(name, on)
  Opt().off[name] = (not on) and true or nil
  GF.RouteCacheClear()
end
-- the groups of a kind, lowest skill first: { { name, kind, skill }, ... }
function GF.RouteGroups(kind)
  local out, seen = {}, {}
  for i, t in ipairs(Types()) do
    local name = GF.RouteGroupName(i)
    if (kind == t[2] or (kind == "both" and t[2] ~= "f")) and not seen[name] then
      seen[name] = true
      out[#out + 1] = { name = name, kind = t[2], skill = t[3] }
    end
  end
  table.sort(out, function(a, b) if a.kind ~= b.kind then return a.kind > b.kind end; if a.skill ~= b.skill then return a.skill < b.skill end; return a.name < b.name end)
  return out
end
-- "all", or how many of the kind's groups are ticked
function GF.RouteGroupsLabel(kind)
  local g, on = GF.RouteGroups(kind), 0
  for _, x in ipairs(g) do if GF.RouteGroupOn(x.name) then on = on + 1 end end
  return on == #g and "all" or (on .. " of " .. #g), on
end

-- which node types count: the kind picked (m, h or both), your skill in it, and the ores/herbs ticked
local function Allowed(kind)
  local ok = {}
  local sm, sh = GF.RouteSkill("m"), GF.RouteSkill("h")
  local off = Opt().off
  for i, t in ipairs(Types()) do
    local k, need = t[2], t[3]
    local skill = (k == "m") and sm or (k == "h") and sh or nil
    if (kind == k or (kind == "both" and k ~= "f")) and (skill == nil or skill >= need) and not off[GF.RouteGroupName(i)] then ok[i] = true end
  end
  return ok
end
-- copper a node (or a whole fishing pool) gives: everything in its loot (ore plus stone and gems, herb plus its
-- extras, a pool's fish, junk, trunks and their money), at Auctionator prices. The loot lists say what one mine (one
-- catch) gives; a node's count (t[5]) says how many ores a whole node gives, so the extras scale with it.
local valueCache = {}
local function Loot(t)
  if t.loot then return t.loot end
  t.loot = {}
  for it, n in (t[6] or ""):gmatch("(%d+):(%d+)") do t.loot[#t.loot + 1] = { tonumber(it), tonumber(n) / 1000 } end
  return t.loot
end
local function TypeValue(i)
  if valueCache[i] then return valueCache[i] end
  local t = GF.RouteType(i)
  if not t then return 0 end
  local price = function(id) return (GF.WhereItemValue and GF.WhereItemValue(id)) or 0 end
  local loot, v = Loot(t), 0
  if #loot == 0 then
    v = price(t[4]) * (t[5] or 1)
  else
    local scale = t[5] or 1
    if t[2] ~= "f" then
      local main = 0
      for _, e in ipairs(loot) do if e[1] == t[4] then main = e[2] end end
      scale = main > 0 and (t[5] or 1) / main or 1
    end
    for _, e in ipairs(loot) do v = v + price(e[1]) * e[2] * scale end
    v = v + (t.money or 0) * scale
  end
  valueCache[i] = v
  return v
end
GF.RouteTypeValue = TypeValue
-- seconds spent at one node of a type: a quick gather, every mine of a vein, or every catch of a pool
local function Gather(i)
  local t = GF.RouteType(i)
  if t and t[2] == "f" then return (t[5] or 4) * CATCH end
  if t and t[2] == "m" then    -- a vein is mined until it is gone: its ore over what one mine gives
    for _, e in ipairs(Loot(t)) do
      if e[1] == t[4] and e[2] > 0 then return GATHER + MINE * math.max(0, (t[5] or 1) / e[2] - 1) end
    end
  end
  return GATHER
end
function GF.RouteGatherUnits(i) return Gather(i) / GATHER end    -- the same in quick gathers, for GF.RouteLapTime

-- ===== The loop =====
local function Dist(a, b, w, h) local dx, dy = (a.x - b.x) / 100 * w, (a.y - b.y) / 100 * h; return math.sqrt(dx * dx + dy * dy) end
-- nearest neighbour from the first spot, then (when polish) 2-opt until nothing gets shorter
-- 1.10.5: the same loop, worked out faster (a big zone took most of a second): the distances are written out in place
-- of a call each, the nearest spot is compared on the square of its distance (the same spot wins), and the spots
-- already taken are marked instead of being removed from a list. The route it gives is the same as before.
-- the nearest spot not taken yet, for the nearest-neighbour start. Spots are put in a grid so only the cells near the
-- last spot are looked at; the nearest is the same one the full search finds (on a tie, the spot listed first).
local function Nearest(pts, n, w, h)
  local route = { pts[1] }
  local m = math.min(w, h) / 100
  if n < 48 or not (m > 0) then
    local used, last = {}, pts[1]
    for k = 2, n do
      local lx, ly = last.x, last.y
      local bi, bd = nil, math.huge
      for i = 2, n do
        if not used[i] then
          local p = pts[i]
          local dx, dy = (lx - p.x) / 100 * w, (ly - p.y) / 100 * h
          local d = dx * dx + dy * dy
          if d < bd or not bi then bi, bd = i, d end
        end
      end
      used[bi] = true
      last = pts[bi]
      route[k] = last
    end
    return route
  end
  local floor = math.floor
  local cs = 100 / math.ceil(math.sqrt(n / 2))          -- about two spots a cell
  local cells, cx0, cx1, cy0, cy1 = {}, math.huge, -math.huge, math.huge, -math.huge
  for i = 2, n do
    local p = pts[i]
    local cx, cy = floor(p.x / cs), floor(p.y / cs)
    local key = cx * 65536 + cy
    local c = cells[key]
    if not c then c = {}; cells[key] = c end
    c[#c + 1] = i
    if cx < cx0 then cx0 = cx end; if cx > cx1 then cx1 = cx end
    if cy < cy0 then cy0 = cy end; if cy > cy1 then cy1 = cy end
  end
  local last = pts[1]
  local lx, ly, bi, bd, bc, bj
  local function look(cx, cy)
      local c = cells[cx * 65536 + cy]
      if not c then return end
      for j = 1, #c do
        local i = c[j]
        local p = pts[i]
        local dx, dy = (lx - p.x) / 100 * w, (ly - p.y) / 100 * h
        local d = dx * dx + dy * dy
      if not bi or d < bd or (d == bd and i < bi) then bi, bd, bc, bj = i, d, c, j end
    end
  end
  for k = 2, n do
    lx, ly = last.x, last.y
    local qx, qy = floor(lx / cs), floor(ly / cs)
    bi, bd, bc, bj = nil, math.huge, nil, nil
    local r = 0
    local far = math.max(qx - cx0, cx1 - qx, qy - cy0, cy1 - qy)
    while true do
      if r == 0 then look(qx, qy)
      else
        for x = qx - r, qx + r do look(x, qy - r); look(x, qy + r) end
        for y = qy - r + 1, qy + r - 1 do look(qx - r, y); look(qx + r, y) end
      end
      -- every spot in the next ring is more than r cells away: stop once that is farther than the best found
      if r >= far then break end
      if bi then local lb = r * cs * m; if lb * lb > bd * 1.000001 + 1e-9 then break end end
      r = r + 1
    end
    bc[bj] = bc[#bc]; bc[#bc] = nil
    last = pts[bi]
    route[k] = last
  end
  return route
end

function GF.RouteLoop(pts, w, h, polish)
  local n = #pts
  if n < 2 then return pts, 0 end
  local route = Nearest(pts, n, w, h)
  if polish then
    local sqrt = math.sqrt
    local function D(p, q) local dx, dy = (p.x - q.x) / 100 * w, (p.y - q.y) / 100 * h; return sqrt(dx * dx + dy * dy) end
    -- E[k]: the length of the edge from route[k] to the spot after it, kept up to date as the loop changes
    local E = {}
    for k = 1, n do E[k] = D(route[k], route[(k % n) + 1]) end
    local improved, passes = true, 0
    local maxPasses = (n > 400 and 3) or (n > 200 and 8) or 25   -- big zones: a few passes keep a click quick
    while improved and passes < maxPasses do
      improved, passes = false, passes + 1
      for i = 2, n - 1 do
        local a = route[i - 1]
        local ax, ay = a.x, a.y
        for j = i + 1, n do
          -- swap the edges a-b and c-d for a-c and b-d when that is shorter. A pair whose a-c alone is already too
          -- long is passed over before the other square roots (it could never be shorter).
          local rhs = E[i - 1] + E[j] - 0.01
          if rhs > 0 then
            local c = route[j]
            local dx, dy = (ax - c.x) / 100 * w, (ay - c.y) / 100 * h
            local ac2 = dx * dx + dy * dy
            if ac2 <= rhs * rhs * 1.000001 then
              local ac = sqrt(ac2)
              if ac < rhs then
                local b, d = route[i], route[(j % n) + 1]
                local bd = D(b, d)
                if ac + bd < rhs then
                  local lo, hi = i, j
                  while lo < hi do route[lo], route[hi] = route[hi], route[lo]; lo, hi = lo + 1, hi - 1 end
                  -- the edges inside the reversed part keep their lengths, in the other order
                  lo, hi = i, j - 1
                  while lo < hi do E[lo], E[hi] = E[hi], E[lo]; lo, hi = lo + 1, hi - 1 end
                  E[i - 1], E[j] = ac, bd
                  improved = true
                end
              end
            end
          end
        end
      end
    end
  end
  local len = 0
  for i = 1, n do len = len + Dist(route[i], route[(i % n) + 1], w, h) end
  return route, len
end

-- seconds a lap takes at a speed (percent faster than running)
function GF.RouteLapTime(len, nodes, speed)
  return len / (RUN * (1 + (speed or 0) / 100)) + (nodes or 0) * GATHER
end

-- one zone with the current choice: { map, zone, spots (picked ones), len, nodes (expected a lap), value (copper a lap) }
local cache, cacheSig = {}, nil
function GF.RouteCacheClear() cache, cacheSig, valueCache = {}, nil, {} end
local function OffSig()
  local t = {}
  for k in pairs(Opt().off) do t[#t + 1] = k end
  table.sort(t)
  return table.concat(t, ",")
end
local function Sig(kind) return OffSig() .. ":" .. kind .. ":" .. tostring(GF.RouteSkill("m")) .. ":" .. tostring(GF.RouteSkill("h")) .. ":" .. tostring(GF.FarmPriceMode and GF.FarmPriceMode()) end

function GF.RouteZone(map, kind, polish)
  kind = kind or Opt().kind
  local sig = Sig(kind)
  if sig ~= cacheSig then cache, cacheSig, valueCache = {}, sig, {} end
  local c = cache[map]
  if c and (c.polished or not polish) then return c end
  local ok = Allowed(kind)
  local picked, nodes, value, up = {}, 0, 0, 0
  for _, s in ipairs(GF.RouteSpots(map)) do
    -- only what you want (and can gather) counts, in gold and in time spent gathering, each by how often it is there;
    -- a spot that is rarely what you want still costs the run to it
    local any = false
    for k, t in ipairs(s.types) do
      if ok[t] then
        local u = s.ups[k] or 0
        any = true
        nodes = nodes + u * Gather(t) / GATHER    -- in quick-gather units: a pool counts as its catches
        up = up + u
        value = value + u * TypeValue(t)
      end
    end
    if any then picked[#picked + 1] = s end
  end
  local w, h = GF.RouteZoneYards(map)
  local route, len = GF.RouteLoop(picked, w, h, polish)
  c = { map = map, zone = GF.WhereZoneName and GF.WhereZoneName(map) or tostring(map), spots = route, len = len, nodes = nodes,
        value = value, up = up, kind = kind, count = #route, polished = polish and true or false }
  cache[map] = c
  return c
end

-- gold an hour of a zone at a speed
function GF.RoutePerHour(z, speed)
  local t = GF.RouteLapTime(z.len, z.nodes, speed or Opt().speed)
  if t <= 0 then return 0 end
  return z.value / t * 3600
end

-- every zone with spots for the choice, best gold an hour first
function GF.RouteZones(kind)
  kind = kind or Opt().kind
  local out = {}
  local maps = {}
  for map in pairs(D().NODES or {}) do maps[map] = true end
  for map in pairs(D().FISH or {}) do maps[map] = true end
  for map in pairs(maps) do
    local z = GF.RouteZone(map, kind, false)
    if z.count >= 3 then out[#out + 1] = z end
  end
  local sp = Opt().speed
  table.sort(out, function(a, b)
    local va, vb = GF.RoutePerHour(a, sp), GF.RoutePerHour(b, sp)
    if va ~= vb then return va > vb end
    return a.map < b.map
  end)
  return out
end

function GF.RouteClock(sec)
  sec = math.floor((sec or 0) + 0.5)
  if sec >= 3600 then return ("%dh %02dm"):format(math.floor(sec / 3600), math.floor(sec / 60) % 60) end
  return ("%d min"):format(math.max(1, math.floor(sec / 60 + 0.5)))
end
function GF.RouteSpeedLabel(s) return s == 0 and "On foot" or ("%d%% speed"):format(s) end

-- ===== The active route =====
-- db.routes.active = { map, kind, pts = { {x, y}, ... }, at (index of the next spot), lap }
-- built: the spot data it was made from. A route saved with older spots is put away (it would lead to spots that moved).
function GF.RouteActive()
  local a = Opt().active
  if not (type(a) == "table" and a.pts and #a.pts > 0) then return nil end
  if a.built ~= D().NODEBUILT then
    Opt().active = nil
    if GF.Print then GF.Print(("The spots are now WoW Forever's: start your %s route again (Menu > Routes)."):format(GF.WhereZoneName and GF.WhereZoneName(a.map) or "")) end
    return nil
  end
  return a
end

local function PlayerXY(map)
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  if Readable(C_Map.GetBestMapForUnit("player")) ~= map then return nil end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return nil end
  local x, y = pos:GetXY()
  -- secret (combat, instances) or unknown: no position, nothing drawn. Only issecretvalue is asked here: a plain
  -- number is always usable, and a stricter test could hide the route all the time on some clients.
  if issecretvalue and ((select(2, pcall(issecretvalue, x)) == true) or (select(2, pcall(issecretvalue, y)) == true)) then return nil end
  if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
  return x * 100, y * 100
end

function GF.RouteStart(map, kind)
  local z = GF.RouteZone(map, kind, true)
  if not z or z.count == 0 then return nil end
  local pts = {}
  for i, s in ipairs(z.spots) do pts[i] = { math.floor(s.x * 100 + 0.5) / 100, math.floor(s.y * 100 + 0.5) / 100, s.types[1] } end
  local a = { map = map, kind = kind or Opt().kind, pts = pts, at = 1, lap = 1, built = D().NODEBUILT }
  -- start at the spot nearest to you when you are in that zone
  local px, py = PlayerXY(map)
  if px then
    local w, h = GF.RouteZoneYards(map)
    local bd = math.huge
    for i, p in ipairs(pts) do
      local d = Dist({ x = px, y = py }, { x = p[1], y = p[2] }, w, h)
      if d < bd then a.at, bd = i, d end
    end
  end
  a.first = a.at
  Opt().active = a
  if GF.FarmRunning and not GF.FarmRunning() and GF.FarmStart then GF.FarmStart() end
  local b = GF.FarmBar and GF.FarmBar()
  if b and not b:IsShown() and GF.FarmToggle then GF.FarmToggle() end
  GF.RouteDrawRefresh()
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
  if GF.Print then GF.Print(("Route: %s, %d spots, about %s a lap at %s."):format(z.zone, z.count,
    GF.RouteClock(GF.RouteLapTime(z.len, z.nodes, Opt().speed)), GF.RouteSpeedLabel(Opt().speed):lower())) end
  return a
end
function GF.RouteStop()
  Opt().active = nil
  GF.RouteDrawRefresh()
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
end
function GF.RouteNext()
  local a = GF.RouteActive()
  if not a then return end
  a.at = a.at % #a.pts + 1
  if a.at == a.first then a.lap = (a.lap or 1) + 1 end
  if GF.FarmBarRefresh then GF.FarmBarRefresh() end
end
-- close to the next spot: on to the one after
function GF.RouteTick()
  local a = GF.RouteActive()
  if not a then return end
  local px, py = PlayerXY(a.map)
  if not px then return end
  local p = a.pts[a.at]
  local w, h = GF.RouteZoneYards(a.map)
  if Dist({ x = px, y = py }, { x = p[1], y = p[2] }, w, h) < REACH then GF.RouteNext() end
end
function GF.RouteBarText()
  local a = GF.RouteActive()
  if not a then return nil end
  return ("|cff7fd0ffNode %d/%d|r"):format(a.at, #a.pts)
end

-- ===== Drawing: the world map and the minimap =====
local function Paint(t, r, g, b, al) if t.SetColorTexture then t:SetColorTexture(r, g, b, al) else t:SetTexture(r, g, b, al) end end
local function NewLine(parent)
  local l
  if parent.CreateLine then
    l = parent:CreateLine(nil, "ARTWORK")
    if l.SetThickness then l:SetThickness(2) end
  else
    l = parent:CreateTexture(nil, "ARTWORK")
  end
  Paint(l, 1, 0.82, 0, 0.85)
  return l
end
local function SetLine(l, parent, x1, y1, x2, y2, anchor)
  if l.SetStartPoint then
    l:SetStartPoint(anchor, parent, x1, y1); l:SetEndPoint(anchor, parent, x2, y2)
  else   -- no lines in this client: a dot halfway
    l:SetSize(3, 3); l:ClearAllPoints(); l:SetPoint("CENTER", parent, anchor, (x1 + x2) / 2, (y1 + y2) / 2)
  end
  l:Show()
end
local KIND_COLOR = { m = { 0.5, 0.82, 1 }, h = { 0.25, 1, 0.25 }, f = { 1, 0.7, 0.2 } }
-- a spot is a hollow ring (Media\Ring.tga), so the game's own Find Minerals / Find Herbs dot shows inside it when a
-- node is really up; the next spot gets a second, green ring around it
local RING = "Interface\\AddOns\\GoldFarmCalc\\Media\\Ring"
local function NewDot(parent, size)
  local d = CreateFrame("Frame", nil, parent)
  d:SetSize(size, size)
  d.tex = d:CreateTexture(nil, "OVERLAY"); d.tex:SetAllPoints(d); d.tex:SetTexture(RING)
  d.ring = d:CreateTexture(nil, "OVERLAY", nil, 1); d.ring:SetPoint("CENTER"); d.ring:SetSize(size * 1.5, size * 1.5)
  d.ring:SetTexture(RING); d.ring:SetVertexColor(0.25, 1, 0.25, 1); d.ring:Hide()
  return d
end
function GF.RouteDotSize(size, d) d:SetSize(size, size); d.ring:SetSize(size * 1.5, size * 1.5) end
local function ColorDot(d, typeIndex, next)
  local t = GF.RouteType(typeIndex)
  local c = KIND_COLOR[(t and t[2]) or "m"]
  d.tex:SetVertexColor(c[1], c[2], c[3], 1)
  if next then d.ring:Show() else d.ring:Hide() end
end
-- a segment shortened by gap at both ends, so it stops at the rings instead of crossing the dot inside; nil if too short
local function Trim(x1, y1, x2, y2, gap)
  local dx, dy = x2 - x1, y2 - y1
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= gap * 2 then return nil end
  local k = gap / len
  return x1 + dx * k, y1 + dy * k, x2 - dx * k, y2 - dy * k
end
GF.RouteTrim = Trim

local world = { lines = {}, dots = {} }
local mini = { lines = {}, dots = {} }
local lastErr
function GF.RouteNoteError(err) lastErr = tostring(err) end

local function WorldRefresh(a)
  local wm = rawget(_G, "WorldMapFrame")
  local nl, nd = 0, 0
  if a and Opt().onMap and type(wm) == "table" and wm.IsShown and wm:IsShown() then
    local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
    if canvas and wm.GetMapID and wm:GetMapID() == a.map then
      if not world.f or world.f:GetParent() ~= canvas then
        world.f = world.f or CreateFrame("Frame", "GoldFarmCalcRouteMap", canvas)
        world.f:SetParent(canvas); world.f:SetAllPoints(canvas); world.pts = nil
        GF.MapLayerTop(world.f, canvas, true)
      end
      GF.MapLayerTop(world.f, canvas)
      local cw, ch = canvas:GetWidth() or 0, canvas:GetHeight() or 0
      local sc = (canvas.GetScale and canvas:GetScale()) or 1
      -- 1.10.5: the map does not move under the drawing 20 times a second: draw it again only when something changed
      local w = world
      if w.f:IsShown() and w.pts == a.pts and w.at == a.at and w.cw == cw and w.ch == ch and w.sc == sc and w.n == #a.pts then
        return
      end
      w.pts, w.at, w.cw, w.ch, w.sc, w.n = a.pts, a.at, cw, ch, sc, #a.pts
      world.f:Show()
      local n = math.min(#a.pts, MAX_MAP)
      for i = 1, n do
        local p, q = a.pts[i], a.pts[(i % #a.pts) + 1]
        local tx1, ty1, tx2, ty2 = Trim(p[1] / 100 * cw, -p[2] / 100 * ch, q[1] / 100 * cw, -q[2] / 100 * ch, 6 / sc)
        if tx1 then
          nl = nl + 1
          local l = world.lines[nl] or NewLine(world.f); world.lines[nl] = l
          if l.SetThickness then l:SetThickness(2.5 / sc) end
          SetLine(l, world.f, tx1, ty1, tx2, ty2, "TOPLEFT")
        end
        nd = nd + 1
        local d = world.dots[nd] or NewDot(world.f, 12); world.dots[nd] = d
        GF.RouteDotSize(12 / sc, d)
        ColorDot(d, p[3], i == a.at)
        d:ClearAllPoints(); d:SetPoint("CENTER", world.f, "TOPLEFT", p[1] / 100 * cw, -p[2] / 100 * ch); d:Show()
      end
    end
  end
  if world.f and nl == 0 and nd == 0 then world.f:Hide(); world.pts = nil end
  for i = nl + 1, #world.lines do world.lines[i]:Hide() end
  for i = nd + 1, #world.dots do world.dots[i]:Hide() end
end

-- a segment cut to the minimap: the part inside the circle (or the square), or nil
local function Clip(x1, y1, x2, y2, r, square)
  if square then
    local t0, t1 = 0, 1
    local dx, dy = x2 - x1, y2 - y1
    for _, e in ipairs({ { -dx, x1 + r }, { dx, r - x1 }, { -dy, y1 + r }, { dy, r - y1 } }) do
      local p, q = e[1], e[2]
      if p == 0 then if q < 0 then return nil end
      else
        local t = q / p
        if p < 0 then if t > t1 then return nil elseif t > t0 then t0 = t end
        else if t < t0 then return nil elseif t < t1 then t1 = t end end
      end
    end
    return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
  end
  local dx, dy = x2 - x1, y2 - y1
  local A = dx * dx + dy * dy
  if A == 0 then return nil end
  local B = 2 * (x1 * dx + y1 * dy)
  local C = x1 * x1 + y1 * y1 - r * r
  local disc = B * B - 4 * A * C
  if disc < 0 then return nil end
  local s = math.sqrt(disc)
  local t0, t1 = math.max(0, (-B - s) / (2 * A)), math.min(1, (-B + s) / (2 * A))
  if t0 >= t1 then return nil end
  return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end
GF.RouteClip = Clip

local OUT_YARDS = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 }
local IN_YARDS = { [0] = 300, 240, 180, 120, 80, 50 }
local function MiniRefresh(a)
  local mm = rawget(_G, "Minimap")
  if not (type(mm) == "table" and mm.GetWidth) then return end
  if not mini.f then
    mini.f = CreateFrame("Frame", "GoldFarmCalcRouteMini", mm)
    mini.f:SetAllPoints(mm)
    if mini.f.SetFrameLevel and mm.GetFrameLevel then mini.f:SetFrameLevel((mm:GetFrameLevel() or 1) + 4) end
  end
  local nl, nd = 0, 0
  local px, py
  if a and Opt().onMini then px, py = PlayerXY(a.map) end
  if px then
    local w, h = GF.RouteZoneYards(a.map)
    local zoom = (mm.GetZoom and mm:GetZoom()) or 0
    local yards = ((IsIndoors and IsIndoors()) and IN_YARDS or OUT_YARDS)[zoom] or OUT_YARDS[0]
    local radius = (mm:GetWidth() or 140) / 2
    local facing = (GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()) or nil
    if type(facing) ~= "number" or (issecretvalue and select(2, pcall(issecretvalue, facing)) == true) then facing = nil end
    local shape = rawget(_G, "GetMinimapShape")
    local square = type(shape) == "function" and select(2, pcall(shape)) == "SQUARE"
    -- 1.10.5: standing still (gathering, fighting), nothing on the minimap moves: it is not drawn again
    local m, ring = mini, Opt().ring
    if mini.f:IsShown() and m.pts == a.pts and m.at == a.at and m.px == px and m.py == py and m.zoom == zoom and m.yards == yards
      and m.radius == radius and m.facing == facing and m.square == square and m.ring == ring and m.n == #a.pts then return end
    m.pts, m.at, m.px, m.py, m.zoom, m.yards, m.radius, m.facing, m.square, m.ring, m.n = a.pts, a.at, px, py, zoom, yards, radius, facing, square, ring, #a.pts
    mini.f:Show()
    local k = (radius * 2) / yards
    local c, s = 1, 0
    if facing then c, s = math.cos(facing), math.sin(facing) end
    local function XY(p)
      local sx, sy = (p[1] - px) / 100 * w * k, (py - p[2]) / 100 * h * k
      if facing then sx, sy = sx * c + sy * s, -sx * s + sy * c end
      return sx, sy
    end
    local function One(i, p)
      local q = a.pts[(i % #a.pts) + 1]
      local x1, y1 = XY(p)
      local x2, y2 = XY(q)
      local tx1, ty1, tx2, ty2 = Trim(x1, y1, x2, y2, Opt().ring / 2)
      if tx1 and nl < MAX_MINI then
        local cx1, cy1, cx2, cy2 = Clip(tx1, ty1, tx2, ty2, radius - 2, square)
        if cx1 then
          nl = nl + 1
          local l = mini.lines[nl] or NewLine(mini.f); mini.lines[nl] = l
          SetLine(l, mini.f, cx1, cy1, cx2, cy2, "CENTER")
        end
      end
      local inside = square and math.max(math.abs(x1), math.abs(y1)) <= radius - 3 or (x1 * x1 + y1 * y1) <= (radius - 3) ^ 2
      if inside and nd < MAX_MINI then
        nd = nd + 1
        local d = mini.dots[nd] or NewDot(mini.f, Opt().ring); mini.dots[nd] = d
        GF.RouteDotSize(Opt().ring, d)
        ColorDot(d, p[3], i == a.at)
        d:ClearAllPoints(); d:SetPoint("CENTER", mini.f, "CENTER", x1, y1); d:Show()
      end
    end
    -- one spot that cannot be drawn must not take the whole route off the minimap
    for i, p in ipairs(a.pts) do
      local ok, err = pcall(One, i, p)
      if not ok then GF.RouteNoteError(err) end
    end
  else
    mini.f:Hide(); mini.pts = nil
  end
  for i = nl + 1, #mini.lines do mini.lines[i]:Hide() end
  for i = nd + 1, #mini.dots do mini.dots[i]:Hide() end
end

-- a small drawing of a zone's loop in a frame (the Routes page): lines and dots, fitted to w x h pixels
function GF.RouteDrawPreview(f, z, w, h)
  f.lines, f.dots = f.lines or {}, f.dots or {}
  local nl, nd = 0, 0
  local pts = z and z.spots or {}
  for i, s in ipairs(pts) do
    if i > MAX_MAP then break end
    local q = pts[(i % #pts) + 1]
    nl = nl + 1
    local l = f.lines[nl] or NewLine(f); f.lines[nl] = l
    if l.SetThickness then l:SetThickness(1.5) end
    SetLine(l, f, s.x / 100 * w, -s.y / 100 * h, q.x / 100 * w, -q.y / 100 * h, "TOPLEFT")
    nd = nd + 1
    local d = f.dots[nd] or NewDot(f, 5); f.dots[nd] = d
    ColorDot(d, s.types[1], false)
    d:ClearAllPoints(); d:SetPoint("CENTER", f, "TOPLEFT", s.x / 100 * w, -s.y / 100 * h); d:Show()
  end
  for i = nl + 1, #f.lines do f.lines[i]:Hide() end
  for i = nd + 1, #f.dots do f.dots[i]:Hide() end
  return nl
end

-- the loop of the zone picked on the Routes page, drawn on the world map before you start it: while the menu is open,
-- and after Show on map until the map closes
local preview
function GF.RoutePreview(z, sticky)
  if not z then preview = nil; return end
  local pts = {}
  for i, s in ipairs(z.spots or {}) do pts[i] = { s.x, s.y, s.types[1] } end
  preview = { map = z.map, pts = pts, at = 0, sticky = sticky or (preview and preview.map == z.map and preview.sticky) }
end
function GF.RoutePreviewed() return preview end
local function WorldRoute()
  local a = GF.RouteActive()
  if a then return a end
  if not preview then return nil end
  local menu = GF.MenuFrame and GF.MenuFrame()
  if preview.sticky or (menu and menu:IsShown() and GF.MenuPage and GF.MenuPage() == "routes") then return preview end
end

-- a drawing that failed half way must not stay frozen where it was: take the whole layer off instead
local function Wipe(layer)
  layer.pts = nil
  if layer.f then layer.f:Hide() end
  for _, l in ipairs(layer.lines) do l:Hide() end
  for _, d in ipairs(layer.dots) do d:Hide() end
end
local function Safe(fn, layer, arg)
  local ok, err = pcall(fn, arg)
  if not ok then
    pcall(Wipe, layer)
    lastErr = tostring(err)
  end
end
function GF.RouteLastError() return lastErr end

local hooked
function GF.RouteDrawRefresh()
  local a = GF.RouteActive()
  Safe(MiniRefresh, mini, a)
  Safe(WorldRefresh, world, WorldRoute())
  local wm = rawget(_G, "WorldMapFrame")
  if not hooked and type(wm) == "table" and wm.HookScript then
    hooked = true
    wm:HookScript("OnHide", function() if preview then preview.sticky = nil end end)
  end
end

-- /gfc route debug: what the world map drawing sees (for Leatrix Maps and other map addons)
function GF.RouteDebug()
  local P = GF.Print
  local wm = rawget(_G, "WorldMapFrame")
  local a, w = GF.RouteActive(), WorldRoute()
  P(("Route: active %s, preview %s, drawn on the map: %s (map %s, %d spots)."):format(a and GF.WhereZoneName(a.map) or "no",
    preview and GF.WhereZoneName(preview.map) or "no", w and (w == a and "the route" or "the preview") or "nothing", w and w.map or "-", w and #w.pts or 0))
  P(("Options: on the world map %s, on the minimap %s."):format(tostring(Opt().onMap), tostring(Opt().onMini)))
  if lastErr then P("Last drawing error: " .. lastErr) end
  if type(wm) ~= "table" then P("WorldMapFrame: missing."); return end
  local canvas = (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
  P(("WorldMapFrame: shown %s, map %s, canvas %s %sx%s scale %s, lines %s."):format(tostring(wm:IsShown()), tostring(wm.GetMapID and wm:GetMapID()),
    canvas and "found" or "MISSING", canvas and math.floor(canvas:GetWidth() or 0) or "-", canvas and math.floor(canvas:GetHeight() or 0) or "-",
    canvas and canvas.GetScale and ("%.2f"):format(canvas:GetScale()) or "-", (canvas and canvas.CreateLine) and "yes" or "no (dots)"))
  local nl, nd = 0, 0
  for _, l in ipairs(world.lines) do if l:IsShown() then nl = nl + 1 end end
  for _, d in ipairs(world.dots) do if d:IsShown() then nd = nd + 1 end end
  P(("Drawn on the map: %d lines, %d rings%s."):format(nl, nd, world.f and (", layer " .. tostring(world.f:IsShown() and "shown" or "hidden") ..
    ", level " .. tostring(world.f.GetFrameLevel and world.f:GetFrameLevel())) or ", no layer yet"))
end
function GF.RouteDrawn() return mini, world end

function GF.RouteShowMap(map, kind)
  local a = GF.RouteActive()
  if map and not (a and a.map == map) then GF.RoutePreview(GF.RouteZone(map, kind, true), true) end
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return end
  if not wm:IsShown() then if ToggleWorldMap then pcall(ToggleWorldMap) else wm:Show() end end
  if wm.SetMapID and map then pcall(wm.SetMapID, wm, map) end
  GF.RouteDrawRefresh()
end

function GF.RouteCommand(arg)
  arg = (arg or ""):lower()
  local kind, n = arg:match("^skill%s+(%a+)%s+(%d+)$")
  if kind then
    kind = (kind:sub(1, 1) == "h") and "h" or (kind:sub(1, 1) == "f") and "f" or "m"
    GF.RouteSetSkill(kind, n)
    GF.Print(("%s skill set to %s for the routes."):format(kind == "h" and "Herbalism" or kind == "f" and "Fishing" or "Mining", n))
  elseif arg == "stop" then GF.RouteStop(); GF.Print("Route stopped.")
  elseif arg == "skip" or arg == "next" then GF.RouteNext()
  elseif arg == "debug" then GF.RouteDebug()
  else GF.MenuToggle("routes") end
end

do
  local f, acc = CreateFrame("Frame"), 0
  f:SetScript("OnUpdate", function(_, dt)
    acc = acc + (dt or 0)
    if acc < 0.05 then return end
    acc = 0
    if GF.RouteActive() then pcall(GF.RouteTick); GF.RouteDrawRefresh()
    elseif preview or (mini.f and mini.f:IsShown()) or (world.f and world.f:IsShown()) then GF.RouteDrawRefresh() end
  end)
end
