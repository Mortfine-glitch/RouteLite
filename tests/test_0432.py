"""0.43.2 / 0.43.3: pressing Shift never asks the game to rebuild a tooltip (RefreshData broke the game's own tooltip
code: "Secret values are only allowed during untainted execution"). The Shift lines are added to the item tooltip
RouteLite priced, once."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""NOW = 86400 * 20000; function time() return NOW end
RL.MarketRecord(4338, 'Mageweave Cloth', 1, 346, 50, NOW)
GetItemInfo = function(id) if id == 4338 then return 'Mageweave Cloth', nil, 1, 35, 0, 'Trade Goods', 'Cloth', 20 end end
GetItemCount = function() return 21 end
SHIFT = false; IsShiftKeyDown = function() return SHIFT end
REFRESH = 0; L = {}
TIP = CreateFrame('Frame', 'TestTip'); TIP:Show()
TIP.RefreshData = function() REFRESH = REFRESH + 1 end
TIP.AddDoubleLine = function(_, a) L[#L + 1] = a end; TIP.AddLine = function(_, a) L[#L + 1] = a end""")
ok("a tooltip RouteLite never priced is left alone", lua("RL.MarketShiftRefresh(TIP)") is False)
run("RL.MarketTip(TIP, 4338)")
ok("priced, Shift up: one line", lua("#L") == 1)
run("SHIFT = true")
ok("Shift pressed: the lines are added", lua("RL.MarketShiftRefresh(TIP)") is True and lua("#L") == 3, lua("#L"))
ok("   only once", lua("RL.MarketShiftRefresh(TIP)") is False and lua("#L") == 3)
ok("the game is never asked to rebuild it", lua("REFRESH") == 0)
run("SHIFT = false; L = {}; RL.MarketTip(TIP, 4338); SHIFT = true; TIP:Hide()")
ok("a hidden tooltip gets nothing", lua("RL.MarketShiftRefresh(TIP)") is False)
src = open(os.path.join(ADDON, "Market.lua")).read()
ok("no RefreshData call left in Market.lua", "RefreshData(" not in src and "tip.RefreshData" not in src and "GameTooltip.RefreshData" not in src)
summary()
