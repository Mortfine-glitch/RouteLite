"""0.54.0: the clean look. Market window (one top bar, coin columns, price once, chart switches), flat buttons in every
RouteLite window, the Menu as rows, Settings switches, a quieter trip list, and disenchant results on tooltips for
enchanters."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

def clean(s):
    import re
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t", "", s or "")

print("=== market ===")
run("""NOW = 86400 * 20000 + 3600
function time() return NOW end
for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end
RL.MarketRecord(2589, 'Linen Cloth', 1, 30, 200)
RL.MarketRecord(14047, 'Runecloth', 1, 900, 1, NOW - 86400); RL.MarketRecord(14047, nil, nil, 1800, 1)
RL.MarketRecord(12359, 'Thorium Bar', 1, 22755, 40)
W, V = RL.MarketChartOpen(2770)""")
g, s, c = lua("RL.MarketCoinParts(22755)")
ok("a price is cut in gold, silver and copper columns", clean(g) == "2" and clean(s) == "27" and clean(c) == "55", (g, s, c))
g, s, c = lua("RL.MarketCoinParts(4000)")
ok("   no copper: its column stays empty", clean(g) == "" and clean(s) == "40" and c == "", (g, s, c))
ok("a real move shows its %", clean(lua("(function() for _, it in ipairs(RL.MarketViewData()) do if it.id == 2770 then return RL.MarketMoveText(it) end end end)()")) == "-23%")
ok("too little data says new, not +100%", clean(lua("(function() for _, it in ipairs(RL.MarketViewData()) do if it.id == 14047 then return RL.MarketMoveText(it) end end end)()")) == "new")
ok("a small move is grey", "6f6858" in lua("RL.MarketMoveText({ pct = 2.4 })"))
ok("the header has the price once and the change beside it", "SilverIcon" in lua("V.price:GetText()") and "this week" in clean(lua("V.change:GetText()")), lua("V.change:GetText()"))
ok("   and one quiet line: low, high, avg, listed now", all(k in clean(lua("V.stats:GetText()")) for k in ("Low", "High", "Avg", "listed now")), clean(lua("V.stats:GetText()")))
ok("the line style is the default", lua("RL.MarketChartStyle()") == "line" and lua("V.gf:IsShown()") is True)
ok("   the switches under the chart: 4 styles, 3d / 7d, Export", lua("V.opt.line ~= nil and V.opt.table ~= nil and V.opt.d3 ~= nil and V.opt.d7 ~= nil and V.export ~= nil") is True)
ok("   the line is lit", lua("V.opt.line.on") is True and lua("V.opt.range.on") is False)
ok("no sparkline in the list unless asked", lua("V.rows[1].spark:IsShown()") is False)
run("RouteLiteDB.marketSpark = true; RL.MarketViewDraw(V)")
ok("   Settings > Market can turn them on", lua("V.rows[1].spark:IsShown()") is True)
run("RouteLiteDB.marketSpark = nil; RL.MarketViewSort(V)")
ok("the Sort button steps A-Z, moves, price", lua("V.sort") == "moves" and "moves" in lua("V.sortBtn:GetText()"))
run("RL.MarketViewSort(V); RL.MarketViewSort(V)")
ok("   and back to A-Z", lua("V.sort") == "name")
run("""CALLED = {}
RL.MarketCanScan = function() return false, 'Full scan possible in 13 min' end
RL.MarketScan = function() CALLED[#CALLED+1] = 'full' end
RL.MarketCatScan = function() CALLED[#CALLED+1] = 'cat' end""")
ok("one Scan button: by category when a full scan must wait", lua("RL.MarketScanClick('LeftButton')") == "cat")
run("RL.MarketCanScan = function() return true end")
ok("   a full scan when the game allows it", lua("RL.MarketScanClick('LeftButton')") == "full")
ok("   right-click: always by category", lua("RL.MarketScanClick('RightButton')") == "cat")

run("""for d = 6, 0, -1 do RL.MarketRecord(3590, 'Spiky Thing', 1, d == 0 and 2500 or 500, 20, NOW - d * 86400) end
for d = 6, 0, -1 do RL.MarketRecord(3591, 'Lonely Thing', 1, 1000 + d, 1, NOW - d * 86400) end
RL.marketVersion = RL.marketVersion + 1""")
def mv(i): return clean(lua("(function() for _, it in ipairs(RL.MarketViewData()) do if it.id == %d then return RL.MarketMoveText(it) end end end)()" % i))
ok("0.54.1: a 400%% jump says spike", mv(3590) == "spike", mv(3590))
ok("   an item usually listed once says rare", mv(3591) == "rare", mv(3591))
ok("   by moves they go after the real moves", lua("(function() local l = RL.MarketViewList('', 'moves'); return l[1].id end)()") == 2770)

print("=== flat buttons ===")
run("""B = CreateFrame('Button', nil, W, 'UIPanelButtonTemplate')
B.Left = B:CreateTexture(); B.Middle = B:CreateTexture(); B.Right = B:CreateTexture()
RL.ThemeRetint()""")
ok("a panel button in a RouteLite window is drawn flat", lua("B._rlFlat ~= nil and B._rlFlat.on") is True)
ok("   the game's art is hidden", lua("B.Left._alpha") == 0)
run("RL.ButtonLookToggle()")
ok("Settings > Look 'Flat buttons' off: the game's art is back", lua("B._rlFlat.on") is False and lua("B.Left._alpha") == 1)
run("RL.ButtonLookToggle()")
ok("   and on again", lua("RL.ButtonsFlat()") is True and lua("B._rlFlat.on") is True)
ok("Settings > Look lists it", "Flat buttons" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Look')) do o[#o+1] = l.label or '' end return table.concat(o, '|') end)()"))
ok("Settings > Helpers lists the disenchant results", "Disenchant results on tooltips" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Helpers')) do o[#o+1] = l.label or '' end return table.concat(o, '|') end)()"))

print("=== menu ===")
run("for _, f in ipairs(FRAMES) do if f._text == 'Menu' and f._s.OnClick then MENUBTN = f end end; MENUBTN._s.OnClick(MENUBTN)")
ok("the Menu's windows are rows, not panel buttons", lua("(function() local n = 0 for _, r in ipairs(RouteLiteMenu.rows or {}) do if r.Left == nil and r.dot then n = n + 1 end end return n end)()") == 9)   # 0.57.1: Hero Book row removed
run("RL.MarketRealm().lastFull = NOW - 5 * 60; RL.MenuRefresh()")
ok("   the Market row says when it was scanned", "5 min ago" in lua("(function() for _, r in ipairs(RouteLiteMenu.rows) do if r:GetText() == 'Market (AH prices)' then return r.hint:GetText() end end end)()"))

print("=== settings ===")
run("S = RL.SettingsOpen('guide')")
row = "(function() for i = 1, 9 do local r = S.rows[i]; if r.line and r.line.label == 'Guide' and r.line.kind == 'choice' then return i end end end)()"
i = lua(row)
ok("the Guide choice is a 3-option switch", i is not None and lua("S.rows[%d].segs[3]:IsShown()" % i) is True, i)
run("G = nil; for k = 1, 3 do local g = S.rows[%d].segs[k]; if g.opt[1] == 'Full 1-60' then G = g end end; G._s.OnClick(G)" % i)
ok("   clicking Full 1-60 picks it", lua("RL.GuideMode()") == "full")
run("for k = 1, 3 do local g = S.rows[%d].segs[k]; if g.opt[1] == 'Start' then g._s.OnClick(g) end end" % i)
ok("   and Start goes back", lua("RL.GuideMode()") == "start")
ok("section titles are gold capitals", "c9a227" in lua("(function() for i = 1, 9 do local r = S.rows[i]; if r.line and r.line.section then return r.text:GetText() end end end)()"))
ok("no 'more below - scroll' words", lua("S.more:IsShown()") is False)

print("=== trip ===")
run("""RL.TravelPlan = function() return { { text = 'Fly from Thunder Bluff, Mulgore to Orgrimmar, Durotar (3:27)', kind = 'fly' }, { text = 'Take the zeppelin from Orgrimmar to Undercity', kind = 'boat' } } end
RouteLiteDB.destination = nil""")
src = open(os.path.join(ADDON, "Zones.lua")).read()
ok("trip steps put the flight time on the right", 'right = t and ("|cff9d9d9d" .. t .. "|r")' in src)
ok("   Cancel trip is quiet and last", '"|cffe07a6aCancel trip|r"' in src)

print("=== disenchant ===")
run("""SKILL = nil
GetNumSkillLines = function() return SKILL and 2 or 1 end
GetSkillLineInfo = function(i) if i == 1 then return 'Professions', true end return 'Enchanting', false, nil, SKILL end
ITEMS = { [1] = { 'Green Boots', 2, 12, 4 }, [2] = { 'Green Sword', 2, 22, 2 }, [3] = { 'Blue Helm', 3, 33, 4 },
          [4] = { 'Purple Ring', 4, 62, 4 }, [5] = { 'White Shirt', 1, 20, 4 }, [6] = { 'Copper Ore', 1, 10, 7 } }
GetItemInfo = function(id)
  if type(id) == 'number' and ITEMS[id] then local t = ITEMS[id]; return t[1], nil, t[2], t[3], nil, nil, nil, nil, nil, nil, nil, t[4] end
  return nil
end
TIP = {}; T = { AddLine = function(self, s) TIP[#TIP+1] = s end, Show = function() end, IsShown = function() return true end }
function Tip(id, shift) TIP = {}; local m = RL.DisenchantTip(T, id, shift); return table.concat(TIP, '||'), m and #m or 0 end""")
t, n = lua("Tip(1)")
ok("no Enchanting: nothing on the tooltip", t == "", t)
run("SKILL = 40")
t, n = lua("Tip(1)")
ok("an enchanter sees the most likely result of green boots", "Disenchant: 1-2 Strange Dust" in clean(t) and "80%" in clean(t), clean(t))
ok("   the other results wait for Shift", n == 1)
t, n = lua("Tip(1, true)")
ok("   Shift: every result with its chance", "or 1-2 Lesser Magic Essence" in clean(t) and "20%" in clean(t), clean(t))
t, n = lua("Tip(2)")
ok("a green weapon gives essence first", "Lesser Astral Essence" in clean(t) and "75%" in clean(t), clean(t))
ok("   skill 40 is enough for level 22 (needs 25)", "needs" not in clean(t))
t, n = lua("Tip(3)")
ok("a blue item gives its shard", "Small Glowing Shard" in clean(t) and "100%" in clean(t), clean(t))
ok("   too low a skill says so", "needs 75" in clean(t), clean(t))
run("SKILL = 300")
t, n = lua("Tip(4)")
ok("a purple item gives Nexus Crystals", "1-2 Nexus Crystal" in clean(t), clean(t))
t, n = lua("Tip(5)")
ok("white items: nothing", t == "")
t, n = lua("Tip(6)")
ok("not armor or a weapon: nothing", t == "")
run("RL.HelperToggle('disenchant')")
t, n = lua("Tip(1)")
ok("the helper can be turned off (Settings > Helpers)", t == "")
run("RL.HelperToggle('disenchant')")
ok("results come from the table, no other addon", "no other addon's code" in open(os.path.join(ADDON, "Disenchant.lua")).read())

print("=== 0.54.1: the game's Disenchantable line is enough ===")
run("""SKILL = nil; IsPlayerSpell = function() return false end
GameTooltipTextLeft2 = { GetText = function() return 'Soulbound' end }
GameTooltipTextLeft3 = { GetText = function() return 'Disenchantable' end }
T.GetName = function() return 'GameTooltip' end; T.NumLines = function() return 3 end""")
t, n = lua("Tip(1)")
ok("skill list silent, but the tooltip says Disenchantable: the line shows", "Strange Dust" in clean(t), clean(t))
run("GameTooltipTextLeft3 = { GetText = function() return 'Sell Price' end }")
t, n = lua("Tip(1)")
ok("   without that line: nothing", t == "")
run("RL.QuestNeedsItem = function() error('boom') end; SKILL = 40; TIP = {}; RL.QuestTipItem(T, 1)")
ok("a failing quest part no longer hides the disenchant line", "Strange Dust" in clean(lua("table.concat(TIP, '||')")), lua("table.concat(TIP, '||')"))
run("PR = {}; RL.Print = function(s) PR[#PR+1] = s end; RL.DisenchantCommand('1')")
ok("/rlite de says what it sees", "Enchanting 40" in lua("table.concat(PR, ' ')") and "Green Boots" in lua("table.concat(PR, ' ')"), lua("table.concat(PR, ' ')"))

import sys
sys.exit(summary())
