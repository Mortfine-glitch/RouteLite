"""0.57.2: the Farm window shows its own amounts (gold, silver, copper), never the gold in your bags."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("TIME = 100; GetMoney = function() return 1070864 end; time = function() return 5000 end")
fire("PLAYER_ENTERING_WORLD")
run("RL.FarmNew(); RL.FarmStart(); RL.FarmDB().s.cash = 12345")
run("RL.FarmWindowToggle()")
vals = [clean(r) for r in lua("(function() local t = {} for _, r in ipairs(RouteLiteFarm.rows) do t[#t + 1] = r.value._text or '' end return t end)()").values()]
ok("no line shows the gold in your bags", not any("1070864" in v for v in vals), vals)
ok("coin looted reads 1g 23s", any(v == "1g 23s" for v in vals), vals)
ok("quest gold with nothing reads 0c", any(v == "0c" for v in vals), vals)

# Jacob picked B: a one-line bar with pause/resume and new session
run("RL.FarmDB().s.mobs = 3; RL.FarmToggle()")
ok("Menu > Farm and gold / /rlite farm opens the bar", lua("RouteLiteFarmBar ~= nil and RouteLiteFarmBar:IsShown()") == True)
txt = clean(lua("RouteLiteFarmBar.text._text"))
ok("the bar shows gold per hour, gold earned, kills and time", "/h" in txt and "1g 23s" in txt and "3 kills" in txt and "00:00" in txt, txt)
ok("the pause button shows pause while running", "PauseButton" in lua("RouteLiteFarmBar.pauseBtn.icon._tex or RouteLiteFarmBar.pauseBtn.icon:GetTexture() or ''"))
run("time = function() return 5100 end; RouteLiteFarmBar.pauseBtn._s.OnClick(RouteLiteFarmBar.pauseBtn)")
ok("pause button pauses", lua("RL.FarmRunning()") == False and "paused" in clean(lua("RouteLiteFarmBar.text._text")))
ok("   and then shows play", "PlayButton" in lua("RouteLiteFarmBar.pauseBtn.icon._tex or RouteLiteFarmBar.pauseBtn.icon:GetTexture() or ''"))
run("RouteLiteFarmBar.pauseBtn._s.OnClick(RouteLiteFarmBar.pauseBtn)")
ok("play button resumes", lua("RL.FarmRunning()") == True)
run("ASKED = nil; RL.Confirm = function(text, yes, fn) ASKED = { text, yes, fn } end")
run("RouteLiteFarmBar.resetBtn._s.OnClick(RouteLiteFarmBar.resetBtn)")
ok("new session asks first", lua("ASKED ~= nil") == True and lua("RL.FarmDB().s.cash") == 12345)
run("ASKED[3]()")
ok("   and empties the counts once you say yes", lua("RL.FarmDB().s.cash") == 0 and lua("RL.FarmDB().s.mobs") == 0)
run("RouteLiteFarm:Hide(); RouteLiteFarmBar._s.OnClick(RouteLiteFarmBar)")
ok("clicking the bar opens the full window", lua("RouteLiteFarm:IsShown()") == True)
run("RouteLiteFarmBar.closeBtn._s.OnClick(RouteLiteFarmBar.closeBtn)")
ok("x hides the bar", lua("RouteLiteFarmBar:IsShown()") == False)
summary()
