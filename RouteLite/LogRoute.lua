-- 0.47.9: "From my log" route. The route is built from the quests already in your log, across zones:
--  * every zone (and city) where a log quest still needs you (its objectives, or its turn-in once complete) is a stop
--    of a tour, ordered by travel time from where you are (flights you know, boats, zeppelins) per quest there;
--  * in the zone you stand in, the usual best route plans its objectives and turn-ins (Router.lua), without new
--    pickups unless "Pick up quests on the way" is on (then only the givers close to the route's stops);
--  * when nothing of your log is left here, the trip to the next zone of the tour starts by itself (travel steps in
--    the Route tab, the arrow leads). Cancel a trip and it is not started again until you change zone or your log moves.
-- Grey quests and quests that cannot be placed on any map are listed apart, never routed.
-- /rlite fromlog [on|off|pickups]
local _, RL = ...

function RL.LogRouteOn() return RouteLiteDB ~= nil and RouteLiteDB.logRoute == true end
function RL.LogPickupsOn() return RouteLiteDB ~= nil and RouteLiteDB.logPickups == true end

local function Changed()
  if RL.LogTourReset then RL.LogTourReset() end
  if RL.RouteRebuild then pcall(RL.RouteRebuild) end
  if RL.TrackerRefresh then pcall(RL.TrackerRefresh) end
  if RL.SettingsRefresh then pcall(RL.SettingsRefresh) end
  if RL.ArrowRetarget then pcall(RL.ArrowRetarget) end
end

function RL.LogRouteToggle(v)
  if not RouteLiteDB then return end
  if v == nil then v = not RL.LogRouteOn() end
  RouteLiteDB.logRoute = v and true or nil
  RL.Print(v and "Route from your quest log: on. RouteLite plans the zones your log quests need, then their objectives and turn-ins."
    or "Route from your quest log: off. The route is back to the zone you are in, with new quests to pick up.")
  Changed()
  if v then RL.LogRouteUpdate(true) end
end

function RL.LogPickupsToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.logPickups = (not RL.LogPickupsOn()) or nil
  RL.Print(("Pick up quests on the way: %s."):format(RL.LogPickupsOn() and "on" or "off"))
  Changed()
end

-- ===== the tour =====
local SPEED_FALLBACK = 100000      -- a zone with no known path: last
local tour, tourKey

local function Weight(b) return math.max(1, b.n) + b.turnins end   -- a turn-in counts a little more: it ends a quest

-- { order = { b... } (zones in order, the one you are in first when it has work), lost = { q... }, grey = n, here }
function RL.LogTour()
  local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local here = map and RL.ZoneOfMap and RL.ZoneOfMap(map) or map
  local maps, lost = {}, {}
  if RL.LogTourMaps then maps, lost = RL.LogTourMaps() end
  local key = tostring(here) .. ":" .. tostring(RL.LogVersion and RL.LogVersion() or 0)
  if tour and tourKey == key and tour.maps == maps then return tour end
  local left, grey = {}, 0
  for _, b in pairs(maps) do
    grey = grey + b.grey
    if b.n > 0 then left[#left + 1] = b end
  end
  table.sort(left, function(a, b) return a.map < b.map end)     -- same order every time
  local order, cur = {}, here
  while #left > 0 do
    local bi, bc
    for i, b in ipairs(left) do
      local c
      if b.map == cur then c = -1
      else c = (RL.TravelCost and RL.TravelCost(cur, b.map) or nil) or SPEED_FALLBACK; c = c / Weight(b) end
      if not bc or c < bc then bi, bc = i, c end
    end
    local b = table.remove(left, bi)
    order[#order + 1] = b
    cur = b.map
  end
  tour = { order = order, lost = lost or {}, grey = grey, here = here, maps = maps }
  tourKey = key
  return tour
end

-- true when a log quest is part of the tour (somewhere)
function RL.LogTourHas(id)
  if not RL.LogRouteOn() then return false end
  for _, b in ipairs(RL.LogTour().order) do
    for _, q in ipairs(b.ids) do if q == id then return true end end
  end
  return false
end

-- ===== starting the next trip =====
local lastAuto
function RL.LogRouteUpdate(force)
  if not RL.LogRouteOn() then return end
  local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if RL.JourneyActive and RL.JourneyActive() then
    -- 0.54.2: a trip this route started by itself is dropped as soon as the zone you are in has log quests to do
    -- (Jacob: questing in Azshara while it kept sending him to Un'Goro). A trip you picked yourself stays.
    local d = RouteLiteDB and RouteLiteDB.dest
    if not (map and d and d.auto) then return end
    local t = RL.LogTour()
    local first = t.order[1]
    if first and first.map == t.here and d.map ~= t.here then
      RouteLiteDB.dest = nil
      lastAuto = tostring(t.here) .. ">" .. tostring(d.map)
      if RL.AvailSetShown then RL.AvailSetShown(true) end
      if RL.ArrowRetarget then pcall(RL.ArrowRetarget) end
      if RL.Refresh then pcall(RL.Refresh) end
      if RL.TrackerRefresh then pcall(RL.TrackerRefresh) end
      RL.Print(("From your log: %d quest%s to do here first. The trip to %s comes back when they are done.")
        :format(first.n, first.n == 1 and "" or "s", d.name or "the next zone"))
    end
    return
  end
  if not map then return end                       -- inside an instance: nothing to plan
  local t = RL.LogTour()
  local nextB = t.order[1]
  if not nextB or nextB.map == t.here then lastAuto = nil; return end
  local key = tostring(t.here) .. ">" .. nextB.map
  if key == lastAuto and not force then return end  -- you cancelled this trip: not again until something moves
  lastAuto = key
  local z = nextB.zone or { map = nextB.map, name = RL.MapName(nextB.map), min = 1, max = 60 }
  RL.Print(("From your log: nothing left to do here. Next: %s (%d quest%s%s)."):format(z.name, nextB.n, nextB.n == 1 and "" or "s",
    nextB.turnins > 0 and (", " .. nextB.turnins .. " to turn in") or ""))
  if RL.SetDestination then
    RL.SetDestination(z)
    if RouteLiteDB and RouteLiteDB.dest then RouteLiteDB.dest.auto = true end     -- 0.54.2: started by the route itself
  end
end

local pending = false
local function Later()
  if pending then return end
  pending = true
  C_Timer.After(1.5, function() pending = false; pcall(RL.LogRouteUpdate) end)
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  if not RL.LogRouteOn() then return end
  if event == "ZONE_CHANGED_NEW_AREA" then lastAuto = nil end
  Later()
end)

-- ===== the Route tab's lines =====
local function Short(b) return (b.zone and (b.zone.short or b.zone.name)) or RL.MapName(b.map) end

function RL.LogRouteLines()
  local lines = {}
  if not RL.LogRouteOn() then
    lines[#lines + 1] = { text = "|cff66ccff+ Plan from my quest log|r |cff9d9d9d(click)|r", onClick = function() RL.LogRouteToggle(true) end }
    return lines
  end
  local t = RL.LogTour()
  local nq = 0
  for _, b in ipairs(t.order) do nq = nq + b.n end
  lines[#lines + 1] = { text = ("|cffffd100From your log|r  %d zone%s"):format(#t.order, #t.order == 1 and "" or "s"),
    right = "|cffff7070off|r", onClick = function() RL.LogRouteToggle(false) end }
  if #t.order == 0 then
    lines[#lines + 1] = { text = "|cff9d9d9d   Nothing in your log can be placed on the map.|r" }
  end
  for i, b in ipairs(t.order) do
    local what = ("%d quest%s"):format(b.n, b.n == 1 and "" or "s")
    if b.turnins > 0 then what = what .. (", %d turn-in%s"):format(b.turnins, b.turnins == 1 and "" or "s") end
    local here = (b.map == t.here) and " |cff40ff40(you are here)|r" or ""
    local z = b.zone
    lines[#lines + 1] = {
      text = ("   %d. |cff66ccff%s|r |cff9d9d9d%s|r%s"):format(i, Short(b), what, here),
      right = (b.xp > 0 and RL.XPText and RL.XPEnabled and RL.XPEnabled()) and RL.XPText(b.xp) or nil,
      onClick = (b.map ~= t.here and z) and function() RL.SetDestination(z) end or nil,
    }
  end
  local apart = {}
  if t.grey > 0 then apart[#apart + 1] = ("%d grey"):format(t.grey) end
  if #t.lost > 0 then apart[#apart + 1] = ("%d with no known spot"):format(#t.lost) end
  if #apart > 0 then lines[#lines + 1] = { text = "|cff9d9d9d   Not routed: " .. table.concat(apart, ", ") .. ".|r" } end
  lines[#lines + 1] = { text = ("|cff9d9d9d   Pick up quests on the way:|r %s"):format(RL.LogPickupsOn() and "|cff40ff40on|r" or "off"),
    onClick = function() RL.LogPickupsToggle() end }
  return lines
end

function RL.LogRouteCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)")
  if sub == "on" then RL.LogRouteToggle(true)
  elseif sub == "off" then RL.LogRouteToggle(false)
  elseif sub == "pickups" then RL.LogPickupsToggle()
  elseif sub == "" then RL.LogRouteToggle()
  end
  if RL.LogRouteOn() then
    for _, l in ipairs(RL.LogRouteLines()) do RL.Print((l.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
  end
end
