"""0.40.4 (0.41.2: icons built by RouteLite): the AH price on tooltips uses the game's coin display (gold, silver and copper icons), on the right."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
NOW = 86400 * 20000; function time() return NOW end
function GetCoinTextureString(c) return "COINS(" .. c .. ")" end
RL.MarketRecord(2770, 'Copper Ore', 1, 150, 5, NOW - 86400 * 2); RL.MarketRecord(2770, nil, nil, 120, 5, NOW - 86400); RL.MarketRecord(2770, nil, nil, 150, 5)
L = {}; R = {}
TT = { AddLine = function(self, s) L[#L + 1] = s; R[#R + 1] = '' end,
       AddDoubleLine = function(self, a, b) L[#L + 1] = a; R[#R + 1] = b end, Show = function() end }
RL.MarketTip(TT, 2770)
""")
ok("the price is on the right, with the game's coin icons", "1|TInterface\\MoneyFrame\\UI-SilverIcon" in lua("R[1]") and "50|TInterface\\MoneyFrame\\UI-CopperIcon" in lua("R[1]"), lua("R[1]"))
ok("   'AH (today)' on the left", "AH" in clean(lua("L[1]")) and "today" in clean(lua("L[1]")))
ok("0.43: one line only (the week's range is in the AH tab)", lua("#L") == 1, lua("#L"))
run("GetCoinTextureString = nil; L = {}; R = {}; RL.MarketTip(TT, 2770)")
ok("0.41.2: the icons do not need the game's GetCoinTextureString", "SilverIcon" in lua("R[1]"))
summary()
