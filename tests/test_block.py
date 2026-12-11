from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

print("=== 1. LES TROIS FENETRES DU BLOC ONT LA MEME LARGEUR ===")
W = lua("RL.BLOCK_W")
widths = {n: lua("%s._w" % n) for n in ["RouteLiteFrame", "RouteLiteTracker", "RouteLiteAvailFrame"]}
ok("guide, suivi et liste des quetes partagent une largeur unique (%s)" % W,
   set(widths.values()) == {W}, str(widths))

print()
print("=== 2. ELLES SONT EMPILEES DES LE LANCEMENT ===")
def pt(n):
    return lua("(function() local p = %s._pt; return p and (tostring(p[1]) .. ' sous ' .. tostring(p[3]) .. ' de ' .. (p[2] == RouteLiteFrame and 'guide' or (p[2] == RouteLiteTracker and 'suivi' or 'ecran')) .. ' y=' .. tostring(p[5])) end)()" % n)
ok("le suivi est collé sous le guide", pt("RouteLiteTracker") == "TOPLEFT sous BOTTOMLEFT de guide y=-2", pt("RouteLiteTracker"))
ok("la liste des quetes est collee sous le suivi", pt("RouteLiteAvailFrame") == "TOPLEFT sous BOTTOMLEFT de suivi y=-2", pt("RouteLiteAvailFrame"))
ok("   c'est l'etat de depart, sans rien deplacer", lua("RouteLiteDB.winPos") is None and lua("RouteLiteDB.guidePos") is None)

run("RouteLiteTracker:Hide(); RL.BlockDock()")
ok("suivi ferme : la liste des quetes remonte directement sous le guide",
   pt("RouteLiteAvailFrame") == "TOPLEFT sous BOTTOMLEFT de guide y=-2", pt("RouteLiteAvailFrame"))
run("RL.TrackerShow(); RL.BlockDock()")
ok("suivi rouvert : la liste reprend sa place dessous", pt("RouteLiteAvailFrame") == "TOPLEFT sous BOTTOMLEFT de suivi y=-2")

run("RL.GuideCollapse(true)")
ok("guide replie : la pile se resserre, les trois restent alignees",
   pt("RouteLiteTracker").startswith("TOPLEFT sous BOTTOMLEFT de guide") and lua("RouteLiteAvailFrame._w") == W)
run("RL.GuideCollapse(false)")

ok("la liste des quetes ne se deplace pas toute seule : elle appartient au bloc",
   lua("RouteLiteAvailFrame._s.OnDragStart") is None)
run("RL.ZonesToggle()")
ok("   les autres panneaux restent libres et a gauche",
   lua("RouteLiteZones._pt[1]") == "TOPRIGHT" and lua("RouteLiteZones._s.OnDragStart ~= nil") == True)

print()
print("=== 3. LE SUIVI D'ORIGINE DE WOW EST MASQUE PAR DEFAUT ===")
run("function Gone() return (not ObjectiveTrackerFrame:IsShown()) or ObjectiveTrackerFrame:GetAlpha() == 0 end")
ok("sans rien regler, l'option est active", lua("RL.BlizzTrackerIsOn()") == True)
ok("   ObjectiveTrackerFrame est cache tant que le suivi de RouteLite est ouvert",
   lua("Gone()"))   # 0.39: hidden out of combat
run("RL.TrackerToggle()")
ok("   0.37.6: fermer le suivi de RouteLite ne le fait pas revenir (seule l'option du Menu decide)", lua("Gone()"))
run("RL.TrackerToggle()")
ok("   et il reste cache quand tu le rouvres", lua("Gone()"))
run("SlashCmdList.ROUTELITE('blizz off')")
ok("/rlite blizz off rend le suivi du jeu pour de bon", lua("RL.BlizzTrackerIsOn()") == False and not lua("Gone()"))
ok("   ce choix est ecrit, il ne repartira pas au prochain lancement", lua("RouteLiteDB.hideBlizz") == False)
run("SlashCmdList.ROUTELITE('blizz on')")
ok("/rlite blizz on le remasque", lua("RL.BlizzTrackerIsOn()") == True and lua("Gone()"))

import sys
sys.exit(summary())
