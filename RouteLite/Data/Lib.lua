-- RouteLite's own quest database reader. It answers the same questions RouteLite used to ask QuestieDB
-- (Quest.name(id), Npc.spawns(id), Item.vendors(id)...), from the data files next to it (Quests.lua, Npcs.lua...),
-- so the QuestieDB addon is no longer needed. The data was decoded from QuestieDB 1.1.11 (Forever): see CREDITS.txt.
-- Per-side corrections (a quest given by another NPC for the Horde than for the Alliance) are applied on every read,
-- for the side of the character you play; a value that depends on your class is picked for your class.
local _, RL = ...
local D = RL.DATA
if not (D and D.Q) then return end

-- field name -> position in a stored row (same order as the data builder writes them)
local FIELDS = {
  Quest = { name = 1, startedBy = 2, finishedBy = 3, requiredLevel = 4, questLevel = 5, requiredRaces = 6, requiredClasses = 7,
            objectives = 8, preQuestGroup = 9, preQuestSingle = 10, exclusiveTo = 11, zoneOrSort = 12, nextQuestInChain = 13,
            requiredMaxLevel = 14, questFlags = 15, specialFlags = 16, breadcrumbForQuestId = 17, breadcrumbs = 18,
            sourceItemId = 19, requiredSourceItems = 20 },
  Npc = { name = 1, spawns = 2, zoneID = 3, friendlyToFaction = 4, subName = 5, npcFlags = 6 },
  Object = { name = 1, spawns = 2 },
  Item = { name = 1, npcDrops = 2, objectDrops = 3, class = 4, subClass = 5, vendors = 6 },
}
local STORE = { Quest = D.Q, Npc = D.N, Object = D.O, Item = D.I }
-- a known quest always has these three, even empty (QuestieDB does the same)
local NEVER_NIL = { startedBy = true, finishedBy = true, objectives = true }

local side
local function Side()
  if side then return side end
  local f = UnitFactionGroup and UnitFactionGroup("player")
  if f == "Alliance" then side = "A" elseif f == "Horde" then side = "H" end
  return side
end
local function ClassFile()
  local _, c = UnitClass("player")
  return c
end
-- forget the side read at login (a Skyborne that just chose one, the tests)
function RL.DataSideReset() side = nil end

-- NPC and object map points are stored packed, one string per zone: "2506 3820 2537 3604" (coordinates
-- times 100), which takes far less memory than a small table per point. A spawn list is turned back into
-- {[zone]={{x,y},...}} when it is read, and kept in a weak cache (the game frees unused ones by itself).
local PACKED = { Npc = 2, Object = 2 }
local unpacked = { Npc = setmetatable({}, { __mode = "v" }), Object = setmetatable({}, { __mode = "v" }) }
local function UnpackZone(s)
  local pts = {}
  for x, y in s:gmatch("(-?%d+) (-?%d+)") do pts[#pts + 1] = { tonumber(x) / 100, tonumber(y) / 100 } end
  return pts
end
local function Unpack(v)
  if type(v) ~= "table" then return v end
  local packed
  for _, z in pairs(v) do if type(z) == "string" then packed = true; break end end
  if not packed then return v end
  local out = {}
  for area, z in pairs(v) do out[area] = type(z) == "string" and UnpackZone(z) or z end
  return out
end
RL.DataUnpackSpawns = Unpack

local function Read(kind, id, pos)
  local fix = D.FIX and Side() and D.FIX[side] and D.FIX[side][kind]
  fix = fix and fix[id]
  if fix and fix[pos] ~= nil then
    local v = fix[pos]
    if type(v) == "table" and v.__class then v = v.__class[ClassFile()] end
    return v
  end
  local row = STORE[kind][id]
  local v = row and row[pos]
  -- 0.48.1: the quest givers WoW Forever changed (Forever.lua, from DonData), objects and items kept
  if kind == "Quest" and pos == 2 and D.FOREVER and D.FOREVER.givers[id] and RL.ForeverFilterOn and RL.ForeverFilterOn() then
    local out = { D.FOREVER.givers[id] }
    if type(v) == "table" then out[2], out[3] = v[2], v[3] end
    return out
  end
  if v ~= nil and PACKED[kind] == pos then
    local cache = unpacked[kind]
    local c = cache[id]
    if c then return c end
    c = Unpack(v)
    cache[id] = c
    return c
  end
  return v
end
-- drop the unpacked spawn lists (/rlite clean); they are rebuilt when read again
function RL.DataCacheClear()
  for _, cache in pairs(unpacked) do for k in pairs(cache) do cache[k] = nil end end
end
function RL.DataCacheCount()
  local n = 0
  for _, cache in pairs(unpacked) do for _ in pairs(cache) do n = n + 1 end end
  return n
end

local function Exists(kind, id)
  if STORE[kind][id] ~= nil then return true end
  local fix = D.FIX and Side() and D.FIX[side] and D.FIX[side][kind]
  return fix ~= nil and fix[id] ~= nil
end

local function Ids(kind)
  local list
  return function()
    if not list then
      list = {}
      for id in pairs(STORE[kind]) do list[#list + 1] = id end
      table.sort(list)
    end
    return list
  end
end

local function ByName(kind)
  local index
  return function(name)
    if type(name) ~= "string" then return nil end
    if not index then
      index = {}
      for id, row in pairs(STORE[kind]) do
        local n = row[1]
        if type(n) == "string" then
          local l = index[n]
          if not l then l = {}; index[n] = l end
          l[#l + 1] = id
        end
      end
      for _, l in pairs(index) do table.sort(l) end
    end
    return index[name]
  end
end

local lib = { own = true }
for kind, fields in pairs(FIELDS) do
  local api = {}
  for fname, pos in pairs(fields) do
    if kind == "Quest" and NEVER_NIL[fname] then
      api[fname] = function(id)
        local v = Read(kind, id, pos)
        if v == nil and STORE[kind][id] ~= nil then v = {} end
        return v
      end
    else
      api[fname] = function(id) return Read(kind, id, pos) end
    end
  end
  api.GetAllIds = Ids(kind)
  api.IdsByName = ByName(kind)
  api.Exists = function(id) return Exists(kind, id) end
  lib[kind] = api
end

-- race ID -> the bit it has in requiredRaces (Forever puts the two Skyborne races on bits 32 and 33)
lib.Enum = { raceMaskById = {
  [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128, [9] = 256, [10] = 512, [11] = 1024,
  [22] = 2097152, [24] = 8388608, [25] = 16777216, [26] = 33554432, [95] = 4294967296, [96] = 8589934592,
} }

local SUPPORT = {
  QuestXP = { db = D.XP or {} },
  ZoneDB = { private = { areaIdToUiMapId = D.AREA or {}, dungeons = D.DUNGEONS or {} } },
}
lib.Support = { Get = function(name) return SUPPORT[name] end }

-- 0.44.0: at login, forget the quests this character can never do (another race or another class), so their data
-- does not sit in memory all session. A quest in your quest log is always kept. Nothing is dropped for a character
-- without a side yet (a Skyborne who has not chosen), and the corrections of the other side are dropped with it.
local function HasBit(mask, bit) return math.floor(mask / bit) % 2 == 1 end
function RL.DataPrune(inLog)
  local s = Side()
  if not s or D.pruned then return 0 end
  local _, _, raceID = UnitRace("player")
  local _, _, classID = UnitClass("player")
  local rm = raceID and lib.Enum.raceMaskById[raceID]
  local cm = classID and 2 ^ (classID - 1)
  if not (rm and cm) then return 0 end
  inLog = inLog or {}
  local drop = {}
  for id in pairs(D.Q) do
    if not inLog[id] then
      local races, classes = Read("Quest", id, 6), Read("Quest", id, 7)
      if (type(races) == "number" and races ~= 0 and not HasBit(races, rm))
        or (type(classes) == "number" and classes ~= 0 and not HasBit(classes, cm)) then
        drop[#drop + 1] = id
      end
    end
  end
  local fixQ = D.FIX and D.FIX[s] and D.FIX[s].Quest
  for _, id in ipairs(drop) do
    D.Q[id] = nil
    if fixQ then fixQ[id] = nil end
  end
  if D.FIX then for k in pairs(D.FIX) do if k ~= s then D.FIX[k] = nil end end end
  D.pruned = #drop
  return #drop
end

RL.OwnLib = lib
