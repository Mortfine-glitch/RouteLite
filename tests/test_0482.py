"""0.48.2: Forever extras from DonData: quest item drop rates measured on WoW Forever (Data from ForeverDB.net,
https://foreverdb.net), quests that start from an item or an object, and hints for hard quests."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 31; UnitLevel = function() return LEVEL end; MAPNOW = 1440
RL.OnQuestieReady()
function Find(map, id) for _, it in ipairs(RL.AvailGather('all', true, map)) do if it.e.id == id then return it.e end end end""")
ok("the Forever extras are loaded", lua("RL.DATA.FEXTRA ~= nil and RL.DATA.FEXTRA.drops[752] ~= nil") is True)
src = open(os.path.join(ADDON, "Data", "ForeverExtra.lua")).read()
ok("ForeverDB's credit line is the first line of the file", src.splitlines()[0].startswith("-- Data: ForeverDB.net (https://foreverdb.net)"))
ok("credits name ForeverDB and DonData", "Data from ForeverDB.net (https://foreverdb.net)" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
# drop rates
ok("drop rates come likeliest first (Goretusk Liver 723)", lua("RL.ForeverDrops(723)[1].pct >= RL.ForeverDrops(723)[2].pct") is True)
ok("   the item tooltip lists them", "Drops on Forever: 43%" in lua("RL.ForeverDropLines(723)[1]"), lua("RL.ForeverDropLines(723)[1]"))
kl = lua("RL.QuestKillLines(18, 5)[1]")
ok("the quest tooltip uses the Forever rate (Brotherhood of Thieves: 69% on Forever, not 80%)", "69% drop on Forever" in kl and "about 18 kills" in kl, kl)
ok("   a quest ForeverDB has no rate for keeps the Classic one", "on Forever" not in (lua("(RL.QuestKillLines(86, 5) or {})[1]") or "x"), lua("(RL.QuestKillLines(86, 5) or {})[1]"))
lines = lua("""(function() local o = {} for _, l in ipairs(RL.QuestTipLines({ { quest = 18, title = 'Brotherhood of Thieves',
  text = 'Red Burlap Bandana: 3/12', item = 752 } }, 38)) do o[#o+1] = l.text end return table.concat(o, '|') end)()""")
ok("the mob tooltip says its drop chance on Forever", "69% drop chance on Forever" in lines, lines)
ok("the route goes to the best droppers first (within half the best rate)",
   lua("(function() local g = RL.ForeverGoodDroppers(723); return #g == 3 and g[1] == 547 end)()") is True)
# item and object starts
ok("Sharptalon's Claw (2) is listed in Ashenvale, at Sharptalon, marked as an item quest",
   lua("(function() local e = Find(1440, 2); return e and e.start == 'i' and e.npc == 'Sharptalon' end)()") is True)
ok("   its tooltip says where the item comes from", lua("RL.ForeverStartText(2)") == "Starts from the item Sharptalon's Claw: dropped by Sharptalon (31).")
ok("a world drop has no place and says so", "world drop (mobs level 11-20)" in lua("RL.ForeverStartText(136)"))
ok("an object start says so", lua("RL.ForeverStartText(45)") == "Starts at the object A half-eaten body.")
# hints
ok("hints are there (Pocket Litter, 79192)", "Pocket Litter" in (lua("RL.QuestHint(79192)") or ""))
run("TIP = {}; T = { AddLine = function(self, t) TIP[#TIP+1] = t end }; RL.ForeverTipAdd(T, 79192); RL.ForeverTipAdd(T, 2)")
TIPS = lua("table.concat(TIP, '|')")
ok("   the quest tooltip shows the hint and the item start", "Hint: Go into Stonetalon" in TIPS and "Starts from the item Sharptalon's Claw" in TIPS, TIPS)
mt = lua("""(function() local o = {} for _, l in ipairs(RL.QuestMapTipLines({ { kind = 'avail', id = 2, title = "Sharptalon's Claw", level = 31 } })) do o[#o+1] = l.text end return table.concat(o, '|') end)()""")
ok("the quest map pin says the quest starts from an item", "Starts from the item Sharptalon's Claw" in mt, mt)
ok("the files are ASCII", all(ord(c) < 128 for f in ("Data/ForeverExtra.lua", "ForeverInfo.lua") for c in open(os.path.join(ADDON, f)).read()))
run("""GT = { _n = 0, GetName = function() return 'RLTestTip' end, NumLines = function(self) return self._n end,
  AddLine = function(self, t) self._n = self._n + 1; _G['RLTestTipTextLeft' .. self._n] = { GetText = function() return t end } end, Show = function() end }
GT:AddLine('Tar Lurker'); GT:AddLine('|cffffd100Super Sticky|r'); GT:AddLine(' - 0/12 Super Sticky Tar')
local before = GT._n
function RL.QuestNeedsNpc() return { { quest = 4504, title = 'Super Sticky', text = '0/12 Super Sticky Tar' } } end
RL.HelperOn = function() return true end; function UnitGUID() return 'Creature-0-1-2-3-6518-0' end
RL.QuestTipUnit(GT, 'mouseover'); ADDED = GT._n - before
GT._n = 1; RL.QuestTipUnit(GT, 'mouseover'); ADDED2 = GT._n - 1""")
ok("a quest the game already shows in the mob tooltip is not added twice (Super Sticky)", lua("ADDED") == 0, lua("ADDED"))
ok("   it is added when the game does not show it", lua("ADDED2") == 2, lua("ADDED2"))
import sys
sys.exit(summary())
