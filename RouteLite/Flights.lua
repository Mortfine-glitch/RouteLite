-- Flight paths and the Hearthstone in your travel routes.
-- Flights: the game tells an addon which flight paths you can take only when the flight master's map is open. Each time you
-- open one, RouteLite records the places you can fly to from there (and back). Nothing is guessed: a flight appears in your
-- routes only after the game itself showed it to you. The more flight masters you open, the more flights your routes know.
-- Hearthstone: used when it is in your bags, off cooldown (or about to be) and bound somewhere useful.
-- Both are only extra links for the travel planner (Zones.lua): runs, zeppelins and boats are unchanged.
local _, RL = ...

local HEARTHSTONE = 6948
local FLY_COST = 70                 -- same rough seconds as the other links of the planner
local FLY_REF = 120                 -- a flight of this many real seconds costs FLY_COST in the planner
local MIN_FLIGHT, MAX_FLIGHT = 5, 1800   -- a measure outside these bounds is a mistake (no take-off, a disconnect...)
local MAX_HEARTH_WAIT = 120         -- a Hearthstone with more than this left on its cooldown is not counted

-- 125 -> "2:05"
function RL.Clock(sec)
  sec = math.max(0, math.floor((tonumber(sec) or 0) + 0.5))
  return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end

local function DB()
  local d = RouteLiteDB
  if not d then return nil end
  d.flights = d.flights or { nodes = {}, edges = {}, version = 0 }
  d.flights.nodes = d.flights.nodes or {}
  d.flights.edges = d.flights.edges or {}
  return d.flights
end

-- "Crossroads, The Barrens" -> map of The Barrens; "Orgrimmar, Durotar" -> the city of Orgrimmar. nil when unknown.
function RL.FlightNodeMap(text)
  if type(text) ~= "string" or not RL.MapByName then return nil end
  local name, zone = text:match("^(.-),%s*(.+)$")
  if not name then name = text end
  return RL.MapByName(name) or (zone and RL.MapByName(zone)) or nil
end

-- ===== Learning from the flight map =====
local taxiVersion = 0
function RL.FlightsLearn()
  local f = DB()
  if not f then return 0 end
  if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return 0 end
  local okN, n = pcall(NumTaxiNodes)
  n = okN and tonumber(n) or 0
  if n <= 0 then return 0 end
  local current, reach, distant = nil, {}, {}
  for i = 1, n do
    local okT, kind = pcall(TaxiNodeGetType, i)
    local okName, name = pcall(TaxiNodeName, i)
    if okT and okName and type(name) == "string" and name ~= "" then
      if kind == "CURRENT" then current = name
      elseif kind == "REACHABLE" then reach[#reach + 1] = name
      elseif kind == "DISTANT" then distant[#distant + 1] = name end      -- known, but not reachable from here
    end
  end
  if not current then return 0 end
  local function node(name)
    if f.nodes[name] == nil then f.nodes[name] = RL.FlightNodeMap(name) or false end
  end
  node(current)
  for _, name in ipairs(reach) do node(name) end
  for _, name in ipairs(distant) do node(name) end
  local added = 0
  f.edges[current] = f.edges[current] or {}
  for _, name in ipairs(reach) do
    if not f.edges[current][name] then f.edges[current][name] = true; added = added + 1 end
    f.edges[name] = f.edges[name] or {}
    f.edges[name][current] = true                              -- flights go both ways
  end
  if added > 0 then
    f.version = (f.version or 0) + 1
    taxiVersion = taxiVersion + 1
    RL.Print(("Flight paths recorded from %s: %d place%s you can fly to now count in your routes."):format(current, added, added > 1 and "s" or ""))
    if RL.JourneyActive and RL.JourneyActive() and RL.Refresh then RL.Refresh() end
  end
  return added
end

-- Flight links leaving a map: { to, kind = "fly", fromName, toName, w }
local indexCache, indexVersion
function RL.FlightEdgesFrom(map)
  local f = RouteLiteDB and RouteLiteDB.flights
  if type(f) ~= "table" or type(f.edges) ~= "table" then return nil end
  if not indexCache or indexVersion ~= (f.version or 0) then
    indexCache, indexVersion = {}, (f.version or 0)
    for from, targets in pairs(f.edges) do
      local fromMap = f.nodes and f.nodes[from]
      if fromMap then
        for to in pairs(targets) do
          local toMap = f.nodes[to]
          if toMap and toMap ~= fromMap then
            local list = indexCache[fromMap]
            if not list then list = {}; indexCache[fromMap] = list end
            local dup = false
            for _, e in ipairs(list) do if e.to == toMap then dup = true; break end end
            if not dup then
              -- a flight you have timed costs what it really takes; the others keep the usual estimate
              local secs = RL.FlightTime(from, to)
              local w = secs and math.max(20, math.floor(secs * FLY_COST / FLY_REF + 0.5)) or FLY_COST
              list[#list + 1] = { to = toMap, kind = "fly", fromName = from, toName = to, w = w, secs = secs }
            end
          end
        end
      end
    end
  end
  return indexCache[map]
end

-- ===== How long each flight takes =====
-- Taking a flight starts a stopwatch (the game's TakeTaxiNode is watched, never replaced); landing stops it, and the time
-- is kept per flight in your saved variables. The arrow then counts the flight down, and the planner uses the real time.
local flying = nil        -- { from, to, start, boarded }

local function Times()
  local d = RouteLiteDB
  if not d then return nil end
  d.flightTimes = d.flightTimes or {}
  return d.flightTimes
end

local function Key(from, to) return tostring(from) .. " > " .. tostring(to) end

-- 0.48.0: built-in times (Data/FlightTimes.lua, from InFlight) by flight master name. The flight map names a flight
-- master "Crossroads, The Barrens"; the data says "Crossroads": the part before the comma is matched, on your side only.
local nameIds, nameSide
local function NodeId(text)
  if type(text) ~= "string" then return nil end
  local side = UnitFactionGroup and UnitFactionGroup("player")
  local names = RL.DATA and RL.DATA.FLIGHT_NAMES and side and RL.DATA.FLIGHT_NAMES[side]
  if not names then return nil end
  if nameSide ~= side then
    nameIds, nameSide = {}, side
    for id, n in pairs(names) do nameIds[n:lower()] = id end
  end
  local short = text:match("^(.-),") or text
  return nameIds[text:lower()] or nameIds[short:lower()]
end

-- the built-in time of a flight (the way back when only that one is known), nil when the data does not have it
function RL.FlightTimeBuiltIn(from, to)
  local side = UnitFactionGroup and UnitFactionGroup("player")
  local t = RL.DATA and RL.DATA.FLIGHT_TIMES and side and RL.DATA.FLIGHT_TIMES[side]
  if not t then return nil end
  local a, b = NodeId(from), NodeId(to)
  if not (a and b) then return nil end
  return (t[a] and t[a][b]) or (t[b] and t[b][a]) or nil
end

-- Seconds a flight takes: your own measure first (the way back counts when only that one was timed), else the
-- built-in time (0.48.0); nil when unknown
function RL.FlightTime(from, to)
  local t = RouteLiteDB and RouteLiteDB.flightTimes
  if type(t) == "table" then
    local e = t[Key(from, to)] or t[Key(to, from)]
    if type(e) == "table" and tonumber(e.s) then return tonumber(e.s) end
  end
  return RL.FlightTimeBuiltIn(from, to)
end

local function CurrentNode()
  if not (NumTaxiNodes and TaxiNodeGetType and TaxiNodeName) then return nil end
  local okN, n = pcall(NumTaxiNodes)
  for i = 1, (okN and tonumber(n)) or 0 do
    local okT, kind = pcall(TaxiNodeGetType, i)
    if okT and kind == "CURRENT" then
      local okName, name = pcall(TaxiNodeName, i)
      if okName then return name end
    end
  end
end

-- Called when you pick a destination on the flight map
function RL.FlightTakeoff(index)
  local okName, to = pcall(TaxiNodeName, index)
  local from = CurrentNode()
  if not (okName and type(to) == "string" and from) then flying = nil; return end
  flying = { from = from, to = to, start = (GetTime and GetTime()) or 0, boarded = false }
end

-- Polled while a flight may be on: notes the take-off, and on landing records the time
function RL.FlightTick()
  if not flying then return end
  local now = (GetTime and GetTime()) or 0
  local on = UnitOnTaxi and UnitOnTaxi("player")
  if on then
    if not flying.boarded then
      flying.boarded = true
      if RL.ArrowRetarget then RL.ArrowRetarget() end
    end
    return
  end
  if not flying.boarded then
    if now - flying.start > 10 then flying = nil end         -- the flight never started
    return
  end
  local secs = now - flying.start
  local f = flying
  flying = nil
  if secs >= MIN_FLIGHT and secs <= MAX_FLIGHT then
    local t = Times()
    if t then
      local e = t[Key(f.from, f.to)]
      if type(e) == "table" and tonumber(e.s) and tonumber(e.n) then
        local n = math.min(e.n, 4)                       -- a running mean that keeps following the latest flights
        e.s = (e.s * n + secs) / (n + 1); e.n = n + 1
      else
        t[Key(f.from, f.to)] = { s = secs, n = 1 }
        -- a flight the built-in times already knew is recorded quietly
        if not RL.FlightTimeBuiltIn(f.from, f.to) then RL.Print(("Flight %s to %s: %s. Recorded: next time the arrow counts it down."):format(f.from, f.to, RL.Clock and RL.Clock(secs) or math.floor(secs))) end
      end
      local fl = DB()
      if fl then fl.version = (fl.version or 0) + 1 end    -- the planner rebuilds its flight links with the real time
    end
  end
  if RL.ArrowRetarget then RL.ArrowRetarget() end
  if RL.Refresh then RL.Refresh() end
end

-- The flight you are on: { from, to, boarded, elapsed, total, left } (total and left only when it was timed before)
function RL.FlightNow()
  if not flying then return nil end
  local now = (GetTime and GetTime()) or 0
  local elapsed = now - flying.start
  local total = RL.FlightTime(flying.from, flying.to)
  return { from = flying.from, to = flying.to, boarded = flying.boarded, elapsed = elapsed, total = total,
           left = total and math.max(0, total - elapsed) or nil }
end

if hooksecurefunc and TakeTaxiNode then
  pcall(hooksecurefunc, "TakeTaxiNode", function(i) RL.FlightTakeoff(i) end)
end
local ticker = CreateFrame("Frame")
local tickAcc = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
  if not flying then return end
  tickAcc = tickAcc + (elapsed or 0)
  if tickAcc < 0.5 then return end
  tickAcc = 0
  RL.FlightTick()
end)

-- The flight master closest to you on a map, as a waypoint spot (needs the Places search; nil until it is ready)
function RL.NearestFlightMaster(map)
  if not (RL.PlacesNearest and RL.PlacesEnsure) then return nil end
  local list = RL.PlacesNearest("flight")
  if list == nil then RL.PlacesEnsure(); return nil end
  for _, e in ipairs(list) do
    if e.map == map then return { map = e.map, x = e.x, y = e.y, name = e.name } end
  end
end

-- ===== Hearthstone =====
-- The inn (subzone) names the game reports as your bind location, and the zone each one is in
local INN_ZONE = {
  ["Razor Hill"] = "Durotar", ["Sen'jin Village"] = "Durotar", ["Valley of Trials"] = "Durotar",
  ["Bloodhoof Village"] = "Mulgore", ["Camp Narache"] = "Mulgore", ["Brill"] = "Tirisfal Glades", ["Deathknell"] = "Tirisfal Glades",
  ["Crossroads"] = "The Barrens", ["The Crossroads"] = "The Barrens", ["Camp Taurajo"] = "The Barrens", ["Ratchet"] = "The Barrens",
  ["Splintertree Post"] = "Ashenvale", ["Zoram'gar Outpost"] = "Ashenvale", ["Sun Rock Retreat"] = "Stonetalon Mountains",
  ["Freewind Post"] = "Thousand Needles", ["Shadowprey Village"] = "Desolace", ["Camp Mojache"] = "Feralas",
  ["Brackenwall Village"] = "Dustwallow Marsh", ["Gadgetzan"] = "Tanaris", ["Everlook"] = "Winterspring",
  ["Cenarion Hold"] = "Silithus", ["Valormok"] = "Azshara", ["Bloodvenom Post"] = "Felwood", ["Marshal's Refuge"] = "Un'Goro Crater",
  ["Tarren Mill"] = "Hillsbrad Foothills", ["The Sepulcher"] = "Silverpine Forest", ["Hammerfall"] = "Arathi Highlands",
  ["Grom'gol Base Camp"] = "Stranglethorn Vale", ["Booty Bay"] = "Stranglethorn Vale", ["Stonard"] = "Swamp of Sorrows",
  ["Kargath"] = "Badlands", ["Revantusk Village"] = "The Hinterlands", ["Light's Hope Chapel"] = "Eastern Plaguelands",
  ["Flame Crest"] = "Burning Steppes", ["Thorium Point"] = "Searing Gorge",
  -- Alliance
  ["Northshire Abbey"] = "Elwynn Forest", ["Northshire Valley"] = "Elwynn Forest", ["Goldshire"] = "Elwynn Forest",
  ["Coldridge Valley"] = "Dun Morogh", ["Anvilmar"] = "Dun Morogh", ["Kharanos"] = "Dun Morogh", ["Thunderbrew Distillery"] = "Dun Morogh",
  ["Shadowglen"] = "Teldrassil", ["Aldrassil"] = "Teldrassil", ["Dolanaar"] = "Teldrassil", ["Rut'theran Village"] = "Teldrassil",
  ["Sentinel Hill"] = "Westfall", ["Thelsamar"] = "Loch Modan", ["Auberdine"] = "Darkshore", ["Lakeshire"] = "Redridge Mountains",
  ["Darkshire"] = "Duskwood", ["Menethil Harbor"] = "Wetlands", ["Astranaar"] = "Ashenvale", ["Stonetalon Peak"] = "Stonetalon Mountains",
  ["Southshore"] = "Hillsbrad Foothills", ["Refuge Pointe"] = "Arathi Highlands", ["Theramore Isle"] = "Dustwallow Marsh",
  ["Nijel's Point"] = "Desolace", ["Feathermoon Stronghold"] = "Feralas", ["Thalanaar"] = "Feralas", ["Aerie Peak"] = "The Hinterlands",
  ["Nethergarde Keep"] = "Blasted Lands", ["Morgan's Vigil"] = "Burning Steppes", ["Talonbranch Glade"] = "Felwood",
  ["Talrendis Point"] = "Azshara", ["Chillwind Camp"] = "Western Plaguelands",
  ["Stormwind City"] = "Stormwind City", ["Stormwind"] = "Stormwind City", ["Ironforge"] = "Ironforge", ["Darnassus"] = "Darnassus",
}

-- Map of your bind location: the one you set with /rlite hearth set, else read from the game's bind location text
function RL.BindMap()
  if RouteLiteDB and RouteLiteDB.bindMap then return RouteLiteDB.bindMap, RouteLiteDB.bindName end
  local text = GetBindLocation and GetBindLocation()
  if type(text) ~= "string" or text == "" then return nil end
  if INN_ZONE[text] then return RL.MapByName(INN_ZONE[text]), text end
  return RL.MapByName(text), text
end

local function Cooldown()
  local start, duration
  if C_Container and C_Container.GetItemCooldown then start, duration = C_Container.GetItemCooldown(HEARTHSTONE)
  elseif C_Item and C_Item.GetItemCooldown then start, duration = C_Item.GetItemCooldown(HEARTHSTONE)
  elseif GetItemCooldown then start, duration = GetItemCooldown(HEARTHSTONE) end
  start, duration = tonumber(start) or 0, tonumber(duration) or 0
  if duration <= 0 then return 0 end
  return math.max(0, start + duration - ((GetTime and GetTime()) or 0))
end

local function HasHearthstone()
  local count
  if C_Item and C_Item.GetItemCount then count = C_Item.GetItemCount(HEARTHSTONE)
  elseif GetItemCount then count = GetItemCount(HEARTHSTONE) end
  return (tonumber(count) or 0) > 0
end

-- The Hearthstone as a link of the planner, or nil when it cannot be used soon
local hearthAt, hearthEdge = -1, nil
function RL.HearthEdge()
  local now = (GetTime and GetTime()) or 0
  if now - hearthAt < 1 then return hearthEdge end        -- the planner asks many times in a row
  hearthAt, hearthEdge = now, nil
  if not HasHearthstone() then return nil end
  local map, name = RL.BindMap()
  if not map then return nil end
  local wait = Cooldown()
  if wait > MAX_HEARTH_WAIT then return nil end
  hearthEdge = { to = map, kind = "hearth", bindName = name, wait = wait, w = 40 + wait }
  return hearthEdge
end

-- forget what was read about the Hearthstone (after a bind change, a new stone, a cooldown...)
function RL.HearthReset() hearthAt, hearthEdge = -1, nil end

-- The attention box of the guide window (Callout.lua): shown while a trip is planned and no flight is known yet
function RL.FlightsCallout()
  if not (NumTaxiNodes and TaxiNodeGetType) then return nil end            -- this client does not offer the flight map
  local f = RouteLiteDB and RouteLiteDB.flights
  if type(f) == "table" and next(f.edges or {}) ~= nil then return nil end   -- you already have flights
  return {
    title = "Faster routes with flights",
    line = "Learn flights: open a flight master",
    body = "Open any flight master once: RouteLite learns your flights and updates this route.",
    button = "Show me",
    action = function() RL.FlightsCalloutGo() end,
  }
end

-- "Show me": the closest flight master on this map gets a waypoint and the arrow; if none is known here, the list opens
function RL.FlightsCalloutGo()
  if not (RL.PlacesReady and RL.PlacesReady()) then
    RL.Print("Looking for flight masters... one moment.")
    if RL.PlacesEnsure then RL.PlacesEnsure(function() RL.FlightsCalloutGo() end) end
    return
  end
  local fm = RL.NearestFlightMaster(C_Map.GetBestMapForUnit("player"))
  if fm then
    if RL.SetManualWaypoint then RL.SetManualWaypoint(fm.map, fm.x, fm.y, "Flight master: " .. (fm.name or "?"), "open it once, then carry on") end
    RL.Print(("Flight master: %s. Open it once and RouteLite learns your flights."):format(fm.name or "?"))
  elseif RL.PlacesCommand then
    RL.PlacesCommand("flight")
  end
end

-- What the trip text says about what the planner could not know: flights and the Hearthstone depend on what you opened or
-- have. Returns a list of short lines (empty when there is nothing to warn about).
function RL.FlightsNote(steps)
  local lines = {}
  if NumTaxiNodes and TaxiNodeGetType then               -- only where this client lets RouteLite read the flight map
    local f = RouteLiteDB and RouteLiteDB.flights
    local any = type(f) == "table" and next(f.edges or {}) ~= nil
    local usesFlight = false
    for _, s in ipairs(steps or {}) do if s.kind == "fly" then usesFlight = true end end
    if not any then
      -- the attention box says it, with a button; the text only repeats it when the box was dismissed
      if not (RL.CalloutWanted and RL.CalloutWanted()) then
        lines[#lines + 1] = "Flights are not counted yet: open a flight master and RouteLite will add the flights you can take, and this route may change."
      end
    elseif usesFlight then
      lines[#lines + 1] = "Flights come from the flight masters you have opened. Opening more can update this route."
    else
      lines[#lines + 1] = "Only flights from flight masters you have opened are counted. Opening more can update this route."
    end
  end
  if HasHearthstone() and not RL.BindMap() then
    lines[#lines + 1] = "Hearthstone not counted: RouteLite does not know where it is bound (stand at your inn and type /rlite hearth set)."
  end
  return lines
end

-- ===== Commands and events =====
-- /rlite flights            what is known     /rlite flights forget   start again
-- /rlite hearth             what RouteLite knows about your Hearthstone     /rlite hearth set   bind = the map you stand on now
function RL.FlightsCommand(arg)
  local sub = (arg or ""):match("^(%S*)")
  if sub == "forget" then
    local n = 0
    local f = DB()
    for _, m in pairs((f and f.nodes) or {}) do if m then n = n + 1 end end
    if RouteLiteDB then RouteLiteDB.flights = nil; RouteLiteDB.flightTimes = nil end
    indexCache = nil
    RL.Print(("Flight paths forgotten (%d). They come back as you visit flight masters."):format(n))
    return
  end
  local f = DB()
  local nodes, edges = 0, 0
  if f then
    for _, m in pairs(f.nodes) do if m then nodes = nodes + 1 end end
    for _, t in pairs(f.edges) do for _ in pairs(t) do edges = edges + 1 end end
  end
  local timed = 0
  for _ in pairs((RouteLiteDB and RouteLiteDB.flightTimes) or {}) do timed = timed + 1 end
  local built = 0
  local side = UnitFactionGroup and UnitFactionGroup("player")
  for _, row in pairs((RL.DATA and RL.DATA.FLIGHT_TIMES and side and RL.DATA.FLIGHT_TIMES[side]) or {}) do
    for _ in pairs(row) do built = built + 1 end
  end
  RL.Print(("Flight paths: %d place%s known, %d flight%s recorded, %d timed by you, %d built-in times. %s"):format(nodes, nodes == 1 and "" or "s", edges, edges == 1 and "" or "s",
    timed, built, (NumTaxiNodes and TaxiNodeGetType) and "Open a flight master to record more." or "This client does not offer the flight map to addons."))
end

function RL.HearthCommand(arg)
  local sub = (arg or ""):match("^(%S*)")
  if sub == "set" then
    local map = C_Map.GetBestMapForUnit("player")
    if RouteLiteDB and map then
      RouteLiteDB.bindMap, RouteLiteDB.bindName = map, RL.MapName(map)
      RL.HearthReset()
      RL.Print(("Hearthstone bound at %s (set by hand)."):format(RL.MapName(map)))
    end
    return
  elseif sub == "auto" then
    if RouteLiteDB then RouteLiteDB.bindMap, RouteLiteDB.bindName = nil, nil end
    RL.HearthReset()
    RL.Print("Hearthstone: read from the game's bind location again.")
    return
  end
  local map, name = RL.BindMap()
  local wait = Cooldown()
  RL.Print(("Hearthstone: %s. Bound at %s%s. %s"):format(HasHearthstone() and "in your bags" or "not in your bags",
    name or "an unknown place", map and (" (" .. RL.MapName(map) .. ")") or " (RouteLite does not know this place: /rlite hearth set while you stand there)",
    wait > 0 and (("Cooldown: %d s left."):format(math.floor(wait))) or "Ready."))
end

local ev = CreateFrame("Frame")
if pcall(ev.RegisterEvent, ev, "TAXIMAP_OPENED") then end
if pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD") then end
local hinted, queued = false, false
ev:SetScript("OnEvent", function(_, event)
  if event == "TAXIMAP_OPENED" then
    if queued then return end
    queued = true
    C_Timer.After(0.3, function() queued = false; RL.FlightsLearn() end)       -- the node list fills a moment after the window opens
  elseif event == "PLAYER_ENTERING_WORLD" and not hinted then
    hinted = true
    C_Timer.After(15, function()
      local f = RouteLiteDB and RouteLiteDB.flights
      local any = f and next(f.edges or {}) ~= nil
      if not any and UnitLevel("player") >= 10 and NumTaxiNodes then
        RL.Print("Tip: open a flight master once and RouteLite will use flight paths (and your Hearthstone) in your travel routes.")
      end
    end)
  end
end)

-- 0.53: Settings asks first
function RL.FlightsForgetAsk()
  RL.Confirm("Forget the flight masters you've learned?\nThey come back as you visit them.", "Forget", function() RL.FlightsCommand("forget") end)
end
