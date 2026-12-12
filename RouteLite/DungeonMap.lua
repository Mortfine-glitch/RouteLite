-- Dungeons on the map (0.43.8).
--   Entrances: a portal icon with the dungeon's name and levels at each entrance on the zone's world map (several
--   entrances: one each; two dungeons behind one door: one icon, both names). On a continent map the icon is smaller,
--   without text; the name shows on hover. Hover: levels, your quests there, entrance; click: the arrow to the
--   entrance; Shift-click: the dungeon's page in the Dungeons window. Settings > Guide > Dungeon entrances on the map.
--   Dungeon maps: the game's own map of a dungeon (Map button on a dungeon's page, /rlite dmap NAME). Inside a
--   dungeon the game does not know where you are, so the world map opens on the dungeon you are in (dungeon mode).
--   The zone box (MapInfo.lua) becomes a dungeon box there: your quests with their progress, the quests you can
--   still pick up, and the bosses (the ones your quests need are marked).
-- Entrances come from QuestieDB's dungeon list (Data/Zones.lua); bosses from the CMaNGOS Classic-DB (Data/Bosses.lua).
-- The quest data has no positions inside dungeons, so nothing is pinned on a dungeon's own map.
local _, RL = ...

local function Norm(s) return ((s or ""):lower():gsub("^the ", ""):gsub("[%p]", "")) end

function RL.DungeonPinsOn() return not (RouteLiteDB and RouteLiteDB.dungeonPins == false) end
function RL.DungeonPinsToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.dungeonPins = not RL.DungeonPinsOn()
  if RL.DungeonPinsRefresh then RL.DungeonPinsRefresh(true) end
end

-- ===== Data =====
local function AreaMap(area)
  local A = RL.DATA and RL.DATA.AREA
  return (A and A[area]) or (RL.AREA_TO_MAP and RL.AREA_TO_MAP[area]) or nil
end

-- the QuestieDB dungeon entries (area ids) of a catalog dungeon
local function DungeonAreas(d)
  if d.areas then return d.areas end
  local out = {}
  local key1, key2 = Norm(d.name), Norm(d.match)
  for area, e in pairs((RL.DATA and RL.DATA.DUNGEONS) or {}) do
    local n = Norm(type(e) == "table" and e[1] or "")
    if n ~= "" and (n == key1 or n == key2 or n:sub(1, #key1 + 1) == key1 .. " ") then out[#out + 1] = area end
  end
  table.sort(out)
  d.areas = out
  return out
end
RL.DungeonAreas = DungeonAreas

-- { { map, x, y } } where the dungeon's entrances are (close duplicates dropped)
function RL.DungeonEntrances(d)
  if d.entrances then return d.entrances end
  local out = {}
  for _, area in ipairs(DungeonAreas(d)) do
    local e = RL.DATA.DUNGEONS[area]
    for _, p in ipairs((type(e) == "table" and e[4]) or {}) do
      local map = AreaMap(p[1])
      if map and p[2] and p[3] then
        local dup = false
        for _, o in ipairs(out) do
          if o.map == map and math.abs(o.x - p[2]) < 2.5 and math.abs(o.y - p[3]) < 2.5 then dup = true; break end
        end
        if not dup then out[#out + 1] = { map = map, x = p[2], y = p[3] } end
      end
    end
  end
  d.entrances = out
  return out
end

-- { { id, name } } in the order you meet them
function RL.DungeonBosses(d)
  local B = RL.DATA and RL.DATA.BOSSES
  if not B then return {} end
  local out, seen = {}, {}
  for _, area in ipairs(DungeonAreas(d)) do
    for _, b in ipairs(B[area] or {}) do
      if not seen[b[1]] then seen[b[1]] = true; out[#out + 1] = { id = b[1], name = b[2] } end
    end
  end
  return out
end

local function ForMe(d) return not RL.ForMySide or RL.ForMySide(d.side) end

-- "right for you", "too high for now", "outlevelled": text and colour
function RL.DungeonLevelWord(d, level)
  level = level or UnitLevel("player")
  if level < d.min then return "too high for now", "|cffff8040" end
  if level > d.max then return "outlevelled", "|cff9d9d9d" end
  return "right for you", "|cffffd100"
end

-- ===== Tooltip =====
local function Objective(q)
  for _, o in ipairs(q.objectives or {}) do
    if type(o) == "table" and o.text and o.text ~= "" and not o.finished then return o.text end
  end
end

-- lines { text, r, g, b } for the tooltip of an entrance (one or several dungeons behind it)
function RL.DungeonEntranceTip(list, continent)
  local out = {}
  local level = UnitLevel("player")
  for i, d in ipairs(list) do
    if i > 1 then out[#out + 1] = { text = " " } end
    local word, col = RL.DungeonLevelWord(d, level)
    out[#out + 1] = { text = d.name, r = 1, g = 0.82, b = 0 }
    out[#out + 1] = { text = ("Dungeon, levels %d-%d %s(%s)|r"):format(d.min, d.max, col, word), r = 1, g = 1, b = 1 }
    local mine = RL.DungeonLogQuests and RL.DungeonLogQuests(d) or {}
    if #mine > 0 then
      local o = Objective(mine[1])
      out[#out + 1] = { text = ("In your log: %d%s"):format(#mine, o and (" (" .. o .. ")") or ""), r = 0.25, g = 1, b = 0.25 }
    end
    local st = RL.DungeonStats and RL.DungeonStats(d)
    if st then
      if st.ok > 0 then out[#out + 1] = { text = ("Ready to pick up: %d"):format(st.ok), r = 0.4, g = 0.8, b = 1 } end
      if st.nextLevel then out[#out + 1] = { text = ("Opening later: %d (level %d)"):format(st.level, st.nextLevel), r = 0.62, g = 0.62, b = 0.62 } end
    end
  end
  if list.otherDoor then out[#out + 1] = { text = "Another door of it", r = 0.62, g = 0.62, b = 0.62 } end
  if list.map then
    out[#out + 1] = { text = ("Entrance: %s %.1f, %.1f"):format(RL.MapName and RL.MapName(list.map) or "", list.x, list.y), r = 0.62, g = 0.62, b = 0.62 }
  end
  out[#out + 1] = { text = "Click: arrow to the entrance", r = 0.62, g = 0.62, b = 0.62 }
  out[#out + 1] = { text = "Shift-click: its page in Dungeons", r = 0.62, g = 0.62, b = 0.62 }
  return out
end

-- ===== Entrance pins =====
local function IsContinent(map)
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and (info.mapType == 2 or (Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Continent)) or false
end

-- the entrances to draw on a map: { { x, y, map, ex, ey, dungeons = { d, ... } } } (x, y on that map, 0-100)
function RL.DungeonPinsFor(map)
  local out = {}
  local continent = IsContinent(map)
  for _, d in ipairs(RL.DungeonCatalog or {}) do
    if ForMe(d) then
      for _, e in ipairs(RL.DungeonEntrances(d)) do
        local x, y
        if e.map == map then x, y = e.x, e.y
        elseif continent and C_Map.GetMapRectOnMap then
          local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, e.map, map)
          if ok and l and r and t and b and r > l and b > t then x, y = (l + (r - l) * e.x / 100) * 100, (t + (b - t) * e.y / 100) * 100 end
        end
        if x then
          local hit
          for _, p in ipairs(out) do
            if math.abs(p.x - x) < (continent and 0.6 or 1.5) and math.abs(p.y - y) < (continent and 0.6 or 1.5) then hit = p; break end
          end
          if hit then
            local has = false
            for _, o in ipairs(hit.dungeons) do if o == d then has = true end end
            if not has then hit.dungeons[#hit.dungeons + 1] = d end
          else
            out[#out + 1] = { x = x, y = y, map = e.map, ex = e.x, ey = e.y, dungeons = { d }, continent = continent }
          end
        end
      end
    end
  end
  return out
end

local layer, pins, keyVals = nil, {}, {}
local function Canvas()
  local wm = rawget(_G, "WorldMapFrame")
  if type(wm) ~= "table" then return nil, nil end
  return wm, (wm.GetCanvas and wm:GetCanvas()) or (wm.ScrollContainer and wm.ScrollContainer.Child)
end

local function Pin(i)
  local p = pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, layer)
  if p.SetFrameLevel and layer.GetFrameLevel then p:SetFrameLevel((layer:GetFrameLevel() or 1) + 2) end
  p.tex = p:CreateTexture(nil, "OVERLAY")
  p.tex:SetAllPoints(p)
  if not (p.tex.SetAtlas and pcall(p.tex.SetAtlas, p.tex, "Dungeon")) then p.tex:SetTexture("Interface\\Icons\\Spell_Arcane_PortalDarnassus") end
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.label:SetPoint("TOP", p, "BOTTOM", 0, -1)
  if p.label.SetShadowOffset then p.label:SetShadowOffset(1, -1) end
  p:SetScript("OnEnter", function(self)
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local list = { map = self.data.map, x = self.data.ex, y = self.data.ey, otherDoor = self.data.otherDoor }
    for i, d in ipairs(self.data.dungeons) do list[i] = d end
    for i, l in ipairs(RL.DungeonEntranceTip(list, self.data.continent)) do
      if i == 1 then GameTooltip:SetText(l.text, l.r, l.g, l.b) else GameTooltip:AddLine(l.text, l.r, l.g, l.b) end
    end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  p:SetScript("OnClick", function(self) RL.DungeonPinClick(self.data, IsShiftKeyDown and IsShiftKeyDown()) end)
  pins[i] = p
  return p
end

function RL.DungeonPinClick(data, shift)
  if not data then return end
  local d = data.dungeons[1]
  if shift then
    if RL.DungeonsCommand then RL.DungeonsCommand(d.name) end
    return
  end
  if RL.GoToPoint then RL.GoToPoint(data.map, data.ex, data.ey, "Entrance: " .. d.name) end
end

-- "Wailing Caverns" + gold "15-24", one pair per dungeon behind the door
function RL.DungeonPinLabel(data)
  local parts = {}
  for _, d in ipairs(data.dungeons) do parts[#parts + 1] = ("%s\n|cffffd100%d-%d|r"):format(d.name, d.min, d.max) end
  return table.concat(parts, "\n")
end

function RL.DungeonPinsRefresh(force)
  local wm, canvas = Canvas()
  if not (wm and canvas) then return end
  if not layer then
    layer = CreateFrame("Frame", "RouteLiteDungeonPinLayer", canvas)
    layer:SetAllPoints(canvas)
    if layer.SetFrameLevel and canvas.GetFrameLevel then layer:SetFrameLevel((canvas:GetFrameLevel() or 1) + 8) end
  end
  local map = wm.GetMapID and wm:GetMapID()
  local on = RL.DungeonPinsOn() and wm.IsShown and wm:IsShown() and map ~= nil
  local scaleKey = (canvas.GetEffectiveScale and math.floor((canvas:GetEffectiveScale() or 1) * 100)) or 0
  local same
  if on then same = RL.SameKey(keyVals, map, scaleKey, RL.LogVersion and RL.LogVersion() or 0)
  else same = RL.SameKey(keyVals, false) end
  if same and not force then return end
  for _, p in ipairs(pins) do p:Hide() end
  if not on then layer:Hide(); return end
  layer:Show()
  local w, h = canvas:GetWidth() or 0, canvas:GetHeight() or 0
  -- 0.43.9: the map not laid out yet (first opening): try again on the next check instead of remembering it as drawn
  if w <= 0 or h <= 0 then keyVals.n = nil; return end
  local list = RL.DungeonPinsFor(map)
  local labelled = {}
  for i, data in ipairs(list) do
    local p = Pin(i)
    p.data = data
    local size = RL.MapPinSize(canvas, data.continent and 16 or 28)
    p:SetSize(size, size)
    -- 0.43.9: a dungeon's name only once per map (Dire Maul has four doors); the other doors are the icon alone
    local fresh = false
    for _, d in ipairs(data.dungeons) do if not labelled[d] then fresh = true; labelled[d] = true end end
    data.otherDoor = not fresh
    local showLabel = not data.continent and fresh
    p.label:SetText(showLabel and RL.DungeonPinLabel(data) or "")
    p.label:SetShown(showLabel)
    if p.label.SetScale then
      local ps = RL.MapPinSize(canvas, 1)
      pcall(p.label.SetScale, p.label, ps > 0 and ps or 1)   -- the text keeps its size on screen, like the icon
    end
    p:ClearAllPoints()
    p:SetPoint("CENTER", layer, "TOPLEFT", data.x / 100 * w, -data.y / 100 * h)
    p:Show()
  end
end
function RL.DungeonPinFrames() return pins end
RL.MapWatchAdd(function() RL.DungeonPinsRefresh() end, 0.25)

-- ===== The dungeon's own map =====
local mapIds, scanned = {}, false
local function ScanMaps()
  if scanned then return end
  scanned = true
  if not (C_Map and C_Map.GetMapInfo) then return end
  local byName, wanted = {}, {}
  for _, d in ipairs(RL.DungeonCatalog or {}) do wanted[Norm(d.name)] = true; wanted[Norm(d.match)] = true end
  for id = 1, 3000 do
    local ok, info = pcall(C_Map.GetMapInfo, id)
    -- 0.43.9: matched by name and the game having map art for it, whatever its type (the way Dungeon Journal finds them)
    if ok and type(info) == "table" and info.name and info.mapType ~= 2 and info.mapType ~= 3 then
      local n = Norm(info.name)
      if not byName[n] and wanted[n] then
        local okL, layers = pcall(C_Map.GetMapArtLayers or function() end, id)
        if okL and type(layers) == "table" and layers[1] then byName[n] = id end
      end
    end
  end
  for _, d in ipairs(RL.DungeonCatalog or {}) do
    local k1, k2 = Norm(d.name), Norm(d.match)
    local id = byName[k1] or byName[k2]
    mapIds[d.name] = id
  end
end
function RL.DungeonMapReset() scanned = false; mapIds = {} end

function RL.DungeonMapID(d)
  if not d then return nil end
  ScanMaps()
  return mapIds[d.name]
end

-- the catalog dungeon whose map this is (or a floor of it)
function RL.DungeonForMap(map)
  if not map then return nil end
  ScanMaps()
  local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  for _, d in ipairs(RL.DungeonCatalog or {}) do
    local id = mapIds[d.name]
    if id == map then return d end
    if id and info and C_Map.GetMapGroupID then
      local okA, ga = pcall(C_Map.GetMapGroupID, id)
      local okB, gb = pcall(C_Map.GetMapGroupID, map)
      if okA and okB and ga and gb and ga == gb then return d end
    end
  end
  if info and info.name then
    local n = Norm(info.name)
    for _, d in ipairs(RL.DungeonCatalog or {}) do
      if n == Norm(d.name) or n == Norm(d.match) then return d end
    end
  end
end

-- opens the world map on the dungeon's map; false and a chat line when the game has none
-- 0.43.9: RouteLite's own dungeon map window (Forever's world map does not show dungeons)
function RL.DungeonMapOpen(d)
  if not d then return false end
  return RL.DungeonMapShow(d)
end

-- /rlite dmap check: why the open world map shows (or not) the dungeon entrances
function RL.DungeonPinsCheck()
  local wm, canvas = Canvas()
  local P = RL.Print
  if not wm then P("Map check: no world map frame."); return end
  local map = wm.GetMapID and wm:GetMapID()
  local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  P(("Map check: world map %s, map %s (%s, type %s), entrances setting %s."):format(wm:IsShown() and "open" or "closed",
    tostring(map), info and info.name or "?", info and tostring(info.mapType) or "?", RL.DungeonPinsOn() and "on" or "off"))
  local list = map and RL.DungeonPinsFor(map) or {}
  local names = {}
  for _, p in ipairs(list) do for _, d in ipairs(p.dungeons) do names[#names + 1] = d.name end end
  P(("  entrances on this map: %d (%s)"):format(#list, table.concat(names, ", ")))
  local shown = 0
  for _, p in ipairs(pins) do if p:IsShown() then shown = shown + 1 end end
  P(("  icons drawn: %d, layer %s, map size %d x %d"):format(shown, layer and (layer:IsShown() and "shown" or "hidden") or "not made",
    canvas and canvas:GetWidth() or 0, canvas and canvas:GetHeight() or 0))
  if shown < #list then RL.DungeonPinsRefresh(true); P("  redrawn now.") end
end

function RL.DungeonMapCommand(arg)
  arg = (arg or ""):lower()
  if arg == "check" then return RL.DungeonPinsCheck() end
  if arg == "overlay" then return RL.DungeonOverlayToggle() end
  local d
  if arg == "" then d = RL.CurrentDungeon and RL.CurrentDungeon()
  else
    for _, c in ipairs(RL.DungeonCatalog or {}) do if c.name:lower():find(arg, 1, true) then d = c; break end end
  end
  if not d then RL.Print("/rlite dmap NAME: opens the map of a dungeon (inside one, /rlite dmap alone)."); return end
  return RL.DungeonMapOpen(d)
end

-- inside a dungeon, opening the world map draws the dungeon map over it (0.47.5: an overlay, no more extra window)
function RL.DungeonMapOnShow()
  if RL.DungeonOverlayUpdate then RL.DungeonOverlayUpdate(true) end
end
do
  local hooked
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LOGIN"); ev:RegisterEvent("ADDON_LOADED")
  ev:SetScript("OnEvent", function()
    local wm = rawget(_G, "WorldMapFrame")
    if type(wm) == "table" and wm.HookScript and hooked ~= wm then
      hooked = wm
      pcall(wm.HookScript, wm, "OnShow", function()
        if C_Timer and C_Timer.After then C_Timer.After(0, RL.DungeonMapOnShow) else RL.DungeonMapOnShow() end
      end)
    end
  end)
end

-- ===== The dungeon box (MapInfo.lua shows it on a dungeon's map) =====
-- the bosses your log quests need: { [npc id] = true }, from what each quest has you kill or loot
local function NeededBosses(quests)
  local need = {}
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Quest) then return need end
  for _, q in ipairs(quests) do
    local ok, obj = pcall(lib.Quest.objectives, q.id)
    if ok and type(obj) == "table" then
      for _, o in ipairs(type(obj[1]) == "table" and obj[1] or {}) do if type(o) == "table" and o[1] then need[o[1]] = true end end
      for _, o in ipairs(type(obj[3]) == "table" and obj[3] or {}) do
        local item = type(o) == "table" and o[1]
        if item and lib.Item and lib.Item.npcDrops then
          local okD, drops = pcall(lib.Item.npcDrops, item)
          for _, n in ipairs(okD and type(drops) == "table" and drops or {}) do need[n] = true end
        end
      end
    end
  end
  return need
end
RL.DungeonNeededBosses = NeededBosses

-- the lines of the box: { { text } }
function RL.DungeonBoxLines(d)
  local out = {}
  local word, col = RL.DungeonLevelWord(d)
  out[#out + 1] = { text = ("|cffffd100%s|r  |cff9d9d9d%d-%d|r  %s(%s)|r"):format(d.name, d.min, d.max, col, word) }
  local mine = RL.DungeonLogQuests and RL.DungeonLogQuests(d) or {}
  if #mine > 0 then
    out[#out + 1] = { text = ("|cff66ccffYour quests here: %d|r"):format(#mine) }
    for i, q in ipairs(mine) do
      if i > 4 then out[#out + 1] = { text = ("|cff9d9d9d  and %d more|r"):format(#mine - 4) }; break end
      local o = q.complete and "|cff40ff40done|r" or (Objective(q) or "")
      out[#out + 1] = { text = ("  %s  |cffcccccc%s|r"):format(q.title or "?", o) }
    end
  end
  local st = RL.DungeonStats and RL.DungeonStats(d)
  if st and st.ok > 0 then out[#out + 1] = { text = ("|cff40ff40%d more to pick up for it|r"):format(st.ok) } end
  local bosses = RL.DungeonBosses(d)
  if #bosses > 0 then
    local need = NeededBosses(mine)
    local parts = {}
    for _, b in ipairs(bosses) do parts[#parts + 1] = need[b.id] and ("|cffff8040" .. b.name .. "*|r") or b.name end
    -- a few names per line (the box does not wrap)
    local line, n = "|cff9d9d9dBosses:|r ", 0
    for i, p in ipairs(parts) do
      local plain = p:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      if n > 0 and n + #plain > 34 then out[#out + 1] = { text = line }; line, n = "  ", 0 end
      line = line .. p .. (i < #parts and ", " or "")
      n = n + #plain + 2
    end
    out[#out + 1] = { text = line }
    if next(need) then out[#out + 1] = { text = "|cff9d9d9d* needed by a quest in your log|r" } end
  end
  return out
end

-- ===== The dungeon map window (0.43.9) =====
-- Forever's world map does not show dungeon maps, so RouteLite draws one in a window of its own, from the game's own
-- map tiles (Data/DungeonMaps.lua names them; a dungeon not listed there is drawn from the game's map art when the
-- game has it). On it: where you enter, the bosses (numbered in order; the ones your quests need in orange) and the
-- quest NPCs inside. Positions: Dungeon Journal by Exehn, used with the author's permission. Beside the map: your quests there
-- and the list of bosses. Tabs: one per wing and floor.
local MW, MH = 600, 400          -- the map, on screen (1002 x 668 in the game's tiles)
local SIDE = 210
local win

-- the Data/DungeonMaps.lua entry of a catalog dungeon: a list of wings
function RL.DungeonMapData(d)
  local M = RL.DATA and RL.DATA.DMAPS
  if not (M and d) then return nil end
  if M[d.name] then return M[d.name] end
  local k1, k2 = Norm(d.name), Norm(d.match)
  for name, v in pairs(M) do
    local n = Norm(name)
    if n == k1 or n == k2 then return v end
  end
end

-- the pages of the window: { { wing, floor = { floor, map, tiles } or nil, label } }
function RL.DungeonMapPages(d)
  local pages = {}
  local data = RL.DungeonMapData(d)
  for _, w in ipairs(data or {}) do
    if #w.floors == 0 then
      pages[#pages + 1] = { wing = w, label = w.wing ~= "" and w.wing or "Map" }
    else
      for _, f in ipairs(w.floors) do
        local label = w.wing ~= "" and w.wing or "Floor"
        if #w.floors > 1 then label = label .. " " .. f.floor end
        if f.label and f.label ~= "" then label = f.label:gsub("^Depths of the ", ""):gsub("^Depths of ", "") end
        pages[#pages + 1] = { wing = w, floor = f, label = label }
      end
    end
  end
  -- not in the data: the game's own map art, when it has some
  if #pages == 0 then
    local id = RL.DungeonMapID(d)
    if id then pages[1] = { wing = { wing = "", floors = {}, bosses = {}, turnins = {} }, floor = { floor = 1, map = id }, label = "Map", art = true } end
  end
  return pages
end

-- the textures of a page: { { file, x, y, w, h } } on a MW x MH map
function RL.DungeonMapTiles(page)
  local out = {}
  local f = page and page.floor
  if not f then return out end
  -- 0.47: a floor that only exists as Dungeon Journal's own picture (Media\DJ), the part in use stretched on the map
  if f.image then
    out[1] = { file = "Interface\\AddOns\\RouteLite\\Media\\DJ\\" .. f.image, x = 0, y = 0, w = MW, h = MH,
               coords = { 0, f.right or 1, 0, f.bottom or 1 } }
    return out
  end
  if f.tiles then
    local ts = MW * 256 / 1002
    for i = 1, 12 do
      local c, r = (i - 1) % 4, math.floor((i - 1) / 4)
      out[#out + 1] = { file = f.tiles .. i, x = c * ts, y = r * ts, w = ts, h = ts }
    end
    return out
  end
  -- the game's map art: its tiles, laid out by its own layer size
  if f.map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures then
    local ok, layers = pcall(C_Map.GetMapArtLayers, f.map)
    local L = ok and type(layers) == "table" and layers[1]
    local okT, tex = pcall(C_Map.GetMapArtLayerTextures, f.map, 1)
    if L and okT and type(tex) == "table" and (L.tileWidth or 0) > 0 and (L.layerWidth or 0) > 0 then
      local cols = math.ceil(L.layerWidth / L.tileWidth)
      local sx, sy = MW / L.layerWidth, MH / L.layerHeight
      for i, file in ipairs(tex) do
        local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
        out[#out + 1] = { file = file, x = c * L.tileWidth * sx, y = r * L.tileHeight * sy, w = L.tileWidth * sx, h = L.tileHeight * sy }
      end
    end
  end
  return out
end

-- the names of the bosses your log quests need (lower case)
local function NeededNames(d)
  local out = {}
  local lib = RL.Lib and RL.Lib()
  for id in pairs(NeededBosses(RL.DungeonLogQuests and RL.DungeonLogQuests(d) or {})) do
    local ok, n = pcall(lib and lib.Npc and lib.Npc.name or function() end, id)
    if ok and type(n) == "string" then out[n:lower()] = true end
  end
  return out
end
RL.DungeonNeededNames = NeededNames

-- what goes on a page: { { kind = "boss" / "entrance" / "turnin", n, name, x, y, need } }
function RL.DungeonMapMarks(d, page)
  local out = {}
  if not (page and page.floor and page.wing) then return out end
  local fl = page.floor.floor or 1
  local need = NeededNames(d)
  local e = page.wing.entrance
  if e and e[1] == fl then out[#out + 1] = { kind = "entrance", name = "Entrance", x = e[2], y = e[3] } end
  for i, b in ipairs(page.wing.bosses or {}) do
    if b[2] == fl then out[#out + 1] = { kind = "boss", n = i, name = b[1], x = b[3], y = b[4], need = need[b[1]:lower()] or false } end
  end
  for _, t in ipairs(page.wing.turnins or {}) do
    if t[2] == fl then out[#out + 1] = { kind = "turnin", name = t[1], x = t[3], y = t[4] } end
  end
  return out
end

-- the side panel's lines: { text }
function RL.DungeonMapSideLines(d, page)
  local out = {}
  local word, col = RL.DungeonLevelWord(d)
  out[#out + 1] = ("|cffffd100%s|r  |cff9d9d9d%d-%d|r"):format(d.name, d.min, d.max)
  out[#out + 1] = col .. word .. "|r"
  local mine = RL.DungeonLogQuests and RL.DungeonLogQuests(d) or {}
  out[#out + 1] = " "
  if #mine == 0 then out[#out + 1] = "|cff9d9d9dNo quest for it in your log|r"
  else
    out[#out + 1] = ("|cff66ccffYour quests here (%d)|r"):format(#mine)
    for i, q in ipairs(mine) do
      if i > 6 then out[#out + 1] = ("|cff9d9d9d  and %d more|r"):format(#mine - 6); break end
      out[#out + 1] = q.title or "?"
      out[#out + 1] = "  |cffcccccc" .. (q.complete and "|cff40ff40done" or (Objective(q) or "")) .. "|r"
    end
  end
  local st = RL.DungeonStats and RL.DungeonStats(d)
  if st and st.ok > 0 then out[#out + 1] = ("|cff40ff40%d more to pick up for it|r"):format(st.ok) end
  local wing = page and page.wing
  if wing and #(wing.bosses or {}) > 0 then
    local need = NeededNames(d)
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100Bosses|r" .. (wing.wing ~= "" and (" |cff9d9d9d(" .. wing.wing .. ")|r") or "")
    for i, b in ipairs(wing.bosses) do
      out[#out + 1] = ("%d. %s%s|r"):format(i, need[b[1]:lower()] and "|cffff8040" or "|cffffffff", b[1])
    end
  end
  if page and not page.floor then
    out[#out + 1] = " "
    out[#out + 1] = "|cff9d9d9dThe game has no map picture for this dungeon.|r"
  end
  return out
end

-- 0.47.5: two views share this code: the window (/rlite dmap, the dungeon list) and the overlay drawn on the world map
-- inside a dungeon. Both are the same layout; the overlay is see-through and scaled to fit the world map.
local ov
local function Build(parent, name, overlay)
  local v = CreateFrame("Frame", name, parent, "BackdropTemplate")
  v:SetSize(MW + SIDE + 24, MH + 58)
  v:SetPoint("CENTER")
  if overlay then
    v.bg = v:CreateTexture(nil, "BACKGROUND"); v.bg:SetAllPoints(v); v.bg:SetColorTexture(0, 0, 0, 0.35)
    v.overlay = true
  else
    v:SetFrameStrata("DIALOG")
    if RL.PanelBind then RL.PanelBind("dungeonmap", v) end
    if RL.Style then RL.Style(v, 0.95) end
  end
  v.title = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  v.title:SetPoint("TOPLEFT", 10, -8)
  v.tabs = {}
  v.map = CreateFrame("Frame", nil, v)
  v.map:SetSize(MW, MH); v.map:SetPoint("TOPLEFT", 8, -50)
  if v.map.SetClipsChildren then v.map:SetClipsChildren(true) end
  v.map.bg = v.map:CreateTexture(nil, "BACKGROUND")
  v.map.bg:SetAllPoints(v.map); v.map.bg:SetColorTexture(0, 0, 0, 0.6)
  v.map.none = v.map:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  v.map.none:SetPoint("CENTER"); v.map.none:SetText("No map picture for this dungeon: its bosses are listed on the right.")
  v.tiles, v.marks = {}, {}
  v.side = {}
  for i = 1, 26 do
    local fs = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", v, "TOPLEFT", MW + 16, -30 - (i - 1) * 14)
    fs:SetWidth(SIDE - 4); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    v.side[i] = fs
  end
  v:Hide()
  return v
end

local function Mark(v, i)
  local m = v.marks[i]
  if m then return m end
  m = CreateFrame("Button", nil, v.map)
  m:SetSize(20, 20)
  m.bg = m:CreateTexture(nil, "ARTWORK"); m.bg:SetAllPoints(m)
  m.bg:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
  m.text = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); m.text:SetPoint("CENTER")
  m:SetScript("OnEnter", function(self)
    local k = self.mark
    if not (k and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if k.kind == "boss" then
      GameTooltip:SetText(("%d. %s"):format(k.n, k.name), 1, 0.82, 0)
      if k.need then GameTooltip:AddLine("A quest in your log needs this boss", 1, 0.5, 0.25) end
    elseif k.kind == "turnin" then
      GameTooltip:SetText(k.name, 1, 0.82, 0); GameTooltip:AddLine("Quest NPC inside", 1, 1, 1)
    else
      GameTooltip:SetText("Entrance", 0.25, 1, 0.25); GameTooltip:AddLine("You come in here", 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  v.marks[i] = m
  return m
end

local function Refresh(win)
  if not (win and win:IsShown() and win.dungeon) then return end
  local d = win.dungeon
  local pages = RL.DungeonMapPages(d)
  win.page = math.min(win.page or 1, math.max(1, #pages))
  local page = pages[win.page]
  win.title:SetText(d.name .. (win.overlay and "  |cff9d9d9d(RouteLite map)|r" or "  |cff9d9d9d(map)|r"))
  -- tabs
  for _, t in ipairs(win.tabs) do t:Hide() end
  local x = 8
  for i, p in ipairs(pages) do
    local t = win.tabs[i]
    if not t then
      t = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
      t:SetScript("OnClick", function(self) win.page = self.index; Refresh(win) end)
      win.tabs[i] = t
    end
    t.index = i
    local w = math.max(56, #p.label * 7 + 16)
    t:SetSize(w, 18); t:ClearAllPoints(); t:SetPoint("TOPLEFT", win, "TOPLEFT", x, -28); t:SetText(p.label)
    if t.SetEnabled then t:SetEnabled(i ~= win.page) end
    t:SetShown(#pages > 1)
    x = x + w + 4
  end
  -- the map
  for _, t in ipairs(win.tiles) do t:Hide() end
  local tiles = RL.DungeonMapTiles(page)
  for i, tl in ipairs(tiles) do
    local t = win.tiles[i]
    if not t then t = win.map:CreateTexture(nil, "BORDER"); win.tiles[i] = t end
    t:SetTexture(tl.file); t:SetSize(tl.w, tl.h); t:ClearAllPoints()
    local c = tl.coords or { 0, 1, 0, 1 }
    t:SetTexCoord(c[1], c[2], c[3], c[4])
    t:SetPoint("TOPLEFT", win.map, "TOPLEFT", tl.x, -tl.y); t:Show()
  end
  win.map.none:SetShown(#tiles == 0)
  -- the marks
  for _, m in ipairs(win.marks) do m:Hide() end
  for i, k in ipairs(#tiles > 0 and RL.DungeonMapMarks(d, page) or {}) do
    local m = Mark(win, i)
    m.mark = k
    if k.kind == "boss" then
      m:SetSize(20, 20); m.text:SetText(tostring(k.n))
      if k.need then m.bg:SetVertexColor(1, 0.45, 0.1, 0.95) else m.bg:SetVertexColor(0.55, 0.05, 0.05, 0.95) end
    elseif k.kind == "turnin" then
      m:SetSize(18, 18); m.text:SetText("?"); m.bg:SetVertexColor(0.85, 0.7, 0.05, 0.95)
    else
      m:SetSize(22, 22); m.text:SetText("In"); m.bg:SetVertexColor(0.1, 0.6, 0.1, 0.95)
    end
    m:ClearAllPoints(); m:SetPoint("CENTER", win.map, "TOPLEFT", k.x * MW, -k.y * MH); m:Show()
  end
  -- beside it
  local lines = RL.DungeonMapSideLines(d, page)
  for i, fs in ipairs(win.side) do fs:SetText(lines[i] or "") end
end

function RL.DungeonMapWindowRefresh() Refresh(win); Refresh(ov) end

function RL.DungeonMapWindow() return win end

-- opens the window on a dungeon (inside one, the floor list starts at the first)
function RL.DungeonMapShow(d)
  if not d then return false end
  if not win then win = Build(UIParent, "RouteLiteDungeonMap") end
  if win.dungeon ~= d then win.page = 1 end
  win.dungeon = d
  win:Show()
  Refresh(win)
  return true
end

-- ===== 0.47.5: the overlay on the world map =====
-- Inside a dungeon, M shows the RouteLite dungeon map drawn over the world map, in its frame: it moves and closes with
-- it. The "RouteLite" button in the map's corner hides it to see the game's own map under it (remembered).
local toggle, back
local peek = false          -- right-click: the game's map for this time only (back next time you open the map)
function RL.DungeonOverlayOn() return not (RouteLiteDB and RouteLiteDB.dungeonOverlay == false) end

local function Container(wm) return wm.ScrollContainer or wm end

local function Fit(v, c)
  local cw, ch = c.GetWidth and c:GetWidth() or 0, c.GetHeight and c:GetHeight() or 0
  if cw <= 0 or ch <= 0 then return end
  local s = math.min(cw / (MW + SIDE + 24), ch / (MH + 58))
  if s > 0 and v.SetScale then v:SetScale(s) end
end

local function ToggleText()
  if not toggle then return end
  toggle:SetText(RL.DungeonOverlayOn() and "RouteLite: on" or "RouteLite: off")
end

local function BuildToggle(c)
  toggle = CreateFrame("Button", "RouteLiteDungeonOverlayButton", c, "UIPanelButtonTemplate")
  toggle:SetSize(110, 20)
  toggle:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 8, 8)   -- clear of the game's own map buttons (floors, filters)
  toggle:SetScript("OnClick", function() RL.DungeonOverlayToggle() end)
  toggle:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("RouteLite dungeon map", 1, 0.82, 0)
    GameTooltip:AddLine("Click to show or hide it over the game's own map.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  toggle:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- 0.47.5: a solid sheet over the whole map area, above everything the map shows (its pins, other addons' icons),
-- so nothing of the game's map shows around or through the RouteLite map
local function Raise(c)
  if not (back and back:IsShown()) then return end
  local top = (c.GetFrameLevel and c:GetFrameLevel()) or 1
  local function Scan(f, depth)
    if depth > 3 or not (f and f.GetChildren) then return end
    for _, k in ipairs({ f:GetChildren() }) do
      if k ~= back and k ~= toggle and k.GetFrameLevel then
        local ok, l = pcall(k.GetFrameLevel, k)
        if ok and type(l) == "number" and l > top then top = l end
        Scan(k, depth + 1)
      end
    end
  end
  pcall(Scan, c, 1)
  local lvl = math.min(top + 20, 9000)
  back:SetFrameLevel(lvl)
  if ov then ov:SetFrameLevel(lvl + 1) end
  if toggle then toggle:SetFrameLevel(lvl + 40) end
end

local function BuildBack(c)
  back = CreateFrame("Frame", "RouteLiteDungeonOverlayBack", c)
  back:SetAllPoints(c)
  back.bg = back:CreateTexture(nil, "BACKGROUND"); back.bg:SetAllPoints(back)
  back.bg:SetColorTexture(0.05, 0.04, 0.03, 1)
  back:EnableMouse(true)               -- the game's map under it does not take your clicks
  back:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then peek = true; RL.DungeonOverlayUpdate() end
  end)
  back:Hide()
end

function RL.DungeonOverlayUpdate(force)
  local wm = rawget(_G, "WorldMapFrame")
  local open = type(wm) == "table" and wm.IsShown and wm:IsShown()
  local d = open and (not RL.DungeonModeEnabled or RL.DungeonModeEnabled()) and RL.CurrentDungeon and RL.CurrentDungeon() or nil
  if not open then peek = false end
  if not d then
    if back then back:Hide() end
    if ov then ov:Hide() end
    if toggle then toggle:Hide() end
    return
  end
  local c = Container(wm)
  if not toggle then BuildToggle(c) end
  if not back then BuildBack(c) end
  if not ov then ov = Build(back, "RouteLiteDungeonOverlay", true) end
  ToggleText(); toggle:Show()
  if not RL.DungeonOverlayOn() or peek then back:Hide(); ov:Hide(); return end
  if ov.dungeon ~= d then ov.page = 1; force = true end
  ov.dungeon = d
  if not back:IsShown() then back:Show(); force = true end
  if not ov:IsShown() then ov:Show(); force = true end
  Fit(ov, c)
  if force then
    Refresh(ov); Raise(c)
    -- the map adds its pins a moment after it opens: go on top again then
    if C_Timer and C_Timer.After then
      for _, t in ipairs({ 0.1, 0.5, 1.5 }) do C_Timer.After(t, function() Raise(c) end) end
    end
  end
end

function RL.DungeonOverlayToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.dungeonOverlay = not RL.DungeonOverlayOn()
  peek = false
  RL.DungeonOverlayUpdate(true)
  if RL.MapBoxRefresh then RL.MapBoxRefresh(true) end
  if RL.Print then RL.Print("Dungeon map over the world map: " .. (RL.DungeonOverlayOn() and "on" or "off (the game's map shows)")) end
end
function RL.DungeonOverlayShown() return (back and back:IsShown() and ov and ov:IsShown()) and true or false end
function RL.DungeonOverlay() return ov end
function RL.DungeonOverlayButton() return toggle end

-- entering or leaving a dungeon with the map open, or the map resized
if RL.MapWatchAdd then RL.MapWatchAdd(function() RL.DungeonOverlayUpdate() end, 0.5) end
