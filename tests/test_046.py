"""0.46.0: everything from the skin mockups. Arrow pictures per skin, the guide's heading styles (big number, numerals,
segments, moons, timeline, work order, sketch), tracker markers / stamps / progress, "Quests here" rows, window names
per skin and the optional skinned XP bar."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
FULL = ["forge", "arcane", "journal", "ghost", "pixel", "banner", "scourge", "kaldorei", "goblin"]
MEDIA = os.path.join(ADDON, "Media")

print("=== 1. ARROW PICTURES ===")
ok("an arrow picture for each of the 9 skins", all(os.path.isfile(os.path.join(MEDIA, "Arrow_%s.tga" % k)) for k in FULL))
ok("   128x128 TGA files", all(open(os.path.join(MEDIA, "Arrow_%s.tga" % k), "rb").read(18)[12:16] == b"\x80\x00\x80\x00" for k in FULL))
ok("ring, moon and marker pictures", all(os.path.isfile(os.path.join(MEDIA, n + ".tga")) for n in
   ["Ring_0", "Ring_8", "Moon_full", "Moon_half", "Moon_empty", "Marker_diamond", "Marker_star", "Marker_leaf", "Marker_skull"]))
run("RouteLiteDB.arrowStyle = nil; RL.ThemeSet('goblin')")
ok("goblin: the arrow uses the goblin picture", "Arrow_goblin" in (lua("RL.SkinArrowTexture()") or ""))
run("RL.ThemeSet('kaldorei')")
ok("kaldorei: the crescent", "Arrow_kaldorei" in (lua("RL.SkinArrowTexture()") or ""))
run("RL.ArrowStyleToggle()")
ok("Arrow style 'classic': no skin picture", lua("RL.SkinArrowTexture()") is None and lua("RL.ArrowStyleClassic()") is True)
run("RL.ArrowStyleToggle()")
ok("   and back", "Arrow_kaldorei" in (lua("RL.SkinArrowTexture()") or ""))
run("RL.ThemeSet('blue')")
ok("a colour skin keeps the classic arrow", lua("RL.SkinArrowTexture()") is None)

print("=== 2. PARTS AND NAMES ===")
ok("every full skin has its parts", all(lua("(function() RL.ThemeSet('%s'); local p = RL.SkinParts(); return p and p.guide and p.prog and p.here and p.xpbar and true end)()" % k) for k in FULL))
run("RL.ThemeSet('blue')")
ok("   a colour skin has none", lua("RL.SkinParts()") is None)
ok("Roman numerals", [lua("RL.Roman(%d)" % n) for n in (1, 4, 9, 14, 40, 90, 1999)] == ["I", "IV", "IX", "XIV", "XL", "XC", "MCMXCIX"])
run("RL.ThemeSet('goblin')")
ok("goblin: Contracts / On offer / Work order", lua("RL.SkinName('tracker','x')") == "Contracts" and lua("RL.SkinName('here','x')") == "On offer" and lua("RL.SkinName('now','x')") == "Work order")
run("RL.ThemeSet('blue')")
ok("   a colour skin keeps the plain names", lua("RL.SkinName('tracker','Quest Tracker')") == "Quest Tracker")
ok("RL.SkinTitleFont: the skin's lettering", lua("(function() RL.ThemeSet('forge'); return RL.SkinTitleFont() end)()").endswith("Cinzel.ttf"))
run("RL.SkinFontToggle()")
ok("   nil when the skin fonts are off", lua("RL.SkinTitleFont()") is None)
run("RL.SkinFontToggle(); RL.ThemeSet('blue')")

print("=== 3. GUIDE HEADING ===")
run("RouteLiteDB.step = 3; RL.Refresh()")
base_text = lua("RouteLiteFrame.text._pt[3]")
run("RL.ThemeSet('forge'); RL.Refresh()")
ok("forge: a big step number", lua("RouteLiteFrame._rlParts and RouteLiteFrame._rlParts.big:IsShown()") is True and lua("RouteLiteFrame._rlParts.big._text") == "3", lua("RouteLiteFrame._rlParts and RouteLiteFrame._rlParts.big._text"))
ok("   the Now label is hidden, the counter says OF", lua("RouteLiteFrame.nowLabel:IsShown()") is False and "OF 6" in (lua("RouteLiteFrame.nowCount._text") or ""), lua("RouteLiteFrame.nowCount._text"))
forge_text = lua("RouteLiteFrame.text._pt[3]")
ok("   the step text moves down 20 px", base_text is not None and forge_text == base_text - 20, (base_text, forge_text))
run("RL.ThemeSet('banner'); RL.Refresh()")
ok("banner: Roman numerals", lua("RouteLiteFrame.nowLabel._text") == "Step III" and lua("RouteLiteFrame.nowLabel:IsShown()") is True, lua("RouteLiteFrame.nowLabel._text"))
ok("   the big number is gone", lua("RouteLiteFrame._rlParts.big:IsShown()") is False)
run("RL.ThemeSet('pixel'); RL.Refresh()")
ok("pixel: segmented bar, no plain bar", lua("RouteLiteFrame._rlParts.segs[1]:IsShown()") is True and lua("RouteLiteFrame.barFill:IsShown()") is False)
run("RL.ThemeSet('kaldorei'); RL.Refresh()")
ok("kaldorei: moon phases", lua("RouteLiteFrame._rlParts.moons[1]:IsShown()") is True and "Moon_" in lua("RouteLiteFrame._rlParts.moons[1]._tex"))
run("RL.ThemeSet('goblin'); RL.Refresh()")
ok("goblin: WORK ORDER #003/...", lua("RouteLiteFrame.nowLabel._text") == "WORK ORDER" and (lua("RouteLiteFrame.nowCount._text") or "").startswith("#003/"), lua("RouteLiteFrame.nowCount._text"))
ok("   three work order tiles", lua("(function() local n = 0 for _, t in ipairs(RouteLiteFrame._rlParts.tiles) do if t.bg:IsShown() then n = n + 1 end end return n end)()") == 3)
run("RL.ThemeSet('arcane'); RL.Refresh()")
ok("arcane: a timeline of the next steps", lua("(function() local n = 0 for _, l in ipairs(RouteLiteFrame._rlParts.tl) do if l.fs:IsShown() then n = n + 1 end end return n end)()") >= 1)
run("RL.ThemeSet('blue'); RL.Refresh()")
ok("a colour skin: none of the parts show", lua("(function() local g = RouteLiteFrame._rlParts; if g.big:IsShown() or g.segs[1]:IsShown() or g.moons[1]:IsShown() or g.tiles[1].bg:IsShown() then return false end return true end)()") is True)
ok("   the plain heading is back", lua("RouteLiteFrame.nowLabel._text") == "Now" and lua("RouteLiteFrame.nowLabel:IsShown()") is True)
ok("   the step text is where it was", lua("RouteLiteFrame.text._pt[3]") == base_text)

print("=== 4. TRACKER ROWS ===")
ok("ObjectiveCounts: numbers", lua("(function() local a, b = RL.ObjectiveCounts({ numFulfilled = 3, numRequired = 8 }); return a .. '/' .. b end)()") == "3/8")
ok("   read from the text", lua("(function() local a, b = RL.ObjectiveCounts({ text = 'Boar slain: 4/10' }); return a .. '/' .. b end)()") == "4/10")
ok("   a done objective with no count", lua("(function() local a, b = RL.ObjectiveCounts({ finished = true }); return a .. '/' .. b end)()") == "1/1")
run("""
LibQuestieDB = LibQuestieDB or { Quest = { GetAllIds = function() return {} end, name = function() return nil end, Exists = function() return false end }, Npc = { GetAllIds = function() return {} end } }
LOG = { { isHeader = true, title = 'Durotar' }, { questID = 11, title = 'Boars', level = 5 }, { questID = 12, title = 'Done one', level = 5 } }
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return id == 12 end
C_QuestLog.GetQuestObjectives = function(id) if id == 12 then return { { type = 'monster', text = '10/10 Boars', numFulfilled = 10, numRequired = 10, finished = true } } end
  return { { type = 'monster', text = '2/5 Boars', numFulfilled = 2, numRequired = 5, finished = false } } end
RL.TrackerShow('tracker')
""")
def row_with(txt):
    return "(function() for _, f in ipairs(FRAMES) do if f._parent == RouteLiteTracker and f:IsShown() and f.text and (f.text._text or ''):find('%s') then return f end end end)()" % txt
run("RL.ThemeSet('pixel'); RL.TrackerRefresh(); ROW_T = %s; ROW_O = %s; ROW_D = %s" % (row_with("Boars|r"), row_with("2/5"), row_with("Done one")))
ok("pixel: the tracker is called LOG", lua("RouteLiteTracker.title._text") == "LOG")
ok("   a diamond before each quest title", lua("ROW_T and ROW_T._rlParts and ROW_T._rlParts.marker:IsShown()") is True and "Marker_diamond" in lua("ROW_T._rlParts.marker._tex"))
ok("   COMPLETE! on a finished quest", lua("ROW_D.right._text") == "COMPLETE!" and lua("ROW_D._rlParts.stampBg:IsShown()") is True)
ok("   blocks under 2/5: 5 blocks", lua("(function() local n = 0 for _, t in ipairs(ROW_O._rlParts.segs) do if t:IsShown() then n = n + 1 end end return n end)()") == 5)
run("RL.ThemeSet('arcane'); RL.TrackerRefresh(); ROW_O = %s" % row_with("2/5"))
ok("arcane: a progress ring", lua("ROW_O._rlParts.ring:IsShown()") is True and "Ring_3" in lua("ROW_O._rlParts.ring._tex"), lua("ROW_O._rlParts.ring._tex"))
run("RL.ThemeSet('goblin'); RL.TrackerRefresh(); ROW_D = %s" % row_with("Done one"))
ok("goblin: PAID OUT", lua("ROW_D.right._text") == "PAID OUT")
ok("   called Contracts", lua("RouteLiteTracker.title._text") == "Contracts")
run("RL.ThemeSet('forge'); RL.TrackerRefresh(); ROW_O = %s" % row_with("2/5"))
ok("forge: a thin bar 40% full", lua("ROW_O._rlParts.segs[2]:IsShown()") is True and abs(lua("ROW_O._rlParts.segs[2]._w") / lua("ROW_O._rlParts.segs[1]._w") - 0.4) < 0.02)
run("RL.ThemeSet('blue'); RL.TrackerRefresh(); ROW_T = %s; ROW_D = %s" % (row_with("Boars|r"), row_with("Done one")))
ok("a colour skin: no marker, no stamp, plain name", lua("ROW_T._rlParts.marker:IsShown()") is False and lua("ROW_D._rlParts.stampBg:IsShown()") is False and lua("RouteLiteTracker.title._text") == "Quest Tracker")

print("=== 5. QUESTS HERE ===")
run("ROWX = CreateFrame('Button'); ROWX.text = ROWX:CreateFontString()")
for k, want in (("forge", "chips"), ("arcane", "pills"), ("banner", "pennants"), ("journal", "note")):
    run("RL.ThemeSet('%s'); RL.SkinHereRow(ROWX, true)" % k)
    ok("%s: %s behind the quest" % (k, want), lua("RL.SkinParts().here") == want and lua("ROWX._rlChip:IsShown()") is True)
run("RL.SkinHereRow(ROWX, false)")
ok("   nothing on a giver line", lua("ROWX._rlChip:IsShown()") is False)
run("RL.ThemeSet('blue'); RL.SkinHereRow(ROWX, true)")
ok("   nothing on a colour skin", lua("ROWX._rlChip:IsShown()") is False)

print("=== 6. XP BAR ===")
ok("off by default", lua("RL.SkinXPBarOn()") is False and (lua("RL.SkinXPBarFrame()") is None or lua("RL.SkinXPBarFrame():IsShown()") is False))
run("UnitXP = function() return 4000 end; RL.ThemeSet('pixel'); RL.SkinXPBarToggle()")
ok("on: the RouteLite bar shows", lua("RL.SkinXPBarOn()") is True and lua("RouteLiteXPBar:IsShown()") is True)
ok("   pixel: 20 blocks, 8 lit (40%)", lua("(function() local n = 0 for _, t in ipairs(RouteLiteXPBar.blocks) do if t:IsShown() and t._col[4] == 1 then n = n + 1 end end return n end)()") == 8)
ok("   the text says 40%", (lua("RouteLiteXPBar.info._text") or "").startswith("40%"), lua("RouteLiteXPBar.info._text"))
run("RL.ThemeSet('goblin')")
ok("goblin: a tube (frame + fill), redrawn on skin change", lua("RouteLiteXPBar.edge:IsShown()") is True and lua("RouteLiteXPBar.blocks[1]:IsShown()") is False)
run("UnitXP = function() return secretvalue end")
ok("an unreadable XP value does not break it", lua("(function() local ok = pcall(RL.SkinXPBarRefresh); return ok end)()") is True)
run("UnitXP = function() return 0 end; RL.SkinXPBarToggle()")
ok("off again: hidden", lua("RouteLiteXPBar:IsShown()") is False)
ok("the game's XP bar is never touched", "MainMenuExpBar" not in open(os.path.join(ADDON, "SkinParts.lua")).read())
run("RL.SettingsOpen('xp bar')")
ok("Settings > XP bar has the switch", "RouteLite XP bar (skinned)" in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or l.text or '' end return table.concat(t, '|') end)()"))
run("RL.ThemeSet('blue')")
summary()
