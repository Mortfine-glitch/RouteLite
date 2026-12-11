"""0.41: in Thunder Bluff, the Thunder Bluff trainers come before Mulgore's, however big the game says the city is."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
MAPNOW = 1456
RL.TrainerListEnsure = function() return {
  { id = 3062, name = 'Meela Dawnstrider', map = 1412, x = 44.6, y = 76.6 },
  { id = 3030, name = 'Siln Skychaser', map = 1456, x = 22.8, y = 21.1 } } end
RL.IsOtherStartZone = function() return false end
RL.PlayerPos = function() return 0.401, 0.519 end
RL.MapSize = function() return 9000, 9000 end      -- a map size far too big: walking would look longer than the trip
""")
run("T = RL.NearestTrainers(2)")
ok("the trainer in Thunder Bluff comes first", lua("T[1].name") == "Siln Skychaser" and lua("T[1].kind") == "here")
ok("   Mulgore's after it", lua("T[2].name") == "Meela Dawnstrider")
run("MAPNOW = 1413")
run("T = RL.NearestTrainers(2)")
ok("from the Barrens both are trips, ranked by the trip", lua("T[1].kind") == "trip")
summary()
