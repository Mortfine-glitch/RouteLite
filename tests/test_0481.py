"""0.48.1: Classic + Forever quests (DonData: All The Things' Forever data and player reports), with Forever's own
quest givers. Duplicates Forever re-numbered are always left out; Classic quests Forever's data does not list (like
"Betrayed" from Belgrom Rockmaul, 3504) only with the strict switch, off by default."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 52; UnitLevel = function() return LEVEL end; MAPNOW = 1454
RL.OnQuestieReady()
function Has(map, id) for _, it in ipairs(RL.AvailGather('all', true, map)) do if it.e.id == id then return true end end return false end""")
ok("the Forever data is loaded", lua("RL.DATA.FOREVER ~= nil and RL.DATA.FOREVER.always[2521] ~= nil and RL.DATA.FOREVER.strict[3504] ~= nil") is True)
ok("a duplicate Forever re-numbered is always left out (To Serve Kum'isha 2521)", lua("RL.NotInForever(2521)") is True)
ok("strict is off by default", lua("RL.ForeverStrictOn()") is False)
ok("   Betrayed (3504, Orgrimmar) is still offered (Classic + Forever)", lua("Has(1454, 3504)") is True)
ok("   Ag'tor's Betrayed (3505, Azshara) is kept", lua("RL.NotInForever(3505)") is False)
ok("a Forever quest the Classic data lacks is added (7741)", lua("RL.Lib().Quest.name(7741)") == "Praise from the Emerald Circle")
run("PRINTED = {}; RL.ForeverCommand()")
ok("/rlite forever says what is left out", "left out" in clean(lua("PRINTED[#PRINTED-1]")) and "Strict: off" in clean(lua("PRINTED[#PRINTED]")))
run("RL.ForeverCommand('strict')")
ok("/rlite forever strict turns it on", lua("RL.ForeverStrictOn()") is True)
ok("   Betrayed (3504) is left out in strict", lua("Has(1454, 3504)") is False)
ok("   counted", lua("RL.ForeverOutCount() > 0") is True, lua("RL.ForeverOutCount()"))
run("RL.ForeverCommand('all')")
ok("/rlite forever all turns it off again", lua("RL.ForeverStrictOn()") is False and lua("Has(1454, 3504)") is True)
lib = "RL.Lib()"
ok("a giver Forever changed is used (The Hunter's Path, Mulgore: 3061)",
   lua("(function() local b = RL.Lib().Quest.startedBy(6066); return b and b[1] and b[1][1] end)()") == 3061)
ok("the strict switch is in Settings > Quests", "Only quests in Forever's data (strict)" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Quests')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"))
ok("credits and the ATT licence are shipped", os.path.isfile(os.path.join(ADDON, "Data", "ATT-LICENSE.txt"))
   and "DonData" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
import sys
sys.exit(summary())
