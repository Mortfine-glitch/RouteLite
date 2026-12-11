from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RL.TrackerShow()")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

print("=== TOUT S'OUVRE DU COTE GAUCHE ===")
def anchor(n):
    return lua("(function() local p = %s._pt; return p and (tostring(p[1]) .. ' contre ' .. tostring(p[3]) .. '  x=' .. tostring(p[4])) end)()" % n)

run("RL.ZonesToggle(); RL.DungeonsToggle(); RL.PlacesToggle(); RL.TrainToggle(); RL.AvailSetShown(true)")
for label, n in [("Zones", "RouteLiteZones"), ("Dungeons", "RouteLiteDungeons"), ("Places", "RouteLitePlaces"),
                 ("What to train", "RouteLiteTrain")]:
    a = anchor(n)
    x = lua("%s._pt[4]" % n)
    ok("%s : son bord droit se cale sur le bord gauche du guide, et part vers la gauche" % label,
       a.startswith("TOPRIGHT contre TOPLEFT") and x < 0, a)

run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
ok("le Menu s'ouvre a gauche lui aussi", anchor("RouteLiteMenu").startswith("TOPRIGHT contre TOPLEFT"), anchor("RouteLiteMenu"))
run("RouteLiteMenu:Hide()")

run("D1 = { name = 'Wailing Caverns', map = 1413 }; RL.DungeonDetach(D1)")
a = anchor("RouteLiteWindungeonWailingCaverns")
ok("une fenetre detachee s'ouvre a gauche", a.startswith("TOPRIGHT contre TOPLEFT") and lua("RouteLiteWindungeonWailingCaverns._pt[4]") < 0, a)

print()
print("=== LE BLOC LAISSE DE LA PLACE A SA GAUCHE ===")
run("RouteLiteDB.guidePos = nil")
gx = lua("(function() local p = RouteLiteFrame._pt; return p and tostring(p[1]) .. ' x=' .. tostring(p[4]) end)()")
ok("au depart le guide n'est pas colle au bord gauche, les panneaux larges tiennent a sa gauche",
   lua("RouteLiteFrame._pt[4]") >= 560, gx)
ok("la droite de l'ecran reste libre pour le suivi d'objectifs du jeu",
   all(lua("%s._pt[1]" % n) == "TOPRIGHT" for n in ["RouteLiteZones", "RouteLiteDungeons", "RouteLitePlaces", "RouteLiteTrain"]))

print()
print("=== LA POSITION CHOISIE PAR LE JOUEUR RESTE PRIORITAIRE ===")
run("RouteLiteZones._pt = { 'TOPLEFT', UIParent, 'TOPLEFT', 900, -200 }; RouteLiteZones._s.OnDragStop(RouteLiteZones)")
run("RouteLiteZones:Hide(); RL.ZonesToggle()")
ok("un panneau deplace a droite y reste si c'est le choix du joueur",
   lua("RouteLiteZones._pt[4]") == 900, anchor("RouteLiteZones"))

import sys
sys.exit(summary())
