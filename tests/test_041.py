"""0.41: the RouteLite tab at the bottom of the auction house (scans, item list, chart), the charts window, coins
everywhere, export up to 6000 items, and the Settings window (Menu cut down to the windows)."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
NOW = 86400 * 20000 + 3600
function time() return NOW end
function GetCoinTextureString(c) return "C" .. c end
for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end
RL.MarketRecord(2589, 'Linen Cloth', 1, 30, 200)
RL.MarketRecord(14047, 'Runecloth', 1, 900, 20, NOW - 86400); RL.MarketRecord(14047, nil, nil, 1800, 25)
AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame"); AuctionHouseFrame:SetSize(800, 538)
BUY = CreateFrame("Button", "BuyTab", AuctionHouseFrame); AuctionHouseFrame.Tabs = { BUY }
MODES = {}
function AuctionHouseFrame:SetDisplayMode(m) MODES[#MODES + 1] = m; for _, fn in ipairs(HOOKS or {}) do fn(self, m) end end
function AuctionHouseFrame:SetTitle(t) self.title = t end
HOOKS = {}
function hooksecurefunc(t, name, fn) if t == AuctionHouseFrame and name == 'SetDisplayMode' then HOOKS[#HOOKS + 1] = fn end end
C_AuctionHouse = { ReplicateItems = function() end, SendBrowseQuery = function() end }
""")
fire("AUCTION_HOUSE_SHOW")
ok("a RouteLite tab is added after the auction house's own tabs",
   lua("RouteLiteAHTab ~= nil") and lua("(select(2, RouteLiteAHTabHolder:GetPoint())) == BuyTab and RouteLiteAHTab:GetParent() == RouteLiteAHTabHolder") and lua("RouteLiteAHTab:GetText()") == "RouteLite")
ok("   its page is hidden at first", lua("RouteLiteAHTabFrame:IsShown()") is False)
run("RouteLiteAHTab._s.OnClick(RouteLiteAHTab)")
ok("clicking it shows RouteLite's page", lua("RouteLiteAHTabFrame:IsShown()") is True)
ok("   and clears the game's own display", lua("#MODES[#MODES]") == 0 and lua("AuctionHouseFrame.title") == "RouteLite Market")
run("V = RL.MarketTabView()")
ok("the page has one Scan button and Export", lua("V.scan ~= nil and V.export ~= nil"))
ok("   and the item count", "3 items" in clean(lua("V.status:GetText()")))
names = [clean(lua("V.rows[%d].text:GetText()" % i)) for i in range(1, 4)]
ok("the list shows every item, A-Z", names == ["Copper Ore", "Linen Cloth", "Runecloth"], names)
ok("   with its price in coin columns", lua("V.rows[1].cs:GetText()") == "1" + chr(124) + "TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0" + chr(124) + "t" and lua("V.rows[1].cg:GetText()") == "" and lua("V.rows[1].cc:GetText()") == "", lua("V.rows[1].cs:GetText()"))
run("V.edit:SetText('rune'); V.edit._s.OnTextChanged(V.edit)")
ok("search narrows the list", clean(lua("V.rows[1].text:GetText()")) == "Runecloth" and lua("V.rows[2].text:GetText()") == "")
run("V.edit:SetText(''); V.edit._s.OnTextChanged(V.edit); RL.MarketViewSort(V, 'moves')")
ok("'Moves' puts the biggest change first (0.54: items with too little data go after)", clean(lua("V.rows[1].text:GetText()")) == "Copper Ore")
ok("   an item with 2 days says new, not +100%", "new" in clean(lua("(function() for i = 1, 3 do if V.rows[i].id == 14047 then return V.rows[i].pct:GetText() end end end)()")))
run("for i = 1, 3 do if clean and false then end end")
run("RouteLiteDB.chartStyle = 'table'; for i = 1, 3 do if V.rows[i].id == 2770 then V.rows[i]._s.OnClick(V.rows[i]) end end")
ok("clicking an item draws its chart", "Copper Ore" in clean(lua("V.name:GetText()")))
ok("   seven days in the table", lua("V.slots[7].cells[1]:GetText()") != "" and lua("V.slots[1].cells[1]:GetText()") != "")
ok("   price falling: the last day's change is red", "e07a6a" in lua("V.slots[7].cells[5]:GetText()"), lua("V.slots[7].cells[5]:GetText()"))
ok("   with the price and change", "SilverIcon" in lua("V.price:GetText()") and "-37.5%" in clean(lua("V.change:GetText()")), lua("V.change:GetText()"))
ok("   the week's low and high", "1|TInterface" in lua("V.stats:GetText()") and "60|TInterface" in lua("V.stats:GetText()"), lua("V.stats:GetText()"))
ok("   prices in coins in the table", "MoneyFrame" in lua("V.slots[1].cells[3]:GetText()"))
ok("   the list row has its week's change", "-38%" in clean(lua("(function() for i = 1, 3 do if V.rows[i].id == 2770 then return V.rows[i].pct:GetText() end end end)()")))
run("TIPS = {}; GameTooltip.AddDoubleLine = function(self, a, b) TIPS[#TIPS + 1] = a .. '=' .. b end; V.slots[7].hit._s.OnEnter(V.slots[7].hit)")
ok("hovering a day shows first / high / low / last / listed", "Last=1|TInterface" in lua("table.concat(TIPS, ',')") and "Listed=50" in lua("table.concat(TIPS, ',')"))
run("AuctionHouseFrame:SetDisplayMode({ 'Buy' })")
ok("clicking Buy again hides RouteLite's page", lua("RouteLiteAHTabFrame:IsShown()") is False)
run("RouteLiteAHTab._s.OnClick(RouteLiteAHTab)")
ok("RouteLite's page is opaque and on top", lua("RouteLiteAHTabFrame.bg._col[4]") == 1 and lua("RouteLiteAHTabFrame:GetFrameLevel()") >= 60)
run("for _, fn in ipairs(BuyTab._hooks.OnClick or {}) do fn(BuyTab) end")
ok("   and the Buy tab's own click hides it too", lua("RouteLiteAHTabFrame:IsShown()") is False)

# categories
run("GetItemInfoInstant = function(id) if id == 2770 then return id, 'Trade Goods', 'Metal & Stone', '', 0, 7, 7 elseif id == 2589 then return id, 'Trade Goods', 'Cloth', '', 0, 7, 5 end return id, 'Misc', 'Junk', '', 0, 15, 0 end")
run("RL.MarketRecord(2770, nil, nil, 100, 50)")
run("RouteLiteAHTab._s.OnClick(RouteLiteAHTab); V.edit:SetText(''); V.edit._s.OnTextChanged(V.edit); RL.MarketViewSort(V, 'name')")
run("M = RL.MarketCatMenu(V)")
ok("the category list opens under its button", lua("M:IsShown()") and "Metal and Stone" in lua("M.rows[7].text:GetText()"))
run("M.rows[7]._s.OnClick(M.rows[7])")
names = [clean(lua("V.rows[%d].text:GetText()" % i)) for i in range(1, 4)]
ok("Metal and Stone shows only ore and bars", names == ["Copper Ore", "", ""], names)
ok("   the button says which", "Metal and Stone" in lua("V.catBtn:GetText()"))
run("M = RL.MarketCatMenu(V); M.rows[1]._s.OnClick(M.rows[1])")
ok("All items again: all three", clean(lua("V.rows[3].text:GetText()")) == "Runecloth")
run("RL.MarketRecord(99999, 'New Thing', 1, 5, 1)")
run("V.edit._s.OnTextChanged(V.edit)")
ok("a new price shows in the list at once (the list no longer stops at its first count)", "4 of 4 items" in clean(lua("V.count:GetText()")), lua("V.count:GetText()"))

# window of its own
run("W, WV = RL.MarketChartOpen(14047)")
ok("the charts window opens on the item asked", lua("W:IsShown()") and "Runecloth" in clean(lua("WV.name:GetText()")))
ok("   two days: two lines in the table", lua("WV.slots[2].cells[1]:GetText()") != "" and lua("WV.slots[3].cells[1]:GetText()") == "")
ok("   rising: green", "7ee07e" in lua("WV.slots[2].cells[5]:GetText()"))
ok("the Market window has a Charts line", "Charts" in open(os.path.join(ADDON, "Market.lua")).read())
ok("the export takes up to 6000 items", "local EXPORT_MAX = 6000" in open(os.path.join(ADDON, "Market.lua")).read())

# ---- Settings window ----
run("S = RL.SettingsOpen()")
ok("the Settings window opens on Guide & route", lua("S:IsShown()") and lua("S.topic") == "Guide & route")
ok("   with its topics down the left", [clean(lua("S.cats[%d].text:GetText()" % i)) for i in range(1, 10)] ==
   ["Guide & route", "Quests", "Arrow", "World map", "XP bar", "Helpers", "Market", "Look", "Advanced"])
run("S.cats[3]._s.OnClick(S.cats[3])")
ok("clicking Arrow shows the arrow settings", clean(lua("S.rows[1].text:GetText()")) == "Direction arrow")
before = lua("RL.ArrowIsOn()")
ok("   a checkbox shows the setting", lua("S.rows[1].check:IsShown()") == before)
run("S.rows[1]._s.OnClick(S.rows[1])")
ok("   clicking it turns the arrow off / on", lua("RL.ArrowIsOn()") != before and lua("S.rows[1].check:IsShown()") == (not before))
run("S.rows[1]._s.OnClick(S.rows[1])")
v0 = lua("RL.RouteEnabled()")
run("S.rows[2]._s.OnClick(S.rows[2])")
ok("   a choice changes when clicked", lua("RL.RouteEnabled()") != v0)
ok("   0.54: a 2-option choice is a small switch with the one in use lit", lua("S.rows[2].segs[1]:IsShown() and S.rows[2].segs[2]:IsShown()") is True and (lua("S.rows[2].segs[1].on") != lua("S.rows[2].segs[2].on")))
run("G = S.rows[2].segs[1].on and S.rows[2].segs[2] or S.rows[2].segs[1]; G._s.OnClick(G)")
ok("   clicking the other option picks it", lua("RL.RouteEnabled()") == v0)
run("S.rows[2]._s.OnClick(S.rows[2])")
run("RL.SettingsOpen('helpers')")
labels = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Helpers has one line per helper (0.43: the XP bar has its own topic)", "Quest XP on the game's XP bar" not in labels and "Sell grey items at merchants" in labels, labels)
run("for _, l in ipairs(S.lines) do if l.label == 'Repair at merchants' then l.set() end end")
ok("   and turns them off", lua("RL.HelperOn('repair')") is False)
run("RL.HelperSet('repair', true)")
run("RL.SettingsOpen('market')")
ok("Market has the AH tooltip line", any("AH price on item tooltips" in clean(lua("S.rows[%d].text:GetText()" % i)) for i in range(1, 6)))
ok("/rlite settings opens it", 'cmd == "settings"' in open(os.path.join(ADDON, "Core.lua")).read())
summary()
