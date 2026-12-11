from harness import *
import sys
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
QD = { [900] = true }
LibQuestieDB = {
  Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end },
  Npc = { GetAllIds = function() return {} end },
}
""")
run("RL.questieReady = true; RL.OnQuestieReady(); RL.AvailSetShown(true); RL.AvailRefresh()")

print("=== LE NOM DE LA FENETRE DIT CE QU'ELLE CONTIENT ===")
t = clean(lua("RouteLiteAvailFrame.title._text"))
ok("l'onglet 'ici' : le titre commence par 'Quests here'", t.startswith("Quests here"), repr(t))
run("RL.AvailCommand('all'); RL.AvailRefresh()")
t2 = clean(lua("RouteLiteAvailFrame.title._text"))
ok("l'onglet 'tout' : le titre devient 'All quests in this zone'", t2.startswith("All quests in this zone"), repr(t2))
run("RL.AvailCommand('now'); RL.AvailRefresh()")
ok("plus de jargon 'Available Now' nulle part dans le titre", "Available Now" not in clean(lua("RouteLiteAvailFrame.title._text")))

print()
print("=== LES BOUTONS PARLENT FRANC ===")
labels = {}
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f._text then LBL = (LBL or '') .. f._text .. '|' end end")
lbl = lua("LBL") or ""
for want, why in [("Here", "l'onglet des quetes d'ici"), ("All", "l'onglet de toute la zone"),
                  ("Area: close by", "la portee de recherche"), ("Soon: hidden", "les quetes a venir")]:
    ok("%s : bouton '%s'" % (why, want), want in lbl, lbl)
ok("les deux onglets ne portent plus le meme mot que le bouton de portee", lbl.count("Whole zone") <= 1, lbl)

print()
print("=== PLUS DE GRAND VIDE SOUS LA DERNIERE QUETE ===")
h_empty = lua("RouteLiteAvailFrame._h")
ok("liste vide : la fenetre est courte", h_empty <= 70, "hauteur %s" % h_empty)
ok("   elle reste collee au bloc apres s'etre redimensionnee",
   lua("RouteLiteAvailFrame._pt[1]") == "TOPLEFT" and lua("RouteLiteAvailFrame._pt[2] == RouteLiteTracker or RouteLiteAvailFrame._pt[2] == RouteLiteFrame") == True)
ok("   et garde la largeur du bloc", lua("RouteLiteAvailFrame._w") == lua("RL.BLOCK_W"))

print()
print("=== AUCUN TEXTE COUPE DANS LES FENETRES ===")
import subprocess
r = subprocess.run([sys.executable, os.path.join(HERE, "audit.py")], capture_output=True, text=True, cwd=HERE)
ok("l'audit de largeur ne trouve aucun texte qui deborde", r.returncode == 0, (r.stdout.strip().splitlines() or [""])[-1])
r2 = subprocess.run([sys.executable, os.path.join(HERE, "audit2.py")], capture_output=True, text=True, cwd=HERE)
ok("   y compris dans les autres etats (guide replie, onglets, categories)", r2.returncode == 0, (r2.stdout.strip().splitlines() or [""])[-1])

sys.exit(summary())
