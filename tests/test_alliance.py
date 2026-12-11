from harness import *
import sys
run("LEVEL = 1")
run("function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Gnome', 'Gnome', 7 end")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== UN GNOME DEMARRE SUR LA ROUTE ALLIANCE, SANS RIEN REGLER ===")
ok("la route choisie est Dun Morogh", lua("RouteLiteDB.route") == "ALLIANCE_DUNMOROGH", lua("RouteLiteDB.route"))
ok("   son nom s'affiche en clair", lua("RL.routes.ALLIANCE_DUNMOROGH.name") == "Alliance: Dun Morogh (Dwarf, Gnome)")
txt = clean(lua("RL.GuideText()"))
ok("   la premiere etape vient de TES donnees : Sten Stoutarm, 'Dwarven Outfitters'",
   "Sten Stoutarm" in txt and "Dwarven Outfitters" in txt, repr(txt[:80]))
steps = lua("#RL.routes.ALLIANCE_DUNMOROGH.steps")
ok("   la route va jusqu'au choix de zone puis le niveau 60", steps == 7, "%s etapes" % steps)
run("function UnitRace() return 'Dwarf', 'Dwarf', 3 end; RouteLiteDB.route = nil; RouteLiteDB.step = 1")
fire("PLAYER_LOGIN")
ok("un nain prend la meme route", lua("RouteLiteDB.route") == "ALLIANCE_DUNMOROGH")

print()
print("=== UNE RACE SANS ROUTE N'EN RECOIT PAS UNE INVENTEE ===")
run("function UnitRace() return 'Draenei', 'Draenei', 11 end; PRINTED = {}; RouteLiteDB.route = nil")
fire("PLAYER_LOGIN")
ok("une race que je n'ai pas encore couverte est traitee honnetement",
   lua("RouteLiteDB.route") is None and "No starting route for this race yet" in clean(" ".join(str(m) for m in lua("PRINTED").values())),
   clean(" ".join(str(m) for m in lua("PRINTED").values()))[:90])

print()
print("=== RIEN NE BOUGE POUR LA HORDE ===")
run("function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end; RouteLiteDB.route = nil")
fire("PLAYER_LOGIN")
ok("un orc garde sa route Durotar", lua("RouteLiteDB.route") == "HORDE_DUROTAR")
run("function UnitRace() return 'Skyborne', 'Skyborne', 95 end; RouteLiteDB.route = nil")
fire("PLAYER_LOGIN")
ok("un Skyborne garde Zephras Isle", lua("RouteLiteDB.route") == "HORDE_SKYBORNE")

print()
print("=== LES BOUTONS : BLEUS EN ALLIANCE, LES BORDURES RESTENT DOREES ===")
gold_border = [round(v, 2) for v in lua("(function() local c = RouteLiteFrame._rlLine[1]._col; return {c[1], c[2], c[3]} end)()").values()]
run("function UnitFactionGroup() return 'Alliance' end; RL.ThemeCommand('auto')")
all_border = [round(v, 2) for v in lua("(function() local c = RouteLiteFrame._rlLine[1]._col; return {c[1], c[2], c[3]} end)()").values()]
ok("la bordure des fenetres ne change pas de camp, elle reste doree", all_border == gold_border, "%s" % all_border)
run("BTN = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteFrame and f._text == 'Spells' then BTN = f end end")
ok("0.31.1 : le bouton garde le dessin du jeu (ses trois pieces), rien n'est peint par-dessus", lua("BTN._rlSkin == nil and BTN.Left ~= nil") == True)
tint = lua("(function() local c = BTN.Middle._vcol; return c[1] .. ',' .. c[2] .. ',' .. c[3] end)()")
ok("   ses trois pieces sont passees en gris puis teintees en bleu", lua("BTN.Left._desat and BTN.Middle._desat and BTN.Right._desat") == True and float(tint.split(",")[2]) > float(tint.split(",")[0]) * 2, str(tint))
ok("   le texte reste dore, comme sur les boutons rouges", lua("BTN:GetFontString()._col == nil") == True)
run("ROW = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f.text and not f.Left then ROW = f end end")
ok("   les lignes du suivi ne sont pas touchees (plus de bleu partout)", lua("ROW ~= nil and ROW._rlTint == nil and ROW._rlSkin == nil") == True)
ok("   ni la petite x des fenetres", lua("RouteLiteFrame.closeX._rlTint == nil and RouteLiteFrame.closeX._rlSkin == nil") == True)
run("RL.ThemeCommand('gold')")
ok("en theme gold, le rouge du jeu revient", lua("BTN.Middle._desat") == False and lua("BTN.Middle._vcol[1]") == 1)

print()
print("=== LES TROIS ROUTES ALLIANCE, UNE PAR RACE ===")
for race, key, first in [("NightElf", "ALLIANCE_TELDRASSIL", "Conservator Ilthalaine"),
                         ("Human", "ALLIANCE_ELWYNN", "Deputy Willem"),
                         ("Gnome", "ALLIANCE_DUNMOROGH", "Sten Stoutarm")]:
    run("function UnitFactionGroup() return 'Alliance' end; function UnitRace() return '%s', '%s', 4 end; RouteLiteDB.route = nil; RouteLiteDB.step = 1" % (race, race))
    fire("PLAYER_LOGIN")
    got = lua("RouteLiteDB.route")
    step1 = clean(lua("RL.routes[RouteLiteDB.route].steps[1].txt"))
    ok("%s demarre sur %s" % (race, key), got == key, got)
    ok("   sa premiere etape nomme %s" % first, first in step1, step1[:70])
    n = lua("#RL.routes['%s'].steps" % key)
    ok("   elle va du debut au choix de zone", n == 7, "%s etapes" % n)

print()
print("=== CHAQUE ROUTE FINIT SUR LE CHOIX LIBRE DE LA ZONE ===")
for key in ["ALLIANCE_TELDRASSIL", "ALLIANCE_ELWYNN", "ALLIANCE_DUNMOROGH"]:
    ok("%s : l'avant-derniere etape est le choix de zone" % key,
       lua("RL.routes['%s'].steps[6].pick" % key) == True)

sys.exit(summary())
