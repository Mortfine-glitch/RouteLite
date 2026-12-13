-- Quest data hook. Since 0.34 the data is RouteLite's own (Data folder, decoded from QuestieDB): no other addon is
-- needed. When the Data folder is missing, QuestieDB (LibQuestieDB) is used if it is installed. Questie stays optional.
-- Step 1: detect Questie, wait until it is ready, and list what it exposes (/rlite api).
-- Real lookups (quest giver positions, objectives...) were added once the function names were known.
local _, RL = ...

RL.questieReady = false

local function QuestieLoaded()
  if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded("Questie") end
  return IsAddOnLoaded and IsAddOnLoaded("Questie")
end

local function OnReady(source)
  RL.questieReady = true
  if RL.MergeZoneTable then RL.MergeZoneTable() end
  if source == "own" then RL.Print("Quest data ready (built in, no other addon needed).")
  else RL.Print(source == "db" and "QuestieDB detected and ready (the Questie addon itself is not needed)." or "Questie detected and ready.") end
  if RL.Refresh then RL.Refresh() end
  if RL.OnQuestieReady then RL.OnQuestieReady() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if RL.OwnLib then
    -- 0.44.0: forget the quests of other races and classes (Settings > Advanced can keep them all)
    if RL.DataPrune and not (RouteLiteDB and RouteLiteDB.allQuests) then
      local inLog = {}
      if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i = 1, (C_QuestLog.GetNumQuestLogEntries() or 0) do
          local info = C_QuestLog.GetInfo(i)
          if info and info.questID and info.questID > 0 then inLog[info.questID] = true end
        end
      end
      RL.DataPrune(inLog)
    end
    OnReady("own")
  elseif QuestieLoaded() and _G.Questie and Questie.API then
    if Questie.API.isReady then
      OnReady()
    elseif Questie.API.RegisterOnReady then
      Questie.API.RegisterOnReady(function() OnReady() end)
    end
  elseif _G.LibQuestieDB then
    -- The quest data lives in the QuestieDB addon, so it works even when Questie itself is not installed.
    OnReady("db")
  else
    RL.Print("Quest data not found: the Data folder of RouteLite is missing. Copy the whole RouteLite folder again.")
  end
end)

-- Two deliberately minimal diagnostic commands: only first-level NAMES are listed
-- (no descent into sub-tables, so the large data tables are never walked).
local MAX_KEYS = 120

local function ListNames(tbl, prefix)
  local items, n = {}, 0
  for k, v in pairs(tbl) do
    n = n + 1
    if n > MAX_KEYS then break end
    items[#items + 1] = prefix .. tostring(k) .. " (" .. type(v) .. ")"
  end
  table.sort(items)
  if n > MAX_KEYS then items[#items + 1] = "... (coupe a " .. MAX_KEYS .. " cles)" end
  return items
end

local function Report(label, tbl, prefix, saveKey)
  RL.Print("Start: " .. label)
  local ok, res = pcall(ListNames, tbl, prefix)
  if not ok then RL.Print("Error: " .. tostring(res)); return end
  RouteLiteDB[saveKey] = res
  RL.Print(#res .. " entries:")
  for i = 1, math.min(#res, 60) do print("  " .. res[i]) end
  RL.Print("Done. Full list after /reload: key " .. saveKey .. " in SavedVariables.")
end

function RL.DumpQuestieAPI()
  if not (_G.Questie and Questie.API) then RL.Print("Questie.API not found."); return end
  Report("Questie.API", Questie.API, "Questie.API.", "apiDump")
end

function RL.DumpQuestieLib()
  local lib = _G.LibQuestieDB or (LibStub and LibStub("LibQuestieDB", true))
  if not lib then RL.Print("LibQuestieDB not found."); return end
  Report("LibQuestieDB", lib, "LibQuestieDB.", "libDump")
end

-- /rlite dump <path>: lists the names of a single table (e.g. LibQuestieDB.Quest). First level only.
function RL.DumpPath(path)
  if not path or path == "" then RL.Print("Usage: /rlite dump LibQuestieDB.Quest"); return end
  local root, rest = path:match("^([^.]+)%.?(.*)$")
  local node
  if root == "LibQuestieDB" then
    node = _G.LibQuestieDB or (LibStub and LibStub("LibQuestieDB", true))
  else
    node = _G[root]
  end
  if rest and rest ~= "" then
    for key in rest:gmatch("[^.]+") do
      if type(node) ~= "table" then break end
      node = node[key]
    end
  end
  if type(node) ~= "table" then RL.Print("Path not found or not a table: " .. path); return end
  Report(path, node, path .. ".", "dump_" .. path:gsub("%W", "_"))
end

-- /rlite quest <English name or ID>: shows the raw shape of QuestieDB data for a quest.
-- Only used to check what the functions return before wiring them into the route.
local function Ser(v, depth)
  if type(v) ~= "table" then return tostring(v) end
  if depth <= 0 then return "{...}" end
  local parts, n = {}, 0
  for k, x in pairs(v) do
    n = n + 1
    if n > 8 then parts[#parts + 1] = "..."; break end
    parts[#parts + 1] = tostring(k) .. "=" .. Ser(x, depth - 1)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

function RL.ProbeQuest(arg)
  local lib = _G.LibQuestieDB or (LibStub and LibStub("LibQuestieDB", true))
  if not (lib and lib.Quest and lib.Npc) then RL.Print("LibQuestieDB unavailable."); return end
  if not arg or arg == "" then RL.Print("Usage: /rlite quest The Mindless Ones  (or an ID)"); return end
  local log = {}
  local function say(label, fn, ...)
    local args = { ... }
    local ok, a, b = pcall(function() return fn(unpack(args)) end)
    local line = label .. " -> " .. (ok and (Ser(a, 3) .. (b ~= nil and (" | " .. Ser(b, 3)) or "")) or ("ERROR " .. tostring(a)))
    log[#log + 1] = line
    RL.Print(line:sub(1, 240))
    return ok and a or nil
  end

  local id = tonumber(arg)
  if not id then
    local ids = say("Quest.IdsByName(" .. arg .. ")", lib.Quest.IdsByName, arg)
    if type(ids) == "table" then id = ids[1] elseif type(ids) == "number" then id = ids end
  end
  if not id then RL.Print("No ID found."); RouteLiteDB.probe = log; return end

  say("Quest.name", lib.Quest.name, id)
  say("Quest.requiredLevel", lib.Quest.requiredLevel, id)
  say("Quest.zoneOrSort", lib.Quest.zoneOrSort, id)
  for _, f in ipairs({ "questLevel", "requiredMaxLevel", "requiredRaces", "requiredClasses", "preQuestSingle", "preQuestGroup", "exclusiveTo", "nextQuestInChain" }) do
    say("Quest." .. f, lib.Quest[f], id)
  end
  local starts = say("Quest.startedBy", lib.Quest.startedBy, id)
  say("Quest.finishedBy", lib.Quest.finishedBy, id)
  say("Quest.objectives", lib.Quest.objectives, id)

  -- First quest-giver NPC: try starts[1][1], then starts[1]
  local npcId
  if type(starts) == "table" then
    local first = starts[1]
    if type(first) == "table" then npcId = first[1] elseif type(first) == "number" then npcId = first end
  end
  if npcId then
    say("Npc.name(" .. tostring(npcId) .. ")", lib.Npc.name, npcId)
    say("Npc.zoneID", lib.Npc.zoneID, npcId)
    say("Npc.spawns", lib.Npc.spawns, npcId)
  else
    RL.Print("No quest-giver NPC found in startedBy (unexpected shape).")
  end
  RouteLiteDB.probe = log
  RL.Print("Done. Run /reload to save (key probe).")
end

-- ===== Automatic coordinate resolution via QuestieDB =====
-- Shapes verified in game: Quest.IdsByName(name) -> {id}; Quest.startedBy/finishedBy(id) -> {[1]={npcId,...}};
-- Npc.spawns(npcId) -> {[areaId]={{x,y},...}} (x,y on a 0-100 scale); Npc.name(npcId) -> text.
-- areaId -> uiMapID: table below (Classic zone IDs). A missing zone means no automatic waypoint.
local AREA_TO_MAP = {
  [85]=1420, [130]=1421, [267]=1424, [1497]=1458, [45]=1417, [33]=1434, [14]=1411, [215]=1412,
  [17]=1413, [1637]=1454, [331]=1440, [406]=1442, [405]=1443, [15]=1445, [440]=1446, [490]=1449,
  [361]=1448, [618]=1452, [28]=1422, [139]=1423, [400]=1441, [357]=1444, [47]=1425, [3]=1418,
  [8]=1435, [16]=1447, [46]=1428, [51]=1427, [1377]=1451, [4]=1419, [36]=1416, [10]=1431,
  -- Alliance zones and the capitals (QuestieDB areaIdToUiMapId)
  [1]=1426, [11]=1437, [12]=1429, [38]=1432, [40]=1436, [41]=1430, [44]=1433, [141]=1438, [148]=1439,
  [1519]=1453, [1537]=1455, [1657]=1457, [1638]=1456,
}

-- RouteLite's own data first; QuestieDB only when the Data folder is missing
local function Lib() return RL.OwnLib or _G.LibQuestieDB or (LibStub and LibStub("LibQuestieDB", true)) end
local cache = {}

local function FirstSpawn(lib, npcIds)
  for _, npcId in ipairs(npcIds) do
    local ok, spawns = pcall(lib.Npc.spawns, npcId)
    if ok and type(spawns) == "table" then
      local zones = {}
      for z in pairs(spawns) do zones[#zones + 1] = z end
      table.sort(zones)
      for _, z in ipairs(zones) do
        local map = AREA_TO_MAP[z]
        local p = type(spawns[z]) == "table" and spawns[z][1]
        if map and type(p) == "table" and p[1] and p[2] then
          local okN, nm = pcall(lib.Npc.name, npcId)
          return { map = map, x = p[1], y = p[2], npc = okN and nm or nil }
        end
      end
    end
  end
end

local function ResolveQuest(name, mode)
  if not name then return nil end
  local key = name .. "|" .. mode
  if cache[key] ~= nil then return cache[key] or nil end
  local lib, result = Lib(), false
  if lib and lib.Quest and lib.Npc then
    local ok, ids = pcall(lib.Quest.IdsByName, name)
    if ok and type(ids) == "number" then ids = { ids } end
    if ok and type(ids) == "table" then
      local fn = (mode == "start") and lib.Quest.startedBy or lib.Quest.finishedBy
      for _, id in ipairs(ids) do
        local ok2, by = pcall(fn, id)
        if ok2 and type(by) == "table" and type(by[1]) == "table" then
          local r = FirstSpawn(lib, by[1])
          if r then result = r; break end
        end
      end
    end
  end
  cache[key] = result
  return result or nil
end

local function First(v) if type(v) == "table" then return v[1] end return v end

local function ResolveNpc(name)
  if not name then return nil end
  local key = "npc|" .. name
  if cache[key] ~= nil then return cache[key] or nil end
  local lib, result = Lib(), false
  if lib and lib.Npc and lib.Npc.IdsByName then
    local ok, ids = pcall(lib.Npc.IdsByName, name)
    if ok and type(ids) == "number" then ids = { ids } end
    if ok and type(ids) == "table" then result = FirstSpawn(lib, ids) or false end
  end
  cache[key] = result
  return result or nil
end

-- Step target: quest giver/turn-in, else the named NPC (go), else manual coordinates.
function RL.Target(s)
  if not s then return nil end
  if RL.questieReady then
    if s.accept then local r = ResolveQuest(First(s.accept), "start"); if r then return r end end
    if s.turnin then local r = ResolveQuest(First(s.turnin), "end"); if r then return r end end
    if s.go then local r = ResolveNpc(First(s.go)); if r then return r end end
  end
  if s.map and s.x and s.y then return s end
  return nil
end

-- /rlite check: verifies that every quest and NPC name in the route is found in QuestieDB.
function RL.CheckRoute()
  local r = RL.routes[RouteLiteDB.route]
  if not (r and RL.questieReady) then RL.Print("Route or Questie unavailable."); return end
  local total, ok, bad = 0, 0, {}
  for i, s in ipairs(r.steps) do
    for _, field in ipairs({ "accept", "turnin", "go" }) do
      local names = s[field]
      if names then
        if type(names) ~= "table" then names = { names } end
        for _, name in ipairs(names) do
          total = total + 1
          local found
          if field == "go" then found = ResolveNpc(name)
          else found = ResolveQuest(name, field == "accept" and "start" or "end") end
          if found then ok = ok + 1 else bad[#bad + 1] = ("step %d: %s (%s)"):format(i, name, field) end
        end
      end
    end
  end
  RL.Print(("%d/%d names resolved."):format(ok, total))
  for i = 1, math.min(#bad, 20) do print("  not found - " .. bad[i]) end
  RouteLiteDB.check = bad
end

-- 0.48.2: the same for an object (a quest that starts at an object)
local function FirstObjectSpawn(lib, objIds)
  if not (lib and lib.Object and lib.Object.spawns) then return nil end
  for _, oid in ipairs(objIds) do
    local ok, spawns = pcall(lib.Object.spawns, oid)
    if ok and type(spawns) == "table" then
      local zones = {}
      for z in pairs(spawns) do zones[#zones + 1] = z end
      table.sort(zones)
      for _, z in ipairs(zones) do
        local map = AREA_TO_MAP[z]
        local p = type(spawns[z]) == "table" and spawns[z][1]
        if map and type(p) == "table" and p[1] and p[2] then
          local okN, nm = pcall(lib.Object.name, oid)
          return { map = map, x = p[1], y = p[2], npc = okN and nm or nil }
        end
      end
    end
  end
end

RL.Lib, RL.FirstSpawn, RL.FirstObjectSpawn = Lib, FirstSpawn, FirstObjectSpawn
RL.AREA_TO_MAP = AREA_TO_MAP

-- QuestieDB ships its own complete area -> map table (about a thousand zones and subzones, including the new
-- Forever zones). It is merged in once the database is ready; the built-in table above stays as a safety net.
function RL.MergeZoneTable()
  local lib = Lib()
  if not lib then return 0 end
  local ok, str = pcall(function() return lib.Support.Get("ZoneDB").private.areaIdToUiMapId end)
  local t
  if ok and type(str) == "table" then t = str            -- RouteLite's own data: already a table
  else
    if not (ok and type(str) == "string") then return 0 end
    local fn = (loadstring or load)(str)
    if not fn then return 0 end
    local ok2, tt = pcall(fn)
    if not (ok2 and type(tt) == "table") then return 0 end
    t = tt
  end
  local added = 0
  for areaId, mapId in pairs(t) do
    if type(areaId) == "number" and type(mapId) == "number" and AREA_TO_MAP[areaId] == nil then
      AREA_TO_MAP[areaId] = mapId; added = added + 1
    end
  end
  return added
end
