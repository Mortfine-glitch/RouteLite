"""0.41.3: items saved with an odd quality ("-1") or no name are read back: list, tooltip price, names later."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
local realm = RL.MarketRealm()
local d = RL.MarketDay()
realm.items = {}
realm.items[2771] = "|-1|" .. d .. ",500,500,500,500,40"
realm.items[12359] = "Thorium Bar|1|" .. d .. ",2000,2000,2000,2000,12"
realm.items[14457] = "|1|" .. d .. ",200,200,200,200,3"
RL.marketVersion = (RL.marketVersion or 0) + 1
""")
ok("an item saved with quality -1 has a price again", lua("(RL.MarketPrice(2771))") == 500)
ok("every saved item is in the list", lua("#RL.MarketViewData()") == 3)
ok("its quality is read as common", lua("(select(2, RL.MarketDecode(RouteLiteMarketDB.realms[RL.MarketRealmKey()].items[2771])))") == 1)
ok("a new record never writes a bad quality", "|1|" in lua("(function() RL.MarketRecord(999, 'X', -1, 50, 1); return RL.MarketRealm().items[999] end)()"))
run("""
GetItemInfo = function(id) if id == 14457 then return "Elixir of Shadow Power", nil, 2 end end
RL.marketVersion = RL.marketVersion + 1
""")
ok("a name the game knows is filled in", lua("(function() for _, it in ipairs(RL.MarketViewData()) do if it.id == 14457 then return it.name end end end)()") == "Elixir of Shadow Power")
ok("and kept in the saved prices", lua("RL.MarketRealm().items[14457]").startswith("Elixir of Shadow Power|2|"))
ok("an unknown one is still listed as item id", lua("(function() for _, it in ipairs(RL.MarketViewData()) do if it.id == 2771 then return it.name end end end)()") == "item 2771")
run("ASKED = {}; C_Item = C_Item or {}; C_Item.RequestLoadItemDataByID = function(id) ASKED[#ASKED + 1] = id end")
run("RL.MarketAskName(2771); RL.MarketAskName(2771)")
ok("a missing name is asked once", lua("#ASKED") == 1)
summary()
