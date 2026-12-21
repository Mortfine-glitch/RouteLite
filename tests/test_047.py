"""0.47.0: gold farming (what a kill is worth from the loot tables at today's prices, blended with your own loot, spots
per hour with a range, bonus chances, "What do you want to farm today?", /rlite want, goal countdown, world map
spots) and Dungeon Journal's pictures for the dungeons the game has no map of."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Troll', 'Troll', 8 end
function UnitClass() return 'Hunter', 'HUNTER', 3 end; RL.DataSideReset()
LEVEL = 49; UnitLevel = function(u) return LEVEL end; MAPNOW = 1425
C_Map.GetBestMapForUnit = function() return MAPNOW end
GetItemInfo = function() return nil end""")
toc = open(os.path.join(ADDON, "RouteLite.toc")).read()

print("=== 1. LOOT DATA ===")
n = lua("(function() local n = 0 for _ in pairs(RL.DATA.LOOT) do n = n + 1 end return n end)()")
ok("about 3000 mobs have a loot value", n > 2500, n)
ok("Loot.lua: ASCII, loaded after Mobs.lua, credited", all(b < 128 for b in open(os.path.join(ADDON, "Data", "Loot.lua"), "rb").read())
   and toc.index("Data\\Mobs.lua") < toc.index("Data\\Loot.lua") < toc.index("Data\\Lib.lua")
   and "Loot.lua" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
ok("item names: Silk Cloth, Runecloth, Thick Leather", lua("RL.DATA.LOOTITEM[4306][1]") == "Silk Cloth" and lua("RL.DATA.LOOTITEM[14047][1]") == "Runecloth" and lua("RL.DATA.LOOTITEM[4304][1]") == "Thick Leather")
run("L6 = RL.LootOf(6)")
ok("Kobold Vermin: a little coin and a trade good", lua("L6.coin") > 0 and lua("#L6.items") >= 1)
ok("   the parsed table is cached (same table twice)", lua("RL.LootOf(6) == L6"))
ok("a mob with no loot data: nil", lua("RL.LootOf(999999)") is None)

print("=== 2. VALUE OF A KILL ===")
run("RouteLiteDB.goldSkin = false; G6 = RL.MobGold(6)")
ok("value = coin + junk + goods", abs(lua("G6.ev") - (lua("G6.coin") + lua("G6.junk") + lua("G6.items"))) < 0.01)
ok("   vendor prices when no AH price is known", lua("G6.items") > 0)
run("ITEM6 = L6.items[1].id; RL.FarmPrice = function(id) if id == ITEM6 then return 5000, 'ah' end return nil end; G6b = RL.MobGold(6)")
ok("an AH price raises the value", lua("G6b.ev") > lua("G6.ev"))
run("RL.FarmPrice = nil")
# a skinnable beast: Mottled Boar 3098 has skinning loot in the tables
run("SKINMOB = nil; for id, s in pairs(RL.DATA.LOOT) do if s:match('|[^|]*|%d') and not SKINMOB then SKINMOB = id end end")
ok("a skinnable mob exists in the data", lua("SKINMOB") is not None)
run("A = RL.MobGold(SKINMOB, false); B = RL.MobGold(SKINMOB, true)")
ok("skinning on: leather adds value", lua("B.skin") > 0 and lua("B.ev") > lua("A.ev"))
ok("Count skinning: off unless you know Skinning", lua("(function() RouteLiteDB.goldSkin = nil; return RL.GoldSkinOn() end)()") is False)
run("RL.GoldSkinToggle()")
ok("   the switch turns it on", lua("RL.GoldSkinOn()") is True)
run("RouteLiteDB.goldSkin = false")
run("V, LO, HI = RL.GoldPerHour(G6, 50)")
ok("per hour: 50 kills x value, a range around it", abs(lua("V") - 50 * lua("G6.ev")) < 0.01 and lua("LO") < lua("V") < lua("HI"))
ok("50 kills an hour when you have not farmed", lua("(RL.GoldKillsPerHour())") == 50)

print("=== 3. YOUR OWN LOOT ===")
run("""LOOTSLOTS = {}
GetNumLootItems = function() return #LOOTSLOTS end
GetLootSourceInfo = function(i) return LOOTSLOTS[i].guid, 1 end
GetLootSlotType = function(i) return LOOTSLOTS[i].money and 2 or 1 end
GetLootSlotInfo = function(i) local s = LOOTSLOTS[i]; return 'tex', s.money or 'Linen Cloth', s.n or 1, nil, s.q or 1 end
GetLootSlotLink = function(i) local s = LOOTSLOTS[i]; return s.item and ('|cffffffff|Hitem:' .. s.item .. '::::|h[x]|h|r') or nil end
function LOOTKILL(n, guidn) LOOTSLOTS = { { guid = 'Creature-0-1-2-3-6-' .. guidn, money = '1 Silver 5 Copper' },
  { guid = 'Creature-0-1-2-3-6-' .. guidn, item = 2589, n = 2 } }; RL.GoldLootOpened() end
RouteLiteDB.lootLog = nil
LOOTKILL(1, 'A1')""")
ok("a looted corpse counts: 1 kill, 105 copper, 2 Linen", lua("RL.GoldLootLog()[6].k") == 1 and lua("RL.GoldLootLog()[6].c") == 105 and lua("RL.GoldLootLog()[6].i[2589]") == 2)
run("RL.GoldLootOpened()")
ok("   opening the same corpse again does not count twice", lua("RL.GoldLootLog()[6].k") == 1 and lua("RL.GoldLootLog()[6].c") == 105)
ok("coin text parsed: 2 Gold 3 Silver 4 Copper", lua("RL.LootParseCoin('2 Gold 3 Silver 4 Copper')") == 20304)
ok("a player or a secret GUID is ignored", lua("(function() LOOTSLOTS = { { guid = 'Player-1-2', item = 2589 } }; RL.GoldLootOpened(); return RL.GoldLootLog()[2] == nil end)()") is True)
run("for i = 2, 25 do LOOTKILL(i, 'B' .. i) end; G25 = RL.MobGold(6)")
ok("25 kills: blended half and half", lua("G25.src") == "mixed" and lua("G25.kills") == 25)
expected = 0.5 * lua("G6.ev") + 0.5 * (105 + 2 * 13)
ok("   value = half tables + half yours", abs(lua("G25.ev") - expected) < 1, (lua("G25.ev"), expected))
run("for i = 26, 60 do LOOTKILL(i, 'C' .. i) end; G60 = RL.MobGold(6)")
ok("past 50 kills: your own loot only", lua("G60.src") == "yours" and abs(lua("G60.ev") - 131) < 1, lua("G60.ev"))
ok("a mob missing from the tables counts after 3 kills of yours", lua("(function() RouteLiteDB.lootLog[888888] = { k = 3, c = 300, i = {}, g = 0, b = 0 }; local g = RL.MobGold(888888); return g and g.src == 'yours' and math.floor(g.ev) == 100 end)()") is True)
run("RL.GoldLootForget()")
ok("Forget my loot records: starts over", lua("next(RL.GoldLootLog())") is None)

print("=== 4. SPOTS AND THE PLANNER ===")
run("FG = RL.GoldFocusGold(); S = RL.GrindNear(6, FG)")
ok("gold spots in the Hinterlands at 49", lua("#S") >= 3 and lua("S[1].map") == 1425, lua("#S"))
ok("   best gold first in the zone", lua("(function() for i = 2, #S do if S[i].map == S[1].map and S[i].xp > S[1].xp then return false end end return true end)()"))
ok("   the XP grind cache is kept apart", lua("RL.GrindCells(1425, 49) ~= RL.GrindCells(1425, 49, FG)"))
ok("finding an item by name: 'mageweave' -> Mageweave Cloth", lua("RL.GoldFindItem('mageweave')") == 4338)
ok("   exact name, any case", lua("RL.GoldFindItem('SILK CLOTH')") == 4306)
ok("   an item link", lua("RL.GoldFindItem('|Hitem:14047::|h')") == 14047)
ok("   unknown: nil", lua("RL.GoldFindItem('zzzz')") is None)
ok("quick picks at 49: gold, 20 Runecloth", lua("(function() local q = RL.GoldQuickPicks(49); return q[1].kind == 'gold' and q[2].item == 14047 and q[2].count == 20 and #q == 2 end)()") is True)
ok("   at 30: Silk; with skinning, Heavy Leather too", lua("(function() RouteLiteDB.goldSkin = true; local q = RL.GoldQuickPicks(30); RouteLiteDB.goldSkin = false; return q[2].item == 4306 and q[3].item == 4234 end)()") is True)
run("W = RL.GoldWantCommand('mageweave 30')")
ok("/rlite want mageweave 30: the window opens", lua("W ~= nil and W:IsShown()") is True and "farm today" in lua("W.title._text"))
ok("   the goal is 30 Mageweave Cloth", lua("RL.GoldGoal().id") == 4338 and lua("RL.GoldGoal().need") == 30)
ok("   the map focus is the item", lua("RL.GrindFocus().key") == "item:4338")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i))]
ok("   goal line, quick picks, spots", any("Goal: 0 / 30 Mageweave Cloth" in r for r in rows) and any("Quick picks" in r for r in rows) and any("best spots" in r for r in rows), rows)
spot = [i for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown() and W.rows[%d].right._text ~= nil and W.rows[%d].right._text:find('/h') ~= nil" % (i, i, i, i))]
ok("   a spot shows items per hour", len(spot) >= 1)
run("GOTO = nil; local g = RL.GoToPoint; RL.GoToPoint = function(m, x, y, l) GOTO = { m, x, y, l } end; W.rows[%d].onClick(); RL.GoToPoint = g" % (spot[0] if spot else 1))
ok("   click: arrow to the spot", lua("GOTO and GOTO[1]") == 1425 and (lua("GOTO[4]") or "").startswith("Farm: "))
goalright = [clean(lua("W.rows[%d].right._text" % i) or "") for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i)) and "Goal" in clean(lua("W.rows[%d].text:GetText()" % i) or "")]
ok("   the goal has a time left", any(r.startswith("about ") for r in goalright), goalright)
run("GetItemCount = function(id) if id == 4338 then return 30 end return 0 end; C_Item = C_Item or {}; C_Item.GetItemCount = nil; PRINTED = {}; RL.GoldCheckGoal()")
ok("30 in your bags: goal reached, said in chat", any("Farm goal reached" in str(p) for p in (lua("PRINTED") or {}).values()) if lua("PRINTED") else False)
run("RL.WindowRefresh('goldplan')")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i))]
ok("   the window says so", any("Goal reached" in r for r in rows), rows[:2])
run("RL.GoldWantCommand('gold')")
rows = [clean(lua("W.rows[%d].text:GetText()" % i) or "") for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i))]
ok("/rlite want gold: gold spots with gold per hour", lua("RL.GrindFocus().kind") == "gold" and any("Gold" in r and "best spots" in r for r in rows))
tips = [lua("W.rows[%d].tip" % i) or "" for i in range(1, 15) if lua("W.rows[%d] ~= nil and W.rows[%d]:IsShown()" % (i, i))]
ok("   a spot's tip: range, per kill, source", any("an hour at 50 kills/h" in t and "Per kill:" in t and "loot tables" in t for t in tips), [t for t in tips if t][:1])
ok("   bonus chances shown apart", any("Bonus chances" in t for t in tips))
ok("   no goal for gold", lua("RL.GoldGoal()") is None)
run("RL.GoldWantCommand('stop')")
ok("/rlite want stop: no focus", lua("RL.GrindFocus()") is None)
ok("/rlite want zzzz: says it is not known", lua("(function() PRINTED = {}; return RL.GoldWantCommand('zzzz') end)()") is None)
run("SlashCmdList.ROUTELITE('gold')")
ok("/rlite gold: same as /rlite want gold", lua("RL.GrindFocus() and RL.GrindFocus().kind") == "gold")
run("RL.GoldSetFocus(nil)")

print("=== 5. WORLD MAP ===")
run("""WorldMapFrame = WorldMapFrame or CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.GetMapID = function() return 1425 end
WMC = WMC or CreateFrame('Frame'); WMC:SetSize(1000, 667); WorldMapFrame.GetCanvas = function() return WMC end; WorldMapFrame:Show()
RouteLiteDB.grindMap = nil; RL.GrindMapRefresh(true)""")
shown = lambda: lua("(function() local n = 0 for _, s in ipairs(RL.GrindSquares()) do if s:IsShown() then n = n + 1 end end return n end)()")
ok("grind map off, no target: no squares", shown() == 0)
run("RL.GoldSetFocus(RL.GoldFocusItem(4338))")
ok("a farm target lights its spots even with the grind map off", shown() > 0)
ok("   in the farm colours (blue to magenta)", lua("(function() for _, s in ipairs(RL.GrindSquares()) do if s:IsShown() then return s.tex._col[3] > 0.8 end end end)()") is True)
run("RL.GoldSetFocus(nil)")
ok("   gone when the target is cleared", shown() == 0)

print("=== 6. SETTINGS AND MENU ===")
run("RL.SettingsOpen('helpers')")
labels = lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return table.concat(t, '|') end)()")
ok("Settings > Helpers: Gold farming section", "Gold farming" in labels and "What do you want to farm today?" in labels and "Count skinning" in labels and "Forget my loot records" in labels, labels)

run("RL.FarmWindowToggle()")
ok("the Farm window has the planner button", lua("RL.FarmFrame().planBtn._text") == "What do you want to farm today?")
run("RL.FarmFrame().planBtn._s.OnClick(RL.FarmFrame().planBtn)")
ok("   it opens the planner", lua("RL.WindowIsOpen('goldplan')") is True)
run("RL.FarmWindowToggle(); RL.WindowClose('goldplan')")

print("=== 7. DUNGEON MAP PICTURES ===")
dj = os.path.join(ADDON, "Media", "DJ")
files = os.listdir(dj)
ok("17 pictures from Dungeon Journal (Forever dungeons only since 0.47.3) + credits", len([f for f in files if f.endswith((".tga", ".blp"))]) == 17 and "CREDITS.txt" in files)
ok("   the credits name Exehn and the permission", "Exehn" in open(os.path.join(dj, "CREDITS.txt")).read() and "permission" in open(os.path.join(dj, "CREDITS.txt")).read())
ok("   the TGA pictures were made smaller (512 x 512)", all(open(os.path.join(dj, f), "rb").read(18)[12:16] == b"\x00\x02\x00\x02" for f in files if f.endswith(".tga")))
ok("   under 9 MB in all", sum(os.path.getsize(os.path.join(dj, f)) for f in files) < 9 * 1024 * 1024)
ok("every dungeon now has a floor with a picture", lua("(function() for name, wings in pairs(RL.DATA.DMAPS) do local any = false for _, w in ipairs(wings) do if #w.floors > 0 then any = true end end if not any then return name end end return true end)()") is True)
run("for _, d in ipairs(RL.DungeonCatalog) do if d.name == \"Zul'Farrak\" then ZF = d end end; P = RL.DungeonMapPages(ZF); T = RL.DungeonMapTiles(P[1])")
ok("Zul'Farrak (0.47.3): the game's own 12 tiles, ZulFarrak1 to ZulFarrak12", lua("#T") == 12 and lua("T[1].file") == "Interface\\WorldMap\\ZulFarrak\\ZulFarrak1" and lua("T[12].file") == "Interface\\WorldMap\\ZulFarrak\\ZulFarrak12")
run("for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'The Ruins of Lordaeron' or d.name == 'Ruins of Lordaeron' then RU = d end end; PR = RL.DungeonMapPages(RU); TR = RL.DungeonMapTiles(PR[1])")
ok("Ruins of Lordaeron (Forever): Dungeon Journal's picture, the used part stretched", lua("#TR") == 1 and "Media\\DJ\\RuinsOfLordaeronMap" in lua("TR[1].file") and abs(lua("TR[1].coords[4]") - 0.668) < 0.01)
run("RL.DungeonMapOpen(RU)")
ok("   the window shows it, no 'no picture' line", lua("RouteLiteDungeonMap.map.none:IsShown()") is False and lua("RouteLiteDungeonMap.tiles[1]._tc[4]") < 0.7)
run("RL.DungeonMapOpen(ZF)")
ok("   then a game map: full tiles again", lua("RouteLiteDungeonMap.tiles[1]._tc[4]") == 1)
run("for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'Blackrock Spire' then BRS = d end end; PB2 = RL.DungeonMapPages(BRS)")
ok("Blackrock Spire: Lower floors 1-6 and Upper on the game's floor 7", lua("(function() local t = {} for _, p in ipairs(PB2) do t[#t + 1] = (p.floor.tiles or ''):match('BlackrockSpire(%d)_') or '?' end return table.concat(t, ',') end)()") == "1,2,3,4,5,6,7")
run("for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'Blackmaw Hold' then BH = d end end; PB = RL.DungeonMapPages(BH or {})")
ok("Blackmaw Hold: tabs named after the floors", lua("PB[2] and PB[2].label") == "Festering Grotto" and lua("PB[7] and PB[7].label") == "Forbidden Magic", (lua("PB[2] and PB[2].label"), lua("PB[7] and PB[7].label")))
run("for _, d in ipairs(RL.DungeonCatalog) do if d.name == 'The Deadmines' then DM = d end end; RL.DungeonMapOpen(DM)")
ok("a game map still uses the full tiles", lua("RouteLiteDungeonMap.tiles[1]._tc[2]") == 1 and lua("RouteLiteDungeonMap.tiles[1]._tc[4]") == 1)
run("RouteLiteDungeonMap:Hide()")
summary()
