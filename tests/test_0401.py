"""0.40.1: WoW Forever has the newer auction house (C_AuctionHouse). Loading no longer registers events the client
does not know; the full scan uses ReplicateItems (rows from 0); browse lists give prices too."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
NOW = 86400 * 20000 + 3600
function time() return NOW end
REP = {}
C_AuctionHouse = {
  ReplicateItems = function() ASKED = (ASKED or 0) + 1 end,
  GetNumReplicateItems = function() return #REP + 1 end,     -- rows 0..n-1
  GetReplicateItemInfo = function(i)
    local a = REP[i]
    if not a then return nil end
    return a[1], 0, a[2], a[3], true, 1, 0, 1, 1, a[4], 0, false, nil, "x", nil, 0, a[5], true
  end,
  GetBrowseResults = function() return BROWSE end,
}
REP[0] = { "Copper Ore", 20, 1, 1800, 2770 }
for i = 1, 1500 do REP[i] = { "Linen Cloth", 1, 1, 30 + i, 2589 } end
""")
ok("the newer auction house is seen", lua("RL.MarketModern()") is True)
ok("no full scan while the auction house is closed", lua("(RL.MarketCanScan())") is False)
fire("AUCTION_HOUSE_SHOW")
ok("open: a full scan can start", lua("(RL.MarketCanScan())") is True)
ok("the scan asks the game with ReplicateItems", lua("(RL.MarketScan())") is True and lua("ASKED") == 1)
fire("REPLICATE_ITEM_LIST_UPDATE")
ok("row 0 is read too", lua("(RL.MarketPrice(2770))") == 90, lua("(RL.MarketPrice(2770))"))
ok("1500 rows read in batches, cheapest kept", lua("(RL.MarketPrice(2589))") == 31)
ok("   the scan is over", lua("RL.MarketScanning()") is False)
ok("a second scan waits 15 minutes", lua("(RL.MarketCanScan())") is False and "15" in str(lua("select(2, RL.MarketCanScan())")) or "min" in str(lua("select(2, RL.MarketCanScan())")))
run("NOW = NOW + 16 * 60")
ok("   then it can run again", lua("(RL.MarketCanScan())") is True)
run("BROWSE = { { itemKey = { itemID = 2770, itemSuffix = 0 }, minPrice = 75, totalQuantity = 300 }, { itemKey = { itemID = 4000, itemSuffix = 5 }, minPrice = 9 } }")
fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ok("a browse list updates the price", lua("(RL.MarketPrice(2770))") == 75)
ok("   items with a random suffix are left out", lua("(RL.MarketPrice(4000))") is None)
fire("AUCTION_HOUSE_CLOSED")
ok("closed again: no scan", lua("(RL.MarketCanScan())") is False)
# loading in a client that refuses the old events does not stop the file
run("""
local real = CreateFrame
CreateFrame = function(...)
  local f = real(...)
  local reg = f.RegisterEvent
  f.RegisterEvent = function(self, e)
    if e == "AUCTION_ITEM_LIST_UPDATE" or e == "NEW_AUCTION_UPDATE" then error('Attempt to register unknown event "' .. e .. '"') end
    return reg(self, e)
  end
  return f
end
""")
src = open(os.path.join(ADDON, "Market.lua")).read()
run("LOADERR = nil; local chunk = loadstring(%r, 'Market.lua'); local ok, err = pcall(chunk, 'RouteLite', {}); LOADERR = not ok and tostring(err) or nil" % src)
ok("unknown auction events do not break loading", lua("LOADERR") is None, lua("LOADERR"))
ok("   the old events are not even asked for on the newer auction house",
   'if not RL.MarketModern() then\n  pcall(ev.RegisterEvent, ev, "AUCTION_ITEM_LIST_UPDATE")' in src)
summary()
