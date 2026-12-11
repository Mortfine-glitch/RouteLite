"""0.37.7: What to train reads your spellbook (the highest rank you own covers the lower ones) and lists pet spells in
their own Pets section: Beast Training for hunters, one Grimoire part per demon for warlocks."""
from harness import *
loader(open(os.path.join(ADDON, "Data", "Spells.lua")).read(), "Data/Spells.lua", RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
function SetClass(name, token, raceName, raceId, side)
  UnitClass = function() return name, token, 1 end
  UnitRace = function() return raceName, raceName, raceId end
  UnitFactionGroup = function() return side end
end
function Has(list, id) for _, s in ipairs(list or {}) do if s.id == id then return true end end return false end
RAPTOR = { [14260] = 2, [14261] = 3, [14262] = 4, [14263] = 5, [14264] = 6, [14265] = 7, [14266] = 8 }
GetSpellInfo = function(id) if RAPTOR[id] then return 'Raptor Strike' end return 'Spell ' .. id end
GetSpellSubtext = nil
-- the spellbook, old style: one tab holding Raptor Strike rank 7
BOOK = { { 'Raptor Strike', 'Rank 7', 14265 } }
GetNumSpellTabs = function() return 1 end
GetSpellTabInfo = function() return 'General', nil, 0, #BOOK end
GetSpellBookItemInfo = function(i) return 'SPELL', BOOK[i] and BOOK[i][3] end
GetSpellBookItemName = function(i) return BOOK[i] and BOOK[i][1], BOOK[i] and BOOK[i][2] end
IsSpellKnown = function() return false end
""")
run("SetClass('Hunter', 'HUNTER', 'Orc', 2, 'Horde'); LEVEL = 49; RL.TrainBookReset(); TL = RL.TrainList()")
print("=== THE SPELLBOOK ===")
ok("Raptor Strike rank 7 in the book: ranks 2 to 6 count as known",
   not any(lua("Has(TL.now, %d) or Has(TL.needs, %d)" % (i, i)) for i in (14260, 14261, 14262, 14263, 14264)))
ok("   rank 7 itself too", not lua("Has(TL.now, 14265) or Has(TL.needs, 14265)"))
ok("   rank 8 (level 56) is still to come", lua("Has(TL.later, 14266)"))
run("for _, s in ipairs(TL.later) do if s.id == 14266 then R8 = s end end")
run("GetSpellSubtext = function(id) return RAPTOR[id] and ('Rank ' .. RAPTOR[id]) or nil end; TL = RL.TrainList(); for _, s in ipairs(TL.later) do if s.id == 14266 then R8 = s end end")
ok("the rank shown is the game's own (Rank 8)", lua("R8.sub") == "Rank 8", lua("R8.sub"))
run("BOOK = { { 'Raptor Strike', 'Rank 7', nil } }; RL.TrainBookReset(); TL = RL.TrainList()")
ok("a book that gives only name and rank works too", not lua("Has(TL.now, 14264)") and lua("Has(TL.later, 14266)"))
run("GetSpellSubtext = nil")
run("BOOK = {}; RL.TrainBookReset(); TL = RL.TrainList()")
ok("with an empty book, Raptor Strike rank 2 is to train", lua("Has(TL.now, 14260)"))
run("BOOK = { { 'Raptor Strike', 'Rank 7', 14265 } }")
fire("SPELLS_CHANGED")
run("TL = RL.TrainList()")
ok("the book is read again when your spells change", not lua("Has(TL.now, 14260)"))
run("""C_SpellBook = C_SpellBook or {}
C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end
C_SpellBook.GetSpellBookItemInfo = function() return { spellID = 14264, name = 'Raptor Strike', subName = 'Rank 6' } end
GetNumSpellTabs = nil; RL.TrainBookReset(); TL = RL.TrainList()""")
ok("the new client's spellbook is read too (rank 6 there: rank 5 known, rank 7 to train)",
   not lua("Has(TL.now, 14263)") and lua("Has(TL.now, 14265)"))
run("C_SpellBook.GetNumSpellBookSkillLines = nil; C_SpellBook.GetSpellBookSkillLineInfo = nil; C_SpellBook.GetSpellBookItemInfo = nil")

print()
print("=== PETS ===")
run("BOOK = {}; GetNumSpellTabs = function() return 1 end; RL.TrainBookReset(); LEVEL = 20; TL = RL.TrainList()")
ok("a hunter's Beast Training abilities are in the Pets section, not in Train now",
   lua("TL.pets.groups[1].title") == "Beast Training" and not lua("Has(TL.now, 4187)"))
ok("   with some to learn at level 20", lua("#TL.pets.groups[1].now") > 0)
run("RouteLiteDB.petLearned = nil; TL = RL.TrainList(); N0 = #TL.pets.groups[1].now; FIRST = TL.pets.groups[1].now[1].id")
run("RouteLiteDB.petLearned = { [FIRST] = true }; TL = RL.TrainList()")
ok("an ability your pet trainer listed counts as known", lua("#TL.pets.groups[1].now") == lua("N0") - 1 and lua("TL.pets.groups[1].known") == 1)
fire("CHAT_MSG_SYSTEM", "You have learned a new ability: |cff71d5ff|Hspell:24545|h[Bite]|h|r.")
ok("a learned-ability chat line records it too", lua("RouteLiteDB.petLearned[24545]") == True)
run("SetClass('Warlock', 'WARLOCK', 'Orc', 2, 'Horde'); LEVEL = 24; RouteLiteDB.petLearned = {}; TL = RL.TrainList()")
titles = [lua("TL.pets.groups[%d].title" % i) for i in range(1, lua("#TL.pets.groups") + 1)]
ok("a warlock gets one Grimoire part per demon, Imp first", titles[:3] == ["Grimoire: Imp", "Grimoire: Voidwalker", "Grimoire: Succubus / Incubus"], titles)
ok("   the Succubus and Incubus book is listed once", sum(1 for t in titles if "Incubus" in t) == 1)
run("TL = RL.TrainList(); for _, g in ipairs(TL.pets.groups) do if g.title == 'Grimoire: Imp' then IMP = g end end")
ok("   level 24: Imp grimoires to buy now", lua("#IMP.now") >= 3)
run("SetClass('Mage', 'MAGE', 'Troll', 8, 'Horde'); TL = RL.TrainList()")
ok("a mage has no Pets section", lua("#TL.pets.groups") == 0)

print()
print("=== THE WINDOW ===")
run("SetClass('Warlock', 'WARLOCK', 'Orc', 2, 'Horde'); LEVEL = 24; RL.TrainToggle()")
seen = []
for start in range(0, 300, 14):
    run("RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, 1000); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -%d)" % start)
    for b in lua("{RouteLiteTrain:GetChildren()}").values():
        if b.text and b.IsShown(b) and b.text._text:
            seen.append(clean(b.text._text))
ok("the window shows a Pets section", any(t.startswith("Pets") for t in seen))
ok("   with its Grimoire parts", any(t.strip().startswith("Grimoire: Imp") for t in seen))
print()
print("=== MAGE TELEPORTS AND PORTALS ===")
run("SetClass('Mage', 'MAGE', 'Troll', 8, 'Horde'); LEVEL = 40; BOOK = { { 'Teleport: Orgrimmar', '', 3567 } }; RL.TrainBookReset(); "
    "GetSpellInfo = function(id) return ({ [3567] = 'Teleport: Orgrimmar', [3563] = 'Teleport: Undercity', [3566] = 'Teleport: Thunder Bluff', "
    "[11417] = 'Portal: Orgrimmar', [11418] = 'Portal: Undercity', [11420] = 'Portal: Thunder Bluff' })[id] or ('Spell ' .. id) end; TL = RL.TrainList()")
ok("a Horde mage has three teleports and three portals in their own section",
   lua("#TL.travel.teleports") == 3 and lua("#TL.travel.portals") == 3)
ok("   none of them in Train now", not any(lua("Has(TL.now, %d)" % i) for i in (3567, 3563, 11417, 11418)))
ok("   the known one is marked known", any(lua("TL.travel.teleports[%d].id" % i) == 3567 and lua("TL.travel.teleports[%d].known" % i) for i in (1, 2, 3)))
ok("   4 to learn now at level 40 (the Thunder Bluff portal comes at 50)", lua("TL.travel.now") == 4, lua("TL.travel.now"))
run("RL.TrainRefresh()")
seen = []
for start in range(0, 300, 14):
    run("RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, 1000); RouteLiteTrain._s.OnMouseWheel(RouteLiteTrain, -%d)" % start)
    for b in lua("{RouteLiteTrain:GetChildren()}").values():
        if b.text and b.IsShown(b) and b.text._text:
            seen.append(clean(b.text._text))
ok("the window shows Teleports and portals", any(t.startswith("Teleports and portals") for t in seen) and any(t.strip() == "Portals" for t in seen))
summary()
