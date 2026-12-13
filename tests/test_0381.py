"""0.38.1: XP per kill. Where do you want to quest? counts the XP of the mobs the quests have you kill (kill objectives,
and the kills a quest item's drop chance asks for), and Quests here shows them when you hover a quest."""
from harness import *
for f in ("Money.lua", "Kills.lua"):
    loader(open(os.path.join(ADDON, "Data", f)).read(), "Data/" + f, RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("LEVEL = 10; UnitLevel = function() return LEVEL end")
def pick(expr, n): run("PICK = %d" % n); return lua("(function() local r = {%s}; return r[PICK] end)()" % expr)

print("=== XP PER KILL ===")
ok("same level: 45 + 5 x level (level 10: 95)", lua("RL.MobXP(10, 10)") == 95)
ok("2 levels above: 10% more (105)", lua("RL.MobXP(12, 10)") == 105, lua("RL.MobXP(12, 10)"))
ok("10 levels above: capped at +20% (114)", lua("RL.MobXP(20, 10)") == 114, lua("RL.MobXP(20, 10)"))
ok("2 levels below: less (68)", lua("RL.MobXP(8, 10)") == 68, lua("RL.MobXP(8, 10)"))
ok("grey: nothing (level 4 at 10)", lua("RL.MobXP(4, 10)") == 0)
ok("grey level at 40 is 31", lua("RL.GreyLevel(40)") == 31)
ok("an elite gives twice as much", lua("RL.MobXP(10, 10, true)") == 190)
ok("level 60: no XP", lua("RL.MobXP(60, 60)") == 0)

print()
print("=== A QUEST'S KILLS ===")
run("LEVEL = 1")
ok("Kobold Camp Cleanup: 10 Kobold Vermin", pick("RL.QuestKills(7)", 2) == 10)
ok("   at level 1, 50 XP each: 500", pick("RL.QuestKills(7)", 1) == 500, pick("RL.QuestKills(7)", 1))
run("LEVEL = 4")
ok("a drop quest: 8 items at 80% = 10 kills", pick("RL.QuestKills(33)", 2) == 10, pick("RL.QuestKills(33)", 2))
ok("a quest with nothing to kill gives nil", lua("RL.QuestKills(783)") is None)
ok("a bad id does not break", lua("RL.QuestKills(nil)") is None)
run("LEVEL = 1; L = RL.QuestKillLines(7)")
ok("tooltip line names the mob, the level and the XP", lua("L[1]").startswith("Kill 10 ") and "(level 1-2)" in lua("L[1]") and "50 XP each, 500 XP" in lua("L[1]"), lua("L[1]"))
run("LEVEL = 4; L = RL.QuestKillLines(33)")
ok("a drop line says the chance and the kills", "80% drop" in lua("L[1]") and "about 10 kills" in lua("L[1]"), lua("L[1]"))
run("LEVEL = 30; L = RL.QuestKillLines(7)")
ok("grey mobs say so", "no XP (grey)" in lua("L[1]"), lua("L[1]"))
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()
ok("Kills.lua loads with the other data", toc.index("Data\\Money.lua") < toc.index("Data\\Kills.lua") < toc.index("Data\\Lib.lua"))
ok("Kills.lua is plain ASCII", all(b < 128 for b in open(os.path.join(ADDON, "Data", "Kills.lua"), "rb").read()))

print()
print("=== WHERE DO YOU WANT TO QUEST? ===")
run("""LEVEL = 1; UnitXP = function() return 0 end; UnitXPMax = function() return 400 end
RL.AvailIndexReady = function() return true end
RL.AvailGather = function() return { { e = { id = 7, lvl = 1, x = 50, y = 50 } }, { e = { id = 783, lvl = 1, x = 50, y = 50 } } } end
RouteLiteDB.killXP = false; RL.ZoneStatsReset(); A = RL.ZoneStats(1429)
RouteLiteDB.killXP = nil; RL.ZoneStatsReset(); B = RL.ZoneStats(1429)""")
ok("the zone counts the kills: 10 mobs, 500 XP", lua("B.kills") == 10 and lua("B.killXp") == 500, (lua("B.kills"), lua("B.killXp")))
ok("   for 1 quest", lua("B.killQuests") == 1)
ok("the XP shown (and the levels) include the kills", lua("B.simXp") == lua("A.simXp") + 500, (lua("A.simXp"), lua("B.simXp")))
ok("   more levels with them", lua("B.levels") > lua("A.levels"))
t = lua("RL.ZoneKillText(B)")
ok("tooltip text: quest XP, then the kills", "kills about 500 more (10 mobs for 1 quest)" in t, t)
run("RL.ZonesToggle()")
run("R = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteZones and f.tip and f.tip:find('kills about') then R = f end end")
ok("a zone line's tooltip has the kills", lua("R ~= nil"))

print()
print("=== QUESTS HERE ===")
run("""GameTooltip = GameTooltip or CreateFrame('Frame', 'GameTooltip')
TT = {}; GameTooltip.SetOwner = function() TT = {} end; GameTooltip.SetText = function(_, t) TT[#TT + 1] = t end
GameTooltip.AddLine = function(_, t) TT[#TT + 1] = t end; GameTooltip.Show = function() end
B = CreateFrame('Button'); """)
run("""pcall(RL.OnQuestieReady)
ROW = nil; for _, f in ipairs(FRAMES) do if f._parent == RL.AvailFrame() and f.xp and f._s and f._s.OnEnter then ROW = f; break end end""")
ok("each quest line of Quests here has a tooltip", lua("ROW ~= nil"))
run("ROW.questId = 7; ROW.questName = 'Kobold Camp Cleanup'; ROW._s.OnEnter(ROW)")
ok("   hovering a kill quest lists its mobs and XP", lua("TT[1]") == "Kobold Camp Cleanup" and lua("TT[2]").startswith("Kill 10"), lua("TT[2]"))
run("TT = {}; ROW.questId = 783; ROW._s.OnEnter(ROW)")
# 0.47.9: every quest line now has a tooltip (right-click to hide), but no kill lines for a quest with no kills
ok("   nothing for a quest with no kills", not any(str(lua("TT[%d]" % i) or "").startswith("Kill") for i in range(1, 6)), lua("#TT"))
summary()
