"""0.40: AH Lite (Market) and Professions. Prices of every auction house page and of a full scan, 7 days of
low / high per item, tooltips, the sell box, the export, Farm using RouteLite's own prices; your professions with a
link to a leveling guide in a copy box."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
NOW = 86400 * 20000 + 3600
function time() return NOW end
function GetRealmName() return "" end
AuctionFrame = CreateFrame("Frame", "AuctionFrame")
ALL_OK = true
function CanSendAuctionQuery() return true, ALL_OK end
QUERIES = {}
function QueryAuctionItems(...) QUERIES[#QUERIES + 1] = { ... } end
AH = {}
function GetNumAuctionItems(kind) return #AH, #AH end
-- name, texture, count, quality, canUse, level, levelColHeader, minBid, minIncrement, buyout, bid, highBidder,
-- bidderFullName, owner, ownerFullName, saleStatus, itemId, hasAllInfo
function GetAuctionItemInfo(kind, i)
  local a = AH[i]
  return a[1], 0, a[2], a[3], true, 1, "", 1, 1, a[4], 0, false, nil, "x", nil, 0, a[5], true
end
""")
ok("the realm key falls back to Forever when the realm name is empty", lua("RL.MarketRealmKey()") == "Forever-Horde")

# ---- a normal search page is read ----
run("""AH = { {"Copper Ore", 20, 1, 2000, 2770}, {"Copper Ore", 5, 1, 450, 2770}, {"Linen Cloth", 10, 1, 0, 2589} }""")
fire("AUCTION_ITEM_LIST_UPDATE")
ok("a search page gives the cheapest price of one item", lua("(RL.MarketPrice(2770))") == 90, lua("(RL.MarketPrice(2770))"))
ok("an auction with no buyout is left out", lua("RL.MarketPrice(2589)") is None)
ok("one item stored as one line of text", lua("type(RouteLiteMarketDB.realms['Forever-Horde'].items[2770])") == "string")
name, q = lua("(RL.MarketDecode(RouteLiteMarketDB.realms['Forever-Horde'].items[2770]))"), \
          lua("(select(2, RL.MarketDecode(RouteLiteMarketDB.realms['Forever-Horde'].items[2770])))")
ok("   with its name and quality", name == "Copper Ore" and q == 1, (name, q))
ok("   and how many were listed", lua("select(3, RL.MarketPrice(2770))[1][6]") == 25)

# ---- same day: high, low, last ----
run("""AH = { {"Copper Ore", 1, 1, 120, 2770} }""")
fire("AUCTION_ITEM_LIST_UPDATE")
run("""AH = { {"Copper Ore", 1, 1, 70, 2770} }""")
fire("AUCTION_ITEM_LIST_UPDATE")
run("D = select(3, RL.MarketPrice(2770))[1]")
ok("one day keeps first, high, low and last", lua("D[2]") == 90 and lua("D[3]") == 120 and lua("D[4]") == 70 and lua("D[5]") == 70,
   [lua("D[%d]" % i) for i in range(1, 7)])
ok("   still one day", lua("#select(3, RL.MarketPrice(2770))") == 1)

# ---- 7 days kept, older ones dropped ----
for d in range(1, 9):
    run("NOW = NOW + 86400; AH = { {'Copper Ore', 1, 1, %d, 2770} }" % (100 + d * 10))
    fire("AUCTION_ITEM_LIST_UPDATE")
ok("only the last 7 days are kept", lua("#select(3, RL.MarketPrice(2770))") == 7, lua("#select(3, RL.MarketPrice(2770))"))
ok("   the newest price is the last one seen", lua("(RL.MarketPrice(2770))") == 180)
ok("   seen today", lua("(select(2, RL.MarketPrice(2770)))") == 0)

# ---- full scan ----
run("AuctionFrame:Hide()")
ok("no full scan with the auction house closed", lua("(RL.MarketCanScan())") is False)
run("AuctionFrame:Show(); ALL_OK = false")
ok("no full scan while the game does not allow it", lua("(RL.MarketCanScan())") is False)
run("ALL_OK = true")
run("AH = {}; for i = 1, 2500 do AH[i] = { 'Item ' .. (i % 300), 1, 2, 1000 + i, 50000 + (i % 300) } end")
ok("the scan asks the game for everything at once", lua("(RL.MarketScan())") is True and lua("QUERIES[#QUERIES][7]") is True)
fire("AUCTION_ITEM_LIST_UPDATE")
ok("2500 auctions read in batches: 300 items priced", lua("RL.MarketCount()") == 301, lua("RL.MarketCount()"))
ok("   the scan is over", lua("RL.MarketScanning()") is False)
ok("   the time of the full scan is kept", lua("RouteLiteMarketDB.realms['Forever-Horde'].lastFull") == lua("NOW"))
ok("   cheapest of the item's auctions", lua("(RL.MarketPrice(50001))") == 1001)

# ---- tooltip ----
run("""TIPL = {}; TT = { AddLine = function(self, s) TIPL[#TIPL + 1] = s end, Show = function() end }""")
run("RL.MarketTip(TT, 2770)")
ok("the tooltip shows the price", "AH:" in clean(lua("TIPL[1]") or "") and "1|TInterface" in lua("TIPL[1]") and "80|TInterface" in lua("TIPL[1]"), lua("TIPL[1]"))
ok("   0.43: one line only (the week is in the AH tab)", lua("#TIPL") == 1, lua("#TIPL"))
run("TIPL = {}; RL.HelperSet('ahtips', false); RL.MarketTip(TT, 2770)")
ok("   nothing when the helper is off", lua("#TIPL") == 0)
run("RL.HelperSet('ahtips', true)")

# ---- sell box ----
run("""
SET = {}
StartPrice, BuyoutPrice = {}, {}
function MoneyInputFrame_SetCopper(f, v) SET[f] = v end
function GetAuctionSellItemInfo() return "Copper Ore", 0, 10, 1, true, 0, 0, 10, 10, 2770 end
""")
fire("NEW_AUCTION_UPDATE")
ok("the sell box gets 1 copper under the cheapest, for the stack", lua("SET[BuyoutPrice]") == 1790, lua("SET[BuyoutPrice]"))
ok("   a starting bid a little lower", 0 < lua("SET[StartPrice]") < 1790, lua("SET[StartPrice]"))
run("AuctionFrameAuctions = { priceType = 1 }; SET = {}")
fire("NEW_AUCTION_UPDATE")
ok("   per item when the game prices per item", lua("SET[BuyoutPrice]") == 179)
run("AuctionFrameAuctions = nil; SET = {}; RL.HelperSet('ahsell', false)")
fire("NEW_AUCTION_UPDATE")
ok("   left alone when the helper is off", lua("SET[BuyoutPrice]") is None)

# ---- Farm uses the own prices ----
run("""GetItemInfo = function(i) if tonumber(i) == 2770 or tostring(i):find('2770') then return 'Copper Ore', nil, 1, 1, 1, 'Trade', '', 20, '', '', 5 end end""")
ok("Farm values an item at RouteLite's own price", lua("(RL.FarmPrice(2770))") == 180 and lua("(select(2, RL.FarmPrice(2770)))") == "ah")

# ---- export ----
txt = lua("(RL.MarketExportText())")
ok("the export starts with its header and realm", txt.startswith("RLM1 Forever-Horde"), txt[:30])
ok("   one line per item", len(txt.split("\n")) == 1 + lua("RL.MarketCount()"))
ok("   in the same form as the save file", "\n2770|Copper Ore|1|" in txt)
run("B = RL.MarketExport()")
ok("the export opens the copy box", lua("B:IsShown()") and lua("B.edit:GetText()") == txt)

# ---- window ----
run("W = RL.MarketOpen()")
ok("Menu > Market opens a window", lua("W ~= nil") and lua("W:IsShown()"))
texts = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 15)]
ok("   with the item count", any("items priced" in t for t in texts), texts[0])
ok("   a scan line", any("Scan the whole auction house" in t for t in texts))
ok("   the biggest moves of the week", any("Biggest moves" in t for t in texts))
ok("the Menu has the Market and Professions buttons",
   "Market (AH prices)" in open(os.path.join(ADDON, "Core.lua")).read() and '"Professions", "Professions"' in open(os.path.join(ADDON, "Core.lua")).read())
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()
ok("prices are saved for the whole account", "## SavedVariables: RouteLiteMarketDB" in toc)

# ---- professions ----
run("""
SK = { {"Professions", true}, {"Mining", false, 142, 150}, {"Tailoring", false, 30, 75},
       {"Secondary Skills", true}, {"Cooking", false, 1, 75}, {"Swords", false, 50, 50} }
function GetNumSkillLines() return #SK end
function GetSkillLineInfo(i) local s = SK[i]; return s[1], s[2], true, s[3], 0, 0, s[4] end
""")
run("P = RL.ProfessionsKnown()")
ok("your professions are found, weapon skills left out", lua("#P") == 3, lua("#P"))
ok("   crafting first, then gathering, then secondary", lua("P[1].name") == "Tailoring" and lua("P[2].name") == "Mining" and lua("P[3].name") == "Cooking")
ok("   with skill and cap", lua("P[2].rank") == 142 and lua("P[2].max") == 150)
run("W2 = RL.ProfessionsOpen()")
rows = [(clean(lua("W2.rows[%d].text:GetText()" % i) or ""), clean(lua("W2.rows[%d].right:GetText()" % i) or "")) for i in range(1, 15)]
mining = [r for r in rows if r[0] == "Mining"]
ok("the window lists Mining with its skill", mining and "142 / 150" in mining[0][1], rows)
ok("   and says when to train the next rank", mining and "train Expert" in mining[0][1], mining)
ok("   the other professions are listed too", any(r[0] == "Alchemy" for r in rows))
run("for i = 1, 14 do if W2.rows[i].text:GetText() == 'Mining' then W2.rows[i].onClick() end end")
ok("clicking one shows its guide link, selected to copy",
   lua("RouteLiteCopyBoxEdit:GetText()") == "https://www.wow-professions.com/forever/mining-leveling-guide", lua("RouteLiteCopyBoxEdit:GetText()"))
ok("guides come from wow-professions.com", lua("(RL.ProfGuideURL('mining'))") == "https://www.wow-professions.com/forever/mining-leveling-guide")
summary()
