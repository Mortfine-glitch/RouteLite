"""0.52.0: wording pass (lexicon). Chat lines in game words, short /rlite help, /rlite opens the menu, credits in one
place, Helpers in sections, Forever quests only."""
import os, glob, re
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
src = "".join(open(f, encoding="utf-8").read() for f in glob.glob(os.path.join(ADDON, "*.lua")))
ok("no 'module not loaded' left in chat lines", "module not loaded" not in src.lower())
ok("no 'data from' credit in a tip or label", not re.search(r'"[^"\n]*\(data from [^"\n]*"', src))
run("PRINTED = {}; RL.NotReady('the arrow')")
m = clean(lua("PRINTED[#PRINTED]"))
ok("a feature that did not load says what to do", "The arrow isn't ready" in m and "/reload" in m and "reinstall" in m, m)
run("PRINTED = {}; SlashCmdList.ROUTELITE('help')")
p = clean(" ".join(str(v) for v in lua("PRINTED").values()))
ok("/rlite help is the short list", "Common commands" in p and "help all" in p and "dump PATH" not in p, p[:80])
run("PRINTED = {}; SlashCmdList.ROUTELITE('help all')")
ok("/rlite help all has every command", "dump PATH" in clean(lua("PRINTED[#PRINTED]")))
run("PRINTED = {}; SlashCmdList.ROUTELITE('nosuchthing')")
p = clean(" ".join(str(v) for v in lua("PRINTED").values()))
ok("an unknown command says so, then the short help", 'No command called "nosuchthing"' in p and "Common commands" in p, p[:80])
run("SlashCmdList.ROUTELITE('')")
ok("/rlite opens the menu", lua("RouteLiteMenu ~= nil and RouteLiteMenu:IsShown()") is True)
run("PRINTED = {}; RL.CreditsPrint()")
p = clean(" ".join(str(v) for v in lua("PRINTED").values()))
ok("credits name the data sources", "QuestieDB" in p and "CMaNGOS" in p and "DonData" in p and "Forever Gear Database" in p and "guidelime" in p, p[:80])
labels = lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Advanced')) do o[#o+1] = l.label end return table.concat(o, '|') end)()")
ok("Advanced: Credits, then For testing last", "Data sources and licences" in labels and "For testing|Check route names|Reset|Reset this page" in labels, labels)
labels = lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Helpers')) do o[#o+1] = l.label end return table.concat(o, '|') end)()")
ok("Helpers in sections: Tooltips, Merchants, Alerts, Gold farming",
   labels.index("Tooltips") < labels.index("Merchants") < labels.index("Alerts") < labels.index("Gold farming"), labels)
ok("   the rare sound reads as a sentence", "Play a sound with the rare alert" in labels)
ok("   every helper is still there", all(lua("RL.HelperList()")[i]["label"].strip() in labels for i in range(1, 16) if lua("RL.HelperList()")[i]["key"] not in ("ahtips", "ahsell", "timed", "xpbar")))
run("PRINTED = {}; RL.PlacesCommand('go nowhere')")
ok("Places: an unknown type is named", 'No place type called "nowhere"' in clean(lua("PRINTED[#PRINTED]")), clean(lua("PRINTED[#PRINTED]")))
run("""PRINTED = {}; local c = C_Map.CanSetUserWaypointOnMap; C_Map.CanSetUserWaypointOnMap = function() return false end
C_Map.GetMapInfo = C_Map.GetMapInfo or function() return { name = 'Elwynn Forest' } end
RL.SetWaypoint({ map = 1429, x = 45.2, y = 60.1 }); C_Map.CanSetUserWaypointOnMap = c""")
m = clean(lua("PRINTED[#PRINTED]"))
ok("no map pin: says where to go in zone words", "Can't place a map pin here. Head to" in m and "45, 60" in m, m)
import sys
sys.exit(summary())
