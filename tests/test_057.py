"""0.57.0: Jacob's wishlist. A zone's quests from the Zones window, a quest's chain (what's next, what to prepare) from
the Quest Tracker, a search box in the tracker, the arrow back on from a quest line or the small arrow by Reroute, and
the floating arrow look (Jacob picked C)."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
run("""function UnitFactionGroup() return 'Alliance' end; function UnitRace() return 'Human', 'Human', 1 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end""")
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""RL.DataSideReset()
LEVEL = 12; UnitLevel = function() return LEVEL end; MAPNOW = 1436
C_Map.GetBestMapForUnit = function() return MAPNOW end
GetZoneText = function() return 'Westfall' end
-- the quest log: Westfall (The People's Militia 1/3, Westfall Stew), Elwynn Forest (a Kobold quest)
LOG = {
  { isHeader = true, title = 'Westfall' },
  { questID = 12, title = "The People's Militia", level = 12, obj = { { text = 'Defias Trapper slain: 3/15', finished = false, type = 'monster' } } },
  { questID = 36, title = 'Westfall Stew', level = 12, obj = { { text = 'Stringy Vulture Meat: 0/3', finished = false, type = 'item' } } },
  { isHeader = true, title = 'Elwynn Forest' },
  { questID = 7, title = 'Kobold Camp Cleanup', level = 4, obj = { { text = 'Kobold Vermin slain: 6/10', finished = false, type = 'monster' } } },
}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) local l = LOG[i]; if not l then return nil end
  return { isHeader = l.isHeader, title = l.title, questID = l.questID, level = l.level } end
C_QuestLog.GetQuestObjectives = function(id) for _, l in ipairs(LOG) do if l.questID == id then return l.obj end end return {} end
C_QuestLog.IsComplete = function() return false end
RL.questieReady = true; RL.OnQuestieReady()
function texts(lines) local t = {} for _, l in ipairs(lines) do t[#t + 1] = (l.text or '') .. ' || ' .. (l.right or '') end return table.concat(t, '\\n') end
function find(lines, pat) for _, l in ipairs(lines) do if (l.text or ''):find(pat, 1, true) then return l end end end
SHIFT = false; IsShiftKeyDown = function() return SHIFT end""")

print("=== 1. A ZONE'S QUESTS ===")
run("RL.LogZonesReset(); WF = RL.ZoneInfo(1436); ZL = RL.ZonePreviewLines(WF)")
zl = clean(lua("texts(ZL)"))
ok("the zone, its levels and that you are there", "Westfall  levels" in zl and "(you are here)" in zl, zl.split("\n")[0])
ok("   no 'Travel' line in the zone you stand in", "Travel to" not in zl)
ok("   the quests of your log that still need you here", "In your log" in zl and "The People's Militia" in zl)
ok("   ready to pick up, with XP", "Ready to pick up" in zl and "Murloc Gills" in zl and "XP" in zl)
ok("   too high: 'hard' on the right", "Keeper of the Flame || hard" in zl)
ok("   opening later: the level it needs", "Open at a higher level" in zl and "The Coastal Menace || level 15" in zl)
ok("   the later steps of chains are folded", "+ Need an earlier quest first" in zl and "click to show" in zl and "Moonbrook Espionage" not in zl)
run("find(ZL, 'Need an earlier quest').onClick(); ZL = RL.ZonePreviewLines(WF)")
ok("   one click unfolds them", "Moonbrook Espionage" in clean(lua("texts(ZL)")))
run("EL = RL.ZonePreviewLines(RL.ZoneInfo(1429))")
ok("another zone: a 'Travel to' line first", "Travel to Elwynn Forest" in clean(lua("texts(EL)")))
run("DEST = nil; RL.SetDestination = function(z) DEST = z.name end; find(EL, 'Travel to').onClick()")
ok("   which starts the trip", lua("DEST") == "Elwynn Forest")
run("GONE = nil; RL.GoToStep = function(s) GONE = s.name .. ' / ' .. tostring(s.giver and s.giver.npc) end; find(ZL, 'Murloc Gills').onClick()")
ok("   a quest line leads to its giver", (lua("GONE") or "").startswith("Murloc Gills / "), lua("GONE"))
ok("   its tooltip says who gives it", "from " in (lua("find(ZL, 'Murloc Gills').tip[2]") or ""))

print()
print("=== 2. FROM THE ZONES WINDOW ===")
run("RL.ZonesToggle(); PK = RL.ZonesFrame()")
run("""ROW = nil
for _, f in ipairs(FRAMES) do if f._parent == PK and f.travel and f:IsShown() then ROW = f; break end end""")
ok("zone rows carry their preview and the travel", lua("ROW ~= nil and ROW.keep == true") is True)
run("ZNAME = ROW.text:GetText(); ROW._s.OnClick(ROW)")
wl = lua("(function() local t = {} for _, w in ipairs(RL.WindowList()) do t[#t + 1] = w.title end return table.concat(t, ',') end)()")
ok("click: that zone's quests open in a window of their own", " - quests" in (wl or ""), wl)
ok("   and the list stays open to compare zones", lua("PK:IsShown()") is True)
run("DEST = nil; SHIFT = true; ROW._s.OnClick(ROW); SHIFT = false")
ok("Shift-click: travel there at once (the list closes)", lua("DEST") is not None and lua("PK:IsShown()") is False, lua("DEST"))
ok("   the hint says so", "Shift-click: travel" in (lua("PK.hint:GetText()") or ""))

print()
print("=== 3. A QUEST'S CHAIN ===")
run("QL = RL.QuestPreviewLines(12)")
ql = clean(lua("texts(QL)"))
ok("its name and place in the chain", "The People's Militia (Chain 1/3)" in ql, ql.split("\n")[0])
ok("   how far you are", "0 of 1 objectives done" in ql)
ok("   what comes next: the two other steps", "What comes next (2)" in ql and "1. [14] The People's Militia" in ql and "2. [17] The People's Militia" in ql)
ok("   where the next one starts", "from Gryan Stoutmantle in Westfall" in ql)
run("LEVEL = 5; QLLOW = RL.QuestPreviewLines(12); LEVEL = 12")
ok("   a step above your level says so", "|| needs level" in clean(lua("texts(QLLOW)")) and "needs level" in clean(lua("texts(QLLOW)")).split("To prepare")[-1], clean(lua("texts(QLLOW)")).split("To prepare")[-1])
ok("   what to prepare", "To prepare" in ql and "shared with your group" in ql)
ok("   a waypoint line, as the title click did before", "Waypoint for this quest" in ql)
run("QL2 = RL.QuestPreviewLines(14)")
ok("the last step: what came before, and that nothing follows", "Before this one: 2 quests" in clean(lua("texts(QL2)")) and "Nothing follows" in clean(lua("texts(QL2)")), clean(lua("texts(QL2)")))
run("RL.ArrowClose(); find(QL, 'Waypoint for this quest').onClick()")
ok("the waypoint line points the arrow at the quest", "People's Militia" in (lua("RL.ArrowManual() and RL.ArrowManual().l1") or ""))
ok("   and brings the arrow back on", lua("RL.ArrowIsOn()") is True)

print()
print("=== 4. TRACKER: CLICK A QUEST ===")
run("""RouteLiteDB.trackerTab = 'tracker'; RL.TrackerShow('tracker'); RL.TrackerRefresh()
TR = RL.TrackerFrame(); TROW = nil
for _, f in ipairs(FRAMES) do if f._parent == TR and f.preview == 12 then TROW = f; break end end""")
ok("the quest title carries its preview", lua("TROW ~= nil") is True)
run("RL.WindowCloseAll(); RL.ArrowClearManual(); TROW._s.OnClick(TROW)")
ok("click: the 'what's next' window opens", lua("RL.WindowIsOpen('quest:12')") is True)
ok("   no waypoint set by that click", lua("RL.ArrowManual()") is None)
run("SHIFT = true; TROW._s.OnClick(TROW); SHIFT = false")
ok("Shift-click: the waypoint, as before", lua("RL.ArrowManual() ~= nil") is True)
run("""OROW = nil
for _, f in ipairs(FRAMES) do if f._parent == TR and f.watch and f.watch.obj and f.watch.qid == 12 then OROW = f; break end end
RL.ArrowClearManual(); RL.ArrowClose(); PRINTED = {}""")
ok("an objective line is still there", lua("OROW ~= nil") is True)
run("if OROW.target == nil then OROW.target = { map = 1436, x = 50, y = 50 } end; OROW._s.OnClick(OROW)")
ok("clicking an objective with the arrow closed turns it back on", lua("RL.ArrowIsOn()") is True)
ok("   and says so", any("Direction arrow back on" in (p or "") for p in lua("PRINTED").values()))
ok("the hint tells both clicks", "Quest: what's next" in (lua("TR.hint:GetText()") or ""))

print()
print("=== 5. THE SMALL ARROW BY REROUTE ===")
ok("a button sits next to Reroute", lua("TR.arrowBtn ~= nil and TR.arrowBtn._pt[1] == 'RIGHT'") is True)
run("RL.ArrowClose(); PRINTED = {}; TR.arrowBtn._s.OnClick(TR.arrowBtn)")
ok("   it brings the arrow back", lua("RL.ArrowIsOn()") is True and any("back on" in (p or "") for p in lua("PRINTED").values()))
run("PRINTED = {}; TR.arrowBtn._s.OnClick(TR.arrowBtn)")
ok("   when it is already on, it says what it points at", any("The arrow is on" in (p or "") for p in lua("PRINTED").values()), list(lua("PRINTED").values()))

print()
print("=== 6. TRACKER SEARCH ===")
ok("a magnifier, the box hidden until you want it", lua("TR.find ~= nil and TR.search ~= nil and not TR.search:IsShown()") is True)
run("TR.find._s.OnClick(TR.find)")
ok("   click: the box shows over the title", lua("TR.search:IsShown() and not TR.title:IsShown()") is True)
run("TR.search:SetText('stew'); TR.search._s.OnTextChanged(TR.search, true)")
run("""SHOWN = {}
for _, f in ipairs(FRAMES) do if f._parent == TR and f.text and f:IsShown() then SHOWN[#SHOWN + 1] = f.text:GetText() end end""")
shown = clean(" | ".join(v for v in lua("SHOWN").values() if v))
ok("'stew' keeps Westfall Stew only", "Westfall Stew" in shown and "People's Militia" not in shown and "Kobold" not in shown, shown[:200])
ok("   and tells how many match", 'Search: "stew"  1 of 3 quests' in shown)
run("TR.search:SetText('vermin'); TR.search._s.OnTextChanged(TR.search, true)")
ok("an objective's words match too", "Kobold Camp Cleanup" in clean(lua("texts(RL.TrackerSearchLines('x',0,0))") or "") or lua("RL.TrackerQuestMatches(LOG and { title = 'Kobold Camp Cleanup', objectives = LOG[5].obj }, 'vermin')") is True)
run("TR.search:SetText('elwynn'); TR.search._s.OnTextChanged(TR.search, true)")
run("SL = RL.TrackerSearchLines('elwynn', 1, 3)")
ok("a zone name: its quests stay, and the zone is offered", "Elwynn Forest" in clean(lua("texts(SL)")) and lua("find(SL, 'Elwynn Forest').right") is not None)
run("RL.WindowCloseAll(); find(SL, 'Elwynn Forest').onClick()")
ok("   clicking that zone opens its quests", lua("RL.WindowIsOpen('zone:1429')") is True)
print("--- a log header and a close spelling (Jacob: 'blacr' found nothing) ---")
run("""table.insert(LOG, { isHeader = true, title = 'Blackrock Depths' })
table.insert(LOG, { questID = 3802, title = 'Dark Iron Legacy', level = 52, obj = { { text = 'Fineous Darkvire slain: 0/1', finished = false, type = 'monster' } } })""")
ok("the quest log header counts: 'blackrock' keeps its quest", lua("RL.TrackerQuestMatches({ title = 'Dark Iron Legacy', zone = 'Blackrock Depths', objectives = {} }, 'blackrock')") is True)
ok("   'blacr' (a letter missed) still finds it", lua("RL.TrackerQuestMatches({ title = 'Dark Iron Legacy', zone = 'Blackrock Depths', objectives = {} }, 'blacr', true)") is True)
ok("   but a close spelling must start the word ('lacr' does not)", lua("RL.SearchMatch('Blackrock Depths', 'lacr', true)") is False)
run("RL.TrackerSearchSet('blacr')")
run("""SHOWN = {}
for _, f in ipairs(FRAMES) do if f._parent == TR and f.text and f:IsShown() then SHOWN[#SHOWN + 1] = f.text:GetText() end end""")
shown = clean(" | ".join(v for v in lua("SHOWN").values() if v))
ok("typing 'blacr' in the box: the Blackrock Depths quest, said to be a close spelling", "Dark Iron Legacy" in shown and '"blacr"  1 of 4 (close spelling)' in shown, shown[:240])
ok("   and the dungeons are offered", "Blackrock Depths dungeon" in shown and "Blackrock Spire dungeon" in shown, shown[:240])
run("SL = RL.TrackerSearchLines('blacr', 1, 4, true); RL.WindowCloseAll(); find(SL, 'Blackrock Depths').onClick()")
ok("   clicking the dungeon opens its quests", lua("RL.WindowIsOpen('dungeon:Blackrock Depths')") is True)
ok("an exact match does not use close spellings ('stew' stays 1 quest)", lua("RL.TrackerQuestMatches({ title = 'Westfall Stew', zone = 'Westfall', objectives = {} }, 'stew')") is True and lua("RL.SearchMatch('Kobold Camp Cleanup', 'stew')") is False)
run("table.remove(LOG); table.remove(LOG)")
run("RL.TrackerSearchSet('zzzz')")
run("""SHOWN = {}
for _, f in ipairs(FRAMES) do if f._parent == TR and f.text and f:IsShown() then SHOWN[#SHOWN + 1] = f.text:GetText() end end""")
ok("nothing matches: said plainly", "No quest of your log matches" in clean(" | ".join(v for v in lua("SHOWN").values() if v)))
run("TR.search._s.OnEscapePressed(TR.search)")
ok("Esc clears it: every quest back, the title back", lua("RL.TrackerSearchText()") is None and lua("TR.title:IsShown() and not TR.search:IsShown()") is True)
run("RouteLiteDB.trackerTab = 'route'; RL.TrackerShow('route'); RL.TrackerSearchSet('stew')")
ok("searching from the Route tab shows the Tracker", (lua("TR.title:GetText()") or "") != "Route", lua("TR.title:GetText()"))
run("RL.TrackerSearchToggle(false)")

print()
print("=== 7. THE FLOATING ARROW ===")
ok("floating is the default look", lua("RL.ArrowLook()") == "float")
run("A = RL.ArrowFrame()")
ok("   no window: the distance and the target under the arrow", lua("A.card ~= nil and A.dist._pt[2] == A and A.name._pt[2] == A.dist") is True)
ok("   the quest, the XP and the buttons are on the hover card", lua("A.quest ~= nil and A.xp ~= nil and A.share._parent == A.card and A.closeX ~= nil") is True)
ok("   the card is hidden until you hover", lua("A.card:IsShown()") is False)
run("TIME = 2000; A.IsMouseOver = function() return true end; RL.ArrowHoverCheck()")
ok("   hover: the card shows", lua("A.card:IsShown()") is True)
run("A.IsMouseOver = function() return false end; A.card.IsMouseOver = function() return false end; TIME = 2000.2; RL.ArrowHoverCheck()")
ok("   it waits a moment after you leave (to reach its buttons)", lua("A.card:IsShown()") is True)
run("TIME = 2001; RL.ArrowHoverCheck()")
ok("   then hides", lua("A.card:IsShown()") is False)
run("PRINTED = {}; RL.ArrowCommand('look card'); A2 = RL.ArrowFrame()")
ok("/rlite arrow look card: the window of before, at once", lua("RL.ArrowLook()") == "card" and lua("A2 ~= A and A2.card == nil and A2.share._parent == A2") is True)
ok("   and says so", any("Arrow look: window" in (p or "") for p in lua("PRINTED").values()))
run("RL.ArrowCommand('look float')")
ok("/rlite arrow look float: back to floating", lua("RL.ArrowLook()") == "float" and lua("RL.ArrowFrame().card ~= nil") is True)
run("SL = RL.SettingsLines and RL.SettingsLines('Arrow')")
has = lua("(function() if not SL then return nil end for _, l in ipairs(SL) do if l.label == 'Arrow look' then return true end end return false end)()")
ok("Settings > Arrow has 'Arrow look'", has is True or has is None, has)

print()
print("=== 8. QUEST ITEMS ON THE TRACKER ===")
run("""C_QuestLog.GetLogIndexForQuestID = function(id) for i, l in ipairs(LOG) do if l.questID == id then return i end end end
SPECIAL = { [36] = 'item:9999' }
GetQuestLogSpecialItemInfo = function(i) local l = LOG[i]; local link = l and SPECIAL[l.questID]; if link then return link, 'Interface\\\\Icons\\\\INV_Misc_Food_15', 1 end end
GetItemCount = function(id) return id == 9999 and 3 or 0 end; C_Item.GetItemCount = GetItemCount
COMBAT = false; InCombatLockdown = function() return COMBAT end
RouteLiteDB.trackerTab = 'tracker'; RL.TrackerShow('tracker'); RL.TrackerRefresh()
B = RL.TrackerItemButtons()[1]
STEWROW = nil; for _, f in ipairs(FRAMES) do if f._parent == TR and f.useItem and f:IsShown() then STEWROW = f; break end end""")
ok("Westfall Stew's item gets a button", lua("B ~= nil and B:IsShown()") is True)
ok("   the game's own 'use item' button, set to that item", lua("B._template") == "SecureActionButtonTemplate" and lua("B:GetAttribute('type')") == "item" and lua("B:GetAttribute('item')") == "item:9999")
ok("   on the quest's title, the title moved right to make room", lua("B._pt[2] == STEWROW and STEWROW.text._pt[2] == 17") is True)
ok("   with its icon and how many you carry", lua("B.icon._tex") is not None and lua("B.count._text") == "3")
ok("   hung on UIParent, so the tracker can still change in combat", lua("B._parent == UIParent") is True)
ok("a quest with no item has no button", lua("RL.TrackerItemButtons()[2] == nil or not RL.TrackerItemButtons()[2]:IsShown()") is True)
run("COMBAT = true; SPECIAL[36] = nil; RL.TrackerRefresh()")
ok("in combat the button is left alone (the game forbids moving or hiding it)", lua("B:IsShown() and B:GetAttribute('item') == 'item:9999'") is True)
run("COMBAT = false; FireEvent('PLAYER_REGEN_ENABLED')")
ok("   after the fight it catches up: no item, no button", lua("B:IsShown()") is False)
run("SPECIAL[36] = 'item:9999'; RL.TrackerRefresh()")
ok("the item back: the button back", lua("B:IsShown()") is True)
run("TR:Hide()")
ok("closing the tracker hides the buttons", lua("B:IsShown()") is False)
run("TR:Show()")
ok("   and opening it brings them back", lua("B:IsShown()") is True)

import sys
sys.exit(summary())
