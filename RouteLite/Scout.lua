-- Scouting a zone for route building. Nothing here changes how the addon behaves in play: it writes what it finds into
-- your saved variables so the file can be read later, which is how an Alliance route gets written without an Alliance
-- character to play.
--   /rlite scout          the zone you stand in: every quest for your race and class, with giver, coordinates, level,
--                         prerequisite and what follows in the chain, plus who takes the quest back
--   /rlite scout here     the same, plus the innkeeper, flight master and other useful NPCs around you
--   /rlite scout zones    the zone list with its quest counts, your flight map, and the transports you know
--   /rlite scout clear    forgets everything scouted
-- Everything lands in RouteLiteDB.scout, so it is in
-- WTF/Account/<ACCOUNT>/SavedVariables/RouteLite.lua once you log out or type /reload.
local _, RL = ...

local MAX_QUESTS, MAX_PLACES = 300, 60

local function Store()
  if not RouteLiteDB then return nil end
  RouteLiteDB.scout = RouteLiteDB.scout or {}
  return RouteLiteDB.scout
end

local function Who()
  local name, class = UnitClass("player")
  local race, file = UnitRace("player")
  return ("%s %s, level %d, %s"):format(tostring(race), tostring(name), UnitLevel("player"),
    tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")), file
end

-- One quest, written as a line a person can read and a route can be built from
local function QuestLine(e, st)
  local lib = RL.Lib and RL.Lib()
  local name = (RL.AvailQuestName and RL.AvailQuestName(e)) or e.name or ("quest " .. e.id)
  local turn
  if lib and e.map and RL.QuestTurnIn then
    local t = RL.QuestTurnIn(e.id, e.map)
    if t and t.npc then
      local p = t.pts and t.pts[1]
      turn = p and ("%s (%.1f, %.1f)"):format(t.npc, p[1], p[2]) or t.npc
    end
  end
  return ("%d\t%s\treq %d\tlevel %s\tfrom %s (%.1f, %.1f)\tturn in %s\tpre %s\tnext %s\t%s"):format(
    e.id, (name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")),
    e.lvl or 0, tostring(e.qlvl or "?"),
    tostring(e.npc or "?"), e.x or 0, e.y or 0,
    tostring(turn or "?"),
    (e.pre1 and #e.pre1 > 0) and table.concat(e.pre1, ",") or "-",
    (e.nextQ and e.nextQ > 0) and tostring(e.nextQ) or "-",
    tostring(st or "?"))
end

local function ScoutZone(withPlaces)
  local s = Store()
  if not s then RL.Print("Saved variables are not ready yet."); return end
  if not (RL.AvailIndexReady and RL.AvailIndexReady()) then
    RL.Print("The quest index is still being built. Try again in a few seconds.")
    return
  end
  local map = C_Map.GetBestMapForUnit("player")
  local zone = (GetZoneText and GetZoneText()) or "?"
  local who, file = Who()
  local out = { ("-- %s -- %s (map %d) -- race file %s"):format(who, zone, map or 0, tostring(file)) }
  local list = RL.AvailGather("all", true) or {}
  for i, it in ipairs(list) do
    if i > MAX_QUESTS then out[#out + 1] = ("... and %d more"):format(#list - MAX_QUESTS); break end
    out[#out + 1] = QuestLine(it.e, it.st)
  end
  s[zone] = out
  RL.Print(("Scouted %s: %d quests written to your saved variables. Type /reload, then send the RouteLite.lua file."):format(zone, math.min(#list, MAX_QUESTS)))

  if withPlaces then
    if not (RL.PlacesReady and RL.PlacesReady()) then
      RL.Print("Looking for the useful NPCs around you... run /rlite scout here again in a moment.")
      if RL.PlacesEnsure then RL.PlacesEnsure() end
      return
    end
    local places = {}
    for _, cat in ipairs({ "innkeeper", "flight", "repair", "general", "trainer", "bank", "stable" }) do
      for _, p in ipairs((RL.PlacesNearest and RL.PlacesNearest(cat, 8)) or {}) do
        if #places >= MAX_PLACES then break end
        places[#places + 1] = ("%s\t%s\t%s (%.1f, %.1f)"):format(cat, tostring(p.name), tostring(RL.MapName and RL.MapName(p.map) or p.map), p.x or 0, p.y or 0)
      end
    end
    s[zone .. " - places"] = places
    RL.Print(("Also wrote %d useful NPCs around %s."):format(#places, zone))
  end
end

local function ScoutZones()
  local s = Store()
  if not s then RL.Print("Saved variables are not ready yet."); return end
  local who = Who()
  local out = { "-- " .. who }
  local level = UnitLevel("player")
  for _, z in ipairs((RL.ZoneCandidates and RL.ZoneCandidates(level)) or {}) do
    local st = z.stats
    out[#out + 1] = ("%d\t%s\tlevels %d-%d\t%s quests you can do"):format(z.map or 0, tostring(z.name), z.min or 0, z.max or 0, st and st.n or "?")
  end
  local f = RouteLiteDB and RouteLiteDB.flights
  if type(f) == "table" and type(f.edges) == "table" then
    for from, tos in pairs(f.edges) do
      for to in pairs(tos) do
        out[#out + 1] = ("flight\t%s -> %s"):format(tostring(RL.MapName and RL.MapName(from) or from), tostring(RL.MapName and RL.MapName(to) or to))
      end
    end
  else
    out[#out + 1] = "flight\t(none recorded yet: open a flight master once)"
  end
  s["zones"] = out
  RL.Print(("Wrote %d lines about zones and travel. Type /reload, then send the RouteLite.lua file."):format(#out))
end

function RL.ScoutCommand(arg)
  local sub = (arg or ""):lower():match("^%s*(%S*)")
  if sub == "clear" then
    if RouteLiteDB then RouteLiteDB.scout = nil end
    RL.Print("Scouted notes cleared.")
  elseif sub == "zones" then
    ScoutZones()
  elseif sub == "here" then
    ScoutZone(true)
  elseif sub == "" then
    ScoutZone(false)
  else
    RL.Print("/rlite scout [here|zones|clear]")
  end
end
