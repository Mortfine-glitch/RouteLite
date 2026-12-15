-- 0.57: two previews in a window of their own (Windows.lua), like a dungeon's quest list:
--   a zone's quests        click a zone in "Where do you want to quest?"
--   a quest's chain        click a quest title in the Quest Tracker: what comes next and what to prepare
-- Both stay live (rebuilt with the other windows) and every line that leads somewhere sets a waypoint or a trip.
local _, RL = ...

local GREY, GOLD, BLUE, GREEN, RED = "|cff9d9d9d", "|cffffd100", "|cff66ccff", "|cff40ff40", "|cffff7070"
local MAX_NEXT = 8          -- how far the "what comes next" list follows a chain

local giverCache = {}
local function Giver(id)
  local g = giverCache[id]
  if g == nil then
    g = (RL.QuestGiver and RL.QuestGiver(id)) or false
    giverCache[id] = g
  end
  return g or nil
end
function RL.PreviewCacheClear() giverCache = {} end

local function Name(id) return (RL.QuestNameById and RL.QuestNameById(id)) or ("Quest " .. tostring(id)) end
local function Level(e) return (e and RL.QuestLevelOf and RL.QuestLevelOf(e)) or 0 end
local function LevelTag(e) return (e and RL.LevelTag) and RL.LevelTag(e) or "" end
local function ChainTag(id) return RL.ChainTag and RL.ChainTag(id) or "" end
local function Where(g) return RL.ChainWhere and RL.ChainWhere(g) or "" end

-- go to a quest's giver: a waypoint on this map, a trip to another
local function GoToGiver(id, name)
  return function()
    if RL.GoToStep then RL.GoToStep({ name = name or Name(id), giver = Giver(id) }) end
  end
end

-- ===== A zone's quests =====
local openPre = {}          -- zone sections you unfolded ("map:pre")
local STATUS_HEAD = {
  ok = "Ready to pick up",
  level = "Open at a higher level",
  pre = "Need an earlier quest first",
}

function RL.ZonePreviewLines(z)
  local lines = {}
  if not z then return lines end
  local here = C_Map.GetBestMapForUnit("player")
  local lvl = UnitLevel("player")
  lines[#lines + 1] = {
    text = ("%s%s|r  %slevels %d-%d|r%s"):format(GOLD, z.name, GREY, z.min or 0, z.max or 0,
      (z.map == here) and ("  " .. GREEN .. "(you are here)|r") or ""),
  }
  if z.map ~= here then
    lines[#lines + 1] = {
      text = GREEN .. "> Travel to " .. z.name .. "|r",
      right = (RL.TravelCost and RL.TravelCost(here, z.map)) and GREY .. "click|r" or "",
      onClick = function() if RL.SetDestination then RL.SetDestination(z) end end,
      tip = { "Travel", "Starts a trip there: the guide and the arrow lead the way (flights you opened count)." },
    }
  end
  local st = RL.ZoneStats and RL.ZoneStats(z.map)
  if st and st.n + (st.log or 0) > 0 then
    local parts = { ("%d to pick up"):format(st.n) }
    if (st.log or 0) > 0 then parts[#parts + 1] = ("%d in your log"):format(st.log) end
    local right = ""
    if RL.XPEnabled and RL.XPEnabled() and (st.simXp or 0) > 0 and RL.XPShort then
      right = ("%s+%s XP|r"):format(RL.XP_COLOR or "", RL.XPShort(st.simXp))
    end
    lines[#lines + 1] = { text = GREY .. table.concat(parts, ", ") .. "|r", right = right }
  end

  -- the quests of your log that still need you here
  local lg = RL.LogInZone and RL.LogInZone(z.map)
  if lg and lg.n > 0 then
    lines[#lines + 1] = { text = ("%sIn your log|r %s(%d)|r"):format(GOLD, GREY, lg.n) }
    for _, id in ipairs(lg.ids) do
      local ql = lg.lvl and lg.lvl[id] or 0
      lines[#lines + 1] = {
        text = ("  |cff%s[%d]|r %s%s"):format(RL.DiffColor and RL.DiffColor(ql) or "ffd100", ql, Name(id), ChainTag(id)),
        onClick = function() RL.QuestPreview(id) end,
        tip = { Name(id), "In your log. Click: what comes next in its chain." },
      }
    end
  end

  if not (RL.AvailGather and RL.AvailIndexReady and RL.AvailIndexReady()) then
    lines[#lines + 1] = { text = GREY .. "Reading the quest data... the list fills in a moment.|r" }
    return lines
  end
  local groups = { ok = {}, level = {}, pre = {} }
  for _, it in ipairs(RL.AvailGather("all", true, z.map)) do
    if groups[it.st] then table.insert(groups[it.st], it) end
  end
  table.sort(groups.ok, function(a, b)
    if (a.hard and 1 or 0) ~= (b.hard and 1 or 0) then return not a.hard end
    if Level(a.e) ~= Level(b.e) then return Level(a.e) < Level(b.e) end
    return a.e.id < b.e.id
  end)
  table.sort(groups.level, function(a, b)
    if (a.e.lvl or 0) ~= (b.e.lvl or 0) then return (a.e.lvl or 0) < (b.e.lvl or 0) end
    return a.e.id < b.e.id
  end)
  table.sort(groups.pre, function(a, b)
    if Level(a.e) ~= Level(b.e) then return Level(a.e) < Level(b.e) end
    return a.e.id < b.e.id
  end)
  local any = false
  for _, k in ipairs({ "ok", "level", "pre" }) do
    local list = groups[k]
    if #list > 0 then
      any = true
      -- the later steps of chains are many and not for now: folded until clicked
      local fkey = tostring(z.map) .. ":" .. k
      local folded
      if k == "pre" then folded = not openPre[fkey] end
      lines[#lines + 1] = {
        text = ("%s%s%s|r %s(%d)%s|r"):format(k == "ok" and GOLD or GREY, folded ~= nil and (folded and "+ " or "- ") or "", STATUS_HEAD[k], GREY, #list,
          folded and " - click to show" or ""),
        onClick = (folded ~= nil) and function() openPre[fkey] = (not openPre[fkey]) or nil; if RL.WindowRefreshAll then RL.WindowRefreshAll() end end or nil,
      }
      for _, it in ipairs(folded and {} or list) do
        local e = it.e
        local name = Name(e.id)
        local g = Giver(e.id)
        local right
        if k == "level" then right = ("%slevel %d|r"):format(GREY, e.lvl or 0)
        elseif k == "pre" then right = GREY .. "earlier quest|r"
        elseif it.hard then right = RED .. "hard|r"
        else
          local xp = RL.QuestXPRaw and RL.QuestXPRaw(e.id, Level(e), lvl)
          right = (xp and xp > 0 and RL.XPShort) and ("%s+%s XP|r"):format(RL.XP_COLOR or "", RL.XPShort(xp)) or ""
        end
        local body = { Where(g) }
        if k == "pre" and it.blocker then body[#body + 1] = "First: " .. Name(it.blocker) end
        body[#body + 1] = "Click: waypoint to the quest giver."
        lines[#lines + 1] = {
          text = "  " .. LevelTag(e) .. " " .. (k == "ok" and "" or GREY) .. name .. (k == "ok" and "" or "|r") .. ChainTag(e.id),
          right = right,
          onClick = GoToGiver(e.id, name),
          tip = { name, table.concat(body, "\n") },
        }
      end
    end
  end
  if not any and not (lg and lg.n > 0) then
    lines[#lines + 1] = { text = GREY .. "No quest left for you here.|r" }
  end
  return lines
end

function RL.ZonePreview(z)
  if not (z and RL.WindowOpen) then return nil end
  return RL.WindowOpen("zone:" .. tostring(z.map), z.name .. " - quests", function() return RL.ZonePreviewLines(z) end)
end

-- ===== A quest's chain: what comes next, what to prepare =====
local function LogQuest(id)
  for _, q in ipairs((RL.TrackerQuests and RL.TrackerQuests()) or {}) do if q.id == id then return q end end
end

-- the quests after this one: the one the data names next, else the one quest it opens (a fork stops the list)
local function NextOf(id)
  local x = RL.QuestExtra and RL.QuestExtra(id) or {}
  local kids = RL.ChainKids and RL.ChainKids(id)
  if x.next and RL.ChainEntry and RL.ChainEntry(x.next) then return x.next, kids and #kids > 1 end
  if kids and #kids >= 1 then return kids[1], #kids > 1 end
  return nil
end

function RL.QuestPreviewLines(id)
  local lines = {}
  if not id then return lines end
  local lvl = UnitLevel("player")
  local here = C_Map.GetBestMapForUnit("player")
  local q = LogQuest(id)
  local e = RL.ChainEntry and RL.ChainEntry(id)
  local ql = (q and q.level) or Level(e)
  lines[#lines + 1] = {
    text = ("|cff%s[%d]|r %s%s|r%s"):format(RL.DiffColor and RL.DiffColor(ql) or "ffd100", ql, GOLD, (q and q.title) or Name(id), ChainTag(id)),
  }
  -- where you are with it, and the waypoint the tracker title used to set
  if q then
    local status
    if q.complete then status = GREEN .. "Done: go and turn it in.|r"
    else
      local done, n = 0, 0
      for _, o in ipairs(q.objectives or {}) do n = n + 1; if o.finished then done = done + 1 end end
      status = n > 0 and ("%s%d of %d objectives done.|r"):format(GREY, done, n) or (GREY .. "In your log.|r")
    end
    lines[#lines + 1] = { text = status }
    local spot = RL.QuestAnywhere and RL.QuestAnywhere(id)
    if spot then
      lines[#lines + 1] = {
        text = GREEN .. "> Waypoint for this quest|r",
        onClick = function()
          if RL.SetManualWaypoint then
            RL.SetManualWaypoint(spot.map, spot.x, spot.y, (q.title or Name(id)), "you picked this", { qid = id, head = not q.complete or nil })
          end
        end,
        tip = { "Waypoint", "Points the arrow and the map at this quest (what the title click did before 0.57). Shift-click a title in the tracker does it at once." },
      }
    end
  end

  -- the chain so far: how many steps are behind you
  local ch = RL.QuestChain and RL.QuestChain(id)
  if ch and #ch.steps > 1 then
    local done = 0
    for i = 1, #ch.steps - 1 do if ch.steps[i].st == "done" then done = done + 1 end end
    lines[#lines + 1] = { text = ("%sBefore this one:|r %d quest%s, %d done"):format(GREY, #ch.steps - 1, #ch.steps > 2 and "s" or "", done) }
  end

  -- what comes next
  local nexts, seen, cur, fork = {}, { [id] = true }, id, false
  for _ = 1, MAX_NEXT do
    local nx, branch = NextOf(cur)
    if not nx or seen[nx] then break end
    seen[nx] = true
    nexts[#nexts + 1] = nx
    if branch then fork = true; break end
    cur = nx
  end
  local x = RL.QuestExtra and RL.QuestExtra(id) or {}
  local prep = {}
  if #nexts == 0 then
    lines[#lines + 1] = { text = GREY .. "Nothing follows: this quest ends here.|r" }
  else
    lines[#lines + 1] = { text = ("%sWhat comes next|r %s(%d%s)|r"):format(GOLD, GREY, #nexts, fork and "+" or "") }
    local check = RL.StatusChecker and RL.StatusChecker()
    for i, nid in ipairs(nexts) do
      local ne = RL.ChainEntry and RL.ChainEntry(nid)
      local g = Giver(nid)
      local nst = (ne and check) and check(ne) or nil
      local right = ""
      if ne and (ne.lvl or 0) > lvl then right = ("%sneeds level %d|r"):format(RED, ne.lvl)
      elseif nst == "done" then right = GREEN .. "done|r"
      elseif nst == "log" then right = BLUE .. "in your log|r" end
      lines[#lines + 1] = {
        text = ("  %d. %s %s"):format(i, LevelTag(ne), Name(nid)),
        right = right,
        onClick = GoToGiver(nid),
        tip = { Name(nid), Where(g) .. "\nClick: waypoint to where it starts." },
      }
      local nx = RL.QuestExtra and RL.QuestExtra(nid) or {}
      if i == 1 then
        lines[#lines + 1] = { text = "      " .. GREY .. Where(g) .. "|r" }
        if g and g.map and here and g.map ~= here and RL.MapName then
          prep[#prep + 1] = ("The next step starts in %s."):format(RL.MapName(g.map))
        end
        if ne and (ne.lvl or 0) > lvl then prep[#prep + 1] = ("The next step needs level %d (you are %d)."):format(ne.lvl, lvl) end
      end
      if #(nx.bring or {}) > 0 and RL.ItemNames then
        prep[#prep + 1] = ("Keep for '%s': %s."):format(Name(nid), RL.ItemNames(nx.bring))
      end
    end
    if fork then lines[#lines + 1] = { text = "      " .. GREY .. "...then the chain splits into several quests.|r" } end
  end

  -- what to prepare: items to keep, level, where to go, group
  if #(x.bring or {}) > 0 and RL.ItemNames then table.insert(prep, 1, ("Bring: %s."):format(RL.ItemNames(x.bring))) end
  if x.given and RL.ItemNames then prep[#prep + 1] = ("You are given %s: do not sell or destroy it."):format(RL.ItemNames({ x.given })) end
  if x.shareable then prep[#prep + 1] = "It can be shared with your group." end
  if x.repeatable then prep[#prep + 1] = "Repeatable." end
  if #prep > 0 then
    lines[#lines + 1] = { text = GOLD .. "To prepare|r" }
    for _, p in ipairs(prep) do lines[#lines + 1] = { text = "  " .. p } end
  end
  return lines
end

function RL.QuestPreview(id)
  if not (id and RL.WindowOpen) then return nil end
  local q = LogQuest(id)
  return RL.WindowOpen("quest:" .. tostring(id), ((q and q.title) or Name(id)) .. " - what's next", function() return RL.QuestPreviewLines(id) end)
end
