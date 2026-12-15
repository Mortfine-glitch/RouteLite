-- Arrow: points to the next stop of the planned route (pick up, objective, turn in), like a GPS.
-- With the route turned off it points to the closest available quest giver instead. Either way it only considers
-- what the "Available Now" list shows, so it follows the same Subzone / Zone setting.
local _, RL = ...

local arrow, target
local skipped = {}
local pinWatch = nil        -- 0.47.8: the map pin of a quest line you clicked: { map, x, y, watch }; it outlives the arrow
local manual = nil          -- a waypoint you set yourself: the arrow follows it instead of the route until you reach it
local dims = {}
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local TWO_PI = 2 * math.pi
-- RouteLite's own arrow (Media\Arrow.tga): drawn for this addon at 128 x 128 and shown smaller, so it stays sharp at any
-- size, in the gold of the minimap's arrow. The minimap's own arrow (a small file with a wide transparent margin, which
-- has to be blown up and then looks blurry) and the older rotating one remain, by /rlite arrow texture, and as fallbacks
-- if a client cannot read the file. /rlite arrow size N sets the size by hand.
local DEFAULT_TEXTURE = "Interface\\AddOns\\RouteLite\\Media\\Arrow"
local FALLBACKS = { "Interface\\Minimap\\MinimapArrow", "Interface\\Minimap\\ROTATING-MINIMAPARROW" }
local TEXTURE_SIZE = { ["interface\\addons\\routelite\\media\\arrow"] = 40, ["interface\\minimap\\minimaparrow"] = 76 }
local OTHER_SIZE = 44
local acc = 0

local function Enabled() return not (RouteLiteDB and RouteLiteDB.arrow == false) end

-- World position (yards) of a map point, used only to measure the real width and height of a map.
local function WorldXY(map, x, y)
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local ok, _, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if ok and pos then
      if pos.GetXY then return pos:GetXY() end
      return pos.x, pos.y
    end
  end
end

-- Map width and height in yards. Maps are not square, so map percentages cannot be compared directly.
local function MapSize(map)
  local d = dims[map]
  if not d then
    local x0, y0 = WorldXY(map, 0, 0)
    local x1, y1 = WorldXY(map, 1, 0)
    local x2, y2 = WorldXY(map, 0, 1)
    local w, h
    if x0 and x1 and x2 then
      w = ((x1 - x0) ^ 2 + (y1 - y0) ^ 2) ^ 0.5
      h = ((x2 - x0) ^ 2 + (y2 - y0) ^ 2) ^ 0.5
    end
    if w and h and w > 0 and h > 0 then d = { w, h } else d = { 1500, 1000 } end   -- fallback: 3:2 map
    dims[map] = d
  end
  return d[1], d[2]
end

RL.MapSizeYards = function(map) return MapSize(map) end   -- 0.55.6: the minimap pins measure with it too

local function PlayerPos(map)
  if not map then return nil end           -- 0.43.3: inside an instance there is no map (it was called with nil)
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if pos then return pos:GetXY() end
end

-- Closest quest-giver NPC among the available quests (quests of the same NPC are grouped).
local function PickTarget()
  if not RL.AvailGather then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  if not map then return nil end
  local px, py = PlayerPos(map)
  local w, h = MapSize(map)
  local groups, best = {}, nil
  for _, it in ipairs(RL.AvailGather("now")) do
    if it.st == "ok" and not it.hard then
      local e = it.e
      local key = (e.npc or "?") .. "|" .. ("%.1f,%.1f"):format(e.x, e.y)
      if not skipped[key] then
        local g = groups[key]
        if not g then
          local d = px and ((((e.x / 100 - px) * w) ^ 2 + ((e.y / 100 - py) * h) ^ 2) ^ 0.5) or e.dist
          g = { key = key, npc = e.npc, x = e.x, y = e.y, map = e.map, dist = d, count = 0, first = e, xp = 0 }
          groups[key] = g
        end
        g.count = g.count + 1
        g.xp = g.xp + (RL.AvailQuestXP and RL.AvailQuestXP(e) or 0)
      end
    end
  end
  for _, g in pairs(groups) do
    if not best or g.dist < best.dist then best = g end
  end
  if best then
    best.kind = "available"
    best.l1 = best.npc or "Quest giver"
    best.l2 = best.count > 1 and ("(%d quests)"):format(best.count) or ((RL.AvailQuestName and RL.AvailQuestName(best.first) or "") .. ((best.first and RL.ChainTag) and RL.ChainTag(best.first.id) or ""))
  end
  return best
end

-- A waypoint set by hand (from RouteLite or on the map). It only counts on the map it was set on.
local function ManualTarget()
  if not manual then return nil end
  if manual.map ~= C_Map.GetBestMapForUnit("player") then
    -- you picked something in another zone: the arrow says where, and the map pin leads you there
    local zone = RL.MapName and RL.MapName(manual.map) or nil
    return { key = "manual", kind = "waypoint", travel = true, manual = true, map = manual.map,
             x = manual.x, y = manual.y,
             l1 = manual.l1 or "Your waypoint", l2 = zone and ("in " .. zone) or "another zone" }
  end
  return { key = "manual", kind = "waypoint", l1 = manual.l1 or "Your waypoint", l2 = manual.l2,
           x = manual.x, y = manual.y, map = manual.map, manual = true }
end

-- ===== Dead: the way back =====
-- As a ghost the arrow leads to your corpse, or (option) to the closest spirit healer of the map you are on. The spirit
-- healers come from QuestieDB through the Places search (category "spirit").
local function IsGhost() return (UnitIsGhost and UnitIsGhost("player")) and true or false end
function RL.GhostMode() return (RouteLiteDB and RouteLiteDB.ghostTarget == "healer") and "healer" or "corpse" end
function RL.GhostModeToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.ghostTarget = (RL.GhostMode() == "healer") and "corpse" or "healer"
  RL.ArrowRetarget()
end

local function CorpseSpot(map)
  if not (map and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return nil end
  local ok, p = pcall(C_DeathInfo.GetCorpseMapPosition, map)
  if not (ok and type(p) == "table") then return nil end
  local x, y
  if p.GetXY then x, y = p:GetXY() else x, y = p.x, p.y end
  if not (x and y) or (x == 0 and y == 0) then return nil end
  return { map = map, x = x * 100, y = y * 100 }
end

local healerWaiting = false
local function HealerSpot(map)
  if not (map and RL.PlacesNearest) then return nil end
  local list = RL.PlacesNearest("spirit")
  if list == nil and RL.PlacesEnsure then
    -- the search runs once per session, a little at a time: the arrow updates when it is over
    local done = RL.PlacesEnsure(function() if healerWaiting then healerWaiting = false; RL.ArrowRetarget() end end)
    if done then list = RL.PlacesNearest("spirit") else healerWaiting = true end
  end
  if list == nil then return nil end
  for _, e in ipairs(list) do if e.map == map then return e end end      -- closest first
end

local function GhostTarget()
  if not IsGhost() then return nil end
  local map = C_Map.GetBestMapForUnit("player")
  if RL.GhostMode() == "healer" then
    local h = HealerSpot(map)
    if h then
      return { key = "ghost", kind = "talk", ghost = true, l1 = "Spirit Healer", l2 = "Come back to life here (resurrection sickness)",
               x = h.x, y = h.y, map = h.map }
    end
  end
  local c = CorpseSpot(map)
  if c then
    return { key = "ghost", kind = "talk", ghost = true, l1 = "Your corpse", l2 = "Get close to it, then Resurrect",
             x = c.x, y = c.y, map = c.map }
  end
  return { key = "ghost", ghost = true, travel = true, l1 = "Your corpse is on another map", l2 = "The world map shows where",
           note = "|cff9d9d9dRun back to it|r" }
end
RL.ArrowGhostTarget = GhostTarget

-- ===== In flight: the countdown =====
local function FlightTarget()
  local f = RL.FlightNow and RL.FlightNow()
  if not (f and f.boarded) then return nil end
  return { key = "flight", travel = true, flight = true, l1 = "Flying to " .. tostring(f.to), l2 = "from " .. tostring(f.from) }
end

local function Clock(sec)
  sec = math.max(0, math.floor((sec or 0) + 0.5))
  return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end
RL.Clock = RL.Clock or Clock

local function JourneyOnly()
  if RL.JourneyActive and RL.JourneyActive() then return RL.JourneyTarget() end
end

-- Next stop of the planned route
local function RouteTarget()
  if RL.JourneyActive and RL.JourneyActive() then return RL.JourneyTarget() end   -- a trip is planned: show the next travel step
  if not (RL.RouteEnabled and RL.RouteEnabled() and RL.RouteFirstLeg) then return nil end
  local leg = RL.RouteFirstLeg()
  if not leg or leg.map ~= C_Map.GetBestMapForUnit("player") then return nil end
  return { key = leg.key, kind = leg.kind, l1 = leg.l1, l2 = leg.l2, x = leg.x, y = leg.y, map = leg.map,
    dist = leg.dist, xp = leg.xp, route = true }
end

-- The window is as tall as its three lines need, never less than its old height
-- 0.43.5: the arrow updates 20 times a second; a text, a colour or the height is only handed to the game when it
-- changed (the rotation still turns every update). The height is checked again every second anyway (a font change).
local changed, fitAge = true, 0
local function Set(fs, t)
  if fs._rlText ~= t then fs._rlText = t; fs:SetText(t); changed = true end
end
local function Tint(r, g, b)
  local k = ("%.3f,%.3f,%.3f"):format(r, g, b)
  if arrow._rlTint ~= k then arrow._rlTint = k; arrow.tex:SetVertexColor(r, g, b) end
end
-- 0.45: the skin colours the arrow (white with the colour skins)
function RL.ArrowSkinChanged()
  if not arrow then return end
  arrow._rlTint = nil
  if RL.ArrowApplyTexture then RL.ArrowApplyTexture() end
end
local function ArrowFit()
  if not arrow then return end
  fitAge = fitAge + 1
  if not changed and fitAge < 20 then return end
  changed, fitAge = false, 0
  if arrow.card then        -- 0.57 floating look: the frame fits the lines under the arrow, the hover card its own
    arrow:SetHeight(math.max(92, 56 + arrow.dist:GetStringHeight() + 1 + arrow.name:GetStringHeight() + 4))
    local h = 12 + arrow.quest:GetStringHeight() + 2 + arrow.xp:GetStringHeight() + 30
    arrow.card:SetHeight(math.max(52, h))
    return
  end
  local h = 16 + arrow.name:GetStringHeight() + 2 + arrow.quest:GetStringHeight() + 2 + arrow.dist:GetStringHeight() + 26
  arrow:SetHeight(math.max(76, h))
end

local function Update()
  if not (arrow and target) then return end
  if target.travel then
    Set(arrow.name, (RL.IconText and (RL.IconText("talk", 14) .. " ") or "") .. (target.l1 or "Travel"))
    Set(arrow.quest, target.l2 or "")
    local note = target.note or "|cff9d9d9dFollow the map waypoint|r"
    if target.flight then
      local f = RL.FlightNow and RL.FlightNow()
      if not (f and f.boarded) then RL.ArrowRetarget(); return end
      if f.left then note = ("|cff40ff40%s left|r |cff9d9d9d(of %s)|r"):format(Clock(f.left), Clock(f.total))
      else note = ("|cffffd100Timing this flight: %s|r"):format(Clock(f.elapsed)) end
    end
    Set(arrow.dist, note)
    if arrow.xp then Set(arrow.xp, "") end
    Tint(0.5, 0.5, 0.5)
    ArrowFit()
    return
  end
  local map = C_Map.GetBestMapForUnit("player")
  if map ~= target.map then RL.ArrowRetarget(); return end
  local icon = RL.IconText and (RL.IconText(target.kind or "available", 14) .. " ") or ""
  Set(arrow.name, icon .. (target.l1 or "Quest giver"))
  Set(arrow.quest, target.l2 or "")
  local px, py = PlayerPos(map)
  if not px then Set(arrow.dist, "--"); return end
  local w, h = MapSize(map)
  local dx, dy = (target.x / 100 - px) * w, (target.y / 100 - py) * h
  local dist = (dx * dx + dy * dy) ^ 0.5
  local near = dist < 10
  if near and target.manual then          -- you got there: the arrow goes back to the route
    local name = target.l1
    -- 0.47.8: a plain pin goes with the arrow; a quest line's pin stays until that objective or quest is done
    if manual and not manual.watch and RL.ArrowDropPin then RL.ArrowDropPin(manual) end
    manual = nil
    if RL.Print then RL.Print(("Arrived: %s."):format((name or "your waypoint"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
    RL.ArrowRetarget()
    return
  end
  local where = near and "|cff40ff40You are here|r" or ("%d yd"):format(math.floor(dist + 0.5))
  local xpText = (target.xp and target.xp > 0 and RL.XPText) and RL.XPText(target.xp) or nil
  if arrow.xp then                 -- 0.57 floating look: the distance alone under the arrow, the XP on the hover card
    Set(arrow.xp, xpText or "")
  elseif xpText then
    where = where .. "   " .. xpText
  end
  Set(arrow.dist, where)
  local sc = RL.SkinArrowColor and RL.SkinArrowColor()
  if near then Tint(0.3, 1, 0.3) elseif sc then Tint(sc[1], sc[2], sc[3]) else Tint(1, 1, 1) end
  ArrowFit()
  -- Bearing is measured clockwise from north; the player's facing is counter-clockwise, hence the minus signs.
  local facing = GetPlayerFacing and GetPlayerFacing()
  if facing then arrow.tex:SetRotation((-atan2(dx, -dy) - facing) % TWO_PI) end
end

function RL.ArrowRetarget()
  if not arrow then return end
  if not Enabled() then target = nil; arrow:Hide(); return end
  -- Your own click comes first. ManualTarget only answers for the map you are on, so a trip to another zone still
  -- guides you there; but a quest you clicked here and now always wins over the guide's route.
  -- in flight, the countdown; dead, the way back to life; then your own click, a trip, the route
  target = FlightTarget() or GhostTarget() or ManualTarget() or JourneyOnly() or RouteTarget() or PickTarget()
  if target then arrow:Show() else arrow:Hide() end
  Update()
end

-- Skip: with the route, drop the whole quest of this stop; otherwise ignore this quest giver for now
function RL.ArrowSkip()
  if target and (target.ghost or target.flight) then RL.ArrowRetarget(); return end     -- nothing to skip on the way back to life or in the air
  if target and target.manual then manual = nil
  elseif target and target.route and RL.RouteSkip then RL.RouteSkip()
  elseif target then skipped[target.key] = true end
  RL.ArrowRetarget()
end

-- Puts the texture on the arrow: yours (/rlite arrow texture), else RouteLite's own, else the minimap's, else the old one. It stays
-- centred where the old 44 px one was, whatever its size.
function RL.ArrowApplyTexture()
  if not (arrow and arrow.tex) then return end
  local skinArt = not (RouteLiteDB and RouteLiteDB.arrowTexture) and RL.SkinArrowTexture and RL.SkinArrowTexture()
  local path = (RouteLiteDB and RouteLiteDB.arrowTexture) or skinArt or DEFAULT_TEXTURE
  local loaded = arrow.tex:SetTexture(path)
  if loaded == false and skinArt then path = DEFAULT_TEXTURE; skinArt = nil; loaded = arrow.tex:SetTexture(path) end
  local i = 1
  while loaded == false and FALLBACKS[i] do                       -- the client says it has no such file: the next one
    if FALLBACKS[i] ~= path then path = FALLBACKS[i]; loaded = arrow.tex:SetTexture(path) end
    i = i + 1
  end
  local size = tonumber(RouteLiteDB and RouteLiteDB.arrowSize) or (skinArt and 56) or TEXTURE_SIZE[path:lower()] or OTHER_SIZE
  if arrow.card then size = math.floor(size * 1.3 + 0.5) end      -- 0.57 floating look: no window, a bigger arrow
  arrow.tex:SetSize(size, size)
  arrow.tex:ClearAllPoints()
  if arrow.card then arrow.tex:SetPoint("CENTER", arrow, "TOP", 0, -28)
  else arrow.tex:SetPoint("CENTER", arrow, "LEFT", 30, 0) end
  arrow.texPath = path
end

-- 0.57: two looks. "float" (Jacob's pick, the default): no window, the arrow floats with the distance and the target
-- under it, and hovering it shows a small card with the quest, the XP, Skip, Share and close. "card": the window of
-- before. /rlite arrow look float|card, or Settings > Arrow.
function RL.ArrowLook() return (RouteLiteDB and RouteLiteDB.arrowLook == "card") and "card" or "float" end

local function SavePosition(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  if RouteLiteDB and type(p) == "string" then RouteLiteDB.arrowPos = { p, rp, x, y } end
end

local function AddButtons(host)
  arrow.share = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
  arrow.share:SetSize(46, 16); arrow.share:SetText("Share"); arrow.share:SetPoint("BOTTOMRIGHT", -52, 5)   -- anchored to the bottom, so it follows when the window grows
  arrow.share:SetScript("OnClick", function() if RL.SharePin then RL.SharePin() end end)
  if RL.AddTooltip then
    RL.AddTooltip(arrow.share, "Share this map pin", "Sends the map pin you have now to your party chat (raid or instance group too). Alone, the link goes into your chat box so you can send it to a friend or the guild. Whoever clicks the link gets the pin on their map.")
  end
  arrow.share:Hide()
  local skip = CreateFrame("Button", nil, host, "UIPanelButtonTemplate")
  skip:SetSize(40, 16); skip:SetText("Skip"); skip:SetPoint("BOTTOMRIGHT", -6, 5)
  skip:SetScript("OnClick", RL.ArrowSkip)
  if RL.AddTooltip then
    RL.AddTooltip(skip, "Skip", "Not interested in this quest giver? Skip to the next closest one. Skipped givers come back when you change zone.")
  end
  arrow.skip = skip
  -- the x turns the arrow off (the same as Menu > Direction arrow); the Menu, /rlite arrow on, the small arrow next to
  -- Reroute in the quest window or a click on a quest line brings it back
  if RL.AddCloseX then
    RL.AddCloseX(host, function() RL.ArrowClose() end, "Close the arrow",
      "Turns the direction arrow off. The small arrow next to Reroute in the quest window, a click on a quest line, Menu > Direction arrow or /rlite arrow on brings it back.")
    arrow.closeX = host.closeX
  end
end

local function BuildCard()
  arrow = CreateFrame("Frame", "RouteLiteArrow", UIParent, "BackdropTemplate")
  arrow:SetSize(240, 76)
  if RL.Style then RL.Style(arrow, 0.75) end
  arrow.tex = arrow:CreateTexture(nil, "ARTWORK")
  arrow.name = arrow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  -- a travel step can be a long sentence: the name wraps instead of being cut, the two lines under it follow, and the
  -- window grows to fit (RL.ArrowFit)
  -- (158 wide, not 174: the x that closes the window sits in the top-right corner)
  arrow.name:SetPoint("TOPLEFT", 58, -8); arrow.name:SetWidth(158); arrow.name:SetJustifyH("LEFT"); arrow.name:SetWordWrap(true)
  arrow.quest = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  arrow.quest:SetPoint("TOPLEFT", arrow.name, "BOTTOMLEFT", 0, -2); arrow.quest:SetWidth(174); arrow.quest:SetJustifyH("LEFT"); arrow.quest:SetWordWrap(true)
  arrow.dist = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  arrow.dist:SetPoint("TOPLEFT", arrow.quest, "BOTTOMLEFT", 0, -2); arrow.dist:SetWidth(174); arrow.dist:SetJustifyH("LEFT")
  AddButtons(arrow)
end

local HOVER_HOLD = 0.4          -- the card stays this long after the mouse leaves, so it can be reached
local function BuildFloat()
  arrow = CreateFrame("Frame", "RouteLiteArrow", UIParent)
  arrow:SetSize(240, 92)
  arrow.tex = arrow:CreateTexture(nil, "ARTWORK")
  arrow.dist = arrow:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  arrow.dist:SetPoint("TOP", arrow, "TOP", 0, -56); arrow.dist:SetWidth(240); arrow.dist:SetJustifyH("CENTER"); arrow.dist:SetWordWrap(false)
  arrow.name = arrow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  -- a travel step can be a long sentence: it wraps under the arrow and the frame grows (ArrowFit)
  arrow.name:SetPoint("TOP", arrow.dist, "BOTTOM", 0, -1); arrow.name:SetWidth(240); arrow.name:SetJustifyH("CENTER"); arrow.name:SetWordWrap(true)
  for _, fs in ipairs({ arrow.dist, arrow.name }) do        -- readable on bright ground without a window behind
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1) end
  end
  -- the hover card: the quest, the XP, Skip, Share and close
  local card = CreateFrame("Frame", "RouteLiteArrowCard", arrow, "BackdropTemplate")
  card:SetSize(240, 60); card:SetPoint("TOP", arrow, "BOTTOM", 0, 2)
  if RL.Style then RL.Style(card, 0.9) end
  card:EnableMouse(true)
  arrow.card = card
  arrow.quest = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  arrow.quest:SetPoint("TOPLEFT", 10, -8); arrow.quest:SetWidth(200); arrow.quest:SetJustifyH("LEFT"); arrow.quest:SetWordWrap(true)
  arrow.xp = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  arrow.xp:SetPoint("TOPLEFT", arrow.quest, "BOTTOMLEFT", 0, -2); arrow.xp:SetWidth(200); arrow.xp:SetJustifyH("LEFT")
  AddButtons(card)
  card:Hide()
  arrow.hoverAt = 0
end

function RL.ArrowHoverCheck()
  local card = arrow and arrow.card
  if not card then return end
  local over = (arrow.IsMouseOver and arrow:IsMouseOver()) or (card:IsShown() and card.IsMouseOver and card:IsMouseOver())
  local now = (GetTime and GetTime()) or 0
  if over then
    arrow.hoverAt = now
    if not card:IsShown() then card:Show(); changed = true end
  elseif card:IsShown() and now - (arrow.hoverAt or 0) > HOVER_HOLD then
    card:Hide()
  end
end

local ticking = false
local function EnsureArrow()
  if arrow then return end
  if RL.ArrowLook() == "card" then BuildCard() else BuildFloat() end
  local pos = RouteLiteDB and RouteLiteDB.arrowPos
  if type(pos) == "table" and type(pos[1]) == "string" then
    arrow:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
  else
    arrow:SetPoint("TOP", UIParent, "TOP", 0, -140)
  end
  arrow:SetMovable(true); arrow:EnableMouse(true); arrow:SetClampedToScreen(true)
  arrow:RegisterForDrag("LeftButton")
  arrow:SetScript("OnDragStart", arrow.StartMoving)
  arrow:SetScript("OnDragStop", SavePosition)
  RL.ArrowApplyTexture()
  changed = true

  arrow:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.05 then return end
    acc = 0
    Update()
    RL.ArrowHoverCheck()
    local share = (RL.SharePinAvailable and RL.SharePinAvailable()) and true or false     -- only when there is a pin to share
    if arrow.share._rlShown ~= share then arrow.share._rlShown = share; arrow.share:SetShown(share) end
  end)
  arrow:Hide()
  if not ticking then ticking = true; C_Timer.NewTicker(1.5, function() RL.ArrowRetarget() end) end
end

-- switches the look at once: the old frame goes, the new one is built where the arrow was
function RL.ArrowLookSet(look)
  if not RouteLiteDB then return end
  RouteLiteDB.arrowLook = (look == "card") and "card" or nil
  if arrow then
    arrow:Hide(); arrow:SetScript("OnUpdate", nil)
    arrow = nil
    EnsureArrow()
    RL.ArrowRetarget()
  end
  RL.Print(RL.ArrowLook() == "card" and "Arrow look: window (the arrow with its text and buttons in a box)."
    or "Arrow look: floating (hover the arrow for Skip, Share and close).")
end

-- Start once Questie (and so the quest index) is ready
local prevReady = RL.OnQuestieReady
function RL.OnQuestieReady()
  if prevReady then prevReady() end
  EnsureArrow()
  RL.ArrowRetarget()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA",
                    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "ZONE_CHANGED_NEW_AREA" then
    skipped = {}
    -- a pick in another zone is kept: that is the point of picking it, and Skip or arriving drops it
  end
  C_Timer.After(0.6, function() RL.ArrowRetarget() end)   -- let the quest log update first
end)

function RL.ArrowIsOn() return Enabled() end
function RL.ArrowTarget() return target end
function RL.ArrowFrame() return arrow end

function RL.ArrowClose()
  if not RouteLiteDB then return end
  RouteLiteDB.arrow = false
  RL.ArrowRetarget()
  RL.Print("Direction arrow off. Menu > Direction arrow, or /rlite arrow on, brings it back.")
end

-- 0.57: the small arrow next to Reroute (and a click on a quest line) turns the arrow back on, and says so
function RL.ArrowBringBack(quiet)
  if not RouteLiteDB then return end
  local was = Enabled()
  RouteLiteDB.arrow = nil
  EnsureArrow()
  RL.ArrowRetarget()
  if not was then
    RL.Print("Direction arrow back on.")
  elseif not quiet then
    local t = target
    if t then
      local what = tostring(t.l1 or "your next stop"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", "")
      RL.Print(("The arrow is on: %s."):format(what))
    else
      RL.Print("The arrow is on, but there is nothing to point at here right now.")
    end
  end
end

function RL.ArrowToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.arrow = not Enabled()
  RL.ArrowRetarget()
end

function RL.ArrowCommand(arg)
  arg = (arg or ""):lower()
  local word, rest = arg:match("^(%S*)%s*(.-)$")
  if word == "on" or word == "off" then
    if RouteLiteDB then RouteLiteDB.arrow = (word == "on") end
    RL.ArrowRetarget()
    RL.Print("Quest arrow: " .. word)
  elseif word == "skip" then
    RL.ArrowSkip()
  elseif word == "look" then
    RL.ArrowLookSet((rest == "card" or rest == "window" or rest == "box") and "card" or "float")
  elseif word == "size" then
    local n = tonumber(rest)
    if RouteLiteDB then RouteLiteDB.arrowSize = (n and n >= 16 and n <= 128) and math.floor(n) or nil end
    RL.ArrowApplyTexture()
    RL.Print("Arrow size: " .. ((RouteLiteDB and RouteLiteDB.arrowSize) and tostring(RouteLiteDB.arrowSize) or "automatic") .. " (16 to 128; /rlite arrow size reset for automatic)")
  elseif word == "corpse" or word == "healer" then
    if RouteLiteDB then RouteLiteDB.ghostTarget = word end
    RL.ArrowRetarget()
    RL.Print(word == "healer" and "When dead, the arrow leads to the closest spirit healer of the map." or "When dead, the arrow leads to your corpse.")
  elseif word == "texture" and rest ~= "" then
    if RouteLiteDB then RouteLiteDB.arrowTexture = (rest ~= "reset") and rest or nil end
    RL.ArrowApplyTexture()
    RL.Print("Arrow texture: " .. ((RouteLiteDB and RouteLiteDB.arrowTexture) or "default"))
  else
    RL.ArrowToggle()
    RL.Print("Quest arrow: " .. (Enabled() and "on" or "off"))
  end
end

RL.MapSize, RL.PlayerPos = MapSize, PlayerPos

-- ===== A waypoint of your own =====
-- RL.SetManualWaypoint: sets the map waypoint AND points the arrow at it, whatever the route says, until you are there.
function RL.ArrowSetManual(t)
  manual = t
  RL.ArrowRetarget()
end
function RL.ArrowClearManual()
  manual = nil
  RL.ArrowRetarget()
end
function RL.ArrowManual() return manual end

function RL.SetManualWaypoint(map, x, y, l1, l2, watch)
  if RL.SetWaypoint then RL.SetWaypoint({ map = map, x = x, y = y }) end
  if not Enabled() then RL.ArrowBringBack(true) end      -- 0.57: you clicked something to go to: the arrow comes back
  RL.ArrowSetManual({ map = map, x = x, y = y, l1 = l1, l2 = l2, watch = watch })
  pinWatch = watch and { map = map, x = x, y = y, watch = watch, l1 = l1 } or nil
end

-- 0.47.4: a waypoint picked on a quest line goes away once that line is done: the objective finished, every objective done
-- (for the quest title), or the quest left the log (turned in or abandoned). The map pin goes too, if it is still ours.
local function WatchDone(w)
  local id = w.qid
  if not (id and C_QuestLog) then return false end
  local idx = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
  local inLog = idx and idx ~= 0
  if w.pickup then        -- a quest to pick up: done once it is in your log (or already done)
    return inLog or (C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id)) and true or false
  end
  if not inLog then return true end
  if w.obj then
    local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
    local o = type(objs) == "table" and objs[w.obj]
    if o and o.finished then return true end
  end
  if w.head and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) then return true end
  return false
end

local function PinIsOurs(m)
  if not (C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint) then return false end
  local okH, has = pcall(C_Map.HasUserWaypoint)
  if not (okH and has) then return false end
  local ok, p = pcall(C_Map.GetUserWaypoint)
  if not (ok and type(p) == "table" and p.uiMapID == m.map and p.position) then return false end
  local x, y
  if p.position.GetXY then x, y = p.position:GetXY() else x, y = p.position.x, p.position.y end
  return x and y and math.abs(x * 100 - m.x) < 0.2 and math.abs(y * 100 - m.y) < 0.2
end

function RL.ArrowDropPin(m)
  if m and PinIsOurs(m) and C_Map.ClearUserWaypoint then
    RL.waypointStamp = (GetTime and GetTime()) or 0
    pcall(C_Map.ClearUserWaypoint)
  end
end

function RL.ArrowCheckDone()
  local m = (manual and manual.watch) and manual or pinWatch
  if not (m and m.watch) or not WatchDone(m.watch) then return false end
  if manual and manual.watch == m.watch then manual = nil end
  pinWatch = nil
  RL.ArrowDropPin(m)
  local name = (m.l1 or "your waypoint"):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub(":?%s*%d+%s*/%s*%d+%s*$", "")
  if RL.Print then RL.Print(("Done: %s. Waypoint removed."):format(name)) end
  RL.ArrowRetarget()
  return true
end

local doneEvents = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED" }) do
  pcall(doneEvents.RegisterEvent, doneEvents, e)
end
local donePending = false
doneEvents:SetScript("OnEvent", function()
  -- nothing to watch, nothing to do; else one check on the next frame per burst of events
  if not ((manual and manual.watch) or pinWatch) or donePending then return end
  if C_Timer and C_Timer.After then
    donePending = true
    C_Timer.After(0, function() donePending = false; RL.ArrowCheckDone() end)
  else RL.ArrowCheckDone() end
end)

-- A pin the player puts on the map (Ctrl-click): the arrow follows it too. The pins RouteLite sets itself are recognised by
-- the time stamp RL.SetWaypoint leaves, and ignored here (they are handled by RL.SetManualWaypoint, or are only the guide's
-- own automatic waypoint, which must not take the arrow away from the route).
local pinEvents = CreateFrame("Frame")
if pcall(pinEvents.RegisterEvent, pinEvents, "USER_WAYPOINT_UPDATED") then
  pinEvents:SetScript("OnEvent", function()
    local now = (GetTime and GetTime()) or 0
    if RL.waypointStamp and now - RL.waypointStamp < 0.6 then return end
    if C_Map and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint then
      local ok, p = pcall(C_Map.GetUserWaypoint)
      if ok and type(p) == "table" and p.uiMapID and p.position then
        local x, y
        if p.position.GetXY then x, y = p.position:GetXY() else x, y = p.position.x, p.position.y end
        if x and y then RL.ArrowSetManual({ map = p.uiMapID, x = x * 100, y = y * 100, l1 = "Your waypoint", pin = true }) end
      end
    elseif manual and manual.pin then
      RL.ArrowClearManual()
    end
  end)
end
