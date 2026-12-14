"""0.41.4: option 5 of the chart mockups: sparklines in the list, the week as a table, black background."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""
local realm = RL.MarketRealm(); realm.items = {}
local d = RL.MarketDay()
realm.items[12359] = "Thorium Bar|1|" .. (d-2) .. ",1000,1100,900,1000,10;" .. (d-1) .. ",1000,1300,1000,1200,8;" .. d .. ",1200,1200,1200,1200,5"
realm.items[2770] = "Copper Ore|1|" .. d .. ",50,50,50,50,4"
RL.marketVersion = (RL.marketVersion or 0) + 1
RouteLiteDB.chartStyle = 'table'; RouteLiteDB.marketSpark = true
W, V = RL.MarketChartOpen(12359)
""")
ok("the window is black inside", lua("(function() local p = V.frame; return p.bg._col[1] + p.bg._col[2] + p.bg._col[3] end)()") == 0)
ok("three days: three lines in the table, oldest first", lua("V.slots[3].cells[1]:GetText()") != "" and lua("V.slots[4].cells[1]:GetText()") == "")
ok("   the change from the day before", "+20.0%" in clean(lua("V.slots[2].cells[5]:GetText()")), lua("V.slots[2].cells[5]:GetText()"))
ok("   a day without change is grey", "9d9d9d" in lua("V.slots[3].cells[5]:GetText()"))
ok("   the table has headers", lua("V.head[1]:GetText()") == "Day" and lua("V.head[6]:GetText()") == "Listed")
row = "(function() for i = 1, 5 do if V.rows[i].id == 12359 then return V.rows[i] end end end)()"
run("R = " + row)
ok("the list row shows its sparkline (dots when lines are missing)", lua("(function() local n = 0 for _, t in ipairs(R.spark.segs) do if t:IsShown() then n = n + 1 end end return n end)()") == 3)
ok("   green for a week going up", lua("R.spark.segs[1]._col[2]") > 0.5)
ok("   and its change", "+20%" in clean(lua("R.pct:GetText()")))
run("R2 = (function() for i = 1, 5 do if V.rows[i].id == 2770 then return V.rows[i] end end end)()")
ok("one day only: no sparkline", lua("(function() local n = 0 for _, t in ipairs(R2.spark.segs) do if t:IsShown() then n = n + 1 end end return n end)()") == 0)
# with real lines
run("""
LINES = 0
local f = CreateFrame("Frame")
f.CreateLine = function(self)
  local t = self:CreateTexture(); LINES = LINES + 1
  t.SetStartPoint = function(s, ...) s._start = { ... } end; t.SetEndPoint = function(s, ...) s._end = { ... } end
  return t
end
RL.MarketSpark(f, { days = { {1,1,1,1,100,1}, {2,1,1,1,300,1}, {3,1,1,1,200,1} }, pct = 100 })
F = f
""")
ok("with lines: one line between each two days", lua("(function() local n = 0 for _, t in ipairs(F.segs) do if t:IsShown() then n = n + 1 end end return n end)()") == 2)
ok("   the middle day is drawn highest", lua("F.segs[1]._end[4]") > lua("F.segs[1]._start[4]") and lua("F.segs[2]._end[4]") < lua("F.segs[2]._start[4]"))
ok("no candles left in the code", "s.wick" not in open(os.path.join(ADDON, "MarketChart.lua")).read())
summary()
