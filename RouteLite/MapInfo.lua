-- Zone box on the world map (0.43.4): what the Zones window says about a zone, in a small box in the top-left corner
-- of the map. On a continent map it follows the zone under the mouse; on a zone's own map it shows that zone.
-- The box sits on the visible part of the map (not the map image), so it stays in place and the same size in the
-- small map, the fullscreen map and when zooming. Click its title to fold it to one line; "Travel here" plans the trip.
-- Settings > Guide > Zone box on the world map.
local _, RL = ...

function RL.MapBoxOn() return not (RouteLiteDB and RouteLiteDB.mapBox == false) end
function RL.MapBoxToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.mapBox = not RL.MapBoxOn()
  if RL.MapBoxRefresh then RL.MapBoxRefresh(true) end
end

-- The box's lines for a zone (a ZONE_LIST entry): { { text, r, g, b } }
function RL.ZoneBoxLines(z)
  local out = {}
  if not z then return out end
  if z.dungeon and RL.DungeonBoxLines then return RL.DungeonBoxLines(z.dungeon) end   -- 0.43.8: a dungeon's map
  local here = C_Map.GetBestMapForUnit("player")
  local level = UnitLevel("player")
  local tags = {}
  if z.map == here then tags[#tags + 1] = "|cff40ff40you are here|r" end
  if RL.RecommendedZones then
    local best = RL.RecommendedZones(level, 1)[1]
    if best and best.map == z.map then tags[#tags + 1] = "|cffffd100best zone|r" end
  end
  out[#out + 1] = { text = ("|cffffd100%s|r  |cff9d9d9d%d-%d|r%s"):format(z.name, z.min, z.max,
    #tags > 0 and ("  (" .. table.concat(tags, ", ") .. ")") or "") }
  local st = RL.ZoneStats and RL.ZoneStats(z.map)
  if st then
    if st.n > 0 then
      local xp = (RL.XPEnabled and RL.XPEnabled() and st.simXp > 0) and ("  " .. RL.XP_COLOR .. "+" .. RL.XPShort(st.simXp) .. " XP|r  " .. RL.LevelsShort(st.levels)) or ""
      out[#out + 1] = { text = ("%d quest%s to pick up%s"):format(st.n, st.n == 1 and "" or "s", xp) }
    else
      out[#out + 1] = { text = "|cff9d9d9dNothing to pick up for your level|r" }
    end
    if (st.log or 0) > 0 then
      out[#out + 1] = { text = ("|cff66ccff%d in your log|r%s"):format(st.log, st.logXp > 0 and ("  |cff9d9d9d+" .. RL.XPShort(st.logXp) .. " XP|r") or "") }
    end
  elseif level < z.min - 2 then
    out[#out + 1] = { text = ("|cff9d9d9dToo high for now (from level %d)|r"):format(z.min) }
  elseif level > z.max + 2 then
    out[#out + 1] = { text = "|cff9d9d9dYou have outlevelled it|r" }
  end
  if here and z.map ~= here and RL.TravelPlan then
    local plan = RL.TravelPlan(here, z.map)
    if plan and #plan > 0 then out[#out + 1] = { text = ("|cff9d9d9dTrip: %d step%s|r"):format(#plan, #plan == 1 and "" or "s") } end
  end
  if RL.GrindOn and RL.GrindOn() and RL.GrindSpots then
    local s = RL.GrindSpots(z.map, level, 1)[1]
    if s then out[#out + 1] = { text = ("|cffc080ffGrind:|r %s |cff9d9d9d(%d, %d)|r"):format(RL.GrindSpotText(s), math.floor(s.x), math.floor(s.y)) } end
  end
  return out
end

-- ===== The box =====
local box, shownKey
local MAXL = 12

local function Build(parent)
  local b = CreateFrame("Frame", "RouteLiteMapBox", parent, "BackdropTemplate")
  b:SetSize(250, 40)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -8)
  if b.SetFrameStrata then b:SetFrameStrata("HIGH") end
  if b.SetBackdrop then
    pcall(b.SetBackdrop, b, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    if b.SetBackdropColor then b:SetBackdropColor(0, 0, 0, 0.72) end
  end
  b.lines = {}
  for i = 1, MAXL do
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -6 - (i - 1) * 13)
    fs:SetWidth(234); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    b.lines[i] = fs
  end
  -- the title line folds the box
  b.fold = CreateFrame("Button", nil, b)
  b.fold:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0); b.fold:SetSize(250, 18)
  b.fold:SetScript("OnClick", function()
    if RouteLiteDB then RouteLiteDB.mapBoxFolded = not RouteLiteDB.mapBoxFolded end
    RL.MapBoxRefresh(true)
  end)
  b.go = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
  b.go:SetSize(90, 18); b.go:SetText("Travel here")
  b.go:SetScript("OnClick", function() if b.zone and RL.SetDestination then RL.SetDestination(b.zone) end end)
  return b
end

local function Visible(wm)
  return (wm.ScrollContainer) or wm
end

function RL.MapBoxZone(wm)
  local map = wm.GetMapID and wm:GetMapID()
  if not map then return nil end
  local z = RL.ZoneInfo and RL.ZoneInfo(map)
  if z then return z, "zone" end
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  -- 0.43.8: a dungeon's own map (or one of its floors): the dungeon box
  local dungeonType = info and (info.mapType == 4 or (Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Dungeon))
  if dungeonType and RL.DungeonForMap then
    local d = RL.DungeonForMap(map)
    if d then return { dungeon = d, map = map, name = d.name, min = d.min, max = d.max }, "dungeon" end
  end
  local continent = info and (info.mapType == 2 or (Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Continent))
  if not continent then return nil end
  local sc = wm.ScrollContainer
  if not (sc and sc.GetNormalizedCursorPosition and C_Map.GetMapInfoAtPosition) then return nil end
  local okc, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
  if not (okc and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return nil end
  local ok, mi = pcall(C_Map.GetMapInfoAtPosition, map, x, y)
  local zm = ok and type(mi) == "table" and mi.mapID
  return zm and RL.ZoneInfo and RL.ZoneInfo(zm) or nil, "hover"
end

function RL.MapBoxRefresh(force)
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return end
  local parent = Visible(wm)
  if not box then box = Build(parent) end
  if not (RL.MapBoxOn() and wm.IsShown and wm:IsShown()) then box:Hide(); shownKey = nil; return end
  -- 0.47.5: the dungeon overlay already lists the bosses and quests
  if RL.DungeonOverlayShown and RL.DungeonOverlayShown() then box:Hide(); shownKey = nil; return end
  local z, how = RL.MapBoxZone(wm)
  -- the mouse went onto the box (to click it): keep the zone it showed
  if not z and how == "hover" and box:IsShown() and box.IsMouseOver and box:IsMouseOver() then z = box.zone end
  if not z then box:Hide(); shownKey = nil; return end
  local folded = RouteLiteDB and RouteLiteDB.mapBoxFolded
  local key = z.map .. ":" .. tostring(folded) .. ":" .. (RL.LogVersion and RL.LogVersion() or 0) .. ":" .. UnitLevel("player")
  if key == shownKey and not force then return end
  shownKey = key
  box.zone = z
  local lines = RL.ZoneBoxLines(z)
  if folded then lines = { { text = lines[1].text .. "  |cff9d9d9d(+)|r" } } end
  local n = math.min(#lines, MAXL)
  for i, fs in ipairs(box.lines) do fs:SetText(lines[i] and lines[i].text or "") end
  local showGo = not folded and not z.dungeon and z.map ~= C_Map.GetBestMapForUnit("player")
  box.go:ClearAllPoints()
  box.go:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -8 - n * 13)
  box.go:SetShown(showGo)
  box:SetHeight(12 + n * 13 + (showGo and 22 or 0))
  box:Show()
end
function RL.MapBox() return box end

RL.MapWatchAdd(function() RL.MapBoxRefresh() end, 0.15)   -- 0.43.5: the shared watcher (Grind.lua)
