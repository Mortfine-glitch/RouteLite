"""0.49: Forever's rares and services (DonData; rares from ForeverDB.net): rare skulls on the world map with level,
respawn and loot, more in the rare alert, a "Rare mobs" category in Places of interest, and Forever's service places
(inns, flight masters, trainers...) where the quest data has none."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Human', 'Human', 1 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 10; UnitLevel = function() return LEVEL end""")
src = open(os.path.join(ADDON, "Data", "ForeverPlaces.lua")).read()
ok("ForeverDB's credit line is the first line of the data file", src.splitlines()[0].startswith("-- Data: ForeverDB.net (https://foreverdb.net)"))
ok("credits name the new file", "ForeverPlaces.lua" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
ok("a rare is read (Thuros Lightfingers 61, Elwynn)", lua("RL.FRare(61)[1]") == "Thuros Lightfingers")
ok("   its places are decoded (Elwynn 1429, 49.7 x 60.3)", lua("(function() local p = RL.FRarePoints(61)[1]; return p[1] == 1429 and p[2] == 49.7 and p[3] == 60.3 end)()") is True,
   lua("(function() local p = RL.FRarePoints(61)[1]; return p[1]..' '..p[2]..' '..p[3] end)()"))
lines = lua("table.concat(RL.FRareLines(61), '|')")
ok("   its tooltip: level, respawn, loot", "Level 11 rare" in lines and "Respawn 1.5 h to 2.5 h" in lines and "Fingerless Gloves" in lines, lines)
ok("rares are found by name", lua("RL.FRareByName('thuros lightfingers')") == 61)
pins = lua("(function() local n = 0 for _, d in ipairs(RL.QuestMapPins(1429)) do if d.kind == 'rare' then n = n + 1 end end return n end)()")
ok("the world map of Elwynn gets rare skulls", pins > 3, pins)
tip = lua("""(function() local o = {} for _, l in ipairs(RL.QuestMapTipLines({ { kind = 'rare', id = 61, npc = 61, title = 'Thuros Lightfingers' } })) do o[#o+1] = l.text end return table.concat(o, '|') end)()""")
ok("   hovering one shows the rare", "Thuros Lightfingers" in tip and "Level 11 rare" in tip, tip)
run("RL.HelperSet('rareMap', false)")
ok("   the helper turns them off", lua("(function() for _, d in ipairs(RL.QuestMapPins(1429)) do if d.kind == 'rare' then return false end end return true end)()") is True)
run("RL.HelperSet('rareMap', true)")
run("RL.RaresForget(); RL.RareAlert({ name = 'Thuros Lightfingers', kind = 'rare' })")
sub = clean(lua("RL.RareBox().sub:GetText()"))
ok("the rare alert adds the level and respawn from Forever's data", "Level 11" in sub and "Respawn" in sub, sub)
# Places of interest
run("DONE = false; RL.PlacesEnsure(function() DONE = true end)")
ok("Places of interest finished", lua("RL.PlacesReady()") is True)
ok("   it has a Rare mobs category", lua("RL.PlacesCount('rare')") > 300, lua("RL.PlacesCount('rare')"))
ok("   Forever's service places fill gaps", lua("RL.PlacesForeverAdded()") > 0, lua("RL.PlacesForeverAdded()"))
ok("   the Horde's own places are not given to the Alliance", lua("""(function() for _, cat in ipairs({'inn','flight'}) do
  for _, rec in ipairs(RL.PlacesNearest(cat) or {}) do if rec.map == 1411 and rec.x == 12.9 then return false end end end return true end)()""") is True)
ok("new files are ASCII", all(ord(c) < 128 for f in ("Data/ForeverPlaces.lua", "ForeverRares.lua") for c in open(os.path.join(ADDON, f)).read()))
import sys
sys.exit(summary())
