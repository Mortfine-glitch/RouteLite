from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("MAPNOW = 1456")
# une base minimale : la quete 500 se fait dans une AUTRE zone que celle ou tu es
run("""
RL.AREA_TO_MAP = RL.AREA_TO_MAP or {}
RL.AREA_TO_MAP[47] = 1434        -- Hinterlands -> une autre carte
LibQuestieDB = {
  Quest = {
    GetAllIds = function() return {} end, Exists = function(id) return id == 500 end,
    name = function() return "Into The Scarlet Monastery" end,
    objectives = function() return { { { 7777 } } } end,
    finishedBy = function() return { { 7777 } } end,
  },
  Npc = { GetAllIds = function() return {} end, name = function() return "Herod" end,
          spawns = function() return { [47] = { { 61.4, 34.4 } } } end },
}
RL.questieReady = true; RL.OnQuestieReady()
RL.TrackerShow()
""")

print("=== UNE QUETE D'UNE AUTRE ZONE EST MAINTENANT CLIQUABLE ===")
spot = lua("(function() local s = RL.QuestAnywhere(500); return s and (s.map .. ' @ ' .. s.x .. ',' .. s.y) end)()")
ok("RouteLite sait ou se fait une quete hors de ta zone", spot == "1434 @ 61.4,34.4", str(spot))

run("""
ROW = nil
for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f._s and f._s.OnClick and f.text then ROW = f end end
ROW.onClick = nil
ROW.target = RL.QuestAnywhere(500)
ROW.text:SetText('|cffffd100[42] Into The Scarlet Monastery|r')
ROW._s.OnClick(ROW)
""")
m = lua("(function() local m = RL.ArrowManual(); return m and (tostring(m.l1) .. ' / carte ' .. tostring(m.map)) end)()")
ok("cliquer la ligne enregistre bien ta cible, meme dans une autre zone", m is not None and "Scarlet" in m and "1434" in m, str(m))
t = lua("(function() local t = RL.ArrowTarget(); return t and (tostring(t.l1) .. ' | ' .. tostring(t.l2) .. ' | travel=' .. tostring(t.travel)) end)()")
ok("   la fleche l'affiche et indique la zone, au lieu de rester sur le guide",
   t is not None and "Scarlet" in t and "travel=true" in t, str(t))

print()
print("=== TON CHOIX SURVIT AU CHANGEMENT DE ZONE ===")
run("MAPNOW = 1412"); fire("ZONE_CHANGED_NEW_AREA")
ok("traverser une zone en chemin n'efface plus ta cible", lua("RL.ArrowManual() ~= nil") == True)
run("MAPNOW = 1434; RL.ArrowRetarget()")
t2 = lua("(function() local t = RL.ArrowTarget(); return t and (tostring(t.l1) .. ' travel=' .. tostring(t.travel)) end)()")
ok("arrive dans la bonne zone, la fleche pointe vraiment la quete", t2 is not None and "travel=nil" in t2, str(t2))

print()
print("=== ET ON PEUT TOUJOURS RENDRE LA MAIN AU GUIDE ===")
run("RL.ArrowSkip()")
ok("Skip abandonne ta cible", lua("RL.ArrowManual()") is None)

import sys
sys.exit(summary())
