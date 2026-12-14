"""0.53.0: UI/UX revamp. Yes/no boxes before removing, a chat line after; welcome / updated line and /rlite new;
Settings: Reset this page with a count; ? help on windows; item tooltips one line per topic, Shift for more;
the Market chart in 5 styles with its options."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
run("""C_AddOns.GetAddOnMetadata = function(a, k) if k == 'Version' then return '0.53.0' end end
PRINTED = PRINTED or {}; RouteLiteDB = nil""")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
def printed(): return clean(" ".join(str(v) for v in (lua("PRINTED") or {}).values()))

print("=== welcome ===")
ok("a new character gets the welcome line", "RouteLite is ready. Type /rlite for the menu" in printed(), printed()[:120])
run("PRINTED = {}; RouteLiteDB.seenVersion = '0.52.1'; RL.freshInstall = false; RL.HelloLine()")
ok("after an update: updated to, /rlite new", "RouteLite updated to 0.53.0. Type /rlite new" in printed(), printed()[:120])
run("PRINTED = {}; RL.HelloLine()")
ok("   only once", printed() == "", printed())
run("PRINTED = {}; SlashCmdList.ROUTELITE('new')")
ok("/rlite new lists what changed", "What's new in 0.5" in printed() and "Hero Book" in printed(), printed()[:100])

print("=== yes/no boxes ===")
run("""SHOWN = nil; StaticPopupDialogs = {}; function StaticPopup_Show(w) SHOWN = w end
RouteLiteDB.lootLog = { [299] = { k = 40, c = 0, i = {} }, [300] = { k = 2, c = 0, i = {} } }
PRINTED = {}; RL.GoldLootForgetAsk()""")
ok("Forget my loot records asks first", lua("SHOWN") == "ROUTELITE_CONFIRM" and lua("next(RouteLiteDB.lootLog) ~= nil") is True)
ok("   the box says what happens", "starts learning again" in lua("StaticPopupDialogs.ROUTELITE_CONFIRM.text"))
run("StaticPopupDialogs.ROUTELITE_CONFIRM.OnAccept()")
ok("   yes: forgotten, and the chat says how many kills", lua("next(RouteLiteDB.lootLog) == nil") is True and "Loot records forgotten (42 kills)" in printed(), printed())
for fn, word in (("FlightsForgetAsk", "flight masters"), ("ChatRemoveAsk", "Close the Whispers"), ("MemReloadAsk", "Reload the interface")):
    run("SHOWN = nil; StaticPopupDialogs.ROUTELITE_CONFIRM = nil; RL.%s()" % fn)
    ok("%s asks first" % fn, lua("SHOWN") == "ROUTELITE_CONFIRM" and word in lua("StaticPopupDialogs.ROUTELITE_CONFIRM.text"))
labels = lua("(function() local o = {} for _, t in ipairs({'Helpers', 'Look', 'Advanced'}) do for _, l in ipairs(RL.SettingsTopicLines(t)) do if l.kind == 'action' then o[#o+1] = l.label .. '=' .. (l.button or '') end end end return table.concat(o, '|') end)()")
ok("Settings buttons that ask end with ...", all(s in labels for s in ("Forget my loot records=Forget...", "Remove RouteLite chat tabs=Remove...", "Forget the flight paths=Forget...", "Reload UI=Reload...")), labels)

print("=== Reset this page ===")
L = "(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('%s')) do o[#o+1] = l.label end return table.concat(o, '|') end)()"
ok("every topic ends with Reset this page", all("Reset this page" in lua(L % t) for t in ("Guide & route", "Quests", "Arrow", "World map", "XP bar", "Helpers", "Market", "Look", "Advanced")))
ok("   all at default on a new character", "Reset this page (all at default)" in lua(L % "Helpers"), lua(L % "Helpers")[-60:])
run("RL.HelperToggle('sell'); RL.HelperToggle('rareSound')")
ok("two helpers changed: counted", "Reset this page (2 changed)" in lua(L % "Helpers"), lua(L % "Helpers")[-60:])
run("SHOWN = nil; PRINTED = {}; for _, l in ipairs(RL.SettingsTopicLines('Helpers')) do if (l.label or ''):find('^Reset this page') then l.click() end end")
ok("   Reset asks first", lua("SHOWN") == "ROUTELITE_CONFIRM" and lua("RL.HelperOn('sell')") is False)
run("StaticPopupDialogs.ROUTELITE_CONFIRM.OnAccept()")
ok("   yes: back to default, and said in chat", lua("RL.HelperOn('sell')") is True and lua("RL.HelperOn('rareSound')") is True and "Helpers settings are back to default" in printed(), printed())
run("RL.MarketChartOpt('style'); RL.MarketChartOpt('days')")
ok("Market: chart style and days count as changes", "Reset this page (2 changed)" in lua(L % "Market"), lua(L % "Market")[-60:])
run("RL.SettingsReset('Market')")
ok("   reset: the table and the week again", lua("RL.MarketChartStyle()") == "line" and lua("RL.MarketChartDays()") == 7)

print("=== ? help ===")
run("RL.SettingsOpen()")
ok("Settings has a ? with its help", lua("RouteLiteSettings.helpQ ~= nil and RouteLiteSettings.helpQ.key == 'settings'") is True)
ok("the guide has one", lua("RouteLiteFrame.helpQ ~= nil") is True)
run("RL.ZonesToggle()")
ok("a side window (zones) has one", lua("RL.ZonesFrame().helpQ ~= nil") is True)
run("GameTooltip.lines = {}; local old = GameTooltip.AddLine; HELPTXT = {}; GameTooltip.AddLine = function(self, t, ...) HELPTXT[#HELPTXT+1] = t end; RouteLiteSettings.helpQ._s.OnEnter(RouteLiteSettings.helpQ); GameTooltip.AddLine = old")
ok("   hovering it explains the window", "Search finds a setting" in " ".join(str(v) for v in lua("HELPTXT").values()))

print("=== tooltips ===")
run("""TIP = {}; T = { AddLine = function(self, s) TIP[#TIP+1] = s end, Show = function() end, IsShown = function() return true end }
function Tip(id) TIP = {}; RL.QuestTipItem(T, id); return table.concat(TIP, '|') end""")
t = lua("Tip(19307)")
ok("a changed item: one line and Shift: more", t == "Changed in Forever|Shift: more", t)
run("IsShiftKeyDown = function() return true end; RL.QuestTipShift()")
t = "|".join(str(v) for v in lua("TIP").values())
ok("   pressing Shift adds what changed", "Classic Era: Heals 2000 damage over 8 sec." in t, t)
run("RL.QuestTipShift()")
ok("   only once", "|".join(str(v) for v in lua("TIP").values()) == t)
run("IsShiftKeyDown = function() return false end")
ok("an item with nothing more has no hint", "Shift: more" not in lua("Tip(260210)"), lua("Tip(260210)"))

print("=== chart ===")
run("""NOW = 86400 * 20000 + 3600
function time() return NOW end
for d = 6, 0, -1 do RL.MarketRecord(2770, 'Copper Ore', 1, 100 + d * 10, 50 + d, NOW - d * 86400) end
RL.MarketChartOpen()""")
ok("the chart window opens", lua("#RL.MarketViewsForTest()") >= 1)
styles = []
for i in range(4):
    s = lua("RL.MarketChartStyle()")
    run("for _, v in ipairs(RL.MarketViewsForTest()) do v.sel = 2770; RL.MarketViewDraw(v) end")
    styles.append(s)
    shown = lua("(function() local v = RL.MarketViewsForTest()[1]; return v.gf:IsShown() end)()")
    ok("style %s draws (graph %s)" % (s, "hidden: table" if s == "table" else "shown"), shown is (s != "table"))
    run("RL.MarketChartOpt('style')")
ok("0.54: 4 styles in turn, the line first", styles == ["line", "range", "candle", "table"], styles)
ok("   back to the line after the table", lua("RL.MarketChartStyle()") == "line")
run("RL.MarketChartSet('style', 'candle')")
ok("   the switch under the chart picks a style and lights it", lua("RL.MarketChartStyle()") == "candle" and lua("RL.MarketViewsForTest()[1].opt.candle.on") is True and lua("RL.MarketViewsForTest()[1].opt.line.on") is False)
run("RL.MarketChartSet('style', 'line'); RL.MarketChartOpt('avg'); RL.MarketChartSet('days', 3)")
ok("options: average off, last 3 days", lua("RL.MarketChartOn('avg')") is False and lua("RL.MarketChartDays()") == 3)
ok("   the 3d switch is lit", lua("RL.MarketViewsForTest()[1].opt.d3.on") is True and lua("RL.MarketViewsForTest()[1].opt.d7.on") is False)
ok("   listed and band are off by default", lua("RL.MarketChartOn('vol')") is False and lua("RL.MarketChartOn('band')") is False)
run("RL.MarketChartOpt('vol'); RL.MarketChartOpt('band')")
ok("   and can be turned on", lua("RL.MarketChartOn('vol')") is True and lua("RL.MarketChartOn('band')") is True)
ok("Settings > Market has the chart options", all(s in lua(L % "Market") for s in ("Chart style", "How many were listed", "Average price line", "Low to high band", "Days shown")))
import sys
sys.exit(summary())
