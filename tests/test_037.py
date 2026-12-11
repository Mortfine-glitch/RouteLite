"""0.37: built-in trainer lists for every class (from What's Training?, MIT) and the weapon master section."""
from harness import *

# the built-in spell list is small: load it here (the harness leaves Data/ out unless RL_OWN_DATA=1)
loader(open(os.path.join(ADDON, "Data", "Spells.lua")).read(), "Data/Spells.lua", RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

run("""
KNOWN = {}
IsSpellKnown = function(id) return KNOWN[id] == true end
NAMES = { [1243] = 'Power Word: Fortitude', [1244] = 'Power Word: Fortitude', [2052] = 'Lesser Heal', [1180] = 'Daggers' }
GetSpellInfo = function(id) return NAMES[id] end
function SetClass(name, token, raceName, raceId, side)
  UnitClass = function() return name, token, 1 end
  UnitRace = function() return raceName, raceName, raceId end
  UnitFactionGroup = function() return side end
end
function Has(list, id) for _, s in ipairs(list) do if s.id == id then return true end end return false end
""")

print("=== THE DATA ===")
for c in ["DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR"]:
    ok("built-in list for " + c, (lua("#RL.DATA.SPELLS.%s" % c) or 0) > 80, lua("#RL.DATA.SPELLS.%s" % c))
src = open(os.path.join(ADDON, "Data", "Spells.lua")).read()
ok("Spells.lua is plain ASCII", all(ord(ch) < 128 for ch in src))
ok("the credits name What's Training? and its licence is copied",
   "What's Training?" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read()
   and os.path.isfile(os.path.join(ADDON, "Data", "WhatsTraining-LICENSE.txt")))

print()
print("=== AN ORC PRIEST, NO TRAINER VISITED ===")
run("SetClass('Priest', 'PRIEST', 'Orc', 2, 'Horde'); LEVEL = 1; RouteLiteDB.train = nil")
run("TL = RL.TrainList()")
ok("a list at level 1 without visiting a trainer", lua("TL ~= nil and TL.builtin == true"))
ok("   Power Word: Fortitude to train now, 10 copper", lua("Has(TL.now, 1243)") and lua("TL.nowCost") == 10)
run("LEVEL = 18; TL = RL.TrainList()")
ok("a Human-only spell is left out for an Orc", not lua("Has(TL.now, 1277371) or Has(TL.soon, 1277371)"))
ok("an Undead-only spell too", not lua("Has(TL.now, 19261) or Has(TL.soon, 19261) or Has(TL.later, 19261)"))
ok("a talent's next rank is left out when the talent is not known", not lua("Has(TL.later, 15430)"))
run("KNOWN[15237] = true; TL = RL.TrainList()")
ok("   and comes in once you have the talent", lua("Has(TL.later, 15430) or Has(TL.soon, 15430) or Has(TL.now, 15430)"))
run("KNOWN[15237] = nil")
ok("Lesser Heal rank 2 waits for rank 1", lua("Has(TL.needs, 2052)"))
run("KNOWN[2050] = true; TL = RL.TrainList()")
ok("   and is to train once rank 1 is known", lua("Has(TL.now, 2052)"))
run("KNOWN[1243] = true; TL = RL.TrainList()")
ok("a known spell is counted as known, not listed", not lua("Has(TL.now, 1243)") and lua("TL.known") >= 1)
ok("ranks without the game's rank text are numbered", any(
    (lua("TL.now[%d].name" % i) == "Power Word: Fortitude" and lua("TL.now[%d].sub" % i) == "Rank 2")
    for i in range(1, lua("#TL.now") + 1)))
run("RouteLiteDB.train = { services = { s2052 = { id = 2052, cost = 77, level = 6, name = 'Lesser Heal' } } }; TL = RL.TrainList()")
ok("a visited trainer's own price replaces the built-in one",
   any(lua("TL.now[%d].id" % i) == 2052 and lua("TL.now[%d].cost" % i) == 77 for i in range(1, lua("#TL.now") + 1)))
run("RouteLiteDB.train = nil")

print()
print("=== SIDES AND RANK GROUPS ===")
run("SetClass('Mage', 'MAGE', 'Troll', 8, 'Horde'); LEVEL = 60; TL = RL.TrainList()")
ok("a Horde mage gets Orgrimmar's teleport, not Stormwind's", lua("Has(TL.travel.teleports, 3567)") and not lua("Has(TL.travel.teleports, 3561)"))
run("SetClass('Warrior', 'WARRIOR', 'Orc', 2, 'Horde'); LEVEL = 12; KNOWN = { [5242] = true }; TL = RL.TrainList()")
ok("a warrior with Battle Shout rank 2 knows rank 1", lua("RL.TrainKnown(6673)") == True and not lua("Has(TL.now, 6673)"))

print()
print("=== WEAPON MASTER ===")
run("SetClass('Priest', 'PRIEST', 'Orc', 2, 'Horde'); LEVEL = 10; KNOWN = { [198] = true }; TL = RL.TrainList()")
ok("a priest can learn staves and daggers", lua("Has(TL.weapons, 227) and Has(TL.weapons, 1180)"))
ok("   one-handed maces already known", lua("Has(TL.weaponsKnown, 198)") and not lua("Has(TL.weapons, 198)"))
ok("   no swords for a priest", not lua("Has(TL.weapons, 201) or Has(TL.weaponsSoon, 201)"))
run("for _, w in ipairs(TL.weapons) do if w.id == 1180 then DAG = w end end")
ok("daggers: Sayoc in Orgrimmar or Archibald in Undercity",
   sorted(lua("DAG.masters[%d][1]" % i) for i in (1, 2)) == ["Archibald", "Sayoc"] and lua("#DAG.masters") == 2)
ok("   10 silver", lua("DAG.cost") == 1000)
run("SetClass('Rogue', 'ROGUE', 'Undead', 5, 'Horde'); TL = RL.TrainList()")
ok("Forever: a rogue can learn one-handed axes", lua("Has(TL.weapons, 196)"))
run("SetClass('Warrior', 'WARRIOR', 'Human', 1, 'Alliance'); LEVEL = 10; KNOWN = {}; TL = RL.TrainList()")
run("for _, w in ipairs(TL.weaponsSoon) do if w.id == 200 then POLE = w end end")
ok("polearms come at level 20 for 1 gold", lua("POLE ~= nil and POLE.level == 20 and POLE.cost == 10000"))
ok("   from Woo Ping, at his place on Forever's Stormwind map", lua("POLE.masters[1][1]") == "Woo Ping" and lua("POLE.masters[1][4]") == 63.9)

print()
print("=== THE WINDOW ===")
run("SetClass('Priest', 'PRIEST', 'Orc', 2, 'Horde'); LEVEL = 10; KNOWN = { [198] = true }")
run("GOTO = nil; RL.GoToPoint = function(map, x, y, label) GOTO = { map, x, y, label }; return 'waypoint' end")
run("RL.TrainToggle()")
# read every line by scrolling through the window
seen = []
for start in range(0, 200, 14):
    run("RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, 1000); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -%d)" % start)
    for i, b in enumerate(lua("{RouteLiteTrain:GetChildren()}").values()):
        if b.text and b.IsShown(b) and b.text._text:
            seen.append((clean(b.text._text), start))
labels = [t for t, _ in seen]
ok("the window has a Weapon master section", any(t.startswith("Weapon master") for t in labels), labels[:6])
ok("   with daggers and where to learn them", any("Daggers" in t and "Sayoc, Orgrimmar +1" in t for t in labels))
ok("   and what you already know", any(t.startswith("You know:") for t in labels))
ok("no 'Nothing recorded yet' when the list is built in", not any("Nothing recorded yet" in t for t in labels))
for t, start in seen:
    if "Daggers" in t:
        run("RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, 1000); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -%d)" % start)
        for b in lua("{RouteLiteTrain:GetChildren()}").values():
            if b.text and b.IsShown(b) and "Daggers" in clean(b.text._text or ""):
                b._s.OnClick(b)
        break
ok("clicking daggers sets a way to Orgrimmar's master", lua("GOTO ~= nil and GOTO[1] == 1454 and GOTO[2] == 81.7"), lua("GOTO and GOTO[4]"))
ok("the Data file loads before Training.lua (toc order)",
   open(os.path.join(ADDON, "RouteLite.toc")).read().index("Data\\Spells.lua") < open(os.path.join(ADDON, "RouteLite.toc")).read().index("Training.lua"))

run("PRINTED = {}; SlashCmdList.ROUTELITE('train weapons')")
pr = [clean(p) for p in lua("PRINTED").values()]
ok("/rlite train weapons lists every master", any("Daggers" in p and "Sayoc" in p and "Archibald" in p for p in pr), pr[:3])

summary()
