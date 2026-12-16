"""0.57.1: the Farm window counts loot and coin when the chat lines are secret (Forever), from the loot window and
your money; when the chat line can be read too, the same loot is counted once."""
from harness import *

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN")
run("""
TIME = 100; MONEY = 10000; GetMoney = function() return MONEY end
GetItemInfo = function(i) local id = tonumber(i) or tonumber(tostring(i):match('item:(%d+)'))
  if not id then return nil end
  return 'Item' .. id, '|Hitem:' .. id .. '|h[Item' .. id .. ']|h', 1, 1, 1, '', '', 20, '', 0, 50 end
LOOT = {}
GetNumLootItems = function() return #LOOT end
GetLootSlotLink = function(s) return LOOT[s] and LOOT[s].link end
GetLootSlotInfo = function(s) local l = LOOT[s]; return 'tex', l and l.name, l and l.n or 0, nil, 1 end
SECRET = {}; issecretvalue = function(v) return v == SECRET end
time = function() return 5000 end
""")
fire("PLAYER_ENTERING_WORLD")
run("RL.FarmNew(); RL.FarmStart()")

def loot_corpse(items, coin=0):
    run("LOOT = {}")
    for i, (iid, n) in enumerate(items):
        run(f"LOOT[{i+1}] = {{ link = '|Hitem:{iid}|h[Item{iid}]|h', n = {n} }}")
    fire("LOOT_READY", True)
    for i in range(len(items)):
        fire("LOOT_SLOT_CLEARED", i + 1)
    if coin:
        run(f"MONEY = MONEY + {coin}"); fire("PLAYER_MONEY")
    fire("LOOT_CLOSED")

# chat lines secret: loot window + money only
loot_corpse([(2589, 2), (4306, 1)], coin=123)
fire("CHAT_MSG_LOOT", lua("SECRET")); fire("CHAT_MSG_MONEY", lua("SECRET"))
ok("secret chat: items from the loot window count", lua("RL.FarmDB().s.count") == 3)
ok("secret chat: coin from your money counts", lua("RL.FarmDB().s.cash") == 123)
ok("the items are valued (vendor price x 3)", lua("RL.FarmDB().s.items") == 150)

# readable chat too: counted once
run("TIME = 200")
loot_corpse([(2589, 1)], coin=50)
fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:2589|h[Item2589]|h.")
fire("CHAT_MSG_MONEY", "You loot 50 Copper")
ok("readable chat after the window: item counted once", lua("RL.FarmDB().s.count") == 4)
ok("readable chat after the window: coin counted once", lua("RL.FarmDB().s.cash") == 173)

# chat first, then the window
run("TIME = 300")
fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:4306|h[Item4306]|hx3.")
loot_corpse([(4306, 3)])
ok("chat before the window: counted once", lua("RL.FarmDB().s.count") == 7)

# an item pushed by a quest (no loot window) still counts from chat
run("TIME = 400")
fire("CHAT_MSG_LOOT", "You receive item: |Hitem:999|h[Item999]|h.")
ok("item with no loot window counts from chat", lua("RL.FarmDB().s.count") == 8)

# two same drops far apart are two drops
run("TIME = 500"); loot_corpse([(2589, 1)])
run("TIME = 600"); fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:2589|h[Item2589]|h.")
ok("a chat line long after the window is a new drop", lua("RL.FarmDB().s.count") == 10)

# money not from looting does not count; money just after the window closes does (autoloot)
run("TIME = 700; MONEY = MONEY + 5000"); fire("PLAYER_MONEY")
ok("money from a vendor (no loot window) does not count", lua("RL.FarmDB().s.cash") == 173)
run("LOOT = {}"); fire("LOOT_READY"); fire("LOOT_CLOSED")
run("TIME = 701; MONEY = MONEY + 7"); fire("PLAYER_MONEY")
ok("coin arriving just after the window closes counts", lua("RL.FarmDB().s.cash") == 180)

# paused: nothing counts
run("RL.FarmPause(); TIME = 800")
loot_corpse([(2589, 1)], coin=10)
ok("paused session counts nothing", lua("RL.FarmDB().s.count") == 10 and lua("RL.FarmDB().s.cash") == 180)

# a secret slot link or count is skipped without an error
run("RL.FarmStart(); TIME = 900; GetLootSlotLink = function() return SECRET end")
run("ERR = nil; local ok, e = pcall(function() RL.FarmLootReady(); RL.FarmLootSlotCleared(1); RL.FarmLootSlotCleared(SECRET) end); ERR = not ok and tostring(e) or nil")
ok("secret loot slots are skipped without an error", lua("ERR") is None and lua("RL.FarmDB().s.count") == 10)
run("issecretvalue = nil")

# the Forever client has no global GetItemInfo: C_Item.GetItemInfo is used (BugSack: Farm.lua:107 call a nil value)
run("SAVED_GII = GetItemInfo; C_Item = C_Item or {}; C_Item.GetItemInfo = SAVED_GII; GetItemInfo = nil; RL.FarmStart(); TIME = 1000")
run("ERR = nil; local ok, e = pcall(function() RL.FarmLoot('|Hitem:3712|h[Turtle Meat]|h', 2) end); ERR = not ok and tostring(e) or nil")
ok("no global GetItemInfo: loot still counts, no error", lua("ERR") is None and lua("RL.FarmDB().s.count") == 12, lua("ERR"))
run("GetItemInfo = SAVED_GII")

# the Hero Book left RouteLite (it becomes a game of its own)
import os
ok("no Hero Book files in the addon", not any(f.startswith("Hero") for f in os.listdir(ADDON)) and not os.path.isdir(os.path.join(ADDON, "Media", "HeroBook")))
ok("no Hero Book row in the Menu", "Hero Book" not in open(os.path.join(ADDON, "Core.lua")).read().split("The Hero Book has left")[0])
run("OUT = {}; RL.Print = function(m) OUT[#OUT + 1] = tostring(m) end; SlashCmdList.ROUTELITE('book')")
ok("/rlite book says the Hero Book left", "game of its own" in (lua("table.concat(OUT, ' ')") or ""))
summary()
