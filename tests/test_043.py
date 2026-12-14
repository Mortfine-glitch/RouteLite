"""0.43: short AH tooltip (Shift: what yours are worth), quest icons on the world map, mob grinding map (Settings > Guide,
/rlite grind), text and kills on the XP bar (Settings > XP bar), quests that open at the next level, level-up line."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Troll', 'Troll', 8 end
function UnitClass() return 'Hunter', 'HUNTER', 3 end; RL.DataSideReset()
LEVEL = 49; UnitLevel = function(u) if u == 'target' then return TLEVEL end return LEVEL end; MAPNOW = 1425
C_Map.GetBestMapForUnit = function() return MAPNOW end""")

print("=== 1. MOB LEVELS (Data/Mobs.lua) ===")
n = lua("(function() local n = 0 for _ in pairs(RL.DATA.MOBLVL) do n = n + 1 end return n end)()")
ok("more than 3000 mobs have a level", n > 3000, n)
ok("Kobold Vermin is level 1-2", lua("RL.DATA.MOBLVL[6][1]") == 1 and lua("RL.DATA.MOBLVL[6][2]") == 2)
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()
ok("Mobs.lua loads after Kills.lua, before Lib.lua", toc.index("Data\\Kills.lua") < toc.index("Data\\Mobs.lua") < toc.index("Data\\Lib.lua"))
ok("Mobs.lua is plain ASCII", all(b < 128 for b in open(os.path.join(ADDON, "Data", "Mobs.lua"), "rb").read()))
ok("the credits name its source", "Mobs.lua" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())

print()
print("=== 2. MOB GRINDING MAP ===")
ok("off by default", lua("RL.GrindOn()") is False)
run("G = RL.GrindCells(1425, 49)")
ok("the Hinterlands has grind cells at 49", lua("#G.list") > 5, lua("#G.list"))
ok("   every cell's mob fits 47-52, no elite", lua("(function() for _, c in ipairs(G.list) do if c.hi < 47 or c.lo > 52 or c.elite then return false end end return true end)()"))
ok("   the best cell is first, tier 3 (orange)", lua("G.list[1].xp == G.max and G.list[1].tier == 3"))
run("S = RL.GrindSpots(1425, 49, 5)")
ok("5 spots, none next to another", lua("#S") == 5 and lua("(function() for i = 1, #S do for j = i + 1, #S do if math.abs(S[i].cx - S[j].cx) <= 1 and math.abs(S[i].cy - S[j].cy) <= 1 then return false end end end return true end)()"))
t = lua("RL.GrindSpotText(S[1])")
ok("a spot names its mob and levels", t and any(ch.isdigit() for ch in t), t)
run("RouteLiteDB.grindElites = true; RL.GrindReset(); G2 = RL.GrindCells(1425, 49); RouteLiteDB.grindElites = nil; RL.GrindReset()")
ok("elites on: at least as much XP", lua("G2.max >= G.max"))
run("RouteLiteDB.grindRange = 3; RL.GrindReset(); G3 = RL.GrindCells(1425, 49); RouteLiteDB.grindRange = nil; RL.GrindReset()")
ok("mob levels 0 to +4: no mob under 49", lua("(function() for _, c in ipairs(G3.list) do if c.hi < 49 then return false end end return true end)()"))
ok("level 10 in the Hinterlands: nothing", lua("#RL.GrindCells(1425, 10).list") == 0)
run("W = RL.GrindCommand()")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 12) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i))]
ok("/rlite grind opens a list with the Hinterlands first", "The Hinterlands" in rows[:3], rows)
run("GOTO = nil; local g = RL.GoToPoint; RL.GoToPoint = function(m, x, y, l) GOTO = { m, x, y, l } end; for i = 1, 12 do local r = W.rows[i]; if r and r.onClick then r.onClick(); break end end; RL.GoToPoint = g")
ok("   clicking a spot sets the arrow there", lua("GOTO ~= nil and GOTO[1] == 1425 and GOTO[4]:find('^Grind: ') ~= nil"))
# world map
run("""CANVAS = CreateFrame('Frame'); CANVAS._w = 1000; CANVAS._h = 667
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetCanvas = function() return CANVAS end
WMAP = 1425; WorldMapFrame.GetMapID = function() return WMAP end; WorldMapFrame:Show()
RL.GrindMapRefresh(true)""")
ok("off: no squares on the map", lua("(function() for _, s in ipairs(RL.GrindSquares()) do if s:IsShown() then return false end end return true end)()"))
run("RL.GrindToggle()")
ok("on: one square per cell", lua("(function() local n = 0 for _, s in ipairs(RL.GrindSquares()) do if s:IsShown() then n = n + 1 end end return n end)()") == lua("#RL.GrindCells(1425, 49).list"))
ok("   a square is 1/20 of the map", lua("RL.GrindSquares()[1]._w") == 49)
run("TT = {}; GameTooltip = GameTooltip or CreateFrame('Frame', 'GameTooltip'); GameTooltip.SetOwner = function() TT = {} end; GameTooltip.SetText = function(_, t) TT[#TT + 1] = t end; GameTooltip.AddLine = function(_, t) TT[#TT + 1] = t end; GameTooltip.Show = function() end")
run("SQ = RL.GrindSquares()[1]; SQ._s.OnEnter(SQ)")
ok("   hovering a square names the mob and the XP", lua("TT[1]") == "Grind spot" and "XP per kill" in lua("TT[3]"))
run("RouteLiteDB.grindAlpha = 3; RL.GrindMapRefresh(true)")
ok("   opacity follows the setting", lua("RL.GrindSquares()[1].tex._col[4]") > 0.7)
run("WorldMapFrame:Hide(); RL.GrindMapRefresh()")
ok("map closed: the layer hides", not lua("RouteLiteGrindLayer:IsShown()"))
run("WorldMapFrame:Show()")

print()
print("=== 3. QUEST ICONS ON THE WORLD MAP ===")
run("""RL.GrindToggle(); RL.AvailIndexReady = function() return true end
RL.AvailGather = function(_, _, map) if map == 1425 then return { { e = { id = 9001, x = 30, y = 40, lvl = 48, qlvl = 48 } }, { e = { id = 9002, x = 60, y = 60, lvl = 55 }, hard = true } } end return {} end
LOG = { { isHeader = true, title = 'The Hinterlands' }, { title = 'Done One', questID = 9100, level = 47 }, { title = 'Kill Some', questID = 9101, level = 48 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end; C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return id == 9100 end
RL.QuestTurnIn = function(id, map) if id == 9100 and map == 1425 then return { pts = { { 14, 48 } }, npc = 'Gryphon Master' } end end
RouteLiteDB.mapPinsEach = false  -- 0.55.2: this test is about the one-pin-per-area look
RL.QuestSpots = function(id, map) if id == 9101 and map == 1425 then return { slay = { pts = { { 50, 50 }, { 52, 51 }, { 54, 50 }, { 55, 55 }, { 57, 52 } }, label = 'Vilebranch Scalper' } } end return {} end
P = RL.QuestMapPins(1425)""")
kinds = lua("(function() local t = {} for _, p in ipairs(P) do t[p.kind] = (t[p.kind] or 0) + 1 end return (t.avail or 0) .. ',' .. (t.turnin or 0) .. ',' .. (t.obj or 0) end)()")
ok("1 quest to pick up (too hard left out), 1 turn-in, 1 objective marker (0.51: the 5 close spawns are one area)", kinds == "1,1,1", kinds)
ok("on by default", lua("RL.QuestMapOn()") is True)
run("RL.HelperSet('rareMap', false); RL.QuestMapRefresh(true)")   # 0.49: without the rare skulls
shown = lua("(function() local n = 0 for _, p in ipairs(RL.QuestMapPinFrames()) do if p:IsShown() then n = n + 1 end end return n end)()")
ok("the map shows 3 icons", shown == 3, shown)
run("PA = nil; for _, p in ipairs(RL.QuestMapPinFrames()) do if p:IsShown() and p.data.kind == 'avail' then PA = p end end")
ok("   the ! uses the game's quest icon, at 30% / 40%", "AvailableQuestIcon" in lua("PA.tex._tex") and lua("PA._pt[4]") == 300 and lua("PA._pt[5]") == -266.8, (lua("PA.tex._tex"), lua("PA._pt[4]"), lua("PA._pt[5]")))
run("PA._s.OnEnter(PA)")
ok("   hover: level and name", lua("TT[1]").startswith("[48]") and lua("TT[2]").strip() == "Quest to pick up", lua("TT[1]"))
run("IsAddOnLoaded = function(n) return n == 'Questie' end; RL.QuestMapRefresh(true)")
ok("Questie running: no icons from RouteLite", not lua("RouteLiteQuestMapLayer:IsShown()"))
run("IsAddOnLoaded = function() return false end; RL.QuestMapToggle()")
ok("turned off in Settings: no icons", lua("RL.QuestMapOn()") is False and not lua("RouteLiteQuestMapLayer:IsShown()"))
run("RL.QuestMapToggle()")

print()
print("=== 4. AH TOOLTIP ===")
run("""NOW = 86400 * 20000; function time() return NOW end
RL.MarketRecord(4338, 'Mageweave Cloth', 1, 346, 50, NOW)
GetItemInfo = function(id) if id == 4338 then return 'Mageweave Cloth', nil, 1, 35, 0, 'Trade Goods', 'Cloth', 20 end end
GetItemCount = function() return 21 end
SHIFT = false; IsShiftKeyDown = function() return SHIFT end
C_Container = C_Container or {}; C_Container.GetContainerItemInfo = function(b, s) if b == 0 and s == 3 then return { stackCount = 12 } end end
SLOT = { GetBagID = function() return 0 end, GetID = function() return 3 end }
L = {}; R = {}
AT = { AddLine = function(self, s) L[#L + 1] = s; R[#R + 1] = '' end, GetOwner = function() return SLOT end,
       AddDoubleLine = function(self, a, b) L[#L + 1] = a; R[#R + 1] = b end, Show = function() end }
function TIP() L = {}; R = {}; RL.MarketTip(AT, 4338) end
TIP()""")
ok("one line: the latest scan price", lua("#L") == 1 and "today" in clean(lua("L[1]")) and lua("R[1]") == lua("RL.MarketCoins(346)"))
run("SHIFT = true; TIP()")
labels = [clean(lua("L[%d]" % i)) for i in range(1, lua("#L") + 1)]
ok("Shift: this stack, all you own, full stack", labels[1:] == ["AH x12 (this stack)", "AH x21 (all you own)", "AH x20 (full stack)"], labels)
ok("   at the latest price", lua("R[2]") == lua("RL.MarketCoins(12 * 346)") and lua("R[3]") == lua("RL.MarketCoins(21 * 346)") and lua("R[4]") == lua("RL.MarketCoins(20 * 346)"))
run("SLOT = { GetID = function() return 3 end }; GetItemCount = function() return 1 end; GetItemInfo = function() return nil end; TIP()")
ok("a single item that does not stack: nothing more", lua("#L") == 1)
run("SHIFT = false")

print()
print("=== 5. XP BAR ===")
run("""UnitXP = function() return 61240 end; UnitXPMax = function() return 142500 end; GetXPExhaustion = function() return 0 end
LOG = {}; RL.LogZonesReset()""")
each = lua("RL.MobXP(49, 49)")
ok("a level 49 mob gives 290 XP at 49", each == 290, each)
k = lua("RL.KillsToLevel('level').n")
ok("kills to level: 81260 / 290 = 281", k == 281, k)
ok("rested XP halves the kills while it lasts", lua("RL.KillsForXP(1000, 100, 500)") == 5 and lua("RL.KillsForXP(1000, 100, 200)") == 8 and lua("RL.KillsForXP(1000, 100, 0)") == 10)
run("TLEVEL = 52; UnitExists = function() return true end; UnitCanAttack = function() return true end; UnitClassification = function() return 'normal' end; UnitName = function() return 'Vilebranch Scalper' end")
t = lua("RL.KillsToLevel('target')")
ok("your target (level 52) needs fewer kills", lua("RL.KillsToLevel('target').n") < k and lua("RL.KillsToLevel('target').name") == "Vilebranch Scalper")
txt = clean(lua("RL.XPBarText()"))
ok("bar text: percent, XP left, kills", txt.startswith("42%") and "81.3k to go" in txt and "~281 kills" in txt, txt)
run("RL.XPBarSet('left', false)")
ok("   a part turned off goes", "to go" not in clean(lua("RL.XPBarText()")))
run("RL.XPBarSet('left', true)")
run("""BAR = CreateFrame('StatusBar', 'MainMenuExpBar'); BAR._w = 1024; BAR:Show(); RL.XPOverlayRefresh(); O = RL.XPOverlay()""")
ok("the text is written on the game's bar", "~281 kills" in clean(lua("O.text._text")) and lua("O:IsShown()"), lua("O.text._text"))
run("RL.XPBarSet('show', 'hover')")
ok("'on mouse over': no text until hovered", lua("O.text._text") == "")
run("BAR._hooks.OnEnter[1](BAR)")
ok("   hover: the text and the tooltip come", "kills" in clean(lua("O.text._text")) and any("To level 50: about 281 kills" in str(x) for x in lua("TT").values()), list(lua("TT").values()))
run("RL.XPBarSet('show', 'always'); RL.XPBarSet('text', false)")
ok("text off: nothing written", lua("O.text._text") == "")
run("RL.XPBarSet('text', true)")

print()
print("=== 6. QUESTS THAT OPEN AT THE NEXT LEVEL ===")
o = lua("RL.QuestsOpeningAt(50)")
ok("at 50, a Horde troll gets new quests", lua("RL.QuestsOpeningAt(50).n") > 0, lua("RL.QuestsOpeningAt(50).n"))
z = lua("RL.OpeningZonesText(RL.QuestsOpeningAt(50), 3)")
ok("   with their zones", z and any(ch.isdigit() for ch in z), z)
ok("the bar text says '50: +N quests'", "50: +" in clean(lua("RL.XPBarText()")))
run("TT = {}; BAR._hooks.OnEnter[1](BAR)")
ok("the tooltip says 'At level 50: N more quests open'", any("At level 50:" in str(x) for x in lua("TT").values()))
run("PRE = RL.PickText(); TIME = (TIME or 0) + 1; RL.NoteLevelUp(50); LEVEL = 50")
up = clean(lua("RL.PickText()"))
ok("after a level-up the guide says what it opened", up.startswith("Level 50:") and "new quest" in up, up)
run("TIME = TIME + 200")
ok("   3 minutes later it is gone", not clean(lua("RL.PickText()")).startswith("Level 50:"))
run("LEVEL = 49")

print()
print("=== 7. SETTINGS ===")
run("ST = RL.SettingsOpen('world map')")   # 0.45: the map settings have their own topic
def labels_now():
    return [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("World map: 'Mob grinding map'", "Mob grinding map" in labels_now(), labels_now())
run("RL.GrindToggle(); RL.SettingsRefresh()")
ok("   on: elites, mob levels and opacity show", all(x in labels_now() for x in ("   Count elites", "   Mob levels", "   Opacity")))
run("RL.GrindToggle(); RL.SettingsOpen('xp bar')")
lab = labels_now()
ok("an 'XP bar' topic with its lines", "Text on the bar" in lab and "   Kills to level" in lab and "   Quests that open at next level" in lab and "Kills counted for" in lab, lab)
run("for _, l in ipairs(ST.lines) do if l.label == 'Kills counted for' then l.click() end end")
ok("   clicking 'Kills counted for' cycles it", lua("RL.XPBarOpt('killsFor')") == "target")
run("RL.SettingsOpen('world map')")
ok("World map: 'Quest icons on the world map'", "Quest icons on the world map" in labels_now())
ok("/rlite grind is a command", "cmd == \"grind\"" in open(os.path.join(ADDON, "Core.lua")).read())
summary()
