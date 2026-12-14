"""0.53.1: mob and item tooltips stay short. A mob that drops 13 pages of the Green Hills of Stranglethorn showed 26
lines: now the pages are one line, done ones are left out, at most 3 quests show, and Shift adds the rest."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""NEEDS = {}
local ch = { 'Chapter I', 'Chapter I', 'Chapter I', 'Chapter I', 'Chapter II', 'Chapter II', 'Chapter II', 'Chapter II', 'Chapter III', 'Chapter III', 'Chapter III', 'Chapter III', 'Chapter IV' }
local pg = { 1, 4, 6, 8, 10, 11, 14, 16, 18, 20, 21, 24, 25 }
for i = 1, 13 do
  local done = (pg[i] == 18 or pg[i] == 24)
  NEEDS[#NEEDS + 1] = { quest = 338 + math.floor((i - 1) / 4), title = ch[i], text = (done and '1/1' or '0/1') .. ' Green Hills of Stranglethorn - Page ' .. pg[i], done = done, item = 2725 + i }
end
function Lines(full) local a, b = RL.QuestTipLines(NEEDS, nil, full); local o = {} for _, l in ipairs(a) do o[#o+1] = l.text end; return table.concat(o, '|'), #b end""")
t, rest = lua("Lines()")
ok("the 11 pages still needed are one line", t == "Green Hills of Stranglethorn: 11 still needed", t)
ok("   the rest waits for Shift", rest == 26, rest)
t, rest = lua("Lines(true)")
ok("Shift held: every line as before", t.count("|") == 25 and rest == 0, t.count("|"))
run("""NEEDS = {
  { quest = 1, title = 'Wolves', text = 'Young Wolf slain: 2/8', done = false },
  { quest = 2, title = 'Bears', text = 'Bear slain: 0/5', done = false },
  { quest = 3, title = 'Spiders', text = 'Spider slain: 1/4', done = false },
  { quest = 4, title = 'Boars', text = 'Boar slain: 3/6', done = false },
  { quest = 5, title = 'Done one', text = 'Rat slain: 4/4', done = true } }""")
t, rest = lua("Lines()")
ok("different quests: at most 3 show", t == "Wolves|  Young Wolf slain: 2/8|Bears|  Bear slain: 0/5|Spiders|  Spider slain: 1/4", t)
ok("   the 4th and the done one wait for Shift", rest == 4, rest)
run("""TIP = {}; T = { AddLine = function(self, s) TIP[#TIP+1] = s end, Show = function() end, IsShown = function() return true end }
RL.QuestNeedsNpc = function() return NEEDS end; UnitGUID = function() return 'Creature-0-1-2-3-1234-5' end
RL.QuestTipUnit(T, 'mouseover')""")
tip = [str(v) for v in lua("TIP").values()]
ok("a mob tooltip ends with Shift: more", tip[-1] == "Shift: more" and len(tip) == 7, tip)
run("IsShiftKeyDown = function() return true end; RL.QuestTipShift()")
tip2 = [str(v) for v in lua("TIP").values()]
ok("   pressing Shift adds the rest", "Boars" in tip2 and "Done one" in tip2, tip2)

print("=== skin fonts ===")
run("""GameFontHighlightLarge = GameFontHighlightLarge or { _name = 'GameFontHighlightLarge', GetName = function() return 'GameFontHighlightLarge' end }
GameFontHighlight = GameFontHighlight or { _name = 'GameFontHighlight', GetName = function() return 'GameFontHighlight' end }
RL.SkinSet('journal'); RL.ThemeRetint(); RL.Refresh()""")
ok("journal skin: the guide step has the skin's body lettering", "AlegreyaSans" in str(lua("RouteLiteFrame.text._fpath")), lua("RouteLiteFrame.text._fpath"))
run("RL.Refresh(); RL.Refresh()")
ok("   and keeps it after the guide refreshes", "AlegreyaSans" in str(lua("RouteLiteFrame.text._fpath")), lua("RouteLiteFrame.text._fpath"))
run("RL.SkinSet('forge'); RL.ThemeRetint(); RL.Refresh()")
ok("forge (title font only): the step goes back to the game's font", lua("RouteLiteFrame.text._fpath") is None, lua("RouteLiteFrame.text._fpath"))
run("RL.SkinSet('pixel'); RL.ThemeRetint(); RL.Refresh()")
ok("pixel: its body lettering", "VT323" in str(lua("RouteLiteFrame.text._fpath")), lua("RouteLiteFrame.text._fpath"))
run("RL.SkinFontToggle(); RL.Refresh()")
ok("Skin font off: the game's font", lua("RouteLiteFrame.text._fpath") is None)
run("RL.SkinFontToggle(); RL.SkinSet('gold'); RL.ThemeRetint(); RL.Refresh()")
ok("a colour skin: the game's font", lua("RouteLiteFrame.text._fpath") is None)
import sys
sys.exit(summary())
