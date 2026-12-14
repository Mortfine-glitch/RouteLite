"""0.41.4: the Menu starts with Settings, then the windows in three groups."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
items = lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f:IsShown() and f._text and f._text ~= '' and f._pt then t[#t+1] = {f._pt[3], f._text} end end for _, c in ipairs(RouteLiteMenu._children) do if c._text and c._text ~= '' and c._shown ~= false and c._pt then t[#t+1] = {c._pt[3], c._text} end end table.sort(t, function(a, b) return a[1] > b[1] end) local o = {} for i, x in ipairs(t) do o[i] = x[2] end return table.concat(o, '|') end)()").split("|")
ok("0.54: the title is the first line", items[0] == "RouteLite", items[:3])
ok("   Settings is the gear and the link at the bottom", lua("RouteLiteMenu.gear ~= nil and RouteLiteMenu.setLink ~= nil"))
order = ["LEVELING", "Quests to do here", "Choose a zone", "Dungeons", "What to train", "Places of interest",
         "GOLD AND PROFESSIONS", "Farm and gold", "Market (AH prices)", "Professions", "EXTRAS", "Calculator", "Sky Raid (mini-game)"]
ok("then Leveling, Gold and professions, Extras", [i for i in items if i in order] == order, items)
ok("the Menu stays short", lua("RouteLiteMenu._h") < 380, lua("RouteLiteMenu._h"))
summary()
