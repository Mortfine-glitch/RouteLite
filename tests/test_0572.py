"""0.57.2: the Farm window shows its own amounts (gold, silver, copper), never the gold in your bags."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("TIME = 100; GetMoney = function() return 1070864 end; time = function() return 5000 end")
fire("PLAYER_ENTERING_WORLD")
run("RL.FarmNew(); RL.FarmStart(); RL.FarmDB().s.cash = 12345")
run("RL.FarmToggle()")
vals = [clean(r) for r in lua("(function() local t = {} for _, r in ipairs(RouteLiteFarm.rows) do t[#t + 1] = r.value._text or '' end return t end)()").values()]
ok("no line shows the gold in your bags", not any("1070864" in v for v in vals), vals)
ok("coin looted reads 1g 23s", any(v == "1g 23s" for v in vals), vals)
ok("quest gold with nothing reads 0c", any(v == "0c" for v in vals), vals)
summary()
