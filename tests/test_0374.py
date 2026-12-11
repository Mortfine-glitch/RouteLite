"""0.37.4: the Farm window never registers the combat log (forbidden on the Forever client) and never reads secret values."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("REGS = {}; for _, f in ipairs(FRAMES) do for e in pairs(f._ev or {}) do REGS[e] = true end end")
ok("no RouteLite frame registers COMBAT_LOG_EVENT_UNFILTERED", lua("REGS.COMBAT_LOG_EVENT_UNFILTERED") is None)
ok("kills come from UNIT_DIED and UNIT_COMBAT", lua("REGS.UNIT_DIED") == True and lua("REGS.UNIT_COMBAT") == True)
srcs = "".join(open(os.path.join(ADDON, f)).read() for f in os.listdir(ADDON) if f.endswith(".lua"))
ok("no file calls CombatLogGetCurrentEventInfo", "CombatLogGetCurrentEventInfo" not in srcs)

run("time = function() return 5000 end; RL.FarmNew(); RL.FarmStart()")
run("UNITS = { target = 'Creature-0-1-2-3-299-AA' }; UnitGUID = function(u) return UNITS[u] end; "
    "UnitThreatSituation = function(_, u) return UNITS[u] and 1 or nil end")
fire("UNIT_COMBAT", "target", "WOUND")
fire("UNIT_DIED", "Creature-0-1-2-3-299-AA")
ok("a creature that fought you counts as a kill", lua("RL.FarmDB().s.mobs") == 1)
fire("UNIT_DIED", "Creature-0-1-2-3-299-BB")
ok("a creature that never fought you does not", lua("RL.FarmDB().s.mobs") == 1)
fire("UNIT_DIED", "Player-1-00000001")
ok("a player's death does not", lua("RL.FarmDB().s.mobs") == 1)

run("SECRET = {}; issecretvalue = function(v) return v == SECRET end")
run("ERR = nil; local ok, e = pcall(function() RL.FarmParseLoot(SECRET); RL.FarmParseMoney(SECRET) end); ERR = not ok and tostring(e) or nil")
ok("a secret chat line is skipped without an error", lua("ERR") is None)
run("IsInInstance = function() return true, 'party' end")
fire("UNIT_DIED", lua("SECRET"))
ok("in a dungeon, a death with a secret GUID still counts", lua("RL.FarmDB().s.mobs") == 2)
run("IsInInstance = function() return false, 'none' end; issecretvalue = nil")
summary()
