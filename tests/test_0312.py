"""0.31.2, revu en 0.41 : les routes de depart (niveaux 1-12) ont quitte le Menu pour Settings > Guide. Le Menu ne
garde que les fenetres, et sa hauteur suit ce qui est affiche."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
def open_menu():
    run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
def shown_labels():
    return lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text and f:IsShown() then t[#t + 1] = f._text end end for _, c in ipairs(RouteLiteMenu._children) do if c._text and c._text ~= '' and c._shown ~= false then t[#t + 1] = c._text end end return table.concat(t, '|') end)()")

run("LEVEL = 5")
open_menu()
lab = shown_labels()
ok("le Menu ne montre plus les routes de depart", "Start routes" not in lab and "Durotar (Orc, Troll)" not in lab, lab[-200:])
ok("   ni les reglages", "Other" not in lab and "Restart the guide" not in lab and "Direction arrow" not in lab)
ok("   il garde les fenetres et le bouton Settings", "Quests to do here" in lab and lua("RouteLiteMenu.gear ~= nil"))
last = lua("(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text == 'Sky Raid (mini-game)' then return f._pt[3] end end end)()")
ok("   la derniere ligne tient dans le Menu", -last + 22 <= lua("RouteLiteMenu._h"), "%s / %s" % (last, lua("RouteLiteMenu._h")))
ok("   et il est court", lua("RouteLiteMenu._h") < 380, lua("RouteLiteMenu._h"))
run("S = RL.SettingsOpen('guide')")
rows = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Settings > Guide liste les routes de depart", any("Durotar (Orc, Troll)" in (r or "") for r in rows), rows)
sys.exit(summary())
