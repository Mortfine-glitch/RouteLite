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
order = [l.strip() for l in open(os.path.join(ADDON, "GoldFarmCalc.toc")) if l.strip().endswith(".lua")]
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
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton')")
ok("left-click: the bar with its window", lua("GoldFarmCalcBar:IsShown() and GoldFarmCalcFarm:IsShown()") == True)
run("GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton')")
ok("   again: both close", lua("GoldFarmCalcBar:IsShown()") == False)
run("GoldFarmCalcCalculator:Hide(); GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'RightButton')")
ok("right-click: the calculator", lua("GoldFarmCalcCalculator:IsShown()") == True)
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
for key in ["session", "zones", "sessions", "chart", "loot", "prices", "look", "bar", "xp"]:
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
run("SHIFT = true; GoldFarmCalcMenu:Hide(); GoldFarmCalcMinimapButton._s.OnClick(GoldFarmCalcMinimapButton, 'LeftButton'); SHIFT = false")
ok("shift-click on the minimap coin: the menu", lua("GoldFarmCalcMenu:IsShown()") == True)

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
z = lua("GF.HistZones()")
ok("zones: best gold per hour first", z[1].zone == "Felwood" and z[2].zone == "Thunder Bluff", "%s %s" % (z[1].zone, z[2].zone))
run("GF.HistFilterCycle()")
ok("the character filter: one character at a time", lua("GF.HistFilter()") == "Alt-Forever" and lua("#GF.HistSessions()") == 1)
run("GF.DB().histChar = nil")
run("GF.MenuToggle('zones')")
ok("Zones page lists both zones", clean(lua("GF.MenuPageFrame('zones').t.rows[1].cells[1]:GetText()")) == "Felwood" and clean(lua("GF.MenuPageFrame('zones').t.rows[2].cells[1]:GetText()")) == "Thunder Bluff")
run("GF.MenuToggle('sessions')")
ok("Sessions page lists them, newest first", clean(lua("GF.MenuPageFrame('sessions').t.rows[1].cells[2]:GetText()")) == "Thunder Bluff")
run("GF.MenuToggle('loot')")
ok("Loot page shows the silk cloth", "Silk Cloth" in clean(lua("GF.MenuPageFrame('loot').t.rows[1].cells[1]:GetText()")))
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

print("\n%d checks, %d failed" % (P[0] + F[0], F[0]))
sys.exit(1 if F[0] else 0)
