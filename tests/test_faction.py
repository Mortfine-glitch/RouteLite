from harness import *
import sys

print("=== UN SEUL ADDON, LE BON HABILLAGE SELON LE PERSONNAGE ===")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("BTN = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteFrame and f._text == 'Spells' then BTN = f end end")
ok("personnage Horde : theme gold, boutons laisses comme le jeu les dessine",
   lua("RL.Theme()") == "gold" and lua("not BTN.Middle._desat") == True, lua("RL.Theme()"))
border_h = [round(v, 2) for v in lua("(function() local c = RouteLiteFrame._rlLine[1]._col; return {c[1], c[2], c[3]} end)()").values()]

run("RouteLiteDB.buttonLook = 'classic'")  # 0.54: the blue tint belongs to the classic (game art) buttons
run("function UnitFactionGroup() return 'Alliance' end; RL.ThemeSet(RL.Theme()); RL.ThemeCommand('auto')")
ok("personnage Alliance : le theme passe a 'alliance' tout seul, sans rien regler", lua("RL.Theme()") == "alliance", lua("RL.Theme()"))
border_a = [round(v, 2) for v in lua("(function() local c = RouteLiteFrame._rlLine[1]._col; return {c[1], c[2], c[3]} end)()").values()]
ok("   la bordure des fenetres reste doree, comme demande", border_a == border_h, "%s -> %s" % (border_h, border_a))
line = lua("(function() local c = BTN.Middle._vcol; return c and (c[1] .. ',' .. c[2] .. ',' .. c[3]) end)()")
ok("   les boutons du jeu sont teintes en bleu", line is not None and float(line.split(",")[2]) == 1.0 and float(line.split(",")[0]) < 0.6 and lua("BTN.Middle._desat") == True, str(line))

print()
print("=== TU PEUX TOUJOURS CHOISIR TOI-MEME ===")
run("RL.ThemeCommand('gold')")
ok("/rlite theme gold force l'ancien look meme en Alliance", lua("RL.Theme()") == "gold" and lua("RouteLiteDB.theme") == "gold")
ok("   et les boutons redeviennent ceux du jeu", lua("BTN.Middle._desat") == False and lua("BTN.Middle._vcol[3]") == 1 and lua("BTN.Middle._vcol[1]") == 1)
run("RL.ThemeCommand('auto')")
ok("/rlite theme auto rend la main au camp du personnage", lua("RouteLiteDB.theme") is None and lua("RL.Theme()") == "alliance")
run("PRINTED = {}; RL.ThemeCommand('licorne')")
ok("un nom inconnu explique les choix possibles (0.30 : tous les skins)", "auto, gold, alliance, blue, minimal, undead, moonwood, magma" in clean(" ".join(str(m) for m in lua("PRINTED").values())))

print()
print("=== RIEN NE CHANGE POUR TES PERSONNAGES HORDE ===")
run("function UnitFactionGroup() return 'Horde' end; RL.ThemeCommand('auto')")
ok("de retour en Horde, le gold revient", lua("RL.Theme()") == "gold")
ok("   et les reglages sont par personnage, donc les deux cohabitent", lua("RouteLiteDB.theme") is None)

sys.exit(summary())
