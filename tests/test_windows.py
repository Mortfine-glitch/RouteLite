from harness import *

fire("ADDON_LOADED", "RouteLite")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
run("RL.TrackerShow()")

print("=== 1. LE GUIDE ET LE SUIVI NE FONT QU'UN SEUL BLOC ===")
anchor = lua("(function() local p = RouteLiteTracker._pt; return p and (tostring(p[1]) .. '/' .. tostring(p[3]) .. '/' .. tostring(p[4]) .. ',' .. tostring(p[5])) end)()")
ok("le suivi est ancre sous le guide (coin haut-gauche contre le coin bas-gauche)",
   anchor == "TOPLEFT/BOTTOMLEFT/0,-2", anchor)
ok("il n'est plus ancre a UIParent, donc il ne peut plus deriver tout seul",
   lua("RouteLiteTracker._pt[2] == RouteLiteFrame"))

run("RouteLiteTracker._s.OnDragStart(RouteLiteTracker)")
ok("tirer le suivi deplace le guide, donc tout le bloc bouge ensemble",
   lua("RouteLiteFrame._moving") == True and lua("RouteLiteTracker._moving") != True)
run("RouteLiteFrame._pt = { 'LEFT', UIParent, 'LEFT', 300, 55 }")
run("RouteLiteTracker._s.OnDragStop(RouteLiteTracker)")
saved = lua("(function() local p = RouteLiteDB.guidePos; return p and table.concat({tostring(p[1]), tostring(p[3]), tostring(p[4])}, '/') end)()")
ok("en lachant, la position du bloc est retenue dans les reglages", saved == "LEFT/300/55", saved)

print()
print("=== 2. LE GUIDE SE REPLIE DERRIERE SON CHEVRON ===")
run("RL.SetDestination({ map = 1434, name = 'Stranglethorn Vale', min = 28, max = 50 })")
full_h = lua("RouteLiteFrame._h")
full_txt = clean(lua("RL.GuideText()"))
# 0.26 : le trajet n'occupe plus le guide, ses etapes sont dans l'onglet Route du suivi (test_trip_route.py)
ok("deplie : le guide annonce le trajet en une ligne et renvoie a l'onglet Route", full_txt.startswith("Trip to Stranglethorn") and "Route tab" in full_txt, repr(full_txt[:60]))
ok("   les boutons du bas sont visibles", lua("RouteLiteFrame.bottom[1]:IsShown()") == True)
ok("   le chevron pointe vers le bas", lua("RouteLiteFrame.chev.label._text") in ("v", ">"), lua("RouteLiteFrame.chev.label._text"))

run("RouteLiteFrame.chev._s.OnClick(RouteLiteFrame.chev)")
small_h = lua("RouteLiteFrame._h")
small_txt = clean(lua("RL.GuideText()"))
ok("un clic sur le chevron replie le guide : il ne reste qu'une ligne", "\n" not in small_txt, repr(small_txt))
ok("   c'est bien la ligne du trajet en cours qui reste", small_txt.startswith("Trip to"), repr(small_txt))
ok("   la fenetre est nettement plus courte", small_h < full_h, "%s -> %s" % (full_h, small_h))
ok("   les fleches d'etape < > sont cachees", lua("RouteLiteFrame.bottom[1]:IsShown()") == False and lua("RouteLiteFrame.bottom[2]:IsShown()") == False)
ok("   le titre reste lisible", "Level 35" in clean(lua("RouteLiteFrame.title._text")))
ok("   le chevron a change de sens", lua("RouteLiteFrame.chev.label._text") == ">")
ok("   le suivi remonte avec lui (toujours colle)",
   lua("RouteLiteTracker._pt[1]") == "TOPLEFT" and lua("RouteLiteTracker._pt[2] == RouteLiteFrame"))

run("RouteLiteFrame.chev._s.OnClick(RouteLiteFrame.chev)")
ok("un deuxieme clic le deplie a nouveau, a sa taille d'avant", lua("RouteLiteFrame._h") == full_h and lua("RouteLiteFrame.bottom[1]:IsShown()") == True)
run("SlashCmdList.ROUTELITE('fold')")
ok("/rlite fold replie aussi", lua("RL.GuideCollapsed()") == True)
ok("   l'etat est retenu dans les reglages", lua("RouteLiteDB.guideFolded") == True)
run("SlashCmdList.ROUTELITE('fold')")

print()
print("=== 3. UN X SUR CHAQUE FENETRE OUVERTE PAR UNE OPTION ===")
panels = [
    ("Zones", "RL.ZonesToggle", "RouteLiteZones"),
    ("Dungeons", "RL.DungeonsToggle", "RouteLiteDungeons"),
    ("Places", "RL.PlacesToggle", "RouteLitePlaces"),
    ("What to train", "RL.TrainToggle", "RouteLiteTrain"),
]
# la liste des quetes de la zone n'existe qu'une fois QuestieDB pret
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")
run("RL.AvailSetShown(true)")   # elle appartient au bloc, testee dans test_block.py
for label, toggle, name in panels:
    run(("%s(true)" % toggle) if "SetShown" in toggle else ("%s()" % toggle))
    shown = lua("%s and %s:IsShown()" % (name, name))
    has_x = lua("%s and %s.closeX ~= nil" % (name, name))
    ok("%s : s'ouvre et porte un x" % label, shown == True and has_x == True, "ouverte=%s x=%s" % (shown, has_x))
    if has_x:
        run("%s.closeX._s.OnClick(%s.closeX)" % (name, name))
        ok("   le x la ferme", lua("%s:IsShown()" % name) == False)

run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end")
run("MENUBTN._s.OnClick(MENUBTN)")
menu_x = lua("RouteLiteMenu and RouteLiteMenu.closeX ~= nil")
run("if RouteLiteMenu:IsShown() then RouteLiteMenu.closeX._s.OnClick(RouteLiteMenu.closeX) end")
ok("   son x le ferme", lua("RouteLiteMenu:IsShown()") == False)
ok("le Menu porte un x lui aussi", menu_x == True)
ok("le suivi des quetes porte un x", lua("RouteLiteTracker.closeX ~= nil") == True)
run("RouteLiteTracker.closeX._s.OnClick(RouteLiteTracker.closeX)")
ok("   son x le ferme", lua("RouteLiteTracker:IsShown()") == False)
run("RL.TrackerShow()")

print()
print("=== 4. LE MENU S'OUVRE DEPUIS LE GUIDE, PLUS DEPUIS LE SUIVI ===")
run("if RouteLiteMenu and RouteLiteMenu:IsShown() then RouteLiteMenu:Hide() end")
run("RouteLiteFrame._s = RouteLiteFrame._s or {}")
# le bouton Menu du guide
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end")
run("MENUBTN._s.OnClick(MENUBTN)")
ok("le menu s'ouvre", lua("RouteLiteMenu:IsShown()") == True)
ok("il est ancre a gauche de la fenetre du guide",
   lua("RouteLiteMenu._pt[2] == RouteLiteFrame"), lua("tostring(RouteLiteMenu._pt[1])"))
run("RouteLiteMenu:Hide(); RouteLiteTracker:Hide(); MENUBTN._s.OnClick(MENUBTN)")
ok("   suivi ferme : toujours ancre au guide", lua("RouteLiteMenu._pt[2] == RouteLiteFrame"))
run("RouteLiteMenu:Hide(); RL.TrackerShow()")

print()
print("=== 5. LE X DU GUIDE FERME TOUT, /rlite ramene ===")
run("PRINTED = {}; RL.ZonesToggle()")
run("RouteLiteFrame.closeX._s.OnClick(RouteLiteFrame.closeX)")
ok("le guide se ferme", lua("RouteLiteFrame:IsShown()") == False)
ok("   le suivi aussi, puisqu'ils forment un bloc", lua("RouteLiteTracker:IsShown()") == False)
ok("   le panneau ouvert se ferme avec eux", lua("RouteLiteZones:IsShown()") == False)
msg = clean(" ".join(str(m) for m in lua("PRINTED").values()))
ok("   le chat dit comment revenir", "/rlite" in msg, msg[:70])
run("SlashCmdList.ROUTELITE('')")
ok("taper /rlite tout court ramene le guide", lua("RouteLiteFrame:IsShown()") == True)
run("PRINTED = {}; SlashCmdList.ROUTELITE('')")
msg2 = clean(" ".join(str(m) for m in lua("PRINTED").values()))
ok("   une fois visible, /rlite ouvre le menu (0.52)", lua("RouteLiteMenu ~= nil and RouteLiteMenu:IsShown()") == True)

print()
print("=== 6. LES PANNEAUX NE COUVRENT PLUS LE SUIVI DES QUETES ===")
run("RL.TrackerShow()")
for label, toggle, name in panels:
    run(("%s(true)" % toggle) if "SetShown" in toggle else ("%s()" % toggle))
    side = lua("(function() local p = %s._pt; return p and (tostring(p[1]) .. '/' .. tostring(p[3])) end)()" % name)
    ok("%s s'ouvre a gauche du bloc, du cote libre de l'ecran" % label, side == "TOPRIGHT/TOPLEFT", side)
    run("%s:Hide()" % name)

import sys
sys.exit(summary())
