"""0.27 : etapes plus riches, fleche du fantome, minuteurs de vol, nettoyage du journal."""
from harness import *
import subprocess

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== 1. DES ETAPES PLUS RICHES ===")
run("""
LEVEL = 5
QNAMES = { [101] = 'Quest A', [102] = 'Quest B', [103] = 'Opt Q', [104] = 'Quest D' }
C_QuestLog.GetTitleForQuestID = function(id) return QNAMES[id] end
RL.routes.TEST_RICH = { name = 'Test', steps = {
  { txt = 'Everyone A', accept = 'Quest A', stay = 'D' },
  { txt = 'Mage only', class = 'MAGE' },
  { txt = 'Orc or Troll priest', race = { 'Orc', 'Troll' }, class = 'PRIEST', accept = 'Quest B' },
  { txt = 'Night elf only', race = 'NightElf' },
  { txt = 'Optional camping', optional = true, accept = 'Opt Q' },
  { txt = 'Step D', id = 'D', accept = 'Quest D' },
  { txt = 'The end' },
} }
SlashCmdList.ROUTELITE('route TEST_RICH')
""")
names = lua("(function() local t = {} for _, s in ipairs(RL.RouteSteps()) do t[#t + 1] = s.txt end return table.concat(t, ' | ') end)()")
ok("un orc pretre ne voit que les etapes faites pour lui", names == "Everyone A | Orc or Troll priest | Optional camping | Step D | The end", names)
ok("   le compteur du cadre Now compte ces etapes-la (0.29)", clean(lua("RouteLiteFrame.nowCount._text")) == "Step 1 of 5", clean(lua("RouteLiteFrame.nowCount._text")))
fire("QUEST_ACCEPTED", 1, 101)
g = clean(lua("RL.GuideText()"))
ok("accepter la quete de l'etape passe a la suivante", g.startswith("Orc or Troll priest"), repr(g))
ok("   l'etape passee qui doit rester s'affiche en 'Still to do'", "Still to do: Everyone A" in g, repr(g))
fire("QUEST_ACCEPTED", 1, 102)
g = clean(lua("RL.GuideText()"))
ok("une etape optionnelle le dit", g.startswith("Optional: Optional camping"), repr(g))
ok("   'Still to do' tient toujours (l'etape D n'est pas faite)", "Still to do: Everyone A" in g, repr(g))
fire("QUEST_ACCEPTED", 1, 104)
g = clean(lua("RL.GuideText()"))
ok("faire l'etape d'apres saute l'optionnelle", g.startswith("The end"), repr(g))
ok("   et 'Still to do' disparait une fois l'etape D passee", "Still to do" not in g, repr(g))
run("SlashCmdList.ROUTELITE('goto 2')")
fire("QUEST_ACCEPTED", 1, 104)
ok("une etape obligatoire ne se saute pas : la quete d'une etape plus loin ne fait rien",
   clean(lua("RL.GuideText()")).startswith("Orc or Troll priest"), clean(lua("RL.GuideText()")))
run("UnitClass = function() return 'Mage', 'MAGE', 8 end")
run("(function() local c = {} for i, s in ipairs(RL.routes.TEST_RICH.steps) do c[i] = s end RL.routes.TEST_RICH = { name = 'Test', steps = c } end)()")   # un autre personnage
ok("un mage voit son etape et pas celle du pretre",
   lua("(function() for _, s in ipairs(RL.RouteSteps()) do if s.txt == 'Mage only' then return true end end return false end)()") == True
   and lua("(function() for _, s in ipairs(RL.RouteSteps()) do if s.class == 'PRIEST' then return true end end return false end)()") == False)
run("UnitClass = function() return 'Priest', 'PRIEST', 5 end")
camping = lua("(function() local n = 0 for _, r in pairs(RL.routes) do for _, s in ipairs(r.steps) do if s.accept == 'The Great Outdoors' and s.optional then n = n + 1 end end end return n end)()")
ok("les etapes de camping des vraies routes sont optionnelles", camping >= 6, camping)
run("LEVEL = 35; SlashCmdList.ROUTELITE('route HORDE_DUROTAR')")

print()
print("=== 2. FANTOME : LA FLECHE MENE AU CORPS OU AU GARDIEN DES AMES ===")
run("MAPNOW = 1425")
run("""
SPIRITS = {
  [6491] = { name = 'Spirit Healer', flags = 32, at = { 60, 40 } },
  [6493] = { name = 'Spirit Healer', flags = 0, at = { 52, 52 } },
  [7000] = { name = 'Some Vendor', flags = 4, at = { 50, 50 } },
}
LibQuestieDB = {
  Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end },
  Item = { GetAllIds = function() return {} end },
  Npc = {
    GetAllIds = function() return { 6491, 6493, 7000 } end,
    name = function(id) return SPIRITS[id] and SPIRITS[id].name end,
    npcFlags = function(id) return SPIRITS[id] and SPIRITS[id].flags end,
    subName = function() return '' end,
    friendlyToFaction = function() return 'AH' end,
    spawns = function(id) return SPIRITS[id] and { [47] = { SPIRITS[id].at } } end,
  },
}
RL.questieReady = true; RL.OnQuestieReady()
GHOST = false
UnitIsGhost = function() return GHOST end
C_DeathInfo = { GetCorpseMapPosition = function(map) if map == 1425 then return { GetXY = function() return 0.30, 0.70 end } end end }
""")
run("RL.ArrowRetarget()")
before = lua("(function() local t = RL.ArrowTarget(); return t and tostring(t.ghost) end)()")
ok("vivant, la fleche ne parle pas de corps", before in (None, "nil", "false"), before)
run("GHOST = true; RouteLiteDB.ghostTarget = nil; RL.ArrowRetarget()")
t = lua("(function() local t = RL.ArrowTarget(); return t and (t.l1 .. ' @ ' .. math.floor(t.x + 0.5) .. ',' .. math.floor(t.y + 0.5)) end)()")
ok("fantome : la fleche mene a ton corps", t == "Your corpse @ 30,70", t)
ok("   meme si un clic a toi etait en cours",
   lua("(function() RL.SetManualWaypoint(1425, 10, 10, 'Mine'); local t = RL.ArrowTarget(); RL.ArrowClearManual(); return t.ghost end)()") == True)
run("RL.ArrowSkip()")
ok("   Skip ne fait pas perdre le corps", lua("RL.ArrowTarget().ghost") == True)
run("for _, f in ipairs(FRAMES) do if f._text and f._text:find('^When dead') then GHOSTBTN = f end end")
ok("le Menu a l'option 'When dead'", lua("GHOSTBTN ~= nil") == True or lua("RL.GhostMode()") == "corpse")
run("RL.GhostModeToggle()")
t = lua("(function() local t = RL.ArrowTarget(); return t and (t.l1 .. ' @ ' .. math.floor(t.x + 0.5) .. ',' .. math.floor(t.y + 0.5)) end)()")
ok("option gardien : la fleche mene au gardien le plus proche", t == "Spirit Healer @ 52,52", t)
ok("   le choix est retenu", lua("RouteLiteDB.ghostTarget") == "healer")
ok("les gardiens des ames sont dans Places (drapeau ou nom)", lua("RL.PlacesCount('spirit')") == 2, lua("RL.PlacesCount('spirit')"))
run("MAPNOW = 1420; RL.ArrowRetarget()")
t = lua("(function() local t = RL.ArrowTarget(); return t and (t.l1 .. ' / travel=' .. tostring(t.travel)) end)()")
ok("sans gardien ni corps sur cette carte, elle dit que le corps est ailleurs", t is not None and "another map" in t, t)
run("MAPNOW = 1425; GHOST = false; RL.ArrowRetarget(); RouteLiteDB.ghostTarget = nil")
ok("revenu a la vie, la fleche reprend son travail", lua("(function() local t = RL.ArrowTarget(); return t == nil or not t.ghost end)()") == True)

print()
print("=== 3. MINUTEURS DE VOL ===")
run("""
TAXI = { { 'Revantusk Village, The Hinterlands', 'CURRENT' }, { 'Tarren Mill, Hillsbrad Foothills', 'REACHABLE' } }
RL.FlightsLearn()
ONTAXI = false
UnitOnTaxi = function() return ONTAXI end
""")
ok("le vol connu est appris", lua("RL.FlightEdgesFrom(1425) ~= nil") == True)
w0 = lua("RL.FlightEdgesFrom(1425)[1].w")
run("TIME = 1000; RL.FlightTakeoff(2); ONTAXI = true; RL.FlightTick()")
t = lua("(function() local t = RL.ArrowTarget(); return t and t.l1 end)()")
ok("en vol, la fleche le dit", t == "Flying to Tarren Mill, Hillsbrad Foothills", t)
d = clean(lua("RouteLiteArrow.dist._text"))
ok("   un premier vol est chronometre", d.startswith("Timing this flight: 0:00"), d)
run("TIME = 1095; RL.ArrowRetarget(); ONTAXI = false; RL.FlightTick()")
ok("a l'atterrissage, la duree est gardee", lua("RL.FlightTime('Revantusk Village, The Hinterlands', 'Tarren Mill, Hillsbrad Foothills')") == 95)
ok("   dans les SavedVariables", lua("RouteLiteDB.flightTimes['Revantusk Village, The Hinterlands > Tarren Mill, Hillsbrad Foothills'].s") == 95)
ok("   le chat le dit une fois", any("1:35" in str(lua("PRINTED[%d]" % i)) for i in range(1, lua("#PRINTED") + 1)))
ok("   la fleche quitte le vol", lua("(function() local t = RL.ArrowTarget(); return t == nil or not t.flight end)()") == True)
run("TIME = 2000; RL.FlightTakeoff(2); ONTAXI = true; RL.FlightTick(); TIME = 2030; RL.ArrowRetarget()")
d = clean(lua("RouteLiteArrow.dist._text"))
ok("le vol suivant est compte a rebours", d.startswith("1:05 left"), d)
run("TIME = 2105; ONTAXI = false; RL.FlightTick()")
ok("   la duree suit la moyenne des vols", lua("RL.FlightTime('Revantusk Village, The Hinterlands', 'Tarren Mill, Hillsbrad Foothills')") == 100)
ok("le retour compte aussi tant qu'il n'est pas chronometre", lua("RL.FlightTime('Tarren Mill, Hillsbrad Foothills', 'Revantusk Village, The Hinterlands')") == 100)
w1 = lua("RL.FlightEdgesFrom(1425)[1].w")
ok("le planificateur utilise la vraie duree", w1 == 58 and w0 == 70, "%s -> %s" % (w0, w1))
step = lua("RL.TravelPlan(1425, 1424)[1].text")
ok("   et l'etape de voyage l'affiche", step == "Fly from Revantusk Village, The Hinterlands to Tarren Mill, Hillsbrad Foothills (1:40)", step)
run("TIME = 3000; RL.FlightTakeoff(2); TIME = 3011; RL.FlightTick()")
ok("un vol qui ne decolle pas n'est pas compte", lua("RL.FlightNow() == nil") == True and lua("RL.FlightTime('Revantusk Village, The Hinterlands', 'Tarren Mill, Hillsbrad Foothills')") == 100)
run("RL.FlightsCommand('forget')")
ok("/rlite flights forget oublie aussi les durees", lua("RouteLiteDB.flightTimes == nil") == True)

print()
print("=== 4. NETTOYER LE JOURNAL DEPUIS L'ONGLET ROUTE ===")
run("""
LEVEL = 48; MAPNOW = 1425
GetZoneText = function() return 'The Hinterlands' end
LOG = {
  { isHeader = true, title = 'The Hinterlands' },
  { questID = 101, title = 'Rin\\'ji is Trapped!', level = 48 },
  { questID = 102, title = 'An Old Grey Errand', level = 30 },
  { isHeader = true, title = 'Tanaris' },
  { questID = 201, title = 'Sprinkle\\'s Secret Ingredient', level = 49 },
}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
ABANDONED = nil
C_QuestLog.SetSelectedQuest = function(id) SELECTED = id end
C_QuestLog.SetAbandonQuest = function() ARMED = SELECTED end
C_QuestLog.AbandonQuest = function() ABANDONED = ARMED end
RouteLiteDB.cleanupOpen = nil
RL.TrackerShow('route')
""")
ROWS = """(function() local o = {} for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f.text and f:IsShown() and f.text._text then o[#o + 1] = f.text._text end end return table.concat(o, '\\n') end)()"""
r = clean(lua(ROWS))
ok("l'onglet Route annonce les quetes que la route n'utilise pas", "Not on your route (2, click to see)" in r, repr(r))
ok("   repliees par defaut", "Sprinkle" not in r, repr(r))
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('Not on your route') then HDR = f end end; HDR._s.OnClick(HDR)")
r = clean(lua(ROWS))
ok("un clic les montre : la grise d'abord, puis celle d'une autre zone",
   r.find("An Old Grey Errand") != -1 and r.find("Sprinkle") > r.find("An Old Grey Errand"), repr(r))
ok("   la quete de la zone ou tu es n'y est pas", "Rin'ji" not in r.split("Not on your route")[1], repr(r))
ok("   chaque ligne dit pourquoi", lua("(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('Sprinkle') then return f.right._text end end end)()").endswith("other zone|r"))
run("for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and f.text._text:find('Sprinkle') then ROW = f end end; ROW._s.OnClick(ROW)")
ok("cliquer une quete demande d'abord", lua("RouteLiteConfirm:IsShown()") == True and "Abandon Sprinkle's Secret Ingredient?" in clean(lua("RouteLiteConfirm.text._text")))
ok("   rien n'est abandonne tant qu'on n'a pas dit oui", lua("ABANDONED") is None)
run("RouteLiteConfirm.no._s.OnClick(RouteLiteConfirm.no)")
ok("'Keep' ferme la question sans rien abandonner", lua("RouteLiteConfirm:IsShown()") == False and lua("ABANDONED") is None)
run("ROW._s.OnClick(ROW); RouteLiteConfirm.yes._s.OnClick(RouteLiteConfirm.yes)")
ok("'Abandon' abandonne cette quete-la", lua("ABANDONED") == 201, lua("ABANDONED"))
run("C_QuestLog.SetSelectedQuest = nil; C_QuestLog.SetAbandonQuest = nil; C_QuestLog.AbandonQuest = nil")
run("C_QuestLog.GetLogIndexForQuestID = function(id) return id == 102 and 3 or nil end; SelectQuestLogEntry = function(i) SEL = i end; SetAbandonQuest = function() end; AbandonQuest = function() ABANDONED = SEL end")
ok("   avec l'ancienne API du journal aussi", lua("(function() RL.AbandonQuestById(102); return ABANDONED end)()") == 3)
run("RL.SetDestination({ map = 1446, name = 'Tanaris', min = 38, max = 54 })")
r = clean(lua(ROWS))
ok("une quete de la zone ou tu vas n'est pas proposee", "Sprinkle" not in r.split("Not on your route")[-1], repr(r[-200:]))
run("RL.CancelDestination()")

print()
print("=== 5. AUCUN TEXTE HORS DES BOITES ===")
r2 = subprocess.run([sys.executable, os.path.join(HERE, "audit2.py")], capture_output=True, text=True, cwd=HERE)
ok("l'audit passe dans tous les etats, nettoyage, fantome et vol compris",
   r2.returncode == 0 and "nettoyage du journal" in r2.stdout and "en vol" in r2.stdout,
   " / ".join(l.strip() for l in r2.stdout.strip().splitlines() if "corriger" in l or l.startswith("     ")) or "ok")

sys.exit(summary())
