-- Best route: like a GPS, plans the order of everything to do on this map (pick up quests, do their objectives,
-- turn them in) so that the total walking distance is as short as possible, while keeping the logical order
-- (a quest is picked up before its objectives, and handed in after them).
-- Method: nearest-next greedy, then 2-opt improvements that respect those ordering rules. Re-planned as you move.
local _, RL = ...

local SPEED = 7                -- yards per second at normal run speed
local MAX_OPT = 36             -- above this many stops the 2-opt pass is skipped
local plan = { legs = {}, total = 0, eta = 0, xp = 0 }
local skipped = {}
local stickyKey
local VERB = { available = "Pick up", slay = "Kill", object = "Use", loot = "Collect", complete = "Turn in" }
RL.VERB = VERB

function RL.RouteEnabled() return not (RouteLiteDB and RouteLiteDB.gps == false) end
function RL.RoutePlan() return plan end
function RL.RouteFirstLeg() return plan.legs[1] end

local function Dist(ax, ay, bx, by, w, h)
  return (((ax - bx) / 100 * w) ^ 2 + ((ay - by) / 100 * h) ^ 2) ^ 0.5
end

local function Copy(t) local o = {}; for i, v in ipairs(t) do o[i] = v end; return o end

-- ===== Stops =====
-- Every stop: { id, kind, quest, title, label, npc, cands = {{x,y},...}, deps = {stopId,...}, xp }
-- A stop with several candidate points (kill / collect spots) is resolved to the candidate closest to where you come from.
local function QuestChain(add, id, title, level, pickup, kinds, complete, map)
  local deps = {}
  if pickup then deps[1] = pickup.id end
  local objIds, known = {}, false
  if not complete then
    local spots = RL.QuestSpots(id, map)
    for _, kind in ipairs({ "slay", "object", "loot" }) do
      if spots[kind] then
        known = true
        if (not kinds) or kinds[kind] then
          local s = add({ kind = kind, quest = id, title = title, label = spots[kind].label, cands = spots[kind].pts, deps = Copy(deps) })
          objIds[#objIds + 1] = s.id
        end
      end
    end
  end
  -- An accepted quest whose objectives we cannot locate is not handed in by the plan (it is not done yet).
  if complete or #objIds > 0 or (pickup and not known) then
    local t = RL.QuestTurnIn(id, map)
    if t then
      local tdeps = Copy(deps)
      for _, oid in ipairs(objIds) do tdeps[#tdeps + 1] = oid end
      add({ kind = "complete", quest = id, title = title, npc = t.npc, cands = t.pts, deps = tdeps, xp = RL.QuestXPById(id, level) })
    end
  end
end

local KIND = { monster = "slay", item = "loot", object = "object" }

local function BuildStops(map)
  local stops = {}
  local function add(s) s.id = #stops + 1; stops[s.id] = s; return s end

  -- 1) quests already in your log
  for _, q in ipairs(RL.TrackerQuests and RL.TrackerQuests() or {}) do
    if not skipped[q.id] then
      local kinds = {}
      for _, o in ipairs(q.objectives or {}) do
        if not o.finished and KIND[o.type] then kinds[KIND[o.type]] = true end
      end
      QuestChain(add, q.id, q.title, q.level, nil, kinds, q.complete, map)
    end
  end

  -- 0.47.9: "From my log" (LogRoute.lua): no new pickups, or (option) only givers close to the stops of your log
  local fromLog = RL.LogRouteOn and RL.LogRouteOn()
  local onTheWay
  if fromLog and RL.LogPickupsOn and RL.LogPickupsOn() then
    local pts = {}
    for _, st in ipairs(stops) do for _, c in ipairs(st.cands or {}) do pts[#pts + 1] = c end end
    onTheWay = function(e)
      for _, c in ipairs(pts) do
        if math.abs(c[1] - e.x) < 6 and math.abs(c[2] - e.y) < 6 then return true end
      end
      return false
    end
  end

  -- 2) quests available here (same scope as the "Available Now" list), planned as pick up -> objectives -> turn in
  if RL.AvailGather and (not fromLog or onTheWay) then
    for _, it in ipairs(RL.AvailGather("now")) do
      local e = it.e
      if it.st == "ok" and not it.hard and not skipped[e.id] and (not onTheWay or onTheWay(e)) then
        local title = RL.AvailQuestName and RL.AvailQuestName(e) or ("Quest " .. e.id)
        local pickup = add({ kind = "available", quest = e.id, title = title, npc = e.npc, cands = { { e.x, e.y } }, deps = {}, xp = RL.QuestXPById(e.id, e.lvl) })
        QuestChain(add, e.id, title, e.lvl, pickup, nil, false, map)
      end
    end
  end
  return stops
end

-- ===== Planning =====
local function Resolve(stop, fx, fy, w, h)
  local best, bd
  for _, c in ipairs(stop.cands) do
    local d = Dist(fx, fy, c[1], c[2], w, h)
    if not bd or d < bd then best, bd = c, d end
  end
  return best, bd
end

local function Cost(seq, stops, sx, sy, w, h)
  local x, y, total, locs = sx, sy, 0, {}
  for i, id in ipairs(seq) do
    local c, d = Resolve(stops[id], x, y, w, h)
    total = total + d; x, y = c[1], c[2]; locs[i] = c
  end
  return total, locs
end

local function Feasible(seq, stops)
  local pos = {}
  for i, id in ipairs(seq) do pos[id] = i end
  for i, id in ipairs(seq) do
    for _, d in ipairs(stops[id].deps) do
      if not pos[d] or pos[d] > i then return false end
    end
  end
  return true
end

local function Greedy(stops, sx, sy, w, h)
  local done, seq, x, y = {}, {}, sx, sy
  for _ = 1, #stops do
    local best, bd, bc
    for _, s in ipairs(stops) do
      if not done[s.id] then
        local ready = true
        for _, d in ipairs(s.deps) do if not done[d] then ready = false; break end end
        if ready then
          local c, dd = Resolve(s, x, y, w, h)
          if not bd or dd < bd then best, bd, bc = s, dd, c end
        end
      end
    end
    if not best then break end
    done[best.id] = true; seq[#seq + 1] = best.id; x, y = bc[1], bc[2]
  end
  return seq
end

local function Improve(seq, stops, sx, sy, w, h)
  local best = Cost(seq, stops, sx, sy, w, h)
  for _ = 1, 3 do
    local improved = false
    for i = 1, #seq - 1 do
      for j = i + 1, #seq do
        local cand = {}
        for k = 1, i - 1 do cand[#cand + 1] = seq[k] end
        for k = j, i, -1 do cand[#cand + 1] = seq[k] end
        for k = j + 1, #seq do cand[#cand + 1] = seq[k] end
        if Feasible(cand, stops) then
          local c = Cost(cand, stops, sx, sy, w, h)
          if c < best - 1 then seq, best, improved = cand, c, true end
        end
      end
    end
    if not improved then break end
  end
  return seq, best
end

local function StopKey(s) return s.kind .. ":" .. s.quest end

-- Keeps the current first stop unless another one is clearly better (avoids the arrow flip-flopping as you walk).
local function Sticky(seq, stops, sx, sy, w, h)
  if not stickyKey or #seq < 2 then return seq end
  for i = 2, #seq do
    if StopKey(stops[seq[i]]) == stickyKey then
      local cand = { seq[i] }
      for k = 1, #seq do if k ~= i then cand[#cand + 1] = seq[k] end end
      if Feasible(cand, stops) then
        local c0 = Cost(seq, stops, sx, sy, w, h)
        local c1 = Cost(cand, stops, sx, sy, w, h)
        if c1 <= c0 * 1.1 + 15 then return cand end
      end
      break
    end
  end
  return seq
end

local function Eta(seconds)
  if seconds < 60 then return ("%d s"):format(math.floor(seconds + 0.5)) end
  return ("%d min"):format(math.floor(seconds / 60 + 0.5))
end
RL.RouteEta = Eta

local function Near(a, b) return math.abs(a.x - b.x) < 0.7 and math.abs(a.y - b.y) < 0.7 end

function RL.RouteRebuild()
  local map = C_Map.GetBestMapForUnit("player")
  local px, py
  if map and RL.PlayerPos then px, py = RL.PlayerPos(map) end
  if not (map and px) then plan = { legs = {}, total = 0, eta = 0, xp = 0 }; return end
  local w, h = RL.MapSize(map)
  local sx, sy = px * 100, py * 100
  local stops = BuildStops(map)
  if #stops == 0 then plan = { legs = {}, total = 0, eta = 0, xp = 0 }; if RL.TrackerRefresh then RL.TrackerRefresh() end; return end

  local seq = Greedy(stops, sx, sy, w, h)
  if #stops <= MAX_OPT then seq = Improve(seq, stops, sx, sy, w, h) end
  seq = Sticky(seq, stops, sx, sy, w, h)
  local _, locs = Cost(seq, stops, sx, sy, w, h)

  -- Legs: consecutive stops at the same place (same NPC / same mob) are shown as one line
  local legs, lastX, lastY, totalXP = {}, sx, sy, 0
  for i, id in ipairs(seq) do
    local s, c = stops[id], locs[i]
    local d = Dist(lastX, lastY, c[1], c[2], w, h)
    lastX, lastY = c[1], c[2]
    if s.kind == "complete" then totalXP = totalXP + (s.xp or 0) end
    local prev = legs[#legs]
    if prev and prev.kind == s.kind and prev.npc == s.npc and prev.label == s.label and Near(prev, { x = c[1], y = c[2] }) then
      prev.count = prev.count + 1
      prev.xp = (prev.xp or 0) + (s.xp or 0)
      prev.titles[#prev.titles + 1] = s.title
    else
      legs[#legs + 1] = { key = StopKey(s), kind = s.kind, quest = s.quest, npc = s.npc, label = s.label, map = map,
        x = c[1], y = c[2], dist = d, count = 1, xp = s.xp or 0, titles = { s.title } }
    end
  end
  local total = 0
  for _, leg in ipairs(legs) do
    total = total + leg.dist
    local sub = (leg.count > 1) and ("(%d quests)"):format(leg.count) or ((leg.titles[1] or "") .. ((type(leg.quest) == "number" and RL.ChainTag) and RL.ChainTag(leg.quest) or ""))
    if leg.kind == "available" then
      leg.l1, leg.l2 = leg.npc or "Quest giver", sub
    elseif leg.kind == "complete" then
      leg.l1, leg.l2 = leg.npc and ("Turn in: " .. leg.npc) or "Turn in", sub
    else
      leg.l1, leg.l2 = (VERB[leg.kind] or "Go") .. ": " .. (leg.label or "objective"), sub
    end
  end
  plan = { legs = legs, total = total, eta = total / SPEED, xp = totalXP }
  stickyKey = legs[1] and legs[1].key or nil
  if RL.TrackerRefresh then RL.TrackerRefresh() end
end

-- Skip the whole quest of the first stop (you decided not to do it)
function RL.RouteSkip()
  local leg = plan.legs[1]
  if leg then skipped[leg.quest] = true; stickyKey = nil end
  RL.RouteRebuild()
end

function RL.RouteToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.gps = not RL.RouteEnabled()
  if RL.ArrowRetarget then RL.ArrowRetarget() end
end

-- ===== Triggers =====
local pending = false
local function Later(delay)
  if pending then return end
  pending = true
  C_Timer.After(delay, function() pending = false; RL.RouteRebuild() end)
end

local prevReady = RL.OnQuestieReady
function RL.OnQuestieReady()
  if prevReady then prevReady() end
  Later(0.5)
  -- 0.39.1: the planner (the most expensive work RouteLite does) runs again only when your log changed or you walked
  -- about 1% of the map, or every 30 seconds; quest events still replan at once
  local gate = {}
  C_Timer.NewTicker(4, function() if RL.ChangeGate(gate, 1, 30) then RL.RouteRebuild() end end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do
  ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "ZONE_CHANGED_NEW_AREA" then skipped = {}; stickyKey = nil; if RL.StopsClearCache then RL.StopsClearCache() end end
  Later(0.6)
end)
