"""0.43.3: inside a dungeon the Route and Zone tabs show the dungeon's quests with their objectives (the game gives no
position in an instance, so the route found nothing); quests filed under the dungeon's name count at once; the guide
and Quests here speak of the dungeon."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""LEVEL = 49; UnitLevel = function() return LEVEL end
LOG = { { isHeader = true, title = "Zul'Farrak" },
        { title = 'Divino-matic Rod', questID = 2768, level = 47 },
        { title = 'Troll Temper', questID = 2936, level = 46 },
        { isHeader = true, title = 'Tanaris' },
        { title = 'Thistleshrub Valley', questID = 3362, level = 50 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(id) if id == 2936 then return { { type = 'item', text = 'Troll Temper: 3/20', finished = false } } end return {} end
IsInInstance = function() return true, 'party' end; GetInstanceInfo = function() return "Zul'Farrak" end
C_Map.GetPlayerMapPosition = function() return nil end
RL.DungeonQuestSet = function() return nil end   -- the dungeon scan is not done yet""")
ok("Zul'Farrak is recognised", lua("RL.CurrentDungeon().name") == "Zul'Farrak")
ok("its quests from the log count at once (by the log's header)", lua("#RL.DungeonLogQuests(RL.CurrentDungeon())") == 2)
run("""function GRAB(tab) RL.TrackerShow(tab); local out = {}; for _, f in ipairs(FRAMES) do if f._shown and f.text and f.text._text and f.text._text ~= '' then out[#out + 1] = f.text._text end end return table.concat(out, ' / ') end""")
for tab in ("route", "zone", "tracker"):
    t = clean(lua("GRAB('%s')" % tab))
    ok("%s tab inside: the dungeon's quests with their objectives" % tab, "Troll Temper: 3/20" in t and "Divino-matic Rod" in t and "Thistleshrub" not in t, t[:300])
t = clean(lua("(function() RL.TrackerShow('route'); local o = {} for _, f in ipairs(FRAMES) do if f._shown and f.text and f.text._text then o[#o + 1] = f.text._text end end return table.concat(o, ' / ') end)()"))
ok("   'Dungeon mode' and 'In Zul'Farrak' head the list, no 'No route yet'", "Dungeon mode: Zul'Farrak - 2 of your 3 quests" in t and "In Zul'Farrak" in t and "No route yet" not in t)
g = clean(lua("RL.PickText()"))
ok("the guide: 'In Zul'Farrak: 2 of your quests are here'", "In Zul'Farrak: 2 of your quests are here" in g, g)
run("RL.DungeonModeToggle()")
ok("dungeon mode off: the Route tab is the route again", "No route yet" in clean(lua("(function() RL.TrackerShow('route'); local o = {} for _, f in ipairs(FRAMES) do if f._shown and f.text and f.text._text then o[#o + 1] = f.text._text end end return table.concat(o, ' / ') end)()")))
run("RL.DungeonModeToggle(); IsInInstance = function() return false, 'none' end")
ok("outside: the guide is back to zones", "In Zul'Farrak" not in clean(lua("RL.PickText()")))
run("C_Map.GetBestMapForUnit = function() return nil end; IsInInstance = function() return true, 'party' end; ERR = nil; local ok, e = pcall(RL.TrackerRefresh); if not ok then ERR = e end; OKP = pcall(RL.PlayerPos, nil)")
ok("0.43.3: no map inside (nil): the tracker draws without an error", lua("ERR") is None and lua("OKP") is True, lua("ERR"))
summary()
