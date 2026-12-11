-- Where your class trainers are, and the way there.
-- QuestieDB knows every NPC with its title ("Warrior Trainer"), the side it is friendly to and where it stands. The
-- trainers of your class and faction are found once per session (a little at a time), then ranked by how long it takes
-- to reach them from where you are: walking time on this map, or the travel plan (runs, zeppelins, boats) to their zone.
-- The trainers of another race's starting zone are left out unless you are standing in it.
local _, RL = ...

local CLASS_NAME = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
local WALK_SPEED = 7          -- yards per second, the same estimate the route uses
local lists = {}              -- "CLASS:Faction" -> { state = "running"|"done"|"failed", list, waiting, done, total }

local function PlayerKey()
  local _, token = UnitClass("player")
  local faction = UnitFactionGroup and UnitFactionGroup("player") or "Horde"
  return (token or "?") .. ":" .. tostring(faction), token, faction
end

-- The trainers of your class and side. Returns the list when it is ready, nil while it is being searched.
-- cb (optional) is called when the list becomes ready.
function RL.TrainerListEnsure(cb)
  local key, token, faction = PlayerKey()
  local want = CLASS_NAME[token]
  if not want then return nil end
  local entry = lists[key]
  if entry then
    if entry.state == "done" then if cb then cb() end; return entry.list end
    if cb and entry.state == "running" then entry.waiting[#entry.waiting + 1] = cb end
    return nil
  end

  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Npc and lib.Npc.GetAllIds and lib.Npc.subName and RL.FirstSpawn) then return nil end
  local ok, all = pcall(lib.Npc.GetAllIds)
  if not (ok and type(all) == "table") then return nil end
  local ids = {}
  if #all > 0 then for i = 1, #all do ids[i] = all[i] end
  else for k in pairs(all) do if type(k) == "number" then ids[#ids + 1] = k end end end

  entry = { state = "running", list = {}, waiting = {}, done = 0, total = #ids }
  lists[key] = entry
  if cb then entry.waiting[1] = cb end
  local title = (want .. " trainer"):lower()
  local sideLetter = (faction == "Alliance") and "A" or "H"
  local pos = 1
  local function step()
    local last = math.min(pos + 399, #ids)
    for i = pos, last do
      local id = ids[i]
      local okS, sub = pcall(lib.Npc.subName, id)
      if okS and type(sub) == "string" and sub:lower() == title then
        local okF, friendly = pcall(lib.Npc.friendlyToFaction, id)
        if okF and type(friendly) == "string" and friendly:find(sideLetter, 1, true) then
          local spot = RL.FirstSpawn(lib, { id })
          if spot then
            entry.list[#entry.list + 1] = { id = id, name = spot.npc or ("NPC " .. id), map = spot.map, x = spot.x, y = spot.y }
          end
        end
      end
    end
    pos, entry.done = last + 1, last
    if pos <= #ids then
      C_Timer.After(0, step)
    else
      entry.state = "done"
      for _, fn in ipairs(entry.waiting) do pcall(fn) end
      entry.waiting = {}
      if RL.TrainRefresh then pcall(RL.TrainRefresh) end
    end
  end
  step()
  return entry.state == "done" and entry.list or nil
end

-- Progress of the search, 0-100 (nil when there is nothing running)
function RL.TrainerSearchPercent()
  local entry = lists[(PlayerKey())]
  if not entry then return nil end
  if entry.state == "done" then return 100 end
  return math.floor(entry.done / math.max(entry.total, 1) * 100)
end

function RL.TrainerWhere(t)
  return ("%s (%.1f, %.1f)"):format(RL.MapName(t.map), t.x, t.y)
end

-- The closest trainers first: { name, map, x, y, kind = "here"|"trip"|"noroute", dist (yards, same map), steps, cost }
function RL.NearestTrainers(n)
  local list = RL.TrainerListEnsure()
  if not list then return nil end
  local here = C_Map.GetBestMapForUnit("player")
  local px, py, w, h
  if here and RL.PlayerPos then px, py = RL.PlayerPos(here) end
  if here and RL.MapSize then w, h = RL.MapSize(here) end
  local out = {}
  for _, t in ipairs(list) do
    if not (RL.IsOtherStartZone and RL.IsOtherStartZone(t.map)) then
      local e = { id = t.id, name = t.name, map = t.map, x = t.x, y = t.y }
      if t.map == here then
        e.kind = "here"
        if px and w then e.dist = (((t.x / 100 - px) * w) ^ 2 + ((t.y / 100 - py) * h) ^ 2) ^ 0.5 end
        e.cost = (e.dist or 0) / WALK_SPEED
      else
        local cost = RL.TravelCost and RL.TravelCost(here, t.map)
        local plan = RL.TravelPlan and RL.TravelPlan(here, t.map)
        if cost and plan then e.kind, e.cost, e.steps = "trip", cost, #plan
        else e.kind, e.cost = "noroute", 1e9 end
      end
      out[#out + 1] = e
    end
  end
  -- 0.41: a trainer on the map you stand on always comes before one in another zone. Walking time (seconds) and trip
  -- weights are not the same unit, so in a city the size of Thunder Bluff a trip to Mulgore could win before.
  local KIND = { here = 1, trip = 2, noroute = 3 }
  table.sort(out, function(a, b)
    if a.kind ~= b.kind then return KIND[a.kind] < KIND[b.kind] end
    if a.cost ~= b.cost then return a.cost < b.cost end
    return a.name < b.name
  end)
  if n then while #out > n do table.remove(out) end end
  return out
end

-- "340 yd (about 49 s)" or "2 steps" or "no known route"
function RL.TrainerDistanceText(e)
  if e.kind == "here" then
    if not e.dist then return "|cff40ff40this zone|r" end
    return ("|cff40ff40%d yd|r |cff9d9d9d(about %d s)|r"):format(math.floor(e.dist + 0.5), math.floor(e.cost + 0.5))
  elseif e.kind == "trip" then
    return ("|cffffd100%d step%s|r"):format(e.steps, e.steps > 1 and "s" or "")
  end
  return "|cffff5050no known route|r"
end

-- Waypoint on this map, or the travel steps ending at the trainer
function RL.GoToTrainer(t)
  local label = ("train at %s (%s)"):format(t.name, RL.MapName(t.map))
  local how = RL.GoToPoint(t.map, t.x, t.y, label)
  if how == "waypoint" then RL.Print(("Waypoint set: %s."):format(label)) end
  return how
end

-- /rlite train go     route to the closest trainer
-- /rlite train where  the closest trainers, in chat
function RL.TrainerCommand(sub)
  local function withList(fn)
    local list = RL.TrainerListEnsure()
    if list then
      fn()
    else
      RL.TrainerListEnsure(fn)          -- runs fn when the search is over
      RL.Print("Looking for your class trainers... one moment.")
    end
  end
  if sub == "go" then
    withList(function()
      local best = RL.NearestTrainers(1)
      if best and best[1] then RL.GoToTrainer(best[1]) else RL.Print("No class trainer found for you.") end
    end)
  elseif sub == "where" then
    withList(function()
      local list = RL.NearestTrainers(5) or {}
      if #list == 0 then RL.Print("No class trainer found for you."); return end
      RL.Print("Closest class trainers:")
      for i, e in ipairs(list) do
        local txt = (e.kind == "here" and e.dist) and ("%d yd"):format(math.floor(e.dist + 0.5))
          or (e.kind == "trip" and ("%d step%s"):format(e.steps, e.steps > 1 and "s" or "")) or "no known route"
        print(("  %d. %s - %s - %s"):format(i, e.name, RL.TrainerWhere(e), txt))
      end
    end)
  end
end
