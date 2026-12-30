"""0.36: the Farm and gold window (session, loot valued with Auctionator, coin, quest gold, instances per hour)."""
from harness import *

def pick(n, expr):
    run("PICK = { %s }" % expr)
    return lua("PICK[%d]" % n)

fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

run("""
T = 1000000
time = function() return T end
ITEMS = {
  [2589] = { 'Linen Cloth', 1, 13 },
  [4306] = { 'Silk Cloth', 1, 150 },
  [2934] = { 'Ruined Leather Scraps', 0, 3 },
  [7909] = { 'Aquamarine', 2, 750 },
  [1404] = { 'Tidal Charm', 3, 4000 },
}
function LINK(id) return '|cffffffff|Hitem:' .. id .. '::::::::|h[' .. ITEMS[id][1] .. ']|h|r' end
GetItemInfo = function(item)
  local id = tonumber(item) or tonumber(tostring(item):match('item:(%d+)'))
  local d = id and ITEMS[id]
  if not d or (HIDDEN and HIDDEN[id]) then return nil end
  return d[1], LINK(id), d[2], 20, 0, 'Trade Goods', 'Cloth', 20, '', 0, d[3]
end
AH = { [2589] = 40, [4306] = 1200, [7909] = 25000, [2934] = 999 }
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id) CALLER = caller; return AH[id] end } } }
""")

print("=== PRICES ===")
ok("Auctionator is seen (API v1)", lua("RL.FarmAuctionator()") == "api")
ok("an item with an auction price uses it", pick(1, "RL.FarmPrice(LINK(4306))") == 1200 and pick(2, "RL.FarmPrice(LINK(4306))") == "ah")
ok("   and names RouteLite as the caller", lua("CALLER") == "RouteLite")
ok("no auction price: the vendor price", pick(1, "RL.FarmPrice(LINK(1404))") == 4000 and pick(2, "RL.FarmPrice(LINK(1404))") == "vendor")
ok("a grey item is always worth its vendor price", pick(1, "RL.FarmPrice(LINK(2934))") == 3)
run("RL.FarmSetPrices('vendor')")
ok("'vendor only' ignores Auctionator", pick(1, "RL.FarmPrice(LINK(4306))") == 150)
run("RL.FarmSetPrices('ah')")
run("Auctionator = nil; Atr_GetAuctionPrice = function(name) return name == 'Silk Cloth' and 1111 or nil end")
ok("the old Classic Auctionator (Atr_GetAuctionPrice) works too", lua("RL.FarmAuctionator()") == "legacy" and pick(1, "RL.FarmPrice(LINK(4306))") == 1111)
run("Atr_GetAuctionPrice = nil")
ok("without Auctionator: vendor price", lua("RL.FarmAuctionator()") is None and pick(1, "RL.FarmPrice(LINK(4306))") == 150)
run("Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() error('boom') end, GetAuctionPriceByItemID = function(c, id) return AH[id] end } } }")
ok("an Auctionator error falls back to the next way", pick(1, "RL.FarmPrice(LINK(4306))") == 1200)

print()
print("=== CHAT LINES ===")
run("L1, N1 = RL.FarmParseLoot('You receive loot: ' .. LINK(2589) .. 'x4.')")
ok("'You receive loot: [Linen Cloth]x4.'", lua("N1") == 4 and "2589" in lua("L1"))
run("L2, N2 = RL.FarmParseLoot('You receive loot: ' .. LINK(7909) .. '.')")
ok("'You receive loot: [Aquamarine].'", lua("N2") == 1 and "7909" in lua("L2"))
ok("someone else's loot is not yours", lua("RL.FarmParseLoot('Bob receives loot: ' .. LINK(7909) .. '.')") is None)
ok("coin: 1 Gold, 2 Silver, 3 Copper", lua("RL.FarmParseMoney('You loot 1 Gold, 2 Silver, 3 Copper')") == 10203)
ok("coin: a share of 45 Copper", lua("RL.FarmParseMoney('Your share of the loot is 45 Copper.')") == 45)
ok("money text 12g 40s", clean(lua("RL.FarmMoney(124000)")) == "12g 40s")
ok("money text under a gold shows copper", clean(lua("RL.FarmMoney(345)")) == "3s 45c")

print()
print("=== THE SESSION ===")
fire("CHAT_MSG_LOOT", "You receive loot: " + lua("LINK(2589)") + "x4.")
ok("nothing counts before Start", lua("RL.FarmDB().s.count") == 0)
run("RL.FarmStart()")
fire("CHAT_MSG_LOOT", "You receive loot: " + lua("LINK(2589)") + "x4.")
fire("CHAT_MSG_LOOT", "You receive loot: " + lua("LINK(7909)") + ".")
fire("CHAT_MSG_LOOT", "You receive loot: " + lua("LINK(2934)") + "x2.")
fire("CHAT_MSG_MONEY", "You loot 2 Silver, 10 Copper")
fire("QUEST_TURNED_IN", 123, 450, 5000)
s = "RL.FarmDB().s"
ok("items looted: 7", lua(s + ".count") == 7)
ok("items worth: 4x40 + 25000 + 2x3", lua(s + ".items") == 160 + 25000 + 6, lua(s + ".items"))
ok("   by quality (uncommon 25000)", lua(s + ".byQ[2]") == 25000)
ok("coin looted", lua(s + ".cash") == 210)
ok("quest gold", lua(s + ".quest") == 5000)
ok("total", lua("RL.FarmTotal()") == 25166 + 210 + 5000)
run("T = T + 1800")
ok("gold per hour after 30 minutes is twice the total", lua("RL.FarmPerHour(RL.FarmTotal())") == 2 * (25166 + 210 + 5000))
top = lua("RL.FarmTop(8)")
ok("best loot first: Aquamarine", top[1].name == "Aquamarine" and top[1].src == "ah")
run("RL.FarmPause(); T = T + 600")
ok("paused: the clock stops", lua("RL.FarmElapsed()") == 1800)
fire("CHAT_MSG_MONEY", "You loot 9 Gold")
ok("   and coin is not counted", lua(s + ".cash") == 210)
run("RL.FarmStart(); T = T + 60")
ok("resumed: the clock goes on", lua("RL.FarmElapsed()") == 1860)

print()
print("=== AN ITEM NOT LOADED YET ===")
run("HIDDEN = { [1404] = true }")
fire("CHAT_MSG_LOOT", "You receive loot: " + lua("LINK(1404)") + ".")
ok("waits instead of being lost", lua("#" + s + ".pending") == 1 and lua(s + ".count") == 7)
run("HIDDEN = nil")
fire("GET_ITEM_INFO_RECEIVED", 1404)
ok("counted once the game knows it", lua("#" + s + ".pending") == 0 and lua(s + ".count") == 8)

print()
print("=== PRICES CHANGE ===")
run("RL.FarmSetPrices('vendor')")
ok("switching to vendor values every item again", lua(s + ".items") == 4 * 13 + 750 + 6 + 4000, lua(s + ".items"))
run("RL.FarmSetPrices('ah')")
ok("   and back", lua(s + ".items") == 160 + 25000 + 6 + 4000, lua(s + ".items"))

print()
print("=== KILLS ===")
run("UnitGUID = function(u) if u == 'player' then return 'Player-1-ME' end return nil end")
run("RL.FarmCombatLog('SWING_DAMAGE', 'Player-1-ME', 'Creature-0-1-2-3-100-A')")
run("RL.FarmCombatLog('UNIT_DIED', nil, 'Creature-0-1-2-3-100-A')")
run("RL.FarmCombatLog('UNIT_DIED', nil, 'Creature-0-1-2-3-100-B')")
run("RL.FarmCombatLog('SWING_DAMAGE', 'Player-1-OTHER', 'Creature-0-1-2-3-100-C')")
run("RL.FarmCombatLog('UNIT_DIED', nil, 'Creature-0-1-2-3-100-C')")
ok("only the creatures you hurt count", lua(s + ".mobs") == 1)

print()
print("=== INSTANCES: 5 PER HOUR ===")
run("T = 2000000; RouteLiteDB.farm.inst = {}")
run("RL.FarmEnterInstance('The Deadmines'); T = T + 300; RL.FarmEnterInstance('The Deadmines')")
ok("entering the same instance again counts once", pick(1, "RL.FarmInstances()") == 1)
fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
run("T = T + 60; RL.FarmEnterInstance('The Deadmines')")
ok("after a reset it counts again", pick(1, "RL.FarmInstances()") == 2)
for i in range(3):
    run("RL.FarmReset('The Deadmines'); T = T + 60; RL.FarmEnterInstance('The Deadmines')")
ok("five in the hour", pick(1, "RL.FarmInstances()") == 5)
ok("a slot frees one hour after the first entry", pick(3, "RL.FarmInstances()") == 3600 - 300 - 60 - 180, pick(3, "RL.FarmInstances()"))
run("T = T + 3600")
ok("an hour later: the hour is empty, the day still counts them",
   pick(1, "RL.FarmInstances()") == 0 and pick(2, "RL.FarmInstances()") == 5)
run("T = T + 86400")
ok("a day later they are forgotten", pick(2, "RL.FarmInstances()") == 0 and lua("#RouteLiteDB.farm.inst") == 0)
run("IsInInstance = function() return true, 'party' end; GetInstanceInfo = function() return 'Shadowfang Keep' end")
fire("PLAYER_ENTERING_WORLD")
ok("entering a dungeon is noticed", pick(1, "RL.FarmInstances()") == 1)
run("IsInInstance = function() return false, 'none' end")

print()
print("=== THE WINDOW ===")
run("SlashCmdList.ROUTELITE('farm full')")
ok("/rlite farm full opens the window", lua("RouteLiteFarm ~= nil and RouteLiteFarm:IsShown()") == True)
texts = [clean(lua("RouteLiteFarm.rows[%d].label._text" % i)) + " = " + clean(lua("RouteLiteFarm.rows[%d].value._text" % i)) for i in range(1, 18)]
ok("Total shown", any(t.startswith("Total = ") for t in texts), texts)
ok("Instances this hour shown", any(t.startswith("Instances this hour = 1 of 5") for t in texts), texts)
ok("best loot line shows the AH mark", "AH" in clean(lua("RouteLiteFarm.top[1].value._text")))
ok("Start button reads Pause while running", lua("RouteLiteFarm.startBtn:GetText()") == "Pause")
ok("status says Auctionator found", "Auctionator found" in clean(lua("RouteLiteFarm.status._text")))
run("RouteLiteFarm.priceBtn._s.OnClick(RouteLiteFarm.priceBtn)")
ok("price button switches to vendor only", lua("RL.FarmPriceMode()") == "vendor" and "vendor only" in lua("RouteLiteFarm.priceBtn:GetText()"))
run("RouteLiteFarm.priceBtn._s.OnClick(RouteLiteFarm.priceBtn)")
run("RouteLiteFarm.newBtn._s.OnClick(RouteLiteFarm.newBtn)")
ok("New empties the session", lua(s + ".count") == 0 and lua("RL.FarmElapsed()") == 0)
ok("   and the button reads Start", lua("RouteLiteFarm.startBtn:GetText()") == "Start")
ok("   but the instance counts stay", pick(1, "RL.FarmInstances()") == 1)
run("PRINTED = {}; SlashCmdList.ROUTELITE('farm report')")
ok("/rlite farm report prints the lines", any("Gold per hour" in clean(p) for p in lua("PRINTED").values()))
src = open(os.path.join(ADDON, "Farm.lua")).read()
ok("Farm.lua is plain ASCII", all(ord(c) < 128 for c in src))
ok("the Menu has a Farm and gold button", "Farm and gold" in open(os.path.join(ADDON, "Core.lua")).read())

summary()
