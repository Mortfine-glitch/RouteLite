"""0.26 : les cinq demandes sur les fenetres (trajet dans l'onglet Route, x de la fleche, boutons du guide replie,
onglet Zone du suivi, aucun texte hors des boites)."""
from harness import *
import subprocess

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("MAPNOW = 1425")      # The Hinterlands, comme sur la capture
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

ROWS = """(function()
  local out = {}
  for _, f in ipairs(FRAMES) do
    if f._parent == RouteLiteTracker and f.text and f:IsShown() and f.text._text then out[#out + 1] = f.text._text end
  end
  return table.concat(out, '\\n')
end)()"""

def rows():
    return clean(lua(ROWS) or "")

print("=== 1. LE TRAJET QUITTE LE GUIDE POUR L'ONGLET ROUTE ===")
run("RL.TrackerShow('tracker')")
run("RL.SetDestination({ map = 1411, name = 'Durotar', min = 1, max = 14 }, { map = 1411, x = 50, y = 68, label = 'train at Jen\\'shan' })")
g = clean(lua("RL.GuideText()"))
ok("pendant le trajet, le guide ne garde qu'une ligne", "\n" not in g.split("\n(")[0] and g.count("\n") <= 1, repr(g))
ok("   elle dit ou tu vas et renvoie a l'onglet Route", "Trip to Durotar" in g and "Route tab" in g, repr(g))
ok("   aucune etape de voyage n'est plus dans le guide", "Run from" not in g and "Take the" not in g and "Hearthstone" not in g, repr(g))
ok("le suivi passe tout seul sur l'onglet Route", lua("RouteLiteDB.trackerTab") == "route" and lua("RouteLiteTracker:IsShown()") == True)
r = rows()
ok("   l'onglet Route commence par le trajet", r.startswith("Trip to Durotar"), repr(r[:50]))
ok("   avec les etapes numerotees", "1.  " in r and "2.  " in r, repr(r[:200]))
ok("   puis ce qui t'attend a l'arrivee", "Then: train at Jen'shan" in r, repr(r))
ok("   et une ligne pour annuler le trajet", "Cancel trip" in r, repr(r))

print()
print("=== 1b. ARRIVE A DESTINATION, LES ETAPES DISPARAISSENT ===")
run("MAPNOW = 1411; RL.JourneyUpdate()")
ok("sur la carte de destination, le trajet est termine", lua("RL.JourneyActive()") == False)
g = clean(lua("RL.GuideText()"))
ok("   le guide ne parle plus du trajet", "Trip to" not in g and "Run from" not in g, repr(g))
ok("   l'onglet Route ne montre plus le trajet", "Trip to" not in rows(), repr(rows()[:80]))

# une carte a l'interieur de la zone (une grotte, un batiment, une ville) a son propre numero de carte
run("MAPNOW = 1425")
run("RL.SetDestination({ map = 1411, name = 'Durotar', min = 1, max = 14 })")
run("""
OLD_INFO = C_Map.GetMapInfo
C_Map.GetMapInfo = function(id)
  if id == 9001 then return { name = 'Cave', mapID = 9001, parentMapID = 9002 } end
  if id == 9002 then return { name = 'Valley of Trials', mapID = 9002, parentMapID = 1411 } end
  return OLD_INFO(id)
end
MAPNOW = 9001
""")
fire("ZONE_CHANGED_INDOORS")
ok("entrer dans une carte a l'interieur de la destination compte comme arrive", lua("RL.JourneyActive()") == False)
run("C_Map.GetMapInfo = OLD_INFO; MAPNOW = 1425")
ok("ailleurs, une carte sans parent ne declenche pas d'arrivee a tort",
   lua("(function() RL.SetDestination({ map = 1411, name = 'Durotar', min = 1, max = 14 }); RL.JourneyUpdate(); return RL.JourneyActive() end)()") == True)

# la ligne Cancel de l'onglet Route annule
run("""
for _, f in ipairs(FRAMES) do
  if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text and f.text._text:find('Cancel trip') and f.onClick then CANCELROW = f end
end
if CANCELROW then CANCELROW._s.OnClick(CANCELROW) end
""")
ok("cliquer 'Cancel this trip' dans l'onglet Route annule le trajet", lua("RL.JourneyActive()") == False)

print()
print("=== 2. LA FLECHE SE FERME AVEC SON X ===")
run("RL.ArrowLookSet('card')")   # 0.57: the window look (the floating one keeps its x on the hover card)
run("RL.SetManualWaypoint(1425, 40, 40, 'A test spot', 'you picked this')")
ok("la fleche est affichee", lua("RouteLiteArrow:IsShown()") == True)
ok("   elle porte un x dans son coin haut-droit", lua("RouteLiteArrow.closeX ~= nil") == True and lua("RouteLiteArrow.closeX._pt[1]") == "TOPRIGHT")
ok("   le nom de la cible s'arrete avant le x", lua("RouteLiteArrow.name._w") + 58 <= 240 - 20, lua("RouteLiteArrow.name._w"))
run("RouteLiteArrow.closeX._s.OnClick(RouteLiteArrow.closeX)")
ok("cliquer le x ferme la fleche", lua("RouteLiteArrow:IsShown()") == False)
ok("   et l'eteint pour de bon (comme Menu > Direction arrow)", lua("RL.ArrowIsOn()") == False)
run("RL.ArrowRetarget()")
ok("   elle ne revient pas toute seule", lua("RouteLiteArrow:IsShown()") == False)
run("RL.ArrowToggle()")
ok("le Menu la rallume", lua("RL.ArrowIsOn()") == True and lua("RouteLiteArrow:IsShown()") == True)
run("RL.ArrowClearManual()")

print()
print("=== 3. LE GUIDE REPLIE GARDE SPELLS, ZONES, DUNGEONS, PLACES ===")
run("RL.GuideCollapse(true)")
names = lua("(function() local t = {} for _, b in ipairs(RouteLiteFrame.bottom) do if b:IsShown() then t[#t + 1] = b._text end end return table.concat(t, ',') end)()")
ok("replie : les quatre boutons restent visibles", names == "Spells,Zones,Dungeons,Places", names)
ok("   les fleches d'etape < > sont cachees", "<" not in names and ">" not in names, names)
h = lua("RouteLiteFrame._h"); th = lua("RouteLiteFrame.text:GetStringHeight()")
ok("   la fenetre est assez haute pour la ligne et les boutons", h >= 26 + th + 26, "hauteur %s" % h)
run("RL.GuideCollapse(false)")
names = lua("(function() local t = {} for _, b in ipairs(RouteLiteFrame.bottom) do if b:IsShown() then t[#t + 1] = b._text end end return table.concat(t, ',') end)()")
ok("deplie : tous les boutons sont la, < > compris", names.count(",") == 5, names)

print()
print("=== 4. L'ONGLET ZONE NE MONTRE QUE LES QUETES DE LA ZONE ===")
run("""
GetZoneText = function() return 'The Hinterlands' end
LOG = {
  { isHeader = true, title = 'The Hinterlands' },
  { questID = 101, title = 'Rin\\'ji is Trapped!', level = 47 },
  { questID = 102, title = 'Witch Doctor Ti\\'ik', level = 49 },
  { isHeader = true, title = 'Tanaris' },
  { questID = 201, title = 'Sprinkle\\'s Secret Ingredient', level = 49 },
  { isHeader = true, title = 'Dustwallow Marsh' },
  { questID = 301, title = 'Not My Circus', level = 38 },
}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
""")
ok("le suivi a trois onglets", lua("(function() local n = 0 for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and (f._text == 'Tracker' or f._text == 'Zone' or f._text == 'Route') then n = n + 1 end end return n end)()") == 3)
run("RL.TrackerShow('tracker')")
r = rows()
ok("onglet Tracker : toutes les quetes", "Rin'ji" in r and "Sprinkle" in r and "Not My Circus" in r, repr(r[:120]))
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f._text == 'Zone' then ZONETAB = f end end; ZONETAB._s.OnClick(ZONETAB)")
r = rows()
ok("onglet Zone : les quetes de The Hinterlands", "Rin'ji" in r and "Witch Doctor" in r, repr(r[:160]))
ok("   et rien d'autre", "Sprinkle" not in r and "Not My Circus" not in r and "Tanaris" not in r, repr(r))
ok("   le titre le dit", clean(lua("RouteLiteTracker.title._text")) == "Zone Quests", lua("RouteLiteTracker.title._text"))
ok("   le bouton de l'onglet actif est grise", lua("ZONETAB._enabled") == False or lua("ZONETAB:IsEnabled()") == False)
ok("   l'onglet est retenu dans les reglages", lua("RouteLiteDB.trackerTab") == "zone")
run("GetZoneText = function() return 'Feralas' end; RL.TrackerRefresh()")
r = rows()
ok("dans une zone sans quete du journal, un message clair au lieu d'une liste vide",
   "None of your quests are in this zone" in r and "all 4" in r, repr(r))
run("GetZoneText = function() return 'The Hinterlands' end; RL.TrackerShow('tracker')")

print()
print("=== 5. AUCUN TEXTE HORS DES BOITES ===")
run("""
LOG = { { isHeader = true, title = 'The Hinterlands' }, { questID = 101, title = 'Message to the Wildhammer and a much longer title', level = 48 } }
C_QuestLog.GetQuestObjectives = function(id) return { { type = 'event', text = 'Escort OOX-09/HL to the shoreline beyond Overlook Cliff and keep it alive', finished = false } } end
RL.TrackerShow('tracker')
""")
r = rows()
ok("une quete au titre trop long passe sur deux lignes au lieu d'etre coupee",
   "much longer" in r and "\n     title" in r, repr(r))
ok("   un objectif trop long aussi, avec son icone en tete", "beyond\n     Overlook Cliff and keep it alive" in r, repr(r))
longest = lua("(function() local m = 0 for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f.text and f:IsShown() and f.text._text then local t = f.text._text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', ''):gsub('|T.-|t', '  '); local w = #t * 6; if w > f.text._w then m = math.max(m, w - f.text._w) end end end return m end)()")
ok("   aucune ligne du suivi ne depasse sa largeur", longest == 0, "depassement max %s px" % longest)
run("C_QuestLog.GetQuestObjectives = function() return {} end")
r1 = subprocess.run([sys.executable, os.path.join(HERE, "audit.py")], capture_output=True, text=True, cwd=HERE)
ok("l'audit de largeur passe sur toutes les fenetres", r1.returncode == 0, (r1.stdout.strip().splitlines() or [""])[-1])
r2 = subprocess.run([sys.executable, os.path.join(HERE, "audit2.py")], capture_output=True, text=True, cwd=HERE)
ok("   et dans chaque etat, onglet Zone et trajet dans Route compris", r2.returncode == 0 and "suivi onglet Zone" in r2.stdout,
   " / ".join(l.strip() for l in r2.stdout.strip().splitlines() if "corriger" in l) or "ok")

sys.exit(summary())
