-- 0.48.3: seasonal quests (holidays) are listed only while their event runs. The game's calendar says which holidays
-- run today; until it answers (not loaded yet, or no calendar), a seasonal quest shows only once you have seen its
-- giver (target, mouse-over, nameplate or a talk) in this session. Settings > Quests: "Seasonal quests" by event / always.
local _, RL = ...

-- holiday keys, words of the calendar's holiday titles (English, French, German, Spanish; ASCII parts only) that name them
local EVENTS = {
  winterveil = { "winter veil", "voile d'hiver", "winterhauch", "festival de invierno" },
  hallows    = { "hallow's end", "sanssaint", "schlotter", "halloween" },
  lunar      = { "lunar festival", "lunaire", "mondfest", "festival lunar" },
  midsummer  = { "midsummer", "solstice", "sonnenwende", "solsticio" },
  love       = { "love is in the air", "amour dans l'air", "liebe liegt in der luft", "amor en el aire" },
  children   = { "children's week", "semaine des enfants", "kinderwoche", "semana de los ni" },
  darkmoon   = { "darkmoon", "sombrelune", "dunkelmond", "luna negra" },
  harvest    = { "harvest festival", "moissons", "erntedank", "festival de la cosecha" },
  brewfest   = { "brewfest", "brasseurs", "braufest", "fiesta de la cerveza" },
}
local EVENT_NAME = { winterveil = "Feast of Winter Veil", hallows = "Hallow's End", lunar = "Lunar Festival",
  midsummer = "Midsummer Fire Festival", love = "Love is in the Air", children = "Children's Week",
  darkmoon = "Darkmoon Faire", harvest = "Harvest Festival", brewfest = "Brewfest" }
RL.SEASON_NAMES = EVENT_NAME

-- quest data categories (zoneOrSort) that are one holiday
local SORT = { [-364] = "darkmoon", [-366] = "lunar", [-369] = "midsummer" }
-- the "Seasonal" (-22) and "Special" (-284) categories hold several holidays: by quest
local BY_ID = {}
local function Ids(key, list) for _, id in ipairs(list) do BY_ID[id] = key end end
Ids("hallows", { 1657, 1658, 8149, 8150, 8311, 8312, 8322, 8353, 8354, 8355, 8356, 8357, 8358, 8359, 8360, 8373, 8409 })
Ids("winterveil", { 6961, 6962, 6963, 6964, 6983, 6984, 7021, 7022, 7023, 7024, 7025, 7042, 7043, 7045, 7061, 7062, 7063,
  8744, 8746, 8762, 8763, 8767, 8768, 8769, 8788, 8799, 8803, 8827, 8828, 8860, 8861, 79482, 79483, 79492, 79495, 79637 })
Ids("love", { 8897, 8898, 8899, 8900, 8901, 8902, 8903, 8904, 8979, 8980, 8981, 8982, 8983, 8984, 8993, 9024, 9025, 9026,
  9027, 9028, 9029 })
Ids("children", { 171, 172, 558, 910, 911, 915, 925, 1468, 1479, 1558, 1687, 1800, 4822, 5502 })

-- the holiday of a quest, or nil. sortKey = its zoneOrSort when the caller has it
local seasonCache = {}
function RL.QuestSeason(id, sortKey)
  id = tonumber(id)
  if not id then return nil end
  if BY_ID[id] then return BY_ID[id] end
  if sortKey == nil then
    if seasonCache[id] ~= nil then return seasonCache[id] or nil end
    local lib = RL.Lib and RL.Lib()
    if lib and lib.Quest and lib.Quest.zoneOrSort then
      local ok, v = pcall(lib.Quest.zoneOrSort, id)
      if ok then sortKey = v end
    end
    seasonCache[id] = (type(sortKey) == "number" and SORT[sortKey]) or false
    return seasonCache[id] or nil
  end
  return type(sortKey) == "number" and SORT[sortKey] or nil
end

function RL.SeasonAllOn() return RouteLiteDB ~= nil and RouteLiteDB.seasonAll == true end
function RL.SeasonLabel() return RL.SeasonAllOn() and "always show" or "only during the event" end

-- ===== What the calendar says =====
local active, known = {}, false

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end

local function MatchTitle(title)
  title = type(title) == "string" and title:lower() or nil
  if not title then return nil end
  for key, words in pairs(EVENTS) do
    for _, w in ipairs(words) do
      if title:find(w, 1, true) then return key end
    end
  end
  return nil
end
RL.SeasonMatchTitle = MatchTitle

-- reads today's holidays from the calendar (the month shown is set to today first, unless the calendar window is open)
function RL.SeasonScan()
  local C = C_Calendar
  if not (C and C.GetNumDayEvents and C.GetDayEvent and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return false end
  local okT, now = pcall(C_DateAndTime.GetCurrentCalendarTime)
  if not (okT and type(now) == "table" and now.monthDay) then return false end
  local cal = _G.CalendarFrame
  if C.SetAbsMonth and not (cal and cal.IsShown and cal:IsShown()) then pcall(C.SetAbsMonth, now.month, now.year) end
  local okN, n = pcall(C.GetNumDayEvents, 0, now.monthDay)
  if not okN or type(n) ~= "number" then return false end
  local found = {}
  for i = 1, n do
    local okE, ev = pcall(C.GetDayEvent, 0, now.monthDay, i)
    if okE and type(ev) == "table" then
      local key = MatchTitle(Readable(ev.title))
      if key and (ev.calendarType == nil or ev.calendarType == "HOLIDAY") then found[key] = true end
    end
  end
  local changed = known == false
  for k in pairs(found) do if not active[k] then changed = true end end
  for k in pairs(active) do if not found[k] then changed = true end end
  active, known = found, true
  if changed then RL.SeasonChanged() end
  return true
end

function RL.SeasonKnown() return known end
function RL.SeasonActive(key) return active[key] == true end
function RL.SeasonActiveList()
  local out = {}
  for k in pairs(active) do out[#out + 1] = EVENT_NAME[k] or k end
  table.sort(out)
  return out
end

-- ===== Givers seen in this session (the fallback when the calendar cannot tell) =====
local seen = {}
local function SeeUnit(unit)
  if not UnitGUID then return end
  local okG, raw = pcall(UnitGUID, unit)
  local guid = okG and Readable(raw) or nil
  local npc = guid and RL.NpcIdFromGUID and RL.NpcIdFromGUID(guid)
  if npc and not seen[npc] then
    seen[npc] = true
    if RL.SeasonGiverNpc and RL.SeasonGiverNpc(npc) then RL.SeasonChanged() end
  end
end
RL.SeasonSeeUnit = SeeUnit
function RL.SeasonGiverSeen(npc) return seen[tonumber(npc) or 0] == true end

-- seasonal givers, filled by the quest index (Available.lua): npc -> true
local givers = {}
function RL.SeasonNoteGivers(list) for _, n in ipairs(list or {}) do givers[n] = true end end
function RL.SeasonGiverNpc(npc) return givers[npc] == true end

-- Is a seasonal quest to be shown now? key = RL.QuestSeason(id); npcs = its givers
function RL.SeasonOn(key, npcs)
  if not key or RL.SeasonAllOn() then return true end
  if active[key] then return true end
  if known then return false end
  -- the calendar has not answered: shown once you meet the giver (holiday givers mostly stand only during the event)
  for _, n in ipairs(npcs or {}) do if seen[n] then return true end end
  return false
end

function RL.SeasonChanged()
  if RL.ZoneStatsReset then pcall(RL.ZoneStatsReset) end
  if RL.AvailRefresh then pcall(RL.AvailRefresh) end
  if RL.QuestMapRefresh then pcall(RL.QuestMapRefresh, true) end
  if RL.ArrowRetarget then pcall(RL.ArrowRetarget) end
end

function RL.SeasonToggle(v)
  if not RouteLiteDB then return end
  if v == nil then v = not RL.SeasonAllOn() end
  RouteLiteDB.seasonAll = v and true or nil
  RL.SeasonChanged()
end

function RL.SeasonCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)"):lower()
  if sub == "all" then RL.SeasonToggle(true) elseif sub == "event" then RL.SeasonToggle(false) end
  if sub == "" then RL.SeasonScan() end
  local list = RL.SeasonActiveList()
  local now = (not known) and "the calendar has not answered yet (shown once you meet the giver)"
    or (#list > 0 and table.concat(list, ", ")) or "none"
  RL.Print(("Seasonal quests: %s. Holidays today: %s. (/rlite season all | event)"):format(RL.SeasonLabel(), now))
end

-- ===== Events =====
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "CALENDAR_UPDATE_EVENT_LIST", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
  "NAME_PLATE_UNIT_ADDED", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL" }) do pcall(ev.RegisterEvent, ev, e) end
local asked = false
ev:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_ENTERING_WORLD" then
    if not asked and C_Calendar and C_Calendar.OpenCalendar then asked = true; pcall(C_Calendar.OpenCalendar) end
    pcall(RL.SeasonScan)
  elseif event == "CALENDAR_UPDATE_EVENT_LIST" then
    pcall(RL.SeasonScan)
  elseif event == "PLAYER_TARGET_CHANGED" then SeeUnit("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then SeeUnit("mouseover")
  elseif event == "NAME_PLATE_UNIT_ADDED" then if unit then SeeUnit(unit) end
  else SeeUnit("npc") end
end)
-- a day can change while you play: look again every 10 minutes
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(600, function() pcall(RL.SeasonScan) end) end
