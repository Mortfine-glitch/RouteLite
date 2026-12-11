from harness import *

print("=== LA PANNE SIGNALEE : RouteLiteDB.collapsed etait utilise par deux choses ===")
# une sauvegarde abimee par la version precedente : le repli du guide a ecrase les zones repliees
run("RouteLiteDB = { step = 1, route = 'UNDEAD_MAGE', collapsed = true }")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
ok("au chargement, la valeur abimee est reparee et deplacee dans sa propre cle",
   lua("RouteLiteDB.collapsed") is None and lua("RouteLiteDB.guideFolded") == True,
   "collapsed=%s guideFolded=%s" % (lua("RouteLiteDB.collapsed"), lua("RouteLiteDB.guideFolded")))
ok("   le guide est toujours replie, le reglage n'est pas perdu", lua("RL.GuideCollapsed()") == True)

run("RL.TrackerShow()")
err = None
try:
    run("RL.TrackerRefresh()")
except Exception as e:
    err = str(e)
ok("le suivi des quetes se rafraichit sans erreur (c'etait le plantage de Tracker.lua:123)", err is None, err or "")

print()
print("=== LES DEUX REGLAGES NE SE MARCHENT PLUS DESSUS ===")
run("RL.GuideCollapse(true)")
run("if type(RouteLiteDB.collapsed) ~= 'table' then RouteLiteDB.collapsed = {} end; RouteLiteDB.collapsed['Durotar'] = true")
run("RL.GuideCollapse(false)")
ok("replier puis deplier le guide ne touche pas aux zones repliees du suivi",
   lua("type(RouteLiteDB.collapsed)") == "table" and lua("RouteLiteDB.collapsed['Durotar']") == True)
run("RL.GuideCollapse(true)")
ok("et replier des zones ne touche pas au repli du guide", lua("RL.GuideCollapsed()") == True and lua("type(RouteLiteDB.collapsed)") == "table")

err = None
try:
    run("RL.TrackerRefresh(); if RL.RouteRebuild then RL.RouteRebuild() end; RL.TrackerRefresh()")
except Exception as e:
    err = str(e)
ok("le chemin complet du rapport (RouteRebuild -> TrackerRefresh) passe sans erreur", err is None, err or "")

print()
print("=== UNE SAUVEGARDE ABIMEE AUTREMENT NE FAIT PLUS TOMBER LE SUIVI ===")
for bad in ["'du texte'", "42", "false"]:
    run("RouteLiteDB.collapsed = %s" % bad)
    err = None
    try:
        run("RL.TrackerRefresh()")
    except Exception as e:
        err = str(e)
    ok("collapsed = %s : le suivi tient bon" % bad, err is None, err or "")

import sys
sys.exit(summary())
