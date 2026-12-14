"""0.41.6: the full scan keeps a typical price (average of the cheapest quarter of the units listed) beside the cheapest."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
ok("typical: cheapest quarter of the units", lua("RL.MarketTypicalOf({ {315, 1}, {335, 3}, {348, 4}, {500, 100} })") == 452,
   lua("RL.MarketTypicalOf({ {315, 1}, {335, 3}, {348, 4}, {500, 100} })"))
# 1 at 315, 1497 at 335, 100 at 348, 400 at 350: 2000 units, the cheapest 500 -> 1 x 315 + 499 x 335
ok("one cheap unit does not set the price alone", lua("RL.MarketTypicalOf({ {350, 400}, {315, 1}, {348, 100}, {335, 1497} })") == 335)
ok("no rows: no typical", lua("RL.MarketTypicalOf({})") is None)
run("""
local realm = RL.MarketRealm(); realm.items = {}
RL.MarketRecord(2841, "Bronze Bar", 1, 315, 2000, nil, 335)
""")
ok("it is saved with the day", lua("RL.MarketRealm().items[2841]").endswith(",335"), lua("RL.MarketRealm().items[2841]"))
ok("and read back", lua("(RL.MarketTypical(2841))") == 335)
run("RL.MarketRecord(2841, 'Bronze Bar', 1, 320, 10)")
ok("a browse price later the same day keeps the typical", lua("(RL.MarketTypical(2841))") == 335 and lua("(RL.MarketPrice(2841))") == 320)
ok("old saved days (6 numbers) still read", lua("(function() RL.MarketRealm().items[1] = 'X|1|' .. RL.MarketDay() .. ',5,5,5,5,1'; return (RL.MarketPrice(1)) end)()") == 5
   and lua("RL.MarketTypical(1)") is None)
run("""
L = {}
local tip = { AddDoubleLine = function(_, a, b) L[#L + 1] = a .. '=' .. b end, AddLine = function() end, Show = function() end }
RL.HelperOn = function() return true end
RL.MarketTip(tip, 2841)
""")
ok("0.43: the tooltip no longer shows the typical price (AH tab only)", "typical" not in lua("table.concat(L, ',')"), lua("table.concat(L, ',')"))
run("RouteLiteDB.chartStyle = 'table'; W, V = RL.MarketChartOpen(2841)")
ok("the table has a Typical column", lua("V.head[4]:GetText()") == "Typical" and "MoneyFrame" in lua("V.slots[1].cells[4]:GetText()"))
ok("   0.54: the line under the name is low / high / avg / listed", "Avg" in lua("V.stats:GetText()"))
# a real full scan: 1 at 3s15, 1497 at 3s35, 400 at 3s50 -> cheapest 3s15, typical 3s35
run("""
RL.MarketRealm().items = {}
NOW = 86400 * 20000 + 3600
function time() return NOW end
REP = { [0] = { 315, 1 }, [1] = { 335 * 1497, 1497 }, [2] = { 350 * 400, 400 } }
C_AuctionHouse = { ReplicateItems = function() end, GetNumReplicateItems = function() return 3 end,
  GetReplicateItemInfo = function(i)
    local r = REP[i]; if not r then return nil end
    return 'Bronze Bar', 0, r[2], 1, true, 1, 0, 1, 1, r[1], 0, false, nil, 'x', nil, 0, 2841, true
  end }
""")
fire("AUCTION_HOUSE_SHOW")
run("RL.MarketScan()")
fire("REPLICATE_ITEM_LIST_UPDATE")
ok("a full scan keeps the cheapest", lua("(RL.MarketPrice(2841))") == 315, lua("(RL.MarketPrice(2841))"))
ok("   and the typical price", lua("(RL.MarketTypical(2841))") == 335, lua("(RL.MarketTypical(2841))"))
summary()
