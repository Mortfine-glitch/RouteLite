from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RL.TrackerShow()")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

print("=== 1. PLUSIEURS PANNEAUX OUVERTS EN MEME TEMPS ===")
run("RL.ZonesToggle(); RL.DungeonsToggle(); RL.PlacesToggle(); RL.TrainToggle(); RL.AvailSetShown(true)")
names = ["RouteLiteZones", "RouteLiteDungeons", "RouteLitePlaces", "RouteLiteTrain", "RouteLiteAvailFrame"]
shown = [n for n in names if lua("%s and %s:IsShown()" % (n, n))]
ok("les cinq panneaux restent ouverts ensemble (aucun ne chasse les autres)", len(shown) == 5, "%d ouverts: %s" % (len(shown), shown))
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
ok("ouvrir le Menu ne ferme pas les panneaux", lua("RouteLiteMenu:IsShown()") == True and lua("RouteLiteZones:IsShown()") == True)
run("RouteLiteMenu:Hide()")

print()
print("=== 2. CHAQUE PANNEAU SE DEPLACE ET RETIENT SA PLACE ===")
pts = {}
for n in names:
    p = lua("(function() local p = %s._pt; return p and (tostring(p[3]) .. ',' .. tostring(p[4]) .. ',' .. tostring(p[5])) end)()" % n)
    pts[n] = p
ok("a l'ouverture ils sont decales les uns des autres, donc aucun n'en cache un autre",
   len(set(pts.values())) == len(pts), str(list(pts.values())))
run("RouteLitePlaces._pt = { 'TOPLEFT', UIParent, 'TOPLEFT', 640, -300 }")
run("RouteLitePlaces._s.OnDragStop(RouteLitePlaces)")
saved = lua("(function() local p = RouteLiteDB.winPos and RouteLiteDB.winPos['places']; return p and table.concat({tostring(p[1]), tostring(p[3]), tostring(p[4])}, '/') end)()")
ok("en lachant un panneau, sa place est retenue", saved == "TOPLEFT/640/-300", saved)
run("RouteLitePlaces:Hide(); RL.PlacesToggle()")
back = lua("(function() local p = RouteLitePlaces._pt; return tostring(p[1]) .. '/' .. tostring(p[4]) .. ',' .. tostring(p[5]) end)()")
ok("   refermé puis rouvert, il revient a l'endroit choisi", back == "TOPLEFT/640,-300", back)
run("RouteLitePlaces._s.OnDragStart(RouteLitePlaces)")
ok("   tirer un panneau deplace ce panneau seul, pas le bloc du guide",
   lua("RouteLitePlaces._moving") == True and lua("RouteLiteFrame._moving") != True)
run("RouteLitePlaces._s.OnDragStop(RouteLitePlaces)")

print()
print("=== 3. UN PANNEAU OUVRE SES PROPRES FENETRES ===")
run("""
D1 = { name = "Wailing Caverns", map = 1413, min = 15, max = 25 }
D2 = { name = "Ragefire Chasm", map = 1454, min = 13, max = 18 }
""")
run("RL.DungeonDetach(D1); RL.DungeonDetach(D2)")
lst = lua("(function() local o = {} for _, e in ipairs(RL.WindowList()) do o[#o+1] = e.title end return table.concat(o, ' | ') end)()")
ok("deux donjons ouverts chacun dans sa fenetre, en meme temps", "Wailing Caverns" in lst and "Ragefire Chasm" in lst, lst)
ok("   ce sont bien deux fenetres distinctes", lua("RL.WindowIsOpen('dungeon:Wailing Caverns')") == True and lua("RL.WindowIsOpen('dungeon:Ragefire Chasm')") == True)
w1 = lua("(function() local p = RouteLiteWindungeonWailingCaverns._pt; return tostring(p[4]) .. ',' .. tostring(p[5]) end)()")
w2 = lua("(function() local p = RouteLiteWindungeonRagefireChasm._pt; return tostring(p[4]) .. ',' .. tostring(p[5]) end)()")
ok("   la seconde s'ouvre decalee, pas par-dessus la premiere", w1 != w2, "%s puis %s" % (w1, w2))
ok("   chacune porte son titre", clean(lua("RouteLiteWindungeonWailingCaverns.title._text")).startswith("Wailing Caverns"))
ok("   chacune porte un x", lua("RouteLiteWindungeonWailingCaverns.closeX ~= nil") == True)
run("RL.DungeonDetach(D1)")
ok("   redemander le meme donjon reutilise sa fenetre au lieu d'en empiler une autre", lua("#RL.WindowList()") == 2)

run("RouteLiteWindungeonWailingCaverns._pt = { 'TOPLEFT', UIParent, 'TOPLEFT', 100, -500 }")
run("RouteLiteWindungeonWailingCaverns._s.OnDragStop(RouteLiteWindungeonWailingCaverns)")
run("RL.WindowClose('dungeon:Wailing Caverns'); RL.DungeonDetach(D1)")
ok("   une fenetre detachee retient sa place elle aussi",
   lua("(function() local p = RouteLiteWindungeonWailingCaverns._pt; return tostring(p[4]) .. ',' .. tostring(p[5]) end)()") == "100,-500")
run("RouteLiteWindungeonRagefireChasm.closeX._s.OnClick(RouteLiteWindungeonRagefireChasm.closeX)")
ok("   son x ferme cette fenetre seulement", lua("RL.WindowIsOpen('dungeon:Ragefire Chasm')") == False and lua("RL.WindowIsOpen('dungeon:Wailing Caverns')") == True)

print()
print("=== 4. LES COMMANDES ===")
run("PRINTED = {}; SlashCmdList.ROUTELITE('windows')")
msg = clean(" ".join(str(m) for m in lua("PRINTED").values()))
ok("/rlite windows enumere ce qui est ouvert", "Wailing Caverns" in msg and "Open windows" in msg, msg[:110])
run("PRINTED = {}; SlashCmdList.ROUTELITE('windows close')")
ok("/rlite windows close ferme les fenetres detachees", lua("RL.WindowIsOpen('dungeon:Wailing Caverns')") == False)
ok("   mais laisse les panneaux ouverts", lua("RouteLiteZones:IsShown()") == True)
run("SlashCmdList.ROUTELITE('windows reset')")
reset = lua("(function() local p = RouteLitePlaces._pt; return tostring(p[2] == RouteLiteFrame) end)()")
ok("/rlite windows reset ramene les panneaux a cote du guide", reset == "true" and lua("RouteLiteDB.winPos") is None)

print()
print("=== 5. LE X DU GUIDE FERME TOUT, FENETRES DETACHEES COMPRISES ===")
run("RL.DungeonDetach(D1); RouteLiteFrame.closeX._s.OnClick(RouteLiteFrame.closeX)")
ok("tout se ferme d'un coup", lua("RL.WindowIsOpen('dungeon:Wailing Caverns')") == False and lua("RouteLiteZones:IsShown()") == False and lua("RouteLiteFrame:IsShown()") == False)
run("SlashCmdList.ROUTELITE('')")
ok("/rlite ramene le guide", lua("RouteLiteFrame:IsShown()") == True)

import sys
sys.exit(summary())
