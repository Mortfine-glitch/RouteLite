"""0.48.3: seasonal (holiday) quests are listed only while the game's calendar says their event runs; until the
calendar answers, only once you have met their giver. Settings > Quests "Seasonal quests": only during the event / always."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
run("""EVENTS_TODAY = {}
C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 20 } end }
C_Calendar = { OpenCalendar = function() end, SetAbsMonth = function() end,
  GetNumDayEvents = function(off, day) return #EVENTS_TODAY end,
  GetDayEvent = function(off, day, i) return { title = EVENTS_TODAY[i], calendarType = 'HOLIDAY' } end }""")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("""function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Human', 'Human', 1 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 30; UnitLevel = function() return LEVEL end
RL.OnQuestieReady(); RL.AvailRebuild()
function Has(map, id) for _, it in ipairs(RL.AvailGather('all', true, map)) do if it.e.id == id then return true end end return false end
function MapOf(id) for _, e in ipairs(RL.AvailIndex and RL.AvailIndex() or {}) do if e.id == id then return e.map end end end""")
ok("quests know their holiday", lua("RL.QuestSeason(7021)") == "winterveil" and lua("RL.QuestSeason(8149)") == "hallows"
   and lua("RL.QuestSeason(1468)") == "children" and lua("RL.QuestSeason(7881)") == "darkmoon" and lua("RL.QuestSeason(783)") is None,
   [lua("RL.QuestSeason(7021)"), lua("RL.QuestSeason(7881)")])
ok("calendar titles are matched (English and French)", lua("RL.SeasonMatchTitle('Feast of Winter Veil')") == "winterveil"
   and lua("RL.SeasonMatchTitle('Foire de Sombrelune : Mulgore')") == "darkmoon")
# before the calendar answers: hidden unless the giver was seen
ok("until the calendar answers, a holiday quest is hidden", lua("RL.SeasonKnown()") is False and lua("RL.SeasonOn('winterveil', {13444})") is False)
run("function UnitGUID(u) return 'Creature-0-1-2-3-13444-0' end; RL.SeasonSeeUnit('target')")
ok("   ... and shown once you have met its giver", lua("RL.SeasonOn('winterveil', {13444})") is True)
# the calendar answers: Winter Veil today
run("EVENTS_TODAY = { 'Feast of Winter Veil' }"); fire("CALENDAR_UPDATE_EVENT_LIST")
ok("the calendar says Winter Veil runs", lua("RL.SeasonKnown()") is True and lua("RL.SeasonActive('winterveil')") is True)
ok("   Winter Veil quests show", lua("RL.SeasonOn('winterveil', {})") is True)
ok("   Hallow's End quests do not, even if you met a giver", lua("RL.SeasonOn('hallows', {13444})") is False)
ok("   a normal quest is not touched", lua("RL.SeasonOn(nil, {})") is True)
run("EVENTS_TODAY = {}"); fire("CALENDAR_UPDATE_EVENT_LIST")
ok("after the event, Winter Veil quests are hidden again", lua("RL.SeasonOn('winterveil', {13444})") is False)
# in the quest list: Children's Week (1468 Orphan Matron Nightingale, Stormwind 1453)
ok("Children's Week (1468) is not in Stormwind's list outside the event", lua("Has(1453, 1468)") is False)
run("EVENTS_TODAY = { \"Children's Week\" }"); fire("CALENDAR_UPDATE_EVENT_LIST")
ok("   it is during the event", lua("Has(1453, 1468)") is True)
run("EVENTS_TODAY = {}"); fire("CALENDAR_UPDATE_EVENT_LIST")
run("RL.SeasonToggle(true)")
ok("'always show' lists them all year", lua("RL.SeasonAllOn()") is True and lua("Has(1453, 1468)") is True)
run("RL.SeasonToggle(false)")
ok("   and back", lua("Has(1453, 1468)") is False)
labels = lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Quests')) do o[#o+1] = l.label end return table.concat(o, '|') end)()")
ok("the choice is in Settings > Quests", "Seasonal quests" in labels)
run("PRINTED = {}; RL.SeasonCommand('')")
ok("/rlite season says what runs today", "Holidays today: none" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
ok("Seasons.lua is ASCII", all(ord(c) < 128 for c in open(os.path.join(ADDON, "Seasons.lua")).read()))
import sys
sys.exit(summary())
