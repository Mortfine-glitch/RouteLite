"""0.48.1: only the quests WoW Forever has (DonData: All The Things' Forever data and player reports), with Forever's
own quest givers. "Betrayed" from Belgrom Rockmaul (3504) is not in Forever: only Ag'tor's start in Azshara is."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 52; UnitLevel = function() return LEVEL end; MAPNOW = 1454
RL.OnQuestieReady()
function Has(map, id) for _, it in ipairs(RL.AvailGather('all', true, map)) do if it.e.id == id then return true end end return false end""")
ok("the Forever data is loaded", lua("RL.DATA.FOREVER ~= nil and RL.DATA.FOREVER.gone[3504] ~= nil") is True)
ok("Betrayed (3504, Orgrimmar) is not offered", lua("Has(1454, 3504)") is False)
ok("   Ag'tor's Betrayed (3505, Azshara) is kept", lua("RL.NotInForever(3505)") is False)
ok("   counted in /rlite forever", lua("RL.ForeverOutCount() > 500") is True, lua("RL.ForeverOutCount()"))
run("PRINTED = {}; RL.ForeverCommand('show')")
ok("/rlite forever show: back in the list", lua("Has(1454, 3504)") is True)
ok("   chat says so", "shown" in clean(lua("PRINTED[#PRINTED]")))
run("RL.ForeverCommand('hide')")
ok("/rlite forever hide: gone again", lua("Has(1454, 3504)") is False)
lib = "RL.Lib()"
ok("a giver Forever changed is used (The Hunter's Path, Mulgore: 3061)",
   lua("(function() local b = RL.Lib().Quest.startedBy(6066); return b and b[1] and b[1][1] end)()") == 3061)
run("RouteLiteDB.showNotForever = true")
ok("   the old one with the filter off", lua("(function() local b = RL.Lib().Quest.startedBy(6066); return b and b[1] and b[1][1] end)()") == 3407)
run("RouteLiteDB.showNotForever = nil")
ok("Settings > Quests has the switch", "Only quests WoW Forever has" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Quests')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
ok("credits and the ATT licence are shipped", os.path.isfile(os.path.join(ADDON, "Data", "ATT-LICENSE.txt"))
   and "DonData" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
import sys
sys.exit(summary())
