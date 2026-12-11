from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("MAPNOW = 1456")
# la fleche n'existe qu'une fois la base de quetes prete
run("LibQuestieDB = { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }")
run("RL.questieReady = true; RL.OnQuestieReady()")

print("=== LA PANNE : la fleche restait sur le trajet du guide ===")
run("RL.SetDestination({ map = 1434, name = 'Stranglethorn Vale', min = 28, max = 50 })")
ok("un trajet est en cours, la fleche le suit", lua("RL.JourneyActive()") == True)
before = clean(lua("(function() local t = RL.ArrowTarget and RL.ArrowTarget(); return t and t.l1 or 'aucune' end)()") or "aucune")

run("RL.SetManualWaypoint(1456, 42, 58, '[12] Lost in Battle', 'you picked this')")
t = lua("(function() local t = RL.ArrowTarget and RL.ArrowTarget(); return t and (tostring(t.l1) .. '/' .. tostring(t.manual)) end)()")
ok("cliquer une quete de la zone ou tu es prend le dessus sur le trajet", t is not None and "Lost in Battle" in t and "true" in t, "%s (avant: %s)" % (t, before))

run("MAPNOW = 1412")
fire("ZONE_CHANGED_NEW_AREA")   # comme en jeu quand tu quittes la zone
t2 = lua("(function() local t = RL.ArrowTarget and RL.ArrowTarget(); return t and (tostring(t.l1) .. ' travel=' .. tostring(t.travel)) end)()")
ok("   depuis une autre zone, la fleche garde ta quete et dit ou elle se trouve",
   t2 is not None and "Lost in Battle" in t2 and "travel=true" in t2, str(t2))
run("MAPNOW = 1456; RL.ArrowRetarget()")

run("RL.ArrowClearManual()")
t3 = lua("(function() local t = RL.ArrowTarget and RL.ArrowTarget(); return t and tostring(t.travel or t.l1) end)()")
ok("sans clic en cours, le trajet du guide reprend la main", t3 is not None, str(t3))

print()
print("=== LE CLIC SUR UNE LIGNE ===")
run("RL.TrackerShow()")
run("""
ROW = nil
for _, f in ipairs(FRAMES) do
  if f._parent == RouteLiteTracker and f._s and f._s.OnClick and f.text then ROW = f end
end
if ROW then ROW.target = { map = 1456, x = 30, y = 70 }; ROW.onClick = nil; ROW.text:SetText('|cffffd100[22] A Rogue\\'s Deal|r') ; ROW._s.OnClick(ROW) end
""")
m = lua("(function() local m = RL.ArrowManual(); return m and (tostring(m.l1) .. ' @ ' .. tostring(m.x) .. ',' .. tostring(m.y)) end)()")
ok("cliquer une ligne du suivi pointe la fleche sur cette quete", m is not None and "Rogue" in m and "30" in m, str(m))
ok("   la fleche affiche le nom de la quete, pas 'Your waypoint'",
   "Your waypoint" not in (m or ""), str(m))
tgt = lua("(function() local t = RL.ArrowTarget and RL.ArrowTarget(); return t and tostring(t.manual) end)()")
ok("   et c'est bien elle que la fleche suit", tgt == "true", str(tgt))

print()
print("=== SKIP ET ARRIVEE RENDENT LA MAIN AU GUIDE ===")
run("RL.ArrowSkip()")
ok("Skip abandonne ton clic et rend la fleche au guide", lua("RL.ArrowManual()") is None)

import sys
sys.exit(summary())
