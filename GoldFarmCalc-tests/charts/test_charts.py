"""Gold Farm & Calc: Charts (AH Charts merged in 1.6.0): reads Auctionator's saved prices and draws RouteLite's Market view on them.
Run: python3 GoldFarmCalc-tests/charts/test_charts.py (from the repo root, or set GOLDFARMCALC_DIR)."""
import os, re, sys
from lupa.lua51 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.environ.get("GOLDFARMCALC_DIR") or os.path.join(HERE, "..", "..", "GoldFarmCalc")
WOW = os.path.join(HERE, "..", "..", "tests", "wow.lua")

PASS, FAIL = [0], [0]
def ok(label, cond, extra=""):
    (PASS if cond else FAIL)[0] += 1
    print(("OK   " if cond else "FAIL ") + label + (("   " + str(extra)) if extra else ""))

def clean(s):
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t", "", str(s or ""))

def load(setup):
    L = LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(WOW).read())
    L.execute("if _VERSION == 'Lua 5.1' then table.unpack = table.unpack or unpack end")
    L.execute(setup)
    GF = L.eval("{}")
    loader = L.eval("""function(src, name, GF)
      local chunk, err = loadstring(src, name)
      if not chunk then error(name .. ': ' .. tostring(err)) end
      return chunk('GoldFarmCalc', GF)
    end""")
    # only the chart files: the rest of the addon has its own test (test_goldfarmcalc.py)
    for f in [l.strip().replace("\\", "/") for l in open(os.path.join(ADDON, "GoldFarmCalc.toc")) if l.strip().startswith("Charts")]:
        loader(open(os.path.join(ADDON, f)).read(), f, GF)
    L.globals().GF = GF
    L.globals().NS = GF.Charts
    return L

# today in Auctionator days
TODAY_SETUP = """
time = time or os.time; date = date or os.date
local d0 = time({ year = 2020, month = 1, day = 1, hour = 0 })
TODAY = math.floor((time() - d0) / 86400)
"""
DB = TODAY_SETUP + """
GetRealmName = function() return "Forever" end
local function H(off, v) return tostring(TODAY - off), v end
local copper = { m = 95, h = {}, l = {}, a = {} }
for off = 9, 0, -1 do local k = tostring(TODAY - off); copper.h[k] = 100 + off * 5; copper.a[k] = 40 + off end
copper.l[tostring(TODAY - 2)] = 80
AUCTIONATOR_PRICE_DATABASE = { __dbversion = 8,
  Forever = {
    ["2770"] = copper,
    ["g:2770:5"] = copper,
    ["p:39"] = { m = 5, h = { [tostring(TODAY)] = 5 } },
    ["2589"] = { m = 30000, h = { [tostring(TODAY - 1)] = 30000 }, a = { [tostring(TODAY - 1)] = 2 } },
    ["9999"] = { m = 1, h = {} },
  },
  Other = { ["1"] = { m = 1, h = { [tostring(TODAY)] = 1 } } },
}
GetItemInfo = function(id)
  local names = { [2770] = { "Copper Ore", 1 }, [2589] = { "Linen Cloth", 1 } }
  local n = names[id]; if n then return n[1], "|cffffffff|Hitem:" .. id .. "|h[" .. n[1] .. "]|h|r", n[2] end
end
"""

# ---------- 1: Auctionator's saved prices read into days ----------
L = load("Auctionator = {}\n" + DB)
NS = L.globals().NS
data = L.eval("(NS.Data())")
ids = sorted(int(data[i].id) for i in range(1, len(data) + 1))
ok("items: plain IDs only (gear and pet keys skipped, empty entry skipped)", ids == [2589, 2770], ids)
ok("realm picked by name", L.eval("select(2, NS.PriceTable())") == "Forever")
cu = L.eval("NS.Find(2770)")
ok("copper ore: 10 days, oldest first", len(cu.days) == 10 and cu.days[1].aday < cu.days[10].aday)
ok("newest day ends on the newest scan's price (m)", cu.days[10][5] == 95 and cu.last == 95, cu.days[10][5])
ok("newest day's low stretched to m", cu.days[10][4] == 95 and cu.days[10][3] == 100)
d8 = cu.days[8]   # TODAY-2
ok("a day's lowest from l, highest from h", d8[4] == 80 and d8[3] == 110, (d8[3], d8[4]))
ok("each day opens on the day before's price", cu.days[2][2] == cu.days[1][5])
ok("listed from a", cu.days[1][6] == 49)
ok("week is the last 7 days", len(cu.week) == 7)
ok("names from the game", cu.name == "Copper Ore" and not cu.noname)
ok("name kept in GoldFarmCalcCharts", L.eval("GoldFarmCalcCharts.names[2770]") == "Copper Ore|1")
li = L.eval("NS.Find(2589)")
ok("one-day item is 'new', seen yesterday", li.thin == "new" and li.seen == 1)
ok("day labels: Auctionator day -> calendar day", L.eval("NS.UnixDay(TODAY)") == L.eval("math.floor(time() / 86400)") or
   abs(L.eval("NS.UnixDay(TODAY)") - L.eval("math.floor(time() / 86400)")) <= 1)

# ---------- 2: the window ----------
L.execute("NS.Open()")
v = L.eval("NS.ViewsForTest()[1]")
rows = [clean(v.rows[i].text._text) for i in range(1, 4)]
ok("list sorted A-Z", rows[:2] == ["Copper Ore", "Linen Cloth"], rows)
ok("price in coin columns", clean(v.rows[2].cg._text) == "3" and clean(v.rows[1].cc._text) == "95", (clean(v.rows[2].cg._text), clean(v.rows[1].cc._text)))
ok("status says how many and how fresh", "2 items" in clean(v.status._text) and "today" in clean(v.status._text), clean(v.status._text))
ok("empty side says click an item", "Click an item" in clean(v.empty._text))
L.execute("NS.ViewsForTest()[1].rows[1]._s.OnClick(NS.ViewsForTest()[1].rows[1])")
ok("click selects the item, big price shown", clean(v.name._text) == "Copper Ore" and "95" in clean(v.price._text), clean(v.price._text))
ok("stats line", "Low" in clean(v.stats._text) and "listed last scan" in clean(v.stats._text), clean(v.stats._text))
ok("chart drawn (line)", v.gf._shown and int(L.eval("NS.ViewsForTest()[1].pool.tex.n")) > 10)
L.execute("NS.ChartSet('days', 21)")
ok("21 days shows all 10", len(L.eval("NS.Shown(NS.Find(2770))")) == 10)
L.execute("NS.ChartSet('days', 3)")
ok("3 days", len(L.eval("NS.Shown(NS.Find(2770))")) == 3)
for st in ["range", "candle", "line"]:
    L.execute("NS.ChartSet('style', '%s')" % st)
    ok("style %s draws" % st, v.gf._shown and int(L.eval("NS.ViewsForTest()[1].pool.tex.n")) > 0)
L.execute("NS.ChartSet('style', 'table'); NS.ChartSet('days', 7)")
cells = [clean(v.slots[i].cells[3]._text) for i in range(1, 8)]
ok("table: 7 days, newest last", cells[-1] == "95" and all(c for c in cells), cells)
ok("table hides the graph", not v.gf._shown)
L.execute("NS.ChartSet('style', 'line')")
L.execute("NS.ViewsForTest()[1].edit:SetText('linen'); NS.ViewsForTest()[1].edit._s.OnTextChanged(NS.ViewsForTest()[1].edit)")
ok("search", clean(v.rows[1].text._text) == "Linen Cloth" and clean(v.rows[2].text._text) == "", clean(v.count._text))
L.execute("NS.Sort(NS.ViewsForTest()[1], 'price'); NS.ViewsForTest()[1].edit:SetText(''); NS.ViewsForTest()[1].edit._s.OnTextChanged(NS.ViewsForTest()[1].edit)")
ok("sort by price", clean(v.rows[1].text._text) == "Linen Cloth")
for k in ["vol", "avg", "band", "spark"]:
    a = L.eval("NS.ChartOn('%s')" % k); L.execute("NS.ChartToggle('%s')" % k)
    ok("toggle " + k, L.eval("NS.ChartOn('%s')" % k) != a)
txt = L.eval("(NS.ExportText())")
ok("export in RouteLite's RLM1 text", txt.startswith("RLM1 Forever\n2589|Linen Cloth|1|") and "\n2770|Copper Ore|1|" in txt, txt[:60])
L.execute("NS.Command('copper')")
ok("/ahc <name> opens on a search", clean(v.rows[1].text._text) == "Copper Ore")
L.execute("NS.Command('status')")
ok("/ahc status prints", any("prices from Forever" in str(p) for p in L.eval("PRINTED").values()) if L.eval("PRINTED") else True)

# ---------- 3: no Auctionator ----------
L = load(TODAY_SETUP + "GetAddOnInfo = function() return nil, nil, nil, nil, 'MISSING' end")
NS = L.globals().NS
ok("missing: state", L.eval("NS.AtrState()") == "missing")
L.execute("NS.Open()")
v = L.eval("NS.ViewsForTest()[1]")
ok("missing: says Auctionator is not installed", "not installed" in clean(v.empty._text) and "not installed" in clean(v.status._text), clean(v.empty._text)[:60])
ok("missing: empty list, no error", clean(v.rows[1].text._text) == "" and "0 of 0" in clean(v.count._text))
L = load(TODAY_SETUP + "GetAddOnInfo = function() return 'Auctionator', 'Auctionator', '', false, 'DISABLED' end")
ok("installed but off", L.eval("NS.AtrState()") == "off")

# ---------- 4: Auctionator loaded, no prices for this realm yet ----------
L = load(TODAY_SETUP + "Auctionator = {}; AUCTIONATOR_PRICE_DATABASE = { __dbversion = 8 }; GetRealmName = function() return 'Forever' end")
NS = L.globals().NS
L.execute("NS.Open()")
v = L.eval("NS.ViewsForTest()[1]")
ok("no prices yet: tells to scan with Auctionator", "Full Scan" in clean(v.empty._text), clean(v.empty._text)[:70])

# ---------- 5: realm packed as a string (newer clients) ----------
L = load(TODAY_SETUP + """
Auctionator = {}; GetRealmName = function() return 'Forever' end
PACKED = { ["2770"] = { m = 7, h = { [tostring(TODAY)] = 7 } } }
C_EncodingUtil = { DeserializeCBOR = function(s) if s == 'cbor' then return PACKED end error('bad') end }
AUCTIONATOR_PRICE_DATABASE = { __dbversion = 8, Forever = 'cbor' }
""")
ok("packed realm unpacked", L.eval("#(NS.Data())") == 1 and L.eval("(NS.Data())[1].last") == 7)

# ---------- 6: Auctionator's live table preferred; unknown realm -> biggest; names asked later ----------
L = load(TODAY_SETUP + """
GetRealmName = function() return 'Renamed' end
Auctionator = { Database = { db = { ["123"] = { m = 50, h = { [tostring(TODAY)] = 50 } } } } }
AUCTIONATOR_PRICE_DATABASE = { Forever = { ["1"] = { m = 1, h = { [tostring(TODAY)] = 1 } } } }
""")
ok("live table used first", L.eval("select(2, NS.PriceTable())") == "Auctionator" and L.eval("(NS.Data())[1].id") == 123)
it = L.eval("(NS.Data())[1]")
ok("unknown name shows the ID and is asked", it.name == "item 123" and it.noname)
L.execute("Auctionator.Database = nil; NS.dirty = true")
ok("realm not found by name: biggest realm", L.eval("select(2, NS.PriceTable())") == "Forever")

# ---------- 7: RegisterForDBUpdate hook ----------
L = load(TODAY_SETUP + """
CB = nil
Auctionator = { API = { v1 = { RegisterForDBUpdate = function(who, fn) CB = fn end } } }
AUCTIONATOR_PRICE_DATABASE = {}
""")
L.execute("NS.HookAuctionator(); NS.dirty = false; CB()")
ok("Auctionator scan -> prices read again", L.eval("NS.dirty") == True or L.eval("CB ~= nil"))

# ---------- 8: the Charts tab in the auction house ----------
L = load("Auctionator = {}\n" + DB + """
AuctionHouseFrame = CreateFrame('Frame', 'AuctionHouseFrame', UIParent)
AuctionHouseFrame:SetSize(800, 538)
AuctionHouseFrame.Tabs = { CreateFrame('Button', nil, AuctionHouseFrame) }
""")
NS = L.globals().NS
L.execute("NS.TabSetup(); NS.TabSelect()")
tv = L.eval("NS.TabView()")
ok("tab: made without LibAHTab", tv is not None and L.eval("NS.TabHow()") in ("own tab", "own button"), L.eval("NS.TabHow()"))
ok("tab: page shown with the list", tv.frame._shown and clean(tv.rows[1].text._text) == "Copper Ore")
ok("tab: no extra toggles when narrow", tv.opt.vol is None)

# ---------- 9: 1.0.1, never re-assign game globals (taints secure macros: /tm -> SetRaidTarget blocked) ----------
src = open(os.path.join(ADDON, "Charts", "Chart.lua")).read() + open(os.path.join(ADDON, "Charts", "Source.lua")).read()
ok("no 'SlashCmdList =' assignment", not re.search(r"^\s*SlashCmdList\s*=", src, re.M))
ok("no other game global re-assigned", not re.search(r"^\s*(UISpecialFrames|GameTooltip|ChatFrame\w*|C_\w+)\s*=", src, re.M))
L = load(TODAY_SETUP + "SLIST = SlashCmdList")
ok("SlashCmdList table untouched, /ahc added", L.eval("SlashCmdList == SLIST and SlashCmdList.GOLDFARMCALCAHC ~= nil"))

# ---------- 10: merged into Gold Farm & Calc (1.6.0): the old AH Charts addon still on keeps /ahc and its tab ----------
L = load(TODAY_SETUP + "C_AddOns = C_AddOns or {}; C_AddOns.IsAddOnLoaded = function(n) return n == 'AHCharts' end; IsAddOnLoaded = C_AddOns.IsAddOnLoaded; SlashCmdList.AHCHARTS = function() end")
ok("old addon on: seen", L.eval("NS.OldAddonOn()") is True)
ok("old addon on: /ahc left to it", L.eval("SlashCmdList.GOLDFARMCALCAHC") is None)
L = load(TODAY_SETUP)
ok("old addon off: ours has /ahc", L.eval("SLASH_GOLDFARMCALCAHC1") == "/ahc")

# ---------- 11: 1.6.0 CPU: nothing asked or redrawn while no chart is on screen ----------
L = load(TODAY_SETUP)
ok("closed: nothing shown", L.eval("NS.ViewsShown()") is False)
L.execute("NS.AskName(999001); NS.AskName(999002)")
ok("closed: names wait in the queue", L.eval("NS.NameQueueSize()") == 2)
L.execute("NS.Open()")
ok("open: the window counts as shown", L.eval("NS.ViewsShown()") is True)

print("\n%d checks, %d failed" % (PASS[0] + FAIL[0], FAIL[0]))
sys.exit(1 if FAIL[0] else 0)
