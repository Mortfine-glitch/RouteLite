"""0.38: Where do you want to quest? shows what the quests of each zone are worth in gold: the coin they give and the
vendor value of their reward items, from built-in 1.12 data; the coin a quest window shows in game replaces it."""
from harness import *
loader(open(os.path.join(ADDON, "Data", "Money.lua")).read(), "Data/Money.lua", RL)
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
def pick(expr): return lua("(function() local r = {%s}; return r[PICK] end)()" % expr)

print("=== THE DATA ===")
ok("the reward table is loaded", lua("RL.DATA.MONEY ~= nil and RL.DATA.MONEY[7] ~= nil"))
run("PICK = 1"); C7 = pick("RL.QuestReward(7)")
ok("Kobold Camp Cleanup gives 25 copper", C7 == 25, C7)
run("PICK = 3"); ok("   and it is a known figure", pick("RL.QuestReward(7)") is True)
run("PICK = 2"); W9 = pick("RL.QuestReward(9)")
ok("The Killing Fields: the best reward item is worth something at a vendor", W9 > 0, W9)
run("PICK = 3")
ok("a quest that gives nothing is still known (A Threat Within)", pick("RL.QuestReward(783)") is True)
ok("a quest with no figure is not known", pick("RL.QuestReward(99999999)") is False)
ok("a bad id does not break", pick("RL.QuestReward(nil)") is False)
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()
ok("Money.lua loads after XP.lua and before Lib.lua", toc.index("Data\\XP.lua") < toc.index("Data\\Money.lua") < toc.index("Data\\Lib.lua"))
src = open(os.path.join(ADDON, "Data", "Money.lua"), "rb").read()
ok("Money.lua is plain ASCII", all(b < 128 for b in src))
ok("the credits name the source", "CMaNGOS Classic-DB" in " ".join(open(os.path.join(ADDON, "Data", "CREDITS.txt")).read().split()))

print()
print("=== GOLD TEXT ===")
for c, want in ((12, "12c"), (450, "5s"), (42000, "4.2g"), (123456, "12g"), (0, "0c")):
    ok("short %d -> %s" % (c, want), lua("RL.GoldShort(%d)" % c) == want, lua("RL.GoldShort(%d)" % c))
for c, want in ((42005, "4g 20s 5c"), (100, "1s"), (0, "0c"), (10000, "1g")):
    ok("full %d -> %s" % (c, want), lua("RL.GoldText(%d)" % c) == want, lua("RL.GoldText(%d)" % c))

print()
print("=== IN GAME, THE QUEST WINDOW'S COIN WINS ===")
run("LEVEL = 10; UnitLevel = function() return LEVEL end; GetQuestID = function() return 7 end; GetRewardMoney = function() return 40 end")
fire("QUEST_DETAIL")
run("PICK = 1"); ok("the coin shown when the quest is offered is recorded", pick("RL.QuestReward(7)") == 40)
run("GetQuestID = function() return 99999999 end; GetRewardMoney = function() return 300 end")
fire("QUEST_COMPLETE")
run("PICK = 3"); ok("a quest unknown to the data becomes known at turn-in", pick("RL.QuestReward(99999999)") is True)
run("LEVEL = 60; GetQuestID = function() return 7 end; GetRewardMoney = function() return 9999 end")
fire("QUEST_DETAIL")
run("PICK = 1"); ok("at level 60 (money in place of XP) nothing is recorded", pick("RL.QuestReward(7)") == 40)
run("LEVEL = 10; issecretvalue = function(v) return v == 777 end; GetRewardMoney = function() return 777 end")
fire("QUEST_DETAIL")
ok("a secret value is never kept", pick("RL.QuestReward(7)") == 40)
run("issecretvalue = nil; GetRewardMoney = function() error('boom') end")
fire("QUEST_DETAIL")
ok("an error from the game does not spread", pick("RL.QuestReward(7)") == 40)

print()
print("=== THE ZONE LIST ===")
run("""RouteLiteDB.questMoney = nil
RL.AvailIndexReady = function() return true end
RL.AvailGather = function() return {
  { e = { id = 7, lvl = 2, x = 50, y = 50 } }, { e = { id = 12, lvl = 10, x = 51, y = 50 } },
  { e = { id = 9, lvl = 10, x = 50, y = 52 } }, { e = { id = 99999999, lvl = 10, x = 50, y = 50 } } } end
RL.ZoneStatsReset(); ST = RL.ZoneStats(1411)""")
COIN = lua("RL.DATA.MONEY[7][1] + RL.DATA.MONEY[12][1] + RL.DATA.MONEY[9][1]")
ok("the zone adds up the coin of its quests", lua("ST.coin") == COIN, (lua("ST.coin"), COIN))
ok("   and the items' vendor value", lua("ST.worth") == lua("RL.DATA.MONEY[7][2] + RL.DATA.MONEY[12][2] + RL.DATA.MONEY[9][2]"))
ok("   one quest has no figure", lua("ST.unpriced") == 1)
tip = lua("RL.ZoneGoldText(ST)")
ok("the tooltip says coin, items and the quest with no figure", "in coin" in tip and "vendor price" in tip and "1 quest with no known figure" in tip, tip)
run("RL.ZonesToggle()")
run("R = nil; for _, f in ipairs(FRAMES) do if f._parent == RouteLiteZones and f.tip and f.tip:find('Quest rewards') then R = f end end")
ok("0.38.2: the gold is in the zone's tooltip", lua("R ~= nil"))
ok("   and no longer on the line itself", not lua("R.right._text:find('[0-9][gsc]|r')"), lua("R.right._text"))
hint = lua("RouteLiteZones.hint._text")
ok("the bottom text is back to q and estimates", "q = quests you can do" in hint and "g = gold" not in hint)
run("RouteLiteDB.showGold = false; RL.ZonesRefresh()")
ok("gold can be left out of the tooltip too (showGold = false)", not (lua("R.tip") or "").count("Quest rewards"))
run("RouteLiteDB.showGold = nil")
summary()
