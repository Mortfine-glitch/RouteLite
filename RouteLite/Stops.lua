-- Where things are: positions of quest objectives and turn-in NPCs, read from QuestieDB.
-- Shapes (checked in game): Quest.objectives(id) -> { [1] = {{npcId,...}}, ... }, Quest.finishedBy(id) -> { [1] = {npcId,...} },
-- Npc.spawns(npcId) -> { [areaId] = {{x,y},...} } with x,y on a 0-100 scale.
-- Assumed by analogy (same entity surface in QuestieDB): [2] = objects, [3] = items, Object.spawns, Item.npcDrops / objectDrops.
-- /rlite spots <quest> shows what was resolved.
local _, RL = ...

local MAX_CANDS, MAX_RAW = 12, 400
local spotCache, turnCache = {}, {}

local anyCacheRef
function RL.StopsClearCache() spotCache, turnCache = {}, {}; if RL.QuestSpotsEachReset then RL.QuestSpotsEachReset() end; if anyCacheRef then for k in pairs(anyCacheRef) do anyCacheRef[k] = nil end end end

local function Call(tbl, fname, ...)
  local f = tbl and tbl[fname]
  if not f then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end

-- Spawn points that lie on the given map
local function Pts(spawns, map, out)
  if type(spawns) ~= "table" then return end
  for areaId, pts in pairs(spawns) do
    if RL.AREA_TO_MAP and RL.AREA_TO_MAP[areaId] == map and type(pts) == "table" then
      for _, p in ipairs(pts) do
        if #out >= MAX_RAW then return end
        if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) and p[1] >= 0 then out[#out + 1] = { p[1], p[2] } end
      end
    end
  end
end

-- Keeps a handful of evenly spread points: enough to find the nearest one, cheap to plan with.
local function Thin(pts)
  if #pts <= MAX_CANDS then return pts end
  local out, step = {}, #pts / MAX_CANDS
  for i = 1, MAX_CANDS do out[i] = pts[math.floor((i - 1) * step) + 1] end
  return out
end

local function NpcPts(lib, id, map, out) Pts(Call(lib.Npc, "spawns", id), map, out) end
local function ObjPts(lib, id, map, out) Pts(Call(lib.Object, "spawns", id), map, out) end

-- { slay = {pts, label}, object = {pts, label}, loot = {pts, label} } : where a quest's objectives can be done on this map
function RL.QuestSpots(questId, map)
  local key = map .. ":" .. questId
  if spotCache[key] then return spotCache[key] end
  local out = {}
  local lib = RL.Lib and RL.Lib()
  if lib and lib.Quest and lib.Npc then
    local obj = Call(lib.Quest, "objectives", questId)
    if type(obj) == "table" then
      if type(obj[1]) == "table" then
        local pts, label = {}, nil
        for _, o in ipairs(obj[1]) do
          local id = type(o) == "table" and o[1]
          if id then NpcPts(lib, id, map, pts); label = label or Call(lib.Npc, "name", id) end
        end
        if #pts > 0 then out.slay = { pts = Thin(pts), label = label, areas = RL.SpotAreas and RL.SpotAreas(pts) } end
      end
      if type(obj[2]) == "table" and lib.Object then
        local pts, label = {}, nil
        for _, o in ipairs(obj[2]) do
          local id = type(o) == "table" and o[1]
          if id then ObjPts(lib, id, map, pts); label = label or Call(lib.Object, "name", id) end
        end
        if #pts > 0 then out.object = { pts = Thin(pts), label = label, areas = RL.SpotAreas and RL.SpotAreas(pts) } end
      end
      if type(obj[3]) == "table" and lib.Item then
        local pts, label = {}, nil
        for _, o in ipairs(obj[3]) do
          local itemId = type(o) == "table" and o[1]
          if itemId then
            label = label or Call(lib.Item, "name", itemId)
            -- 0.48.2: the mobs with the best drop rate on Forever first (within half of the best); all droppers when
            -- none of them is on this map
            local good = RL.ForeverGoodDroppers and RL.ForeverGoodDroppers(itemId)
            local before = #pts
            for _, n in ipairs(good or {}) do NpcPts(lib, n, map, pts) end
            local npcs = (#pts == before) and Call(lib.Item, "npcDrops", itemId) or nil
            if type(npcs) == "table" then for _, n in ipairs(npcs) do NpcPts(lib, n, map, pts) end end
            local objs = Call(lib.Item, "objectDrops", itemId)
            if type(objs) == "table" and lib.Object then for _, n in ipairs(objs) do ObjPts(lib, n, map, pts) end end
          end
        end
        if #pts > 0 then out.loot = { pts = Thin(pts), label = label, areas = RL.SpotAreas and RL.SpotAreas(pts) } end
      end
    end
  end
  spotCache[key] = out
  return out
end

-- 0.55.2: the same, one entry per thing to kill, use or loot: { { kind = "slay" | "object" | "loot", label, pts }, ... }
-- An item that comes from objects (a tablet, a chest, a plant) is "object": you click it; from mobs it is "loot".
local eachCache = {}
function RL.QuestSpotsEach(questId, map)
  local key = map .. ":" .. questId
  if eachCache[key] then return eachCache[key] end
  local out = {}
  local lib = RL.Lib and RL.Lib()
  local obj = lib and lib.Quest and Call(lib.Quest, "objectives", questId)
  if type(obj) == "table" then
    for _, o in ipairs(type(obj[1]) == "table" and obj[1] or {}) do
      local id = type(o) == "table" and o[1]
      if id and lib.Npc then
        local pts = {}; NpcPts(lib, id, map, pts)
        if #pts > 0 then out[#out + 1] = { kind = "slay", label = Call(lib.Npc, "name", id), pts = pts } end
      end
    end
    for _, o in ipairs(type(obj[2]) == "table" and obj[2] or {}) do
      local id = type(o) == "table" and o[1]
      if id and lib.Object then
        local pts = {}; ObjPts(lib, id, map, pts)
        if #pts > 0 then out[#out + 1] = { kind = "object", label = Call(lib.Object, "name", id), pts = pts } end
      end
    end
    for _, o in ipairs(type(obj[3]) == "table" and obj[3] or {}) do
      local itemId = type(o) == "table" and o[1]
      if itemId and lib.Item then
        local label = Call(lib.Item, "name", itemId)
        local fromObj, fromNpc = {}, {}
        local objs = Call(lib.Item, "objectDrops", itemId)
        if type(objs) == "table" and lib.Object then for _, n in ipairs(objs) do ObjPts(lib, n, map, fromObj) end end
        local good = RL.ForeverGoodDroppers and RL.ForeverGoodDroppers(itemId)
        for _, n in ipairs(good or {}) do NpcPts(lib, n, map, fromNpc) end
        if #fromNpc == 0 then
          local npcs = Call(lib.Item, "npcDrops", itemId)
          if type(npcs) == "table" then for _, n in ipairs(npcs) do NpcPts(lib, n, map, fromNpc) end end
        end
        if #fromObj > 0 then out[#out + 1] = { kind = "object", label = label, pts = fromObj, item = itemId } end
        if #fromNpc > 0 then out[#out + 1] = { kind = "loot", label = label, pts = fromNpc, item = itemId } end
      end
    end
  end
  eachCache[key] = out
  return out
end
function RL.QuestSpotsEachReset() eachCache = {} end

-- 0.47.7: true when the quest data knows this quest and it has nothing to kill, use or loot (go and talk)
function RL.QuestHasNoObjectives(questId)
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Quest) then return false end
  if Call(lib.Quest, "Exists", questId) == false then return false end
  local obj = Call(lib.Quest, "objectives", questId)
  if type(obj) ~= "table" then return obj == nil and Call(lib.Quest, "name", questId) ~= nil end
  for i = 1, 3 do if type(obj[i]) == "table" and #obj[i] > 0 then return false end end
  return true
end

-- { pts, npc } : where to hand the quest in, if that NPC is on this map
function RL.QuestTurnIn(questId, map)
  local key = map .. ":" .. questId
  if turnCache[key] ~= nil then return turnCache[key] or nil end
  local result = false
  local lib = RL.Lib and RL.Lib()
  if lib and lib.Quest and lib.Npc then
    local by = Call(lib.Quest, "finishedBy", questId)
    if type(by) == "table" and type(by[1]) == "table" then
      for _, npcId in ipairs(by[1]) do
        local pts = {}
        NpcPts(lib, npcId, map, pts)
        if #pts > 0 then result = { pts = Thin(pts), npc = Call(lib.Npc, "name", npcId) }; break end
      end
    end
    -- 0.47.7: some quests are handed in at an object (a board, a chest, a grave), not an NPC
    if not result and type(by) == "table" and type(by[2]) == "table" and lib.Object then
      for _, objId in ipairs(by[2]) do
        local pts = {}
        ObjPts(lib, objId, map, pts)
        if #pts > 0 then result = { pts = Thin(pts), npc = Call(lib.Object, "name", objId) }; break end
      end
    end
  end
  turnCache[key] = result
  return result or nil
end

-- { map, x, y } : somewhere this quest can be worked on, on ANY map. Used when you click a quest of another zone:
-- without this there is nothing to point at and the click does nothing.
local anyCache = {}
anyCacheRef = anyCache
function RL.QuestAnywhere(questId)
  if anyCache[questId] ~= nil then return anyCache[questId] or nil end
  local result = false
  local lib = RL.Lib and RL.Lib()
  if lib and lib.Quest and lib.Npc then
    local function firstOf(spawns)
      if type(spawns) ~= "table" then return nil end
      for areaId, pts in pairs(spawns) do
        local map = RL.AREA_TO_MAP and RL.AREA_TO_MAP[areaId]
        if map and type(pts) == "table" then
          for _, p in ipairs(pts) do
            if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) and p[1] >= 0 then
              return { map = map, x = p[1], y = p[2] }
            end
          end
        end
      end
    end
    -- the things to kill, loot or use come first, then the NPC who takes the quest back
    local obj = Call(lib.Quest, "objectives", questId)
    if type(obj) == "table" and type(obj[1]) == "table" then
      for _, o in ipairs(obj[1]) do
        local id = type(o) == "table" and o[1]
        if id then result = firstOf(Call(lib.Npc, "spawns", id)) or result end
        if result then break end
      end
    end
    if not result then
      local by = Call(lib.Quest, "finishedBy", questId)
      if type(by) == "table" and type(by[1]) == "table" then
        for _, npcId in ipairs(by[1]) do
          result = firstOf(Call(lib.Npc, "spawns", npcId)) or result
          if result then break end
        end
      end
    end
  end
  anyCache[questId] = result
  return result or nil
end

-- /rlite spots <quest name or ID>
function RL.SpotsReport(arg)
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Quest) then RL.Print("Quest info is still loading. Try again in a few seconds."); return end
  local id = tonumber(arg)
  if not id and arg and arg ~= "" then
    local ids = Call(lib.Quest, "IdsByName", arg)
    id = type(ids) == "table" and ids[1] or (type(ids) == "number" and ids) or nil
  end
  if not id then RL.Print("Usage: /rlite spots The Mindless Ones  (or an ID)"); return end
  local map = C_Map.GetBestMapForUnit("player")
  if not map then RL.Print("No map here."); return end
  RL.StopsClearCache()
  local spots, turn = RL.QuestSpots(id, map), RL.QuestTurnIn(id, map)
  RL.Print(("Quest %d on map %d:"):format(id, map))
  for _, kind in ipairs({ "slay", "object", "loot" }) do
    local s = spots[kind]
    print(("  %s %s: %s"):format(RL.IconText(kind), kind, s and ("%d points (%s)"):format(#s.pts, tostring(s.label)) or "none found"))
  end
  print(("  %s turn-in: %s"):format(RL.IconText("complete"), turn and ("%s, %d points"):format(tostring(turn.npc), #turn.pts) or "none on this map"))
end
