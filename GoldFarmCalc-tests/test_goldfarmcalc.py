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
st = clean(lua("GoldFarmCalcFarm.status:GetText()"))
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
st = clean(lua("GoldFarmCalcFarm.status:GetText()"))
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
ok("bar and window are narrower (250)", lua("GoldFarmCalcBar:GetWidth()") == 250)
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

print("\n%d checks, %d failed" % (P[0] + F[0], F[0]))
sys.exit(1 if F[0] else 0)
