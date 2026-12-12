"""0.39: Helpers. Quest XP on the game's XP bar, quest lines on tooltips and stars on nameplates, merchant helper
(sell greys, repair, restock), quest item sell / delete warnings, timed quest countdowns, rare alerts. Each one has its
own on / off line in the Helpers window."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

run("""
LOG = {
  { isHeader = true, title = 'Elwynn Forest' },
  { questID = 7, title = 'Kobold Camp Cleanup', level = 2 },
  { questID = 33, title = 'Wolves Across the Border', level = 2 },
  { questID = 100, title = 'Timed Delivery', level = 5 },
}
COMPLETE = { [7] = true }
OBJ = {
  [7] = { { type = 'monster', text = 'Kobold Vermin slain: 10/10', finished = true } },
  [33] = { { type = 'item', text = 'Tough Wolf Meat: 3/8', finished = false } },
  [100] = {},
}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) return COMPLETE[id] == true end
C_QuestLog.GetQuestObjectives = function(id) return OBJ[id] or {} end
C_QuestLog.GetTimeAllowed = function(id) if id == 100 then return 1800, ELAPSED or 0 end return nil end
GetQuestLogRewardXP = function(id) return ({ [7] = 170, [33] = 250 })[id] or 0 end
UnitXP = function() return 200 end; UnitXPMax = function() return 400 end
RL.Lib = function() return {
  Quest = { objectives = function(id) return ({ [7] = { { { 6 } } }, [33] = { nil, nil, { { 750 } } } })[id] end },
  Item = { npcDrops = function(id) if id == 750 then return { 299, 69 } end end },
} end
""")

print("=== SETTINGS ===")
ok("every helper is on by default", all(lua("RL.HelperOn('%s')" % k) for k in ("xpbar", "tips", "plates", "sell", "repair", "restock", "warn", "timed", "rares")))
run("RL.HelperToggle('sell')")
ok("a click turns one off, and it is kept", lua("RL.HelperOn('sell')") is False and lua("RouteLiteDB.helpers.sell") is False)
run("RL.HelperToggle('sell')")
run("W = RL.HelpersOpen()")
ok("Menu > Helpers opens a window with one line per helper", lua("W ~= nil") and lua("W:IsShown()"))
run("SlashCmdList.ROUTELITE('helpers rares off')")
ok("/rlite helpers rares off", lua("RL.HelperOn('rares')") is False)
run("SlashCmdList.ROUTELITE('helpers rares on')")

print()
print("=== 2. QUEST XP ON THE GAME'S XP BAR ===")
run("R = RL.ReadyQuestXP()")
ok("the quests ready to turn in are counted (1 quest, 170 XP)", lua("R.count") == 1 and lua("R.total") == 170)
run("""BAR = CreateFrame('StatusBar', 'TestXPBar', UIParent); BAR:SetSize(400, 10); BAR:Show()
BAR.IsVisible = function() return true end
StatusTrackingBarInfo = { BarsEnum = { Experience = 1 } }
StatusTrackingBarManager = { barContainers = { { bars = { [1] = BAR } } } }
RL.XPOverlayRefresh(); O = RL.XPOverlay()""")
ok("an overlay is laid on the game's XP bar", lua("O ~= nil and O._parent == BAR") and lua("O:IsShown()"))
ok("   it starts at your XP (50%) and ends at 92.5%", lua("O.fill.from") == 0.5 and lua("O.fill.to") == 0.925, (lua("O.fill.from"), lua("O.fill.to")))
ok("   the game's bar itself is not hidden", lua("BAR:IsShown()"))
ok("hovering the game's bar adds the numbers to its tooltip", lua("BAR._hooks.OnEnter ~= nil"))
run("COMPLETE = {}; OBJ[7][1].finished = false; RL.XPOverlayRefresh()")
ok("nothing ready: no green part (0.43: the text on the bar stays)", not lua("O.fill:IsShown()"))
run("COMPLETE = { [7] = true, [33] = true }; OBJ[7][1].finished = true; RL.XPOverlayRefresh()")
ok("more than a level ready: '+1 level'", lua("O.label._text") == "+1 level")
run("RL.HelperSet('xpbar', false)")
ok("turned off: the green part goes", not lua("O:IsShown()") or not lua("O.fill:IsShown()"))
run("RL.HelperSet('xpbar', true); COMPLETE = { [7] = true }")

print()
print("=== 3. TOOLTIPS AND NAMEPLATES ===")
run("RL.QuestTipsRebuild()")
ok("Kobold Vermin (npc 6) is needed by Kobold Camp Cleanup", lua("RL.QuestNeedsNpc(6)[1].title") == "Kobold Camp Cleanup")
ok("   with the game's own objective text", lua("RL.QuestNeedsNpc(6)[1].text") == "Kobold Vermin slain: 10/10")
ok("the wolves that drop the meat are needed too", lua("RL.QuestNeedsNpc(299)[1].title") == "Wolves Across the Border")
ok("the meat item itself", lua("RL.QuestNeedsItem(750)[1].text") == "Tough Wolf Meat: 3/8")
ok("the npc id is read from a creature's GUID", lua("RL.NpcIdFromGUID('Creature-0-1-2-3-299-0000ABCD')") == 299)
ok("   a player's GUID is not a mob", lua("RL.NpcIdFromGUID('Player-1-0ABC')") is None)
run("issecretvalue = function(v) return v == 'SECRET' end")
ok("   a secret GUID is passed over", lua("RL.NpcIdFromGUID('SECRET')") is None)
run("issecretvalue = nil")
run("""TT = {}; TIP = { AddLine = function(_, t) TT[#TT + 1] = t end, Show = function() end }
UnitGUID = function() return 'Creature-0-1-2-3-299-0000ABCD' end
RL.QuestTipUnit(TIP, 'mouseover')""")
ok("hovering a wolf: the quest and its objective", lua("TT[1]") == "Wolves Across the Border" and "Tough Wolf Meat: 3/8" in lua("TT[2]"))
run("TT = {}; RL.QuestTipItem(TIP, 750)")
ok("hovering the meat in your bags: the same", lua("TT[1]") == "Wolves Across the Border")
run("TT = {}; RL.HelperSet('tips', false); RL.QuestTipUnit(TIP, 'mouseover')")
ok("tooltips off: nothing added", lua("#TT") == 0)
run("RL.HelperSet('tips', true)")
run("""PLATE = CreateFrame('Frame', nil, UIParent)
C_NamePlate = { GetNamePlateForUnit = function() return PLATE end, GetNamePlates = function() return { PLATE } end }
S1 = RL.PlateStar('nameplate1')""")
ok("a wolf's nameplate gets a star (its quest is not done)", lua("S1") is True)
run("UnitGUID = function() return 'Creature-0-1-2-3-6-0000ABCD' end; S2 = RL.PlateStar('nameplate1')")
ok("a Kobold Vermin's does not (its objective is done)", lua("S2") is False)
run("PLATE.IsForbidden = function() return true end; S3 = RL.PlateStar('nameplate1'); PLATE.IsForbidden = nil")
ok("a forbidden nameplate is never touched", lua("S3") is None)

print()
print("=== 4. MERCHANT ===")
run("""BAGS = { [0] = { { itemID = 2, quality = 0, stackCount = 3 }, { itemID = 3, quality = 1, stackCount = 1 }, { itemID = 4, quality = 0, stackCount = 1, hasNoValue = true } } }
SOLD = {}
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) return BAGS[b] and #BAGS[b] or 0 end
C_Container.GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end
C_Container.UseContainerItem = function(b, s) SOLD[#SOLD + 1] = BAGS[b][s].itemID end
GetItemInfo = function(id) local p = ({ [2] = 15, [3] = 100, [4] = 0, [2512] = 1 })[id]; return 'Item ' .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, p end
CanMerchantRepair = function() return true end; GetRepairAllCost = function() return 3800, true end
REPAIRED = false; RepairAllItems = function() REPAIRED = true end; GetMoney = function() return 100000 end
IsShiftKeyDown = function() return false end
MITEMS = { { id = 2512, name = 'Rough Arrow', price = 10, stack = 200 } }
GetMerchantNumItems = function() return #MITEMS end
GetMerchantItemID = function(i) return MITEMS[i].id end
GetMerchantItemInfo = function(i) local m = MITEMS[i]; return m.name, nil, m.price, m.stack, -1 end
GetMerchantItemMaxStack = function() return 200 end
BOUGHT = {}; BuyMerchantItem = function(i, n) BOUGHT[#BOUGHT + 1] = n end
HAVE = { [2512] = 150 }; C_Item = C_Item or {}; C_Item.GetItemCount = function(id) return HAVE[id] or 0 end""")
run("SlashCmdList.ROUTELITE('restock 2512 1000')")
ok("/rlite restock 2512 1000 puts arrows on the list", lua("RouteLiteDB.restock[2512]") == 1000)
run("LINE = RL.MerchantOpened()")
ok("greys are sold (the one with no value is kept)", lua("#SOLD") == 1 and lua("SOLD[1]") == 2)
ok("gear is repaired", lua("REPAIRED") is True)
ok("arrows are bought up to 1000 (850 missing: 5 lots of 200, one call per lot)", lua("#BOUGHT") == 5 and lua("BOUGHT[1]") == 200, lua("#BOUGHT"))
ok("one line in chat says it all", "sold 1 grey item for 45c" in lua("LINE") and "repaired for 38s" in lua("LINE") and "bought 1000 Rough Arrow" in lua("LINE"), lua("LINE"))
run("SOLD = {}; REPAIRED = false; BOUGHT = {}; IsShiftKeyDown = function() return true end; L2 = RL.MerchantOpened()")
ok("Shift held: nothing at all", lua("#SOLD") == 0 and lua("REPAIRED") is False and lua("#BOUGHT") == 0)
run("IsShiftKeyDown = function() return false end; RL.HelperSet('sell', false); RL.HelperSet('repair', false); RL.HelperSet('restock', false); L3 = RL.MerchantOpened()")
ok("each part can be turned off", lua("#SOLD") == 0 and lua("REPAIRED") is False and lua("L3") is None)
run("RL.HelperSet('sell', true); RL.HelperSet('repair', true); RL.HelperSet('restock', true)")
run("SlashCmdList.ROUTELITE('restock remove 2512')")
ok("/rlite restock remove", lua("RouteLiteDB.restock[2512]") is None)

print()
print("=== 5. SELL AND DELETE WARNINGS ===")
run("""HAVE[750] = 3; GetNumBuybackItems = function() return 1 end; GetBuybackItemLink = function() return '|cffffffff|Hitem:750::::|h[Tough Wolf Meat]|h|r' end
SHOWN = nil; StaticPopupDialogs = {}; StaticPopup_Show = function(w, a, b, data) SHOWN = { w = w, data = data } end""")
fire("MERCHANT_SHOW")
run("HAVE[750] = 0"); fire("BAG_UPDATE_DELAYED")
ok("selling the meat a quest needs: RouteLite offers to buy it back", lua("SHOWN and SHOWN.w") == "ROUTELITE_BUYBACK" and lua("SHOWN.data") == 1)
ok("   and says which quest needs it", "Wolves Across the Border" in lua("StaticPopupDialogs.ROUTELITE_BUYBACK.text"))
fire("MERCHANT_CLOSED")
run("SHOWN = nil; HAVE[750] = 3"); fire("BAG_UPDATE_DELAYED"); run("HAVE[750] = 0"); fire("BAG_UPDATE_DELAYED")
ok("away from a merchant (used up by the quest): no warning", lua("SHOWN") is None)
run("GetCursorInfo = function() return 'item', 750 end")
ok("deleting it: the game's box gets 'Needed for: ...'", lua("RL.DeleteNote()") == "Needed for: Wolves Across the Border")
run("GetCursorInfo = function() return 'item', 3 end")
ok("   nothing for an item no quest needs", lua("RL.DeleteNote()") is None)

print()
print("=== 6. TIMED QUESTS ===")
run("ELAPSED = 1800 - 702")
ok("time left on a timed quest", lua("RL.QuestTimeLeft(100)") == 702)
ok("   shown as 11:42 left, in orange", lua("RL.QuestTimeText(702)") == "|cffff804011:42 left|r")
ok("   red under 2 minutes", lua("RL.QuestTimeText(90)").startswith("|cffff3030"))
ok("a quest with no timer: nothing", lua("RL.QuestTimeLeft(7)") is None)
run("PRINTED = {}; ELAPSED = 1800 - 290; RL.TimedQuestsTick(); RL.TimedQuestsTick()")
ok("a chat warning at 5 minutes, only once", sum("5 minutes left" in clean(p) for p in lua_list("PRINTED")) == 1 if 'lua_list' in dir() else len([1 for i in range(1, lua("#PRINTED") + 1) if "5 minutes left" in clean(lua("PRINTED[%d]" % i))]) == 1)
run("RL.TrackerShow('tracker'); RL.TrackerRefresh()")
run("FOUND = false; for _, f in ipairs(FRAMES) do for _, c in ipairs(f._children or {}) do if c._text and tostring(c._text):find('left|r', 1, true) then FOUND = true end end end")
ok("the countdown shows in RouteLite's tracker", lua("FOUND") is True)
run("RL.HelperSet('timed', false)")
ok("turned off: no countdown", lua("RL.QuestTimeLeft(100)") is None)
run("RL.HelperSet('timed', true)")

print()
print("=== 7. RARES ===")
run("""UNITS = { nameplate2 = { class = 'rareelite', name = 'Foreman Rigger', level = 24, hostile = true } }
UnitExists = function(u) return UNITS[u] ~= nil end
UnitClassification = function(u) return UNITS[u] and UNITS[u].class or 'normal' end
UnitName = function(u) return UNITS[u] and UNITS[u].name end
UnitLevel = function(u) if UNITS[u] then return UNITS[u].level end return LEVEL or 10 end
UnitIsDead = function() return false end
UnitCanAttack = function(_, u) return UNITS[u] and UNITS[u].hostile end
PLAYED = 0; PlaySound = function() PLAYED = PLAYED + 1 end""")
fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
run("B = RL.RareBox()")
ok("a rare elite's nameplate: an alert", lua("B ~= nil and B:IsShown()") and "Foreman Rigger" in lua("B.title._text"))
ok("   with its level and a sound", "Level 24 elite" in lua("B.sub._text") and lua("PLAYED") == 1)
run("B:Hide()"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
ok("the same rare again a moment later: no second alert", not lua("B:IsShown()"))
run("UNITS.nameplate3 = { class = 'rare', name = 'Friendly Rare', level = 20, hostile = false }"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
ok("a rare on your side never alerts", "Friendly Rare" not in (lua("B.title._text") or ""))
run("""MAPNOW = 1429
C_VignetteInfo = { GetVignetteInfo = function(g) return { name = 'Battered Chest', objectGUID = 'GameObject-0-1-2-3-2843-0', isDead = false } end,
  GetVignettePosition = function() return { GetXY = function() return 0.41, 0.66 end } end }""")
fire("VIGNETTE_MINIMAP_UPDATED", "Vignette-1", True)
ok("a treasure on the minimap: an alert", "Treasure nearby" in lua("B.title._text") and "Battered Chest" in lua("B.title._text"))
ok("   with a place: a click puts the arrow on it", lua("B.target.map") == 1429 and abs(lua("B.target.x") - 41) < 0.01)
run("B._s.OnClick(B)")
ok("   clicked: the arrow is set on it", lua("RL.ArrowManual and RL.ArrowManual() ~= nil") or lua("USERWP ~= nil"), lua("USERWP"))
run("RL.RaresForget(); RL.HelperSet('rares', false); B:Hide()"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
ok("rare alerts off: nothing", not lua("B:IsShown()"))
run("RL.HelperSet('rares', true)")

print()
print("=== 1. THE GAME'S TRACKER ===")
ok("the Menu has a Helpers button", "Helpers..." in open(os.path.join(ADDON, "Core.lua")).read())
summary()
