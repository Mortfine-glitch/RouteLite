"""0.41.1: the RouteLite tab says in chat when it can't be added, and /rlite market tab reports what it sees."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("OUT = {}; RL.Print = function(s) OUT[#OUT + 1] = s end")
run("RL.MarketTabDebug()")
ok("no auction house: the check says so", "AH window missing" in lua("table.concat(OUT, ' ')"))
run("""
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame"); AuctionHouseFrame:SetSize(800, 538)
AuctionHouseFrame.Tabs = { CreateFrame("Button", "BuyTab", AuctionHouseFrame) }
function AuctionHouseFrame:SetDisplayMode() end
C_AuctionHouse = { ReplicateItems = function() end }
local real = RL.MarketTabSetup
RL.MarketTabSetup = function() error("boom") end
""")
fire("AUCTION_HOUSE_SHOW")
ok("an error while adding the tab is said in chat", "could not be added" in lua("table.concat(OUT, ' ')") and "boom" in lua("table.concat(OUT, ' ')"))
run("OUT = {}")
src = open(os.path.join(ADDON, "MarketChart.lua")).read()
run("local f = loadstring(%r, 'MarketChart.lua'); f('RouteLite', RL)" % src)
run("RL.MarketTabDebug()")
txt = lua("table.concat(OUT, ' | ')")
ok("/rlite market tab makes the tab and reports it", "AH window found" in txt and "page shown true" in txt and "button shown" in txt, txt)
summary()
