from harness import *
import sys
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Night Elf', 'NightElf', 4 end; MAPNOW = 1438")
# une petite base factice : deux quetes de depart Alliance
run("""
RL.AREA_TO_MAP = RL.AREA_TO_MAP or {}
RL.AREA_TO_MAP[141] = 1438
local Q = {
  [10] = { name = "Precious Waters", req = 1, lvl = 2, npc = 2079, pre = nil, nxt = 11 },
  [11] = { name = "The Balance of Nature", req = 2, lvl = 3, npc = 2079, pre = 10, nxt = 0 },
}
LibQuestieDB = {
  Quest = {
    GetAllIds = function() return { 10, 11 } end,
    Exists = function(id) return Q[id] ~= nil end,
    name = function(id) return Q[id] and Q[id].name end,
    requiredLevel = function(id) return Q[id] and Q[id].req end,
    questLevel = function(id) return Q[id] and Q[id].lvl end,
    requiredRaces = function() return 0 end, requiredClasses = function() return 0 end,
    requiredMaxLevel = function() return 0 end,
    preQuestSingle = function(id) return Q[id] and Q[id].pre and { Q[id].pre } or nil end,
    preQuestGroup = function() return nil end, exclusiveTo = function() return nil end,
    nextQuestInChain = function(id) return Q[id] and Q[id].nxt or 0 end,
    zoneOrSort = function() return 141 end,
    startedBy = function(id) return { { Q[id] and Q[id].npc } } end,
    finishedBy = function(id) return { { Q[id] and Q[id].npc } } end,
    objectives = function() return {} end,
  },
  Npc = {
    GetAllIds = function() return { 2079 } end, name = function() return "Conservator Ilthalaine" end,
    spawns = function() return { [141] = { { 45.6, 69.2 } } } end,
    npcFlags = function() return 0 end, subName = function() return "" end, friendlyToFaction = function() return "A" end,
  },
  Item = { GetAllIds = function() return {} end },
}
RL.questieReady = true
RL.OnQuestieReady()
RL.AvailRebuild()
""")

print("=== /rlite scout : de quoi ecrire une route Alliance ===")
run("PRINTED = {}; SlashCmdList.ROUTELITE('scout')")
msg = clean(" ".join(str(m) for m in lua("PRINTED").values()))
ok("la commande existe et dit ce qu'elle a ecrit", "Scouted" in msg and "saved variables" in msg, msg[:90])
n = lua("(function() local t = RouteLiteDB.scout and RouteLiteDB.scout['Thunder Bluff']; return t and #t end)()")
ok("tout est depose dans les saved variables, pret a m'etre envoye", n is not None and n >= 3, "%s lignes" % n)
head = lua("RouteLiteDB.scout['Thunder Bluff'][1]")
ok("   l'entete dit qui tu es : race, classe, niveau, camp, fichier de race",
   "Night Elf" in head and "Alliance" in head and "NightElf" in head, head)
line = lua("RouteLiteDB.scout['Thunder Bluff'][2]")
for want, why in [("Precious Waters", "le nom de la quete"), ("Conservator Ilthalaine", "le donneur"),
                  ("45.6", "ses coordonnees"), ("turn in", "a qui la rendre"), ("next 11", "la suite de la chaine")]:
    ok("   %s" % why, want in line, line)
line2 = lua("RouteLiteDB.scout['Thunder Bluff'][3]")
ok("   et le prerequis de la quete suivante", "pre 10" in line2, line2)

print()
print("=== LES AUTRES FORMES DE LA COMMANDE ===")
run("PRINTED = {}; SlashCmdList.ROUTELITE('scout zones')")
ok("'scout zones' ecrit les zones et les vols connus", lua("RouteLiteDB.scout['zones'] ~= nil") == True)
ok("   et signale qu'aucun vol n'est encore enregistre",
   "none recorded yet" in " ".join(str(v) for v in lua("RouteLiteDB.scout['zones']").values()))
run("PRINTED = {}; SlashCmdList.ROUTELITE('scout here')")
ok("'scout here' ajoute les PNJ utiles autour de toi", lua("RouteLiteDB.scout['Thunder Bluff - places'] ~= nil") == True or "Looking for" in clean(" ".join(str(m) for m in lua("PRINTED").values())))
run("SlashCmdList.ROUTELITE('scout clear')")
ok("'scout clear' efface tout", lua("RouteLiteDB.scout") is None)
run("PRINTED = {}; SlashCmdList.ROUTELITE('scout nimportequoi')")
ok("un mot inconnu rappelle les formes possibles", "scout [here|zones|clear]" in clean(" ".join(str(m) for m in lua("PRINTED").values())))

print()
print("=== LE REPERAGE NE CHANGE RIEN AU JEU ===")
ok("c'est une commande a part : rien n'est modifie dans les fenetres", lua("RouteLiteFrame:IsShown()") == True)

sys.exit(summary())
