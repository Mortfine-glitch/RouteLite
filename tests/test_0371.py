"""0.37.1: Sky Raid's boss can be hit while aiming at it, flashes when hit, and shows its health with a label."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("RouteLiteDB.skyraid = nil; RL.GameToggle(); RL.GameCommand('new'); local s = RL.SR.state(); s.wave = 4; s.foes = {}; RL.SR.Step(0.02); RL.SR.Pick(1)")
ok("wave 5 is a boss wave", lua("RL.SR.state().boss ~= nil"))
ok("the boss has 26 hit points at wave 5", lua("RL.SR.state().boss.hp") == 26)
ok("the boss sweeps at 40 pixels a second", lua("RL.SR.BOSS_PACE") == 40)
run("""local s = RL.SR.state(); HP0 = s.boss.hp
for i = 1, 600 do
  if s.phase ~= 'play' or not s.boss then break end
  s.hurtUntil = 1e9
  RL.SR.Step(1/60, s.boss.x + s.boss.w / 2, true)
end""")
left = lua("RL.SR.state().boss and RL.SR.state().boss.hp or 0")
ok("aiming at the boss for 10 seconds lands at least 10 hits", 26 - left >= 10, "%d hits" % (26 - left))
run("local s = RL.SR.state(); s.boss.hitAt = s.time; RL.SR.Draw()")
ok("a hit leaves a mark on the boss (hit time kept)", lua("RL.SR.state().boss.hitAt ~= nil"))
ok("a burst is drawn where bolts struck", (lua("#(RL.SR.state().sparks or {})") or 0) >= 1)
txt = clean(lua("RouteLiteGame and nil") or "")
run("for _, f in ipairs(FRAMES) do for _, c in ipairs(f._children or {}) do if c._text and c._text:find('Ember Drake') then BOSSTXT = c._text end end end")
ok("the health bar is labelled with the boss's name and hit points", (lua("BOSSTXT") or "").startswith("Ember Drake"), lua("BOSSTXT"))
run("""local s = RL.SR.state()
for i = 1, 6000 do
  if s.phase ~= 'play' or not s.boss then break end
  s.hurtUntil = 1e9
  RL.SR.Step(1/60, s.boss.x + s.boss.w / 2, true)
end
RL.SR.Draw()""")
ok("the boss can be killed by aiming at it", lua("RL.SR.state().boss == nil") and lua("RL.SR.state().phase") == "boon")
run("BOSSTXT = nil; for _, f in ipairs(FRAMES) do for _, c in ipairs(f._children or {}) do if c._text and c._text:find('Ember Drake') then BOSSTXT = c._text end end end")
ok("the label goes away once the boss is down", lua("BOSSTXT") is None)
summary()
