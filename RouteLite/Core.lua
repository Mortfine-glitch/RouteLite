-- RouteLite: minimal leveling guide engine. It only displays information (no automation).
local ADDON, RL = ...
RL.routes = RL.routes or {}

local db, frame

local function Print(msg) print("|cff33ccffRouteLite|r: " .. tostring(msg)) end
RL.Print = Print
-- 0.52: a feature whose file did not load, said in the player's words
local function NotReady(what)
  Print(what:sub(1, 1):upper() .. what:sub(2) .. " isn't ready. Type /reload; if it stays, reinstall the whole RouteLite folder.")
end
RL.NotReady = NotReady
-- the addon's version, from the .toc ("" if the game will not say)
function RL.Version()
  local ok, v = pcall(function()
    return (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("RouteLite", "Version"))
      or (GetAddOnMetadata and GetAddOnMetadata("RouteLite", "Version"))
  end)
  return (ok and type(v) == "string") and v or ""
end

-- Hover tooltip for any button: a short title and a plain-language explanation.
local function AddTooltip(btn, title, text)
  btn:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
RL.AddTooltip = AddTooltip

local function Route() return RL.routes[db.route] end

-- Automatic route choice from the race file name (language independent), then the Skyborne race ID.
-- One addon for both sides: the character decides which route it starts on.
local FILE_ROUTE = {
  Orc = "HORDE_DUROTAR", Troll = "HORDE_DUROTAR", Tauren = "HORDE_MULGORE", Scourge = "HORDE_TIRISFAL",
  Dwarf = "ALLIANCE_DUNMOROGH", Gnome = "ALLIANCE_DUNMOROGH",
  NightElf = "ALLIANCE_TELDRASSIL", Human = "ALLIANCE_ELWYNN",
}
local function AutoRoute()
  local _, file, raceID = UnitRace("player")
  local key = FILE_ROUTE[file]
  if key and RL.routes[key] then return key end
  if (raceID == 95 or raceID == 96) and UnitFactionGroup("player") == "Horde" then return "HORDE_SKYBORNE" end
end
-- ===== Who a step is for =====
-- A step of a route can carry, besides txt / lvl / accept / turnin / go:
--   race = "Dwarf" or { "Dwarf", "Gnome" }   only for these races (the game's race file names: Human, Dwarf, NightElf,
--                                            Gnome, Orc, Troll, Tauren, Scourge...)
--   class = "MAGE" or { "MAGE", "WARLOCK" }  only for these classes (the game's class file names)
--   optional = true                          shown as optional: the > button passes it, and doing the step after it
--                                            (accepting or turning in its quest) moves the guide past both
--   id = "name"                              a name other steps can refer to
--   stay = "name"                            once passed, this step stays on screen ("Still to do") until the step
--                                            called "name" is passed too
-- A character only ever sees the steps meant for it: the numbering counts those.
local function Listed(field, value)
  if field == nil then return true end
  value = tostring(value or ""):upper()
  if type(field) == "string" then return field:upper() == value end
  if type(field) == "table" then
    for _, v in ipairs(field) do if tostring(v):upper() == value then return true end end
  end
  return false
end

local function ForMe(s)
  if s.race ~= nil then
    local _, raceFile = UnitRace("player")
    if not Listed(s.race, raceFile) then return false end
  end
  if s.class ~= nil then
    local _, classFile = UnitClass("player")
    if not Listed(s.class, classFile) then return false end
  end
  return true
end
RL.StepForMe = ForMe

local stepCache = {}
-- The steps of the current route meant for this character (nil without a route)
-- 0.51: the guide's mode (Settings > Guide & route > Guide): "start" the start routes then choose your zone (default),
-- "full" the start route then the full 1-60 guide of your side (Data\FullGuide.lua; Alliance only for now), "off" only
-- the zone picker
function RL.GuideMode() return (db and db.guideMode) or "start" end
local function SideGuide()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  return RL.FULLGUIDE and RL.FULLGUIDE[side == "Alliance" and "ALLIANCE" or "HORDE"] or nil
end
RL.FullGuideForMe = SideGuide
local mixed = {}
local function RouteSource(r)
  local mode = RL.GuideMode()
  if mode == "start" then return r.steps end
  local g = SideGuide()
  if mode == "full" and not g then return r.steps end          -- no full guide for this side yet
  local key = tostring(r) .. ":" .. mode
  if mixed[key] then return mixed[key] end
  local start, tail = {}, {}
  for _, s in ipairs(r.steps) do
    if s.pick or #tail > 0 then tail[#tail + 1] = s else start[#start + 1] = s end
  end
  local list = {}
  if mode == "full" then
    for _, s in ipairs(start) do list[#list + 1] = s end
    for _, s in ipairs(g.steps) do list[#list + 1] = s end
  end
  for _, s in ipairs(tail) do list[#list + 1] = s end
  mixed[key] = list
  return list
end

local function Steps()
  local r = Route()
  if not r then return nil end
  local src = RouteSource(r)
  local c = stepCache[db.route]
  if not c or c.src ~= src then
    local list = {}
    for _, s in ipairs(src) do if ForMe(s) then list[#list + 1] = s end end
    c = { src = src, list = list }
    stepCache[db.route] = c
  end
  return c.list
end
RL.RouteSteps = Steps

local function Step() local st = Steps(); return st and st[db.step] end

-- Steps already passed that asked to stay on screen until a later step is passed: their texts, oldest first
local function StillToDo()
  local st = Steps()
  local out = {}
  if not st then return out end
  for i = 1, math.min(db.step - 1, #st) do
    local s = st[i]
    if s.stay then
      local until_ = nil
      for j = i + 1, #st do if st[j].id == s.stay then until_ = j; break end end
      if until_ and db.step <= until_ then out[#out + 1] = s.txt end
    end
  end
  return out
end
RL.StepsStillToDo = StillToDo

-- Quest title from its ID (modern API, with a fallback)
local function QuestTitle(id)
  if not id then return nil end
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then return C_QuestLog.GetTitleForQuestID(id) end
  if QuestUtils_GetQuestName then return QuestUtils_GetQuestName(id) end
end

local function Matches(field, title)
  if not field or not title then return false end
  if type(field) == "table" then
    for _, name in ipairs(field) do if name == title then return true end end
    return false
  end
  return field == title
end

-- Map waypoint (falls back to a chat message if the API is unavailable)
local function SetWaypoint(s)
  if not s then return end
  if not (s.map and s.x and s.y) then
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    return
  end
  RL.waypointStamp = (GetTime and GetTime()) or 0      -- lets the arrow tell our pins from the ones you put on the map yourself
  local ok = pcall(function()
    if C_Map.CanSetUserWaypointOnMap(s.map) then
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(s.map, s.x / 100, s.y / 100))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
      end
    else
      error("map")
    end
  end)
  if not ok then
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(s.map)
    local zone = (type(info) == "table" and type(info.name) == "string" and info.name) or "the zone"
    Print(("Can't place a map pin here. Head to %s %d, %d."):format(zone, math.floor(s.x + 0.5), math.floor(s.y + 0.5)))
  end
end

RL.SetWaypoint = SetWaypoint

RL.START_ROUTE_MAX = 12      -- the start-zone routes cover levels 1-12

-- Opens the installed trainer addon by calling its slash command (none of its code is copied).
local TRAIN_SLASHES = { "/wt", "/whatstraining", "/aspells", "/wcit" }
local function FindSlash(slash)
  slash = slash:lower()
  for name, fn in pairs(SlashCmdList) do
    local i = 1
    while true do
      local s = _G["SLASH_" .. name .. i]
      if not s then break end
      if s:lower() == slash then return fn end
      i = i + 1
    end
  end
end

function RL.OpenTraining()
  local list = {}
  if db.trainCmd then list[1] = db.trainCmd end
  for _, s in ipairs(TRAIN_SLASHES) do list[#list + 1] = s end
  for _, s in ipairs(list) do
    local fn = FindSlash(s)
    if fn then
      local ok, err = pcall(fn, "")
      if not ok then Print(("Couldn't open %s: that addon gave an error. Try /reload."):format(s)) end
      if s == "/wcit" then Print("What Can I Train: open your spellbook to see the list.") end
      return
    end
  end
  Print("No trainer addon found. Install What's Training? (Forever) (command /wt) or set your own: /rlite train set /yourcommand")
end

-- ===== Tabs mode (0.29) =====
-- Off by default: the guide, the quest window and the zone quest list stack in one column. On: they share one window,
-- the guide stays on top with its title and three tabs (Guide, Tracker, Here), and only the chosen one is open under it.
local BLOCK_TABS = { guide = true, tracker = true, here = true }
function RL.TabsMode() return RouteLiteDB ~= nil and RouteLiteDB.tabsMode == true end
function RL.BlockTab()
  local t = RouteLiteDB and RouteLiteDB.blockTab
  if BLOCK_TABS[t] then return t end
  return "guide"
end

-- The current step, under a "Now" heading with "Step 3 of 12" and the route bar. Returns the heading's right-hand text
-- and how far along the bar is (nil: no bar).
local function NowCounter(r, s, steps, journey, pick)
  if journey then
    local d = RouteLiteDB and RouteLiteDB.dest
    local plan = d and RL.TravelPlan and RL.TravelPlan(C_Map.GetBestMapForUnit("player"), d.map)
    if plan and #plan > 0 then return (#plan == 1) and "last step of the trip" or ("%d steps left"):format(#plan), nil end
    return "", nil
  end
  if pick or not (r and steps and #steps > 0) then return "", nil end
  return ("Step %d of %d"):format(db.step, #steps), db.step / #steps
end

local function Refresh()
  if not frame then return end
  local r, s = Route(), Step()
  local steps = Steps()
  local tabs = RL.TabsMode()
  local top = tabs and 48 or 26                  -- where the content starts: under the title, and the tabs when they are on
  if frame.btabs then
    for _, b in pairs(frame.btabs) do b:SetShown(tabs) end
    if tabs and RL.GuideTabsUpdate then RL.GuideTabsUpdate() end
  end
  local function ShowNow(on)
    for _, w in ipairs(frame.nowParts or {}) do w:SetShown(on) end
  end
  if not (r and s) then
    frame.text:SetText("No route for this character. Type /rlite route."); frame.sub:SetText("")
    ShowNow(false)
    return
  end
  -- The start-zone routes are for levels 1-12. Past them (or on the "choose a zone" step) the title says where YOU are.
  local level = UnitLevel("player")
  if s.pick or level > RL.START_ROUTE_MAX then
    local className = UnitClass("player")
    local zone = (GetZoneText and GetZoneText()) or ""
    frame.title:SetText(("Level %d %s  |cffaaaaaa%s|r"):format(level, type(className) == "string" and className or "", zone))
  else
    frame.title:SetText(r.name)               -- 0.29: the step count moved to the "Now" heading
  end
  -- A planned trip: the guide keeps one line, the steps are in the Route tab of the quest window. On a "choose a zone"
  -- step the three best zones are offered as buttons.
  local journey = RL.JourneyActive and RL.JourneyActive()
  local pick = (not journey) and s.pick and RL.PickText ~= nil
  local tgt = (not journey and not pick) and RL.Target and RL.Target(s) or nil
  local main, more = "", {}
  if journey then main = (RL.JourneyGuideLine and RL.JourneyGuideLine()) or ""
  elseif pick then main = RL.PickText()
  else
    main = (s.optional and "|cff66ccffOptional:|r " or "") .. s.txt
    if tgt and tgt.npc then more[#more + 1] = "|cff9d9d9d" .. tgt.npc .. "|r" end
    for _, kept in ipairs(StillToDo()) do more[#more + 1] = "|cffffa040Still to do:|r |cffd0d0d0" .. kept .. "|r" end
  end
  local tip = RL.ClassTip and RL.ClassTip()
  if tip then more[#more + 1] = "|cff66ccff" .. tip .. "|r |cff9d9d9d(Spells button)|r" end
  local txt = main
  if #more > 0 then txt = txt .. "\n" .. table.concat(more, "\n") end

  -- tabs mode on another tab: the guide is only its title and the tabs, the chosen window opens right under it
  if tabs and RL.BlockTab() ~= "guide" then
    frame.text:SetText(""); frame.sub:SetText(""); ShowNow(false)
    if RL.GuideButtons then RL.GuideButtons(false, 0) end
    if RL.CalloutUpdate then RL.CalloutUpdate(false) end
    for _, b in ipairs(frame.bottom or {}) do b:Hide() end
    frame:SetHeight(top + 4)
    RL.BlockDock()
    if not journey and not pick then SetWaypoint(tgt or s) end
    return
  end

  -- folded: only the step you are on, on one line, and nothing else takes room
  if RL.GuideCollapsed() then
    -- the step you are on is the line starting with ">", once its color codes are set aside; failing that, the first line
    local first
    for line in (txt .. "\n"):gmatch("([^\n]*)\n") do
      local bare = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")
      if bare:sub(1, 1) == ">" then first = line; break end
    end
    first = first or txt:match("^([^\n]*)") or ""
    ShowNow(false)
    if GameFontHighlight then RL.SetFontObj(frame.text, GameFontHighlight) end
    frame.text:ClearAllPoints(); frame.text:SetPoint("TOPLEFT", 10, -(top + 2))
    frame.text:SetWordWrap(true); frame.text:SetText(first)     -- one line of the guide, wrapped if long: never cut off
    frame.sub:SetText("")
    if RL.GuideButtons then RL.GuideButtons(false, 0) end
    if RL.CalloutUpdate then RL.CalloutUpdate(false) end
    -- the window buttons (Spells, Zones, Dungeons, Places) stay; only the step arrows go
    for _, b in ipairs(frame.bottom or {}) do b:SetShown(frame.tabs[b] == true) end
    frame:SetHeight(top + frame.text:GetStringHeight() + 6 + 26)
    RL.BlockDock()
    if not journey and not pick then SetWaypoint(tgt or s) end
    return
  end
  for _, b in ipairs(frame.bottom or {}) do b:Show() end
  -- the "Now" frame: heading, counter and route bar, then the step in the large font, then the details under it
  ShowNow(true)
  local counter, frac = NowCounter(r, s, steps, journey, pick)
  frame.nowLabel:SetText(journey and "Travelling" or (pick and "Choose a zone" or "Now"))
  frame.nowCount:SetText(counter)
  frame.nowLabel:ClearAllPoints(); frame.nowLabel:SetPoint("TOPLEFT", 14, -(top + 4))
  frame.nowCount:ClearAllPoints(); frame.nowCount:SetPoint("TOPRIGHT", -14, -(top + 4))
  local barW = RL.BLOCK_W - 28
  frame.barBg:ClearAllPoints(); frame.barBg:SetPoint("TOPLEFT", 14, -(top + 18))
  frame.barFill:ClearAllPoints(); frame.barFill:SetPoint("TOPLEFT", 14, -(top + 18))
  if frac then
    frame.barBg:Show(); frame.barFill:Show()
    frame.barFill:SetWidth(math.max(1, math.floor(barW * math.min(1, frac) + 0.5)))
  else
    frame.barBg:Hide(); frame.barFill:Hide()
  end
  local textTop = top + (frac and 26 or 20)
  frame.nowCount:SetJustifyH("RIGHT")
  if RL.SkinGuideHead then
    local grow = 0
    if not journey and not pick then grow = RL.SkinGuideHead(frame, top, db.step, #steps, frac, (GetZoneText and GetZoneText()) or "") or 0
    else RL.SkinGuideHead(frame, top) end                                      -- hides the skin's own parts
    textTop = textTop + grow
  end
  if GameFontHighlightLarge then RL.SetFontObj(frame.text, GameFontHighlightLarge) end
  frame.text:ClearAllPoints(); frame.text:SetPoint("TOPLEFT", 14, -textTop)
  frame.text:SetWordWrap(true)
  frame.text:SetText(main)
  local bottom = textTop + frame.text:GetStringHeight()
  if RL.SkinGuideBody and not journey and not pick then bottom = bottom + (RL.SkinGuideBody(frame, bottom + 4, s, steps, db.step) or 0) end
  -- the box of the "Now" frame wraps the heading, the bar and the step
  frame.nowBg:ClearAllPoints()
  frame.nowBg:SetPoint("TOPLEFT", 8, -(top + 1)); frame.nowBg:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -8, -(bottom + 4))
  frame.nowEdge:ClearAllPoints()
  frame.nowEdge:SetPoint("TOPLEFT", 8, -(top + 1)); frame.nowEdge:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 8, -(bottom + 4))
  bottom = bottom + 6
  frame.sub:ClearAllPoints(); frame.sub:SetPoint("TOPLEFT", 12, -(bottom + 2))
  if #more > 0 then
    frame.sub:SetText(table.concat(more, "\n"))
    bottom = bottom + 2 + frame.sub:GetStringHeight()
  else
    frame.sub:SetText("")
  end
  local extra = RL.GuideButtons and RL.GuideButtons(pick and true or false, bottom - 28) or 0
  if RL.CalloutUpdate then extra = extra + RL.CalloutUpdate(journey and true or false) end      -- the attention line adds its own height
  frame:SetHeight(bottom + 32 + extra)
  RL.BlockDock()
  if not journey and not pick then SetWaypoint(tgt or s) end
end
-- The guide's words as one text: the step, then its details (tests, and anything that reads the guide)
function RL.GuideText()
  if not frame then return "" end
  local a, b = frame.text:GetText() or "", frame.sub:GetText() or ""
  if b ~= "" then return a .. "\n" .. b end
  return a
end
RL.Refresh = Refresh

local function GoTo(n)
  local st = Steps(); if not st or #st == 0 then return end
  db.step = math.max(1, math.min(n, #st))
  Refresh()
end

-- 0.51: switches the guide's mode; the full guide starts at the zone visit of your level
function RL.GuideModeSet(mode)
  if not db then return end
  if mode ~= "full" and mode ~= "off" then mode = "start" end
  db.guideMode = (mode ~= "start") and mode or nil
  local st = Steps(); if not st then return end
  local lvl, at = UnitLevel("player"), 1
  if mode == "full" then
    for i, s in ipairs(st) do
      if s.band and lvl < s.band[2] then at = i; break end
      if s.band then at = i end
    end
    if lvl <= RL.START_ROUTE_MAX then at = 1 end
  end
  db.step = at
  Refresh()
end
local GUIDE_LABEL = { start = "start routes", full = "full 1-60 guide", off = "off (zone picker)" }
function RL.GuideModeLabel() return GUIDE_LABEL[RL.GuideMode()] end
function RL.GuideModeCycle()
  local nxt = { start = "full", full = "off", off = "start" }
  RL.GuideModeSet(nxt[RL.GuideMode()])
end

-- Skips "reach level X" steps that are already satisfied
local function CatchUp()
  local st = Steps(); if not st then return end
  if db.step > #st then db.step = math.max(1, #st) end
  local lvl = UnitLevel("player")
  while true do
    local s = st[db.step]
    if s and s.lvl and lvl >= s.lvl and db.step < #st then db.step = db.step + 1 else break end
  end
  Refresh()
end

local function Advance() local st = Steps(); if st and db.step < #st then db.step = db.step + 1; CatchUp() end end

-- A quest accepted or turned in: the step it finishes is the current one, or the first required step after a run of
-- optional ones (doing it means the optional ones were left out). Returns true when the guide moved.
local function QuestDone(field, title)
  local st = Steps(); if not (st and title) then return false end
  local i = db.step
  while st[i] do
    if Matches(st[i][field], title) then
      if i >= #st then return false end
      db.step = i + 1
      CatchUp()
      return true
    end
    if not st[i].optional then break end
    i = i + 1
  end
  return false
end

-- ===== Menu: every setting as a labelled button (no slash command needed) =====
local menu
local menuRoutes, menuQuests, menuArrow, menuXP, menuTracker, menuGPS, menuDiff, menuBlizz, menuDmode, menuRouteHeader = {}, nil, nil, nil, nil, nil, nil, nil, nil, nil
local menuGhost, menuSort, menuTabs, menuSkin

-- "Alliance: Dun Morogh (Dwarf, Gnome)" is too wide for a menu button, and your side is never in doubt
-- Only your side's start routes are offered: a Horde character never sees the Alliance ones, and the other way round.
-- A route whose key names no side (HORDE_... / ALLIANCE_...) is shown to both.
function RL.RouteForMySide(key)
  local side = UnitFactionGroup and UnitFactionGroup("player")
  key = tostring(key or "")
  if key:find("^HORDE_") then return side ~= "Alliance" end
  if key:find("^ALLIANCE_") then return side ~= "Horde" end
  return true
end

local function ShortRouteName(name)
  return (tostring(name):gsub("^Horde:%s*", ""):gsub("^Alliance:%s*", ""))
end

local function RefreshMenu()
  if not menu then return end
  local startRoutes = UnitLevel("player") <= RL.START_ROUTE_MAX
  for key, b in pairs(menuRoutes) do
    b:SetText((db.route == key and "> " or "   ") .. ShortRouteName(RL.routes[key].name))
    if b.SetEnabled then b:SetEnabled(startRoutes) end          -- only useful for new characters
  end
  if menuRouteHeader then menuRouteHeader:SetText("Start routes (levels 1-12)") end
  -- past level 12 the start routes are done: their section leaves the Menu
  if menu.Layout then menu.Layout(startRoutes) end
  for _, r in ipairs(menu.rows or {}) do
    local ok, h = pcall(r.hintFn or function() return "" end)
    r.hint:SetText(ok and h or "")
  end
  local function onOff(b, label, on)
    if b then b:SetText(label .. ": " .. (on and "on" or "off")) end
  end
  onOff(menuQuests, "Quest list", RL.AvailIsShown and RL.AvailIsShown())
  onOff(menuTracker, "Quest tracker", RL.TrackerIsShown and RL.TrackerIsShown())
  onOff(menuArrow, "Direction arrow", RL.ArrowIsOn and RL.ArrowIsOn())
  onOff(menuXP, "Show quest XP", RL.XPEnabled and RL.XPEnabled())
  onOff(menuDmode, "Dungeon mode", RL.DungeonModeEnabled and RL.DungeonModeEnabled())
  if menuGPS then
    menuGPS:SetText("Arrow: " .. ((RL.RouteEnabled and RL.RouteEnabled()) and "best route" or "closest giver"))
  end
  if menuDiff and RL.DifficultyLabel then menuDiff:SetText(RL.DifficultyLabel()) end
  if menuSort and RL.TrackerSortMode then
    menuSort:SetText("Sort: " .. (RL.TrackerSortMode() == "log" and "quest log" or "recent progress"))
  end
  if menuTabs then menuTabs:SetText("Layout: " .. (RL.TabsMode() and "tabs" or "column")) end
  if menuSkin and RL.SkinChosen then menuSkin:SetText("Skin: " .. RL.SkinLabel(RL.SkinChosen())) end
  if menuGhost and RL.GhostMode then
    menuGhost:SetText("When dead: " .. (RL.GhostMode() == "healer" and "spirit healer" or "your corpse"))
  end
  if menuBlizz and RL.BlizzTrackerIsOn then
    menuBlizz:SetText("WoW tracker: " .. (RL.BlizzTrackerIsOn() and "hidden" or "shown"))
  end
end

local function BuildMenu()
  menu = CreateFrame("Frame", "RouteLiteMenu", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("menu", menu) end
  menu:SetSize(252, 270)
  menu:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
  menu:SetFrameStrata("DIALOG")
  if RL.Style then RL.Style(menu, 0.9) end

  local y = -8
  -- every line of the Menu in order, so it can be laid out again when a section is hidden (the start routes, once your
  -- character is past them)
  local items, group = {}, nil
  local function add(w, h) items[#items + 1] = { w = w, h = h, group = group } end
  local function header(text, hh)
    hh = hh or 20
    local fs = menu:CreateFontString(nil, "OVERLAY", group == nil and "GameFontNormalSmall" or "GameFontNormal")
    fs:SetPoint("TOPLEFT", 10, y); fs:SetText(group == nil and text:upper() or text); fs:SetTextColor(1, 0.82, 0.2)
    y = y - hh
    add(fs, hh)
    return fs
  end
  -- 0.54: the windows are plain rows (a coloured mark for the group, the name, a short hint on the right, lit under the
  -- mouse) instead of eleven identical red buttons. Mockup "Menu: clean".
  local mark = { 0.50, 0.72, 0.88 }
  local function row(text, tipTitle, tip, fn, hint)
    local b = CreateFrame("Button", nil, menu)
    b:SetSize(232, 22); b:SetPoint("TOPLEFT", 10, y)
    b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(b)
    if b.hl.SetColorTexture then b.hl:SetColorTexture(1, 0.82, 0, 0.10) end
    b.hl:Hide()
    b.dot = b:CreateTexture(nil, "ARTWORK"); b.dot:SetSize(7, 7); b.dot:SetPoint("LEFT", 6, 0)
    if b.dot.SetColorTexture then b.dot:SetColorTexture(mark[1], mark[2], mark[3], 1) end
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); b.label:SetPoint("LEFT", 20, 0)
    b.label:SetJustifyH("LEFT"); b.label:SetWidth(140)
    if b.SetFontString then b:SetFontString(b.label) end
    if b.label.SetWordWrap then b.label:SetWordWrap(false) end
    b.hint = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.hint:SetPoint("RIGHT", -6, 0)
    b.hint:SetJustifyH("RIGHT"); b.hint:SetWidth(74); b.hint:SetTextColor(0.54, 0.51, 0.44)
    b.hintFn = hint
    b:SetText(text)
    b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 20, 0)
    b:SetScript("OnEnter", function(self) self.hl:Show() end)
    b:SetScript("OnLeave", function(self) self.hl:Hide() end)
    b:SetScript("OnClick", function() fn(); menu:Hide() end)
    AddTooltip(b, tipTitle, tip)
    menu.rows = menu.rows or {}
    menu.rows[#menu.rows + 1] = b
    y = y - 22
    add(b, 22)
    return b
  end
  -- closes = true for anything that opens a window: the menu steps out of the way instead of covering it
  local function button(text, tipTitle, tip, fn, closes, hint)
    if group == nil and closes then return row(text, tipTitle, tip, fn, hint) end
    local b = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    b:SetSize(232, 20); b:SetPoint("TOPLEFT", 10, y); b:SetText(text)
    local fs = b.GetFontString and b:GetFontString()
    if fs and fs.SetWidth then fs:SetWidth(222) end     -- never let a label spill out of the button
    b:SetScript("OnClick", function()
      fn()
      if closes then menu:Hide() else RefreshMenu() end
    end)
    AddTooltip(b, tipTitle, tip)
    y = y - 22
    add(b, 22)
    return b
  end
  local function gap() y = y - 8; add(nil, 8) end

  -- 1. the windows you open and read. These open: they never close a window that is already up.
  local function openOnly(frameFn, toggle)
    return function()
      local f = frameFn and frameFn()
      if f and f:IsShown() then if f.Raise then f:Raise() end; return end
      toggle()
    end
  end
  -- 0.54: a title bar (RouteLite, a gear for Settings); Settings is also the link at the bottom
  menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  menu.title:SetPoint("TOPLEFT", 12, -9); menu.title:SetText("RouteLite")
  menu.gear = CreateFrame("Button", nil, menu)
  menu.gear:SetSize(18, 18); menu.gear:SetPoint("TOPRIGHT", -26, -6)
  menu.gear.text = menu.gear:CreateFontString(nil, "OVERLAY", "GameFontNormal"); menu.gear.text:SetPoint("CENTER", 0, 0)
  menu.gear.text:SetText("*")
  menu.gear:SetScript("OnClick", function() if RL.SettingsOpen then RL.SettingsOpen() end; menu:Hide() end)
  AddTooltip(menu.gear, "Settings", "Every RouteLite setting in one window, by topic.")
  menu.line = menu:CreateTexture(nil, "ARTWORK"); menu.line:SetHeight(1)
  menu.line:SetPoint("TOPLEFT", 8, -28); menu.line:SetPoint("TOPRIGHT", -8, -28)
  if menu.line.SetColorTexture then menu.line:SetColorTexture(0.29, 0.25, 0.19, 0.8) end
  y = -36
  header("Leveling", 18)
  button("Quests to do here", "Quest list",
    "The quests you can pick up where you stand, and every quest of the zone on its other tab.",
    function() if RL.AvailSetShown then RL.AvailSetShown(true) end end, true)
  button("Choose a zone", "Choose a zone",
    "The zones for your level. Pick one and you get the steps to travel there; the quest list starts when you arrive.",
    openOnly(RL.ZonesFrame, function() if RL.ZonesToggle then RL.ZonesToggle() end end), true)
  button("Dungeons", "Dungeons",
    "The dungeons for your level: how many quests each one has for you, and the Looking For Group window.",
    openOnly(RL.DungeonsFrame, function() if RL.DungeonsToggle then RL.DungeonsToggle() end end), true)
  button("What to train", "What to train",
    "The spells your class trainer has for you now and soon, with prices, and the weapon skills you can learn from a weapon master. Built in: no trainer visit needed.",
    openOnly(RL.TrainFrame, function() if RL.TrainToggle then RL.TrainToggle() else RL.OpenTraining() end end), true,
    function() local t = RL.TrainList and RL.TrainList(); local n = t and #t.now or 0; return n > 0 and (n .. " to learn") or "" end)
  button("Places of interest", "Places of interest",
    "Innkeepers, flight masters, repair, bankers, and the vendors for ammo, reagents, food and more, closest first.",
    openOnly(RL.PlacesFrame, function() if RL.PlacesToggle then RL.PlacesToggle() end end), true)
  mark = { 0.91, 0.76, 0.23 }
  header("Gold and professions", 18)
  button("Farm and gold", "Farm and gold",
    "Counts what a farming session brings in: mobs, loot valued at Auctionator prices (vendor price otherwise), coin, gold per hour, and the instances you entered this hour.",
    openOnly(RL.FarmFrame, function() if RL.FarmToggle then RL.FarmToggle() end end), true)
  button("Market (AH prices)", "Market",
    "Auction house prices: scan the whole auction house, see the biggest price moves of the week, and export the prices for the chart page (RouteLite-Market.html).",
    function() if RL.MarketOpen then RL.MarketOpen() end end, true,
    function()
      local r = RL.MarketRealm and RL.MarketRealm()
      local t = r and r.lastFull
      if not t then return "" end
      local m = math.floor(((time and time() or 0) - t) / 60)
      return m < 60 and (m .. " min ago") or (m < 2880 and (math.floor(m / 60) .. " h ago") or (math.floor(m / 1440) .. " days ago"))
    end)
  button("Professions", "Professions",
    "Your professions and their skill, with a link to a 1-300 leveling guide for each one.",
    function() if RL.ProfessionsOpen then RL.ProfessionsOpen() end end, true)
  mark = { 0.66, 0.62, 0.53 }
  header("Extras", 18)
  button("Calculator", "Calculator",
    "A small calculator: type or click a sum, Enter for the result. /rlite calc 12*(3+4) answers in chat.",
    openOnly(RL.CalcFrame, function() if RL.CalcToggle then RL.CalcToggle() end end), true)
  button("Hero Book", "Hero Book",
    "A short adventure in which you are the hero: read a page, pick what you do, roll the dice when it gets risky. It saves on every page, so close it whenever your craft is done.",
    openOnly(RL.HeroBookFrame, function() if RL.HeroBookToggle then RL.HeroBookToggle() end end), true,
    function() return RL.HeroBookHint and RL.HeroBookHint() or "" end)

  -- 0.41: everything below moved to the Settings window. The buttons are still built (and kept up to date) but the
  -- Menu no longer shows them: it is only the windows you open.
  group = "settings"
  -- 2. what stays on your screen
  gap(); header("Show or hide")
  menuQuests = button("Quest list: on", "Quest list",
    "Shows or hides the window listing the quests you can get.",
    function() if RL.AvailCommand then RL.AvailCommand("") end end)
  menuTracker = button("Quest tracker: on", "Quest tracker",
    "Shows or hides your own quest window: the quests in your log with live objectives, and the planned route.",
    function() if RL.TrackerToggle then RL.TrackerToggle() end end)
  menuSort = button("Sort: recent progress", "How the quest tracker is sorted",
    "Recent progress: in each zone, the quests that just moved on come first, then the ones ready to turn in, then the rest. Quest log: the order of your quest log.",
    function() if RL.TrackerSortToggle then RL.TrackerSortToggle() end end)
  menuTabs = button("Layout: column", "Layout",
    "Column: the guide, your quest window and the quests here are stacked. Tabs: they share one shorter window, with Guide, Tracker and Here tabs under the title.",
    function() RL.TabsToggle() end)
  menuSkin = button("Skin: Auto (your side)", "Skin",
    "The colours of every RouteLite window. Click to see the list and pick one. Auto: your side picks it.",
    function() RL.SkinPickerToggle() end)
  menuArrow = button("Direction arrow: on", "Direction arrow",
    "An arrow pointing at where to go next. It moves on by itself once you have done that step.",
    function() if RL.ArrowToggle then RL.ArrowToggle() end end)
  menuXP = button("Show quest XP: on", "Quest XP",
    "Shows, in purple, the experience each quest gives you right now. It shrinks as you outlevel the quest.",
    function() if RL.XPToggle then RL.XPToggle() end end)
  button("Helpers...", "Helpers",
    "Small helpers, each with its own on / off line: quest XP on the game's XP bar, quest lines on mob and item tooltips, stars on quest mobs, selling greys and repairing at merchants, restocking, quest item warnings, timed quest countdowns and rare alerts.",
    function() if RL.HelpersOpen then RL.HelpersOpen() end end, true)
  menuBlizz = button("WoW tracker: hidden", "The game's own tracker",
    "Hidden: the game's own quest tracker is kept out of sight, whatever RouteLite window or layout is open. Shown: the game's tracker is left alone. Only this option decides.",
    function() if RL.BlizzTrackerToggle then RL.BlizzTrackerToggle() end end)

  -- 3. how it chooses what to send you to
  gap(); header("How it guides you")
  menuGPS = button("Arrow: best route", "What the arrow follows",
    "Best route: the shortest plan for everything to do around here, like a GPS. Closest giver: it simply points at the nearest quest to pick up.",
    function() if RL.RouteToggle then RL.RouteToggle() end end)
  menuDiff = button("Hardest suggested: yellow", "Hardest quest suggested",
    "A quest's real difficulty is its own level, not the level needed to take it. Anything harder than this is marked 'too hard' and never suggested. Click to change.",
    function() if RL.DifficultyCycle then RL.DifficultyCycle() end end)
  menuGhost = button("When dead: your corpse", "Where the arrow leads a ghost",
    "Your corpse: run back and come to life where you died. Spirit healer: the closest one on the map, to come back to life there (with resurrection sickness).",
    function() if RL.GhostModeToggle then RL.GhostModeToggle() end end)
  menuDmode = button("Dungeon mode: on", "Dungeon mode",
    "Inside a dungeon, your tracker shows only that dungeon's quests. The others come back when you leave.",
    function() if RL.DungeonModeToggle then RL.DungeonModeToggle() end end)

  -- 4. the starting routes, only useful while you are low level: hidden once your character is past them
  group = "routes"
  gap()
  menuRouteHeader = header("Start routes (levels 1-12)")
  local keys = {}
  for k in pairs(RL.routes) do if RL.RouteForMySide(k) then keys[#keys + 1] = k end end
  table.sort(keys)
  for _, key in ipairs(keys) do
    menuRoutes[key] = button(ShortRouteName(RL.routes[key].name), "Switch route",
      "Restarts the guide at step 1 on this route. The '>' marks the one you are following.",
      function() db.route = key; GoTo(1) end)
  end

  -- 5. the rest
  group = "settings"
  gap(); header("Other")
  button("Restart the guide", "Restart the guide",
    "Goes back to step 1 of the route you are on.",
    function() GoTo(1) end)
  button("Put windows back", "Put windows back",
    "Moves every RouteLite window back to its usual place. Use it if one ends up off screen.",
    function() if RL.WindowsReset then RL.WindowsReset() end end, true)
  button("Check route names", "Check route names",
    "Checks that every quest and NPC name this route uses exists in the quest database. The result is printed in chat.",
    function() if RL.CheckRoute then RL.CheckRoute() else NotReady("that check") end end, true)
  button("Why is a quest missing?", "Why is a quest missing?",
    "Prints your zone and the way the nearby quests are matched, so you can see why one is not listed.",
    function() if RL.AvailCommand then RL.AvailCommand("where") end end, true)

  -- the footer: version and help, Settings on the right
  menu.foot = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  menu.foot:SetTextColor(0.54, 0.51, 0.44)
  menu.setLink = CreateFrame("Button", nil, menu)
  menu.setLink:SetSize(60, 16)
  menu.setLink.text = menu.setLink:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  menu.setLink.text:SetPoint("RIGHT", 0, 0); menu.setLink.text:SetText("Settings")
  menu.setLink:SetScript("OnClick", function() if RL.SettingsOpen then RL.SettingsOpen() end; menu:Hide() end)
  AddTooltip(menu.setLink, "Settings", "Every RouteLite setting in one window, by topic.")

  menu.Layout = function(showRoutes)
    local yy = -36
    for _, it in ipairs(items) do
      local on = (showRoutes or it.group ~= "routes") and it.group ~= "settings" and it.group ~= "routes"
      if it.w then
        it.w:SetShown(on)
        if on then it.w:ClearAllPoints(); it.w:SetPoint("TOPLEFT", 10, yy) end
      end
      if on then yy = yy - it.h end
    end
    menu.foot:ClearAllPoints(); menu.foot:SetPoint("TOPLEFT", 12, yy - 8)
    menu.foot:SetText((RL.Version and RL.Version() or "") .. "  .  /rlite help")
    menu.setLink:ClearAllPoints(); menu.setLink:SetPoint("TOPRIGHT", -12, yy - 6)
    menu:SetHeight(-yy + 30)
  end
  menu.Layout(false)
end

RL.MenuRefresh = function() RefreshMenu() end

-- ===== Settings window (0.41, cleaner in 0.45) =====
-- Topics down the left, the settings of the one picked on the right, a search box on top that looks through every
-- topic. Each line has its name and, under it in grey, what it does. On / off is a switch, a choice is a value to
-- click through, an action is a button on the right. Section titles split a long page, the mouse wheel scrolls it.
-- Look shows every skin as a small card. Every line still calls the same functions as the old Menu buttons did.
local settings
local SROWS, SROWH = 9, 46
local SW, SH = 720, 520
local TOPICS = { "Guide & route", "Quests", "Arrow", "World map", "XP bar", "Helpers", "Market", "Look", "Advanced" }
-- the names older code (and /rlite settings NAME) used for the topics
local TOPIC_ALIAS = { guide = "Guide & route", route = "Guide & route", ["quest tracker"] = "Quests", ["quest list"] = "Quests",
  quests = "Quests", tracker = "Quests", map = "World map", ["world map"] = "World map", skin = "Look", skins = "Look" }

local function Toggle(label, get, set, tip) return { kind = "toggle", label = label, get = get, set = set, tip = tip } end
-- 0.54: opts = { {"Shown", "value"}, ... } (2 to 4): the choice shows as a small switch with every option; a click on
-- one steps the choice round until it shows that value
local function Choice(label, value, click, tip, opts) return { kind = "choice", label = label, value = value, click = click, tip = tip, opts = opts } end
local function Action(label, click, tip, button) return { kind = "action", label = label, click = click, tip = tip, button = button } end
local function Note(label) return { kind = "note", label = label } end
local function Section(label) return { kind = "note", label = label, section = true } end
local function F(name, ...) local fn = RL[name]; if fn then return fn(...) end end

-- Look: the skins, four cards to a line
local function SkinCards()
  local out, row = {}, nil
  for _, e in ipairs((RL.SkinList and RL.SkinList()) or {}) do
    if not row or #row.cards == 4 then row = { kind = "cards", label = "", cards = {} }; out[#out + 1] = row end
    row.cards[#row.cards + 1] = e
  end
  return out
end

local function TopicBody(topic)
  local L = {}
  if topic == "Guide & route" then
    L[#L + 1] = Section("Guide")
    L[#L + 1] = Choice("Hardest quest suggested", function() return RL.DifficultyLabel and (RL.DifficultyLabel():gsub("^Hardest suggested:%s*", "")) or "" end,
      function() F("DifficultyCycle") end, "Anything harder than this is marked 'too hard' and never suggested.")
    L[#L + 1] = Toggle("Show quest XP", function() return F("XPEnabled") end, function() F("XPToggle") end,
      "Shows, in purple, the experience each quest gives you right now.")
    L[#L + 1] = Toggle("Dungeon mode", function() return F("DungeonModeEnabled") end, function() F("DungeonModeToggle") end,
      "Inside a dungeon, your tracker shows only that dungeon's quests.")
    L[#L + 1] = Action("Restart the guide", function() GoTo(1) end, "Goes back to step 1 of the route you are on.", "Restart")
    L[#L + 1] = Choice("Guide", function() return RL.GuideModeLabel() end, function() RL.GuideModeCycle() end,
      "Start: levels 1-12, then you pick zones. Full: a zone guide to 60. Off: the zone picker only.",
      { { "Start", "start routes" }, { "Full 1-60", "full 1-60 guide" }, { "Off", "off (zone picker)" } })
    -- 0.47.9
    L[#L + 1] = Section("Route from my quest log")
    L[#L + 1] = Toggle("Plan from my quest log", function() return F("LogRouteOn") end, function() F("LogRouteToggle") end,
      "The route goes through every zone your log quests need, in the best travel order, and does their objectives and turn-ins.")
    L[#L + 1] = Toggle("Pick up quests on the way", function() return F("LogPickupsOn") end, function() F("LogPickupsToggle") end,
      "With the route from your log: also take the new quests whose giver is close to where the route goes.")
    L[#L + 1] = Section("Start routes (levels 1-" .. tostring(RL.START_ROUTE_MAX or 12) .. ")")
    local keys = {}
    for k in pairs(RL.routes or {}) do if RL.RouteForMySide(k) then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, key in ipairs(keys) do
      L[#L + 1] = Choice(ShortRouteName(RL.routes[key].name), function() return db and db.route == key and "|cff40ff40following|r" or "start" end,
        function() db.route = key; GoTo(1) end, "Restarts the guide at step 1 on this route.")
    end
  elseif topic == "Quests" then
    L[#L + 1] = Section("Quest tracker")
    L[#L + 1] = Toggle("Show RouteLite's quest tracker", function() return F("TrackerIsShown") end, function() F("TrackerToggle") end,
      "Your own quest window: the quests in your log with live objectives, and the planned route.")
    L[#L + 1] = Toggle("Hide the game's own tracker", function() return F("BlizzTrackerIsOn") end, function() F("BlizzTrackerToggle") end,
      "The game's quest tracker is kept out of sight. Off: it is left alone.")
    L[#L + 1] = Choice("Sort", function() return (RL.TrackerSortMode and RL.TrackerSortMode() == "log") and "quest log" or "recent progress" end,
      function() F("TrackerSortToggle") end, "Recent progress: the quests that just moved on come first. Quest log: the order of your log.",
      { { "Recent", "recent progress" }, { "Quest log", "quest log" } })
    L[#L + 1] = Choice("Layout", function() return RL.TabsMode() and "tabs" or "column" end, function() RL.TabsToggle() end,
      "Column: the guide, your quest window and the quests here are stacked. Tabs: they share one window.",
      { { "Column", "column" }, { "Tabs", "tabs" } })
    L[#L + 1] = Toggle("Countdown on timed quests", function() return RL.HelperOn and RL.HelperOn("timed") end,
      function() F("HelperToggle", "timed") end, "The time left on a timed quest, with a warning at 5 and 1 minute.")
    L[#L + 1] = Section("Quest list")
    L[#L + 1] = Toggle("Show the quest list", function() return F("AvailIsShown") end, function() F("AvailCommand", "") end,
      "The window listing the quests you can get here.")
    L[#L + 1] = Choice("Low-level quests", function() return F("LowQuestLabel") end, function() F("LowQuestCycle") end,
      "Grey (and green) quests give little XP: hidden from Quests here, the arrow, the map and the giver preview. Your log is never touched.")
    L[#L + 1] = Action("Why is a quest missing?", function() F("AvailCommand", "where") end,
      "Prints your zone and how the nearby quests are matched, in chat.", "Show")
    L[#L + 1] = Toggle("Forever quests only", function() return F("ForeverStrictOn") end, function() F("ForeverStrictToggle") end,
      "Off: Classic + Forever quests. On: hides about 780 Classic quests that Forever may have removed. A few may still exist.")
    L[#L + 1] = Choice("Seasonal quests", function() return F("SeasonLabel") end, function() F("SeasonToggle") end,
      "Holiday quests (Winter Veil, Hallow's End, Darkmoon Faire...) show only while the game's calendar says the event runs, or once you meet their giver. Or always.")
    -- 0.47.9: quests you cannot take, hidden by hand (right-click in the quest list) or learned from their giver
    L[#L + 1] = Section("Hidden quests")
    L[#L + 1] = Toggle("Learn from quest givers", function() return F("LearnGiversOn") end, function() F("LearnGiversToggle") end,
      "When a quest giver does not offer a quest RouteLite expected (you have the level), that quest is hidden for this character.")
    local hidden = (RL.HiddenQuestList and RL.HiddenQuestList()) or {}
    if #hidden == 0 then
      L[#L + 1] = Note("No hidden quests. Right-click a quest in the quest list to hide one you cannot take.")
    else
      L[#L + 1] = Action(("Show all %d again"):format(#hidden), function() F("QuestUnhideAll") end,
        "Brings every hidden quest back into your lists.", "Show all")
      for _, q in ipairs(hidden) do
        L[#L + 1] = Action(q.name, function() F("QuestUnhide", q.id) end,
          q.how == "giver" and ((q.npc or "Its giver") .. " did not offer it to you.") or "You hid it.", "Show")
      end
    end
  elseif topic == "Arrow" then
    L[#L + 1] = Toggle("Direction arrow", function() return F("ArrowIsOn") end, function() F("ArrowToggle") end,
      "An arrow pointing at where to go next. Its colour follows the skin.")
    L[#L + 1] = Choice("The arrow follows", function() return F("RouteEnabled") and "best route" or "closest giver" end,
      function() F("RouteToggle") end, "Best route: the shortest plan for everything around here. Closest giver: the nearest quest.",
      { { "Best route", "best route" }, { "Closest", "closest giver" } })
    L[#L + 1] = Choice("Arrow look", function() return (F("ArrowLook") == "card") and "window" or "floating" end,
      function() F("ArrowLookSet", (F("ArrowLook") == "card") and "float" or "card") end,
      "Floating: just the arrow, the distance and where it goes; hover it for Skip, Share and close. Window: all of it in a box.",
      { { "Floating", "floating" }, { "Window", "window" } })
    L[#L + 1] = Choice("Arrow style", function() return F("ArrowStyleClassic") and "classic" or "the skin's" end,
      function() F("ArrowStyleToggle") end, "The full skins have an arrow of their own (compass, seal, spearhead...). Classic keeps the usual arrow.",
      { { "Skin's", "the skin's" }, { "Classic", "classic" } })
    L[#L + 1] = Choice("When dead", function() return (RL.GhostMode and RL.GhostMode() == "healer") and "spirit healer" or "your corpse" end,
      function() F("GhostModeToggle") end, "Where the arrow leads a ghost.",
      { { "Corpse", "your corpse" }, { "Healer", "spirit healer" } })
  elseif topic == "World map" then
    L[#L + 1] = Toggle("Quest icons on the world map", function() return F("QuestMapOn") end, function() F("QuestMapToggle") end,
      "! where to pick up a quest, ? where to turn one in, dots for objectives. Off by itself while Questie runs.")
    L[#L + 1] = Toggle("   A pin for each objective", function() return F("MapPinsEach") end, function() F("MapPinsEachToggle") end,
      "A big pin where each thing to kill, click or loot is most, a dot in the quest's colour at every other spawn. Off: one pin per area.")
    L[#L + 1] = Toggle("   Quest pins on the minimap", function() return F("MiniPinsOn") end, function() F("MiniPinsToggle") end,
      "The same pins and dots around you on the minimap. They turn with it and fade near the edge.")
    L[#L + 1] = Choice("   Pin size", function() return F("MapPinScaleName") end, function() F("MapPinScaleCycle") end,
      "How big the quest pins and dots are on the world map.", { { "Small", "small" }, { "Normal", "normal" }, { "Large", "large" } })
    L[#L + 1] = Toggle("Zone box on the world map", function() return F("MapBoxOn") end, function() F("MapBoxToggle") end,
      "A small box in a corner of the world map: the zone's quests, your log quests, XP, the trip and the best grind spot.")
    L[#L + 1] = Toggle("Dungeon entrances on the map", function() return F("DungeonPinsOn") end, function() F("DungeonPinsToggle") end,
      "A portal icon with the name and levels at each dungeon entrance. Click for the arrow, Shift-click for its page.")
    -- 0.43: mob grinding map
    L[#L + 1] = Toggle("Mob grinding map", function() return F("GrindOn") end, function() F("GrindToggle") end,
      "Coloured squares where mobs give the most XP for your level (green some, yellow good, orange best). /rlite grind lists them.")
    if RL.GrindOn and RL.GrindOn() then
      L[#L + 1] = Toggle("   Count elites", function() return F("GrindElites") end, function() F("GrindElitesToggle") end,
        "Elite mobs give twice the XP but are much harder alone.")
      L[#L + 1] = Choice("   Mob levels", function() return F("GrindRangeLabel") end, function() F("GrindRangeCycle") end,
        "Which mob levels count, from your own level.")
      L[#L + 1] = Choice("   Opacity", function() return F("GrindAlphaLabel") end, function() F("GrindAlphaCycle") end,
        "How strong the squares are on the map.")
    end
  elseif topic == "XP bar" then
    local function T(label, k, tip) return Toggle(label, function() return RL.XPBarOpt and RL.XPBarOpt(k) end, function() F("XPBarToggle", k) end, tip) end
    L[#L + 1] = Toggle("Quest XP on the bar (green part)", function() return RL.HelperOn and RL.HelperOn("xpbar") end,
      function() F("HelperToggle", "xpbar") end, "A green part on the game's XP bar: the XP of the quests ready to turn in.")
    L[#L + 1] = T("Text on the bar", "text", "A short line written on the game's XP bar. The bar itself is never hidden or moved.")
    L[#L + 1] = Toggle("RouteLite XP bar (skinned)", function() return RL.SkinXPBarOn and RL.SkinXPBarOn() end,
      function() F("SkinXPBarToggle") end, "A second XP bar drawn in your skin's style (blocks, tube, ribbon...), with quest XP and kills to level. The game's own bar is never touched. Drag it to move it.")
    if RL.XPBarOpt and RL.XPBarOpt("text") then
      L[#L + 1] = Section("What the text shows")
      L[#L + 1] = T("   Percent of the level", "pct", "How far into the level you are.")
      L[#L + 1] = T("   XP left", "left", "The experience still needed for the next level.")
      L[#L + 1] = T("   Quests ready (+XP)", "ready", "How many quests can be turned in, and their XP.")
      L[#L + 1] = T("   Kills to level", "kills", "About how many kills to the next level, rested XP counted.")
      L[#L + 1] = T("   Rested XP", "rested", "Your rested bonus.")
      L[#L + 1] = T("   Quests that open at next level", "nextq", "How many quests you could take once you reach the next level.")
      L[#L + 1] = Choice("   Show text", function() return F("XPBarShowLabel") end, function() F("XPBarShowCycle") end,
        "Always, only while the mouse is over the bar, or only out of combat.")
      L[#L + 1] = Choice("   Text position", function() return F("XPBarPosLabel") end, function() F("XPBarPosCycle") end,
        "On the bar, just above it or just below it (above and below never cover the bar).")
      L[#L + 1] = Choice("   Text size", function() return F("XPBarSizeLabel") end, function() F("XPBarSizeCycle") end,
        "Small, normal or large letters.")
    end
    L[#L + 1] = Section("Kills")
    L[#L + 1] = Choice("Kills counted for", function() return F("XPBarForLabel") end, function() F("XPBarForCycle") end,
      "The mob the kill count uses: a mob of your level, your current target, or the best grind spot near you.")
    L[#L + 1] = T("Kills and quests in the bar's tooltip", "tip", "Hover the bar: kills to level, and the quests that open at the next level.")
  elseif topic == "Helpers" then
    -- 0.52: in sections, so the page reads by what each helper is for
    local byKey = {}
    for _, h in ipairs((RL.HelperList and RL.HelperList()) or {}) do byKey[h.key] = h end
    local function H(key)
      local h = byKey[key]
      if h then L[#L + 1] = Toggle(h.label, function() return RL.HelperOn(h.key) end, function() RL.HelperToggle(h.key) end, h.tip) end
    end
    L[#L + 1] = Section("Tooltips")
    H("tips"); H("giver"); H("gear"); H("disenchant"); H("plates")
    L[#L + 1] = Section("Merchants")
    H("sell"); H("repair"); H("restock")
    L[#L + 1] = Action("Restock list", function() F("RestockCommand", "list") end, "Lists your restock items in chat. Add one: /rlite restock [item] 200", "List")
    H("warn")
    L[#L + 1] = Section("Alerts")
    H("rares"); H("rareSound"); H("rareMap"); H("campfire"); H("sleepbag")
    L[#L + 1] = Section("Gold farming")
    L[#L + 1] = Action("What do you want to farm today?", function() F("GoldPlanOpen") end,
      "Gold or an item (cloth, leather...): the best spots near you, per hour, a goal with a countdown. /rlite want silk cloth 40", "Open")
    L[#L + 1] = Toggle("Count skinning", function() return F("GoldSkinOn") end, function() F("GoldSkinToggle") end,
      "Adds the leather and hides of a skinned mob to its value. On by itself when you know Skinning.")
    L[#L + 1] = Action("Forget my loot records", function() F("GoldLootForgetAsk") end,
      "RouteLite learns what each mob drops for you and blends it in after about 50 kills. This starts over.", "Forget...")
  elseif topic == "Market" then
    L[#L + 1] = Toggle("AH price on item tooltips", function() return RL.HelperOn and RL.HelperOn("ahtips") end,
      function() F("HelperToggle", "ahtips") end, "The latest scan price on one line. Hold Shift: what your stack, all you own and a full stack are worth.")
    L[#L + 1] = Toggle("Fill the sell price (old auction house)", function() return RL.HelperOn and RL.HelperOn("ahsell") end,
      function() F("HelperToggle", "ahsell") end, "Old auction house only. Forever's own sell box already suggests the price.")
    -- 0.53: how the price chart is drawn (the same buttons sit under the chart)
    L[#L + 1] = Section("Price chart")
    L[#L + 1] = Choice("Chart style", function() return F("MarketChartStyleLabel") or "" end, function() F("MarketChartOpt", "style") end,
      "Line, range bars (low to high, a dot for the last price), candles, or the days as a table.",
      { { "Line", "Line" }, { "Range", "Range" }, { "Candle", "Candle" }, { "Table", "Table" } })
    L[#L + 1] = Toggle("How many were listed", function() return RL.MarketChartOn and RL.MarketChartOn("vol") end,
      function() F("MarketChartOpt", "vol") end, "Bars along the bottom of the chart.")
    L[#L + 1] = Toggle("Average price line", function() return RL.MarketChartOn and RL.MarketChartOn("avg") end,
      function() F("MarketChartOpt", "avg") end, "A dashed line at the average price of the days shown.")
    L[#L + 1] = Toggle("Low to high band", function() return RL.MarketChartOn and RL.MarketChartOn("band") end,
      function() F("MarketChartOpt", "band") end, "Price line only: a soft bar from each day's lowest to highest price.")
    L[#L + 1] = Choice("Days shown", function() return (RL.MarketChartDays and RL.MarketChartDays() == 3) and "last 3" or "week" end,
      function() F("MarketChartOpt", "days") end, "The whole week, or only the last 3 days.",
      { { "Week", "week" }, { "3 days", "last 3" } })
    L[#L + 1] = Toggle("Small charts in the list", function() return RL.MarketSparkOn and RL.MarketSparkOn() end,
      function() RouteLiteDB.marketSpark = (not (RL.MarketSparkOn and RL.MarketSparkOn())) or nil; if RL.MarketViewRefresh then RL.MarketViewRefresh() end end,
      "A tiny line of each item's week beside its name.")
    L[#L + 1] = Action("Open the charts", function() F("MarketChartOpen") end, "Every item you priced, with its week.", "Open")
    L[#L + 1] = Action("Open the Market window", function() F("MarketOpen") end, "Scans, export and the week's biggest moves.", "Open")
    L[#L + 1] = Note("|cff9d9d9dProfession guides: wow-professions.com/forever|r")
  elseif topic == "Look" then
    L[#L + 1] = Section("Skin")
    for _, row in ipairs(SkinCards()) do L[#L + 1] = row end
    L[#L + 1] = Toggle("Skin font", function() return F("SkinFontOn") end, function() F("SkinFontToggle") end,
      "The full skins (Forge to Goblin) bring their own lettering. Off: every window keeps the game's font.")
    L[#L + 1] = Toggle("Flat buttons", function() return F("ButtonsFlat") end, function() F("ButtonLookToggle") end,
      "The clean look: flat buttons in the skin's colours. Off: the game's own red buttons.")
    L[#L + 1] = Toggle("Hero Book pictures", function() return F("HeroBookPictures") end, function() F("HeroBookPicturesToggle") end,
      "Book covers on the Hero Book's shelf and a picture at the start of each chapter. Off: text only.")
    L[#L + 1] = Section("Windows")
    L[#L + 1] = Action("Put windows back", function() F("WindowsReset") end, "Moves every RouteLite window back to its usual place.", "Reset")
    L[#L + 1] = Note("|cff9d9d9dSizes: /rlite size [window] N, or the corner grip of each window.|r")
    L[#L + 1] = Section("Chat")
    L[#L + 1] = Action("Set up chat tabs", function() F("ChatSetup") end,
      "General, Whispers, Guild, Party, Loot, Trade/LFG and Auctions (only auction house lines: sold, expired, outbid) tabs. Your other tabs and the Combat Log are left alone.", "Set up")
    L[#L + 1] = Action("Remove RouteLite chat tabs", function() F("ChatRemoveAsk") end, "Closes the Whispers, Guild, Party, Loot, Trade/LFG and Auctions tabs and puts things back in the main tab.", "Remove...")
  elseif topic == "Advanced" then
    L[#L + 1] = Section("Checks")
    L[#L + 1] = Action("Why is a quest missing?", function() F("AvailCommand", "where") end, "Your zone and how nearby quests are matched, in chat.", "Show")
    L[#L + 1] = Action("Forget the flight paths", function() F("FlightsForgetAsk") end, "Forgets the flight masters RouteLite saw you learn.", "Forget...")
    -- 0.44.0: memory
    L[#L + 1] = Section("Memory")
    L[#L + 1] = Choice("In use now", function() return F("MemLabel") or "" end, function() F("MemClean") end,
      "What RouteLite uses right now. Click to empty its caches (they come back by themselves when needed).")
    L[#L + 1] = Action("Reload UI", function() F("MemReloadAsk") end, "Reloads the interface (same as /reload): RouteLite starts fresh with the least memory.", "Reload...")
    L[#L + 1] = Toggle("Keep quests of other races and classes", function() return F("AllQuestsOn") end, function() F("AllQuestsToggle") end,
      "Off: at login RouteLite forgets the quests your character can never do, to use less memory. Takes effect after a reload.")
    -- 0.52: where RouteLite's information comes from, in one place instead of in each tip
    L[#L + 1] = Section("Credits")
    L[#L + 1] = Action("Data sources and licences", function() F("CreditsPrint") end, "Who made the quest, item, drop and guide information RouteLite uses, and their licences. In chat.", "Show")
    L[#L + 1] = Section("For testing")
    L[#L + 1] = Action("Check route names", function() F("CheckRoute") end, "For testing: checks every quest and NPC name the route uses. Result in chat.", "Check")
  end
  return L
end
-- ===== 0.53: Reset this page =====
-- What each topic saves (nil = as at install). The default of each line is found by clearing these keys for a moment
-- and reading the lines again; Reset then uses each line's own switch or choice until it shows that default, so every
-- change is applied the same way as a click.
local RESET = {
  ["Guide & route"] = { db = { "maxAhead", "showXP", "dungeonMode", "guideMode", "logRoute", "logPickups" } },
  ["Quests"] = { db = { "hideBlizz", "trackerSort", "tabsMode", "lowQuests", "foreverStrict", "seasonAll", "learnGivers" }, helpers = { "timed" } },
  ["Arrow"] = { db = { "arrow", "gps", "arrowStyle", "arrowLook", "ghostTarget" } },
  ["World map"] = { db = { "questMap", "mapPinsEach", "mapPinScale", "miniPins", "mapBox", "dungeonPins", "grindMap", "grindElites", "grindRange", "grindAlpha" } },
  ["XP bar"] = { db = { "xpbar", "skinXPBar" }, helpers = { "xpbar" } },
  ["Helpers"] = { db = { "goldSkin" }, helpers = { "tips", "giver", "plates", "sell", "repair", "restock", "warn", "rares",
    "rareSound", "rareMap", "gear", "disenchant", "campfire", "sleepbag" } },
  ["Market"] = { db = { "chartStyle", "chartVol", "chartAvg", "chartBand", "chartDays", "marketSpark" }, helpers = { "ahtips", "ahsell" } },
  ["Look"] = { db = { "skinFont", "buttonLook", "heroPictures" } },
  ["Advanced"] = { db = { "allQuests" } },
}
RL.SETTINGS_RESET = RESET

local function LineValue(l)
  if l.kind == "toggle" then local ok, v = pcall(l.get); return ok and tostring(v and true or false) or "?" end
  if l.kind == "choice" then local ok, v = pcall(l.value); return ok and tostring(v) or "?" end
end
local NOT_SETTING = { ["In use now"] = true }       -- a reading, not a setting
local function Values(topic)
  local out = {}
  for _, l in ipairs(TopicBody(topic)) do
    local v = not NOT_SETTING[l.label or ""] and LineValue(l)
    if v and l.label then out[l.label] = v end
  end
  return out
end
-- { [label] = value at install } for the lines of a topic
function RL.SettingsDefaults(topic)
  local r = RESET[topic]
  if not (r and RouteLiteDB) then return {} end
  local saved, savedH = {}, {}
  for _, k in ipairs(r.db or {}) do saved[k] = RouteLiteDB[k]; RouteLiteDB[k] = nil end
  local h = RouteLiteDB.helpers
  if h then for _, k in ipairs(r.helpers or {}) do savedH[k] = h[k]; h[k] = nil end end
  local ok, d = pcall(Values, topic)
  for _, k in ipairs(r.db or {}) do RouteLiteDB[k] = saved[k] end
  if h then for _, k in ipairs(r.helpers or {}) do h[k] = savedH[k] end end
  return ok and d or {}
end
-- how many lines of the topic differ from the install
function RL.SettingsChanged(topic)
  local d, n = RL.SettingsDefaults(topic), 0
  for label, v in pairs(Values(topic)) do if d[label] ~= nil and d[label] ~= v then n = n + 1 end end
  if topic == "Look" and RouteLiteDB and RouteLiteDB.theme ~= nil then n = n + 1 end
  return n
end
function RL.SettingsReset(topic)
  local d = RL.SettingsDefaults(topic)
  for _ = 1, 3 do                                    -- again: a switch can show or hide the lines under it
    for _, l in ipairs(TopicBody(topic)) do
      local want = l.label and d[l.label]
      if want and LineValue(l) ~= want then
        if l.kind == "toggle" then pcall(l.set)
        else for _ = 1, 8 do pcall(l.click); if LineValue(l) == want then break end end end
      end
    end
  end
  if topic == "Look" and RouteLiteDB and RouteLiteDB.theme ~= nil and RL.SkinSet then RL.SkinSet("auto") end
  RL.Print(("%s settings are back to default."):format(topic))
  if RL.SettingsRefresh then RL.SettingsRefresh() end
end

local function TopicLines(topic)
  local L = TopicBody(topic)
  if RESET[topic] then
    local n = RL.SettingsChanged(topic)
    L[#L + 1] = Section("Reset")
    L[#L + 1] = Action(n == 0 and "Reset this page (all at default)" or ("Reset this page (%d changed)"):format(n),
      function()
        RL.Confirm(("Put every %s setting back to how it was at install?"):format(topic), "Reset", function() RL.SettingsReset(topic) end)
      end, "Puts this page's settings back to how they were when you installed RouteLite. Asks first.", "Reset...")
  end
  return L
end
RL.SettingsTopicLines = TopicLines
RL.SETTINGS_TOPICS = TOPICS

-- every topic's lines that match the search, under the topic's name
local function SearchLines(q)
  q = q:lower()
  local L = {}
  for _, t in ipairs(TOPICS) do
    local hits = {}
    for _, l in ipairs(TopicLines(t)) do
      if l.kind ~= "note" and l.kind ~= "cards" then
        local hay = ((l.label or "") .. " " .. (l.tip or "")):lower()
        if hay:find(q, 1, true) then hits[#hits + 1] = l end
      end
    end
    if t == "Look" then
      for _, e in ipairs((RL.SkinList and RL.SkinList()) or {}) do
        if e.label:lower():find(q, 1, true) or ("skin"):find(q, 1, true) then
          hits[#hits + 1] = Choice(e.label .. " skin", function() return RL.SkinChosen() == e.key and "|cff40ff40in use|r" or "use" end,
            function() RL.SkinSet(e.key) end, "Every RouteLite window in this skin.")
        end
      end
    end
    if #hits > 0 then
      L[#L + 1] = Section(t)
      for _, h in ipairs(hits) do L[#L + 1] = h end
    end
  end
  if #L == 0 then L[1] = Note("|cff9d9d9dNothing matches. Try arrow, xp, skin, map, chat...|r") end
  return L
end

local function Shade(t, r, g, b, a) if t.SetColorTexture then t:SetColorTexture(r, g, b, a) else t:SetTexture(r, g, b, a) end end
local function Accent() local c = RL.SkinBarColor and RL.SkinBarColor(); return c or { 1, 0.82, 0 } end

function RL.SettingsRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (settings and settings:IsShown()) then return end
  local acc = Accent()
  local searching = settings.search and settings.search ~= ""
  for i, b in ipairs(settings.cats) do
    local on = (not searching) and TOPICS[i] == settings.topic
    b.text:SetText(on and ("|cffffd100" .. TOPICS[i] .. "|r") or TOPICS[i])
    b.sel:SetShown(on); b.bar:SetShown(on)
    Shade(b.bar, acc[1], acc[2], acc[3], 1)
  end
  settings.head:SetText(searching and ("Search: " .. settings.search) or settings.topic)
  local lines = searching and SearchLines(settings.search) or TopicLines(settings.topic)
  settings.lines = lines
  local maxOff = math.max(0, #lines - SROWS)
  settings.offset = math.min(math.max(0, settings.offset or 0), maxOff)
  -- 0.54: the scroll bar says it; the "more below" words are gone
  settings.more:SetShown(false)
  settings.less:SetShown(false)
  if settings.scrollBar then settings.scrollBar.Update(settings.offset, #lines) end
  local cur = RL.SkinChosen and RL.SkinChosen()
  for i, r in ipairs(settings.rows) do
    local l = lines[i + settings.offset]
    r.line = l
    r.box:Hide(); r.check:Hide(); r.knob:Hide(); r.btn:Hide(); r.pill:Hide(); r.rule:Hide()
    for _, g in ipairs(r.segs) do g:Hide() end
    for _, c in ipairs(r.cards) do c:Hide() end
    r.text:SetText(""); r.value:SetText(""); r.desc:SetText("")
    r.text:ClearAllPoints()
    if l then
      r:Show()
      local indent = (l.label or ""):match("^(%s+)") and 18 or 0
      r.text:SetPoint("TOPLEFT", indent, -6); r.desc:SetPoint("TOPLEFT", indent, -22)
      if l.kind ~= "note" and l.kind ~= "cards" then r.desc:SetText(l.tip or "") end
      if l.kind == "toggle" then
        local on = l.get() and true or false
        r.box:Show(); r.knob:Show(); r.check:SetShown(on)
        Shade(r.check, acc[1], acc[2], acc[3], 1)
        Shade(r.box, 1, 1, 1, on and 0 or 0.13)
        r.knob:ClearAllPoints(); r.knob:SetPoint("RIGHT", r.box, "RIGHT", on and -2 or -16, 0)
        r.text:SetText(l.label)
      elseif l.kind == "choice" then
        r.text:SetText(l.label)
        local cur = tostring(l.value() or "")
        if l.opts then
          -- the small switch: every option, the one in use lit
          local x = -4
          for k = #l.opts, 1, -1 do
            local g, o = r.segs[k], l.opts[k]
            local w = math.max(44, math.min(84, #o[1] * 7 + 14))
            g:SetWidth(w); g:ClearAllPoints(); g:SetPoint("RIGHT", r, "RIGHT", x, 0)
            g.opt, g.on = o, (o[2]:lower() == cur:lower())
            g.text:SetText(g.on and ("|cffffd100" .. o[1] .. "|r") or ("|cffa89f88" .. o[1] .. "|r"))
            Shade(g.bg, acc[1], acc[2], acc[3], g.on and 0.22 or 0.05)
            g:Show()
            x = x - w - 2
          end
        else
          r.pill:Show()
          r.value:SetText("|cffffd100" .. cur:sub(1, 1):upper() .. cur:sub(2) .. "|r  |cff9d9d9dv|r")
        end
      elseif l.kind == "action" then
        r.text:SetText(l.label)
        r.btn:Show(); r.btn:SetText(l.button or "Go")
      elseif l.kind == "cards" then
        for k, e in ipairs(l.cards) do
          local c = r.cards[k]
          c.key = e.key
          local fill, border, bar, band = RL.SkinPreview(e.key == "auto" and nil or e.key)
          Shade(c.swatch, fill[1], fill[2], fill[3], 1)
          Shade(c.edge, border[1], border[2], border[3], math.max(0.35, border[4] or 1))
          Shade(c.bar, bar[1], bar[2], bar[3], 1)
          if band then Shade(c.band, band[1], band[2], band[3], 1); c.band:Show() else c.band:Hide() end
          c.sel:SetShown(e.key == cur)
          Shade(c.sel, acc[1], acc[2], acc[3], 1)
          c.label:SetText((e.key == cur and "|cffffd100" or "") .. e.label .. (e.key == cur and "|r" or ""))
          c:Show()
        end
      else
        r.text:SetText(l.label)
        if l.section then
          r.text:SetText("|cffc9a227" .. (l.label or ""):upper() .. "|r")
          r.rule:Show()
        end
      end
    else
      r:Hide()
    end
  end
  if settings.foot then
    local v = RL.Version()
    local mem = RL.MemLabel and RL.MemKB and RL.MemKB() and RL.MemLabel() or nil
    settings.foot:SetText("|cff9d9d9d" .. (v ~= "" and ("RouteLite " .. v) or "RouteLite") .. (mem and ("  -  " .. mem) or "") .. "|r")
  end
end

function RL.SettingsOpen(topic)
  if not settings then
    local s = CreateFrame("Frame", "RouteLiteSettings", UIParent, "BackdropTemplate")
    settings = s
    s:SetSize(SW, SH); s:SetPoint("CENTER", UIParent, "CENTER", 0, 40); s:SetFrameStrata("DIALOG")
    if RL.Style then RL.Style(s, 0.97) end
    s:SetMovable(true); s:EnableMouse(true); s:SetClampedToScreen(true); s:RegisterForDrag("LeftButton")
    s:SetScript("OnDragStart", s.StartMoving)
    s:SetScript("OnDragStop", s.StopMovingOrSizing)
    s.title = s:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    s.title:SetPoint("TOPLEFT", 14, -14); s.title:SetText("RouteLite settings")
    if RL.AddCloseX then RL.AddCloseX(s, function() s:Hide() end, "Close", "Closes the settings.") end
    RL.AddHelpQ(s, "settings")
    -- search
    local e = CreateFrame("EditBox", "RouteLiteSettingsSearch", s, "InputBoxTemplate")
    s.searchBox = e
    e:SetSize(300, 20); e:SetPoint("TOPLEFT", 190, -10); e:SetAutoFocus(false)
    if e.SetMaxLetters then e:SetMaxLetters(30) end
    e.hint = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    e.hint:SetPoint("LEFT", 4, 0); e.hint:SetText("Search a setting (arrow, xp, skin...)")
    e:SetScript("OnTextChanged", function(self)
      local t = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
      s.search = t; s.offset = 0
      self.hint:SetShown(t == "")
      RL.SettingsRefresh()
    end)
    e:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- the line under the title bar and the one between the topics and the page
    s.top = s:CreateTexture(nil, "ARTWORK"); s.top:SetPoint("TOPLEFT", 8, -38); s.top:SetPoint("TOPRIGHT", -8, -38); s.top:SetHeight(1)
    Shade(s.top, 1, 1, 1, 0.08)
    s.side = s:CreateTexture(nil, "ARTWORK"); s.side:SetPoint("TOPLEFT", 170, -38); s.side:SetPoint("BOTTOMLEFT", 170, 8); s.side:SetWidth(1)
    Shade(s.side, 1, 1, 1, 0.08)
    s.cats = {}
    for i, name in ipairs(TOPICS) do
      local b = CreateFrame("Button", nil, s)
      b:SetSize(156, 26); b:SetPoint("TOPLEFT", 8, -46 - (i - 1) * 28)
      b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(b); Shade(b.sel, 1, 1, 1, 0.07)
      b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetPoint("TOPLEFT", 0, 0); b.bar:SetPoint("BOTTOMLEFT", 0, 0); b.bar:SetWidth(3)
      b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      b.text:SetPoint("LEFT", 12, 0); b.text:SetWidth(140); b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
      b:SetScript("OnClick", function()
        s.topic = name; s.offset = 0
        if s.search and s.search ~= "" then s.searchBox:SetText(""); s.search = "" end
        RL.SettingsRefresh()
      end)
      s.cats[i] = b
    end
    s.foot = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.foot:SetPoint("BOTTOMLEFT", 16, 14); s.foot:SetWidth(150); s.foot:SetJustifyH("LEFT"); s.foot:SetWordWrap(false)
    s.head = s:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    s.head:SetPoint("TOPLEFT", 190, -50); s.head:SetWidth(500); s.head:SetJustifyH("LEFT"); s.head:SetWordWrap(false)
    s.less = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.less:SetPoint("TOPRIGHT", -20, -52); s.less:SetText("scroll up")
    s.more = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.more:SetPoint("BOTTOMRIGHT", -20, 12); s.more:SetText("more below - scroll")
    s.rows = {}
    for i = 1, SROWS do
      local r = CreateFrame("Button", nil, s)
      r:SetSize(510, SROWH - 2); r:SetPoint("TOPLEFT", 190, -70 - (i - 1) * SROWH)
      r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      r.text:SetPoint("TOPLEFT", 0, -6); r.text:SetWidth(340); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
      r.desc = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      r.desc:SetPoint("TOPLEFT", 0, -22); r.desc:SetWidth(360); r.desc:SetHeight(22); r.desc:SetJustifyH("LEFT"); r.desc:SetJustifyV("TOP")
      r.desc:SetWordWrap(true)
      if r.desc.SetMaxLines then r.desc:SetMaxLines(2) end
      r.rule = r:CreateTexture(nil, "ARTWORK"); r.rule:SetPoint("BOTTOMLEFT", 0, 12); r.rule:SetPoint("BOTTOMRIGHT", 0, 12); r.rule:SetHeight(1)
      Shade(r.rule, 1, 1, 1, 0.1)
      -- switch: the track (box), its lit part (check) and the knob
      -- 0.54: smaller and lighter: on is the skin's colour, off is dark
      r.box = r:CreateTexture(nil, "ARTWORK"); r.box:SetSize(30, 16); r.box:SetPoint("RIGHT", -4, 0); Shade(r.box, 1, 1, 1, 0.13)
      r.check = r:CreateTexture(nil, "ARTWORK", nil, 1); r.check:SetAllPoints(r.box)
      r.knob = r:CreateTexture(nil, "OVERLAY"); r.knob:SetSize(12, 12); r.knob:SetPoint("RIGHT", r.box, "RIGHT", -2, 0); Shade(r.knob, 0.05, 0.05, 0.05, 1)
      -- choice: a pill holding the value
      r.pill = r:CreateTexture(nil, "ARTWORK"); r.pill:SetSize(150, 20); r.pill:SetPoint("RIGHT", -4, 0); Shade(r.pill, 1, 1, 1, 0.05)
      -- 0.54: the small switch of a choice with a few options
      r.segs = {}
      for k = 1, 4 do
        local g = CreateFrame("Button", nil, r)
        g:SetSize(60, 20)
        g.bg = g:CreateTexture(nil, "BACKGROUND"); g.bg:SetAllPoints(g)
        g.text = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); g.text:SetPoint("CENTER", 0, 0)
        g:SetScript("OnClick", function(self)
          local l = r.line
          if not (l and l.opts and self.opt) then return end
          for _ = 1, #l.opts do
            if tostring(l.value() or ""):lower() == self.opt[2]:lower() then break end
            l.click()
          end
          RefreshMenu()
          RL.SettingsRefresh()
        end)
        g:Hide()
        r.segs[k] = g
      end
      r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      r.value:SetPoint("RIGHT", -12, 0); r.value:SetWidth(136); r.value:SetJustifyH("RIGHT"); r.value:SetWordWrap(false)
      r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
      r.btn:SetSize(96, 22); r.btn:SetPoint("RIGHT", -4, 0)
      -- skin cards (Look)
      r.cards = {}
      for k = 1, 4 do
        local c = CreateFrame("Button", nil, r)
        c:SetSize(120, 42); c:SetPoint("TOPLEFT", (k - 1) * 128, -2)
        c.sel = c:CreateTexture(nil, "BACKGROUND"); c.sel:SetPoint("TOPLEFT", -2, 2); c.sel:SetPoint("BOTTOMRIGHT", 2, -2)
        c.edge = c:CreateTexture(nil, "BORDER"); c.edge:SetPoint("TOPLEFT", 0, 0); c.edge:SetSize(120, 26)
        c.swatch = c:CreateTexture(nil, "ARTWORK"); c.swatch:SetPoint("TOPLEFT", 1, -1); c.swatch:SetSize(118, 24)
        c.band = c:CreateTexture(nil, "ARTWORK", nil, 1); c.band:SetPoint("TOPLEFT", 1, -1); c.band:SetSize(118, 3)
        c.bar = c:CreateTexture(nil, "ARTWORK", nil, 2); c.bar:SetPoint("BOTTOMLEFT", c.swatch, "BOTTOMLEFT", 6, 5); c.bar:SetSize(64, 4)
        c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.label:SetPoint("BOTTOMLEFT", 0, 0); c.label:SetWidth(120); c.label:SetJustifyH("LEFT"); c.label:SetWordWrap(false)
        c:SetScript("OnClick", function(self) if self.key then RL.SkinSet(self.key); RefreshMenu(); RL.SettingsRefresh() end end)
        c:SetScript("OnEnter", function(self)
          if GameTooltip and self.key then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(RL.SkinLabel(self.key), 1, 0.82, 0)
            GameTooltip:AddLine(self.key == "auto" and "Gold for a Horde character, Alliance blue buttons for an Alliance one."
              or ("Every RouteLite window in this skin. /rlite theme " .. self.key .. " does the same."), 1, 1, 1, true)
            GameTooltip:Show()
          end
        end)
        c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        r.cards[k] = c
      end
      local function run()
        local l = r.line
        if not l then return end
        if l.kind == "toggle" then l.set() elseif l.kind == "choice" or l.kind == "action" then l.click() else return end
        RefreshMenu()
        RL.SettingsRefresh()
      end
      r:SetScript("OnClick", run)
      r.btn:SetScript("OnClick", run)
      r:SetScript("OnEnter", function(self)
        if self.line and self.line.tip and GameTooltip then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.line.label, 1, 0.82, 0)
          GameTooltip:AddLine(self.line.tip, 1, 1, 1, true); GameTooltip:Show()
        end
      end)
      r:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      s.rows[i] = r
    end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(_, delta) s.offset = (s.offset or 0) - delta * 2; RL.SettingsRefresh() end)
    if RL.ScrollBarAdd then RL.ScrollBarAdd(s, 70, SROWS, SROWH, 2) end  -- 0.47.3: a draggable bar beside the rows
    s.topic = TOPICS[1]; s.offset = 0; s.search = ""
  end
  if topic then
    local want = tostring(topic):lower()
    want = TOPIC_ALIAS[want] or want
    for _, t in ipairs(TOPICS) do if t:lower() == want:lower() then settings.topic = t; settings.offset = 0 end end
  end
  settings:Show()
  if settings.Raise then settings:Raise() end
  RL.SettingsRefresh()
  return settings
end
RL.SettingsScroll = function(n) if settings then settings.offset = (settings.offset or 0) + n; RL.SettingsRefresh() end end


-- Menu > Skin: a short list beside the Menu, one button per skin, the one in use marked with ">"
local skinPicker
local function SkinPickerRefresh()
  if not skinPicker then return end
  local cur = RL.SkinChosen()
  for _, b in ipairs(skinPicker.buttons) do
    b:SetText((b.key == cur and "> " or "   ") .. RL.SkinLabel(b.key))
  end
end
function RL.SkinPickerToggle()
  if not skinPicker then
    skinPicker = CreateFrame("Frame", "RouteLiteSkins", UIParent, "BackdropTemplate")
    skinPicker:SetFrameStrata("DIALOG")
    if RL.Style then RL.Style(skinPicker, 0.95) end
    local title = skinPicker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -8); title:SetText("Skin"); title:SetTextColor(1, 0.82, 0.2)
    RL.AddCloseX(skinPicker, function() skinPicker:Hide() end, "Close", "Closes the skin list.")
    skinPicker.buttons = {}
    local y = -28
    for _, e in ipairs(RL.SkinList()) do
      local b = CreateFrame("Button", nil, skinPicker, "UIPanelButtonTemplate")
      b:SetSize(150, 20); b:SetPoint("TOPLEFT", 10, y); b.key = e.key
      local fs = b.GetFontString and b:GetFontString()
      if fs and fs.SetWidth then fs:SetWidth(140) end
      b:SetScript("OnClick", function(self)
        RL.SkinSet(self.key)
        SkinPickerRefresh(); RefreshMenu()
      end)
      AddTooltip(b, e.label, e.key == "auto" and "Gold for a Horde character, Alliance blue buttons for an Alliance one."
        or ("Every RouteLite window in this skin. /rlite theme " .. e.key .. " does the same."))
      skinPicker.buttons[#skinPicker.buttons + 1] = b
      y = y - 22
    end
    skinPicker:SetSize(170, -y + 8)
    skinPicker:Hide()             -- a new frame starts shown in the game: the toggle below must open it, not close it
  end
  if skinPicker:IsShown() then skinPicker:Hide(); return end
  skinPicker:ClearAllPoints()
  if menu and menu:IsShown() then skinPicker:SetPoint("TOPRIGHT", menu, "TOPLEFT", -4, 0)
  else skinPicker:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
  if skinPicker.SetClampedToScreen then skinPicker:SetClampedToScreen(true) end
  SkinPickerRefresh()
  skinPicker:Show()
end
function RL.SkinPickerFrame() return skinPicker end

local function PlaceMenu()
  menu:ClearAllPoints()
  menu:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
  if menu.SetClampedToScreen then menu:SetClampedToScreen(true) end
end

local function ToggleMenu()
  if not menu then BuildMenu(); RefreshMenu(); PlaceMenu(); menu:Show(); return end
  if menu:IsShown() then
    menu:Hide()
    if skinPicker then skinPicker:Hide() end         -- the skin list goes with the Menu it came from
  else RefreshMenu(); PlaceMenu(); menu:Show() end
end

-- The windows of the block (the guide, the quest window and the zone quest list) all share this width, so their edges
-- line up when they are stacked.
RL.BLOCK_W = 348

-- Stacks the block: the guide on top, the quest window under it, the zone quest list under that. Each one takes the
-- block width and sits right against the one above, so the three read as a single column. Called again whenever one of
-- them changes height or is shown or hidden.
function RL.BlockDock()
  local under = frame
  if not under then return end
  under:SetWidth(RL.BLOCK_W)
  local tracker = RL.TrackerFrame and RL.TrackerFrame()
  -- the block shares one size (the grip in the guide's corner)
  local bs = RL.WindowScale and RL.WindowScale("block") or 1
  if tracker and tracker.SetScale then tracker:SetScale(bs) end
  local availS = RL.AvailFrame and RL.AvailFrame()
  if availS and availS.SetScale then availS:SetScale(bs) end
  -- tabs mode: only the window of the chosen tab is open under the guide (the column settings are left as they were)
  if RL.TabsMode() and frame:IsShown() then
    local t = RL.BlockTab()
    local avail0 = RL.AvailFrame and RL.AvailFrame()
    -- only a change is applied: showing a window docks the block again (its OnShow), which must not loop back here
    if tracker and tracker:IsShown() ~= (t == "tracker") then
      tracker:SetShown(t == "tracker")
      if t == "tracker" and RL.TrackerRefresh then RL.TrackerRefresh() end
    end
    if avail0 and avail0:IsShown() ~= (t == "here") then
      avail0:SetShown(t == "here")
      if t == "here" and RL.AvailRefresh then RL.AvailRefresh() end
    end
  end
  if tracker then
    tracker:SetWidth(RL.BLOCK_W)
    if tracker:IsShown() then
      tracker:ClearAllPoints(); tracker:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -2)
      under = tracker
    end
  end
  local avail = RL.AvailFrame and RL.AvailFrame()
  if avail then
    avail:SetWidth(RL.BLOCK_W)
    if avail:IsShown() then
      avail:ClearAllPoints(); avail:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -2)
    end
  end
end

-- Tabs mode: which tab is open, and the counts on the Tracker and Here tabs
function RL.GuideTabsUpdate()
  if not (frame and frame.btabs) then return end
  local t = RL.BlockTab()
  local nLog = RL.TrackerQuests and #RL.TrackerQuests() or 0
  local nHere
  if RL.AvailIndexReady and RL.AvailIndexReady() and RL.AvailGather then nHere = #RL.AvailGather("now") end
  frame.btabs.tracker:SetText(("Tracker (%d)"):format(nLog))
  frame.btabs.here:SetText(nHere and ("Here (%d)"):format(nHere) or "Here")
  for key, b in pairs(frame.btabs) do if b.SetEnabled then b:SetEnabled(key ~= t) end end
end

function RL.BlockTabSet(t)
  if not (RouteLiteDB and BLOCK_TABS[t]) then return end
  RouteLiteDB.blockTab = t
  Refresh()
end

-- Column (default) or tabs. Leaving tabs mode puts the quest window and the quest list back as the column had them.
function RL.TabsToggle(on)
  if not RouteLiteDB then return end
  if on == nil then on = not RL.TabsMode() end
  RouteLiteDB.tabsMode = on and true or nil
  if not on then
    if RL.TrackerFrame and RL.TrackerFrame() then
      if RouteLiteDB.trackerHidden then RL.TrackerFrame():Hide() elseif RL.TrackerShow then RL.TrackerShow() end
    end
    if RL.AvailSetShown and RL.AvailFrame and RL.AvailFrame() then RL.AvailSetShown(true) end
  end
  Refresh()
end

-- Hides the whole addon (the guide and the quest window below it), and brings it back
function RL.HideAll()
  if frame then frame:Hide() end
  if RL.TrackerFrame and RL.TrackerFrame() then RL.TrackerFrame():Hide() end
  if RL.PanelsCloseAll then RL.PanelsCloseAll() end
  if RL.WindowCloseAll then RL.WindowCloseAll() end
  Print("RouteLite hidden. Type /rlite to bring it back.")
end

function RL.ShowAll()
  if frame then frame:Show() end
  if RL.TrackerShow and not (RouteLiteDB and RouteLiteDB.trackerHidden) then RL.TrackerShow() end
  Refresh()
end

function RL.GuideHidden() return frame ~= nil and not frame:IsShown() end

-- A small "x" in the top-right corner of a window. Every RouteLite window that an option opens has one, so it can be
-- closed without hunting for the button that opened it.
-- 0.53: a "?" left of a window's x: hover it for 2 or 3 lines on how to use the window (RL.WINDOW_HELP[key])
RL.WINDOW_HELP = {
  guide = { "RouteLite guide", "The step you are on and what comes next. Follow the arrow.",
    "Menu: every window. The arrows step the guide back or forward." },
  tracker = { "Quest tracker", "Your quests with live progress, ready ones first.",
    "Click a quest or objective: the arrow points there. Click a zone title: fold it." },
  zonequests = { "Quests to do here", "The quests you can take around you.",
    "Click: the arrow points to its giver. Right-click: hide a quest you can't take." },
  zones = { "Choose a zone", "The zones for your level, with how many quests and how much XP.",
    "Click a zone: the steps to travel there. The quest list starts when you arrive." },
  dungeons = { "Dungeons", "The dungeons for your level and how many quests each has for you.",
    "Click a dungeon for its quests and where to pick them up." },
  places = { "Places of interest", "Innkeepers, flight masters, repair, bank and vendors, closest first.",
    "Click: go there. Shift-click: share it in party chat. Type a name to search." },
  train = { "What to train", "What your class trainer has for you now and soon, with prices.",
    "Click a trainer: go there. Shift-click: share in party chat. Red !: too expensive for now." },
  farm = { "Farm and gold", "What this farming session brings in, and gold per hour.",
    "Start, pause or start a new session at the top. Prices: your scans, else a vendor's." },
  calc = { "Calculator", "Type or click a sum, Enter for the result.", "In chat: /rlite calc 12*(3+4)" },
  herobook = { "Hero Book", "Short adventures where you are the hero, book after book. Read the page, then pick what you do.",
    "A check: a d20 plus your bonus must reach the number shown. Hover a choice for your chance. Every roll is explained." },
  settings = { "Settings", "Every setting, by topic on the left. Search finds a setting in any topic.",
    "Hover a line for what it does. Reset this page (at the bottom) puts a topic back as it was at install." },
  charts = { "Market charts", "Every item you priced. Click one for its week.",
    "Chart style and days: the switches under the chart. More options in Settings > Market." },
}
function RL.AddHelpQ(parent, key, x)
  local h = RL.WINDOW_HELP[key]
  if not (parent and h) or parent.helpQ then return parent and parent.helpQ end
  if x == "title" and not parent.titleFS then return nil end           -- placed later, once its title exists
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16)
  if x == "title" and parent.titleFS then b:SetPoint("LEFT", parent.titleFS, "RIGHT", 2, 0)   -- no room on the right
  else b:SetPoint("TOPRIGHT", type(x) == "number" and x or -22, -4) end
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", 0, 0); b.label:SetText("?"); b.label:SetTextColor(0.85, 0.75, 0.5)
  b:SetScript("OnEnter", function(self)
    self.label:SetTextColor(1, 0.9, 0.6)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(h[1], 1, 0.82, 0)
      for i = 2, #h do GameTooltip:AddLine(h[i], 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(0.85, 0.75, 0.5); if GameTooltip then GameTooltip:Hide() end end)
  b.key = key
  parent.helpQ = b
  return b
end

function RL.AddCloseX(parent, onClick, tipTitle, tipBody)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16)
  b:SetPoint("TOPRIGHT", -4, -4)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetPoint("CENTER", 0, 0); b.label:SetText("x"); b.label:SetTextColor(0.85, 0.75, 0.5)
  b:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 0.9, 0.6) end)
  b:SetScript("OnLeave", function(self) self.label:SetTextColor(0.85, 0.75, 0.5) end)
  b:SetScript("OnClick", onClick)
  if RL.AddTooltip then RL.AddTooltip(b, tipTitle or "Close", tipBody) end
  parent.closeX = b
  return b
end

-- The guide text folded away behind its header, so only the title and the step you are on stay on screen
-- (the key is guideFolded, not collapsed: the quest window already uses RouteLiteDB.collapsed for its folded zones)
function RL.GuideCollapsed() return RouteLiteDB ~= nil and RouteLiteDB.guideFolded == true end

function RL.GuideCollapse(on)
  if RouteLiteDB then RouteLiteDB.guideFolded = (on == true) end
  if frame and frame.chev then frame.chev.label:SetText(RL.GuideCollapsed() and ">" or "v") end
  Refresh()
end

local function BuildUI()
  frame = CreateFrame("Frame", "RouteLiteFrame", UIParent, "BackdropTemplate")
  frame:SetSize(RL.BLOCK_W, 110)
  -- far enough from the left edge that the panels, which open to its left, have room on screen
  frame:SetPoint("LEFT", UIParent, "LEFT", 600, 100)
  if RL.Style then RL.Style(frame, 0.75) end
  frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  local pos = RouteLiteDB and RouteLiteDB.guidePos
  if type(pos) == "table" and type(pos[1]) == "string" then
    frame:ClearAllPoints(); frame:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
  end
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    if RouteLiteDB and type(p) == "string" then RouteLiteDB.guidePos = { p, rp, x, y } end
  end)

  -- the chevron folds the guide away; the whole header is clickable for it, so it is easy to hit
  frame.chev = CreateFrame("Button", nil, frame)
  frame.chev:SetSize(16, 16); frame.chev:SetPoint("TOPLEFT", 6, -6)
  frame.chev.label = frame.chev:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  frame.chev.label:SetPoint("CENTER"); frame.chev.label:SetTextColor(1, 0.82, 0.2)
  frame.chev.label:SetText(RL.GuideCollapsed() and ">" or "v")
  frame.chev:SetScript("OnClick", function() RL.GuideCollapse(not RL.GuideCollapsed()) end)
  AddTooltip(frame.chev, "Fold the guide", "Keeps only the title, the step you are on and the Spells, Zones, Dungeons and Places buttons. Click again to unfold. The quest window below moves up with it.")

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 24, -8)
  frame.title:SetWidth(RL.BLOCK_W - 110); frame.title:SetJustifyH("LEFT"); frame.title:SetWordWrap(false)

  frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.text:SetPoint("TOPLEFT", 10, -28)
  frame.bottom = {}
  frame.text:SetWidth(RL.BLOCK_W - 28); frame.text:SetJustifyH("LEFT"); frame.text:SetWordWrap(true)
  -- the details under the step: the NPC, "Still to do", the class tip
  frame.sub = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.sub:SetWidth(RL.BLOCK_W - 24); frame.sub:SetJustifyH("LEFT"); frame.sub:SetWordWrap(true)

  -- the "Now" frame (0.29): a lightly tinted box with a gold edge, its heading, "Step 3 of 12" and the route bar
  frame.nowBg = frame:CreateTexture(nil, "BACKGROUND")
  frame.nowBg:SetColorTexture(1, 0.82, 0.2, 0.07)
  frame.nowEdge = frame:CreateTexture(nil, "ARTWORK")
  frame.nowEdge:SetWidth(2); frame.nowEdge:SetColorTexture(1, 0.82, 0.2, 0.9)
  frame.nowLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  frame.nowLabel:SetWidth(150); frame.nowLabel:SetJustifyH("LEFT"); frame.nowLabel:SetWordWrap(false)
  frame.nowLabel:SetTextColor(1, 0.82, 0.2)
  frame.nowCount = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.nowCount:SetWidth(150); frame.nowCount:SetJustifyH("RIGHT"); frame.nowCount:SetWordWrap(false)
  frame.nowCount:SetTextColor(0.75, 0.75, 0.75)
  frame.barBg = frame:CreateTexture(nil, "ARTWORK")
  frame.barBg:SetSize(RL.BLOCK_W - 28, 3); frame.barBg:SetColorTexture(1, 1, 1, 0.12)
  frame.barFill = frame:CreateTexture(nil, "OVERLAY")
  frame.barFill:SetSize(1, 3); frame.barFill:SetColorTexture(1, 0.82, 0.2, 0.95)
  frame.nowParts = { frame.nowBg, frame.nowEdge, frame.nowLabel, frame.nowCount, frame.barBg, frame.barFill }

  -- tabs mode: Guide, Tracker and Here under the title
  frame.btabs = {}
  local function blockTab(key, label, x, w, tipTitle, tip)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(w, 18); b:SetText(label); b:SetPoint("TOPLEFT", x, -26)
    b:SetScript("OnClick", function() RL.BlockTabSet(key) end)
    AddTooltip(b, tipTitle, tip)
    b:Hide()
    frame.btabs[key] = b
  end
  blockTab("guide", "Guide", 8, 64, "Guide", "The step you are on, with the route bar.")
  blockTab("tracker", "Tracker", 76, 96, "Tracker", "Your quests, with live objectives. The number is how many are in your log.")
  blockTab("here", "Here", 176, 84, "Quests here", "The quests you can pick up around you. The number is how many.")

  local prev = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  prev:SetSize(26, 20); prev:SetText("<"); prev:SetPoint("BOTTOMRIGHT", -46, 6)
  prev:SetScript("OnClick", function() GoTo(db.step - 1) end)
  local nxt = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  nxt:SetSize(26, 20); nxt:SetText(">"); nxt:SetPoint("BOTTOMRIGHT", -16, 6)
  nxt:SetScript("OnClick", function() Advance() end)
  local train = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  train:SetSize(50, 20); train:SetText("Spells"); train:SetPoint("BOTTOMLEFT", 8, 6)
  train:SetScript("OnClick", function() if RL.TrainToggle then RL.TrainToggle() else RL.OpenTraining() end end)
  local zonesBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  zonesBtn:SetSize(54, 20); zonesBtn:SetText("Zones"); zonesBtn:SetPoint("BOTTOMLEFT", 62, 6)
  zonesBtn:SetScript("OnClick", function() if RL.ZonesToggle then RL.ZonesToggle() end end)
  local dunBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  dunBtn:SetSize(66, 20); dunBtn:SetText("Dungeons"); dunBtn:SetPoint("BOTTOMLEFT", 120, 6)
  dunBtn:SetScript("OnClick", function() if RL.DungeonsToggle then RL.DungeonsToggle() end end)
  local placesBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  placesBtn:SetSize(54, 20); placesBtn:SetText("Places"); placesBtn:SetPoint("BOTTOMLEFT", 192, 6)
  placesBtn:SetScript("OnClick", function() if RL.PlacesToggle then RL.PlacesToggle() end end)
  AddTooltip(placesBtn, "Places of interest", "Innkeepers, flight masters, repair, bankers, and the vendors that sell ammo, reagents, trade supplies, recipes, food... closest first, with the way there. You can also search any NPC by name.")
  AddTooltip(dunBtn, "Dungeons", "The dungeons for your level: how many quests each one has for you, how many you can pick up now, and a button to open the Looking For Group window.")
  AddTooltip(zonesBtn, "Zones", "Pick the zone you want to quest in. You get the steps to travel there, and the zone quest tracker starts when you arrive.")
  AddTooltip(prev, "Previous step")
  AddTooltip(nxt, "Next step", "Skip to the next step. Steps also advance by themselves when you level up or accept / turn in the quest.")
  AddTooltip(train, "What to train", "The spells and ranks your class trainer has for you now and in the next levels, with prices. RouteLite records the list the first time you open your class trainer.")
  local menuBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  menuBtn:SetSize(48, 18); menuBtn:SetText("Menu"); menuBtn:SetPoint("TOPRIGHT", -24, -5)
  menuBtn:SetScript("OnClick", ToggleMenu)
  AddTooltip(menuBtn, "Menu", "Switch route, open the spells trainer, show or hide the quest window and more.")
  frame.bottom = { prev, nxt, train, zonesBtn, dunBtn, placesBtn }
  frame.tabs = { [train] = true, [zonesBtn] = true, [dunBtn] = true, [placesBtn] = true }   -- kept when the guide is folded
  RL.AddCloseX(frame, function() RL.HideAll() end, "Close RouteLite",
    "Hides the guide and the quest window. Type /rlite to bring them back.")
  RL.AddHelpQ(frame, "guide", -76)                  -- 0.53: left of the Menu button
  RL.frame = frame
  if RL.CalloutAttach then RL.CalloutAttach(frame) end
  -- the grip in the corner sizes the whole block: the guide, the quest window and the quests here
  frame._rlSavePos = function(self)
    local p, _, rp, x, y = self:GetPoint()
    if RouteLiteDB and type(p) == "string" then RouteLiteDB.guidePos = { p, rp, x, y } end
  end
  if RL.AddResizeGrip then
    RL.AddResizeGrip(frame, "block", function()
      return { frame, RL.TrackerFrame and RL.TrackerFrame() or nil, RL.AvailFrame and RL.AvailFrame() or nil }
    end)
  end
  -- the counts on the tabs follow your quest log and what is around you
  -- 0.43.5: only while the guide is on screen; it catches up the moment it opens again
  if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, function() if RL.TabsMode() and frame:IsShown() then RL.GuideTabsUpdate() end end) end
  if frame.HookScript then frame:HookScript("OnShow", function() if RL.TabsMode() then pcall(RL.GuideTabsUpdate) end end) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "ADDON_LOADED" and a1 == ADDON then
    RL.freshInstall = RouteLiteDB == nil              -- 0.53: nothing saved yet for this character
    RouteLiteDB = RouteLiteDB or {}
    db = RouteLiteDB
    db.step = db.step or 1
    -- repair: an earlier build stored the folded guide in "collapsed", the key the quest window keeps its folded zones in
    if type(db.collapsed) == "boolean" then
      db.guideFolded = db.collapsed
      db.collapsed = nil
    end
  elseif event == "PLAYER_LOGIN" then
    if not RL.routes[db.route] then
      local key = AutoRoute()
      if key then
        db.route, db.step = key, 1
        Print("Route selected: " .. RL.routes[key].name)
      else
        Print("No starting route for this race yet. Type /rlite route to see the ones that exist, or /rlite scout to help me write it.")
      end
    end
    local st = Steps()
    if st and db.step > #st then db.step = math.max(1, #st) end
    BuildUI(); CatchUp()
    RL.HelloLine()
  elseif event == "PLAYER_LEVEL_UP" then
    C_Timer.After(0.5, function() CatchUp(); if RL.TrainLevelUp then RL.TrainLevelUp() end end)   -- UnitLevel() is up to date right after the event
  elseif event == "QUEST_ACCEPTED" then
    QuestDone("accept", QuestTitle(a2 or a1))
  elseif event == "QUEST_TURNED_IN" then
    QuestDone("turnin", QuestTitle(a1))
  end
end)

-- 0.52: /rlite help shows the common commands; /rlite help all every one
RL.HELP_ALL = "/rlite next | prev | goto N | reset | show | hide | fold | tabs [on|off] | pos | train [go|where|weapons|scan|forget|addon] | api | lib | dump PATH | route | fromlog [on|off|pickups] | camp [test|reset|target N] | hidden [clear|learn] | zone [name|cancel] | dungeons [name|mode|quests journal|all] | scout [here|zones|clear] | windows [reset|close] | sod | forever [strict|all] | flights [forget] | hearth [set|auto] | theme [auto|gold|alliance|blue|minimal|undead|moonwood|magma] | share [party|raid|guild...] | size [window] N|reset | calc [sum] | farm [start|pause|new|prices ah|vendor|report] | chat [setup|remove] | mem | clean | dmap [name|overlay] | settings [topic] | helpers [name on|off] | restock [item] [amount]|list|clear | market [scan|category|export|chart|tab] | prof | book [new|shelf|pictures|reset] | pins | poi [category|go category|name] | chain NAME | lfg | tracker | blizz [on|off] | icons | spots NAME | arrow [on|off|skip|look float|card|corpse|healer|size N|texture PATH] | quest NAME | check | avail [now|all|soon|scope sub|zone|range N|where|debug]"
RL.HELP_SHORT = {
  "/rlite - the RouteLite menu",
  "/rlite settings - every setting, by topic",
  "/rlite next | prev - the next or previous guide step",
  "/rlite zone - choose a zone for your level",
  "/rlite avail - the quests you can take here",
  "/rlite tracker - show or hide the quest tracker",
  "/rlite train - what your trainer has for you",
  "/rlite poi inn - the closest inn (or flight, repair, bank...)",
  "/rlite dungeons - the dungeons for your level",
  "/rlite market - auction house prices",
  "/rlite hide | show - hide or show RouteLite",
  "/rlite new - what changed in this version",
}
function RL.HelpPrint(arg)
  if (arg or ""):lower():match("^all") then Print(RL.HELP_ALL); return end
  Print("Common commands:")
  for _, l in ipairs(RL.HELP_SHORT) do print("  " .. l) end
  print("  /rlite help all - every command")
end

-- 0.53: one line the first time a character logs in with RouteLite, one after an update; /rlite new says what changed
RL.WHATS_NEW = {
  "Click a zone in 'Where do you want to quest?' to see its quests (ready, opening later, behind an earlier quest). Shift-click travels.",
  "Click a quest in the tracker: what comes next in its chain and what to prepare. Shift-click sets the waypoint as before.",
  "The tracker has a search box (magnifier), and the arrow floats over the world: hover it for Skip, Share and close.",
}
function RL.Version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
  local ok, v = false, nil
  if get then ok, v = pcall(get, ADDON, "Version") end
  return (ok and type(v) == "string" and v) or "?"
end
function RL.HelloLine()
  local v = RL.Version()
  if db.seenVersion == v then return end
  if RL.freshInstall then
    Print("RouteLite is ready. Type /rlite for the menu, or follow the arrow to start.")
  else
    Print(("RouteLite updated to %s. Type /rlite new to see what changed."):format(v))
  end
  db.seenVersion = v
end
function RL.WhatsNew()
  Print(("What's new in %s:"):format(RL.Version()))
  for _, l in ipairs(RL.WHATS_NEW) do print("  - " .. l) end
end

SLASH_ROUTELITE1, SLASH_ROUTELITE2 = "/rlite", "/routelite"
SlashCmdList.ROUTELITE = function(msg)
  local cmd, arg = msg:match("^(%S*)%s*(.-)$")
  cmd = cmd:lower()
  if cmd == "next" then Advance()
  elseif cmd == "prev" then GoTo(db.step - 1)
  elseif cmd == "goto" and tonumber(arg) then GoTo(tonumber(arg))
  elseif cmd == "reset" then GoTo(1)
  elseif cmd == "hide" then RL.HideAll()
  elseif cmd == "show" then RL.ShowAll()
  elseif cmd == "new" or cmd == "news" then RL.WhatsNew()
  elseif cmd == "fold" then RL.GuideCollapse(not RL.GuideCollapsed())
  elseif cmd == "tabs" then
    local a = arg:lower()
    if a == "on" then RL.TabsToggle(true) elseif a == "off" then RL.TabsToggle(false) else RL.TabsToggle() end
    Print("Layout: " .. (RL.TabsMode() and "tabs (Guide, Tracker, Here)" or "column"))
  elseif cmd == "api" then
    if RL.DumpQuestieAPI then RL.DumpQuestieAPI() else NotReady("that check") end
  elseif cmd == "dump" then
    if RL.DumpPath then RL.DumpPath(arg) else NotReady("that check") end
  elseif cmd == "train" then
    local sub, val = arg:match("^(%S*)%s*(.-)$")
    if sub == "set" and val:sub(1, 1) == "/" then
      db.trainCmd = val; Print("Trainer command: " .. val)
    elseif sub == "reset" then
      db.trainCmd = nil; Print("Trainer command: automatic")
    elseif RL.TrainCommand then
      RL.TrainCommand(arg)
    else
      RL.OpenTraining()
    end
  elseif cmd == "arrow" then
    if RL.ArrowCommand then RL.ArrowCommand(arg) else NotReady("the arrow") end
  elseif cmd == "grind" then
    if RL.GrindCommand then RL.GrindCommand() else NotReady("the grinding map") end
  elseif cmd == "want" or cmd == "farmplan" or cmd == "gold" then
    if not RL.GoldWantCommand then NotReady("gold farming")
    elseif cmd == "gold" and (arg or "") == "" then RL.GoldWantCommand("gold")
    else RL.GoldWantCommand(arg) end
  elseif cmd == "zone" then
    if RL.ZonesCommand then RL.ZonesCommand(arg) else NotReady("the zone picker") end
  elseif cmd == "blizz" then
    if RL.BlizzTrackerCommand then RL.BlizzTrackerCommand(arg) else NotReady("the quest tracker") end
  elseif cmd == "dungeons" or cmd == "dungeon" then
    if RL.DungeonsCommand then RL.DungeonsCommand(arg) else NotReady("the dungeon list") end
  elseif cmd == "scout" then
    if RL.ScoutCommand then RL.ScoutCommand(arg) else NotReady("route scouting") end
  elseif cmd == "windows" or cmd == "win" then
    if RL.WindowsCommand then RL.WindowsCommand(arg) else NotReady("window tools") end
  elseif cmd == "sod" then
    if RL.ExclusionsCommand then RL.ExclusionsCommand(arg) else NotReady("the quest filter") end
  elseif cmd == "flights" or cmd == "flight" then
    if RL.FlightsCommand then RL.FlightsCommand(arg) else NotReady("flight paths") end
  elseif cmd == "hearth" then
    if RL.HearthCommand then RL.HearthCommand(arg) else NotReady("flight paths") end
  elseif cmd == "theme" then
    if RL.ThemeCommand then RL.ThemeCommand(arg) else NotReady("skins") end
  elseif cmd == "share" or cmd == "pin" then
    if RL.ShareCommand then RL.ShareCommand(arg) else NotReady("sharing") end
  elseif cmd == "poi" or cmd == "places" then
    if RL.PlacesCommand then RL.PlacesCommand(arg) else NotReady("places of interest") end
  elseif cmd == "chain" then
    if RL.ChainCommand then RL.ChainCommand(arg) else NotReady("quest chains") end
  elseif cmd == "book" or cmd == "herobook" or cmd == "game" then
    if RL.HeroBookCommand then RL.HeroBookCommand(arg) else NotReady("Hero Book") end
  elseif cmd == "size" or cmd == "scale" then
    if RL.SizeCommand then RL.SizeCommand(arg) else NotReady("window sizes") end
  elseif cmd == "settings" or cmd == "options" or cmd == "config" then
    RL.SettingsOpen(arg ~= "" and arg or nil)
  elseif cmd == "helpers" or cmd == "helper" then
    if RL.HelpersCommand then RL.HelpersCommand(arg) else NotReady("the helpers") end
  elseif cmd == "market" or cmd == "ah" then
    if RL.MarketCommand then RL.MarketCommand(arg) else NotReady("the Market") end
  elseif cmd == "prof" or cmd == "profs" or cmd == "professions" then
    if RL.ProfCommand then RL.ProfCommand(arg) else NotReady("professions") end
  elseif cmd == "restock" then
    if RL.RestockCommand then RL.RestockCommand(arg) else NotReady("restock") end
  elseif cmd == "dmap" then
    F("DungeonMapCommand", arg)
  elseif cmd == "forever" then
    if RL.ForeverCommand then RL.ForeverCommand(arg) end
  elseif cmd == "guide" then
    local m = (arg or ""):match("^%s*(%S*)"):lower()
    if m == "full" or m == "start" or m == "off" then RL.GuideModeSet(m) end
    Print("Guide: " .. RL.GuideModeLabel() .. ((RL.GuideMode() == "full" and not SideGuide()) and " (none for your side yet: start routes)" or "") .. ". /rlite guide start | full | off")
  elseif cmd == "season" then
    if RL.SeasonCommand then RL.SeasonCommand(arg) end
  elseif cmd == "camp" then
    if RL.CampCommand then RL.CampCommand(arg) end
  elseif cmd == "pins" then
    if RL.QuestMapPinsCommand then RL.QuestMapPinsCommand() end
  elseif cmd == "de" or cmd == "disenchant" then
    if RL.DisenchantCommand then RL.DisenchantCommand(arg) end
  elseif cmd == "fromlog" then
    if RL.LogRouteCommand then RL.LogRouteCommand(arg) end
  elseif cmd == "hidden" then
    if RL.HiddenCommand then RL.HiddenCommand(arg) end
  elseif cmd == "chat" then
    F("ChatCommand", arg)
  elseif cmd == "mem" or cmd == "memory" then
    F("MemCommand", arg)
  elseif cmd == "clean" then
    F("MemClean")
  elseif cmd == "farm" or cmd == "gold" then
    if RL.FarmCommand then RL.FarmCommand(arg) else NotReady("the farm counter") end
  elseif cmd == "calc" then
    if RL.CalcCommand then RL.CalcCommand(arg) else NotReady("the calculator") end
  elseif cmd == "lfg" then
    if RL.LfgReport then RL.LfgReport() else NotReady("the dungeon list") end
  elseif cmd == "icons" then
    if RL.IconsReport then RL.IconsReport() end
  elseif cmd == "spots" then
    if RL.SpotsReport then RL.SpotsReport(arg) else NotReady("that check") end
  elseif cmd == "tracker" then
    if RL.TrackerToggle then RL.TrackerToggle() end
  elseif cmd == "route" then
    local key = arg:upper()
    if key == "" then
      for k, r in pairs(RL.routes) do if RL.RouteForMySide(k) then print("  " .. k .. " : " .. r.name) end end
      Print("To change: /rlite route ROUTE_NAME")
    elseif RL.routes[key] then
      db.route = key; GoTo(1); Print("Route: " .. RL.routes[key].name)
    else
      Print("Unknown route. Type /rlite route for the list.")
    end
  elseif cmd == "avail" then
    if RL.AvailCommand then RL.AvailCommand(arg) else NotReady("the quest list") end
  elseif cmd == "check" then
    if RL.CheckRoute then RL.CheckRoute() else NotReady("that check") end
  elseif cmd == "quest" then
    if RL.ProbeQuest then RL.ProbeQuest(arg) else NotReady("that check") end
  elseif cmd == "lib" then
    if RL.DumpQuestieLib then RL.DumpQuestieLib() else NotReady("that check") end
  elseif cmd == "pos" then
    -- Helper to complete a route: prints map + coordinates to paste into Route_*.lua
    local map = C_Map.GetBestMapForUnit("player")
    local p = map and C_Map.GetPlayerMapPosition(map, "player")
    if p then local x, y = p:GetXY(); Print(("map=%d, x=%.1f, y=%.1f"):format(map, x * 100, y * 100))
    else Print("The game doesn't give your position here (inside dungeons, for example).") end
  elseif cmd == "" and RL.GuideHidden() then
    RL.ShowAll()                                   -- typing /rlite with the window hidden simply brings it back
  else
    if cmd == "" and frame then ToggleMenu(); return end
    if cmd ~= "" and cmd ~= "help" then Print(("No command called \"%s\"."):format(cmd)) end
    RL.HelpPrint(arg)
  end
end
