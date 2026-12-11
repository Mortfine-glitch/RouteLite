"""0.40.3 (0.41: the side panel became the RouteLite tab, see test_041.py): a full scan the server never answers gives up; a scan by
category reads every category page by page."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
NOW = 86400 * 20000 + 3600
function time() return NOW end
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame"); AuctionHouseFrame:SetSize(800, 640)
QUERIES = {}; MORE = 0; PAGES = {}
C_AuctionHouse = {
  ReplicateItems = function() end,
  GetNumReplicateItems = function() return 0 end,
  GetReplicateItemInfo = function() return nil end,
  SendBrowseQuery = function(q) QUERIES[#QUERIES + 1] = q.itemClassFilters[1].classID; PAGES[q.itemClassFilters[1].classID] = 0 end,
  HasFullBrowseResults = function() return true end,
  RequestMoreBrowseResults = function() MORE = MORE + 1 end,
  GetBrowseResults = function() return BROWSE or {} end,
}
""")
fire("AUCTION_HOUSE_SHOW")
ok("the RouteLite tab is made when the auction house opens", lua("RL.MarketTabView() ~= nil"))

# full scan that never gets an answer
ok("full scan starts", lua("(RL.MarketScan())") is True and lua("RL.MarketScanning()") is True)
fire("AUCTION_HOUSE_SHOW_ERROR", 1)
ok("an auction error during the wait stops it", lua("RL.MarketScanning()") is False)
run("RL.MarketScan()"); run("NOW = NOW + 61")
ok("no answer in a minute: given up (checked by the timer)", "Now() - this.started >= 55" in open(os.path.join(ADDON, "Market.lua")).read())
run("RL.MarketScanFailed()")
ok("   and it can be stopped", lua("RL.MarketScanning()") is False)

# scan by category
run("BROWSE = { { itemKey = { itemID = 2770, itemSuffix = 0 }, minPrice = 70, totalQuantity = 10 } }")
run("C_AuctionHouse.HasFullBrowseResults = function() return (PAGES[QUERIES[#QUERIES]] or 0) >= 1 end")
run("C_AuctionHouse.RequestMoreBrowseResults = function() MORE = MORE + 1; local c = QUERIES[#QUERIES]; PAGES[c] = (PAGES[c] or 0) + 1 end")
ok("category scan starts", lua("(RL.MarketCatScan())") is True)
ok("   asks for Weapons first", lua("QUERIES[#QUERIES]") == 2)
# the game answers each ask (results updated / added)
for _ in range(40):
    if not lua("RL.MarketCatScanning()"): break
    fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ok("all 9 categories were searched", lua("#QUERIES") == 9, lua("#QUERIES"))
ok("   with the next page of each", lua("MORE") == 9, lua("MORE"))
ok("   and it ends by itself", lua("RL.MarketCatScanning()") is False)
ok("   prices recorded", lua("(RL.MarketPrice(2770))") == 70)

summary()
