"""0.41.7: profession guides open wow-professions.com/forever by default (the links its index page lists)."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RouteLiteDB.profSite = nil")
ok("wow-professions.com is the default", lua("RL.ProfSite()") == "wow-professions")
want = {"alchemy": "alchemy", "blacksmithing": "blacksmithing", "enchanting": "enchanting", "engineering": "engineering",
        "leatherworking": "leatherworking", "tailoring": "tailoring", "mining": "mining", "herbalism": "herbalism",
        "skinning": "skinning", "firstaid": "first-aid", "cooking": "cooking", "fishing": "fishing"}
for k, slug in want.items():
    ok("   %s guide link" % k, lua("(RL.ProfGuideURL('%s'))" % k) == "https://www.wow-professions.com/forever/%s-leveling-guide" % slug)
run("RL.ProfSetSite('wowhead')")
ok("0.41.8: Wowhead is gone (a saved choice of it falls back)", lua("RL.ProfSite()") == "wow-professions" and "wowhead" not in open(os.path.join(ADDON, "Professions.lua")).read().lower().replace("wowhead was dropped", ""))
ok("Lockpicking", lua("(RL.ProfGuideURL('lockpicking'))") == "https://www.wow-professions.com/forever/lockpicking-leveling-guide")
ok("Fishing + Cooking", lua("(RL.ProfGuideURL('fishcook'))") == "https://www.wow-professions.com/forever/fishing-and-cooking-leveling-guide")
ok("Camping", lua("(RL.ProfGuideURL('camping'))") == "https://www.wow-professions.com/forever/camping-guide")
ok("Merchant's Favor", lua("(RL.ProfGuideURL('merchant'))") == "https://www.wow-professions.com/forever/merchants-favor-durotar-supply-azeroth-commerce")
run("UnitClass = function() return 'Warrior', 'WARRIOR' end; W = RL.ProfessionsOpen(); W.offset = 100; RL.WindowRefresh('professions')")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 30) if lua("W.rows[%d] ~= nil" % i)]
ok("the window has a More guides part", any(r.startswith("More guides") for r in rows) and "Camping" in rows and "Merchant's Favor" in rows and "Fishing + Cooking" in rows, rows)
ok("   no Lockpicking for a warrior", "Lockpicking" not in rows)
run("UnitClass = function() return 'Rogue', 'ROGUE' end; W = RL.ProfessionsOpen(); W.offset = 100; RL.WindowRefresh('professions')")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 30) if lua("W.rows[%d] ~= nil" % i)]
ok("   Lockpicking for a rogue", "Lockpicking" in rows, rows)
run("for i = 1, 30 do local r = W.rows[i]; if r and r.text:GetText() == 'Camping' then r.onClick() end end")
ok("clicking Camping gives its link to copy", lua("RouteLiteCopyBoxEdit:GetText()") == "https://www.wow-professions.com/forever/camping-guide")
summary()
