-- Dungeons sub-menu.
--   * the dungeons for your level (names and level ranges are read from the game's Looking For Group tool when it exposes
--     them, otherwise from the Warcraft Wiki list below)
--   * for each dungeon: how many quests exist FOR YOU and how many you can pick up right now, so you know what you will
--     have to come back for later (a quest can need a higher level, or another quest done first)
--   * a button that opens the game's Looking For Group window for that dungeon
-- Forever has no automatic dungeon finder: you list yourself or browse other players' listings. Listing a group is done by
-- the game's own window (addons are not allowed to do it), so RouteLite opens the window and tells you what to look for.
local _, RL = ...

-- name, min, max, entrance zone (map), new in Forever, name as written in QuestieDB (default: the name in lower case),
-- side whose capital it is under ("H" / "A": the other side is not offered it)
local CATALOG_SRC = {
  { "Ragefire Chasm", 13, 19, 1454, false, nil, "H" }, { "Hall of Thanes", 13, 20, 1455, true, nil, "A" },
  { "Ruins of Lordaeron", 15, 22, 1458, true, nil, "H" }, { "Wailing Caverns", 15, 24, 1413 }, { "The Deadmines", 17, 26, 1436 },
  { "Shadowfang Keep", 20, 30, 1421 }, { "Blackfathom Deeps", 24, 32, 1440 }, { "The Stockade", 24, 32, 1453, false, nil, "A" },
  { "Excavation Site", 26, 33, 1437, true }, { "City of Dalaran", 28, 35, 1416, true },
  { "Razorfen Kraul", 29, 38, 1413 }, { "Gnomeregan", 29, 38, 1426 }, { "Scarlet Monastery", 30, 46, 1420 }, { "The Drowned City", 35, 42, 1434, true },
  { "Razorfen Downs", 37, 46, 1413 }, { "Krol'dok Stronghold", 40, 47, 2548, true }, { "Uldaman", 41, 51, 1418 },
  { "Zul'Farrak", 44, 54, 1446 }, { "Maraudon", 46, 55, 1443 }, { "Alcaz Prison", 48, 55, 1445, true },
  { "Sunken Temple", 50, 60, 1435, false, "the temple of atal'hakkar" }, { "Blackrock Depths", 52, 60, 1428 },
  { "Blackrock Spire", 55, 60, 1428 }, { "Dire Maul", 54, 60, 1444 }, { "Blackmaw Hold", 55, 60, 1447, true },
  { "Shaper's Terrace", 58, 60, 1449, true, "the shaper's terrace" }, { "Stratholme", 58, 60, 1423 }, { "Scholomance", 58, 60, 1422 },
}
local CATALOG = {}
for _, d in ipairs(CATALOG_SRC) do
  CATALOG[#CATALOG + 1] = { name = d[1], min = d[2], max = d[3], map = d[4], new = d[5] or false, match = d[6] or d[1]:lower(), side = d[7] }
end
RL.DungeonCatalog = CATALOG

local PROWS = 14

-- Quests filed under a profession or an event (turn-ins of cloth, leather, ore, scourgestones, festival quests) are never
-- dungeon quests. Quests filed under a CLASS stay possible: a class quest can really be about one dungeon.
local CLASS_SORT = { [-61] = true, [-81] = true, [-82] = true, [-141] = true, [-161] = true, [-162] = true, [-261] = true, [-262] = true, [-263] = true }
local frame, rows, offset = nil, nil, 0
local mode, selected, chainFor = "list", nil, nil   -- mode: "list", "detail" (one dungeon) or "chain" (steps to a hidden quest)
local scan = { state = "idle", done = 0, total = 0, callbacks = {} }

-- ===== The game's Looking For Group tool (read only) =====
-- Returns { { id, name, min, max }, ... } for every activity the tool lists, or {} when the API is not there.
function RL.LfgActivities()
  local out = {}
  local api = C_LFGList
  if not (api and api.GetAvailableCategories and api.GetAvailableActivities and api.GetActivityInfoTable) then return out end
  local ok, cats = pcall(api.GetAvailableCategories)
  if not (ok and type(cats) == "table") then return out end
  for _, cat in ipairs(cats) do
    local ok2, acts = pcall(api.GetAvailableActivities, cat)
    if ok2 and type(acts) == "table" then
      for _, id in ipairs(acts) do
        local ok3, info = pcall(api.GetActivityInfoTable, id)
        if ok3 and type(info) == "table" and type(info.fullName) == "string" then
          out[#out + 1] = {
            id = id, name = info.fullName,
            min = info.minLevelSuggestion or info.minLevel, max = info.maxLevelSuggestion or info.maxLevel,
          }
        end
      end
    end
  end
  return out
end

local function Norm(s) return (s or ""):lower():gsub("^the ", ""):gsub("[%p]", "") end

-- Attach to each dungeon what the game's tool says (suggested levels, the activity it lists)
function RL.DungeonsReadLfg()
  local acts = RL.LfgActivities()
  RL.lfgCount = #acts
  for _, d in ipairs(CATALOG) do
    d.lfg = nil
    local key = Norm(d.name)
    for _, a in ipairs(acts) do
      local an = Norm(a.name)
      if an:find(key, 1, true) or key:find(an, 1, true) then
        d.lfg = d.lfg or { id = a.id, name = a.name, min = a.min, max = a.max }
        if a.min and a.min > 0 and (not d.lfg.min or a.min < d.lfg.min) then d.lfg.min = a.min end
        if a.max and a.max > 0 and (not d.lfg.max or a.max > d.lfg.max) then d.lfg.max = a.max end
      end
    end
  end
end

local function Levels(d)
  if d.lfg and d.lfg.min and d.lfg.max and d.lfg.min > 0 and d.lfg.max > 0 then return d.lfg.min, d.lfg.max end
  return d.min, d.max
end

-- ===== Opening the Looking For Group window =====
-- Only the window is opened (the same call the game's own button makes). Selecting an activity or listing a group is left to you:
-- those calls are protected by the game and an addon that touches them makes the window report "blocked action" errors.
function RL.OpenGroupFinder(d)
  if InCombatLockdown and InCombatLockdown() then          -- the game refuses to open its panels to addons in combat
    RL.Print("In combat: open the Group Finder once the fight is over.")
    return false
  end
  local opened = false
  local attempts = {
    function() if PVEFrame_ShowFrame then PVEFrame_ShowFrame("GroupFinderFrame"); return true end end,
    function() if ToggleLFGParentFrame then ToggleLFGParentFrame(); return true end end,
    function() if LFGParentFrame and ShowUIPanel then ShowUIPanel(LFGParentFrame); return true end end,
  }
  for _, fn in ipairs(attempts) do
    local ok, res = pcall(fn)
    if ok and res then opened = true; break end
  end
  local lo, hi = Levels(d)
  if opened then
    RL.Print(("Group Finder opened. Look for |cffffd100%s|r (levels %d-%d), or list your own group for it."):format(d.lfg and d.lfg.name or d.name, lo, hi))
  else
    RL.Print(("I could not open the Group Finder from here. Open it with its key, then look for |cffffd100%s|r (levels %d-%d)."):format(d.name, lo, hi))
  end
  return opened
end

-- Puts "LFM <dungeon>" in your chat box, ready to send to the channel you choose
function RL.DungeonLfmMessage(d)
  local lo, hi = Levels(d)
  local text = ("LFM %s (%d-%d)"):format(d.name, lo, hi)
  if ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, text, DEFAULT_CHAT_FRAME) end
  return text
end

-- ===== Which quests belong to which dungeon =====
-- Only quests that are SPECIFIC to a dungeon are kept, the way the quest log files them under a dungeon or subzone.
-- A quest belongs to a dungeon when one of these is true:
--   * the database files it under that dungeon (its zone is the dungeon)
--   * it is given, or handed in, by someone who is only inside the dungeon
--   * it asks you to kill, or use, a monster or object that exists only inside the dungeon
--   * it asks for items that drop ONLY from monsters or objects inside the dungeon
-- Quests whose items drop all over the world (cloth, leather and mining turn-ins, Argent Dawn scourgestones, profession
-- recipes) are NOT dungeon quests, even if a monster in the dungeon can drop the item too.
-- Every dungeon then gets a JOURNAL list (RL.DungeonsBuildJournals): the quests a player really does for it, which is
-- what the Dungeons window shows by default. \"All related\" shows the wider list above.
-- Done once per session, a little at a time.
local function ScanQuests()
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Quest and lib.Npc and RL.QuestBaseEntry) then scan.state = "failed"; return end
  local ok, zdb = pcall(function() return lib.Support.Get("ZoneDB").private.dungeons end)
  if not (ok and type(zdb) == "table") then scan.state = "failed"; return end

  local areaToDungeon = {}
  for i, d in ipairs(CATALOG) do
    d.di, d.entries, d.journal, d.areas, d.idSet = i, {}, nil, {}, nil
    for area, info in pairs(zdb) do
      if type(info) == "table" and type(info[1]) == "string" and info[1]:lower() == d.match then
        areaToDungeon[area] = i; d.areas[#d.areas + 1] = area
      end
    end
  end

  local okIds, all = pcall(lib.Quest.GetAllIds)
  if not (okIds and type(all) == "table") then scan.state = "failed"; return end
  local ids = {}
  if #all > 0 then for i = 1, #all do ids[i] = all[i] end
  else for k in pairs(all) do if type(k) == "number" then ids[#ids + 1] = k end end end

  local rm, cm = RL.PlayerMasks()
  local function Spawns(tbl, fname, id) local f = tbl and tbl[fname]; if f then local o, v = pcall(f, id); if o then return v end end end

  -- Where a monster/object spawns: the dungeons it is in, and whether it is also somewhere else
  local function Place(spawns)
    local inside, outside = {}, false
    if type(spawns) == "table" then
      for area in pairs(spawns) do
        local di = areaToDungeon[area]
        if di then inside[di] = true else outside = true end
      end
    end
    return inside, outside
  end
  -- someone who is ONLY inside the dungeon (a giver that also stands elsewhere does not make a dungeon quest)
  local function AnyInside(tbl, fname, list, hit)
    if type(list) ~= "table" then return end
    for _, id in ipairs(list) do
      local inside, outside = Place(Spawns(tbl, fname, id))
      if not outside then for di in pairs(inside) do hit[di] = true end end
    end
  end

  local pos, total = 1, #ids
  scan.state, scan.done, scan.total = "running", 0, total

  local function step()
    local last = math.min(pos + 49, total)
    for i = pos, last do
      local id = ids[i]
      local e = RL.QuestBaseEntry(lib, id, rm, cm)
      if e and not (e.sort and not CLASS_SORT[e.sort]) then
        -- why[dungeon] = the reasons this quest is tied to that dungeon:
        --   zone    the database files the quest under the dungeon
        --   depart  given by someone who is only inside      start  started by an object only inside
        --   drop    started by an item found only inside     fin    handed in by someone only inside
        --   cible   asks to kill/use something that exists only inside
        --   butin   asks for items found only inside         obj    (information) an objective can be done inside
        local why = {}
        local function mark(di, reason) why[di] = why[di] or {}; why[di][reason] = true end
        local function Inside(tbl, list, reason)
          if type(list) ~= "table" then return end
          for _, sid in ipairs(list) do
            local ins, out = Place(Spawns(tbl, "spawns", sid))
            if not out then for di in pairs(ins) do mark(di, reason) end end
          end
        end

        local okS, by = pcall(lib.Quest.startedBy, id)
        if not okS then by = nil end
        if e.area and areaToDungeon[e.area] then mark(areaToDungeon[e.area], "zone") end

        -- given or handed in inside the dungeon (level 1 quests are festival intros, not dungeon quests)
        if type(by) == "table" then
          if e.lvl >= 2 then Inside(lib.Npc, by[1], "depart") end
          if lib.Object then Inside(lib.Object, by[2], "start") end
        end
        if e.lvl >= 2 then
          local okF, fin = pcall(lib.Quest.finishedBy, id)
          if okF and type(fin) == "table" then
            Inside(lib.Npc, fin[1], "fin")
            if lib.Object then Inside(lib.Object, fin[2], "fin") end
          end
        end

        -- started by an item found only inside the dungeon (a monster's drop, or something you loot there)
        if type(by) == "table" and type(by[3]) == "table" and lib.Item then
          for _, item in ipairs(by[3]) do
            local insideSet, outside = {}, false
            local function Sources(srcTbl, list)
              if type(list) ~= "table" then return end
              for _, src in ipairs(list) do
                local ins, out = Place(Spawns(srcTbl, "spawns", src))
                if out then outside = true end
                for di in pairs(ins) do insideSet[di] = true end
              end
            end
            Sources(lib.Npc, Spawns(lib.Item, "npcDrops", item))
            if lib.Object then Sources(lib.Object, Spawns(lib.Item, "objectDrops", item)) end
            if not outside then for di in pairs(insideSet) do mark(di, "drop") end end
          end
        end

        -- objectives
        local okO, obj = pcall(lib.Quest.objectives, id)
        if okO and type(obj) == "table" then
          local function Targets(tbl, list)
            if type(list) ~= "table" then return end
            for _, o in ipairs(list) do
              if o[1] then
                local ins, out = Place(Spawns(tbl, "spawns", o[1]))
                for di in pairs(ins) do mark(di, "obj"); if not out then mark(di, "cible") end end
              end
            end
          end
          Targets(lib.Npc, obj[1])
          if lib.Object then Targets(lib.Object, obj[2]) end
          if type(obj[3]) == "table" and lib.Item then
            for _, o in ipairs(obj[3]) do
              if o[1] then
                local insideSet, outside = {}, false
                local function Add(srcTbl, list)
                  if type(list) ~= "table" then return end
                  for _, src in ipairs(list) do
                    local ins, out = Place(Spawns(srcTbl, "spawns", src))
                    if out then outside = true end
                    for di in pairs(ins) do insideSet[di] = true end
                  end
                end
                Add(lib.Npc, Spawns(lib.Item, "npcDrops", o[1]))
                if lib.Object then Add(lib.Object, Spawns(lib.Item, "objectDrops", o[1])) end
                for di in pairs(insideSet) do mark(di, "obj"); if not outside then mark(di, "butin") end end
              end
            end
          end
        end

        -- a dungeon quest needs one of the real signals ("obj" alone is not enough: cloth turn-ins have it too)
        local member = false
        for di, w in pairs(why) do
          if w.zone or w.depart or w.start or w.drop or w.fin or w.cible or w.butin then
            local list = CATALOG[di].entries; list[#list + 1] = e; member = true
          else
            why[di] = nil
          end
        end
        if member then e.why = why end
      end
    end
    pos, scan.done = last + 1, last
    if pos <= total then
      C_Timer.After(0, step)
    else
      RL.DungeonsBuildJournals()
      scan.state = "done"
      for _, cb in ipairs(scan.callbacks) do cb() end
      scan.callbacks = {}
    end
  end
  step()
end

local function StartScan(cb)
  if cb then
    if scan.state == "done" then cb(); return end
    scan.callbacks[#scan.callbacks + 1] = cb
  end
  if scan.state == "idle" or scan.state == "failed" then ScanQuests() end
end

-- Quest numbers of one dungeon for your character right now
-- Quests that are never shown in the journal list (they stay in the "all related quests" list)
local NAME_EXCLUDE = { "^Libram of " }

-- The journal list: the quests a player really does for the dungeon.
--   * quests given by NPCs outside (in a city, a camp...) whose objectives are inside the dungeon (Deviate Hides)
--   * quests picked up inside the dungeon itself (the Glowing Shard, the Crest of Lordaeron)
--   * the last quest of a chain, marked with its chain tag
-- A step in the MIDDLE of a chain that is only "go and talk to someone" and leads to another dungeon quest is left out:
-- the chain view of the quest that follows lists it. The first quest of a chain is always kept.
function RL.DungeonsBuildJournals()
  for _, d in ipairs(CATALOG) do
    local cand = {}
    for _, e in ipairs(d.entries or {}) do
      local name = RL.QuestNameById(e.id) or ""
      local excluded = false
      for _, pat in ipairs(NAME_EXCLUDE) do if name:find(pat) then excluded = true end end
      if not excluded then cand[#cand + 1] = e end
    end
    local prereq = {}
    for _, e in ipairs(cand) do
      for _, p in ipairs(e.pre1) do prereq[p] = true end
      for _, p in ipairs(e.preG) do prereq[p] = true end
    end
    d.journal = {}
    for _, e in ipairs(cand) do
      local w = e.why and e.why[d.di] or {}
      local involved = w.obj or w.cible or w.butin or w.start or w.drop or w.depart
      local middleStep = (#e.pre1 + #e.preG) > 0          -- the first quest of a chain is always kept
      if not (prereq[e.id] and middleStep and not involved) then d.journal[#d.journal + 1] = e end
    end
  end
end

-- Which list the Dungeons window shows: "journal" (the default) or "all" (every quest tied to the dungeon)
function RL.DungeonQuestMode() return (RouteLiteDB and RouteLiteDB.dungeonQuests == "all") and "all" or "journal" end

function RL.DungeonQuestModeToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.dungeonQuests = (RL.DungeonQuestMode() == "all") and "journal" or "all"
  if RL.DungeonsRefresh then RL.DungeonsRefresh() end
end

-- true when the quest is picked up inside the dungeon itself (the portal mark)
function RL.QuestStartsInside(e, d)
  local w = e.why and e.why[d.di]
  return (w and (w.depart or w.start or w.drop)) and true or false
end

function RL.DungeonStats(d)
  if scan.state ~= "done" or not d.entries then return nil end
  local check = RL.StatusChecker()
  local entries = (RL.DungeonQuestMode() == "all") and d.entries or (d.journal or d.entries)
  local s = { total = #entries, ok = 0, level = 0, pre = 0, done = 0, log = 0, other = 0, nextLevel = nil, nextCount = 0, list = {} }
  -- the same quest can exist several times under one name (versions for other classes, races or levels): keep the one
  -- you are furthest along with, so a quest you finished counts once and as done
  local RANK = { done = 1, log = 2, ok = 3, level = 4, pre = 5, excl = 6, toohigh = 7 }
  local best, order = {}, {}
  for _, e in ipairs(entries) do
    local st, blocker = check(e)
    local key = RL.QuestNameById(e.id) or tostring(e.id)
    local cur = best[key]
    if not cur then
      best[key] = { e = e, st = st, blocker = blocker }; order[#order + 1] = key
    elseif (RANK[st] or 9) < (RANK[cur.st] or 9) then
      best[key] = { e = e, st = st, blocker = blocker }
    end
  end
  s.total = #order
  for _, key in ipairs(order) do
    local e, st, blocker = best[key].e, best[key].st, best[key].blocker
    if st == "ok" then s.ok = s.ok + 1
    elseif st == "level" then
      s.level = s.level + 1
      if not s.nextLevel or e.lvl < s.nextLevel then s.nextLevel, s.nextCount = e.lvl, 1 elseif e.lvl == s.nextLevel then s.nextCount = s.nextCount + 1 end
    elseif st == "pre" then s.pre = s.pre + 1
    elseif st == "done" then s.done = s.done + 1
    elseif st == "log" then s.log = s.log + 1
    else s.other = s.other + 1 end
    s.list[#s.list + 1] = { e = e, st = st, blocker = blocker }
  end
  return s
end

-- ===== Dungeon mode (used by the tracker) =====
function RL.DungeonModeEnabled() return not (RouteLiteDB and RouteLiteDB.dungeonMode == false) end

function RL.DungeonModeToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.dungeonMode = not RL.DungeonModeEnabled()
  if RL.TrackerRefresh then RL.TrackerRefresh() end
end

-- The catalog dungeon you are standing in, or nil
function RL.CurrentDungeon()
  if not (IsInInstance and GetInstanceInfo) then return nil end
  local inInstance = IsInInstance()
  if not inInstance then return nil end
  local name = GetInstanceInfo()
  if type(name) ~= "string" then return nil end
  local key = Norm(name)
  for _, d in ipairs(CATALOG) do
    local dk = Norm(d.name)
    if key:find(dk, 1, true) or dk:find(key, 1, true) then return d end
  end
end

-- 0.43.3: the quests of your log that belong to dungeon d: filed under its name in the quest log (known at once), or
-- matched to it by the dungeon scan once that is done
function RL.DungeonLogQuests(d, quests)
  local out = {}
  if not d then return out end
  local set = RL.DungeonQuestSet(d)
  local dk = Norm(d.name)
  for _, q in ipairs(quests or (RL.TrackerQuests and RL.TrackerQuests()) or {}) do
    if (q.zone and Norm(q.zone) == dk) or (set and set[q.id]) then out[#out + 1] = q end
  end
  return out
end

-- Set of quest IDs that belong to a dungeon, or nil while the quests are still being matched to dungeons
-- forget the quest-to-dungeon matching so it is done again (after the other-version filter was switched)
function RL.DungeonsReset()
  if scan.state == "running" then return false end
  scan.state, scan.done, scan.total, scan.callbacks = "idle", 0, 0, {}
  for _, d in ipairs(CATALOG) do d.entries, d.journal, d.idSet = nil, nil, nil end
  return true
end

function RL.DungeonQuestSet(d)
  if scan.state ~= "done" then
    StartScan(function() if RL.TrackerRefresh then RL.TrackerRefresh() end end)
    return nil
  end
  if not d.idSet then
    d.idSet = {}
    for _, e in ipairs(d.entries or {}) do d.idSet[e.id] = true end
  end
  return d.idSet
end

-- ===== Window =====
local function Order(level)
  -- in range first, then coming up, then the ones you have outlevelled
  local function group(d)
    local lo, hi = Levels(d)
    if level >= lo - 2 and level <= hi then return 1 elseif level < lo - 2 then return 2 else return 3 end
  end
  local out = {}
  for _, d in ipairs(CATALOG) do
    if not RL.ForMySide or RL.ForMySide(d.side) then out[#out + 1] = d end
  end
  table.sort(out, function(a, b)
    local ga, gb = group(a), group(b)
    if ga ~= gb then return ga < gb end
    local la, lb = Levels(a), Levels(b)
    if la ~= lb then return la < lb end
    return a.name < b.name
  end)
  return out, group
end

local STATUS_TEXT = {
  ok = "|cffffd100available now|r", log = "|cff40ff40in your log|r", done = "|cff40ff40done|r",
  excl = "|cff808080another quest was taken|r", toohigh = "|cff808080too high a level|r",
}

local function Back() mode, selected, chainFor, offset = "list", nil, nil, 0; RL.DungeonsRefresh() end
local function Open(d) mode, selected, chainFor, offset = "detail", d, nil, 0; RL.DungeonsRefresh() end
local function OpenChain(id) mode, chainFor, offset = "chain", id, 0; RL.DungeonsRefresh() end
-- 0.37.5: lines built for a detached window open the chain in a window of its own (the panel may be closed or showing
-- something else); lines built for the panel open it in the panel
local detaching = false
local function ChainOpener(id)
  local det = detaching
  return function() if det and RL.ChainDetach then RL.ChainDetach(id) else OpenChain(id) end end
end
-- 0.35: any quest that is part of a chain (it needs another quest first, or one follows it) opens its chain view
local function ChainClick(e)
  local x = RL.QuestExtra and RL.QuestExtra(e.id) or {}
  if #e.pre1 > 0 or #e.preG > 0 or x.next then return ChainOpener(e.id) end
  return nil
end


-- Chains are rebuilt at most every 5 seconds (statuses change as you play)
local chainCache = {}
local function ChainOf(id)
  local now = (GetTime and GetTime()) or 0
  local c = chainCache[id]
  if c and now - c.t < 5 then return c.v end
  local v = RL.QuestChain and RL.QuestChain(id)
  chainCache[id] = { t = now, v = v }
  return v
end

-- Walk the player to a step of a chain: waypoint when it is on this map, a trip when it is somewhere else
function RL.GoToStep(step)
  local g = step and step.giver
  if not (g and g.map and g.x) then
    RL.Print(("I do not know where '%s' starts. %s."):format(step and step.name or "?", step and RL.ChainWhere(g) or ""))
    return false
  end
  local label = ("pick up '%s' %s"):format(step.name, RL.ChainWhere(g))
  local how = RL.GoToPoint(g.map, g.x, g.y, label)
  if how == "waypoint" then
    RL.Print(("Waypoint set: %s."):format(label))
  elseif frame then
    frame:Hide()
  end
  return true
end

-- 0.35: list options (kept per character): hide the dungeons you have outlevelled, hide the ones whose quests are all done
function RL.DungeonListOption(key) return RouteLiteDB ~= nil and RouteLiteDB[key] == true end
function RL.DungeonListOptionToggle(key)
  if not RouteLiteDB then return end
  RouteLiteDB[key] = not RL.DungeonListOption(key) or nil
  if RL.DungeonsRefresh then RL.DungeonsRefresh() end
end
local DONE_TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "

local function ListLines()
  local level = UnitLevel("player")
  local lines = {}
  local ordered, group = Order(level)
  local hideOut, hideDone = RL.DungeonListOption("dgHideOut"), RL.DungeonListOption("dgHideDone")
  local hidden = 0
  local scanning = scan.state == "running"
  local header = ("|cffffd100Dungeons|r  you are level %d  |cff9d9d9d(%s)|r"):format(level, RL.DungeonQuestMode() == "all" and "all related quests" or "journal list")
  if scanning then header = header .. ("  |cff9d9d9d(counting quests... %d%%)|r"):format(math.floor(scan.done / math.max(scan.total, 1) * 100)) end
  lines[1] = { text = header }
  local last
  for _, d in ipairs(ordered) do
    local g = group(d)
    local st0 = RL.DungeonStats(d)
    local finished = st0 and st0.total > 0 and st0.done == st0.total
    if (hideOut and g == 3) or (hideDone and finished) then hidden = hidden + 1
    else
    if g ~= last then
      last = g
      lines[#lines + 1] = { text = ({ "|cff40ff40For your level|r", "|cffffd100Coming up|r", "|cff9d9d9dYou have outlevelled these (quests may still be worth a visit)|r" })[g] }
    end
    local lo, hi = Levels(d)
    local st = RL.DungeonStats(d)
    local right
    if not st then right = scanning and "..." or ""
    elseif st.total == 0 then right = "|cff9d9d9d" .. ((RL.DungeonQuestMode() == "journal" and #(d.entries or {}) > 0) and "no journal quest" or "no quest data") .. "|r"
    else
      -- the progress you made comes last, right under the others' edge: 4/4 in green when everything is done
      local extra = {}
      if st.log > 0 then extra[#extra + 1] = ("|cff40ff40%d in log|r"):format(st.log) end
      if st.ok > 0 then extra[#extra + 1] = ("|cffffd100%d now|r"):format(st.ok) end
      if st.pre > 0 then extra[#extra + 1] = ("|cff66ccff%d chain|r"):format(st.pre) end
      if st.level > 0 and st.nextLevel then extra[#extra + 1] = ("|cff9d9d9d+%d at %d|r"):format(st.level, st.nextLevel) end
      local color = (st.done == st.total) and "|cff40ff40" or ((st.done > 0) and "|cffffffff" or "|cff9d9d9d")
      right = (#extra > 0 and (table.concat(extra, "  ") .. "   ") or "") .. ("%s%d/%d done|r"):format(color, st.done, st.total)
    end
    lines[#lines + 1] = {
      dungeon = d, onClick = function() Open(d) end,
      text = ("%s%s%s|r%s  |cff9d9d9d%d-%d|r"):format(finished and DONE_TICK or "", g == 3 and "|cff9d9d9d" or "|cffffffff", d.name, d.new and " |cff66ccff(new)|r" or "", lo, hi),
      right = right,
    }
    end
  end
  if hidden > 0 then
    lines[#lines + 1] = { text = ("|cff9d9d9d%d dungeon%s hidden by your list options (buttons at the top).|r"):format(hidden, hidden > 1 and "s" or "") }
  end
  return lines
end

-- 0.35: "shareable" / "not shareable" after the status (nothing when the data does not say)
local function Share(id)
  local x = RL.QuestExtra and RL.QuestExtra(id) or {}
  if x.shareable == true then return "  |cff40c040shareable|r" elseif x.shareable == false then return "  |cff9d9d9dnot shareable|r" end
  return ""
end
-- The quest's tooltip in the list: shareable, lead-in quests, items, its place in a chain
local function QuestTip(id)
  local x = RL.QuestExtra and RL.QuestExtra(id) or {}
  local body = {}
  if x.shareable == true then body[#body + 1] = "Shareable: once you have it, you can share it with your group."
  elseif x.shareable == false then body[#body + 1] = "Not shareable: everyone in the group picks it up for themselves." end
  if #(x.breadcrumbs or {}) > 0 then
    local n = {}
    for _, b in ipairs(x.breadcrumbs) do n[#n + 1] = RL.QuestNameById(b) end
    body[#body + 1] = "Lead-in (optional): " .. table.concat(n, ", ")
  end
  if x.breadcrumbFor then body[#body + 1] = "Leads to: " .. RL.QuestNameById(x.breadcrumbFor) end
  if #(x.bring or {}) > 0 then body[#body + 1] = "Bring: " .. RL.ItemNames(x.bring) end
  if x.given then body[#body + 1] = "You are given: " .. RL.ItemNames({ x.given }) end
  if x.next then body[#body + 1] = "Next quest: " .. RL.QuestNameById(x.next) end
  if x.repeatable then body[#body + 1] = "Repeatable." end
  if #body == 0 then return nil end
  return { RL.QuestNameById(id), table.concat(body, "\n") }
end
RL.DungeonQuestTip = QuestTip

-- The lines under a quest that is still to do: its lead-in quests (click: go to their giver), the items it needs or gives
local function ExtraLines(lines, it)
  local x = RL.QuestExtra and RL.QuestExtra(it.e.id) or {}
  if it.st == "done" then return end
  if it.st ~= "log" and #(x.breadcrumbs or {}) > 0 then
    local check = RL.StatusChecker()
    for _, b in ipairs(x.breadcrumbs) do
      local be = RL.QuestBaseEntry and RL.Lib() and RL.QuestBaseEntry(RL.Lib(), b, RL.PlayerMasks())
      local bst = be and check(be)
      if be and bst ~= "done" and bst ~= "excl" and bst ~= "toohigh" then
        local g = RL.QuestGiver and RL.QuestGiver(b)
        local step = { name = RL.QuestNameById(b), giver = g }
        lines[#lines + 1] = {
          text = ("      |cff9d9d9dlead-in:|r %s |cff9d9d9d%s%s|r"):format(step.name, RL.ChainWhere(g), bst == "log" and " (in your log)" or ""),
          onClick = function() RL.GoToStep(step) end,
          tip = { "Lead-in quest", "An optional quest that sends you to this one. Click: go to its giver." },
        }
      end
    end
  end
  if #(x.bring or {}) > 0 then lines[#lines + 1] = { text = "      |cff9d9d9dbring:|r " .. RL.ItemNames(x.bring) } end
  if x.given and it.st ~= "log" then lines[#lines + 1] = { text = "      |cff9d9d9dyou are given:|r " .. RL.ItemNames({ x.given }) } end
end

local function QuestLabel(e, d)
  return RL.LevelTag(e) .. " " .. RL.QuestNameById(e.id) .. RL.ChainTag(e.id) ..
    (RL.QuestStartsInside(e, d) and " |cffff9933(in dungeon)|r" or "")
end

local function DetailLines(forDungeon)
  local d = forDungeon or selected
  if not d then return {} end
  local lo, hi = Levels(d)
  local lines = { { text = ("|cffffd100%s|r  levels %d-%d%s"):format(d.name, lo, hi, d.new and "  |cff66ccff(new in Forever)|r" or ""), onClick = Back } }
  local st = RL.DungeonStats(d)
  if not st then
    lines[#lines + 1] = { text = "|cff9d9d9dCounting quests... reopen in a moment.|r" }
    return lines
  end
  if st.total == 0 then
    local others = #(d.entries or {})
    if RL.DungeonQuestMode() == "journal" and others > 0 then
      lines[#lines + 1] = { text = ("|cff9d9d9dNo journal quest here. Switch to \"All related\" to see the %d others.|r"):format(others) }
    else
      lines[#lines + 1] = { text = "|cff9d9d9dNo quest data for this dungeon in the database (common for the new Forever dungeons).|r" }
    end
    return lines
  end
  local color = (st.done == st.total) and "|cff40ff40" or ((st.done > 0) and "|cffffffff" or "|cff9d9d9d")
  lines[#lines + 1] = { text = ("%s%d/%d done|r  -  |cffffd100%d available now|r, %d in your log"):format(color, st.done, st.total, st.ok, st.log) }
  local waiting = {}
  if st.pre > 0 then waiting[#waiting + 1] = ("%d hidden behind a chain"):format(st.pre) end
  if st.level > 0 then waiting[#waiting + 1] = ("%d need a higher level"):format(st.level) end
  if #waiting > 0 then lines[#lines + 1] = { text = "|cff9d9d9d" .. table.concat(waiting, ", ") .. "|r" } end
  if st.nextLevel then
    lines[#lines + 1] = { text = ("|cff66ccffNext unlock: level %d|r  (%d quest%s) - a reason to come back later"):format(st.nextLevel, st.nextCount, st.nextCount > 1 and "s" or "") }
  end

  local groups = { ok = {}, pre = {}, level = {}, finished = {}, other = {}, rep = {} }
  for _, it in ipairs(st.list) do
    local key = (it.st == "ok" and "ok") or (it.st == "pre" and "pre") or (it.st == "level" and "level")
      or ((it.st == "done" or it.st == "log") and "finished") or "other"
    -- 0.35: repeatable quests go to a folded section of their own at the end
    if RL.QuestExtra and RL.QuestExtra(it.e.id).repeatable then key = "rep" end
    table.insert(groups[key], it)
  end
  for _, list in pairs(groups) do
    table.sort(list, function(a, b) if a.e.lvl ~= b.e.lvl then return a.e.lvl < b.e.lvl end return a.e.id < b.e.id end)
  end
  local function title(text, n) return { text = ("|cffffd100%s|r |cff9d9d9d(%d)|r"):format(text, n) } end

  if #groups.ok > 0 then
    lines[#lines + 1] = title("Available now", #groups.ok)
    for _, it in ipairs(groups.ok) do
      lines[#lines + 1] = { text = QuestLabel(it.e, d), right = STATUS_TEXT.ok .. Share(it.e.id), tip = QuestTip(it.e.id), onClick = ChainClick(it.e) }
      ExtraLines(lines, it)
    end
  end
  if #groups.pre > 0 then
    lines[#lines + 1] = title("Hidden behind a chain - click one for the steps", #groups.pre)
    for _, it in ipairs(groups.pre) do
      local ch = ChainOf(it.e.id)
      local right = "|cff66ccffchain|r"
      if ch then
        -- 0.35: where you are in the chain: the first step not done yet, out of all the steps to this quest
        local idx = RL.ChainNext(ch) or #ch.steps
        right = ("|cff66ccffstep %d of %d|r"):format(idx, #ch.steps)
      end
      local id = it.e.id
      lines[#lines + 1] = { text = QuestLabel(it.e, d), right = right .. Share(id), onClick = ChainOpener(id), tip = QuestTip(id) }
      ExtraLines(lines, it)
    end
  end
  if #groups.level > 0 then
    lines[#lines + 1] = title("Need a higher level", #groups.level)
    for _, it in ipairs(groups.level) do
      lines[#lines + 1] = { text = QuestLabel(it.e, d), right = ("|cff808080needs level %d|r"):format(it.e.lvl) .. Share(it.e.id), tip = QuestTip(it.e.id), onClick = ChainClick(it.e) }
    end
  end
  if #groups.finished > 0 then
    lines[#lines + 1] = title("Done or in your log", #groups.finished)
    for _, it in ipairs(groups.finished) do
      lines[#lines + 1] = { text = QuestLabel(it.e, d), right = STATUS_TEXT[it.st] .. (it.st == "log" and Share(it.e.id) or ""), tip = QuestTip(it.e.id), onClick = ChainClick(it.e) }
      if it.st == "log" then ExtraLines(lines, it) end
    end
  end
  if #groups.other > 0 then
    lines[#lines + 1] = title("Not obtainable", #groups.other)
    for _, it in ipairs(groups.other) do
      lines[#lines + 1] = { text = QuestLabel(it.e, d), right = STATUS_TEXT[it.st] or "", tip = QuestTip(it.e.id) }
    end
  end
  if #groups.rep > 0 then
    local open = RouteLiteDB and RouteLiteDB.dgShowRepeat == true
    lines[#lines + 1] = { text = ("|cffffd100%s Repeatable quests|r |cff9d9d9d(%d) - click to %s|r"):format(open and "-" or "+", #groups.rep, open and "fold" or "show"),
      onClick = function() if RouteLiteDB then RouteLiteDB.dgShowRepeat = not open or nil end; RL.DungeonsRefresh() end }
    if open then
      for _, it in ipairs(groups.rep) do
        lines[#lines + 1] = { text = QuestLabel(it.e, d), right = (STATUS_TEXT[it.st] or (it.st == "level" and ("|cff808080needs level %d|r"):format(it.e.lvl)) or "") .. Share(it.e.id), tip = QuestTip(it.e.id) }
      end
    end
  end
  return lines
end

-- The steps to a quest that is hidden behind a chain, in order, with who gives each one and where
local function ChainLines(forQuest)
  local qid = forQuest or chainFor
  if not qid then return {} end
  local lines = { { text = ("|cffffd100Steps to get|r %s"):format(RL.QuestNameById(qid)), onClick = function() mode, chainFor, offset = "detail", nil, 0; RL.DungeonsRefresh() end } }
  local ch = ChainOf(qid)
  if not ch then
    lines[#lines + 1] = { text = "|cff9d9d9dNo chain information for this quest.|r" }
    return lines
  end
  local idx, step, kind = RL.ChainNext(ch)
  if step then
    local msg
    if kind == "pick" then msg = ("|cff66ccffNext: pick up '%s'|r %s - click to go there"):format(step.name, RL.ChainWhere(step.giver))
    elseif kind == "level" then msg = ("|cffffd100Next: reach level %d, then pick up '%s'|r %s"):format(step.e.lvl, step.name, RL.ChainWhere(step.giver))
    elseif kind == "log" then msg = ("|cff40ff40Finish '%s' (it is in your log), then come back here.|r"):format(step.name)
    else msg = ("|cffffd100Blocked at '%s': something else is missing.|r"):format(step.name) end
    lines[#lines + 1] = { text = msg, onClick = (kind == "pick" or kind == "level") and function() RL.GoToStep(step) end or nil }
  else
    lines[#lines + 1] = { text = "|cff40ff40Every step is done: the quest should be available.|r" }
  end
  if ch.incomplete then
    lines[#lines + 1] = { text = "|cffffd100This chain may be incomplete: a prerequisite is missing from the database.|r" }
  end
  if (ch.total or #ch.steps) > 1 then
    local doneN = 0
    for _, s in ipairs(ch.steps) do if s.st == "done" then doneN = doneN + 1 end end
    if #ch.steps == 1 then
      lines[#lines + 1] = { text = ("|cff9d9d9dThis quest starts a chain of %d quests.|r"):format(ch.total) }
    else
      lines[#lines + 1] = { text = ("|cff9d9d9dThis quest is step %d of %d of its chain. You have done %d of the %d before it.|r"):format(#ch.steps, ch.total or #ch.steps, doneN, #ch.steps - 1) }
    end
  end
  for i, s in ipairs(ch.steps) do
    local right
    if s.st == "done" then right = "|cff40ff40done|r"
    elseif s.st == "log" then right = "|cff40ff40in your log|r"
    elseif s.st == "ok" then right = "|cffffd100available now|r"
    elseif s.st == "level" then right = ("|cff808080needs level %d|r"):format(s.e.lvl)
    else right = "|cff808080waits for an earlier step|r" end
    local isTarget = (s.id == qid)
    lines[#lines + 1] = {
      text = ("%s%d.|r %s %s%s"):format(i == idx and "|cff66ccff" or "|cff9d9d9d", i, RL.LevelTag(s.e), s.name, isTarget and "  |cffffd100<- the quest you want|r" or ""),
      right = right, onClick = (s.st ~= "done") and function() RL.GoToStep(s) end or nil,
    }
    if s.st ~= "done" and not isTarget then
      lines[#lines + 1] = { text = "      |cff9d9d9d" .. RL.ChainWhere(s.giver) .. "|r", onClick = function() RL.GoToStep(s) end }
    end
    if s.alts and s.st ~= "done" then
      local n = { s.name }
      for _, a in ipairs(s.alts) do n[#n + 1] = RL.QuestNameById(a) end
      lines[#lines + 1] = { text = "      |cff66ccffYou just need 1 of these:|r " .. table.concat(n, ", or ") }
    end
  end
  local x = RL.QuestExtra and RL.QuestExtra(qid) or {}
  if x.next then
    local nx = x.next
    lines[#lines + 1] = { text = ("|cff9d9d9dNext quest:|r %s |cff9d9d9d(%d more after this one)|r"):format(RL.QuestNameById(nx), ch.after or 1),
      onClick = ChainOpener(nx) }
  end
  return lines
end

-- Opens one dungeon in a window of its own, so several dungeons can be compared side by side
function RL.DungeonDetach(d)
  if not (d and RL.WindowOpen) then return end
  RL.WindowOpen("dungeon:" .. d.name, d.name .. " - quests", function()
    detaching = true
    local ok, lines = pcall(DetailLines, d)
    detaching = false
    return ok and lines or {}
  end)
end

-- Opens the steps of one chain in a window of its own
function RL.ChainDetach(id)
  if not (id and RL.WindowOpen) then return end
  RL.WindowOpen("chain:" .. tostring(id), "Steps to get " .. tostring(RL.QuestNameById(id)), function()
    detaching = true
    local ok, lines = pcall(ChainLines, id)
    detaching = false
    return ok and lines or {}
  end)
end

RL.DungeonListLines = function() return ListLines() end   -- the whole list, scrolled or not (tests)

function RL.DungeonsRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if RL.WindowRefreshAll then RL.WindowRefreshAll() end      -- the detached windows follow along
  if not (frame and frame:IsShown()) then return end
  local lines
  if mode == "chain" and chainFor then lines = ChainLines(chainFor)
  elseif mode == "detail" and selected then lines = DetailLines(selected)
  else lines = ListLines() end
  local maxOffset = math.max(0, #lines - PROWS)
  if offset > maxOffset then offset = maxOffset end
  if frame.scrollBar then frame.scrollBar.Update(offset, #lines) end
  for i, row in ipairs(rows) do
    local l = lines[offset + i]
    if l then
      -- a line with no figures on the right gets the whole row, so nothing is cut short
      row.text:SetWidth((l.right and l.right ~= "") and 296 or 530)
      row.text:SetText(l.text or ""); row.right:SetText(l.right or ""); row.dungeon = l.dungeon; row.onClick = l.onClick; row.tip = l.tip
      if l.dungeon and mode == "list" then row.lfg:Show() else row.lfg:Hide() end
      row:Show()
    else
      row:Hide(); row.dungeon = nil; row.onClick = nil; row.tip = nil
    end
  end
  frame.actions:SetShown(mode == "detail" and selected ~= nil)
  if frame.mapBtn then frame.mapBtn:SetShown(mode == "detail" and selected ~= nil) end
  frame.listOpts:SetShown(mode == "list")
  frame.hideOutBtn:SetText(RL.DungeonListOption("dgHideOut") and "Show outlevelled" or "Hide outlevelled")
  frame.hideDoneBtn:SetText(RL.DungeonListOption("dgHideDone") and "Show finished" or "Hide finished")
  frame.modeBtn:SetText(RL.DungeonQuestMode() == "all" and "All related" or "Journal list")
end

local function EnsureFrame()
  if frame then return end
  frame = CreateFrame("Frame", "RouteLiteDungeons", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("dungeons", frame) end
  frame:SetSize(560, 70 + PROWS * 16)
  frame:SetFrameStrata("DIALOG")
  -- to the left of the guide: the quest window is docked under it, and the game's own tracker owns the right side
  if RL.frame then frame:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -6, 0) else frame:SetPoint("CENTER") end
  if RL.Style then RL.Style(frame, 0.92) end
  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -8); title:SetText("Dungeons")
  frame.titleFS = title                               -- 0.53: the "?" sits after it
  if RL.AddHelpQ then RL.AddHelpQ(frame, "dungeons", "title") end
  frame.modeBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.modeBtn:SetSize(100, 18); frame.modeBtn:SetPoint("TOPLEFT", 88, -5)   -- 0.53: room for the ?
  local mfs = frame.modeBtn.GetFontString and frame.modeBtn:GetFontString()
  if mfs and mfs.SetWidth then mfs:SetWidth(92) end
  frame.modeBtn:SetScript("OnClick", function() RL.DungeonQuestModeToggle() end)
  if RL.AddTooltip then
    RL.AddTooltip(frame.modeBtn, "Which quests are listed",
      "Journal list: the quests you really do for the dungeon: given by NPCs outside (Deviate Hides), picked up inside it (The Glowing Shard), and the end of each chain. All related: also the chain steps that are only 'go and talk to someone' and other quests tied to the dungeon.")
  end
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 10, 8)
  hint:SetText("|cff9d9d9dClick a dungeon for its quests. Shift-click: own window. LFG: Looking For Group window.|r")

  -- Actions shown in the detail view
  frame.actions = CreateFrame("Frame", nil, frame)
  -- 0.37.5: laid out from the x leftwards, wide enough for their labels, and clear of the Journal list button
  frame.actions:SetSize(340, 18); frame.actions:SetPoint("TOPRIGHT", -26, -5)
  local function action(text, w, x, fn, tipTitle, tip)
    local b = CreateFrame("Button", nil, frame.actions, "UIPanelButtonTemplate")
    b:SetSize(w, 18); b:SetText(text); b:SetPoint("RIGHT", x, 0); b:SetScript("OnClick", fn)
    local fs = b.GetFontString and b:GetFontString()
    if fs and fs.SetWidth then fs:SetWidth(w - 8) end
    if RL.AddTooltip then RL.AddTooltip(b, tipTitle, tip) end
    return b
  end
  action("Back", 50, 0, Back, "Back", "Return to the list of dungeons.")
  action("Travel", 58, -54, function()
    if selected and RL.SetDestination then
      local z = RL.ZoneInfo and RL.ZoneInfo(selected.map) or { map = selected.map, name = RL.MapName(selected.map), min = 1, max = 60 }
      RL.SetDestination(z); frame:Hide()
    end
  end, "Travel to the entrance", "Gives you the steps to reach the zone where this dungeon's entrance is, and sets a map waypoint.")
  action("LFM chat", 72, -116, function() if selected then RL.Print("Chat box filled: " .. RL.DungeonLfmMessage(selected)) end end,
    "LFM chat message", "Puts \"LFM <dungeon>\" in your chat box. Pick the channel and press Enter to send it.")
  action("New window", 98, -240, function() if selected then RL.DungeonDetach(selected) end end,
    "Open this dungeon in its own window",
    "Puts this dungeon's quests in a window of its own that you can drag anywhere. Open several and compare dungeons side by side; each one closes with its own x.")
  action("LFG", 44, -192, function() if selected then RL.OpenGroupFinder(selected) end end,
    "Open the Looking For Group window", "Opens the game's Group Finder so you can list a group or look for one for this dungeon.")

  -- 0.43.8: the game's own map of the dungeon
  frame.mapBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.mapBtn:SetSize(96, 18); frame.mapBtn:SetPoint("BOTTOMRIGHT", -8, 5); frame.mapBtn:SetText("Dungeon map")
  frame.mapBtn:SetScript("OnClick", function() if selected and RL.DungeonMapOpen then RL.DungeonMapOpen(selected) end end)
  frame.mapBtn:Hide()
  if RL.AddTooltip then RL.AddTooltip(frame.mapBtn, "Dungeon map", "Opens this dungeon's map in a window: where you come in, its bosses in order (the ones your quests need in orange), quest NPCs inside, and your quests there. One tab per wing and floor.") end

  -- 0.35: list options, shown on the list of dungeons
  frame.listOpts = CreateFrame("Frame", nil, frame)
  frame.listOpts:SetSize(240, 18); frame.listOpts:SetPoint("TOPRIGHT", -72, -5)
  frame.hideOutBtn = CreateFrame("Button", nil, frame.listOpts, "UIPanelButtonTemplate")
  frame.hideOutBtn:SetSize(122, 18); frame.hideOutBtn:SetPoint("RIGHT", -114, 0)
  frame.hideOutBtn:SetScript("OnClick", function() RL.DungeonListOptionToggle("dgHideOut") end)
  frame.hideDoneBtn = CreateFrame("Button", nil, frame.listOpts, "UIPanelButtonTemplate")
  frame.hideDoneBtn:SetSize(110, 18); frame.hideDoneBtn:SetPoint("RIGHT", 0, 0)
  frame.hideDoneBtn:SetScript("OnClick", function() RL.DungeonListOptionToggle("dgHideDone") end)
  if RL.AddTooltip then
    RL.AddTooltip(frame.hideOutBtn, "Outlevelled dungeons", "Hides the dungeons whose level range is below your level (their quests may still give something). Click again to show them.")
    RL.AddTooltip(frame.hideDoneBtn, "Finished dungeons", "Hides the dungeons where you have done every quest (the green check). Click again to show them.")
  end

  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta); RL.DungeonsRefresh() end)
  if RL.ScrollBarAdd then RL.ScrollBarAdd(frame, 28, PROWS, 16) end
  rows = {}
  for i = 1, PROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(542, 16); b:SetPoint("TOPLEFT", 8, -28 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(296); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT", -46, 0); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(196); b.right:SetWordWrap(false)
    b.lfg = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
    b.lfg:SetSize(40, 14); b.lfg:SetText("LFG"); b.lfg:SetPoint("RIGHT", 0, 0)
    b.lfg:SetScript("OnClick", function() if b.dungeon then RL.OpenGroupFinder(b.dungeon) end end)
    if RL.AddTooltip then RL.AddTooltip(b.lfg, "Looking For Group", "Opens the game's Group Finder so you can list a group or look for one for this dungeon.") end
    b:SetScript("OnEnter", function(self)
      if self.tip and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip[1], 1, 0.82, 0)
        GameTooltip:AddLine(self.tip[2], 1, 1, 1, true); GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self)
      -- shift-click a dungeon to open it in a window of its own, next to the ones already open
      if IsShiftKeyDown and IsShiftKeyDown() and self.dungeon then RL.DungeonDetach(self.dungeon); return end
      if self.onClick then self.onClick() end
    end)
    rows[i] = b
  end
  frame:Hide()
end

function RL.DungeonsFrame() return frame end

function RL.DungeonsToggle()
  EnsureFrame()
  if frame:IsShown() then frame:Hide(); return end
  mode, selected, chainFor, offset = "list", nil, nil, 0
  RL.DungeonsReadLfg()
  frame:Show()
  RL.DungeonsRefresh()
  StartScan(function() RL.DungeonsRefresh() end)
  if scan.state == "running" then
    C_Timer.After(0.3, function() RL.DungeonsRefresh() end)
  end
end

function RL.DungeonsIsShown() return frame ~= nil and frame:IsShown() end
function RL.DungeonsScanState() return scan.state end

-- /rlite dungeons          open the window
-- /rlite dungeons <name>   open the detail of one dungeon
-- /rlite lfg               report what the game's Looking For Group tool exposes
function RL.DungeonsCommand(arg)
  arg = (arg or ""):lower()
  EnsureFrame()
  if arg == "" then RL.DungeonsToggle(); return end
  if arg == "mode" then RL.DungeonModeToggle(); RL.Print("Dungeon mode: " .. (RL.DungeonModeEnabled() and "on" or "off")); return end
  if arg == "hide outlevelled" or arg == "hide old" then RL.DungeonListOptionToggle("dgHideOut"); RL.Print("Outlevelled dungeons: " .. (RL.DungeonListOption("dgHideOut") and "hidden" or "shown")); return end
  if arg == "hide finished" or arg == "hide done" then RL.DungeonListOptionToggle("dgHideDone"); RL.Print("Finished dungeons: " .. (RL.DungeonListOption("dgHideDone") and "hidden" or "shown")); return end
  local which = arg:match("^quests%s*(%a*)")
  if which then
    if which == "drops" or which == "boss" then which = "journal" end
    if which == "all" or which == "journal" then RouteLiteDB.dungeonQuests = which else RL.DungeonQuestModeToggle() end
    RL.Print("Dungeon list: " .. (RL.DungeonQuestMode() == "all" and "all related quests" or "journal list"))
    RL.DungeonsRefresh()
    return
  end
  for _, d in ipairs(CATALOG) do
    if d.name:lower():find(arg, 1, true) then
      RL.DungeonsReadLfg()
      mode, selected, chainFor, offset = "detail", d, nil, 0
      frame:Show(); RL.DungeonsRefresh(); StartScan(function() RL.DungeonsRefresh() end)
      return
    end
  end
  RL.Print("No dungeon matches '" .. arg .. "'.")
end

function RL.LfgReport()
  local acts = RL.LfgActivities()
  RL.Print(("Looking For Group tool: %d activities read. C_LFGList: %s, PVEFrame_ShowFrame: %s, ToggleLFGParentFrame: %s."):format(
    #acts, C_LFGList and "yes" or "no", PVEFrame_ShowFrame and "yes" or "no", ToggleLFGParentFrame and "yes" or "no"))
  for i = 1, math.min(#acts, 8) do print(("  %s (%s-%s)"):format(acts[i].name, tostring(acts[i].min), tostring(acts[i].max))) end
end
