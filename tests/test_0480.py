"""0.48.0: built-in flight times (from InFlight, MIT): a flight never timed has its time right away; your own timing
still wins. Campfire countdown and sleeping bag progress icons (Settings > Helpers)."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== FLIGHT TIMES ===")
ok("the data is loaded, both sides", lua("RL.DATA.FLIGHT_TIMES.Horde ~= nil and RL.DATA.FLIGHT_TIMES.Alliance ~= nil") is True)
ok("Undercity to the Sepulcher (Horde): 106 s",
   lua("RL.FlightTime('Undercity, Tirisfal', 'The Sepulcher, Silverpine Forest')") == 106,
   lua("RL.FlightTime('Undercity, Tirisfal', 'The Sepulcher, Silverpine Forest')"))
ok("   the way back has its own time: 112 s", lua("RL.FlightTime('The Sepulcher, Silverpine Forest', 'Undercity, Tirisfal')") == 112)
ok("   WoW Forever's own change wins over Classic Era (Sepulcher > Tarren Mill 74 s, Classic 95)",
   lua("RL.FlightTime('The Sepulcher, Silverpine Forest', 'Tarren Mill, Hillsbrad')") == 74)
ok("a name the data does not know: nil", lua("RL.FlightTime('Nowhere, Void', 'Undercity, Tirisfal')") is None)
run("RouteLiteDB.flightTimes = { ['Undercity, Tirisfal > The Sepulcher, Silverpine Forest'] = { s = 99, n = 1 } }")
ok("your own timing wins", lua("RL.FlightTime('Undercity, Tirisfal', 'The Sepulcher, Silverpine Forest')") == 99)
run("function UnitFactionGroup() return 'Alliance' end")
ok("the other side's flight masters are not matched", lua("RL.FlightTimeBuiltIn('Undercity, Tirisfal', 'Tarren Mill, Hillsbrad')") is None)
run("function UnitFactionGroup() return 'Horde' end; RouteLiteDB.flightTimes = nil")
ok("credits and licence are shipped", os.path.isfile(os.path.join(ADDON, "Data", "InFlight-LICENSE.txt"))
   and "InFlight" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
run("PRINTED = {}; RL.FlightsCommand('')")
ok("/rlite flights counts the built-in times", "built-in times" in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))

print("=== CAMPFIRE ===")
run("""AURAS = {}
C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return AURAS[id] end, GetAuraDataByIndex = function() return nil end }
InCombatLockdown = function() return false end""")
run("AURAS[1229739] = { name = 'Welcoming Campfire', icon = 135805, duration = 60, expirationTime = TIME + 45 }; RL.CampUpdate()")
ok("sitting at a campfire: the countdown icon shows", lua("RL.CampIcon('fire'):IsShown()") is True)
ok("   with the time left", lua("RL.CampIcon('fire').text:GetText()") == "0:45", lua("RL.CampIcon('fire').text:GetText()"))
ok("   and a ring that drains over the minute", lua("RL.CampIcon('fire').ring._cd[2]") == 60)
run("AURAS[1229739] = nil; AURAS[1229741] = { name = 'Camp Benefits', expirationTime = TIME + 3600 }; RL.CampUpdate()")
ok("Camp Benefits started: the icon goes", lua("RL.CampIcon('fire'):IsShown()") is False)
run("PRINTED = {}; AURAS[1229741].expirationTime = TIME + 240; RL.CampUpdate(); RL.CampUpdate()")
ok("4 minutes left: one warning in chat", lua("#PRINTED") == 1 and "Camp Benefits end in 4 minutes" in clean(lua("PRINTED[1]")), lua("PRINTED[1]"))
run("AURAS[1229739] = { name = 'Welcoming Campfire', duration = 0, expirationTime = 0 }; RL.CampUpdate()")
ok("an aura with no timer counts one minute from when it shows", lua("RL.CampIcon('fire').text:GetText()") == "1:00")
run("AURAS[1229739] = nil; RL.HelperSet('campfire', false); AURAS[1229739] = { duration = 60, expirationTime = TIME + 30 }; RL.CampUpdate()")
ok("switched off in Helpers: no icon", lua("RL.CampIcon('fire'):IsShown()") is False)
run("RL.HelperSet('campfire', true); AURAS[1229739] = nil; RL.CampUpdate()")

print("=== SLEEPING BAG ===")
run("AURAS[429959] = { name = 'Well Rested', applications = 1 }; RL.CampUpdate()")
ok("resting in the bag: the percent shows", lua("RL.CampIcon('bag'):IsShown()") is True and lua("RL.CampIcon('bag').text:GetText()") == "1%")
run("AURAS[429959].applications = 2; RL.CampUpdate()")
ok("   and climbs", lua("RL.CampIcon('bag').text:GetText()") == "2%")
run("PRINTED = {}; AURAS[429959].applications = 3; RL.CampUpdate()")
ok("target reached: Done! and a chat line", "Done" in clean(lua("RL.CampIcon('bag').text:GetText()")) and "Sleeping bag done" in clean(lua("PRINTED[1]") or ""))
run("TIME = TIME + 6; RL.CampUpdate()")
ok("   then the icon goes", lua("RL.CampIcon('bag'):IsShown()") is False)
run("AURAS[429959].applications = 2; RL.CampUpdate(); TIME = TIME + 200; RL.CampUpdate()")
ok("the percent stops moving for 3 minutes (you left the bag): the icon goes", lua("RL.CampIcon('bag'):IsShown()") is False)
run("RL.CampCommand('target 5')")
ok("/rlite camp target 5", lua("RL.CampTarget()") == 5)
run("InCombatLockdown = function() return true end; AURAS[429959].applications = 4; RL.CampUpdate()")
ok("in combat nothing is read", lua("RL.CampIcon('bag'):IsShown()") is False)
ok("Settings > Helpers lists both", all(x in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Helpers')) do o[#o+1] = l.label end return table.concat(o, '|') end)()") for x in ("Campfire countdown", "Sleeping bag progress")))
import sys
sys.exit(summary())
