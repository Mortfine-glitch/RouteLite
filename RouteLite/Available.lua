-- Real-time available quests: QuestieDB filtered by level, race, class, prerequisite and exclusive quests.
-- Assumptions about the data shapes (check with /rlite avail debug):
--  requiredRaces/requiredClasses = bit masks (nil or 0 = all), preQuestSingle/preQuestGroup/exclusiveTo = ID lists.
local _, RL = ...

local MAX_ROWS, CHUNK = 10, 60
local index, built, building = {}, false, false
local stats = { scanned = 0, kept = 0, race = 0, class = 0, nostart = 0, nomap = 0, excluded = 0, side = 0 }

-- 0.33: a quest whose every giver is friendly to the OTHER side only (QuestieDB friendlyToFaction "A" / "H") is not for
-- you: a Horde quest in the Barrens with no race limit used to show up for an Alliance character. A giver with no side
-- recorded is kept (unknown is not the same as hostile).
local function OtherSideOnly(lib, npcs)
  local me = RL.SideLetter and RL.SideLetter()
  if not (me and lib.Npc and lib.Npc.friendlyToFaction) then return false end
  local known = 0
  for _, id in ipairs(npcs) do
    local ok, f = pcall(lib.Npc.friendlyToFaction, id)
    if ok and type(f) == "string" and f ~= "" then
      if f:find(me, 1, true) then return false end
      known = known + 1
    else
      return false
    end
  end
  return known > 0
end
RL.QuestOtherSideOnly = OtherSideOnly
local soon = false
local view, offset, nameCache = "now", 0, {}   -- view: "now" (Available Now) or "all" (All quests)
local frame, rows

local function AsList(v)
  if type(v) == "number" then return { math.abs(v) } end
  local out = {}
  if type(v) == "table" then
    for _, x in ipairs(v) do if type(x) == "number" then out[#out + 1] = math.abs(x) end end
  end
  return out
end

local function HasBit(mask, bit) return math.floor(mask / bit) % 2 == 1 end

-- ===== Difficulty =====
-- A quest has two levels: the level needed to pick it up (e.lvl) and its real level (e.qlvl, the level of its mobs and
-- objectives). Only the real level tells how hard it is. Colors follow the game: grey 5+ below, green 3-4 below,
-- yellow within 2, orange 3-4 above, red 5+ above.
local AHEAD_MODES = { 2, 4, 99 }
local AHEAD_LABEL = { [2] = "Hardest suggested: yellow", [4] = "Hardest suggested: orange", [99] = "Hardest suggested: red" }

function RL.MaxAhead() return (RouteLiteDB and RouteLiteDB.maxAhead) or 2 end
function RL.DifficultyLabel() return AHEAD_LABEL[RL.MaxAhead()] or AHEAD_LABEL[2] end

function RL.DifficultyCycle()
  local cur = RL.MaxAhead()
  local nextMode = AHEAD_MODES[1]
  for i, m in ipairs(AHEAD_MODES) do if m == cur then nextMode = AHEAD_MODES[(i % #AHEAD_MODES) + 1] end end
  if RouteLiteDB then RouteLiteDB.maxAhead = nextMode end
  if RL.ZoneStatsReset then RL.ZoneStatsReset() end
  if RL.AvailRefresh then RL.AvailRefresh() end
  if RL.RouteRebuild then RL.RouteRebuild() end
  if RL.ArrowRetarget then RL.ArrowRetarget() end
  if RL.Refresh then RL.Refresh() end
end

-- The colour of a quest level, grey to red. The game's own colours (GetQuestDifficultyColor) when the client has them,
-- the same steps otherwise. Only for your current level: another level uses the steps below.
local function OwnDiffColor(qlvl, level)
  local d = (qlvl or 1) - (level or UnitLevel("player"))
  if d >= 5 then return "ff4040" elseif d >= 3 then return "ff8040" elseif d >= -2 then return "ffff00"
  elseif d >= -4 then return "40c040" else return "808080" end
end

local function Hex(c)
  local function b(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 0) * 255 + 0.5))) end
  return ("%02x%02x%02x"):format(b(c.r), b(c.g), b(c.b))
end

function RL.DiffColor(qlvl, level)
  if level == nil and GetQuestDifficultyColor then
    local ok, c = pcall(GetQuestDifficultyColor, qlvl or 1)
    if ok and type(c) == "table" and c.r then return Hex(c) end
  end
  return OwnDiffColor(qlvl, level)
end

-- Grey: the quest gives little or nothing at your level (the same steps as the colours above)
function RL.QuestIsGrey(qlvl, level) return OwnDiffColor(qlvl, level) == "808080" end

function RL.QuestLevelOf(e) return e.qlvl or e.lvl end

-- 0.43.4: low-level quests. "show", "grey" (hide grey, the default) or "green" (hide grey and green). Applies to what you
-- can pick up (Quests here, the arrow, the ! on the world map, the quest-giver preview), never to your log; the "All"
-- view still lists them.
local LOW_MODES = { "grey", "green", "show" }
local LOW_LABEL = { show = "show all", grey = "hide grey", green = "hide grey and green" }
function RL.LowQuestMode() return (RouteLiteDB and RouteLiteDB.lowQuests) or "grey" end
function RL.LowQuestLabel() return LOW_LABEL[RL.LowQuestMode()] or LOW_LABEL.grey end
function RL.LowQuestCycle()
  if not RouteLiteDB then return end
  local cur, nxt = RL.LowQuestMode(), LOW_MODES[1]
  for i, m in ipairs(LOW_MODES) do if m == cur then nxt = LOW_MODES[i % #LOW_MODES + 1] end end
  RouteLiteDB.lowQuests = nxt
  if RL.ZoneStatsReset then RL.ZoneStatsReset() end
  if RL.AvailRefresh then RL.AvailRefresh() end
  if RL.QuestMapRefresh then RL.QuestMapRefresh(true) end
  if RL.ArrowRetarget then RL.ArrowRetarget() end
end
function RL.QuestTooLow(e, level)
  local mode = RL.LowQuestMode()
  if mode == "show" then return false end
  local c = OwnDiffColor(RL.QuestLevelOf(e), level)
  if c == "808080" then return true end
  return mode == "green" and c == "40c040"
end
function RL.IsTooHard(e, level) return RL.QuestLevelOf(e) - (level or UnitLevel("player")) > RL.MaxAhead() end
function RL.LevelTag(e) return ("|cff%s[%d]|r"):format(RL.DiffColor(RL.QuestLevelOf(e)), RL.QuestLevelOf(e)) end

local function PlayerMasks()
  local lib = RL.Lib()
  local _, _, raceID = UnitRace("player")
  local _, _, classID = UnitClass("player")
  local rm = lib and lib.Enum and lib.Enum.raceMaskById and lib.Enum.raceMaskById[raceID]
  return rm, 2 ^ (classID - 1)
end

-- Static filter (race, class, known quest-giver NPC and zone), applied once
local function Process(lib, id, rm, cm)
  local q = lib.Quest
  stats.scanned = stats.scanned + 1
  -- content of another version of the game that Forever does not have (Exclusions.lua)
  if RL.IsExcludedQuest and RL.IsExcludedQuest(lib, id) then stats.excluded = stats.excluded + 1; return end
  local function c(fn)
    if not fn then return nil end
    local ok, v = pcall(fn, id)
    if ok then return v end
    return nil
  end
  local races = c(q.requiredRaces)
  if type(races) == "number" and races ~= 0 and rm and not HasBit(races, rm) then stats.race = stats.race + 1; return end
  local classes = c(q.requiredClasses)
  if type(classes) == "number" and classes ~= 0 and not HasBit(classes, cm) then stats.class = stats.class + 1; return end
  local by = c(q.startedBy)
  local npcs = type(by) == "table" and type(by[1]) == "table" and by[1]
  local start
  if not npcs or #npcs == 0 then
    -- 0.48.2: a quest that starts from an item or an object (Data\ForeverExtra.lua): listed at the mob that drops the
    -- item or at the object; a world drop, or a mob or object with no place in the data, is left out
    start = RL.ForeverItemStartSpot and RL.ForeverItemStartSpot(lib, id, by)
    if not start then stats.nostart = stats.nostart + 1; return end
    npcs = {}
  elseif OtherSideOnly(lib, npcs) then stats.side = stats.side + 1; return end
  local spot = start or RL.FirstSpawn(lib, npcs)
  if not spot then stats.nomap = stats.nomap + 1; return end
  stats.kept = stats.kept + 1
  index[#index + 1] = {
    id = id, lvl = tonumber(c(q.requiredLevel)) or 0, maxLvl = tonumber(c(q.requiredMaxLevel)) or 0,
    qlvl = (function() local ql = tonumber(c(q.questLevel)); if ql and ql > 0 then return ql end end)(),
    pre1 = AsList(c(q.preQuestSingle)), preG = AsList(c(q.preQuestGroup)), excl = AsList(c(q.exclusiveTo)),
    map = spot.map, x = spot.x, y = spot.y, npc = spot.npc, givers = npcs,
    area = (function() local z = c(q.zoneOrSort); if type(z) == "number" and z > 0 then return z end end)(),
    nextQ = (function() local n = c(q.nextQuestInChain); if type(n) == "table" then n = n[1] end; return tonumber(n) or 0 end)(),
    skill = RL.QuestSkill(id, c(q.requiredSkill)),
    start = start and start.kind or nil,
    season = RL.QuestSeason and RL.QuestSeason(id, c(q.zoneOrSort)) or nil,
  }
  local e = index[#index]
  if e.season and RL.SeasonNoteGivers then RL.SeasonNoteGivers(npcs) end
end

-- Chain start: no prerequisite quest, and another quest follows it
-- (either nextQuestInChain, or an indexed quest that lists it as a prerequisite).
local function MarkChains()
  local prereqOf = {}
  for _, e in ipairs(index) do
    for _, x in ipairs(e.pre1) do prereqOf[x] = true end
    for _, x in ipairs(e.preG) do prereqOf[x] = true end
  end
  local n = 0
  for _, e in ipairs(index) do
    e.chain = (#e.pre1 == 0 and #e.preG == 0) and (e.nextQ > 0 or prereqOf[e.id] == true)
    if e.chain then n = n + 1 end
  end
  stats.chains = n
end

-- ===== 0.39.1: doing work only when something changed =====
-- RL.LogVersion() goes up whenever the game says your quest log, your level or your zone changed. The timers that
-- rebuild a list (tracker, quests here, route) compare it, with where you stand, to what they saw last time and skip
-- the work when nothing moved. A direct call (a click, a setting) always does the full work.
local logVersion = 0
function RL.LogVersion() return logVersion end
function RL.LogChanged() logVersion = logVersion + 1 end
do
  local vev = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED",
                       "PLAYER_LEVEL_UP", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
    pcall(vev.RegisterEvent, vev, e)
  end
  vev:SetScript("OnEvent", function() logVersion = logVersion + 1 end)
end

-- A cheap "has anything changed?" check for a timer. `step`: how far (in map %) you may walk before it counts as a
-- change; `maxAge`: seconds after which the work is done anyway (glows fading, distances). Returns true when the
-- caller should do its work.
function RL.ChangeGate(state, step, maxAge)
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local x, y = 0, 0
  if map and RL.PlayerPos then
    local px, py = RL.PlayerPos(map)
    if px and py then x, y = px * 100, py * 100 end
  end
  local now = (GetTime and GetTime()) or 0
  local lvl = UnitLevel and UnitLevel("player") or 0
  if state.v == logVersion and state.map == map and state.lvl == lvl and state.x and math.abs(state.x - x) < step
     and math.abs(state.y - y) < step and now - (state.t or 0) < maxAge then
    return false
  end
  state.v, state.map, state.lvl, state.x, state.y, state.t = logVersion, map, lvl, x, y, now
  return true
end

-- the completed quests, kept until you turn in, abandon or take a quest (the game's list is rebuilt from scratch on
-- every call, hundreds of entries at mid levels)
local doneCache, doneVersion
local function CompletedSet()
  if doneCache and doneVersion == logVersion then return doneCache end
  local set = {}
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
    local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
    if ok and type(ids) == "table" then
      for _, id in ipairs(ids) do set[id] = true end
      doneCache, doneVersion = set, logVersion
      return set
    end
  end
  return setmetatable(set, { __index = function(_, id) return C_QuestLog.IsQuestFlaggedCompleted(id) end })
end

local function LogSet()
  local set = {}
  local n = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or 0
  for i = 1, n do
    local info = C_QuestLog.GetInfo(i)
    if info and not info.isHeader and info.questID then set[info.questID] = true end
  end
  return set
end

-- Dynamic status: "ok", "have", "toohigh", "skill" (0.40.2: a profession you lack), "excl", "pre" or "level". The second value is the blocking quest ID for "pre".
-- 0.40.2: quests locked behind a profession. { skill line ID, minimum } from the quest data (Questie's requiredSkill,
-- else RouteLite's Data/Skills.lua). Your skills come from the Professions module; an unknown skill never hides a quest.
function RL.QuestSkill(id, fromLib)
  local s = fromLib
  if type(s) ~= "table" or not tonumber(s[1]) then s = RL.DATA and RL.DATA.QSKILL and RL.DATA.QSKILL[id] end
  if type(s) ~= "table" or not tonumber(s[1]) or tonumber(s[1]) <= 0 then return nil end
  return { tonumber(s[1]), tonumber(s[2]) or 0 }
end

function RL.HasQuestSkill(skill)
  if not (RL.SkillRank and skill) then return true end
  local rank = RL.SkillRank(skill[1])
  if rank == nil then return true end           -- a skill RouteLite can't read: leave the quest alone
  return rank > 0 and rank >= (skill[2] or 0)
end

local function Status(e, level, done, inlog)
  if done[e.id] or inlog[e.id] then return "have" end
  -- 0.47.9: a quest you hid, or that its giver did not offer you (Hidden.lua): gone from every list, the arrow and the map
  if RL.QuestHidden and RL.QuestHidden(e.id) then return "hidden" end
  -- 0.48.3: a holiday quest outside its event (Seasons.lua)
  if e.season and RL.SeasonOn and not RL.SeasonOn(e.season, e.givers) then return "season" end
  if e.maxLvl > 0 and level > e.maxLvl then return "toohigh" end
  if e.skill and not RL.HasQuestSkill(e.skill) then return "skill" end
  for _, x in ipairs(e.excl) do if done[x] or inlog[x] then return "excl" end end
  if #e.pre1 > 0 then
    local okp = false
    for _, x in ipairs(e.pre1) do if done[x] then okp = true; break end end
    if not okp then return "pre", e.pre1[1] end
  end
  for _, x in ipairs(e.preG) do if not done[x] then return "pre", x end end
  if level < e.lvl then return "level" end
  return "ok"
end

local RANK = { ok = 1, have = 2, level = 3, pre = 4 }

-- Subzone scope. "sub": in "Available Now", keep quests of the subzone you stand in; "zone": the whole zone.
-- A quest anchored to a named subzone (zoneOrSort) is matched by name. A quest only tied to the parent zone
-- falls back to a distance check (map percent) around you, set with /rlite avail range N.
local scope, range = "sub", 12
local areaNames = {}

local function AreaName(areaId)
  local n = areaNames[areaId]
  if n == nil then
    local ok, nm = pcall(function() return C_Map.GetAreaInfo(areaId) end)
    n = (ok and type(nm) == "string" and nm ~= "" and nm) or false
    areaNames[areaId] = n
  end
  return n
end

local function CurrentPlace()
  local sub = (GetSubZoneText and GetSubZoneText()) or ""
  local zone = (GetZoneText and GetZoneText()) or ""
  return sub, zone
end

local function InScope(e, sub, zone, hasPos)
  if scope ~= "sub" or sub == "" then return true end
  local an = e.area and AreaName(e.area)
  if an and an:lower() ~= zone:lower() then
    return an:lower() == sub:lower()      -- quest anchored to a named subzone
  end
  if hasPos then return e.dist <= range end -- parent-zone quest: use distance
  return true
end
RL.AvailInScope = InScope

-- "now"  : quests you can accept right now (plus the ones opening within 2 levels if /rlite avail soon is on).
-- "all"  : every quest of the zone you have not finished, with the reason when it is locked.
local function Gather(which, ignoreScope, mapOverride)
  which = which or view
  local list = {}
  local map = mapOverride or C_Map.GetBestMapForUnit("player")
  if not map then return list end
  local level = UnitLevel("player")
  local done, inlog = CompletedSet(), LogSet()
  local sub, zone = CurrentPlace()
  local px, py
  local pos = (not mapOverride) and C_Map.GetPlayerMapPosition(map, "player") or nil
  if pos then px, py = pos:GetXY(); px, py = px * 100, py * 100 end
  for _, e in ipairs(index) do
    if e.map == map then
      local st, blocker = Status(e, level, done, inlog)
      local keep
      e.dist = px and (((e.x - px) ^ 2 + (e.y - py) ^ 2) ^ 0.5) or 0
      if which == "all" then
        keep = (RANK[st] ~= nil) and not done[e.id]
      else
        keep = (st == "ok") or (soon and st == "level" and e.lvl <= level + 2)
        if keep and RL.QuestTooLow(e, level) then keep = false end          -- 0.43.4
        if keep and not ignoreScope then keep = InScope(e, sub, zone, px ~= nil) end
      end
      if keep then
        list[#list + 1] = { e = e, st = st, blocker = blocker, locked = (st == "level"), hard = RL.IsTooHard(e, level) }
      end
    end
  end
  table.sort(list, function(a, b)
    if a.st ~= b.st and which == "all" then return RANK[a.st] < RANK[b.st] end
    if a.hard ~= b.hard then return not a.hard end          -- too-hard quests go last
    if a.locked ~= b.locked then return not a.locked end
    if a.st == "ok" or a.st == "have" then return a.e.dist < b.e.dist end
    if a.e.lvl ~= b.e.lvl then return a.e.lvl < b.e.lvl end
    return a.e.dist < b.e.dist
  end)
  return list
end
RL.AvailGather = Gather

-- 0.43.4: what an NPC gives. { now = { e... } (doable now, low-level ones left out as set), later = n, nextLevel }
local byGiver, byGiverN
local giverCache, giverCacheKey = {}, nil
function RL.QuestsFromGiver(npcId)
  npcId = tonumber(npcId)
  if not npcId then return nil end
  if not byGiver or byGiverN ~= #index then
    byGiver, byGiverN = {}, #index
    for _, e in ipairs(index) do
      for _, g in ipairs(e.givers or {}) do
        local l = byGiver[g]
        if not l then l = {}; byGiver[g] = l end
        l[#l + 1] = e
      end
    end
  end
  local list = byGiver[npcId]
  if not list then return nil end
  local level = UnitLevel("player")
  -- 0.43.5: hovering the same NPC again reuses the answer until your log, your level or the low-level setting changes
  local ck = logVersion .. ":" .. level .. ":" .. RL.LowQuestMode() .. ":" .. #index
  if giverCacheKey ~= ck then giverCache, giverCacheKey = {}, ck end
  if giverCache[npcId] then return giverCache[npcId] end
  local done, inlog = CompletedSet(), LogSet()
  local r = { now = {}, later = 0 }
  for _, e in ipairs(list) do
    local st = Status(e, level, done, inlog)
    if st == "ok" and not RL.QuestTooLow(e, level) then r.now[#r.now + 1] = e
    elseif st == "level" or st == "pre" then
      r.later = r.later + 1
      if st == "level" and (not r.nextLevel or e.lvl < r.nextLevel) then r.nextLevel = e.lvl end
    end
  end
  table.sort(r.now, function(a, b) return RL.QuestLevelOf(a) > RL.QuestLevelOf(b) end)
  giverCache[npcId] = r
  return r
end

-- 0.43: the quests that open AT `nextLevel` (their required level is exactly that, doable then, not too hard), on
-- every map. Before the level: what it will bring; just after it: what it brought. { n, xp, maps = { [map] = n } }, kept until the log, your level or the zone changes.
local openCache
function RL.QuestsOpeningAt(nextLevel)
  local level = UnitLevel("player")
  nextLevel = nextLevel or (level + 1)
  if openCache and openCache.v == logVersion and openCache.at == nextLevel and openCache.lvl == level then return openCache.r end
  local done, inlog = CompletedSet(), LogSet()
  local r = { n = 0, xp = 0, maps = {} }
  for _, e in ipairs(index) do
    if e.lvl == nextLevel and Status(e, nextLevel, done, inlog) == "ok" and not RL.IsTooHard(e, nextLevel)
       and not (RL.IsOtherStartZone and RL.IsOtherStartZone(e.map)) then
      r.n = r.n + 1
      r.maps[e.map] = (r.maps[e.map] or 0) + 1
      r.xp = r.xp + ((RL.QuestXPRaw and RL.QuestXPRaw(e.id, RL.QuestLevelOf(e), nextLevel)) or 0)
    end
  end
  openCache = { v = logVersion, at = nextLevel, lvl = level, r = r }
  return r
end

-- "Feralas 4, Azshara 2" (the zones with the most first)
function RL.OpeningZonesText(r, max)
  local list = {}
  for map, n in pairs(r and r.maps or {}) do list[#list + 1] = { map = map, n = n } end
  table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.map < b.map end)
  local parts = {}
  for i, it in ipairs(list) do
    if i > (max or 3) then break end
    local z = RL.ZoneInfo and RL.ZoneInfo(it.map)
    parts[#parts + 1] = ((z and z.short) or (RL.MapName and RL.MapName(it.map)) or ("map " .. it.map)) .. " " .. it.n
  end
  return table.concat(parts, ", ")
end

local function QuestName(lib, id)
  local n = nameCache[id]
  if n == nil then
    local ok, nm = pcall(lib.Quest.name, id)
    n = (ok and type(nm) == "string" and nm) or ("Quest " .. id)
    nameCache[id] = n
  end
  return n
end

-- ===== Quest XP =====
-- Base XP comes from QuestieDB: LibQuestieDB.Support.Get("QuestXP").db[questId] = { questLevel, xp }.
-- XP is then reduced when you are far above the quest level (rule from the Warcraft Wiki "Experience" page):
-- full XP up to quest level + 5, then 80%, 60%, 40%, 20% and 10%, rounded to the nearest 5.
RL.RESTED_COLOR = "|cff4d8cff"  -- blue, the rested mark of the experience bar
RL.XP_COLOR = "|cffcc4cc7"   -- purple, the hue of the in-game experience bar (brightened to stay readable on the dark windows)
local xpDb

local function XPTable()
  if xpDb == nil then
    local lib = RL.Lib()
    local ok, sup = pcall(function() return lib.Support.Get("QuestXP") end)
    xpDb = (ok and type(sup) == "table" and type(sup.db) == "table") and sup.db or false
  end
  return xpDb
end

local function ScaleXP(base, questLevel, playerLevel)
  local diff = playerLevel - questLevel
  local pct
  if diff <= 5 then return base
  elseif diff == 6 then pct = 0.8
  elseif diff == 7 then pct = 0.6
  elseif diff == 8 then pct = 0.4
  elseif diff == 9 then pct = 0.2
  else pct = 0.1 end
  return math.floor(base * pct / 5 + 0.5) * 5
end

function RL.XPEnabled() return not (RouteLiteDB and RouteLiteDB.showXP == false) end

function RL.XPToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.showXP = not RL.XPEnabled()
  if RL.ZoneStatsReset then RL.ZoneStatsReset() end
  RL.AvailRefresh()
  if RL.ArrowRetarget then RL.ArrowRetarget() end
end

-- XP you would get right now for this indexed quest (nil when unknown, disabled, or at the level cap)
-- XP of a quest for a player of the given level (default: yours). Not affected by the "Quest XP" display setting.
function RL.QuestXPRaw(id, fallbackLevel, level)
  level = level or UnitLevel("player")
  if level >= 60 then return nil end
  local db = XPTable()
  local row = db and db[id]
  if type(row) ~= "table" then return nil end
  local qlvl, base = tonumber(row[1]), tonumber(row[2])
  if not base or base <= 0 then return nil end
  return ScaleXP(base, (qlvl and qlvl > 0) and qlvl or (fallbackLevel or 1), level)
end

-- ===== Quest rewards in gold (0.38) =====
-- Data\Money.lua holds, per quest, the coin it gives and the vendor value of its reward items (the best pick when
-- you choose one), in copper, from the CMaNGOS Classic-DB. The coin a quest window shows in game is recorded and
-- replaces the built-in figure, like a trainer's own prices do.
-- RL.QuestReward(id) -> coin, itemValue, known      (known = false when no figure exists for this quest)
function RL.QuestReward(id)
  id = tonumber(id)
  if not id then return 0, 0, false end
  local seen = RouteLiteDB and RouteLiteDB.questMoney and RouteLiteDB.questMoney[id]
  local row = RL.DATA and RL.DATA.MONEY and RL.DATA.MONEY[id]
  local coin, worth = 0, 0
  if type(row) == "table" then coin, worth = tonumber(row[1]) or 0, tonumber(row[2]) or 0 end
  if type(seen) == "number" then coin = seen end
  local known = type(row) == "table" or type(seen) == "number"
  return coin, worth, known
end

-- "4.2g", "45s", "12c" (short, for the zone list)
function RL.GoldShort(c)
  c = math.floor(tonumber(c) or 0)
  if c >= 1000000 then return ("%dg"):format(math.floor(c / 10000 + 0.5)) end
  if c >= 10000 then
    local g = c / 10000
    if g >= 10 then return ("%dg"):format(math.floor(g + 0.5)) end
    return ("%.1fg"):format(math.floor(g * 10 + 0.5) / 10)
  end
  if c >= 100 then return ("%ds"):format(math.floor(c / 100 + 0.5)) end
  return ("%dc"):format(c)
end

-- "4g 20s 5c" (full, for tooltips)
function RL.GoldText(c)
  c = math.floor(tonumber(c) or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "g" end
  if s > 0 then t[#t + 1] = s .. "s" end
  if k > 0 or #t == 0 then t[#t + 1] = k .. "c" end
  return table.concat(t, " ")
end

-- the coin a quest window offers is recorded (not at the level cap, where the game adds money for the missing XP)
local function RecordRewardMoney()
  if not RouteLiteDB or UnitLevel("player") >= 60 then return end
  if not (GetQuestID and GetRewardMoney) then return end
  local ok1, id = pcall(GetQuestID)
  local ok2, money = pcall(GetRewardMoney)
  if not (ok1 and ok2) or type(id) ~= "number" or type(money) ~= "number" or id <= 0 then return end
  if issecretvalue and (issecretvalue(id) or issecretvalue(money)) then return end
  RouteLiteDB.questMoney = RouteLiteDB.questMoney or {}
  if RouteLiteDB.questMoney[id] ~= money then
    RouteLiteDB.questMoney[id] = money
    if RL.ZoneStatsReset then RL.ZoneStatsReset() end
  end
end
RL.RecordRewardMoney = RecordRewardMoney
local moneyEv = CreateFrame("Frame")
moneyEv:RegisterEvent("QUEST_DETAIL"); moneyEv:RegisterEvent("QUEST_COMPLETE")
moneyEv:SetScript("OnEvent", function() pcall(RecordRewardMoney) end)

function RL.QuestXPById(id, fallbackLevel)
  if not RL.XPEnabled() then return nil end
  return RL.QuestXPRaw(id, fallbackLevel)
end

function RL.AvailQuestXP(e) return RL.QuestXPById(e.id, e.lvl) end

function RL.XPText(n)
  local s = BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
  return RL.XP_COLOR .. "+" .. s .. " XP|r"
end

function RL.AvailQuestName(e)
  e.name = e.name or QuestName(RL.Lib(), e.id)
  return e.name
end

local tabNow, tabAll
local scopeBtn, soonBtn

local function SetScope(v)
  scope = v
  if RouteLiteDB then RouteLiteDB.availScope = v end
  RL.AvailRefresh()
end

local function ToggleSoon()
  soon = not soon
  if RouteLiteDB then RouteLiteDB.availSoon = soon end
  RL.AvailRefresh()
end

local function SetRange(n)
  range = math.max(1, math.min(100, n))
  if RouteLiteDB then RouteLiteDB.availRange = range end
  RL.AvailRefresh()
end

local function Tint(btn, on)
  local fs = btn.GetFontString and btn:GetFontString()
  if fs and fs.SetTextColor then
    if on then fs:SetTextColor(0.3, 1, 0.3) else fs:SetTextColor(1, 0.82, 0) end
  end
end

-- Labels show the current state in plain words; options that do not apply to the current view are greyed out.
local function UpdateToolbar()
  if not scopeBtn then return end
  local isNow = (view == "now")
  scopeBtn:SetText(scope == "sub" and "Area: close by" or "Area: whole zone")
  soonBtn:SetText(soon and "Soon: shown" or "Soon: hidden")
  Tint(soonBtn, soon)
  scopeBtn:SetEnabled(isNow)
  soonBtn:SetEnabled(isNow)
end

local function SetView(v)
  view, offset = v, 0
  if RouteLiteDB then RouteLiteDB.availView = v end
  RL.AvailRefresh()
end

local function EnsureUI()
  if frame then return end
  if RouteLiteDB and RouteLiteDB.availView == "all" then view = "all" end
  frame = CreateFrame("Frame", "RouteLiteAvailFrame", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("zonequests", frame, true) end     -- true: part of the block, placed by RL.BlockDock
  if frame.closeX then
    frame.closeX:SetScript("OnClick", function()
      if RL.TabsMode and RL.TabsMode() and RL.BlockTabSet then RL.BlockTabSet("guide") else frame:Hide() end
    end)
  end
  frame:SetSize(RL.BLOCK_W, 50 + MAX_ROWS * 16)
  -- the third window of the block: under the quest window, same width (RL.BlockDock puts it there)
  if RL.frame then frame:SetPoint("TOPLEFT", RL.frame, "BOTTOMLEFT", 0, -2)
  else frame:SetPoint("LEFT", UIParent, "LEFT", 20, -60) end
  if RL.Style then RL.Style(frame, 0.75) end
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 10, -8)
  frame.title:SetWidth(RL.BLOCK_W - 40); frame.title:SetJustifyH("LEFT"); frame.title:SetWordWrap(false)   -- the whole width: Here / All moved to the toolbar
  if RouteLiteDB then
    if RouteLiteDB.availScope == "zone" then scope = "zone" end
    if tonumber(RouteLiteDB.availRange) then range = tonumber(RouteLiteDB.availRange) end
    if RouteLiteDB.availSoon then soon = true end
  end

  -- Two sections: "Now" (Available Now) and "All" (All quests), on the toolbar where the Within buttons used to be
  tabAll = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabAll:SetSize(40, 18); tabAll:SetText("All"); tabAll:SetPoint("TOPRIGHT", -8, -24)
  tabAll:SetScript("OnClick", function() SetView("all") end)
  tabNow = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabNow:SetSize(48, 18); tabNow:SetText("Here"); tabNow:SetPoint("TOPRIGHT", -52, -24)
  tabNow:SetScript("OnClick", function() SetView("now") end)
  if RL.AddTooltip then
    RL.AddTooltip(tabNow, "Here", "The quests you can pick up right now, around where you are standing.")
    RL.AddTooltip(tabAll, "All", "Every quest of this zone you have not finished yet. A locked one says why: your level is too low, or another quest comes first.")
  end

  -- Toolbar: search area, upcoming quests, then the Here / All tabs. "Within" (how close a quest of the zone must be, in
  -- Close by) left the window in 0.28: its unit meant nothing to players. It stays at 12, /rlite avail range N changes it.
  scopeBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  scopeBtn:SetSize(120, 18); scopeBtn:SetPoint("TOPLEFT", 8, -24)
  scopeBtn:SetScript("OnClick", function() SetScope(scope == "sub" and "zone" or "sub") end)
  soonBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  soonBtn:SetSize(92, 18); soonBtn:SetPoint("TOPLEFT", 132, -24)
  soonBtn:SetScript("OnClick", ToggleSoon)
  if RL.AddTooltip then
    RL.AddTooltip(scopeBtn, "How far the list looks", "This says what the list shows now.\nClose by: only the quests around where you stand, such as the Valley of Trials.\nWhole zone: every quest of the zone you are in, such as Durotar.\nClick to switch to the other one.")
    RL.AddTooltip(soonBtn, "Quests coming soon", "This says what the list shows now.\nShown: the quests that open up within your next 2 levels are listed in grey, so you know what is waiting.\nHidden: only what you can take now.\nClick to switch.")
  end

  -- Mouse wheel scrolls the list when it has more rows than the window
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta)
    RL.AvailRefresh()
  end)
  if RL.ScrollBarAdd then RL.ScrollBarAdd(frame, 46, MAX_ROWS, 16) end

  rows = {}
  for i = 1, MAX_ROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(RL.BLOCK_W - 20, 16)
    b:SetPoint("TOPLEFT", 10, -46 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(RL.BLOCK_W - 94); b.text:SetWordWrap(false)
    b.xp = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.xp:SetPoint("RIGHT"); b.xp:SetJustifyH("RIGHT"); b.xp:SetWidth(74)
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    b:SetScript("OnClick", function(self, button)
      -- 0.47.9: right-click a quest you cannot take: it is hidden for this character (Settings > Quests to undo)
      if button == "RightButton" then
        if self.questId and RL.QuestHide then RL.QuestHide(self.questId, "hand") end
        return
      end
      if self.target and RL.SetManualWaypoint then
        local txt = self.text and self.text.GetText and self.text:GetText()
        if type(txt) == "string" then txt = (txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) else txt = nil end
        -- the arrow names what you clicked, so it is obvious it left the guide's route for your pick
        RL.SetManualWaypoint(self.target.map, self.target.x, self.target.y, txt or "Your waypoint", "you picked this",
          self.questId and { qid = self.questId, pickup = true } or nil)     -- 0.47.8: the pin goes once you have the quest
      elseif self.target and RL.SetWaypoint then RL.SetWaypoint(self.target) end
    end)
    -- 0.38.1: hover a quest that has you kill mobs for their XP per kill
    b:SetScript("OnEnter", function(self)
      if not (self.questId and GameTooltip) then return end
      local lines = RL.XPEnabled() and RL.QuestKillLines and RL.QuestKillLines(self.questId)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.questName or "Quest", 1, 0.82, 0)
      if RL.ForeverTipAdd then RL.ForeverTipAdd(GameTooltip, self.questId) end      -- 0.48.2: item start, hint
      if lines then
        for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:AddLine("XP per kill at your level, without rested XP.", 0.6, 0.6, 0.6, true)
      end
      GameTooltip:AddLine("Right-click: hide this quest (you cannot take it).", 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    rows[i] = b
  end
  local gate = {}
  C_Timer.NewTicker(6, function() if frame and frame:IsShown() and RL.ChangeGate(gate, 0.5, 30) then RL.AvailRefresh() end end)
end

function RL.AvailRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (built and frame and frame:IsShown()) then return end
  local lib = RL.Lib()
  local list = Gather()
  -- 0.43.3: inside a dungeon the game gives no position, so nothing matches "here": list the dungeon's quests you can
  -- take now instead
  local dIn = (view == "now" and #list == 0 and RL.CurrentDungeon) and RL.CurrentDungeon() or nil
  if dIn and RL.DungeonStats then
    local ok, st = pcall(RL.DungeonStats, dIn)
    if ok and st and st.list then
      for _, it in ipairs(st.list) do
        if it.st == "ok" then list[#list + 1] = { e = it.e, st = "ok", hard = RL.IsTooHard(it.e) } end
      end
    end
  end
  -- 0.29: "Here" lists the quests under their giver: the giver's name once, in green, with the XP of all their quests,
  -- then their quests. Givers come in the order of their closest quest. "All" stays one quest per line.
  local items = {}
  if view == "now" then
    local byNpc, order = {}, {}
    for _, it in ipairs(list) do
      local key = it.e.npc or "?"
      if not byNpc[key] then byNpc[key] = {}; order[#order + 1] = key end
      local g = byNpc[key]; g[#g + 1] = it
    end
    for _, key in ipairs(order) do
      local g = byNpc[key]
      items[#items + 1] = { giver = key, group = g }
      for _, it in ipairs(g) do items[#items + 1] = { it = it, grouped = true } end
    end
  else
    for _, it in ipairs(list) do items[#items + 1] = { it = it } end
  end
  local used = 0
  local maxOffset = math.max(0, #items - MAX_ROWS)
  if offset > maxOffset then offset = maxOffset end
  if frame and frame.scrollBar then frame.scrollBar.Update(offset, #items) end

  -- plain words, so a new player knows what the list is without being told
  local title = (view == "all") and "All quests in this zone" or (dIn and ("Quests for " .. dIn.name)) or
    (RL.SkinName and RL.SkinName("here", "Quests here")) or "Quests here"
  if view == "now" and scope == "sub" and not dIn then
    local sub = CurrentPlace()
    if sub ~= "" then title = title .. " - " .. sub end
  end
  local range = (#items > MAX_ROWS) and (" %d-%d of %d"):format(offset + 1, math.min(offset + MAX_ROWS, #items), #items) or (" (%d)"):format(#list)
  frame.title:SetText(title .. range)
  if tabNow then tabNow:SetEnabled(view ~= "now") end
  if tabAll then tabAll:SetEnabled(view ~= "all") end
  UpdateToolbar()

  for i, row in ipairs(rows) do
    local item = items[offset + i]
    if item and item.giver then
      -- the giver's line: a click puts the waypoint on them
      local e1 = item.group[1].e
      local sum = 0
      for _, it in ipairs(item.group) do sum = sum + (RL.AvailQuestXP(it.e) or 0) end
      local name = (item.giver ~= "?") and item.giver or "Unknown giver"
      row.text:SetText(("|cff40c040%s|r |cff9d9d9d(%d)|r"):format(name, #item.group))
      row.xp:SetText(sum > 0 and RL.XPText(sum) or "")
      row.target = { map = e1.map, x = e1.x, y = e1.y }
      row.questId = nil
      if RL.SkinHereRow then RL.SkinHereRow(row, false) end
      row:Show()
      used = i
    elseif item then
      local it = item.it
      local e = it.e
      e.name = e.name or QuestName(lib, e.id)
      local tag = RL.ChainTag and RL.ChainTag(e.id) or ""
      if tag == "" and e.chain then tag = " |cff00ccff(chain)|r" end      -- until the chain numbers are ready
      if e.start then tag = tag .. (e.start == "o" and " |cffffd100(object)|r" or " |cffffd100(item)|r") end
      local function Ic(kind) return RL.IconText and (RL.IconText(kind) .. " ") or "" end
      local lv = RL.LevelTag(e)
      local pad = item.grouped and "   " or ""
      if it.st == "have" then
        row.text:SetText(pad .. (Ic("complete") .. "%s |cff40ff40%s (in your log)|r%s"):format(lv, e.name, tag))
      elseif it.st == "pre" then
        row.text:SetText(pad .. (Ic("gray") .. "%s |cff808080%s (needs: %s)|r"):format(lv, e.name, QuestName(lib, it.blocker)))
      elseif it.st == "level" then
        row.text:SetText(pad .. (Ic("gray") .. "%s |cff808080%s (requires level %d)|r%s"):format(lv, e.name, e.lvl, tag))
      else
        local hardTag = it.hard and " |cffff5050(too hard)|r" or ""
        if item.grouped then
          row.text:SetText(pad .. (Ic("available") .. "%s %s%s%s"):format(lv, e.name, tag, hardTag))
        else
          -- the giver in green, like a friendly NPC's name in the game
          row.text:SetText((Ic("available") .. "%s %s%s%s |cff40c040%s|r"):format(lv, e.name, tag, hardTag, e.npc or ""))
        end
      end
      local xp = RL.AvailQuestXP(e)
      row.xp:SetText(xp and RL.XPText(xp) or "")
      row.target = { map = e.map, x = e.x, y = e.y }
      row.questId, row.questName = e.id, e.name
      if RL.SkinHereRow then RL.SkinHereRow(row, it.st ~= "have" and it.st ~= "pre" and it.st ~= "level") end
      row:Show()
      used = i
    else
      row:Hide(); row.target = nil; row.questId = nil
      if RL.SkinHereRow then RL.SkinHereRow(row, false) end
    end
  end
  -- no empty space below the last quest: the window is only as tall as the list needs
  frame:SetHeight(50 + math.max(1, used) * 16)
  if RL.BlockDock then RL.BlockDock() end
end

local function Build()
  if building or built then return end
  local lib = RL.Lib()
  if not (lib and lib.Quest and lib.Quest.GetAllIds) then return end
  local ok, all = pcall(lib.Quest.GetAllIds)
  if not ok or type(all) ~= "table" then RL.Print("(testing) Quest index: GetAllIds returned an unexpected shape."); return end
  local ids = {}
  if #all > 0 then for i = 1, #all do ids[i] = all[i] end
  else for k in pairs(all) do if type(k) == "number" then ids[#ids + 1] = k end end end
  building = true
  local rm, cm = PlayerMasks()
  local pos = 1
  local function step()
    local last = math.min(pos + CHUNK - 1, #ids)
    for i = pos, last do Process(lib, ids[i], rm, cm) end
    pos = last + 1
    if pos <= #ids then
      C_Timer.After(0, step)
    else
      building, built = false, true
      MarkChains()
      RL.Print(("Quest index ready: %d kept out of %d."):format(stats.kept, stats.scanned))
      RL.AvailRefresh()
    end
  end
  step()
end

-- Starts the quest index again from QuestieDB (after the other-version filter was switched, for instance)
function RL.AvailRebuild()
  if building then return false end
  index, built, nameCache = {}, false, {}
  for k in pairs(stats) do stats[k] = 0 end
  if RL.ZoneStatsReset then RL.ZoneStatsReset() end
  if RL.ChainCacheClear then RL.ChainCacheClear() end
  Build()
  return true
end

function RL.OnQuestieReady()
  EnsureUI()
  if not (RL.PanelOpen and RL.PanelOpen()) then frame:Show() end     -- do not push away a panel you already opened
  Build()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS" }) do
  ev:RegisterEvent(e)
end
local availPending = false   -- 0.43.5: one refresh per burst of events
ev:SetScript("OnEvent", function()
  if availPending then return end
  availPending = true
  C_Timer.After(0.5, function() availPending = false; RL.AvailRefresh() end)
end)

-- ===== Building blocks for other modules (dungeon menu) =====
RL.PlayerMasks = PlayerMasks

-- Base data of a quest without any map position, or nil when the quest is not for your race or class.
function RL.AvailExcludedCount() return stats.excluded or 0 end

function RL.QuestBaseEntry(lib, id, rm, cm)
  if RL.IsExcludedQuest and RL.IsExcludedQuest(lib, id) then return nil end
  local q = lib.Quest
  local function c(fn)
    if not fn then return nil end
    local ok, v = pcall(fn, id)
    if ok then return v end
    return nil
  end
  local races = c(q.requiredRaces)
  if type(races) == "number" and races ~= 0 and rm and not HasBit(races, rm) then return nil end
  local classes = c(q.requiredClasses)
  if type(classes) == "number" and classes ~= 0 and not HasBit(classes, cm) then return nil end
  local qlvl = tonumber(c(q.questLevel))
  local area = c(q.zoneOrSort)
  return {
    id = id, lvl = tonumber(c(q.requiredLevel)) or 0, maxLvl = tonumber(c(q.requiredMaxLevel)) or 0,
    qlvl = (qlvl and qlvl > 0) and qlvl or nil,
    pre1 = AsList(c(q.preQuestSingle)), preG = AsList(c(q.preQuestGroup)), excl = AsList(c(q.exclusiveTo)),
    area = (type(area) == "number" and area > 0) and area or nil,
    sort = (type(area) == "number" and area < 0) and area or nil,     -- a category (profession, class, event) instead of a zone
    skill = RL.QuestSkill(id, c(q.requiredSkill)),
    season = RL.QuestSeason and RL.QuestSeason(id, area) or nil,
  }
end

-- Returns a function(entry) -> status, blocker for the CURRENT state of your character:
-- "done", "log", "ok" (can be picked up now), "level" (needs a higher level), "pre" (needs another quest first),
-- "excl" (an alternative quest was taken) or "toohigh" (you are too high a level for it).
function RL.StatusChecker()
  local level, done, inlog = UnitLevel("player"), CompletedSet(), LogSet()
  return function(e)
    if done[e.id] then return "done" end
    if inlog[e.id] then return "log" end
    return Status(e, level, done, inlog)
  end
end

function RL.QuestNameById(id)
  return QuestName(RL.Lib(), id)
end

function RL.AvailIsShown() return frame ~= nil and frame:IsShown() end

function RL.AvailFrame() return frame end

-- true once the quest index has been built (zone statistics need it)
function RL.AvailIndexReady() return built end

function RL.AvailSetShown(v)
  if not frame then return end
  -- tabs mode: showing the list means opening the Here tab; hiding it leaves the tabs alone
  if RL.TabsMode and RL.TabsMode() then
    if v and RL.BlockTabSet then RL.BlockTabSet("here") end
    return
  end
  if v then frame:Show(); RL.AvailRefresh() else frame:Hide() end
  if RL.BlockDock then RL.BlockDock() end
end

function RL.AvailCommand(arg)
  arg = (arg or ""):lower()
  local word, rest = arg:match("^(%S*)%s*(.-)$")
  if word == "now" or word == "all" then
    if frame then frame:Show() end
    SetView(word)
  elseif word == "scope" and (rest == "sub" or rest == "zone") then
    SetScope(rest)
    RL.Print("Looking for quests: " .. (rest == "sub" and "close by" or "in the whole zone"))
  elseif word == "range" and tonumber(rest) then
    SetRange(tonumber(rest))
    RL.Print(("How close a quest giver must be to be listed: %d (percent of the map)"):format(range))
  elseif word == "where" then
    -- Diagnostic: your subzone and, for the nearest quests, how each one is matched
    local sub, zone = CurrentPlace()
    RL.Print(("zone=%q subzone=%q scope=%s range=%d"):format(zone, sub, scope, range))
    local list = Gather("all")
    table.sort(list, function(x, y) return x.e.dist < y.e.dist end)
    for i = 1, math.min(8, #list) do
      local e = list[i].e
      local an = e.area and AreaName(e.area)
      print(("  [%d] %s | area=%s (%s) dist=%.1f xp=%s -> %s"):format(e.lvl, e.name or ("Quest " .. e.id), tostring(e.area), tostring(an), e.dist,
        tostring(RL.AvailQuestXP(e)), InScope(e, sub, zone, true) and "shown" or "hidden"))
    end
  elseif word == "soon" then
    ToggleSoon(); RL.Print("Quests available soon (+2 levels): " .. (soon and "yes" or "no"))
  elseif word == "debug" then
    RL.Print(("scanned %d, kept %d, wrong race %d, wrong class %d, no NPC %d, unknown zone %d, chain starts %d"):format(
      stats.scanned, stats.kept, stats.race, stats.class, stats.nostart, stats.nomap, stats.chains or 0))
    RL.Print(("left out as other-version content: %d, other side's quest givers: %d"):format(stats.excluded or 0, stats.side or 0))
    RL.Print("(testing) Quest XP table: " .. (XPTable() and "found" or "missing"))
  elseif frame then
    if frame:IsShown() then frame:Hide() else frame:Show(); RL.AvailRefresh() end
  else
    RL.Print("Quest info is still loading. Try again in a few seconds.")
  end
end
