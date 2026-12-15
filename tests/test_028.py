"""0.28 : Within retire, fleche doree de la minimap, Tracker trie par progres recent, couleurs du jeu."""
from harness import *
import subprocess

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RouteLiteDB.arrowLook = 'card'")   # 0.57: these checks are for the window look (the floating one is in test_057)
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady(); RL.AvailSetShown(true)")

print("=== 1. QUESTS HERE : WITHIN QUITTE LA FENETRE ===")
labels = lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f._text and f._text ~= '' then t[#t + 1] = f._text end end for _, c in ipairs(RouteLiteAvailFrame._children) do if c._text and c._text ~= '' then t[#t + 1] = c._text end end return table.concat(t, '|') end)()")
ok("plus de 'Within', ni de - / + dans la fenetre", "Within" not in labels and "|-|" not in "|" + labels + "|" and "|+|" not in "|" + labels + "|", labels)
here = lua("(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f._text == 'Here' then return f._pt[1] .. ' ' .. f._pt[2] .. ',' .. f._pt[3] end end end)()")
alls = lua("(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f._text == 'All' then return f._pt[1] .. ' ' .. f._pt[2] .. ',' .. f._pt[3] end end end)()")
ok("Here et All passent dans la barre liberee", here == "TOPRIGHT -52,-24" and alls == "TOPRIGHT -8,-24", "%s / %s" % (here, alls))
ok("   le titre a toute la largeur", lua("RouteLiteAvailFrame.title._w") == lua("RL.BLOCK_W") - 40)
run("RL.AvailCommand('range 20'); RL.AvailRefresh()")
ok("/rlite avail range N marche toujours", lua("RouteLiteDB.availRange") == 20)
run("RL.AvailCommand('range 12')")
ok("   la valeur par defaut reste 12", lua("RouteLiteDB.availRange") == 12)
run("RL.AvailCommand('scope sub'); RL.AvailCommand('all'); RL.AvailCommand('now'); RL.AvailRefresh()")
ok("changer de vue et de portee ne plante plus sur le texte disparu", True)

print()
print("=== 2. LA FLECHE (0.28.2 : la sienne, en haute definition) ===")
run("RL.SetManualWaypoint(1456, 40, 40, 'Spot')")
ok("la fleche prend la texture de RouteLite", lua("RouteLiteArrow.tex._tex") == "Interface\\AddOns\\RouteLite\\Media\\Arrow", lua("RouteLiteArrow.tex._tex"))
tga = os.path.join(ADDON, "Media", "Arrow.tga")
hdr = open(tga, "rb").read(18) if os.path.exists(tga) else b""
ok("   le fichier est un TGA 128 x 128, 32 bits avec transparence",
   len(hdr) == 18 and hdr[2] == 2 and hdr[12] + 256 * hdr[13] == 128 and hdr[14] + 256 * hdr[15] == 128 and hdr[16] == 32 and (hdr[17] & 15) == 8)
ok("   affichee a 40 px : reduite, donc nette, et moins grosse que la 0.28", lua("RouteLiteArrow.tex._w") == 40 and lua("RouteLiteArrow.tex._h") == 40)
pt = lua("(function() local p = RouteLiteArrow.tex._pt; return p[1] .. ' ' .. p[3] .. ' ' .. p[4] .. ',' .. p[5] end)()")
ok("   centree a la place de l'ancienne (centre a 30 du bord)", pt == "CENTER LEFT 30,0", pt)
ok("   la fenetre garde sa largeur", lua("RouteLiteArrow._w") == 240)
run("SlashCmdList.ROUTELITE('arrow size 48')")
ok("/rlite arrow size 48 regle la taille en jeu", lua("RouteLiteArrow.tex._w") == 48)
run("SlashCmdList.ROUTELITE('arrow size reset')")
ok("   reset revient a la taille automatique", lua("RouteLiteArrow.tex._w") == 40 and lua("RouteLiteDB.arrowSize") is None)
run("SlashCmdList.ROUTELITE('arrow texture Interface\\\\Minimap\\\\MinimapArrow')")
ok("la fleche de la minimap reste au choix, a sa taille de 76 px", lua("RouteLiteArrow.tex._w") == 76, lua("RouteLiteArrow.tex._tex"))
run("SlashCmdList.ROUTELITE('arrow texture reset')")
run("""
local tex = RouteLiteArrow.tex
local real = tex.SetTexture
tex.SetTexture = function(self, v) if tostring(v):lower():find('routelite') then return false end real(self, v); return true end
RL.ArrowApplyTexture()
""")
ok("si le client ne lit pas le fichier, la fleche de la minimap prend le relais", lua("RouteLiteArrow.tex._tex") == "Interface\\Minimap\\MinimapArrow" and lua("RouteLiteArrow.tex._w") == 76,
   lua("RouteLiteArrow.tex._tex"))
run("""
local tex = RouteLiteArrow.tex
tex.SetTexture = function(self, v) if not tostring(v):find('ROTATING') then return false end self._tex = v; return true end
RL.ArrowApplyTexture()
""")
ok("   et l'ancienne en dernier recours", lua("RouteLiteArrow.tex._tex") == "Interface\\Minimap\\ROTATING-MINIMAPARROW" and lua("RouteLiteArrow.tex._w") == 44, lua("RouteLiteArrow.tex._tex"))
run("RL.ArrowClearManual()")

print()
print("=== 2b. (0.28.2) SEULES LES ROUTES DE TON CAMP ===")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
labels = lua("(function() local t = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text then t[#t + 1] = f._text end end return table.concat(t, '|') end)()")
ok("un personnage Horde ne voit pas les routes Alliance", "Dun Morogh" not in labels and "Elwynn" not in labels and "Teldrassil" not in labels, labels)
ok("   mais bien les siennes", "Durotar" in labels and "Mulgore" in labels and "Tirisfal" in labels, labels)
run("RouteLiteMenu:Hide()")
ok("et l'inverse pour l'Alliance", lua("(function() local f = UnitFactionGroup; UnitFactionGroup = function() return 'Alliance' end; local a, b = RL.RouteForMySide('ALLIANCE_ELWYNN'), RL.RouteForMySide('HORDE_DUROTAR'); UnitFactionGroup = f; return a and not b end)()") == True)
run("PRINTED = {}; SlashCmdList.ROUTELITE('route')")
listed = " ".join(str(lua("PRINTED[%d]" % i)) for i in range(1, lua("#PRINTED") + 1))
ok("   /rlite route ne liste que les routes du camp", "ALLIANCE_" not in listed and "HORDE_DUROTAR" in listed, listed[:120])

print()
print("=== 3. LE TRACKER TRIE PAR PROGRES RECENT ===")
run("""
TIME = 5000; LEVEL = 35; MAPNOW = 1456
GetZoneText = function() return 'Thunder Bluff' end
LOG = {
  { isHeader = true, title = 'Thunder Bluff' },
  { questID = 1, title = 'Alpha', level = 35 },
  { questID = 2, title = 'Bravo', level = 35 },
  { questID = 3, title = 'Charlie', level = 35 },
}
OBJ = { [1] = { n = 1 }, [2] = { n = 1 }, [3] = { n = 1 } }
DONE = {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return DONE[id] == true end
C_QuestLog.GetQuestObjectives = function(id) local o = OBJ[id]; return { { type = 'monster', text = o.n .. '/10 Boars', numFulfilled = o.n, finished = DONE[id] == true } } end
RL.TrackerShow('tracker')
""")
def order():
    rows = lua("(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text then o[#o + 1] = f.text._text end end return table.concat(o, '\\n') end)()")
    names = [n for n in re.findall(r"\](?:\|r)? (?:\|c[0-9a-f]{8})?(Alpha|Bravo|Charlie)", rows)]
    return ",".join(names)
def lit(name):
    return lua("(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('%s') then return f.glow:IsShown() end end end)()" % name)
ok("au depart, l'ordre du journal", order() == "Alpha,Bravo,Charlie", order())
ok("   rien n'est allume a la connexion", lit("Charlie") == False)
run("TIME = 5010; OBJ[3].n = 2; RL.TrackerRefresh()")
ok("Charlie progresse (1/10 -> 2/10) : il passe en haut", order() == "Charlie,Alpha,Bravo", order())
ok("   et sa ligne s'allume", lit("Charlie") == True)
run("TIME = 5013; RL.TrackerRefresh()")
ok("   la lumiere s'eteint apres quelques secondes", lit("Charlie") == False)
ok("   mais il reste en haut", order() == "Charlie,Alpha,Bravo", order())
run("TIME = 5020; OBJ[2].n = 10; DONE[2] = true; RL.TrackerRefresh()")
ok("Bravo se termine : il passe tout en haut, allume", order() == "Bravo,Charlie,Alpha" and lit("Bravo") == True, order())
run("TIME = 5026; RL.TrackerRefresh()")
ok("   quelques secondes plus tard il descend dans 'pretes a rendre'", order() == "Charlie,Bravo,Alpha", order())
run("RouteLiteTracker.IsMouseOver = function() return true end; TIME = 5030; OBJ[1].n = 4; RL.TrackerRefresh()")
ok("la souris sur la fenetre : rien ne bouge (Alpha a progresse)", order() == "Charlie,Bravo,Alpha", order())
run("RouteLiteTracker.IsMouseOver = function() return false end; RL.TrackerRefresh()")
ok("   la souris partie, Alpha monte en haut", order() == "Alpha,Charlie,Bravo", order())
run("for _, f in ipairs(FRAMES) do if f._text and f._text:find('^Sort: ') then SORTBTN = f end end")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text and f._text:find('^Sort: ') then SORTBTN = f end end")
ok("le Menu dit le tri en cours", lua("SORTBTN._text") == "Sort: recent progress", lua("SORTBTN._text"))
run("SORTBTN._s.OnClick(SORTBTN)")
ok("   un clic repasse a l'ordre du journal", order() == "Alpha,Bravo,Charlie" and lua("SORTBTN._text") == "Sort: quest log", order())
ok("   retenu par personnage", lua("RouteLiteDB.trackerSort") == "log")
run("SORTBTN._s.OnClick(SORTBTN); RouteLiteMenu:Hide()")
ok("   un second clic revient au tri par progres", lua("RouteLiteDB.trackerSort") is None and order() == "Alpha,Charlie,Bravo", order())
run("RL.TrackerShow('zone')")
ok("l'onglet Zone suit le meme tri", order() == "Alpha,Charlie,Bravo", order())
run("RL.TrackerShow('tracker')")

print()
print("=== 3b. (0.28.1) LE TRACKER GRANDIT AVEC SES LIGNES ===")
run("LOG = {}; RL.TrackerShow('tracker')")
h_empty = lua("RouteLiteTracker._h")
ok("journal vide : le Tracker est petit", h_empty <= 50 + 4 * 15, "hauteur %s" % h_empty)
run("LOG = { { isHeader = true, title = 'Thunder Bluff' }, { questID = 1, title = 'Alpha', level = 35 }, { questID = 2, title = 'Bravo', level = 35 } }; RL.TrackerRefresh()")
h_two = lua("RouteLiteTracker._h")
ok("   il grandit quand des quetes arrivent", h_two > h_empty, "%s -> %s" % (h_empty, h_two))
shown = lua("(function() local n = 0 for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f.text and f:IsShown() then n = n + 1 end end return n end)()")
ok("   juste assez pour toutes ses lignes", h_two == 50 + shown * 15, "%s lignes, hauteur %s" % (shown, h_two))
run("LOG = { { isHeader = true, title = 'Thunder Bluff' } }; for i = 1, 12 do LOG[#LOG + 1] = { questID = 100 + i, title = 'Quest ' .. i, level = 35 }; OBJ[100 + i] = { n = 1 } end; RL.TrackerRefresh()")
ok("   plein, il s'arrete a sa taille d'avant et defile", lua("RouteLiteTracker._h") == 50 + 14 * 15, lua("RouteLiteTracker._h"))
ok("   une barre de defilement apparait", lua("RouteLiteTracker.track:IsShown()") == True and lua("RouteLiteTracker.thumb:IsShown()") == True)
hint = clean(lua("RouteLiteTracker.hint._text"))
total = int(re.search(r"of (\d+)", hint).group(1)) if re.search(r"of (\d+)", hint) else 0
ok("   et le bas dit qu'il y a plus : 1-14 of N", hint.startswith("Scroll for more: 1-14 of ") and total > 14, hint)
top0 = lua("RouteLiteTracker.thumb._pt[5]")
run("RouteLiteTracker._s.OnMouseWheel(RouteLiteTracker, -1); RouteLiteTracker._s.OnMouseWheel(RouteLiteTracker, -1)")
ok("   la molette fait descendre le curseur et le compteur", lua("RouteLiteTracker.thumb._pt[5]") < top0 and clean(lua("RouteLiteTracker.hint._text")).startswith("Scroll for more: 3-16"),
   "%s -> %s, %s" % (top0, lua("RouteLiteTracker.thumb._pt[5]"), clean(lua("RouteLiteTracker.hint._text"))))
ok("   le curseur est proportionnel (14 lignes sur %d)" % total, lua("RouteLiteTracker.thumb._h") == max(12, (14 * 15 * 14) // total), lua("RouteLiteTracker.thumb._h"))
ok("la liste du dessous reste collee", lua("RouteLiteAvailFrame._pt[2] == RouteLiteTracker") == True and lua("RouteLiteAvailFrame._pt[3]") == "BOTTOMLEFT")
run("LOG = { { isHeader = true, title = 'Thunder Bluff' }, { questID = 1, title = 'Alpha', level = 35 }, { questID = 2, title = 'Bravo', level = 35 }, { questID = 3, title = 'Charlie', level = 35 } }; RL.TrackerRefresh()")
ok("sans debordement, ni barre ni compteur", lua("RouteLiteTracker.track:IsShown()") == False and "waypoint" in clean(lua("RouteLiteTracker.hint._text")))

print()
print("=== 4. LES COULEURS DU JEU ===")
ok("XP en mauve", lua("RL.XP_COLOR") == "|cffcc4cc7")
run("GetXPExhaustion = function() return 5200 end; RL.TrackerRefresh()")
r = clean(lua("(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text then o[#o + 1] = f.text._text end end return table.concat(o, ' ') end)()"))
raw = lua("(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text then o[#o + 1] = f.text._text end end return table.concat(o, ' ') end)()")
ok("le bonus repose s'affiche en bleu", "rested" in r and "5.2k" in r and "|cff4d8cffrested" in raw, r[:120])
run("GetXPExhaustion = function() return nil end")
run("GetQuestDifficultyColor = function(l) if l >= 40 then return { r = 1, g = 0.1, b = 0.1 } end return { r = 0.5, g = 0.5, b = 0.5 } end")
ok("le niveau prend la couleur du jeu", lua("RL.DiffColor(45)") == "ff1a1a", lua("RL.DiffColor(45)"))
ok("   sans elle, les memes paliers qu'avant", lua("(function() local g = GetQuestDifficultyColor; GetQuestDifficultyColor = nil; local c = RL.DiffColor(45); GetQuestDifficultyColor = g; return c end)()") == "ff4040")
ok("   une quete grise reste reconnue pour le nettoyage", lua("RL.QuestIsGrey(20)") == True and lua("RL.QuestIsGrey(35)") == False)
src = open(os.path.join(ADDON, "Available.lua")).read()
ok("les donneurs de quete en vert dans Quests here", "|cff40c040%s|r\"):format(lv, e.name, tag, hardTag, e.npc" in src)

print()
print("=== 5. AUCUN TEXTE HORS DES BOITES ===")
r2 = subprocess.run([sys.executable, os.path.join(HERE, "audit2.py")], capture_output=True, text=True, cwd=HERE)
ok("l'audit passe dans tous les etats, suivi trie et repose compris", r2.returncode == 0 and "suivi trie" in r2.stdout,
   " / ".join(l.strip() for l in r2.stdout.strip().splitlines() if "corriger" in l or l.startswith("     ")) or "ok")

sys.exit(summary())
