"""0.29 : cadre Now et barre de route, ligne des vols, sections du Tracker, Quests here par donneur, mode onglets."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

def shown(w):
    return lua("RouteLiteFrame.%s:IsShown()" % w)

print("=== 1. LE GUIDE : CADRE NOW, COMPTEUR, BARRE DE ROUTE ===")
run("""
RL.routes.TEST_NOW = { name = 'Test Now', steps = {
  { txt = 'Step one', accept = 'Q1' }, { txt = 'Step two', accept = 'Q2' }, { txt = 'Step three', stay = 'D' },
  { txt = 'Step four', id = 'D' },
} }
LEVEL = 5
SlashCmdList.ROUTELITE('route TEST_NOW')
""")
ok("le cadre Now a son titre", clean(lua("RouteLiteFrame.nowLabel._text")) == "Now", lua("RouteLiteFrame.nowLabel._text"))
ok("   et dit ou tu en es : Step 1 of 4", clean(lua("RouteLiteFrame.nowCount._text")) == "Step 1 of 4", lua("RouteLiteFrame.nowCount._text"))
full = lua("RouteLiteFrame.barBg._w")
ok("   la barre de route est remplie au quart", lua("RouteLiteFrame.barFill._w") == round(full / 4), "%s / %s" % (lua("RouteLiteFrame.barFill._w"), full))
ok("   l'etape en cours est en grand", lua("RouteLiteFrame.text._font") == "GameFontHighlightLarge", lua("RouteLiteFrame.text._font"))
ok("   le titre ne repete plus 1/4", "1/4" not in clean(lua("RouteLiteFrame.title._text")), lua("RouteLiteFrame.title._text"))
ok("   le fond et le liseré dore sont la", shown("nowBg") and shown("nowEdge"))
run("SlashCmdList.ROUTELITE('goto 4')")
ok("a l'etape 4 : Step 4 of 4, barre pleine", clean(lua("RouteLiteFrame.nowCount._text")) == "Step 4 of 4" and lua("RouteLiteFrame.barFill._w") == full)
ok("   'Still to do' passe sous l'etape, en petit", "Still to do: Step three" in clean(lua("RouteLiteFrame.sub._text")) and "Still to do" not in clean(lua("RouteLiteFrame.text._text")),
   repr(clean(lua("RL.GuideText()"))))
top_text = lua("RouteLiteFrame.text._pt[3]"); top_sub = lua("RouteLiteFrame.sub._pt[3]")
ok("   les details sont bien sous l'etape", top_sub < top_text, "%s / %s" % (top_text, top_sub))
h = lua("RouteLiteFrame._h")
need = -top_sub + lua("RouteLiteFrame.sub:GetStringHeight()") + 26
ok("   la fenetre est assez haute pour tout, boutons compris", h >= need, "%s >= %s" % (h, need))
run("RL.GuideCollapse(true)")
ok("guide replie : le cadre Now disparait", not shown("nowBg") and not shown("barFill") and not shown("nowLabel"))
ok("   et l'etape reprend la police normale", lua("RouteLiteFrame.text._font") == "GameFontHighlight")
run("RL.GuideCollapse(false)")
ok("deplie : il revient", shown("nowBg") and shown("nowLabel"))

print()
print("=== 1b. PENDANT UN TRAJET ===")
run("LEVEL = 35; RL.SetDestination({ map = 1434, name = 'Stranglethorn Vale', min = 28, max = 50 })")
ok("le cadre dit Travelling", clean(lua("RouteLiteFrame.nowLabel._text")) == "Travelling", lua("RouteLiteFrame.nowLabel._text"))
cnt = clean(lua("RouteLiteFrame.nowCount._text"))
ok("   le compteur dit combien d'etapes restent", cnt.endswith("steps left") or cnt == "last step of the trip" or cnt == "", cnt)
ok("   pas de barre de route pendant le trajet", not shown("barFill"))

print()
print("=== 2. LA LIGNE DES VOLS ===")
run("NumTaxiNodes = function() return 0 end; TaxiNodeGetType = function() return 'NONE' end; RouteLiteDB.flights = nil; RL.Refresh()")
ok("la ligne est la pendant le trajet", lua("RouteLiteCallout:IsShown()") == True)
ok("   une seule ligne de 22 px (au lieu de 56)", lua("RouteLiteCallout._h") == 22, lua("RouteLiteCallout._h"))
ok("   une phrase courte", clean(lua("RouteLiteCallout.line._text")) == "Learn flights: open a flight master", lua("RouteLiteCallout.line._text"))
ok("   qui tient dans sa place", len(clean(lua("RouteLiteCallout.line._text"))) * 6 <= lua("RouteLiteCallout.line._w"))
ok("   l'explication complete est dans l'infobulle", "flight master once" in str(lua("RouteLiteCallout.tipBody")))
ok("   le bouton Show me reste", lua("RouteLiteCallout.go._text") == "Show me")
run("RouteLiteCallout.close._s.OnClick(RouteLiteCallout.close)")
ok("la x la ferme", lua("RouteLiteCallout:IsShown()") == False)
run("RL.CancelDestination()")

print()
print("=== 3. LE TRACKER EN SECTIONS ===")
run("""
TIME = 5000; MAPNOW = 1456
GetZoneText = function() return 'Thunder Bluff' end
LOG = {
  { isHeader = true, title = 'Thunder Bluff' },
  { questID = 1, title = 'Alpha', level = 35 },
  { questID = 2, title = 'Bravo', level = 35 },
  { questID = 5, title = 'Old One', level = 20 },
  { isHeader = true, title = 'The Barrens' },
  { questID = 3, title = 'Charlie', level = 34 },
  { isHeader = true, title = 'Durotar' },
  { questID = 4, title = 'Delta', level = 36 },
}
OBJ = { [1] = { n = 1 }, [2] = { n = 1 }, [3] = { n = 1 }, [4] = { n = 1 }, [5] = { n = 1 } }
DONE = {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return DONE[id] == true end
C_QuestLog.GetQuestObjectives = function(id) return {} end
RL.QuestXPById = function() return 100 end
RL.TrackerShow('tracker')
""")
def trows():
    return lua("(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text then o[#o + 1] = f.text._text .. ' #' .. (f.right._text or '') end end return table.concat(o, '\\n') end)()")
r = clean(trows())
ok("une section 'On your route' avec son nombre", "- On your route (2)" in r, r)
ok("   une section 'Other zones' (2 quetes, 2 zones)", "- Other zones (2)" in r and "- The Barrens (1)" in r and "- Durotar (1)" in r, r)
ok("   une section 'Not on your route' pour la quete grise", "- Not on your route (1)" in r and r.index("Old One") > r.index("Not on your route"), r)
ok("   dans l'ordre : route, autres zones, hors route", r.index("On your route") < r.index("Other zones") < r.index("Not on your route"), r)
ok("   chaque section affiche le total d'XP a droite", re.search(r"On your route \(2\) #\S+", r) is not None, r)
run("""
for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('Other zones') then SEC = f end end
SEC._s.OnClick(SEC)
""")
r = clean(trows())
ok("un clic sur une section la replie", "+ Other zones (2)" in r and "Charlie" not in r and "Delta" not in r, r)
ok("   les autres restent ouvertes", "Alpha" in r and "Old One" in r, r)
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('Other zones') then SEC = f end end; SEC._s.OnClick(SEC)")
ok("   un second clic la rouvre", "Charlie" in clean(trows()))
run("ORIGPLAN = RL.RoutePlan; RL.RoutePlan = function() return { legs = { { quest = 2, kind = 'slay' } }, total = 0, eta = 0, xp = 0 } end; RL.TrackerRefresh()")
r = clean(trows())
ok("avec une route : seules ses quetes sont 'On your route'", "- On your route (1)" in r and r.index("Bravo") < r.index("Other zones"), r)
ok("   la quete d'ici que la route laisse passe dans 'Not on your route'", "- Not on your route (2)" in r and r.index("Alpha") > r.index("Not on your route"), r)
run("RL.TrackerShow('zone')")
r = clean(trows())
ok("l'onglet Zone n'a pas de section Other zones", "Other zones" not in r and "On your route" in r, r)
run("RL.RoutePlan = ORIGPLAN; RL.TrackerShow('tracker')")

print()
print("=== 4. QUESTS HERE PAR DONNEUR ===")
run("""
MAPNOW = 1438; LEVEL = 3
RL.AREA_TO_MAP = RL.AREA_TO_MAP or {}
RL.AREA_TO_MAP[141] = 1438
local Q = {
  [10] = { name = "Precious Waters", req = 1, lvl = 2, npc = 2079 },
  [12] = { name = "Webwood Venom", req = 1, lvl = 3, npc = 2079 },
  [13] = { name = "Etched Sigil", req = 1, lvl = 3, npc = 2080 },
}
local N = { [2079] = { "Conservator Ilthalaine", 45.6, 69.2 }, [2080] = { "Tenaron Stormgrip", 46.0, 70.0 } }
LibQuestieDB = {
  Quest = {
    GetAllIds = function() return { 10, 12, 13 } end,
    Exists = function(id) return Q[id] ~= nil end,
    name = function(id) return Q[id] and Q[id].name end,
    requiredLevel = function(id) return Q[id] and Q[id].req end,
    questLevel = function(id) return Q[id] and Q[id].lvl end,
    requiredRaces = function() return 0 end, requiredClasses = function() return 0 end,
    requiredMaxLevel = function() return 0 end,
    preQuestSingle = function() return nil end, preQuestGroup = function() return nil end, exclusiveTo = function() return nil end,
    nextQuestInChain = function() return 0 end,
    zoneOrSort = function() return 141 end,
    startedBy = function(id) return { { Q[id] and Q[id].npc } } end,
    finishedBy = function(id) return { { Q[id] and Q[id].npc } } end,
    objectives = function() return {} end,
  },
  Npc = {
    GetAllIds = function() return { 2079, 2080 } end, name = function(id) return N[id] and N[id][1] end,
    spawns = function(id) return { [141] = { { N[id][2], N[id][3] } } } end,
    npcFlags = function() return 0 end, subName = function() return "" end, friendlyToFaction = function() return "AH" end,
  },
  Item = { GetAllIds = function() return {} end },
}
LOG = {}
RL.AvailRebuild()
RL.AvailCommand('scope zone'); RL.AvailCommand('now'); RL.AvailSetShown(true); RL.AvailRefresh()
""")
def arows():
    return lua("(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f:IsShown() and f.text and f.text._text then o[#o + 1] = f.text._text end end return table.concat(o, '\\n') end)()")
r = clean(arows())
ok("le donneur a sa ligne, avec son nombre de quetes", "Conservator Ilthalaine (2)" in r and "Tenaron Stormgrip (1)" in r, r)
lines = r.split("\n")
i = next((k for k, l in enumerate(lines) if l.startswith("Conservator")), -1)
ok("   ses quetes suivent, en retrait", i >= 0 and lines[i + 1].startswith("   ") and lines[i + 2].startswith("   "), r)
ok("   son nom n'est plus repete sur chaque quete", r.count("Conservator Ilthalaine") == 1, r)
raw = arows()
ok("   le nom du donneur est en vert", "|cff40c040Conservator Ilthalaine|r" in raw, raw[:120])
ok("   le titre compte les quetes, pas les lignes", "(3)" in clean(lua("RouteLiteAvailFrame.title._text")), lua("RouteLiteAvailFrame.title._text"))
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteAvailFrame and f:IsShown() and f.text and f.text._text:find('Tenaron') then G = f end end; G._s.OnClick(G)")
ok("un clic sur le donneur met le point sur lui", lua("RL.ArrowTargetLabel and RL.ArrowTargetLabel() or (G.target and G.target.x)") is not None and lua("G.target.x") == 46.0)
run("RL.AvailCommand('all'); RL.AvailRefresh()")
r = clean(arows())
ok("la vue All reste une quete par ligne, donneur au bout", "Conservator Ilthalaine (2)" not in r and "Precious Waters Conservator Ilthalaine" in r, r)
run("RL.AvailCommand('now')")

print()
print("=== 5. LE MODE ONGLETS ===")
run("MAPNOW = 1456; LEVEL = 35; RL.TrackerShow('tracker'); RL.AvailSetShown(true)")
h_column = lua("RouteLiteFrame._h") + lua("RouteLiteTracker._h") + lua("RouteLiteAvailFrame._h")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteMenu and f._text and f._text:find('^Layout: ') then LAYBTN = f end end")
ok("le Menu a l'entree Layout, en colonne par defaut", lua("LAYBTN._text") == "Layout: column", lua("LAYBTN and LAYBTN._text"))
run("LAYBTN._s.OnClick(LAYBTN)")
ok("   un clic passe en onglets, retenu par personnage", lua("LAYBTN._text") == "Layout: tabs" and lua("RouteLiteDB.tabsMode") == True)
run("RouteLiteMenu:Hide()")
ok("les trois onglets sont sous le titre", lua("RouteLiteFrame.btabs.guide:IsShown()") and lua("RouteLiteFrame.btabs.tracker:IsShown()") and lua("RouteLiteFrame.btabs.here:IsShown()"))
ok("   onglet Guide : le suivi et la liste sont fermes", lua("RouteLiteTracker:IsShown()") == False and lua("RouteLiteAvailFrame:IsShown()") == False)
ok("   le guide montre son cadre Now sous les onglets", shown("nowLabel") and lua("RouteLiteFrame.nowLabel._pt[3]") < -44)
ok("   l'onglet Tracker dit combien de quetes", clean(lua("RouteLiteFrame.btabs.tracker._text")).startswith("Tracker ("), lua("RouteLiteFrame.btabs.tracker._text"))
run("RouteLiteFrame.btabs.tracker._s.OnClick(RouteLiteFrame.btabs.tracker)")
ok("onglet Tracker : le suivi s'ouvre sous le titre", lua("RouteLiteTracker:IsShown()") == True and lua("RouteLiteAvailFrame:IsShown()") == False)
ok("   le guide se reduit a son titre et ses onglets", lua("RouteLiteFrame._h") <= 60 and not shown("nowLabel"), lua("RouteLiteFrame._h"))
ok("   colle sous le guide", lua("RouteLiteTracker._pt[2] == RouteLiteFrame") == True and lua("RouteLiteTracker._pt[3]") == "BOTTOMLEFT")
h_tabs = lua("RouteLiteFrame._h") + lua("RouteLiteTracker._h")
ok("   le tout est plus court que la colonne", h_tabs < h_column, "%s < %s" % (h_tabs, h_column))
run("RouteLiteFrame.btabs.here._s.OnClick(RouteLiteFrame.btabs.here)")
ok("onglet Here : la liste des quetes s'ouvre, le suivi se ferme", lua("RouteLiteAvailFrame:IsShown()") == True and lua("RouteLiteTracker:IsShown()") == False)
ok("   retenu par personnage", lua("RouteLiteDB.blockTab") == "here")
run("RouteLiteAvailFrame.closeX._s.OnClick(RouteLiteAvailFrame.closeX)")
ok("la x de la liste ramene a l'onglet Guide", lua("RouteLiteDB.blockTab") == "guide" and lua("RouteLiteAvailFrame:IsShown()") == False)
run("RL.SetDestination({ map = 1434, name = 'Stranglethorn Vale', min = 28, max = 50 })")
ok("un trajet ouvre l'onglet Tracker sur sa Route", lua("RouteLiteDB.blockTab") == "tracker" and lua("RouteLiteDB.trackerTab") == "route" and lua("RouteLiteTracker:IsShown()") == True)
run("RL.CancelDestination()")
ok("annuler le trajet ouvre l'onglet Here, comme la colonne rouvre la liste", lua("RouteLiteDB.blockTab") == "here")
run("RL.BlockTabSet('tracker'); RL.TrackerToggle()")
ok("fermer le suivi en onglets ramene au Guide sans le cacher pour de bon", lua("RouteLiteDB.blockTab") == "guide" and not lua("RouteLiteDB.trackerHidden"), "%s %s" % (lua("RouteLiteDB.blockTab"), lua("RouteLiteDB.trackerHidden")))
run("SlashCmdList.ROUTELITE('tabs off')")
ok("/rlite tabs off : retour a la colonne", lua("RouteLiteDB.tabsMode") is None and lua("RouteLiteTracker:IsShown()") == True and lua("RouteLiteAvailFrame:IsShown()") == True)
ok("   les onglets disparaissent", lua("RouteLiteFrame.btabs.guide:IsShown()") == False)
ok("   le cadre Now remonte sous le titre", lua("RouteLiteFrame.nowLabel._pt[3]") > -44)
run("SlashCmdList.ROUTELITE('tabs on')")
ok("/rlite tabs on : retour aux onglets", lua("RouteLiteDB.tabsMode") == True)
run("SlashCmdList.ROUTELITE('tabs off')")

print()
print("=== 6. AUCUN TEXTE NE DEPASSE (mode onglets compris) ===")
import subprocess
out = subprocess.run([sys.executable, os.path.join(HERE, "audit2.py")], capture_output=True, text=True, cwd=HERE).stdout
ok("l'audit de largeur passe dans tous les etats", "depasse" not in out.lower() or "aucun texte ne depasse" in out.lower(), out[-600:])

sys.exit(summary())
