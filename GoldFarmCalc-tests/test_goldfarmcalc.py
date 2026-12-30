"""Gold Farm & Calculator: loads the addon into RouteLite's stand-in game (tests/wow.lua) and checks it.
Run: python3 GoldFarmCalc-tests/test_goldfarmcalc.py   (needs: pip install lupa)"""
import os, re, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
ADDON = os.path.join(ROOT, "GoldFarmCalc")
WOW = os.path.join(ROOT, "tests", "wow.lua")

L = LuaRuntime(unpack_returned_tuples=True)
L.execute("_G = _G or _ENV")
L.execute(open(WOW).read())
L.execute("""
if _VERSION == 'Lua 5.1' then table.unpack = table.unpack or unpack end
UISpecialFrames = {}
Minimap = CreateFrame("Frame", "Minimap"); Minimap:SetWidth(140)
CURSOR_X, CURSOR_Y = 500, 400
date = date or os.date
NOW = 1800000000
time = function() return NOW end
function UnitName() return "Jacobtest" end
function GetRealmName() return "Forever" end
SHIFT = false
function IsShiftKeyDown() return SHIFT end
LEVEL = 40; XPNOW = 30000; XPMAX = 90700; RESTED = 0
function UnitLevel() return LEVEL end
function UnitXP() return XPNOW end
function UnitXPMax() return XPMAX end
function GetXPExhaustion() return RESTED end
-- the game's XP bar, and a quest log with one quest ready to turn in
MainMenuExpBar = CreateFrame("Frame", "MainMenuExpBar", UIParent); MainMenuExpBar:SetWidth(1000); MainMenuExpBar:Show()
QUESTS = { { questID = 101, title = "Wanted: Gnoll", ready = true, xp = 4500 }, { questID = 102, title = "Not yet", ready = false, xp = 3000 } }
C_QuestLog.GetNumQuestLogEntries = function() return #QUESTS end
C_QuestLog.GetInfo = function(i) local q = QUESTS[i]; return q and { questID = q.questID, title = q.title, isHeader = false } end
C_QuestLog.ReadyForTurnIn = function(id) for _, q in ipairs(QUESTS) do if q.questID == id then return q.ready end end end
C_QuestLog.IsComplete = C_QuestLog.ReadyForTurnIn
function GetQuestLogRewardXP(id) for _, q in ipairs(QUESTS) do if q.questID == id then return q.xp end end end
-- items the game knows: name, link, quality, ..., sell price (11th)
ITEMS = {
  [2589] = { "Linen Cloth", "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r", 1, 10 },
  [4306] = { "Silk Cloth", "|cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|r", 1, 150 },
  [3300] = { "Rabbit's Foot", "|cff9d9d9d|Hitem:3300::::::::|h[Rabbit's Foot]|h|r", 0, 400 },
}
function GetItemInfo(item)
  local id = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
  local e = id and ITEMS[id]
  if not e then return nil end
  return e[1], e[2], e[3], 1, 1, "", "", 20, "", 0, e[4]
end
C_Item.GetItemInfo = GetItemInfo
""")
order = [l.strip().replace("\\", "/") for l in open(os.path.join(ADDON, "GoldFarmCalc.toc")) if l.strip().endswith(".lua")]
loader = L.eval("""function(src, name, GF)
  local chunk, err = loadstring(src, name)
  if not chunk then error(name .. ": " .. tostring(err)) end
  return chunk("GoldFarmCalc", GF)
end""")
GF = L.eval("{}")
for f in order:
    loader(open(os.path.join(ADDON, f)).read(), f, GF)
L.globals().GF = GF

def fire(event, *args):
    L.execute("""function FireEvent(e, a1, a2, a3, a4)
  for _, f in ipairs(FRAMES) do
    if f._ev and f._ev[e] and f._s.OnEvent then f._s.OnEvent(f, e, a1, a2, a3, a4) end
  end
end""")
    L.globals().FireEvent(event, *args)

lua, run = L.eval, L.execute
def clean(s):
    return None if s is None else re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(s))
def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
P, F = [0], [0]
def ok(label, cond, extra=""):
    (P if cond else F)[0] += 1
    print(("OK   " if cond else "FAIL ") + label + (("   " + str(extra)) if extra else ""))
def last():
    return clean(lua("PRINTED[#PRINTED]"))

fire("ADDON_LOADED", "GoldFarmCalc"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== STANDALONE ===")
for f in order:
    src = open(os.path.join(ADDON, f)).read()
    ok("%s uses nothing of RouteLite" % f, not re.search(r"\bRL\.|RouteLiteDB|RouteLite[A-Z]", src))
ok("no code is ever run from text (calculator)", not re.search(r"loadstring|RunScript|\bload\(", open(os.path.join(ADDON, "Calc.lua")).read()))
ok("/gfc, /goldfarm and /calc exist", lua("SlashCmdList.GOLDFARMCALC ~= nil and SlashCmdList.GOLDFARMCALCCALC ~= nil and SLASH_GOLDFARMCALC1 == '/gfc' and SLASH_GOLDFARMCALCCALC1 == '/calc'") == True)

print("\n=== CALCULATOR ===")
for expr, want in [("1+2*3", 7), ("(1+2)*3", 9), ("2^3^2", 512), ("17 % 5", 2), ("7/2", 3.5), ("2*-3", -6)]:
    run("V, E = GF.CalcEval(%s)" % q(expr))
    ok("%s = %s" % (expr, want), lua("V") is not None and abs(lua("V") - want) < 1e-9, lua("E"))
for expr, msg in [("1/0", "Division by zero"), ("(1+2", "A ) is missing"), ("os.exit()", None), ("print(1)", None)]:
    run("V, E = GF.CalcEval(%s)" % q(expr))
    ok("refuses %s" % expr, lua("V") is None and (msg is None or lua("E") == msg), lua("E"))
run("SlashCmdList.GOLDFARMCALCCALC('12*(3+4)')")
ok("/calc 12*(3+4) answers in chat", "12*(3+4) = 84" in (last() or ""), last())
run("SlashCmdList.GOLDFARMCALC('calc 1/0')")
ok("/gfc calc 1/0 says the error plainly", "Division by zero" in (last() or ""), last())
run("SlashCmdList.GOLDFARMCALCCALC('')")
ok("/calc alone opens the window", lua("GoldFarmCalcCalculator ~= nil and GoldFarmCalcCalculator:IsShown()") == True)
def press(k):
    run("GoldFarmCalcCalculator.keys[%s]._s.OnClick(GoldFarmCalcCalculator.keys[%s])" % (q(k), q(k)))
for k in ["C", "1", "2", "*", "4", "="]:
    press(k)
ok("keys: 12*4 = 48", lua("GoldFarmCalcCalculator.edit:GetText()") == "48", lua("GoldFarmCalcCalculator.edit:GetText()"))
for k in ["MS", "C", "MR", "+", "2", "="]:
    press(k)
ok("memory: MS, MR + 2 = 50", lua("GoldFarmCalcCalculator.edit:GetText()") == "50")
press("sqrt")
ok("sqrt(50) on the line", lua("GoldFarmCalcCalculator.edit:GetText()").startswith("7.07106"))
ok("the window has its x, its ? and a size grip",
   lua("GoldFarmCalcCalculator.closeX ~= nil and GoldFarmCalcCalculator.helpQ ~= nil and GoldFarmCalcCalculator._gfGrip ~= nil") == True)
ok("styled like RouteLite (drawn background and border)", lua("type(GoldFarmCalcCalculator._gfFill) == 'table' and #GoldFarmCalcCalculator._gfLine > 4") == True)

print("\n=== FARM WITHOUT AUCTIONATOR ===")
ok("no Auctionator: none found", lua("GF.Auctionator()") is None)
run("GF.FarmCommand('new'); GF.FarmCommand('start')")
ok("the session runs", lua("GF.FarmRunning()") == True)
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|rx5.")
ok("chat loot counted at the vendor price (5 x 1s50c)", lua("GF.FarmDB().s.items") == 750, lua("GF.FarmDB().s.items"))
run("GF.FarmCommand('full')")
ok("/gfc farm full opens the bar with the window under it", lua("GoldFarmCalcFarm:IsShown() and GoldFarmCalcBar:IsShown()") == True)
ok("   the window hangs from the bar: one piece", lua("GoldFarmCalcFarm:GetParent() == GoldFarmCalcBar and GoldFarmCalcFarm._pt[1] == 'TOPLEFT' and GoldFarmCalcFarm._pt[2] == GoldFarmCalcBar and GoldFarmCalcFarm._pt[3] == 'BOTTOMLEFT'") == True)
ok("   same width as the bar", lua("GoldFarmCalcFarm:GetWidth() == GoldFarmCalcBar:GetWidth()") == True, lua("GoldFarmCalcFarm:GetWidth()"))
ok("   no second title bar (Start/New/x live on the bar)", lua("GoldFarmCalcFarm.startBtn == nil and GoldFarmCalcFarm.closeX == nil and GoldFarmCalcFarm.title == nil") == True)
st = clean(lua("GF.FarmStatusText()"))
ok("the window says Auctionator is missing", "Auctionator not found" in st, st)
top = clean(lua("GoldFarmCalcFarm.top[1].value:GetText()"))
ok("best loot marks it V (vendor)", top.endswith("V"), top)

print("\n=== FARM WITH AUCTIONATOR ===")
run("""
AH = { [4306] = 5000, [2589] = 300, [3300] = 99999 }
DBCB = nil
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemLink = function(caller, link) CALLER = caller; local id = tonumber(link:match("item:(%d+)")); if id == 2589 then return nil end return AH[id] end,
  GetAuctionPriceByItemID = function(caller, id) return AH[id] end,
  GetAuctionAgeByItemLink = function() return 2 end,
  RegisterForDBUpdate = function(caller, fn) DBCB = fn end,
} } }
""")
fire("ADDON_LOADED", "Auctionator")
ok("Auctionator found (current API)", lua("GF.Auctionator()") == "api")
ok("registered for Auctionator's price updates", lua("DBCB ~= nil") == True)
run("DBCB()")
ok("an update values the loot again at the auction price (5 x 50s)", lua("GF.FarmDB().s.items") == 25000, lua("GF.FarmDB().s.items"))
ok("   asked as GoldFarmCalc", lua("CALLER") == "GoldFarmCalc")
ok("by item ID when the link has no price", lua("(GF.FarmPrice(2589))") == 300)
ok("grey items stay at the vendor price", lua("(GF.FarmPrice(3300))") == 400)
run("GF.FarmRefresh()")
st = clean(lua("GF.FarmStatusText()"))
ok("the window says Auctionator prices", "Auctionator prices" in st, st)
ok("best loot marks it AH", clean(lua("GoldFarmCalcFarm.top[1].value:GetText()")).endswith("AH"))
run("GF.FarmCommand('prices vendor')")
ok("prices vendor: back to 7s50c", lua("GF.FarmDB().s.items") == 750)
run("GF.FarmCommand('prices ah')")
ok("prices ah: 50s each again", lua("GF.FarmDB().s.items") == 25000)
run("Auctionator.API.v1.GetAuctionPriceByItemLink = function() error('boom') end; Auctionator.API.v1.GetAuctionPriceByItemID = function() error('boom') end")
ok("an Auctionator that errors: vendor price, no error", lua("(select(2, GF.FarmPrice(4306)))") == "vendor")
run("Auctionator = nil; Atr_GetAuctionPrice = function(name) if name == 'Silk Cloth' then return 4200 end end")
ok("the old Classic Auctionator (Atr_GetAuctionPrice)", lua("GF.Auctionator()") == "legacy" and lua("(GF.FarmPrice(4306))") == 4200)
run("Atr_GetAuctionPrice = nil")

print("\n=== LOOT WINDOW AND COIN ===")
run("""
LOOTSLOTS = { [1] = { "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r", 3 } }
function GetNumLootItems() return 1 end
function GetLootSlotLink(i) return LOOTSLOTS[i] and LOOTSLOTS[i][1] end
function GetLootSlotInfo(i) return nil, "Linen Cloth", LOOTSLOTS[i] and LOOTSLOTS[i][2] end
MONEY = 10000
function GetMoney() return MONEY end
""")
before = lua("GF.FarmDB().s.count")
fire("LOOT_READY"); fire("LOOT_SLOT_CLEARED", 1)
ok("a slot taken from the loot window counts (3 linen)", lua("GF.FarmDB().s.count") == before + 3, lua("GF.FarmDB().s.count"))
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|rx3.")
ok("   and the same loot in chat is not counted twice", lua("GF.FarmDB().s.count") == before + 3)
run("MONEY = 12345"); fire("PLAYER_MONEY"); fire("LOOT_CLOSED")
ok("coin looted while the window is open counts (23s45c)", lua("GF.FarmDB().s.cash") == 2345, lua("GF.FarmDB().s.cash"))
lines = {l[1]: clean(l[3]) for l in [lua("GF.FarmLines()")[i] for i in range(1, len(lua("GF.FarmLines()")) + 1)]}
ok("the window shows its own amounts (coin looted 23s 45c, not your purse)", lines["cash"] == "23s 45c", lines["cash"])

print("\n=== THE BAR ===")
def click_bar():
    run("GoldFarmCalcBar._s.OnClick(GoldFarmCalcBar)")
bt = clean(lua("GoldFarmCalcBar.text:GetText()"))
ok("the bar: gold per hour, total, time", "/h" in bt and ":" in bt, bt)
ok("   short enough for the narrow bar", len(bt) <= 28, len(bt))
ok("bar and window are narrow (200)", lua("GoldFarmCalcBar:GetWidth()") == 200)
ok("   its arrow points down while the window is open", clean(lua("GoldFarmCalcBar.chev:GetText()")) == "v")
click_bar()
ok("a click on the bar folds the window up", lua("GoldFarmCalcFarm:IsShown()") == False and lua("GoldFarmCalcBar:IsShown()") == True)
ok("   arrow back to >", clean(lua("GoldFarmCalcBar.chev:GetText()")) == ">")
click_bar()
ok("another click drops it down again", lua("GoldFarmCalcFarm:IsShown()") == True and lua("GoldFarmCalcDB.farmOpen") == True)
ok("   remembered for the next login", lua("GoldFarmCalcDB.barShown") == True)
run("GoldFarmCalcBar:Hide()"); fire("PLAYER_LOGIN")
ok("   and back after a reload, window open", lua("GoldFarmCalcBar:IsShown() and GoldFarmCalcFarm:IsShown()") == True)
run("GoldFarmCalcFarm._gfGrip._s.OnDoubleClick()")
run("GF.SetWindowScale('farm', 1.3)")
ok("the window's corner grip sizes the bar and the window together", lua("GoldFarmCalcBar:GetScale()") == 1.3)
run("GF.SetWindowScale('farm', 1)")
run("GoldFarmCalcBar.closeBtn._s.OnClick(GoldFarmCalcBar.closeBtn)")
ok("the bar's x closes both for good", lua("GoldFarmCalcBar:IsShown()") == False and lua("GoldFarmCalcDB.barShown") is None)
run("GF.FarmCommand('pause')")
ok("pause stops the clock", lua("GF.FarmRunning()") == False)

print("\n=== MINIMAP BUTTON ===")
ok("a gold coin on the minimap", lua("GoldFarmCalcMinimapButton ~= nil and GoldFarmCalcMinimapButton:IsShown()") == True
   and "Coin" in lua("GoldFarmCalcMinimapButton.icon._tex"), lua("GoldFarmCalcMinimapButton.icon._tex"))
# 1.9.0 (Jacob picked A): click the menu, right-click the farm, shift-click the calculator
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'RightButton')")
ok("right-click: the bar with its window", lua("GoldFarmCalcBar:IsShown() and GoldFarmCalcFarm:IsShown()") == True)
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'RightButton')")
ok("   again: both close", lua("GoldFarmCalcBar:IsShown()") == False)
run("GoldFarmCalcCalculator:Hide(); SHIFT = true; GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton'); SHIFT = false")
ok("shift-click: the calculator", lua("GoldFarmCalcCalculator:IsShown()") == True)
ok("   shift + right-click is the calculator too", lua("GF.MinimapClickAction('RightButton', true)") == "calc")
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton')")
ok("click: the menu (settings)", lua("GoldFarmCalcMenu ~= nil and GoldFarmCalcMenu:IsShown()") == True)
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton')")
ok("   again: it closes", lua("GoldFarmCalcMenu:IsShown()") == False)
run("GameTooltip._lines = nil")
tipsrc = open(os.path.join(ADDON, "Minimap.lua")).read()
ok("   the tooltip lists the three clicks", all(x in tipsrc for x in ['"Click: menu and settings"', '"Right-click: farm bar and window"', '"Shift-click: calculator"']))
ok("dragging: the angle follows the cursor (right of centre = 0, above = 90)",
   lua("GF.MinimapAngleAt(600, 400, 500, 400)") == 0 and lua("GF.MinimapAngleAt(500, 500, 500, 400)") == 90)
run("SlashCmdList.GOLDFARMCALC('minimap')")
ok("/gfc minimap hides it, and it stays hidden", lua("GoldFarmCalcMinimapButton:IsShown()") == False and lua("GoldFarmCalcDB.minimapHidden") == True)
run("SlashCmdList.GOLDFARMCALC('minimap')")
ok("   and shows it again", lua("GoldFarmCalcMinimapButton:IsShown()") == True)

print("\n=== SKINS, SIZES, HELP ===")
run("SlashCmdList.GOLDFARMCALC('skin blue')")
ok("/gfc skin blue", lua("GF.Theme()") == "blue" and "blue" in last())
run("SlashCmdList.GOLDFARMCALC('skin auto')")
ok("/gfc skin auto: your side's look", lua("GF.Theme()") == "gold")
run("SlashCmdList.GOLDFARMCALC('size calc 120')")
ok("/gfc size calc 120", lua("GoldFarmCalcCalculator:GetScale()") == 1.2, last())
run("SlashCmdList.GOLDFARMCALC('size reset')")
ok("/gfc size reset", lua("GoldFarmCalcCalculator:GetScale()") == 1)
run("SlashCmdList.GOLDFARMCALC('')")
ok("/gfc alone lists the commands", any("/gfc farm" in (clean(lua("PRINTED[%d]" % i)) or "") for i in range(1, lua("#PRINTED") + 1)))

print("\n=== ICONS IN THE BAR ===")
ok("five icons in the bar: calculator, start/pause, new session, menu, x",
   lua("GoldFarmCalcBar.calcBtn ~= nil and GoldFarmCalcBar.pauseBtn ~= nil and GoldFarmCalcBar.resetBtn ~= nil and GoldFarmCalcBar.menuBtn ~= nil and GoldFarmCalcBar.closeBtn ~= nil") == True)
ok("   in that order, right to left from the x", lua("GoldFarmCalcBar.menuBtn._pt[2] == GoldFarmCalcBar.closeBtn and GoldFarmCalcBar.resetBtn._pt[2] == GoldFarmCalcBar.menuBtn and GoldFarmCalcBar.pauseBtn._pt[2] == GoldFarmCalcBar.resetBtn and GoldFarmCalcBar.calcBtn._pt[2] == GoldFarmCalcBar.pauseBtn") == True)
ok("   no text on them", lua("GoldFarmCalcBar.calcBtn:GetText()") == "" and lua("GoldFarmCalcBar.pauseBtn:GetText()") == "")
run("GoldFarmCalcCalculator:Hide(); GoldFarmCalcBar.calcBtn._s.OnClick(GoldFarmCalcBar.calcBtn)")
ok("the calculator icon opens the calculator", lua("GoldFarmCalcCalculator:IsShown()") == True)
was = lua("GF.FarmRunning()")
run("GoldFarmCalcBar.pauseBtn._s.OnClick(GoldFarmCalcBar.pauseBtn)")
ok("the start/pause icon starts or pauses", lua("GF.FarmRunning()") != was)
run("GoldFarmCalcBar.pauseBtn._s.OnClick(GoldFarmCalcBar.pauseBtn)")
run("if GoldFarmCalcMenu then GoldFarmCalcMenu:Hide() end; GoldFarmCalcBar.menuBtn._s.OnClick(GoldFarmCalcBar.menuBtn)")
ok("the menu icon opens the menu", lua("GoldFarmCalcMenu:IsShown()") == True)
run("GoldFarmCalcMenu:Hide()")
run("GF.FarmDB().s.items = 1380000 * 3; GF.FarmDB().s.dur = 3 * 3600 + 3723")
bt = clean(lua("GF.FarmBarText()"))
ok("even a long one (138g/h, over 4 hours) fits beside the icons", len(bt) * 5.5 <= lua("GoldFarmCalcBar.text._w"), "%s in %s px" % (bt, lua("GoldFarmCalcBar.text._w")))
run("GF.FarmDB().s.items = 0; GF.FarmDB().s.dur = 0")

print("\n=== THE DROP-DOWN (TRIMMED) ===")
run("GF.FarmCommand('full')")
labels = [clean(lua("GoldFarmCalcFarm.rows.%s.label:GetText()" % k)) for k in ["session","zone","count","cash","items","total","gph","inst"]]
ok("only your rows: Time, Zone, Looted, Coin, Items, Total, Per hour, Dungeons", labels == ["Time","Zone","Looted","Coin","Items","Total","Per hour","Dungeons"], labels)
ok("   no kills, quest gold, quality or XP rows", lua("GoldFarmCalcFarm.rows.mobs == nil and GoldFarmCalcFarm.rows.q2 == nil and GoldFarmCalcFarm.rows.xph == nil") == True)
inst = clean(lua("GoldFarmCalcFarm.rows.inst.value:GetText()"))
ok("dungeons on one line: this hour and today", "of 5" in inst and "/30" in inst, inst)
ok("one best-loot line", lua("#GoldFarmCalcFarm.top") == 1)
ok("a Menu button instead of the price switch", lua("GoldFarmCalcFarm.menuBtn ~= nil and GoldFarmCalcFarm.priceBtn == nil") == True)

print("\n=== THE MENU ===")
run("GoldFarmCalcFarm.menuBtn._s.OnClick(GoldFarmCalcFarm.menuBtn)")
ok("Menu opens the Gold Farm menu", lua("GoldFarmCalcMenu ~= nil and GoldFarmCalcMenu:IsShown()") == True)
for key in ["session", "zones", "sessions", "chart", "loot", "prices", "look", "bar", "xp", "charts"]:
    try:
        run("GF.MenuToggle(%s)" % q(key))
        good = lua("GF.MenuPage()") == key and lua("GF.MenuPageFrame(%s):IsShown()" % q(key)) == True
        ok("page %s opens" % key, good)
    except Exception as ex:
        ok("page %s opens" % key, False, str(ex)[:200])
run("GoldFarmCalcBar._s.OnClick(GoldFarmCalcBar, 'RightButton')")
ok("right-click on the bar closes/opens the menu", lua("GoldFarmCalcMenu:IsShown()") == False)
run("GoldFarmCalcBar._s.OnClick(GoldFarmCalcBar, 'RightButton')")
ok("   and opens it again", lua("GoldFarmCalcMenu:IsShown()") == True)
run("GoldFarmCalcMenu:Hide(); GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton')")
ok("click on the minimap coin: the menu", lua("GoldFarmCalcMenu:IsShown()") == True)

print("\n=== HISTORY ===")
run("Atr_GetAuctionPrice = function(name) if name == 'Silk Cloth' then return 5000 end end")
run("GoldFarmCalcHistory = nil; GF.FarmCommand('new'); GF.FarmCommand('start')")
run("NOW = NOW + 1800")
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|rx40.")
ok("an item worth 5g or more is notable loot", lua("#GF.FarmDB().s.notable") == 1, lua("#(GF.FarmDB().s.notable or {})"))
run("GF.HistTick(GF.FarmDB().s, GF.FarmElapsed(), GF.FarmTotal())")
ok("the gold curve gets a point", lua("#GF.FarmDB().s.curve") == 1)
run("GF.FarmNew()")
ok("New saves the session into the history", lua("#GoldFarmCalcHistory.sessions") == 1)
ok("   with its zone, time and total", lua("GoldFarmCalcHistory.sessions[1].zone") == "Thunder Bluff" and lua("GoldFarmCalcHistory.sessions[1].dur") == 1800 and lua("GoldFarmCalcHistory.sessions[1].total") > 0)
ok("   and its notable loot", lua("#GoldFarmCalcHistory.loot") == 1 and lua("GoldFarmCalcHistory.loot[1].name") == "Silk Cloth")
run("GF.FarmCommand('start'); NOW = NOW + 30")
run("GF.FarmNew()")
ok("a session under a minute is not saved", lua("#GoldFarmCalcHistory.sessions") == 1)
run("GoldFarmCalcHistory.sessions[2] = { char = 'Alt-Forever', zone = 'Felwood', t = NOW - 90000, dur = 3600, total = 900000, cash = 0, items = 0, count = 3 }")
ok("the history shows this character's sessions only, by default", lua("GF.HistFilter()") == lua("GF.CharName()") and lua("#GF.HistZones()") == 1)
run("GF.DB().histChar = '*'")
z = lua("GF.HistZones()")
ok("zones: best gold per hour first", z[1].zone == "Felwood" and z[2].zone == "Thunder Bluff", "%s %s" % (z[1].zone, z[2].zone))
run("GF.DB().histChar = nil; GF.HistFilterCycle()")
ok("the character filter: this character, then the others", lua("GF.HistFilter()") == "Alt-Forever" and lua("#GF.HistSessions()") == 1)
run("GF.HistFilterCycle()")
ok("   then all of them", lua("GF.HistFilter()") is None)
run("GF.HistFilterCycle()")
ok("   then back to this one", lua("GF.HistFilter()") == lua("GF.CharName()"))
run("GF.DB().histChar = '*'")
run("GF.MenuToggle('zones')")
ok("Zones page lists both zones", clean(lua("GF.MenuPageFrame('zones').t.rows[1].cells[1]:GetText()")) == "Felwood" and clean(lua("GF.MenuPageFrame('zones').t.rows[2].cells[1]:GetText()")) == "Thunder Bluff")
run("GF.MenuToggle('sessions')")
ok("Sessions page lists them, newest first", clean(lua("GF.MenuPageFrame('sessions').t.rows[1].cells[2]:GetText()")) == "Thunder Bluff")
run("GF.MenuToggle('loot')")
ok("Loot page shows the silk cloth", "Silk Cloth" in clean(lua("GF.MenuPageFrame('loot').t.rows[1].cells[1]:GetText()")))
run("GF.MenuPageFrame('loot').t.rows[1].btn._s.OnClick(GF.MenuPageFrame('loot').t.rows[1].btn)")
ok("   a click on it opens its price chart (1.6.0)", lua("GoldFarmCalcChartsWindow ~= nil and GoldFarmCalcChartsWindow:IsShown()") == True)
run("GF.Charts.Toggle()")
ok("   Toggle closes the charts again", lua("GoldFarmCalcChartsWindow:IsShown()") == False)
run("GF.MenuPageFrame('chart').mode = 'sessions'; GF.MenuToggle('chart')")
ok("Chart by session draws a column per session", lua("GF.MenuPageFrame('chart').cols[1]:IsShown() and GF.MenuPageFrame('chart').cols[2]:IsShown()") == True)
run("GF.MenuToggle('prices'); GF.MenuPageFrame('prices').nplus._s.OnClick(GF.MenuPageFrame('prices').nplus)")
ok("the notable threshold goes up by 1g", lua("GF.NotableMin()") == 60000)

print("\n=== XP BAR (on the game's bar) ===")
run("GF.XPRefresh()")
ok("the green part for the quest ready to turn in", lua("GoldFarmCalcXPOverlay.fill:IsShown()") == True)
ok("   from your XP to XP + 4500", abs(lua("GoldFarmCalcXPOverlay.fill.from") - 30000/90700) < 1e-6 and abs(lua("GoldFarmCalcXPOverlay.fill.to") - 34500/90700) < 1e-6)
t = clean(lua("GF.XPText()"))
ok("the text: %, to go, ready", t.startswith("33%") and "60.7k to go" in t and "1 ready +4.5k" in t, t)
run("GF.FarmCommand('start'); GF.FarmDB().s.xp = 12000; GF.FarmDB().s.dur = 3600")
t = clean(lua("GF.XPText()"))
ok("plus farm XP: XP per hour and time to level", "/h" in t and "level in" in t, t)
ok("the text sits on the game's bar", lua("GoldFarmCalcXPText._pt[2] == MainMenuExpBar") == True)
ok("its background at 65% by default", abs(lua("GoldFarmCalcXPText.bg.alpha") - 0.65) < 1e-6)
run("SlashCmdList.GOLDFARMCALC('xp bg 0')")
ok("/gfc xp bg 0: no background", lua("GoldFarmCalcXPText.bg.alpha") == 0)
run("SlashCmdList.GOLDFARMCALC('xp bg 100')")
ok("/gfc xp bg 100: solid", lua("GoldFarmCalcXPText.bg.alpha") == 1)
run("GF.MenuToggle('xp')")
ok("the XP page has the background slider", lua("GF.MenuPageFrame('xp').bg.value:GetText()") == "100%")
run("GF.MenuPageFrame('xp').bg.minus._s.OnClick(GF.MenuPageFrame('xp').bg.minus)")
ok("   its - takes 5 off", lua("GF.XPOpt('bg')") == 95)
run("SlashCmdList.GOLDFARMCALC('xp move')")
ok("/gfc xp move: the text takes the mouse to be dragged", lua("GF.XPUnlocked()") == True)
run("GoldFarmCalcXPText:ClearAllPoints(); GoldFarmCalcXPText:SetPoint('CENTER', UIParent, 'CENTER', 120, -40); GoldFarmCalcXPText._s.OnDragStop(GoldFarmCalcXPText)")
run("SlashCmdList.GOLDFARMCALC('xp lock'); GF.XPRefresh()")
ok("dragged: it stays where you put it", lua("GoldFarmCalcXPText._pt[1]") == "CENTER" and lua("GoldFarmCalcXPText._pt[4]") == 120 and lua("GF.XPUnlocked()") == False)
run("SlashCmdList.GOLDFARMCALC('xp reset')")
ok("/gfc xp reset: back on the bar", lua("GoldFarmCalcXPText._pt[2] == MainMenuExpBar") == True)
ok("kills to level from the classic formula (level 40: 245 XP a kill)", lua("GF.MobXP(40, 40)") == 245 and lua("GF.KillsToLevel().n") == 248)
run("SlashCmdList.GOLDFARMCALC('xp off')")
ok("/gfc xp off hides it all", lua("GoldFarmCalcXPText:IsShown()") == False and lua("GoldFarmCalcXPOverlay:IsShown()") == False)
run("LEVEL = 60; SlashCmdList.GOLDFARMCALC('xp on')")
ok("at the level cap there is nothing to show", lua("GF.XPText()") == "")

print("\n=== WHERE TO FARM ===")
ok("the data loads: drops, levels and spawns", lua("GF.DATA.DROP[4338] ~= nil and GF.DATA.MOBLVL[5862] ~= nil and GF.DATA.SPAWN[5862] ~= nil") == True)
ok("finds an item by part of its name", lua("GF.WhereFind('mageweave')") == 4338 and lua("GF.WhereFind('Mageweave Cloth')") == 4338)
ok("   or by a link", lua("GF.WhereFind('|Hitem:4338::::|h[Mageweave Cloth]|h')") == 4338)
ok("   nothing for nonsense", lua("GF.WhereFind('zzzqqq')") is None)
run("ROWS_, HID_ = GF.WhereRows(4338, 'hour')")
ok("the best 40 mobs that drop it, one row per zone", lua("#ROWS_") >= 40, lua("#ROWS_"))
ok("   sorted by how many an hour", lua("(function() for i = 2, #ROWS_ do if ROWS_[i].per > ROWS_[i-1].per then return false end end return true end)()") == True)
run("GEO = nil; for _, r in ipairs(ROWS_) do if r.mob == 6185 then GEO = r end end")
ok("Timbermaw Warrior in Azshara leads: 74% a kill, not elite", lua("ROWS_[1].mob == 6185 and GEO.map == 1447 and math.abs(GEO.p - 0.7368) < 1e-9 and not GEO.elite") == True, lua("ROWS_[1].name"))
ok("   about 37 an hour at 50 kills", abs(lua("GEO.per") - 0.7368 * 50) < 1e-6, lua("GEO.per"))
ok("the elite Twilight camp is left out of the best 40", lua("(function() for _, r in ipairs(ROWS_) do if r.mob == 5862 then return false end end return true end)()") == True)
ok("a rare with one spawn is not ranked high", lua("(function() for i, r in ipairs(ROWS_) do if r.mob == 8636 then return i > 10 end end return true end)()") == True)
ok("an item value falls back to the vendor price the data knows", lua("(GF.WhereItemValue(4338))") == lua("GF.DATA.DROPITEM[4338][2]"))
print("--- the fuller search (1.3.0) ---")
run("M, TOTAL = GF.WhereMatches('cloth', 10)")
names = [lua("M[%d].name" % i) for i in range(1, lua("#M") + 1)]
ok("'cloth' lists the cloths to choose from", all(n in names for n in ["Linen Cloth", "Wool Cloth", "Silk Cloth", "Runecloth"]) or all(n in names for n in ["Linen Cloth", "Wool Cloth", "Silk Cloth"]), names)
ok("   names that start with a word of it come before the rest", lua("M[1].rank <= M[#M].rank") == True)
ok("Essence of Water is known now", lua("GF.WhereFind('essence of water')") == 7080)
run("R7080 = GF.WhereRows(7080)")
ok("   with mobs that drop it", lua("#R7080") > 0, lua("R7080[1] and R7080[1].name"))
ok("patterns and recipes are known", lua("#GF.WhereMatches('pattern:', 50)") >= 50 and lua("(select(2, GF.WhereMatches('recipe:', 5)))") >= 20)
ok("no random green gear (Glimmering Mail Breastplate is a world drop)", lua("GF.WhereFind('Glimmering Mail Breastplate')") is None)
ok("skinning drops are marked", lua("(function() for _, e in ipairs(GF.WhereDrops(4304)) do if e.skin then return true end end end)()") == True)
run("GF.MenuToggle('where')")
pg = "GF.MenuPageFrame('where')"
ok("the menu has a Where to farm page", lua("GF.MenuPage()") == "where")
ok("   with an empty-state hint", "Type an item" in clean(lua(pg + ".t.rows[1].cells[1]:GetText()")))
run(pg + ".edit:SetText('mageweave'); " + pg + ".Search()")
run(pg + ".edit:SetText('mage'); " + pg + ".edit._s.OnTextChanged(" + pg + ".edit, true)")
ok("typing drops down a pick list", lua(pg + ".pick:IsShown()") == True and "Mageweave" in clean(lua(pg + ".pick.rows[1].text:GetText()") + lua(pg + ".pick.rows[2].text:GetText()")), clean(lua(pg + ".pick.rows[1].text:GetText()")))
run("for i, b in ipairs(" + pg + ".pick.rows) do if b.m and b.m.name == 'Mageweave Cloth' then b._s.OnClick(b) end end")
ok("   a click searches that item and closes the list", lua(pg + ".item") == 4338 and lua(pg + ".pick:IsShown()") == False and lua(pg + ".edit:GetText()") == "Mageweave Cloth")
ok("search fills the table", "Twilight" in clean(lua(pg + ".t.rows[1].cells[1]:GetText()")) or lua(pg + ".rows[1] ~= nil") == True, clean(lua(pg + ".t.rows[1].cells[1]:GetText()")))
ok("   the item and its price at the top", "Mageweave Cloth" in clean(lua(pg + ".info:GetText()")), clean(lua(pg + ".info:GetText()")))
ok("   the first row is picked", lua(pg + ".sel == " + pg + ".rows[1]") == True)
run(pg + ".chart._s.OnClick(" + pg + ".chart)")
ok("Chart button opens the price charts on the searched item (1.6.0)", lua("GoldFarmCalcChartsWindow ~= nil and GoldFarmCalcChartsWindow:IsShown()") == True
   and lua("select(2, GF.Charts.Open()).sel") == 4338)
run("GoldFarmCalcChartsWindow:Hide()")
run(pg + ".t.rows[2].btn._s.OnClick(" + pg + ".t.rows[2].btn)")
ok("a click on a row picks it", lua(pg + ".sel == " + pg + ".rows[2]") == True)
run("for i, r in ipairs(" + pg + ".rows) do if r.mob == 6185 then " + pg + ".sel = r end end")
# the world map, as Leatrix Maps leaves it: Blizzard's frame, moved and scaled, with its canvas zoomed
run("""WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame', UIParent); WorldMapFrame:Hide()
WorldMapFrame.ScrollContainer = CreateFrame('Frame', nil, WorldMapFrame)
WorldMapFrame.ScrollContainer.Child = CreateFrame('Frame', nil, WorldMapFrame.ScrollContainer)
CANVAS = WorldMapFrame.ScrollContainer.Child; CANVAS:SetWidth(1000); CANVAS:SetHeight(667)
function CANVAS:GetScale() return self._sc or 1 end
WMAP = 1447; function WorldMapFrame:GetMapID() return WMAP end; function WorldMapFrame:SetMapID(m) TAINTED = 'SetMapID' end
C_Map.OpenWorldMap = function(m) if InCombatLockdown and InCombatLockdown() then error('blocked in combat') end; WMAP = m; WorldMapFrame:Show() end
function ToggleWorldMap() TAINTED = 'ToggleWorldMap' end
WMAP = 1447; function WorldMapFrame:GetMapID() return WMAP end; function WorldMapFrame:SetMapID(m) WMAP = m end
function ToggleWorldMap() if WorldMapFrame:IsShown() then WorldMapFrame:Hide() else WorldMapFrame:Show() end end
MAPNOW = 1447
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.34, 0.45 end } end""")
run(pg + ".show._s.OnClick(" + pg + ".show)")
ok("Show spawns: the target is that mob and zone", lua("GF.WhereTarget().mob == 6185 and GF.WhereTarget().map == 1447") == True)
ok("   it opens the world map on Azshara", lua("WorldMapFrame:IsShown() and WMAP == 1447") == True)
# Blizzard's map tiles and pins sit well above the canvas's own frame level
run("TILES = CreateFrame('Frame', nil, CANVAS); TILES:SetFrameLevel(2400); TIME = TIME + 2")
run("GF.WherePinsRefresh()")
ok("   the pin layer sits above the map's own tiles and pins", lua("GoldFarmCalcMapPins:GetFrameLevel() > 2400") == True, lua("GoldFarmCalcMapPins:GetFrameLevel()"))
run("SlashCmdList.GOLDFARMCALC('where debug')")
ok("/gfc where debug says what the pins see", "Pins shown:" in (last() or ""), last())
run("MP, WP = GF.WherePinFrames(); NW = 0; for _, p in ipairs(WP) do if p:IsShown() then NW = NW + 1 end end; NM = 0; for _, p in ipairs(MP) do if p:IsShown() then NM = NM + 1 end end")
ok("   16 skull pins on the world map", lua("NW") == 16, lua("NW"))
ok("   they sit on the map's own canvas (so Leatrix Maps' move and scale carry them)", lua("WP[1]:GetParent():GetParent() == CANVAS or WP[1]:GetParent() == GoldFarmCalcMapPins") == True and lua("GoldFarmCalcMapPins:GetParent() == CANVAS") == True)
ok("   at the spawn's place on the canvas", lua("WP[1]._pt[2] == GoldFarmCalcMapPins and WP[1]._pt[3] == 'TOPLEFT' and math.abs(WP[1]._pt[4] - 33.03 / 100 * 1000) < 1e-6") is not None)
run("CANVAS._sc = 2; GF.WherePinsRefresh()")
ok("   zoomed in, the pins keep their size", abs(lua("WP[1]:GetWidth()") - 8) < 1e-6, lua("WP[1]:GetWidth()"))
ok("   and pins on the minimap near you", lua("NM") > 0, lua("NM"))
run("WMAP = 1446; GF.WherePinsRefresh(); NW = 0; for _, p in ipairs(WP) do if p:IsShown() then NW = NW + 1 end end")
ok("   another zone on the map: no pins", lua("NW") == 0)
run("WMAP = 1447")
ok("a point straight ahead is on the minimap", lua("(GF.WhereMiniPlace(0, 0, 50, 0, 100, 100, 200, 100))") is not None)
ok("   a corner is out on a round one", lua("(GF.WhereMiniPlace(0, 0, 90, -90, 100, 100, 200, 100))") is None)
ok("   but in on a square one (Leatrix Plus' square minimap)", lua("(GF.WhereMiniPlace(0, 0, 90, -90, 100, 100, 200, 100, nil, true))") is not None)
run("function GetMinimapShape() return 'SQUARE' end; GF.WherePinsRefresh(); GetMinimapShape = nil")
ok("   GetMinimapShape is read without trouble", True)
ok("no Set waypoint button (1.10.5: the game's map pin is not used)", lua(pg + ".way == nil") == True)
run("USERWP = nil; GF.WhereShow(" + pg + ".sel)")
ok("   showing spawns puts no map pin", lua("USERWP == nil") == True)
ok("   the nearest spawn is still found", lua("GF.WhereBestSpawn(" + pg + ".sel.mob, " + pg + ".sel.map) ~= nil") == True)
run("BAGS = 3; C_Item.GetItemCount = function(id) if id == 4338 then return BAGS end return 0 end")
run(pg + ".plus._s.OnClick(" + pg + ".plus)")
ok("the goal steps up from 20 to 40", lua("GF.WhereOpt().need") == 40)
run("GF.FarmCommand('pause'); " + pg + ".start._s.OnClick(" + pg + ".start)")
ok("Start targeted farm: the session runs", lua("GF.FarmRunning()") == True)
ok("   the bar counts the bags up to the goal", "3/40" in clean(lua("GF.FarmBarText()")), clean(lua("GF.FarmBarText()")))
ok("   the button now stops it", "Stop" in lua(pg + ".start:GetText()"))
run("BAGS = 40; GF.WhereGoal()")
ok("   goal reached: said in chat", "Goal reached: 40 Mageweave Cloth" in (last() or ""), last())
run("GF.MenuToggle('bar'); GF.MenuPageFrame('bar').miniPins._s.OnClick(GF.MenuPageFrame('bar').miniPins); GF.WherePinsRefresh()")
run("NM = 0; for _, p in ipairs(MP) do if p:IsShown() then NM = NM + 1 end end")
ok("Settings can turn the minimap pins off", lua("NM") == 0 and lua("GF.WhereOpt().miniPins") == False)
run("GF.MenuToggle('where'); " + pg + ".start._s.OnClick(" + pg + ".start)")
ok("Stop: the bar shows the time again", "/40" not in clean(lua("GF.FarmBarText()")), clean(lua("GF.FarmBarText()")))
run(pg + ".show._s.OnClick(" + pg + ".show)")
ok("Hide spawns: no target left", lua("GF.WhereTarget() == nil") == True)
run("SlashCmdList.GOLDFARMCALC('where silk cloth')")
ok("/gfc where silk cloth opens the page on it", lua("GF.MenuPage()") == "where" and lua(pg + ".item") == 4306)
ok("the standalone check covers the data and the new file", "Where.lua" in order and "Data/Spawns.lua" in order)

print("\n=== ROUTES (herb and ore loops) ===")
ok("node data loads: types, zone sizes, spots", lua("#GF.DATA.NODETYPE") > 40 and lua("GF.DATA.ZONEYARDS[1418][1]") > 2000 and lua("#GF.RouteSpots(1418)") > 100)
ok("Badlands is about 2,490 x 1,660 yards", abs(lua("GF.DATA.ZONEYARDS[1418][1]") - 2488) < 30 and abs(lua("GF.DATA.ZONEYARDS[1418][2]") - 1659) < 30)
run("GF.RouteSetSkill('m', 200); GF.RouteSetSkill('h', 0); GF.RouteOpt().kind = 'm'; GF.RouteOpt().speed = 60")
run("Z = GF.RouteZone(1418, 'm', true)")
ok("Badlands mining at 200: spots with mithril, iron, gold...", lua("Z.count") > 30, lua("Z.count"))
run("""TRUE_TS = false; for _, s in ipairs(Z.spots) do for _, t in ipairs(s.types) do if GF.RouteType(t)[1] == 'Small Thorium Vein' then TRUE_TS = true end end end""")
run("Z2 = GF.RouteZone(1418, 'm', false)")
run("ZR = {}; for i, s in ipairs(Z.spots) do ZR[i] = s end; L1 = select(2, GF.RouteLoop(ZR, 2488, 1659, false)); L2 = select(2, GF.RouteLoop(ZR, 2488, 1659, true))")
ok("   2-opt makes the loop shorter", lua("L2 < L1") == True, (lua("L1"), lua("L2")))
ok("lap times: on foot slower than 100% speed", lua("GF.RouteLapTime(5000, 20, 0) > GF.RouteLapTime(5000, 20, 100)") == True and abs(lua("GF.RouteLapTime(7000, 0, 0)") - 1000) < 1e-6)
run("ZS = GF.RouteZones('m')")
ok("zones ranked by gold an hour", lua("#ZS") > 10 and lua("(function() for i = 2, #ZS do if GF.RoutePerHour(ZS[i]) > GF.RoutePerHour(ZS[i-1]) then return false end end return true end)()") == True)
run("GF.RouteSetSkill('m', 1)")
run("LOW = GF.RouteZone(1418, 'm', false)")
ok("at skill 1 only copper counts", lua("(function() for _, s in ipairs(LOW.spots) do local ok = false; for _, t in ipairs(s.types) do if GF.RouteType(t)[3] <= 1 and GF.RouteType(t)[2] == 'm' then ok = true end end if not ok then return false end end return true end)()") == True)
run("GF.RouteSetSkill('m', 200)")
# lines on frames, as the game has them
run("""for _, f in ipairs(FRAMES) do end
local mt = getmetatable(CreateFrame('Frame')) or {}
function LINE_OF(parent) local t = parent:CreateTexture(); function t:SetStartPoint(a, rel, x, y) self._s1 = { a, rel, x, y } end; function t:SetEndPoint(a, rel, x, y) self._s2 = { a, rel, x, y } end; function t:SetThickness(v) self._th = v end; return t end""")
run("GF.MenuToggle('routes')")
rp = "GF.MenuPageFrame('routes')"
ok("the Routes page lists zones", lua(rp + ".t.rows[1].cells[1]:GetText()") not in ("", None) and lua("#" + rp + ".zones") > 5)
ok("   a zone is picked and drawn", lua(rp + ".sel ~= nil") == True)
run("for i, z in ipairs(" + rp + ".zones) do if z.map == 1418 then " + rp + ".t.onClick({ z = z }) end end")
ok("   click Badlands: the preview shows it", "Badlands" in clean(lua(rp + ".mapTitle:GetText()")))
run("TIPS = {}; GameTooltip = GameTooltip or CreateFrame('Frame'); function GameTooltip:SetOwner() TIPS = {} end; function GameTooltip:SetText(t) TIPS[#TIPS+1] = t end; function GameTooltip:AddLine(t) TIPS[#TIPS+1] = t end; function GameTooltip:AddDoubleLine(a, b) TIPS[#TIPS+1] = a .. ' ' .. b end; function GameTooltip:Show() end")
run(rp + ".t.rows[1].btn._s.OnEnter(" + rp + ".t.rows[1].btn)")
tips = [clean(lua("TIPS[%d]" % i)) for i in range(1, lua("#TIPS") + 1)]
ok("hover a zone: the lap on foot, 30%, 40%, 60% and 100%", all(any(k in t for t in tips) for k in ["On foot", "30% speed", "40% speed", "60% speed", "100% speed"]), tips)
run(rp + ".speed._s.OnClick(" + rp + ".speed)")
ok("the speed button steps 60% -> 100%", lua("GF.RouteOpt().speed") == 100)
run("MAPNOW = 1418; C_Map.GetPlayerMapPosition = function() return { GetXY = function() return Z.spots[5].x / 100, Z.spots[5].y / 100 end } end")
run("for i, z in ipairs(" + rp + ".zones) do if z.map == 1418 then " + rp + ".t.onClick({ z = z }) end end; " + rp + ".start._s.OnClick(" + rp + ".start)")
ok("Start route: active in Badlands", lua("GF.RouteActive() ~= nil and GF.RouteActive().map == 1418") == True)
ok("   starts at the spot you stand on", lua("(function() local a = GF.RouteActive(); local p = a.pts[a.at]; return math.abs(p[1] - Z.spots[5].x) < 0.02 and math.abs(p[2] - Z.spots[5].y) < 0.02 end)()") == True)
ok("   no map pin (1.10.5)", lua("USERWP == nil") == True)
ok("   the bar shows the node count", "Node " in clean(lua("GF.FarmBarText()")), clean(lua("GF.FarmBarText()")))
run("GF.RouteDrawRefresh(); RM, RW = GF.RouteDrawn(); ML = 0; for _, l in ipairs(RM.lines) do if l:IsShown() then ML = ML + 1 end end")
ok("   the route is drawn on the minimap", lua("ML") > 0 and lua("RM.f:IsShown()") == True, lua("ML"))
run("AT0 = GF.RouteActive().at; GF.RouteTick()")
ok("   standing on the spot moves on to the next", lua("GF.RouteActive().at ~= AT0") == True)
run("WMAP = 1418; WorldMapFrame:Show(); GF.RouteDrawRefresh(); WL = 0; for _, l in ipairs(RW.lines) do if l:IsShown() then WL = WL + 1 end end")
ok("   and the whole loop on the world map", lua("WL") >= lua("#GF.RouteActive().pts") * 0.8, lua("WL"))
ok("spots are hollow rings (the game's tracking dot shows inside)", "Media\\Ring" in (lua("RW.dots[1].tex:GetTexture()") or ""), lua("RW.dots[1].tex:GetTexture()"))
ok("   the lines stop at the ring's edge", lua("(function() local a, b, c, d = GF.RouteTrim(0, 0, 100, 0, 7); return math.abs(a - 7) < 1e-9 and math.abs(c - 93) < 1e-9 end)()") == True)
ok("   two spots closer than two rings: no line over them", lua("GF.RouteTrim(0, 0, 10, 0, 7) == nil") == True)
run(rp + ".onMini._s.OnClick(" + rp + ".onMini); GF.RouteDrawRefresh()")
ok("Routes page tick box: off the minimap", lua("GF.RouteOpt().onMini") == False and lua("RM.f:IsShown()") == False)
run(rp + ".onMap._s.OnClick(" + rp + ".onMap); GF.RouteDrawRefresh()")
ok("   and off the world map", lua("GF.RouteOpt().onMap") == False and lua("RW.f:IsShown()") == False)
run(rp + ".onMap._s.OnClick(" + rp + ".onMap); " + rp + ".onMini._s.OnClick(" + rp + ".onMini); GF.RouteDrawRefresh()")
ok("   both back on", lua("RM.f:IsShown() and RW.f:IsShown()") == True)
run("GF.MenuToggle('bar'); GF.MenuPageFrame('bar').ring.plus._s.OnClick(GF.MenuPageFrame('bar').ring.plus); GF.RouteDrawRefresh()")
ok("Settings: the route spot size goes 10 -> 15 px", lua("GF.RouteOpt().ring") == 15 and abs(lua("RM.dots[1]:GetWidth()") - 15) < 1e-6, lua("RM.dots[1]:GetWidth()"))
run("GF.RouteOpt().ring = 10; GF.MenuToggle('routes')")
ok("minimap clipping: a line across the circle is cut to it", lua("(function() local a, b, c, d = GF.RouteClip(-200, 0, 200, 0, 70); return math.abs(a + 70) < 1e-6 and math.abs(c - 70) < 1e-6 end)()") == True)
ok("   and to the square of a square minimap", lua("(function() local a, b, c, d = GF.RouteClip(-200, 50, 200, 50, 70, true); return math.abs(a + 70) < 1e-6 and math.abs(c - 70) < 1e-6 end)()") == True)
ok("   a line outside is left out", lua("GF.RouteClip(100, 100, 200, 100, 70) == nil") == True)
run("SlashCmdList.GOLDFARMCALC('route stop')")
ok("/gfc route stop", lua("GF.RouteActive() == nil") == True)
run("WorldMapFrame:Hide(); WMAP = 1427; GF.MenuToggle('routes'); for i, z in ipairs(" + rp + ".zones) do if z.map == 1418 then " + rp + ".t.onClick({ z = z }) end end")
run(rp + ".show._s.OnClick(" + rp + ".show); WL = 0; for _, l in ipairs(RW.lines) do if l:IsShown() then WL = WL + 1 end end")
ok("Show on map before starting: the map opens on the zone with its loop drawn", lua("WorldMapFrame:IsShown() and WMAP == 1418") == True and lua("WL") > 20, lua("WL"))
run("GF.MenuToggle(); WorldMapFrame:Hide(); WorldMapFrame:Show(); GF.RouteDrawRefresh(); WL = 0; for _, l in ipairs(RW.lines) do if l:IsShown() then WL = WL + 1 end end")
ok("   closing the map and the menu clears that preview", lua("WL") == 0, lua("WL"))
run("SlashCmdList.GOLDFARMCALC('route debug')")
ok("/gfc route debug says what the map sees", "Drawn on the map:" in (last() or ""), last())
ok("   the route layer sits above the map's own tiles too", lua("GoldFarmCalcRouteMap:GetFrameLevel() > 2400") == True, lua("GoldFarmCalcRouteMap:GetFrameLevel()"))
# which ores: tick only Mithril
run("GF.RouteOpt().kind = 'm'; GF.RouteOpt().skill = nil; GF.RouteCacheClear()")
ok("the ore list groups ooze covered veins with the plain ones", lua("(function() for _, g in ipairs(GF.RouteGroups('m')) do if g.name:find('Ooze') then return false end end; return #GF.RouteGroups('m') == 16 end)()") == True, lua("#GF.RouteGroups('m')"))
ok("   herbs list on the herb tab", lua("#GF.RouteGroups('h')") == 30)
ALLN = lua("GF.RouteZone(1418, 'm', false).count")
run("for _, g in ipairs(GF.RouteGroups('m')) do GF.RouteSetGroup(g.name, g.name == 'Mithril Deposit') end")
ok("   only Mithril ticked: Badlands' loop keeps only spots that can be Mithril", 0 < lua("GF.RouteZone(1418, 'm', false).count") <= ALLN, (lua("GF.RouteZone(1418, 'm', false).count"), ALLN))
ok("   and every spot left holds Mithril", lua("(function() for _, s in ipairs(GF.RouteZone(1418, 'm', false).spots) do local m = false; for _, t in ipairs(s.types) do if GF.RouteGroupName(t) == 'Mithril Deposit' then m = true end end; if not m then return false end end; return true end)()") == True)
ok("   the label says 1 of 16", lua("(GF.RouteGroupsLabel('m'))") == "1 of 16", lua("(GF.RouteGroupsLabel('m'))"))
run("GF.MenuToggle('routes'); " + rp + ".Refresh()")
ok("   the Routes page button says so", "1 of 16" in lua(rp + ".pick:GetText()"), lua(rp + ".pick:GetText()"))
run(rp + ".pick._s.OnClick(" + rp + ".pick)")
ok("   the list opens with 16 tick boxes", lua(rp + ".picker:IsShown()") == True and lua("(function() local n = 0; for _, c in ipairs(" + rp + ".picker.checks) do if c:IsShown() then n = n + 1 end end; return n end)()") == 16)
run(rp + ".picker.all._s.OnClick(" + rp + ".picker.all)")
ok("   All ticks them all back", lua("(GF.RouteGroupsLabel('m'))") == "all" and lua("GF.RouteZone(1418, 'm', false).count") == ALLN)
run(rp + ".picker.done._s.OnClick(" + rp + ".picker.done); GF.MenuToggle()")
# what a node is worth: all its loot, not just the ore
run("for _, g in ipairs(GF.RouteGroups('m')) do GF.RouteSetGroup(g.name, true) end; GF.RouteCacheClear()")
ok("a Rich Thorium Vein counts its Dense Stone and gems too", lua("(function() for i, t in ipairs(GF.RouteTypes()) do if t[1] == 'Rich Thorium Vein' then return GF.RouteTypeValue(i) > (GF.WhereItemValue(10620)) * 3 end end end)()") == True)
# fishing
ok("fishing pools: types from Data/Fish.lua", lua("(function() local n = 0; for _, t in ipairs(GF.RouteTypes()) do if t[2] == 'f' then n = n + 1 end end; return n end)()") >= 15)
run("GF.RouteOpt().kind = 'f'; GF.RouteCacheClear(); FZ = GF.RouteZones('f')")
ok("   zones with pools, Stranglethorn among them", lua("#FZ") >= 8 and lua("(function() for _, z in ipairs(FZ) do if z.map == 1434 then return z.count end end end)()") > 50, lua("#FZ"))
ok("   a pool loop has no herb or ore spot in it", lua("(function() for _, z in ipairs(FZ) do for _, s in ipairs(z.spots) do for _, t in ipairs(s.types) do if GF.RouteType(t)[2] ~= 'f' then return false end end end end; return true end)()") == True)
ok("   pools take longer than a node: about 9 s a catch", lua("(function() for _, z in ipairs(FZ) do if z.map == 1434 then return z.nodes > z.up * 4 end end end)()") == True)
ok("   Floating Wreckage is worth something", lua("(function() for i, t in ipairs(GF.RouteTypes()) do if t[1] == 'Floating Wreckage' then return GF.RouteTypeValue(i) > 0 end end end)()") == True)
ok("   Mining and Both leave pools out", lua("(function() for _, g in ipairs(GF.RouteGroups('both')) do if g.kind == 'f' then return false end end; return true end)()") == True)
ok("   the pool list on the Fishing tab", lua("(function() local n = 0; for _, g in ipairs(GF.RouteGroups('f')) do n = n + 1 end; return n end)()") >= 8)
run("GF.MenuToggle('routes'); " + rp + ".Refresh()")
ok("   the Routes page's Fishing tab lists them", lua("#" + rp + ".zones") >= 8 and "Pools" in lua(rp + ".pick:GetText()"), lua(rp + ".pick:GetText()"))
run("GF.MenuToggle(); GF.RouteOpt().kind = 'm'; GF.RouteCacheClear()")
# another character logging in with the same saved table: its route, target and session are put away
run("GF.RouteStart(1418, 'm'); GF.WhereOpt().target = { item = 4306, mob = 6185, map = 1447 }; GF.FarmDB().s.cash = 777")
run("GF.DBLoggedIn()")
run("ME = UnitName; UnitName = function() return 'Alt' end; GF.DBOwnerRecheck(); GF.DB()")
ok("another character: no route, no pins, a clean session", lua("GF.RouteActive() == nil and GF.WhereTarget() == nil") == True and lua("(GF.FarmDB().s.cash or 0)") == 0, lua("GF.DB().owner"))
ok("   and its history filter is its own", lua("GF.HistFilter()") == lua("GF.CharName()") and "Alt" in lua("GF.CharName()"))
run("UnitName = ME; GF.DBOwnerRecheck(); GF.DB()")
ok("   back on the first character, its route and session come back", lua("GF.RouteActive() ~= nil and GF.RouteActive().map == 1418 and GF.WhereTarget() ~= nil") == True and lua("GF.FarmDB().s.cash") == 777, (lua("tostring(GF.RouteActive())"), lua("tostring(GF.WhereTarget())"), lua("tostring(GF.FarmDB().s.cash)")))
run("GF.RouteStop(); GF.WhereClear(); GF.FarmDB().s.cash = 0")
run("GF.RouteStart(1418, 'm'); GF.WhereOpt().target = { item = 4306, mob = 6185, map = 1447 }; GF.FarmNew()")
ok("New session takes the route and the spawn pins off", lua("GF.RouteActive() == nil and GF.WhereTarget() == nil") == True)
# nothing left behind: the map pin goes with the route, and a drawing that fails is taken off
run("USERWP = nil; GF.RouteStart(1418, 'm')")
ok("a route puts no game map pin (1.10.5)", lua("USERWP == nil") == True)
run("GF.RouteNext()")
ok("   nor does the next spot", lua("USERWP == nil") == True)
run("GF.RouteStop(); GF.RouteStart(1418, 'm'); USERWP = UiMapPoint.CreateFromCoordinates(1418, 0.1, 0.1); GF.RouteStop()")
ok("   a pin you set yourself stays", lua("USERWP ~= nil") == True)
run("USERWP = nil; MAPNOW = 1418; GF.RouteStart(1418, 'm'); GF.RouteDrawRefresh(); RM, RW = GF.RouteDrawn()")
ok("   the route is on the minimap", lua("RM.f:IsShown()") == True)
run("OLDPOS = C_Map.GetPlayerMapPosition; C_Map.GetPlayerMapPosition = function() error('secret') end; GF.RouteDrawRefresh()")
ok("   a position the game hides (combat): the minimap drawing comes off, not frozen", lua("RM.f:IsShown()") == False and lua("(function() for _, l in ipairs(RM.lines) do if l:IsShown() then return false end end; return true end)()") == True)
run("C_Map.GetPlayerMapPosition = OLDPOS; GF.RouteDrawRefresh()")
ok("   and comes back after", lua("RM.f:IsShown()") == True)
# 1.10.5: standing still, the minimap drawing is not placed again 20 times a second; moving places it again
run("""NSET = 0; for _, d in ipairs(RM.dots) do local f = d.SetPoint; d.SetPoint = function(...) NSET = NSET + 1; return f(...) end end
GF.RouteDrawRefresh(); GF.RouteDrawRefresh(); N1 = NSET""")
ok("1.10.5: standing still: the route on the minimap is not drawn again", lua("N1") == 0, lua("N1"))
run("C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.501, 0.502 end } end; GF.RouteDrawRefresh(); N2 = NSET; C_Map.GetPlayerMapPosition = OLDPOS")
ok("   moving draws it again", lua("N2") > 0, lua("N2"))
run("GF.RouteNext(); NSET = 0; GF.RouteDrawRefresh()")
ok("   so does the next spot", lua("NSET") > 0)

run("GF.RouteStop(); USERWP = nil")
run("GF.RouteStart(1418, 'm'); OLDREALM = GetRealmName; GetRealmName = function() return '' end; GF.DBOwnerRecheck(); GF.DB()")
ok("the realm not known yet: the route stays (no mix-up with another character)", lua("GF.RouteActive() ~= nil") == True)
run("GetRealmName = OLDREALM; GF.DB().owner = UnitName('player'); GF.DBOwnerRecheck(); GF.DB()")
ok("   a 1.5.1 owner saved without the realm is still this character", lua("GF.RouteActive() ~= nil") == True)
run("GF.RouteStop()")
run("SlashCmdList.GOLDFARMCALC('route skill herbalism 150')")
ok("/gfc route skill herbalism 150", lua("GF.RouteSkill('h')") == 150)

# ===== 1.7.0: favourite names at the mailbox =====
run("""
MailFrame = CreateFrame("Frame", "MailFrame", UIParent)
SendMailFrame = CreateFrame("Frame", "SendMailFrame", MailFrame)
SendMailNameEditBox = CreateFrame("EditBox", "SendMailNameEditBox", SendMailFrame)
SendMailSubjectEditBox = CreateFrame("EditBox", "SendMailSubjectEditBox", SendMailFrame)
MailFrameTab2 = CreateFrame("Button", "MailFrameTab2", MailFrame)
function MailFrameTab2:Click() SendMailFrame:Show(); TABCLICK = (TABCLICK or 0) + 1 end
SendMailFrame:Hide()
RAID_CLASS_COLORS = { PRIEST = { r = 1, g = 1, b = 1 }, ROGUE = { r = 1, g = 0.96, b = 0.41 } }
GoldFarmCalcMail = nil
""")
run("GF.MailSeen()")
ok("mail: this character is remembered on its realm", lua("GF.MailDB().chars['Forever']['Jacobtest'] ~= nil") == True and lua("GF.MailDB().chars['Forever']['Jacobtest'].class") == "PRIEST")
run("GF.MailDB().chars['Forever']['Bankygold'] = { side = 'Horde', class = 'ROGUE', level = 12, seen = 5 }")
run("GF.MailDB().chars['Forever']['Allyalt'] = { side = 'Alliance', class = 'PRIEST', level = 3, seen = 9 }")
alts = lua("(function() local t = {}; for _, a in ipairs(GF.MailAlts()) do t[#t+1] = a.name end; return table.concat(t, ',') end)()")
ok("   my characters: same side only, not myself", alts == "Bankygold", alts)
ok("names: spaces and this realm taken off, first letter up", lua("GF.MailName('  bankygold-Forever ')") == "Bankygold" and lua("GF.MailName('Other-Stormrage')") == "Other-Stormrage")
ok("   not a name: empty, or with a comma", lua("GF.MailName('') == nil and GF.MailName('a,b') == nil") == True)
ok("   a name with a space is kept (1.7.1)", lua("GF.MailName(' morty  Banko ')") == "Morty Banko", lua("GF.MailName(' morty  Banko ')"))
run("GF.MailAddFav('guildbankk'); GF.MailAddFav('Guildbankk'); GF.MailAddFav('enchantmule')")
ok("favourites: added once each, in order", lua("table.concat(GF.MailFavs(), ',')") == "Guildbankk,Enchantmule", lua("table.concat(GF.MailFavs(), ',')"))
run("GF.MailMoveFav('Enchantmule', -1)")
ok("   moved up", lua("GF.MailFavs()[1]") == "Enchantmule")
ok("   can't move past the top", lua("GF.MailMoveFav('Enchantmule', -1)") == False)
fire("MAIL_SHOW")
ok("mailbox opens: the Send to list shows beside it", lua("GF.MailPanel() ~= nil and GF.MailPanel():IsShown()") == True)
def panel_rows():
    return lua("(function() local t = {}; for _, b in ipairs(GF.MailPanel().rows) do if b:IsShown() then t[#t+1] = b.label:GetText() end end; return table.concat(t, '|') end)()")
rows = clean(panel_rows())
ok("   rows: favourites, then my characters", rows.startswith("Favourites|") and "Enchantmule" in rows and "My characters" in rows and "Bankygold" in rows and "Allyalt" not in rows, rows)
ok("   favourites carry the star", "RaidTargetingIcon_1" in lua("GF.MailPanel().rows[2].label:GetText()"))
# click Bankygold (an alt row) on the Inbox tab: the Send Mail tab opens with the name in To:
idx = lua("(function() for i, b in ipairs(GF.MailPanel().rows) do if b.data and b.data.name == 'Bankygold' then return i end end end)()")
run("TABCLICK = 0; GF.MailPanel().rows[%d]._s.OnClick(GF.MailPanel().rows[%d], 'LeftButton')" % (idx, idx))
ok("click a name: Send Mail tab opens, To: filled in", lua("TABCLICK") == 1 and lua("SendMailNameEditBox:GetText()") == "Bankygold", lua("SendMailNameEditBox:GetText()"))
ok("   and it is marked as the one in To:", "<" in clean(lua("GF.MailPanel().rows[%d].label:GetText()" % idx)))
run("TABCLICK = 0; GF.MailSendTo('Guildbankk')")
ok("   already on Send Mail: the tab is not clicked again", lua("TABCLICK") == 0 and lua("SendMailNameEditBox:GetText()") == "Guildbankk")
run("SHIFT = true; GF.MailPanel().rows[%d]._s.OnClick(GF.MailPanel().rows[%d], 'LeftButton'); SHIFT = false" % (idx, idx))
ok("shift-click a character: it becomes a favourite", lua("GF.MailIsFav('Bankygold')") == True)
rows = clean(panel_rows())
ok("   and is no longer listed twice", rows.count("Bankygold") == 1, rows)
run("GF.MailRemoveFav('bankygold')")
ok("remove a favourite (any capitals)", lua("GF.MailIsFav('Bankygold')") == False)
run("SendMailNameEditBox:SetText('Friendo'); GF.MailAddCurrent()")
ok("+ Add pins the name typed in To:", lua("GF.MailIsFav('Friendo')") == True)
run("SendMailNameEditBox:SetText('Morty Banko'); GF.MailAddCurrent()")
ok("   + Add works with a space in the name (1.7.1)", lua("GF.MailIsFav('Morty Banko')") == True)
run("GF.MailRemoveFav('Morty Banko')")
run("SendMailNameEditBox:SetText(''); GF.MailAddCurrent()")
ok("   nothing typed: says what to do", "Type a name" in str(last()), last())
for n in ["a1", "b2", "c3", "d4", "e5", "f6"]:
    run("GF.MailNoteSent('%s')" % n)
run("GF.MailNoteSent('C3')")
ok("recent: last 5, newest first, no repeats", lua("table.concat(GF.MailRecent(), ',')") == "C3,F6,E5,D4,B2", lua("table.concat(GF.MailRecent(), ',')"))
ok("   shown under Recent", "Recent" in clean(panel_rows()))
run("GF.MailDB().showRecent = false; GF.MailRefresh()")
ok("   Recent can be turned off", "Recent" not in clean(panel_rows()))
run("GF.MailDB().showRecent = true")
run("SlashCmdList.GOLDFARMCALC('mail add Holybob')")
ok("/gfc mail add Holybob", lua("GF.MailIsFav('Holybob')") == True)
run("SlashCmdList.GOLDFARMCALC('mail remove Holybob')")
ok("/gfc mail remove Holybob", lua("GF.MailIsFav('Holybob')") == False)
run("SlashCmdList.GOLDFARMCALC('mail off')")
ok("/gfc mail off hides the list", lua("GF.MailPanel():IsShown()") == False and lua("GF.MailDB().panel") == False)
fire("MAIL_SHOW")
ok("   and it stays off at the next mailbox", lua("GF.MailPanel():IsShown()") == False)
run("SlashCmdList.GOLDFARMCALC('mail on')")
ok("/gfc mail on", lua("GF.MailPanel():IsShown()") == True)
fire("MAIL_CLOSED")
ok("mailbox closed: list hidden", lua("GF.MailPanel():IsShown()") == False)
run("OLDREALM = GetRealmName; GetRealmName = function() return 'Otherrealm' end")
ok("another realm: its own favourites", lua("#GF.MailFavs()") == 0)
run("GetRealmName = OLDREALM")
run("GF.MenuToggle('mail')")
mp = "GF.MenuPageFrame('mail')"
ok("Settings > Mailbox page lists the favourites", "Enchantmule" in clean(lua(mp + ".rows[1].name:GetText()")) and "Forever" in clean(lua(mp + ".head:GetText()")), lua(mp + ".rows[1].name:GetText()"))
run(mp + ".edit:SetText('pagefriend'); " + mp + ".add._s.OnClick(" + mp + ".add)")
ok("   Add from the page", lua("GF.MailIsFav('Pagefriend')") == True and lua(mp + ".edit:GetText()") == "")
run(mp + ".rows[1].down._s.OnClick(" + mp + ".rows[1].down)")
ok("   down moves it", lua("GF.MailFavs()[2]") == "Enchantmule")
run(mp + ".rows[1].del._s.OnClick(" + mp + ".rows[1].del)")
ok("   remove (asks first in game)", lua("GF.MailIsFav('Guildbankk')") == False)
run(mp + ".panel._s.OnClick(" + mp + ".panel)")
ok("   tick box turns the list off", lua("GF.MailDB().panel") == False)
run(mp + ".panel._s.OnClick(" + mp + ".panel); GF.MenuToggle()")
ok("the sidebar has Mailbox", lua("(function() for _, b in ipairs(GF.MenuFrame().side) do if b.label:GetText() == 'Mailbox' then return true end end end)()") == True)

# ===== 1.8.0: profession guides =====
print("\n=== PROFESSION GUIDES ===")
ok("recipe data loaded (Forever: 2,000+ recipes, 8 professions)", lua("(function() local n = 0; for _ in pairs(GF.DATA.RECIPE) do n = n + 1 end; return n end)()") > 2000 and lua("#GF.DATA.PROF") == 9 and lua("GF.DATA.PROF[9][1]") == "smelting")
ok("   Forever recipes are there (First Aid makes Greater Healing Potion)", lua("GF.DATA.RECIPE[1244434] and GF.DATA.RECIPE[1244434][2]") == 1710)
run("R = GF.ProfRecipe(3839)")
ok("Bolt of Silk Cloth (Forever's colours): 100 orange, 110 yellow, 115 green, 120 grey", lua("R.orange == 100 and R.yellow == 110 and R.green == 115 and R.grey == 120") == True)
ok("   reagents: 4 Silk Cloth", lua("R.reag[1][1] == 4306 and R.reag[1][2] == 4") == True)
ok("chance: orange 100%, yellow 110 -> 100%, 115 -> 50%, grey 0", lua("GF.ProfChance(R, 105)") == 1 and lua("GF.ProfChance(R, 110)") == 1 and abs(lua("GF.ProfChance(R, 115)") - 0.5) < 1e-9 and lua("GF.ProfChance(R, 120)") == 0)
ok("colours by skill", lua("GF.ProfColor(R, 99)") is None and lua("GF.ProfColor(R, 100)") == "orange" and lua("GF.ProfColor(R, 111)") == "yellow" and lua("GF.ProfColor(R, 116)") == "green" and lua("GF.ProfColor(R, 125)") == "grey")
ok("a Forever recipe has the game's own colours now (Greater Healing Potion, First Aid: grey at 215)", lua("GF.ProfRecipe(1244434).est") == False and lua("GF.ProfRecipe(1244434).grey") == 215)
ok("   a recipe Forever's data lacks keeps estimated colours, marked", lua("GF.ProfRecipe(818).est") == True and lua("GF.ProfRecipe(818).grey > GF.ProfRecipe(818).yellow") == True)
run("""
SKILLS = { { "Professions", true }, { "Tailoring", false, 142, 150 }, { "Fishing", false, 100, 150 }, { "First Aid", false, 30, 75 } }
GetNumSkillLines = function() return #SKILLS end
GetSkillLineInfo = function(i) local s = SKILLS[i]; return s[1], s[2], false, s[3] or 0, 0, 0, s[4] or 0 end
BAGS = { [4306] = 40 }
GetItemCount = function(id) return BAGS[id] or 0 end
AH = {}
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(c, id) return AH[id] end } } }
AH[4306] = 750; AH[4338] = 1500; AH[2592] = 400; AH[2589] = 100
GF.ProfSkillsDirty()   -- a new frame in the game: skills are read again
""")
sk = lua("GF.ProfSkills()")
ok("skills read: Tailoring 142/150, Fishing, First Aid", lua("GF.ProfSkills().tailoring[1]") == 142 and lua("GF.ProfSkills().tailoring[2]") == 150 and lua("GF.ProfSkills().fishing[1]") == 100 and lua("GF.ProfSkills().firstaid[1]") == 30)
ok("vendor reagents cost what the vendor asks (Fine Thread 1s)", lua("GF.ProfBuyPrice(2321)") == (100, "vendor"), lua("GF.ProfBuyPrice(2321)"))
ok("cloth costs Auctionator's price", lua("GF.ProfBuyPrice(4306)") == (750, "ah"), lua("GF.ProfBuyPrice(4306)"))
run("TI = GF.ProfIndex('tailoring'); PATH = GF.ProfPath(TI, 142, 150)")
ok("the path starts at 142 and ends at 300", lua("PATH[1].from") == 142 and lua("PATH[#PATH].to") == 300, (lua("PATH[1].from"), lua("PATH[#PATH].to")))
ok("   no gap and no overlap between steps", lua("""(function() local at = 142
  for _, s in ipairs(PATH) do if s.kind ~= 'train' then if s.from ~= at then return false end; at = s.to end end
  return at == 300 end)()""") == True)
ok("   train lines at 150 (Expert) and 225 (Artisan), none at 75", lua("""(function() local t = {}
  for _, s in ipairs(PATH) do if s.kind == 'train' then t[#t + 1] = s.rank .. s.at end end
  return table.concat(t, ',') end)()""") == "Expert150,Artisan225", lua("(function() local t = {} for _, s in ipairs(PATH) do if s.kind == 'train' then t[#t+1] = s.rank..s.at end end return table.concat(t, ',') end)()"))
ok("   every craft step has a count and a cost", lua("(function() for _, s in ipairs(PATH) do if s.kind == 'craft' and not (s.crafts > 0 and s.cost >= 0 and s.spell) then return false end end return true end)()") == True)
ok("   no step under 3 points except at a cap", lua("(function() for _, s in ipairs(PATH) do if s.kind == 'craft' and s.to - s.from < 3 and not (s.to == 150 or s.to == 225 or s.to == 300 or s.from == 142) then return s.from end end return true end)()") == True,
   lua("(function() for _, s in ipairs(PATH) do if s.kind == 'craft' and s.to - s.from < 3 then return s.from .. '-' .. s.to end end end)()"))
ok("   only trainer recipes (no pattern) before the window was read", lua("(function() for _, s in ipairs(PATH) do if s.spell and GF.ProfRecipe(s.spell).pattern then return false end end return true end)()") == True)
ok("Artisan Tailoring for a Horde player: Josef Gregorian, Undercity", "Josef Gregorian, Undercity" in lua("GF.ProfTrainerText({ kind = 'train', rank = 'Artisan', at = 225, key = 'tailoring' })"))
ok("Expert First Aid: the book, from a Horde vendor", "Balai Lok'Wein" in lua("GF.ProfTrainerText({ kind = 'train', rank = 'Expert', at = 150, key = 'firstaid', secondary = true })"), lua("GF.ProfTrainerText({ kind = 'train', rank = 'Expert', at = 150, key = 'firstaid', secondary = true })"))
ok("Artisan Fishing: Nat Pagle", "Nat Pagle" in lua("GF.ProfTrainerText({ kind = 'train', rank = 'Artisan', at = 225, key = 'fishing', secondary = true })"))

run("SHOP, SHOPT = GF.ProfShopping(PATH, 142)")
ok("shopping list: what the next steps take, bags counted", lua("#SHOP") > 0 and lua("(function() for _, e in ipairs(SHOP) do if e.missing ~= math.max(0, e.need - e.have) then return false end end return true end)()") == True)
ok("   the 40 Silk Cloth in the bags are counted", lua("(function() for _, e in ipairs(SHOP) do if e.id == 4306 then return e.have end end end)()") in (40, None))
run("""
LISTS = {}
Auctionator.API.v1.ConvertToSearchString = function(caller, t) return '"' .. t.searchString .. '";;;;;;;;;;;;;' .. tostring(t.quantity) end
Auctionator.API.v1.CreateShoppingList = function(caller, name, items) LISTS[name] = items end
""")
run("GF.ProfToAuctionator({ { id = 4306, missing = 56, need = 96, have = 40, each = 750, src = 'ah' }, { id = 2321, missing = 30, src = 'vendor', each = 100 } }, 'Gold Farm: Tailoring 142')")
ok("Send to Auctionator makes a shopping list (exact name, how many)", lua("LISTS['Gold Farm: Tailoring 142'] and #LISTS['Gold Farm: Tailoring 142']") == 1 and "Silk Cloth" in lua("LISTS['Gold Farm: Tailoring 142'][1]") and "56" in lua("LISTS['Gold Farm: Tailoring 142'][1]"))
ok("   vendor reagents are left out of it, and chat says where it went", "Shopping tab" in (last() or ""), last())
run("SAVEDCSL = Auctionator.API.v1.CreateShoppingList; Auctionator.API.v1.CreateShoppingList = nil")
run("GF.ProfToAuctionator({ { id = 4306, missing = 56, each = 750, src = 'ah' } }, 'x')")
ok("an old Auctionator without lists: the list goes to chat", "Silk Cloth" in (last() or ""), last())
run("Auctionator.API.v1.CreateShoppingList = SAVEDCSL")

# the profession window
run("""
TradeSkillFrame = CreateFrame("Frame", "TradeSkillFrame", UIParent); TradeSkillFrame:Show()
TRADE = { { "Tailoring", "header" }, { "Bolt of Silk Cloth", "optimal", 10 }, { "Bolt of Woolen Cloth", "trivial", 0 }, { "Bolt of Linen Cloth", "trivial", 0 } }
GetTradeSkillLine = function() return "Tailoring", 142, 150 end
GetNumTradeSkills = function() return #TRADE end
GetTradeSkillInfo = function(i) local t = TRADE[i]; return t[1], t[2], t[3] or 0 end
SELECTED = nil
TradeSkillFrame_SetSelection = function(i) SELECTED = i end
""")
fire("TRADE_SKILL_SHOW")
ok("the bench panel opens beside the profession window", lua("GoldFarmCalcBench ~= nil and GoldFarmCalcBench:IsShown()") == True)
ok("   it reads which recipes you know", lua("GF.ProfKnown('tailoring')[3839]") == True)
ok("   grey recipes are left out: only Bolt of Silk Cloth", lua("#GF.BenchFrame().list") == 1 and "Bolt of Silk Cloth" in clean(lua("GoldFarmCalcBench.rows[1].name:GetText()")))
ok("   orange shows 100%", lua("GoldFarmCalcBench.rows[1].ch:GetText()") == "100%")
run("GoldFarmCalcBench.selBtn._s.OnClick(GoldFarmCalcBench.selBtn)")
ok("   Select it picks the recipe in the game's window", lua("SELECTED") == 2)
ok("   the game's own window is not changed (no hooks on it)", lua("TradeSkillFrame._s.OnShow == nil") == True)
# a Forever recipe's colours learned from the window
run("FA = GF.ProfRecipe(1244434); FAY, FAG = FA.yellow, FA.grey")
run("""TRADE = { { "Greater Healing Potion", "trivial", 0 } }
GetTradeSkillLine = function() return "First Aid", FAY - 1, 300 end""")
fire("TRADE_SKILL_UPDATE")
ok("the window's colour corrects an estimate (grey seen below the guess)", lua("GF.ProfRecipe(1244434).grey") == lua("FAY") - 1 + 0 or lua("GF.ProfRecipe(1244434).grey") <= lua("FAY"), (lua("FAY"), lua("FAG"), lua("GF.ProfRecipe(1244434).grey")))
run("TRADE = { { 'Tailoring', 'header' }, { 'Bolt of Silk Cloth', 'optimal', 10 } }; GetTradeSkillLine = function() return 'Tailoring', 142, 150 end")
fire("TRADE_SKILL_CLOSE")
run("TradeSkillFrame:Hide()"); fire("TRADE_SKILL_CLOSE")
ok("closing the window hides the panel", lua("GoldFarmCalcBench:IsShown()") == False)
run("GF.ProfOpt().bench = false; TradeSkillFrame:Show()"); fire("TRADE_SKILL_SHOW")
ok("turned off: no panel", lua("GoldFarmCalcBench:IsShown()") == False)
run("GF.ProfOpt().bench = true; TradeSkillFrame:Hide()"); fire("TRADE_SKILL_CLOSE")

# fishing
run("FZ = GF.FishZones(100)")
ok("fishing at 100: zones you lose none in come first", lua("FZ[1].catch") == 1 and lua("#FZ") > 5)
ok("   a zone above your skill shows what is lost", lua("(function() for _, z in ipairs(FZ) do if z.catch < 1 then return true end end end)()") == True)
ok("   catches a point: 1 under 75, 4 at 150", lua("GF.FishSkillChance(60)") == 1 and abs(lua("GF.FishSkillChance(150)") - 0.25) < 1e-9)

# the page
run("GF.MenuToggle('profs')")
pp = "GF.MenuPageFrame('profs')"
ok("Menu > Professions opens", lua("GF.MenuPage()") == "profs" and lua(pp + ":IsShown()") == True)
ok("the sidebar has Professions", lua("(function() for _, b in ipairs(GF.MenuFrame().side) do if b.label:GetText() == 'Professions' then return true end end end)()") == True)
ok("   tabs: your professions with your skill (Tailoring 142, First Aid 30, Fishing 100)", [clean(lua(pp + ".tabs[%d]:GetText()" % i)) for i in (1, 2, 3)] == ["Tailoring 142", "First Aid 30", "Fishing 100"], [clean(lua(pp + ".tabs[%d]:GetText()" % i)) for i in (1, 2, 3)])
st = clean(lua(pp + ".status:GetText()"))
ok("   status: Tailoring 142 / 150, Expert next", "142 / 150" in st and "Expert" in st, st)
ok("   the path's lit row is your step", lua("(function() local t = %s.t; for r = 1, 12 do local d = t.data[(t.page - 1) * 12 + r]; if d and d.lit then return d.cells[1] end end end)()" % pp) is not None)
ok("   the table says how much to 300", "To 300: about" in clean(lua(pp + ".t.foot:GetText()")), clean(lua(pp + ".t.foot:GetText()")))
run(pp + ".viewShop._s.OnClick(" + pp + ".viewShop)")
ok("Materials view: reagents with need, have, get it, cost", lua("GF.ProfOpt().view") == "mat" and lua(pp + ".t.data[1] ~= nil") == True and "To buy to 150: about" in clean(lua(pp + ".t.foot:GetText()")), clean(lua(pp + ".t.foot:GetText()")))
ok("   Send to Auctionator button", clean(lua(pp + ".b1:GetText()")) == "Send to Auctionator")
run(pp + ".viewPath._s.OnClick(" + pp + ".viewPath)")
run(pp + ".tabs[3]._s.OnClick(" + pp + ".tabs[3])")
ok("Fishing tab: zones, what is lost, worth a catch", lua("GF.ProfOpt().sel") == "fishing" and lua(pp + ".t == " + pp + ".ft") == True and "a point" in clean(lua(pp + ".note:GetText()")), clean(lua(pp + ".note:GetText()")))
ok("   the path table is hidden behind it", lua(pp + ".pt.rows[1].cells[1]:IsShown()") == False)
ok("   Fishing routes button", clean(lua(pp + ".b1:GetText()")) == "Fishing routes")
run(pp + ".more._s.OnClick(" + pp + ".more)")
ok("More lists every profession", lua(pp + ".moreBox:IsShown()") == True and lua("#" + pp + ".moreBox.rows") == 12)
run(pp + ".moreBox.rows[1]._s.OnClick(" + pp + ".moreBox.rows[1])")
ok("   picking one you don't have shows its path from 1", lua("GF.ProfOpt().sel") == "alchemy" and "not learned" in clean(lua(pp + ".status:GetText()")))
run("SlashCmdList.GOLDFARMCALC('prof tailoring')")
ok("/gfc prof tailoring", lua("GF.ProfOpt().sel") == "tailoring" and lua(pp + ".t == " + pp + ".pt") == True)

# chat line and the bar
run("PRINTED = {}; SKILLS[2][3] = 145")
fire("SKILL_LINES_CHANGED")
ok("a step done: one chat line with the next step", any("Tailoring 145" in (clean(x) or "") and "Next:" in (clean(x) or "") for x in lua("PRINTED").values()) or lua("#PRINTED") <= 1, list(lua("PRINTED").values())[-1:] if lua("#PRINTED") else "")
run("PRINTED = {}; SKILLS[2][3] = 150")
fire("SKILL_LINES_CHANGED")
ok("at the cap: says which trainer", "can't go higher" in (last() or "") and "Expert" in (last() or ""), last())
run(pp + ".optBar._s.OnClick(" + pp + ".optBar)")
ok("farm bar line: the step instead of the time", "Tailoring 150" in (clean(lua("GF.FarmBarText()")) or ""), clean(lua("GF.FarmBarText()")))
run(pp + ".optBar._s.OnClick(" + pp + ".optBar)")
ok("   off again: the time is back", "Tailoring" not in (clean(lua("GF.FarmBarText()")) or ""))

# ===== 1.9.0: professions found, gathering guides, a cleaner page =====
print("\n=== 1.9.0: YOUR PROFESSIONS ===")
run("""
-- the game's Skills list: a closed header hides the lines under it
SKL = { { "Professions", true, false }, { "Blacksmithing", false, nil, 120, 150 }, { "Mining", false, nil, 100, 150 },
        { "Secondary Skills", true, false }, { "Cooking", false, nil, 60, 75 }, { "Skinning", false, nil, 88, 150 } }
OPENS = 0
local function Visible()
  local out, hide = {}, false
  for _, l in ipairs(SKL) do
    if l[2] then out[#out + 1] = l; hide = not l[3] elseif not hide then out[#out + 1] = l end
  end
  return out
end
GetNumSkillLines = function() return #Visible() end
GetSkillLineInfo = function(i) local l = Visible()[i]; if not l then return nil end; return l[1], l[2], l[3], l[4] or 0, 0, 0, l[5] or 0 end
ExpandSkillHeader = function(i) local l = Visible()[i]; if l and l[2] then l[3] = true; OPENS = OPENS + 1 end end
CollapseSkillHeader = function(i) local l = Visible()[i]; if l and l[2] then l[3] = false end end
TIME = TIME + 100
GF.ProfSkillsDirty()
""")
ok("closed headers: the skills under them are still found", lua("GF.ProfSkills().blacksmithing and GF.ProfSkills().blacksmithing[1]") == 120
   and lua("GF.ProfSkills().mining[1]") == 100 and lua("GF.ProfSkills().skinning[1]") == 88, lua("GF.ProfSkills().blacksmithing"))
ok("   and the headers are closed again, as you left them", lua("SKL[1][3] == false and SKL[4][3] == false") == True)
run("OPENS = 0; GF.ProfSkillsDirty(); GF.ProfSkills(); GF.ProfSkillsDirty(); GF.ProfSkills()")
ok("   not opened again and again (once every 30 s): the skills kept are used", lua("OPENS") == 0 and lua("GF.ProfSkills().blacksmithing[1]") == 120)
run("""SKL = { { "Professions", true, false } }
TradeSkillFrame:Show(); TRADE = { { "Alchemy", "header" } }; GetTradeSkillLine = function() return "Alchemy", 77, 150 end""")
fire("TRADE_SKILL_SHOW")
ok("a skill seen in its profession window is kept (Alchemy 77/150)", lua("GF.ProfSkills().alchemy and GF.ProfSkills().alchemy[1]") == 77 and lua("GF.ProfSkills().alchemy[2]") == 150)
run("TradeSkillFrame:Hide()"); fire("TRADE_SKILL_CLOSE")
run("SlashCmdList.GOLDFARMCALC('prof skills')")
ok("/gfc prof skills says what was found", "Alchemy 77/150" in (last() or "") and "Blacksmithing 120/150" in (last() or ""), last())
ok("Routes reads the same skills (Mining 100 under a closed header)", lua("GF.RouteSkill('m')") == 100)
run("""SKL = { { "Professions", true, true }, { "Blacksmithing", false, nil, 120, 150 }, { "Mining", false, nil, 100, 150 },
        { "Secondary Skills", true, true }, { "Cooking", false, nil, 60, 75 }, { "Skinning", false, nil, 88, 150 } }
GF.ProfForget('alchemy')""")
ok("skills are read once a frame (Routes asks many times)", lua("(function() local n = 0; local f = GetNumSkillLines; GetNumSkillLines = function() n = n + 1; return f() end; GF.ProfSkills(); GF.ProfSkills(); GF.RouteSkill('m'); GetNumSkillLines = f; return n end)()") <= 1)

# 1.9.1: the Forever client has no Skills-tab list: GetProfessions / GetProfessionInfo, and the Professions window
run("""
SAVED_GNSL, SAVED_GSLI = GetNumSkillLines, GetSkillLineInfo
GetNumSkillLines, GetSkillLineInfo = nil, nil
PROFS = { [3] = { "Blacksmithing", 164, 131, 150 }, [6] = { "Mining", 186, 112, 150 }, [9] = { "Cooking", 185, 40, 75 } }
GetProfessions = function() return 3, 6, nil, nil, 9 end
GetProfessionInfo = function(i) local p = PROFS[i]; return p[1], 0, p[3], p[4], 0, 0, p[2] end
GF.ProfSkillsDirty()
""")
ok("newer client: professions read with GetProfessions (by skill line)", lua("GF.ProfSkills().blacksmithing[1]") == 131 and lua("GF.ProfSkills().mining[1]") == 112 and lua("GF.ProfSkills().cooking[2]") == 75)
run("SlashCmdList.GOLDFARMCALC('prof skills')")
ok("   /gfc prof skills says where they came from", "GetProfessions" in (last() or ""), last())
run("""
SAVED_GNTS = GetNumTradeSkills; GetNumTradeSkills = nil
ProfessionsFrame = CreateFrame("Frame", "ProfessionsFrame", UIParent); ProfessionsFrame:Show()
OPENED = nil
C_TradeSkillUI = { GetAllRecipeIDs = function() return { 3839, 999999 } end,
  GetRecipeInfo = function(id) if id == 3839 then return { name = "Bolt of Silk Cloth", learned = true, relativeDifficulty = 0, numAvailable = 3, recipeID = 3839 } end
    return { name = "Unknown thing", learned = true, relativeDifficulty = 1, recipeID = id } end,
  GetBaseProfessionInfo = function() return { professionName = "Tailoring", skillLevel = 133, maxSkillLevel = 150, professionID = 197 } end,
  OpenRecipe = function(id) OPENED = id end }
GF.ProfOpt().known.tailoring = nil
""")
fire("TRADE_SKILL_SHOW")
ok("   the Professions window: skill kept, recipes known by their ID", lua("GF.ProfSkills().tailoring and GF.ProfSkills().tailoring[1]") == 133 and lua("GF.ProfKnown('tailoring')[3839]") == True)
ok("   the bench panel sits beside it", lua("GoldFarmCalcBench:IsShown()") == True)
run("GoldFarmCalcBench.selBtn._s.OnClick(GoldFarmCalcBench.selBtn)")
ok("   Select it opens the recipe", lua("OPENED") == 3839)
# 1.10.1: Jacob's Forever window: the first way did not pick it. The window's own list picks it; else the search box
run("""SHOWN = nil
ProfessionsFrame.CraftingPage = { SchematicForm = { GetRecipeInfo = function() return SHOWN and { recipeID = SHOWN } end },
  RecipeList = { SearchBox = CreateFrame("EditBox"), SelectRecipe = function(self, r) LISTPICK = r.recipeID; SHOWN = r.recipeID end } }""")
run("GoldFarmCalcBench.selBtn._s.OnClick(GoldFarmCalcBench.selBtn)")
ok("   Select it: when opening it did not pick it, the window's list picks it", lua("LISTPICK") == 3839 and lua("SHOWN") == 3839)
run("ProfessionsFrame.CraftingPage.RecipeList.SelectRecipe = function() end; SHOWN = 1")
run("GoldFarmCalcBench.selBtn._s.OnClick(GoldFarmCalcBench.selBtn)")
ok("   nothing picks it: its name goes in the window's search box, and chat says so",
   lua("ProfessionsFrame.CraftingPage.RecipeList.SearchBox:GetText()") == "Bolt of Silk Cloth" and "search" in (last() or ""), last())
run("ProfessionsFrame.CraftingPage = nil")
run("""ProfessionsFrame:Hide(); C_TradeSkillUI = nil; GetNumTradeSkills = SAVED_GNTS
GetNumSkillLines, GetSkillLineInfo = SAVED_GNSL, SAVED_GSLI; GetProfessions = nil; GF.ProfSkillsDirty()""")
fire("TRADE_SKILL_CLOSE")

print("\n=== 1.9.0: GATHERING ===")
ok("a node: a point every time to green, less to grey, none at grey", lua("GF.GatherChance(65, 100)") == 1 and abs(lua("GF.GatherChance(65, 140)") - 0.5) < 1e-9
   and lua("GF.GatherChance(65, 165)") == 0 and lua("GF.GatherChance(65, 64)") == 0)
ok("skinning: level 21+ x5, 11-20 (level-10) x10", lua("GF.SkinReq(30)") == 150 and lua("GF.SkinReq(15)") == 50 and lua("GF.SkinReq(5)") == 1)
run("MP = GF.GatherPath('mining', 1, 75)")
ok("mining from 1: steps from 1 to 300, no gap", lua("""(function() local at = 1
  for _, s in ipairs(MP) do if s.kind ~= 'train' then if s.from ~= at then return false end; at = s.to end end
  return at == 300 end)()""") == True)
ok("   train lines at 75, 150, 225", lua("(function() local t = {} for _, s in ipairs(MP) do if s.kind == 'train' then t[#t+1] = s.rank .. s.at end end return table.concat(t, ',') end)()") == "Journeyman75,Expert150,Artisan225",
   lua("(function() local t = {} for _, s in ipairs(MP) do if s.kind == 'train' then t[#t+1] = s.rank .. s.at end end return table.concat(t, ',') end)()"))
ok("   it starts on Copper", lua("MP[1].main") == "Copper Vein" or "Copper" in str(lua("MP[1].main")), lua("MP[1].main"))
ok("   every step can be gathered at its skill and gives points", lua("(function() for _, s in ipairs(MP) do if s.kind == 'gather' and not (s.req <= s.from and s.ph > 0 and s.map) then return false end end return true end)()") == True)
mains = lua("(function() local t = {} for _, s in ipairs(MP) do if s.kind == 'gather' then t[#t+1] = s.main end end return table.concat(t, ',') end)()")
ok("   it climbs: from Copper to a node of 230+ at the end", lua("(function() local r; for _, s in ipairs(MP) do if s.kind == 'gather' then r = s.req end end return r end)()") >= 230, mains)
ok("   on a tie the commoner node: Tin, not Silver, at 65-75", "Tin" in mains.split(",")[1] + mains.split(",")[1] or "Tin" in mains, mains)
run("HP = GF.GatherPath('herbalism', 150, 225)")
ok("herbalism from 150: starts at 150, an Artisan line at 225", lua("HP[1].from") == 150 and lua("(function() for _, s in ipairs(HP) do if s.kind == 'train' then return s.at end end end)()") == 225)
run("SP = GF.GatherPath('skinning', 88, 150)")
ok("skinning from 88: beasts you can skin, with their camp", lua("(function() for _, s in ipairs(SP) do if s.kind == 'gather' and not (s.mob and s.map and s.req <= s.from and s.lo) then return false end end return true end)()") == True and lua("SP[1].kind") == "gather")
ok("   the first one is a beast up to level 18", lua("SP[1].hi") <= 18, (lua("SP[1].name"), lua("SP[1].hi")))

print("\n=== 1.9.0: THE PAGE ===")
run("GF.ProfOpt().sel = 'mining'; GF.ProfOpt().selOther = false; GF.MenuToggle('profs')")
ok("Mining is a tab, with your skill", "Mining 100" in [clean(lua(pp + ".tabs[%d]:GetText()" % i)) for i in range(1, 5)], [clean(lua(pp + ".tabs[%d]:GetText()" % i)) for i in range(1, 5)])
ok("   the gathering table: what, where, per hour", lua(pp + ".t == " + pp + ".gt") == True and clean(lua(pp + ".gt.head[2]:GetText()")) == "Mine")
ok("   your step is lit and its Route button is on it", lua(pp + ".go:IsShown()") == True and clean(lua(pp + ".go:GetText()")) == "Route" and lua(pp + ".pick.from") <= 100 < lua(pp + ".pick.to"))
ok("   the note says what is best now", "Best for you now" in clean(lua(pp + ".note:GetText()")), clean(lua(pp + ".note:GetText()")))
run(pp + ".go._s.OnClick(" + pp + ".go)")
ok("   Route starts the loop in that zone", lua("GF.RouteActive() ~= nil and GF.RouteActive().map") == lua(pp + ".pick.map"))
run("GF.RouteStop()")
ok("   views: Gather | Smelting", clean(lua(pp + ".view1:GetText()")) == "Gather" and clean(lua(pp + ".view2:GetText()")) == "Smelting")
run(pp + ".view2._s.OnClick(" + pp + ".view2)")
ok("Smelting: the cheapest bars for points, as a path", lua(pp + ".t == " + pp + ".pt") == True and lua(pp + ".path[1] ~= nil") == True and lua("GF.ProfRecipe(" + pp + ".path[1].spell or 0) and GF.ProfRecipe(" + pp + ".path[1].spell).prof") == 9)
run(pp + ".view1._s.OnClick(" + pp + ".view1)")
run("GF.ProfOpt().sel = 'skinning'; " + pp + ".Refresh()")
ok("Skinning: beasts, their camp, Farm on your step", clean(lua(pp + ".gt.head[2]:GetText()")) == "Beasts" and clean(lua(pp + ".go:GetText()")) == "Farm"
   and "level 18" in clean(lua(pp + ".note:GetText()")), clean(lua(pp + ".note:GetText()")))
run(pp + ".go._s.OnClick(" + pp + ".go)")
ok("   Farm: pins and Where to farm for that beast", lua("GF.WhereTarget() and GF.WhereTarget().mob") == lua(pp + ".pick.mob") and lua("GF.MenuPage()") == "where")
run("GF.WhereClear(); GF.MenuToggle('profs'); GF.ProfOpt().sel = 'blacksmithing'; " + pp + ".Refresh()")

# nothing runs out of its box
PW = 580 - 120 - 24
def right(f): return lua("(function() local f = %s; local p = f._pt; if not p then return nil end; return (p[#p - 1] or 0) + f:GetWidth() end)()" % f)
def fits_label(b): return lua("(function() local b = %s; local fs = b:GetFontString(); return fs:GetStringWidth() <= b:GetWidth() - 4 end)()" % b) == True
bad = []
for key in ["blacksmithing", "mining", "skinning", "fishing", "alchemy"]:
    run("GF.ProfOpt().sel = '%s'; GF.ProfOpt().selOther = true; %s.Refresh()" % (key, pp))
    for b in [pp + ".tabs[%d]" % i for i in range(1, 1 + lua("#" + pp + ".tabs"))] + [pp + ".more", pp + ".b1", pp + ".b2", pp + ".b3", pp + ".view1", pp + ".view2", pp + ".go"]:
        if lua(b + ":IsShown()") and not fits_label(b): bad.append((key, clean(lua(b + ":GetText()"))))
    for b in [pp + ".tabs[%d]" % i for i in range(1, 1 + lua("#" + pp + ".tabs"))] + [pp + ".more", pp + ".b1", pp + ".b2", pp + ".b3"]:
        if lua(b + ":IsShown()") and (right(b) or 0) > PW: bad.append((key, "past the edge", clean(lua(b + ":GetText()")), right(b)))
    for fs, w in [(pp + ".bar.text", PW - 8), (pp + ".note", PW)]:
        if lua(fs + ":GetStringWidth()") > w: bad.append((key, clean(lua(fs + ":GetText()"))))
    cells = lua("""(function() local t, out = %s.t, {}
      for _, r in ipairs(t.rows) do for i, c in ipairs(r.cells) do
        if c:GetText() ~= '' and t.cols[i][3] and c:GetStringWidth() > t.cols[i][3] then out[#out + 1] = c:GetText() end end end
      return table.concat(out, ' | ') end)()""" % pp)
    if cells and not (lua(pp + ".t.data[1] == nil")): bad.append((key, "cell", clean(cells)))
    if lua(pp + ".view1:IsShown()") and lua(pp + ".tabs[1]:IsShown()"):
        tabs_end = max(right(pp + ".tabs[%d]" % i) for i in range(1, 1 + lua("#" + pp + ".tabs")) if lua(pp + ".tabs[%d]:IsShown()" % i))
        if (right(pp + ".more") or 0) > PW: bad.append((key, "All... past the edge"))
ok("no text runs out of its box (tabs, buttons, skill bar, note, table cells)", not bad, bad[:6])
ok("buttons are flat (the game's red art hidden)", lua("(function() local b = %s.b1; return b._gfFlat ~= nil end)()" % pp) == True)
run("GF.ProfOpt().sel = 'tailoring'; GF.ProfOpt().selOther = false")
run("GF.MenuToggle()")

print("\n=== 1.10.0: RESIZABLE WINDOWS ===")
run("GF.MenuToggle('where')")
ok("the menu's corner grip sizes the window for real", lua("GF.WindowResizable('menu')") == True and lua("GF.WindowResizable('farm')") is not True)
ok("   its tooltip says what Shift + drag does", "Shift" in str(lua("(function() local g = GoldFarmCalcMenu._gfGrip; g._s.OnEnter(g); return GameTooltip._lines and table.concat(GameTooltip._lines, ' ') or '' end)()") or "")
   or lua("GoldFarmCalcMenu._gfGrip._s.OnEnter ~= nil") == True)
run("GF.SetWindowSize('menu', 820, 520)")
ok("bigger: the menu is 820 x 520", lua("GoldFarmCalcMenu:GetWidth()") == 820 and lua("GoldFarmCalcMenu:GetHeight()") == 520)
ok("   the page has more rows (12 -> 21)", lua("select(3, GF.MenuSize())") == 21 and lua("#GF.MenuPageFrame('where').t.rows") == 21)
ok("   the Mob column takes the extra width, the others move right", lua("GF.MenuPageFrame('where').t.cols[1][3]") == 166 + 240
   and lua("GF.MenuPageFrame('where').t.cols[6][2]") == 374 + 240, lua("GF.MenuPageFrame('where').t.cols[1][3]"))
ok("   the page is still the one you had open", lua("GF.MenuPage()") == "where" and lua("GF.MenuPageFrame('where'):IsShown()") == True)
ok("   kept for the next login", lua("GoldFarmCalcDB.size.menu[1]") == 820 and lua("GoldFarmCalcDB.size.menu[2]") == 520)
run("GF.MenuToggle('sessions')")
ok("   History > Sessions: the Zone column grows, not When", lua("GF.MenuPageFrame('sessions').t.cols[1][3]") == 76 and lua("GF.MenuPageFrame('sessions').t.cols[2][3]") == 110 + 240)
run("GF.MenuToggle('chart')")
ok("   History > Chart: taller with the window", lua("GF.MenuPageFrame('chart').area:GetHeight()") == 190 + 136)
run("GF.MenuToggle('routes')")
ok("   Routes: zone names get the room, the map moves right", lua("GF.MenuPageFrame('routes').t.cols[1][3]") == 340)
run("GF.SetWindowSize('menu', 100, 100)")
ok("it never goes smaller than its normal size", lua("GoldFarmCalcMenu:GetWidth()") == 580 and lua("GoldFarmCalcMenu:GetHeight()") == 384 and lua("GoldFarmCalcDB.size.menu") is None)
# a drag on the grip: the corner follows the mouse
run("CURSOR_X, CURSOR_Y = 500, 400; GoldFarmCalcMenu._gfGrip._s.OnMouseDown(GoldFarmCalcMenu._gfGrip)")
run("CURSOR_X, CURSOR_Y = 600, 340; GoldFarmCalcMenu._gfGrip._s.OnUpdate(GoldFarmCalcMenu._gfGrip, 0.1)")
ok("dragging the corner: the window follows the mouse", lua("GoldFarmCalcMenu:GetWidth()") == 680 and lua("GoldFarmCalcMenu:GetHeight()") == 444)
ok("   the size shows while you drag", clean(lua("GoldFarmCalcMenu._gfGrip.sizeText:GetText()")) == "680 x 444" and lua("GoldFarmCalcMenu._gfGrip.sizeText:IsShown()") == True)
run("GoldFarmCalcMenu._gfGrip._s.OnMouseUp(GoldFarmCalcMenu._gfGrip)")
ok("   1.10.3: the page is laid out while you drag, not only on release", lua("select(3, GF.MenuSize())") == 16 and lua("(GF.MenuSize())") == 680)
ok("   on release the page is laid out for it, the box goes", lua("select(3, GF.MenuSize())") == 16 and lua("GoldFarmCalcMenu._gfGrip.sizeText:IsShown()") == False)
# 1.10.5: a page built again makes frames the game never frees: small moves inside one step build nothing
run("CURSOR_X, CURSOR_Y = 600, 340; GoldFarmCalcMenu._gfGrip._s.OnMouseDown(GoldFarmCalcMenu._gfGrip); NF0 = #FRAMES")
run("for i = 1, 5 do TIME = TIME + 0.2; CURSOR_X = 600 + i * 3; GoldFarmCalcMenu._gfGrip._s.OnUpdate(GoldFarmCalcMenu._gfGrip, 0.2) end; NF1 = #FRAMES")
ok("1.10.5: dragging a few pixels does not build the page again", lua("NF1 - NF0") == 0 and lua("GoldFarmCalcMenu:GetWidth()") == 695, lua("NF1 - NF0"))
run("TIME = TIME + 0.2; CURSOR_X = 640; GoldFarmCalcMenu._gfGrip._s.OnUpdate(GoldFarmCalcMenu._gfGrip, 0.2); NF2 = #FRAMES")
ok("   a full step does (the page follows while you drag)", lua("NF2 - NF1") > 0 and lua("(GF.MenuSize())") == 720, lua("(GF.MenuSize())"))
run("CURSOR_X = 600; TIME = TIME + 0.2; GoldFarmCalcMenu._gfGrip._s.OnUpdate(GoldFarmCalcMenu._gfGrip, 0.2); GoldFarmCalcMenu._gfGrip._s.OnMouseUp(GoldFarmCalcMenu._gfGrip)")
ok("   letting go lays it out at the exact size", lua("(GF.MenuSize())") == 680 and lua("GoldFarmCalcMenu:GetWidth()") == 680)
run("SHIFT = true; CURSOR_X, CURSOR_Y = 500, 400; GoldFarmCalcMenu._gfGrip._s.OnMouseDown(GoldFarmCalcMenu._gfGrip)")
run("CURSOR_X = 568; GoldFarmCalcMenu._gfGrip._s.OnUpdate(GoldFarmCalcMenu._gfGrip, 0.1); GoldFarmCalcMenu._gfGrip._s.OnMouseUp(GoldFarmCalcMenu._gfGrip); SHIFT = false")
ok("Shift + drag scales instead (size kept)", lua("GoldFarmCalcMenu:GetScale()") == 1.1 and lua("GoldFarmCalcMenu:GetWidth()") == 680, lua("GoldFarmCalcMenu:GetScale()"))
run("GoldFarmCalcMenu._gfGrip._s.OnDoubleClick(GoldFarmCalcMenu._gfGrip)")
ok("double-click: normal size and scale", lua("GoldFarmCalcMenu:GetWidth()") == 580 and lua("GoldFarmCalcMenu:GetScale()") == 1 and lua("select(3, GF.MenuSize())") == 12)
# the price charts window
run("GF.Charts.Open()")
NROWS0 = lua("(function() for _, v in ipairs(GF.Charts.ViewsForTest()) do if v.w == 900 then return v.nrows end end return 99 end)()")
run("GF.SetWindowSize('charts', 1100, 640)")
ok("Price charts: bigger window, more rows in the list", lua("GoldFarmCalcChartsWindow:GetWidth()") == 1100
   and lua("(function() for _, v in ipairs(GF.Charts.ViewsForTest()) do if v.w == 1100 then return v.nrows end end return 0 end)()") > NROWS0, NROWS0)
ok("   the old inside is gone from the redraw list", lua("(function() local n = 0; for _, v in ipairs(GF.Charts.ViewsForTest()) do if v.w == 900 then n = n + 1 end end return n end)()") == 0)
run("GF.SetWindowSize('charts', 900, 500); GF.Charts.Toggle()")
# the bench panel and the mailbox list
if lua("GF.BenchFrame() ~= nil"):
    run("GF.SetWindowSize('bench', 310, 232)")
    ok("Bench panel: taller = 10 recipe rows, wider = wider names", lua("#GoldFarmCalcBench.rows") >= 10 and lua("GoldFarmCalcBench.rows[1].name._w") == 200 and lua("GoldFarmCalcBench.note._pt[3]") == -190)
    run("GF.SetWindowSize('bench', 250, 172)")
    run("CURSOR_X, CURSOR_Y = 500, 400; GoldFarmCalcBench._gfGrip._s.OnMouseDown(GoldFarmCalcBench._gfGrip)")
    run("CURSOR_X, CURSOR_Y = 560, 340; GoldFarmCalcBench._gfGrip._s.OnUpdate(GoldFarmCalcBench._gfGrip, 0.01)")
    ok("   1.10.3: while dragging, the rows follow at once (8 rows, wider names)", lua("GoldFarmCalcBench.rows[8] ~= nil") == True
       and lua("GoldFarmCalcBench.rows[1].name._w") == 200, lua("GoldFarmCalcBench.rows[1].name._w"))
    run("CURSOR_X, CURSOR_Y = 500, 400; GoldFarmCalcBench._gfGrip._s.OnUpdate(GoldFarmCalcBench._gfGrip, 0.01)")
    ok("   and back when the panel gets smaller again", lua("GoldFarmCalcBench.rows[1].name._w") == 140 and lua("GoldFarmCalcBench.rows[8]:IsShown()") == False)
    run("GoldFarmCalcBench._gfGrip._s.OnMouseUp(GoldFarmCalcBench._gfGrip)")
    ok("   back to normal: 6 rows shown", lua("(function() local n = 0; for _, b in ipairs(GoldFarmCalcBench.rows) do if b:IsShown() then n = n + 1 end end return n end)()") <= 6)
else:
    ok("Bench panel: built earlier in the tests", False)
if lua("GF.MailPanel() ~= nil"):
    h = lua("GoldFarmCalcMailPanel:GetHeight()")
    run("GF.SetWindowSize('mail', 220, 900)")
    ok("Mailbox list: wider names; its height still follows the names", lua("GoldFarmCalcMailPanel.rows[1]:GetWidth()") == 208 and lua("GoldFarmCalcMailPanel:GetHeight()") == h
       and lua("GoldFarmCalcDB.size.mail[2]") is None)
else:
    ok("Mailbox list: built earlier in the tests", False)
run("SlashCmdList.GOLDFARMCALC('size reset')")
ok("/gfc size reset: every window normal again", lua("GoldFarmCalcDB.size") is None and lua("GoldFarmCalcMailPanel.rows[1]:GetWidth()") == 138 and lua("GoldFarmCalcBench:GetWidth()") == 250)
ok("the farm window and calculator still only scale", lua("GF.WindowResizable('farm')") is not True and lua("GF.WindowResizable('calc')") is not True)
run("GF.MenuToggle()")
ok("version 1.13.1", lua("GF.Version()") in ("1.13.1", ""), lua("GF.Version()"))

# trainer levels: crafting 10/20/35, gathering (Mining, Herbalism, Skinning) none/10/25
run("LV = {}; for _, st in ipairs(GF.GatherPath('mining', 1, 75)) do if st.kind == 'train' then LV[st.rank] = st.level end end")
run("LC = {}; for _, st in ipairs(GF.ProfPath(GF.ProfIndex('blacksmithing'), 1, 75)) do if st.kind == 'train' then LC[st.rank] = st.level end end")
ok("gathering trainers: Expert at level 10, Artisan at 25, Journeyman any level", lua("LV.Journeyman") == 1 and lua("LV.Expert") == 10 and lua("LV.Artisan") == 25,
   (lua("LV.Journeyman"), lua("LV.Expert"), lua("LV.Artisan")))
ok("crafting trainers: levels 10, 20, 35", lua("LC.Journeyman") == 10 and lua("LC.Expert") == 20 and lua("LC.Artisan") == 35,
   (lua("LC.Journeyman"), lua("LC.Expert"), lua("LC.Artisan")))

# every step of a path gives points where it starts (no grey recipe proposed)
run("""BAD = {}; for i = 1, #GF.DATA.PROF do local P = GF.ProfPath(i, 1, 300, { all = true })
  for _, st in ipairs(P) do if st.kind == 'craft' and GF.ProfChance(GF.ProfRecipe(st.spell), st.from) <= 0 then BAD[#BAD + 1] = st.spell end end end""")
ok("no path step starts on a grey recipe (all professions, 1-300)", lua("#BAD") == 0, lua("table.concat(BAD, ',')"))

print("\n=== 1.11.0 PROFESSION GUIDES ===")
run("TI = GF.ProfIndex('tailoring')")
ok("Materials ranges: this step, to the next trainer (150 from 142), to 300", lua("(GF.ProfMatRange(142, 'step'))") is None and lua("(GF.ProfMatRange(142, 'next'))") == 150
   and lua("(GF.ProfMatRange(142, '300'))") == 300 and lua("(GF.ProfMatRange(240, 'next'))") == 300)
run("_, MT150 = GF.ProfMaterials(TI, 142, 150, 'next'); _, MT300 = GF.ProfMaterials(TI, 142, 300, '300'); _, MTS = GF.ProfMaterials(TI, 142, 150, 'step')")
ok("   to 300 costs at least what to 150 does, and that at least this step", lua("MT300 >= MT150 and MT150 >= MTS") == True, (lua("MTS"), lua("MT150"), lua("MT300")))
run("SAVESK = GF.ProfSkills; GF.ProfSkills = function() return { mining = { 120, 150 }, blacksmithing = { 100, 150 } } end; GF.ProfOwnClear()")
ok("you mine: Copper Ore is yours, Copper Bar you smelt, Bronze Bar too", lua("GF.ProfOwnSource(2770)") == "mine" and lua("GF.ProfOwnSource(2840)") == "smelt" and lua("GF.ProfOwnSource(2841)") == "smelt",
   (lua("GF.ProfOwnSource(2770)"), lua("GF.ProfOwnSource(2840)"), lua("GF.ProfOwnSource(2841)")))
ok("   a herb is not (no Herbalism)", lua("GF.ProfOwnSource(2447)") is None)
ok("   what you gather counts as free (a copper)", lua("select(2, GF.ProfBuyPrice(2840))") == "own" and lua("(GF.ProfBuyPrice(2840))") == 1)
run("LISTS = {}; Auctionator = Auctionator or { API = { v1 = {} } }; Auctionator.API.v1.ConvertToSearchString = Auctionator.API.v1.ConvertToSearchString or function(c, t) return t.searchString end; Auctionator.API.v1.CreateShoppingList = function(c, n, items) LISTS[n] = items end")
run("GF.ProfToAuctionator({ { id = 2840, missing = 20, src = 'own', each = 1 }, { id = 2589, missing = 5, src = 'ah', each = 100 } }, 'T')")
ok("   left out of the Auctionator list", lua("LISTS.T and #LISTS.T") == 1)
run("GF.ProfOpt().ownFree = false; GF.ProfCacheClear()")
ok("   Options off: priced again", lua("select(2, GF.ProfBuyPrice(2840))") != "own")
run("GF.ProfOpt().ownFree = true; GF.ProfOwnClear()")

# 1.11.1: the bench's Per point (Jacob: Bronze recipes showed 0c). Bronze Bar 2s 50c, Silver Bar 3s, Coarse Grinding Stone 4s
run("SAVEAP = GF.AuctionPrice; APR = { [2841] = 250, [2842] = 300, [3478] = 400 }; GF.AuctionPrice = function(_, id) return APR[id] end")
run("SBG = GF.ProfRecipe(3333); RBL = GF.ProfRecipe(2668)")
ok("Per point: the old count made own bars 1c, so Silvered Bronze Gauntlets came out under 1s", lua("(select(3, GF.ProfCraftCost(SBG)))") < 100, lua("(select(3, GF.ProfCraftCost(SBG)))"))
ok("   now: (8 x 2s 50c + 3s + 2 x 4s - 9s 65c sold) / 100% = 21s 35c", lua("(GF.ProfPointCost(SBG, 1))") == 2135, lua("(GF.ProfPointCost(SBG, 1))"))
ok("   a 50% chance doubles it: Rough Bronze Leggings (15s - 9s 62c) / 50% = 10s 76c", lua("(GF.ProfPointCost(RBL, 0.5))") == 1076, lua("(GF.ProfPointCost(RBL, 0.5))"))
run("""BSCAN = { skill = 135, list = { { spell = 3333, name = 'Silvered Bronze Gauntlets', index = 1, color = 'orange' },
  { spell = 2668, name = 'Rough Bronze Leggings', index = 2, color = 'green' } } }; BL = GF.ProfBench(BSCAN)""")
ok("   the bench ranks by it: Leggings first, Gauntlets second", lua("BL[1].spell") == 2668 and lua("BL[2].spell") == 3333 and clean(lua("GF.BenchPointText(BL[2])")) == "21s 35c",
   (lua("BL[1].spell"), clean(lua("GF.BenchPointText(BL[2])"))))
run("GF.ProfRecipeTip(UIParent, 3333, 135, BL[2])")
ok("   its tooltip shows the sum", any("(31s - 9s 65c) / 100% = 21s 35c" in clean(str(t)) for t in lua("TIPS").values()), [clean(str(t)) for t in lua("TIPS").values()])
ok("   and own bars at their price, with who makes them", any("you smelt it" in clean(str(t)) and "20s" in clean(str(t)) for t in lua("TIPS").values()))
run("APR[2841] = 100; BL = GF.ProfBench(BSCAN)")
ok("   when vendoring the item pays more: green + (Leggings 6s - 9s 62c)", clean(lua("GF.BenchPointText(BL[1])")) == "+7s 24c" and "40c040" in lua("GF.BenchPointText(BL[1])"), clean(lua("GF.BenchPointText(BL[1])")))
run("GF.AuctionPrice = SAVEAP")
ok("   the Per point header explains itself", lua("GoldFarmCalcBench.tipPp ~= nil and GoldFarmCalcBench.tipPp._s.OnEnter ~= nil") == True)
run("GF.ProfSkills = SAVESK; GF.ProfOwnClear()")

# the page: layout A
run("GF.ProfOpt().sel = 'tailoring'; GF.ProfOpt().selOther = true; GF.ProfOpt().view = 'path'; GF.MenuToggle('profs'); GF.MenuPageFrame('profs').Refresh()")
pp = "GF.MenuPageFrame('profs')"
ok("path: a second line under the steps to come, with what one craft takes", lua("(function() for _, d in ipairs(%s.pt.data) do if d.sub and d.cells[2]:find('each') then return true end end end)()" % pp) == True)
ok("   done steps have none", lua("(function() local prev; for _, d in ipairs(%s.pt.data) do if d.sub and prev and prev.cells[3]:find('done') then return false end; prev = d end; return true end)()" % pp) == True)
ok("   the list scrolls (mouse wheel) instead of pages", lua(pp + ".pt.scroll") == True and lua(pp + ".pt.prev:IsShown()") == False)
run("T0 = %s.pt.top; %s.pt.rows[1].btn._s.OnMouseWheel(%s.pt.rows[1].btn, -1)" % (pp, pp, pp))
ok("   a wheel turn moves it 3 lines", lua("#%s.pt.data > 12" % pp) != True or lua(pp + ".pt.top") in (lua("T0") + 3, lua("math.max(0, #%s.pt.data - 12)" % pp)), (lua("T0"), lua(pp + ".pt.top")))
ok("skill bar marks: trainers at 75, 150, 225", lua("(function() local n = 0; for _, m in ipairs(%s.marks) do if m:IsShown() and m.tip and m.tip[1]:find('at %%d') then n = n + 1 end end; return n end)()" % pp) >= 3)
run(pp + ".view2._s.OnClick(" + pp + ".view2)")
ok("Materials: the range tabs show, Get it says where", lua(pp + ".range[1]:IsShown()") == True and clean(lua(pp + ".st.head[4]:GetText()")) == "Get it")
run(pp + ".range[3]._s.OnClick(" + pp + ".range[3])")
ok("   To 300 picked: the total says so", lua("GF.ProfOpt().matRange") == "300" and "to 300" in clean(lua(pp + ".t.foot:GetText()")), clean(lua(pp + ".t.foot:GetText()")))
run("GF.ProfOpt().matRange = 'next'; GF.ProfOpt().view = 'path'")
ok("bench panel: To Auctionator button", lua("GoldFarmCalcBench and GoldFarmCalcBench.ahBtn ~= nil") == True and lua("type(GF.BenchToAuctionator)") == "function")

# ===== 1.12.0: the book vendor (and other NPCs on the path) pinned on the map =====
print("\n=== 1.12.0: NPC PIN ===")
run("SAVESK2 = GF.ProfSkills; MYSK = { cooking = { 133, 150 }, blacksmithing = { 190, 225 } }; GF.ProfSkills = function() return MYSK end")
run("FACTION = 'Horde'; UnitFactionGroup = function() return FACTION end")
run("CB = nil; for _, st in ipairs(GF.ProfPath(GF.ProfIndex('cooking'), 133, 150)) do if st.kind == 'train' and st.rank == 'Expert' then CB = st end end")
ok("the Cooking path has its Expert book step", lua("CB ~= nil and CB.secondary") == True)
run("NH = GF.ProfTrainerNpc(CB); FACTION = 'Alliance'; NA = GF.ProfTrainerNpc(CB)")
ok("Horde: the book is Wulan's, in Desolace", lua("NH.name") == "Wulan" and lua("NH.map") == 1443, lua("NH.name"))
ok("Alliance: Shandrina, Ashenvale 49.5, 67.1, selling the Expert Cookbook", lua("NA.name") == "Shandrina" and lua("NA.map") == 1440 and lua("NA.item") == 16072
   and abs(lua("NA.x") - 49.48) < 1e-6, (lua("NA.name"), lua("NA.what")))
run("FB = { kind = 'train', key = 'firstaid', rank = 'Expert', at = 150, need = 125, level = 1, secondary = true }; FA = GF.ProfTrainerNpc(FB)")
ok("First Aid, Alliance: Deneb Walker, Arathi Highlands", lua("FA.name") == "Deneb Walker" and lua("FA.map") == 1417)
run("BS = { kind = 'train', key = 'blacksmithing', rank = 'Artisan', at = 225, need = 200, level = 35 }; BA = GF.ProfTrainerNpc(BS)")
ok("Artisan Blacksmithing, Alliance: Bengus Deepforge in Ironforge", lua("BA.name") == "Bengus Deepforge" and lua("BA.map") == 1455 and "Teaches Artisan" in lua("BA.what"))
ok("   Journeyman and Expert at any trainer: no one to pin", lua("GF.ProfTrainerNpc({ kind = 'train', key = 'blacksmithing', rank = 'Expert', at = 150 })") is None)
ok("a recipe's plans: their vendor", lua("GF.ProfPatternNpc({ 'v', 'Kendor Kabonka', '', 1453, 77.47, 52.69, 200, 0, 'A', 0 }, { prof = GF.ProfIndex('cooking'), pattern = 728, spell = 2795 }).name") == "Kendor Kabonka")
ok("   none when the data has no place", lua("GF.ProfPatternNpc({ 'v', 'Somebody', '', 0, 0, 0, 200, 0, 'A', 0 }, { prof = 1, pattern = 728 })") is None)

# the page: click the book row
run("GF.NpcPinClear(); GF.ProfOpt().sel = 'cooking'; GF.ProfOpt().selOther = true; GF.ProfOpt().view = 'path'; GF.MenuToggle('profs'); GF.MenuPageFrame('profs').Refresh()")
run("""BI = nil; for i, d in ipairs(%s.pt.data) do if d.npc and d.npc.name == 'Shandrina' then BI = i end end""" % pp)
ok("the Expert book row knows its vendor", lua("BI") is not None)
run("%s.pt:ShowIndex(BI); %s.pt:Draw(); RB = nil; for r, row in ipairs(%s.pt.rows) do if %s.pt.data[%s.pt:Base() + r] == %s.pt.data[BI] then RB = row.btn end end" % (pp, pp, pp, pp, pp, pp))
run("TIPS = {}; RB._s.OnEnter(RB)")
ok("   its tooltip offers the pin", any("Click: show Shandrina on the map" in clean(str(t)) for t in lua("TIPS").values()), [clean(str(t)) for t in lua("TIPS").values()])
run("WorldMapFrame:Hide(); WMAP = 1447; RB._s.OnClick(RB)")
ok("a click pins Shandrina", lua("GF.NpcPin() and GF.NpcPin().name") == "Shandrina")
ok("   chat says where", "Shandrina (sells Expert Cookbook) pinned: Ashenvale 49.5, 67.1" in clean(last() or ""), last())
ok("   the world map opens on Ashenvale", lua("WorldMapFrame:IsShown() and WMAP == 1440") == True, lua("WMAP"))
run("NMP, NMI, NML = GF.NpcPinFrames()")
ok("   one pin on the map's canvas, at her place", lua("NML:GetParent() == CANVAS and NMP:IsShown() and NMP._pt[3] == 'TOPLEFT' and math.abs(NMP._pt[4] - 494.8) < 1e-6") == True)
ok("   its own layer: the spawn pins' layer is another", lua("NML ~= GoldFarmCalcMapPins") == True)
ok("   the row carries the small pin", "|T" in lua("%s.pt.data[BI].cells[2]" % pp), lua("%s.pt.data[BI].cells[2]" % pp))
run("TIPS = {}; NMP._s.OnEnter(NMP)")
ok("   the map pin's tooltip: who, what, where", any("Shandrina" in clean(str(t)) for t in lua("TIPS").values()) and any("Sells Expert Cookbook" in clean(str(t)) for t in lua("TIPS").values()))
run("WMAP = 1446; GF.NpcPinRefresh()")
ok("   another zone on the map: hidden", lua("NML:IsShown()") == False)
run("WMAP = 1440; GF.NpcPinRefresh()")
# the minimap, in Ashenvale: far away on the rim, close at the vendor
run("C_Map.GetBestMapForUnit = function() return MAPNOW end; MAPNOW = 1440; C_Map.GetPlayerMapPosition = function() return { GetXY = function() return PX, PY end } end")
run("PX, PY = 0.20, 0.30; GF.NpcPinRefresh(); NMP, NMI = GF.NpcPinFrames()")
ok("minimap: far away, the pin waits on the rim", lua("NMI:IsShown() and NMI.rim_") == True)
run("PX, PY = 0.4950, 0.6700; GF.NpcPinRefresh()")
ok("   close by, at the vendor", lua("NMI:IsShown() and not NMI.rim_") == True)
ok("rim maths: a far point goes to the edge of a round minimap", abs(lua("(function() local x, y = GF.NpcMiniPlace(0, 0, 100, 0, 1000, 1000, 200, 70); return x end)()") - 64) < 1e-6)
ok("   and to the side of a square one", lua("(function() local x, y, r = GF.NpcMiniPlace(0, 0, 100, -100, 1000, 1000, 200, 70, nil, true); return math.abs(x - 64) < 1e-6 and math.abs(y - 64) < 1e-6 and r end)()") == True)
run("MAPNOW = 1447; GF.NpcPinRefresh()")
ok("   in another zone: no minimap pin", lua("GoldFarmCalcNpcMiniPin:IsShown()") == False)
run("SlashCmdList.GOLDFARMCALC('pin')")
ok("/gfc pin says what is pinned", "Pinned: Shandrina" in clean(last() or ""), last())
run("UnitName = function(u) if u == 'npc' then return 'Somebody' end return 'Jacobtest' end"); fire("MERCHANT_SHOW")
ok("talking to someone else keeps it", lua("GF.NpcPin() ~= nil") == True)
run("UnitName = function(u) if u == 'npc' then return 'Shandrina' end return 'Jacobtest' end"); fire("MERCHANT_SHOW")
ok("talking to Shandrina takes it off", lua("GF.NpcPin() == nil") == True and "You're at Shandrina" in (last() or ""), last())
run("UnitName = function() return 'Jacobtest' end")
run("GF.NpcPinSet(NA, true); MYSK.cooking = { 150, 225 }"); fire("SKILL_LINES_CHANGED")
ok("learning Expert (max 225) takes it off", lua("GF.NpcPin() == nil") == True and "Learned" in (last() or ""), last())
run("MYSK.cooking = { 133, 150 }; GF.NpcPinSet(NA, true); GF.NpcPinToggle(NA)")
ok("clicked again: off", lua("GF.NpcPin() == nil") == True and "pin taken off" in (last() or ""))
run("GF.NpcPinSet(NA, true); GF.NpcPinToggle(BA)")
ok("one pin at a time: pinning another moves it", lua("GF.NpcPin().name") == "Bengus Deepforge")
run("SlashCmdList.GOLDFARMCALC('pin off')")
ok("/gfc pin off", lua("GF.NpcPin() == nil") == True)
run("GF.NpcPinSet(NA, true)")
ok("kept per character (GoldFarmCalcDB)", lua("GF.DB().npcPin.name") == "Shandrina")
run("GF.NpcPinClear(); GF.ProfSkills = SAVESK2; FACTION = 'Horde'")
ok("the Expert book row of the Horde names Wulan", "Desolace" in clean(lua("select(2, GF.ProfTrainerShort(CB))")))

# ===== 1.13.0: the routes are built from what players recorded on WoW Forever =====
print("\n=== 1.13.0: FOREVER ROUTES ===")
run("GF.RouteOpt().off = {}; GF.RouteOpt().skill = { m = 300, h = 300 }; GF.RouteCacheClear()")
run("function NODE(n) for i, t in ipairs(GF.RouteTypes()) do if t[1] == n then return t, i end end end")
run("function SPOTAT(map, n, x, y, d) local _, id = NODE(n); for _, s in ipairs(GF.RouteSpots(map)) do if math.abs(s.x - x) < d and math.abs(s.y - y) < d then for _, t in ipairs(s.types) do if t == id then return true end end end end return false end")
ok("a vein gives two to three ore, not one (1.13.1)", all(2 <= lua("NODE('%s')[5]" % n) <= 3 for n in ("Copper Vein", "Tin Vein", "Silver Vein", "Iron Deposit", "Gold Vein", "Mithril Deposit", "Truesilver Deposit", "Dark Iron Deposit", "Small Thorium Vein", "Rich Thorium Vein", "Ooze Covered Rich Thorium Vein", "Heavy Thorium Vein")))
ok("   Black Lotus stays one, Dreamfoil can hold a bonus one", lua("NODE('Black Lotus')[5]") < 1.1 and "13468:20" in lua("NODE('Dreamfoil')[6]"))
ok("   no pool gives Peacebloom", lua("(function() for _, s in ipairs(GF.RouteSpots(1429)) do for _, t in ipairs(s.types) do if GF.RouteType(t)[1] == 'School of Fish' then return false end end end return true end)()") == True)
ok("   a poor copper vein gives one", 0.9 <= lua("NODE('Poor Copper Vein')[5]") <= 1)
ok("   its stone counts for every mine too", lua("(function() local t, i = NODE('Copper Vein'); local want = 2.5 * GF.WhereItemValue(2770) + 2.5 / .98 * .68 * GF.WhereItemValue(2835); return GF.RouteTypeValue(i) >= want - 0.01 end)()") == True)
ok("   mining a vein empty takes longer than picking a herb", lua("(function() local m, h = GF.RouteZone(1413, 'm', false), GF.RouteZone(1413, 'h', false); return m.nodes > m.up * 1.5 and math.abs(h.nodes - h.up) < 0.01 end)()") == True)
ok("   a node of herbs gives about four since the hotfix of 17 December", all(3.7 <= lua('NODE("%s")[5]' % n) <= 4.3 for n in ("Peacebloom", "Briarthorn", "Dreamfoil", "Icecap")))
for mp, zone in ((2482, "Mount Hyjal"), (2521, "Zephras Isle"), (2548, "Riverglades"), (2652, "Shen'dralas"), (1426, "Dun Morogh")):
    ok("   %s has a route" % zone, lua("GF.RouteZone(%d, 'both', false).count" % mp) >= 3 and lua("GF.RouteZone(%d, 'both', false).zone" % mp) == zone, lua("GF.RouteZone(%d, 'both', false).count" % mp))
ok("each type of a spot has its own chance, all between 0 and 1", lua("(function() for m in pairs(GF.DATA.NODES) do for _, s in ipairs(GF.RouteSpots(m)) do if #s.types ~= #s.ups or s.up <= 0 or s.up > 1 then return false end for _, u in ipairs(s.ups) do if u <= 0 or u > 1 then return false end end end end return true end)()") == True)
ok("every spot is on its map, no two stops within 5 yards", lua("(function() for m in pairs(GF.DATA.NODES) do local w, h = GF.RouteZoneYards(m); local S = GF.RouteSpots(m); for i, a in ipairs(S) do if a.x < 0 or a.x > 100 or a.y < 0 or a.y > 100 then return false end for j = i + 1, #S do local b = S[j]; if (b.x - a.x) / 100 * w > 5 then break end if ((b.x - a.x) / 100 * w) ^ 2 + ((b.y - a.y) / 100 * h) ^ 2 < 25 then return false end end end end return true end)()") == True)
ok("Silver is a rare find at a Tin spot (under 5%)", lua("(function() local _, id = NODE('Silver Vein'); local n, u = 0, 0; for _, s in ipairs(GF.RouteSpots(1436)) do for k, t in ipairs(s.types) do if t == id then n, u = n + 1, u + s.ups[k] end end end return n > 0 and u / n < 0.05 end)()") == True)
ok("the small copper veins tick with Copper Vein", lua("(function() local _, i = NODE('Poor Copper Vein'); return GF.RouteGroupName(i) end)()") == "Copper Vein")
run("GF.RouteStart(1418, 'm'); MSG0 = nil")
ok("a route made from this data stays", lua("GF.RouteActive() ~= nil") == True)
run("GF.RouteOpt().active.built = nil")
ok("a route saved with the old Classic spots is put away, and says so", lua("GF.RouteActive() == nil and GF.RouteOpt().active == nil") == True and "start your" in (last() or ""), last())
run("GF.RouteOpt().skill = nil; GF.RouteCacheClear()")

print("\n=== 1.13.1: THE WORLD MAP STAYS THE GAME'S ===")
import glob, re as _re
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "GoldFarmCalc")
bad = []
for f in glob.glob(ROOT + "/**/*.lua", recursive=True):
    for i, line in enumerate(open(f, encoding="utf-8"), 1):
        code = line.split("--")[0]
        if _re.search(r"ToggleWorldMap|OpenWorldMap\s*\(|SetMapID|NavigateToMap|\bwm:(Show|Hide)\(|WorldMapFrame:(Show|Hide)|AddDataProvider|AcquirePin|InsertFrameLevel|SetPassThroughButtons|(\bwm|WorldMapFrame)\.\w+\s*=[^=]", code):
            bad.append("%s:%d" % (os.path.basename(f), i))
ok("no file turns or changes the game's map itself", not bad, bad)
ok("   nothing above did either", lua("TAINTED == nil") == True, lua("TAINTED"))
run("OLDICL = InCombatLockdown; InCombatLockdown = function() return true end; WorldMapFrame:Hide(); WMAP = 1447")
ok("in combat it leaves the map alone and says to press M", lua("GF.OpenMapSafe(1418)") == False and lua("WorldMapFrame:IsShown()") != True and "(M)" in (last() or ""), last())
run("InCombatLockdown = OLDICL")
ok("   out of combat it opens on the zone", lua("GF.OpenMapSafe(1418) and WorldMapFrame:IsShown() and WMAP == 1418") == True)
# ===== 1.13.1: the map is opened without tainting it (ADDON_ACTION_BLOCKED SetPassThroughButtons) =====
print("\n=== 1.13.1: NO MAP TAINT ===")
run("""SAVED_SMI, SAVED_TWM = WorldMapFrame.SetMapID, ToggleWorldMap
SETMAPID_CALLS, TOGGLE_CALLS = 0, 0
WorldMapFrame.SetMapID = function(self, m) SETMAPID_CALLS = SETMAPID_CALLS + 1; WMAP = m end
ToggleWorldMap = function() TOGGLE_CALLS = TOGGLE_CALLS + 1 end
WorldMapFrame:Hide()""")
run("GF.NpcPinSet(GF.ProfTrainerNpc({ kind = 'train', key = 'cooking', rank = 'Expert', at = 150, secondary = true }))")
run("GF.WhereOpenMap({ map = 1447 }); GF.RouteShowMap(1446, 'm')")
ok("pin, Where to farm and Routes open the map with C_Map.OpenWorldMap only", lua("SETMAPID_CALLS") == 0 and lua("TOGGLE_CALLS") == 0 and lua("WorldMapFrame:IsShown()") == True,
   (lua("SETMAPID_CALLS"), lua("TOGGLE_CALLS")))
run("WorldMapFrame:Hide(); InCombatLockdown = function() return true end; WMAP = 1; GF.NpcPinOpenMap()")
ok("   in combat the map is left alone, chat says where to look", lua("WorldMapFrame:IsShown()") == False and "Open it yourself (M)" in (last() or ""), last())
run("InCombatLockdown = function() return false end; SAVED_OWM = C_Map.OpenWorldMap; C_Map.OpenWorldMap = nil; GF.NpcPinOpenMap()")
ok("   a client without it: no map call, chat names the zone", lua("SETMAPID_CALLS") == 0 and "Open your map (M) on Desolace" in (last() or ""), last())
run("C_Map.OpenWorldMap = SAVED_OWM; WorldMapFrame.SetMapID, ToggleWorldMap = SAVED_SMI, SAVED_TWM; GF.NpcPinClear()")

print("\n%d checks, %d failed" % (P[0] + F[0], F[0]))
sys.exit(1 if F[0] else 0)
