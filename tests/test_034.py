"""0.34 : les donnees de quetes de RouteLite (dossier Data), sans QuestieDB."""
import os, time
os.environ["RL_OWN_DATA"] = "1"
t0 = time.time()
from harness import *
load_s = time.time() - t0

def side(faction, race, raceId, cls="WARRIOR"):
    run("function UnitFactionGroup() return '%s' end; function UnitRace() return '%s', '%s', %d end; "
        "function UnitClass() return '%s', '%s', 1 end; RL.DataSideReset()" % (faction, race, race, raceId, cls.title(), cls))

print("=== 1. CHARGEMENT ===")
print("   (chargement de l'addon avec ses donnees: %.1f s dans le simulateur)" % load_s)
ok("les donnees sont chargees", lua("RL.OwnLib ~= nil") == True)
ok("   aucun QuestieDB dans le jeu", lua("LibQuestieDB == nil") == True)
run("PRINTED = {}")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
ok("a la connexion: pret, avec les donnees integrees (0.52: sans ligne de chat)", lua("RL.questieReady") == True and not any("quest files are missing" in str(p) for p in (lua("PRINTED") or {}).values()))
ok("RL.Lib() lit les donnees de RouteLite", lua("RL.Lib() == RL.OwnLib") == True)
n = lua("#RL.OwnLib.Quest.GetAllIds()")
ok("plus de 6000 quetes", n > 6000, n)
ok("plus de 9000 PNJ", lua("#RL.OwnLib.Npc.GetAllIds()") > 9000)

print()
print("=== 2. CE QU'ON SAIT LIRE ===")
L_ = "RL.OwnLib"
ok("quete 783: A Threat Within", lua(L_ + ".Quest.name(783)") == "A Threat Within")
ok("   donnee par le PNJ 823", lua(L_ + ".Quest.startedBy(783)[1][1]") == 823)
ok("   le PNJ 823 est Deputy Willem, en Elwynn", lua(L_ + ".Npc.name(823)") == "Deputy Willem" and lua(L_ + ".Npc.spawns(823)[12] ~= nil") == True)
ok("   quete pour les humains (bit 1 des races)", lua(L_ + ".Quest.requiredRaces(783) % 2") == 1)
ok("Thork (Croisee) est ami de la Horde", lua(L_ + ".Npc.friendlyToFaction(3429)") == "H")
ok("quete 2: commencee par un objet (Sharptalon's Claw)", lua(L_ + ".Quest.startedBy(2)[3][1]") == 16305 and lua(L_ + ".Item.name(16305)") == "Sharptalon's Claw")
ok("une quete sans objectif renvoie une table vide, pas nil", lua("type(%s.Quest.objectives(783))" % L_) == "table")
ok("quete inconnue: nil", lua(L_ + ".Quest.name(999999)") is None and lua(L_ + ".Quest.startedBy(999999)") is None)
ok("chercher par nom: Thork", lua(L_ + ".Npc.IdsByName('Thork')[1]") == 3429)
ok("   et une quete par son nom", 783 in list(lua(L_ + ".Quest.IdsByName('A Threat Within')").values()))
ok("XP de la quete 2: niveau 30, 2450", lua("RL.OwnLib.Support.Get('QuestXP').db[2][1]") == 30 and lua("RL.OwnLib.Support.Get('QuestXP').db[2][2]") == 2450)
ok("les zones: plus de 1000 zones connues", lua("(function() local n = 0 for _ in pairs(RL.AREA_TO_MAP) do n = n + 1 end return n end)()") > 1000)
ok("   Elwynn (zone 12) -> carte 1429", lua("RL.AREA_TO_MAP[12]") == 1429)
ok("les donjons de la base: les Mortemines", lua("RL.OwnLib.Support.Get('ZoneDB').private.dungeons[1581][1]") == "The Deadmines")
ok("masque de race des Skyborne (bits 32 et 33)", lua("RL.OwnLib.Enum.raceMaskById[96]") == 8589934592)

print()
print("=== 3. LES CORRECTIONS PAR CAMP ===")
# find a quest whose value differs by side, and one that depends on the class
diff = lua("""(function()
  for id, fx in pairs(RL.DATA.FIX.H.Quest) do
    for pos, v in pairs(fx) do
      local a = RL.DATA.FIX.A.Quest[id]
      if type(v) == 'number' and not (a and a[pos] ~= nil) and RL.DATA.Q[id] and RL.DATA.Q[id][pos] ~= v then return id .. ':' .. pos end
    end
  end
end)()""")
ok("une correction Horde existe qui change une valeur", diff is not None, diff)
qid, pos = map(int, diff.split(":"))
FIELD = {13: "nextQuestInChain", 4: "requiredLevel", 5: "questLevel", 6: "requiredRaces", 7: "requiredClasses", 12: "zoneOrSort", 14: "requiredMaxLevel"}[pos]
side("Horde", "Orc", 2)
hv = lua("RL.OwnLib.Quest.%s(%d)" % (FIELD, qid))
side("Alliance", "Human", 1)
av = lua("RL.OwnLib.Quest.%s(%d)" % (FIELD, qid))
ok("   quete %d (%s): la Horde lit sa valeur, l'Alliance la valeur de base" % (qid, FIELD), hv != av and av == lua("RL.DATA.Q[%d][%d]" % (qid, pos)), (hv, av))
cl = lua("""(function()
  for id, fx in pairs(RL.DATA.FIX.H.Quest) do for pos, v in pairs(fx) do if type(v) == 'table' and v.__class then return id .. ':' .. pos end end end
end)()""")
ok("une correction qui depend de la classe existe", cl is not None)
qid, pos = map(int, cl.split(":"))
side("Horde", "Orc", 2, "MAGE")
m = lua("RL.OwnLib.Quest.nextQuestInChain(%d)" % qid) if pos == 13 else None
side("Horde", "Orc", 2, "WARRIOR")
w = lua("RL.OwnLib.Quest.nextQuestInChain(%d)" % qid) if pos == 13 else None
ok("   un mage et un guerrier ne lisent pas la meme suite", pos != 13 or (m != w and m is not None and w is not None), (qid, pos, m, w))

print()
print("=== 4. LES QUETES PROPOSEES ===")
def gather(map_id, level):
    run("LEVEL = %d; RL.AvailRebuild()" % level)
    return lua("(function() local t = {} for _, it in ipairs(RL.AvailGather('all', true, %d)) do t[#t + 1] = it.e.id end return t end)()" % map_id)
side("Alliance", "Human", 1)
el = list(gather(1429, 5).values())
ok("humain niveau 5: des quetes en Elwynn", len(el) >= 10, len(el))
ok("   dont A Threat Within", 783 in el)
def givers_ok(ids, letter):
    for q in ids:
        fs = [lua("RL.OwnLib.Npc.friendlyToFaction(%d)" % n) for n in lua("RL.OwnLib.Quest.startedBy(%d)[1]" % q).values()]
        if not any(f and letter in f for f in fs): return q
    return None
du = list(gather(1411, 5).values())
ok("   en Durotar: seulement les donneurs neutres (gobelins), aucun PNJ Horde", len(du) < 8 and givers_ok(du, "A") is None, du[:10])
ba = list(gather(1413, 15).values())
side("Horde", "Orc", 2)
bh = list(gather(1413, 15).values())
ok("les Tarides: bien moins de quetes pour l'Alliance que pour la Horde", len(ba) < len(bh) / 3, (len(ba), len(bh)))
du = list(gather(1411, 5).values())
ok("orc niveau 5: des quetes en Durotar", len(du) >= 10, len(du))
el = list(gather(1429, 5).values())
ok("   en Elwynn: seulement les neutres (foire de Sombrelune), aucun PNJ Alliance", 783 not in el and givers_ok(el, "H") is None)

print()
print("=== 5. GUIDE ET ITINERAIRE ===")
side("Alliance", "Dwarf", 3)
r = lua("(function() local r = RL.Target({ accept = 'Dwarven Outfitters' }) return r and (r.map .. ':' .. (r.npc or '')) end)()")
ok("le guide Alliance trouve Sten Stoutarm (Dwarven Outfitters) a Dun Morogh", r is not None and r.startswith("1426:"), r)
side("Horde", "Orc", 2)
r = lua("(function() local r = RL.Target({ go = 'Thork' }) return r and r.map end)()")
ok("le guide Horde trouve Thork dans les Tarides", r == 1413, r)

print()
print("=== 6. LES AUTRES FENETRES AVEC LES NOUVELLES DONNEES ===")
side("Alliance", "Human", 1)
run("RL.PlacesReset(); RL.PlacesEnsure()")
ok("Lieux: la recherche finit", lua("RL.PlacesReady()") == True)
ok("   des aubergistes Alliance", lua("RL.PlacesCount('inn')") > 10, lua("RL.PlacesCount('inn')"))
ok("   des maitres de vol", lua("RL.PlacesCount('flight')") > 10, lua("RL.PlacesCount('flight')"))
run("MAPNOW = 1429; RL.PlacesToggle(); RL.PlacesSearch('Innkeeper Farley'); RL.PlacesRefresh()")
s_ = lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLitePlaces and f.text and f.text._text and f:IsShown() then t[#t + 1] = f.text._text end end return table.concat(t, '|') end)()")
ok("   on trouve Innkeeper Farley (Goldshire)", "Innkeeper Farley" in s_, s_[:300])
run("RL.TrainerListEnsure(); TL = RL.TrainerListEnsure()")
ok("Entraineurs: la liste des entraineurs guerrier Alliance se remplit", lua("TL ~= nil and #TL > 3") == True, lua("TL and #TL"))
run("LEVEL = 20; RL.DungeonsToggle(); RL.DungeonsBuildJournals()")
dm = lua("(function() for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'The Deadmines' then local s = RL.DungeonQuestSet(d) local n = 0 for _ in pairs(s or {}) do n = n + 1 end return n end end end)()")
ok("Donjons: les quetes des Mortemines sont trouvees", dm is not None and dm >= 3, dm)
run("RL.ChainShapeClear(); RL.ChainShape(783)")
ok("Chaines: la base des suites de quetes se construit", lua("RL.ChainsReady()") == True)
sys.exit(summary())
