"""0.47.5: inside a dungeon the RouteLite dungeon map is drawn over the world map (no extra window), with a
'RouteLite' button in the map's corner to hide it and see the game's map (remembered)."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""function UnitFactionGroup() return 'Horde' end; function UnitRace() return 'Orc', 'Orc', 2 end
function UnitClass() return 'Warrior', 'WARRIOR', 1 end; RL.DataSideReset()
LEVEL = 20; UnitLevel = function() return LEVEL end; MAPNOW = 1413
C_Map.GetBestMapForUnit = function() return MAPNOW end
SC = CreateFrame('Frame'); SC._w = 800; SC._h = 534
WorldMapFrame = CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame.ScrollContainer = SC
WorldMapFrame.GetMapID = function() return 1413 end
function cat(n) for _, d in ipairs(RL.DungeonCatalog) do if d.name == n then return d end end end""")
src = open(os.path.join(ADDON, "DungeonMap.lua")).read()

print("=== 1. OUTSIDE A DUNGEON: NOTHING ON THE MAP ===")
run("RL.CurrentDungeon = function() return nil end; WorldMapFrame:Show(); RL.DungeonMapOnShow()")
ok("no overlay, no button", not lua("RL.DungeonOverlayShown()") and lua("RL.DungeonOverlayButton() == nil or not RL.DungeonOverlayButton():IsShown()"))

print("=== 2. INSIDE: DRAWN OVER THE WORLD MAP ===")
run("RL.CurrentDungeon = function() return cat('Wailing Caverns') end; RL.DungeonMapOnShow(); OV = RL.DungeonOverlay()")
ok("the overlay shows the dungeon you are in", lua("RL.DungeonOverlayShown() and OV.dungeon == cat('Wailing Caverns')") is True)
ok("   inside the world map's frame (moves and closes with it)", lua("OV._parent == RouteLiteDungeonOverlayBack and RouteLiteDungeonOverlayBack._parent == SC") is True)
ok("   on a solid sheet over the whole map area that takes the clicks", lua("RouteLiteDungeonOverlayBack.bg._col and RouteLiteDungeonOverlayBack.bg._col[4] == 1") is True)
ok("   no separate window opens", lua("RL.DungeonMapWindow() == nil or not RL.DungeonMapWindow():IsShown()") is True)
ok("   scaled to fit the map", 0.9 < (lua("OV._scale or OV:GetScale()") or 0) < 1.0, lua("OV._scale or OV:GetScale()"))
ok("   title, list on the right", "Wailing Caverns" in (lua("OV.title:GetText()") or "") and any((lua("OV.side[%d]:GetText()" % i) or "") for i in range(1, 6)))
run("PIN = CreateFrame('Frame', nil, SC); PIN:SetFrameLevel(300); RL.DungeonOverlayUpdate(true)")
ok("   drawn above the map's own pins", lua("RouteLiteDungeonOverlayBack:GetFrameLevel() > 300 and OV:GetFrameLevel() > 300") is True)
run("RL.DungeonMapBoxTest = RL.MapBoxRefresh and (RL.MapBoxRefresh(true) or true)")
ok("the separate dungeon box hides behind it", lua("RL.MapBox() == nil or not RL.MapBox():IsShown()") is True)

print("=== 3. THE ROUTELITE BUTTON ===")
B = "RL.DungeonOverlayButton()"
ok("a button in the map's corner", lua(B + ":IsShown() and " + B + "._parent == SC") is True and "on" in lua(B + ":GetText()"))
run(B + "._s.OnClick(" + B + ")")
ok("click: overlay hidden, the game's map shows", lua("RL.DungeonOverlayShown()") is False and "off" in lua(B + ":GetText()"))
ok("   remembered", lua("RouteLiteDB.dungeonOverlay") is False)
run("WorldMapFrame:Hide(); RL.DungeonOverlayUpdate(); WorldMapFrame:Show(); RL.DungeonMapOnShow()")
ok("   still hidden next time you open the map", lua("RL.DungeonOverlayShown()") is False and lua(B + ":IsShown()") is True)
run("RL.DungeonMapCommand('overlay')")
ok("/rlite dmap overlay turns it back on", lua("RL.DungeonOverlayShown()") is True)
run("RouteLiteDungeonOverlayBack._s.OnMouseUp(RouteLiteDungeonOverlayBack, 'RightButton')")
ok("right-click: the game's map, this time only", lua("RL.DungeonOverlayShown()") is False and lua("RouteLiteDB.dungeonOverlay") is not False)
run("WorldMapFrame:Hide(); RL.DungeonOverlayUpdate(); WorldMapFrame:Show(); RL.DungeonMapOnShow()")
ok("/rlite dmap overlay turns it back on", lua("RL.DungeonOverlayShown()") is True)

print("=== 4. CLOSING, LEAVING, THE WINDOW ===")
run("WorldMapFrame:Hide(); RL.DungeonOverlayUpdate()")
ok("map closed: overlay and button gone", lua("RL.DungeonOverlayShown()") is False and lua(B + ":IsShown()") is False)
run("WorldMapFrame:Show(); RL.CurrentDungeon = function() return nil end; RL.DungeonOverlayUpdate()")
ok("out of the dungeon: nothing drawn", lua("RL.DungeonOverlayShown()") is False)
run("RL.DungeonMapCommand('wailing')")
ok("/rlite dmap NAME still opens the separate window", lua("RL.DungeonMapWindow():IsShown() and RL.DungeonMapWindow().dungeon == cat('Wailing Caverns')") is True)
ok("DungeonMap.lua is ASCII", all(b < 128 for b in src.encode()))
import sys
sys.exit(summary())
