"""0.55.5: the pink dots and grind squares faded (Jacob): our map layers go up to the level of the map's own points of
interest (the map's pin level manager), not just canvas + 10, so the game's map art is not drawn over them."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""WorldMapFrame = WorldMapFrame or CreateFrame('Frame', 'WorldMapFrame'); WorldMapFrame:Show()
WorldMapFrame.GetMapID = function() return 1447 end
CAN = CreateFrame('Frame'); CAN:SetSize(1000, 667); CAN:SetFrameLevel(3); WorldMapFrame.GetCanvas = function() return CAN end""")
ok("no level manager: as before, canvas + 10", lua("RL.MapLayerLevel(WorldMapFrame, CAN, 0)") == 13)
run("WorldMapFrame.GetPinFrameLevelsManager = function() return { GetValidFrameLevel = function(_, t) return t == 'PIN_FRAME_LEVEL_AREA_POI' and 400 or 5 end } end")
ok("with the map's manager: the points-of-interest level", lua("RL.MapLayerLevel(WorldMapFrame, CAN, 4)") == 404)
run("RL.QuestMapRefresh(true); RL.GrindMapRefresh(true)")
ok("the quest pins layer is moved up", lua("_G.RouteLiteQuestMapLayer:GetFrameLevel()") == 404, lua("_G.RouteLiteQuestMapLayer:GetFrameLevel()"))
ok("   the grind squares under the quest pins", lua("_G.RouteLiteGrindLayer:GetFrameLevel()") == 400)
run("L = CreateFrame('Frame'); L:SetFrameLevel(10); C1 = CreateFrame('Frame', nil, L); C1:SetFrameLevel(12); RL.MapLayerPlace(L, WorldMapFrame, CAN, 0)")
ok("   a layer's own frames move with it", lua("C1:GetFrameLevel()") == 402, lua("C1:GetFrameLevel()"))
import sys
sys.exit(summary())
