-- Quest tracker: our own window with three tabs.
--   Tracker : the quests in your log, with live objective progress, icons and distance to the next spot.
--   Zone    : the same, but only the quests of the zone you stand in.
--   Route   : a planned trip to another zone (its travel steps), then the planned order of the stops (see Router.lua),
--             like turn-by-turn directions.
local _, RL = ...

local MAX_ROWS = 14
local frame, rows, tabTracker, tabZone, tabRoute
local TABS = { tracker = true, zone = true, route = true }
local tab, offset = "tracker", 0
local KIND = { monster = "slay", item = "loot", object = "object", event = "event", reputation = "talk" }

local function Yd(n) return ("%d yd"):format(math.floor(n + 0.5)) end

-- Quests in the log, with their objectives (type, text, finished)
function RL.TrackerQuests()
  local out = {}
  if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return out end
  local n = C_QuestLog.GetNumQuestLogEntries()
  local zone
  for i = 1, n do
    local info = C_QuestLog.GetInfo(i)
    if info and info.isHeader then zone = info.title end   -- the quest log lists quests under their zone header
    if info and not info.isHeader and not info.isHidden and info.questID then
      local id = info.questID
      local complete = false
      if C_QuestLog.IsComplete then complete = C_QuestLog.IsComplete(id) and true or false end
      local objectives = (C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)) or {}
      -- 0.47.7: IsComplete can say no for a quest that is ready: one with nothing to do but go and talk (no
      -- objectives), or one whose objectives are all done. Those count as ready to turn in too.
      if not complete and C_QuestLog.ReadyForTurnIn then complete = C_QuestLog.ReadyForTurnIn(id) and true or false end
      if not complete and type(objectives) == "table" then
        local all = true
        for _, o in ipairs(objectives) do if not o.finished then all = false; break end end
        -- no objectives in the log: only a talk quest if the quest data agrees (else the log is not loaded yet)
        if all and #objectives == 0 then all = RL.QuestHasNoObjectives and RL.QuestHasNoObjectives(id) or false end
        if all then complete = true end
      end
      local title = info.title
      if not title and C_QuestLog.GetTitleForQuestID then title = C_QuestLog.GetTitleForQuestID(id) end
      out[#out + 1] = { id = id, title = title or ("Quest " .. id), level = info.level or 0, complete = complete, objectives = objectives, zone = zone }
    end
  end
  return out
end

local function NearestPoint(map, pts)
  local px, py = RL.PlayerPos(map)
  if not (px and pts) then return nil end
  local w, h = RL.MapSize(map)
  local best, bd
  for _, p in ipairs(pts) do
    local d = (((p[1] / 100 - px) * w) ^ 2 + ((p[2] / 100 - py) * h) ^ 2) ^ 0.5
    if not bd or d < bd then best, bd = p, d end
  end
  return best, bd
end

local function Target(map, p) return p and { map = map, x = p[1], y = p[2] } or nil end

-- Top of both tabs: where you stand in your level, and what this zone and your log are worth in XP
local function SummaryLines(quests)
  local lines = {}
  if not (RL.XPEnabled and RL.XPEnabled() and RL.PlayerProgress) then return lines end
  local p = RL.PlayerProgress()
  if p.cap then
    lines[1] = { text = "|cffffd100Level " .. p.level .. "|r  maximum level" }
    return lines
  end
  lines[1] = { text = ("|cffffd100Level %d|r  %d%% to level %d  |cff9d9d9d(%s XP to go)|r"):format(
    p.level, math.floor(p.pct * 100 + 0.5), p.level + 1, RL.XPShort(p.remaining)) }
  -- rested bonus in blue, the colour of the rested mark on the game's experience bar
  local rested = GetXPExhaustion and tonumber(GetXPExhaustion()) or 0
  if rested > 0 then lines[1].text = lines[1].text .. ("  " .. RL.RESTED_COLOR .. "rested %s|r"):format(RL.XPShort(rested)) end
  local map = C_Map.GetBestMapForUnit("player")
  local z = map and RL.ZoneInfo and RL.ZoneInfo(map)
  local st = z and RL.ZoneStats and RL.ZoneStats(map)
  if st then
    local nlog = st.log or 0
    if st.n > 0 and st.simXp > 0 then
      local more = nlog > 0 and (" + %d in your log"):format(nlog) or ""
      lines[#lines + 1] = { text = ("|cff66ccff%s|r  %d quests to do%s, %s  |cff9d9d9d(%s)|r"):format(
        z.short, st.n, more, RL.XPText(math.floor(st.simXp)), RL.LevelsText(st.levels)) }
    elseif nlog > 0 then   -- 0.42: you took the last quests here; they are in your log, not "nothing left"
      lines[#lines + 1] = { text = ("|cff66ccff%s|r  %d in your log, nothing new to pick up"):format(z.short, nlog) }
    else
      lines[#lines + 1] = { text = ("|cff66ccff%s|r  |cff9d9d9dnothing left here that fits your level|r"):format(z.short) }
    end
  end
  local logXP, nLog = 0, 0
  for _, q in ipairs(quests or {}) do
    nLog = nLog + 1
    logXP = logXP + (RL.QuestXPRaw and RL.QuestXPRaw(q.id, q.level) or 0)
  end
  if nLog > 0 and logXP > 0 then
    lines[#lines + 1] = { text = ("|cff9d9d9dIn your log:|r %d quests, %s"):format(nLog, RL.XPText(logXP)) }
  end
  return lines
end

RL.TrackerSummaryLines = SummaryLines   -- for the tests

-- ===== Recent progress first =====
-- In each zone of the Tracker: the quests that just moved on (3/10 -> 4/10) come first, the latest on top; then the quests
-- ready to turn in; then the rest in quest log order. A quest that has just been finished stays on top, lit, for a few
-- seconds, then joins "ready to turn in". The line that moved is lit for a moment. Nothing moves while the mouse is over
-- the window, so a click never lands on a line that just jumped. Menu > Sort switches back to plain quest log order.
local HOLD, GLOW = 5, 2.5
local snap, progressAt, doneAt = {}, {}, {}
local lastRank = {}

local function Now() return (GetTime and GetTime()) or 0 end

local function Signature(q)
  local parts = { q.complete and "1" or "0" }
  for _, o in ipairs(q.objectives or {}) do
    parts[#parts + 1] = tostring(o.text or "") .. "|" .. tostring(o.numFulfilled or "") .. "|" .. (o.finished and "1" or "0")
  end
  return table.concat(parts, ";")
end

local laterQueued = false
local function NoteProgress(quests)
  local now, seen, moved = Now(), {}, false
  for _, q in ipairs(quests) do
    local sig = Signature(q)
    seen[q.id] = true
    local old = snap[q.id]
    if old ~= nil and old ~= sig then           -- a quest seen for the first time (login, just accepted) has not progressed
      progressAt[q.id] = now
      if q.complete and old:sub(1, 1) ~= "1" then doneAt[q.id] = now end
      moved = true
    end
    snap[q.id] = sig
  end
  for id in pairs(snap) do
    if not seen[id] then snap[id], progressAt[id], doneAt[id] = nil, nil, nil end
  end
  -- redraw when the light goes out and when a finished quest steps down
  if moved and not laterQueued and C_Timer and C_Timer.After then
    laterQueued = true
    C_Timer.After(GLOW + 0.1, function() RL.TrackerRefresh() end)
    C_Timer.After(HOLD + 0.1, function() laterQueued = false; RL.TrackerRefresh() end)
  end
end
RL.TrackerNoteProgress = NoteProgress

function RL.TrackerSortMode() return (RouteLiteDB and RouteLiteDB.trackerSort == "log") and "log" or "recent" end
function RL.TrackerSortToggle()
  if not RouteLiteDB then return end
  if RL.TrackerSortMode() == "log" then RouteLiteDB.trackerSort = nil else RouteLiteDB.trackerSort = "log" end
  RL.TrackerRefresh()
end

local function Hovered() return frame ~= nil and frame.IsMouseOver ~= nil and frame:IsMouseOver() and true or false end

-- Sorts one zone's quests in place. order = position in the quest log.
local function SortZone(list, order)
  if RL.TrackerSortMode() == "log" then return end
  local now = Now()
  if Hovered() then
    -- frozen: the order of the last redraw, newcomers at the end
    table.sort(list, function(a, b)
      local ra, rb = lastRank[a.id] or (1e6 + order[a.id]), lastRank[b.id] or (1e6 + order[b.id])
      return ra < rb
    end)
    return
  end
  local function group(q)
    if q.complete then
      if doneAt[q.id] and now - doneAt[q.id] < HOLD then return 1 end      -- just finished: still on top for a moment
      return 2
    end
    if progressAt[q.id] then return 1 end
    return 3
  end
  table.sort(list, function(a, b)
    local ga, gb = group(a), group(b)
    if ga ~= gb then return ga < gb end
    if ga == 1 then
      local ta, tb = progressAt[a.id] or 0, progressAt[b.id] or 0
      if ta ~= tb then return ta > tb end
    end
    return order[a.id] < order[b.id]
  end)
  for i, q in ipairs(list) do lastRank[q.id] = i end
end

local function Lit(q) return progressAt[q.id] ~= nil and Now() - progressAt[q.id] < GLOW end

-- A quest belongs to the zone you stand in when the quest log files it under that zone, or when something of it (an
-- objective spot, or its turn-in once complete) is on the map you are on.
local function QuestIsHere(q, here, map)
  if q.zone and q.zone == here then return true end
  if not map then return false end
  local spots = RL.QuestSpots and RL.QuestSpots(q.id, map)
  if type(spots) == "table" and next(spots) ~= nil then return true end
  if q.complete and RL.QuestTurnIn and RL.QuestTurnIn(q.id, map) then return true end
  return false
end

-- 0.35: inside a dungeon, the dungeon's quests you have NOT picked up yet, under your own: the ones you could take
-- now (click: waypoint to the giver, or its name when it is picked up inside), then how many more wait for a level or a chain
local function DungeonTodo(lines, d)
  local st = d and RL.DungeonStats and RL.DungeonStats(d)
  if not (st and st.list) then return end
  local now = {}
  for _, it in ipairs(st.list) do if it.st == "ok" then now[#now + 1] = it end end
  if #now == 0 and st.pre + st.level == 0 then return end
  lines[#lines + 1] = { text = ("|cffffd100Not picked up yet|r |cff9d9d9d(%d)|r"):format(#now) }
  for i, it in ipairs(now) do
    if i > 6 then lines[#lines + 1] = { text = ("|cff9d9d9d  ... %d more: Dungeons window|r"):format(#now - 6) }; break end
    local id = it.e.id
    local g = RL.QuestGiver and RL.QuestGiver(id)
    local inside = RL.QuestStartsInside and RL.QuestStartsInside(it.e, d)
    local x = RL.QuestExtra and RL.QuestExtra(id) or {}
    lines[#lines + 1] = {
      text = ("  %s %s%s"):format(RL.LevelTag(it.e), RL.QuestNameById(id), inside and " |cffff9933(in dungeon)|r" or ""),
      right = x.shareable == true and "|cff40c040ask to share|r" or "",
      onClick = function()
        if g and g.map and g.x and RL.GoToStep then RL.GoToStep({ name = RL.QuestNameById(id), giver = g })
        else RL.Print(("'%s': %s."):format(RL.QuestNameById(id), RL.ChainWhere and RL.ChainWhere(g) or "start unknown")) end
      end,
    }
  end
  local later = {}
  if st.pre > 0 then later[#later + 1] = ("%d behind a chain"):format(st.pre) end
  if st.level > 0 then later[#later + 1] = ("%d need a higher level"):format(st.level) end
  if #later > 0 then lines[#lines + 1] = { text = "|cff9d9d9d  " .. table.concat(later, ", ") .. "|r" } end
end

local anyTimed = false       -- a timed quest was listed: the timer keeps refreshing its countdown
local function TrackerLines(onlyHere)
  anyTimed = false
  local quests = RL.TrackerQuests()
  NoteProgress(quests)
  local logOrder = {}
  for i, q in ipairs(quests) do logOrder[q.id] = i end
  local allCount = #quests
  local hereName = (GetZoneText and GetZoneText()) or ""
  if onlyHere then
    local here = C_Map.GetBestMapForUnit("player")
    local kept = {}
    for _, q in ipairs(quests) do if QuestIsHere(q, hereName, here) then kept[#kept + 1] = q end end
    quests = kept
  end
  -- Dungeon mode: inside a dungeon, only the quests of that dungeon are shown (the others come back when you leave)
  -- 0.43.3: the quests filed under the dungeon's name count at once (no wait for the dungeon scan), and the Zone tab
  -- works from the whole log inside (its "this zone" test needs a position the game does not give in an instance)
  local dmode
  local dIn = RL.TrackerDungeon()
  if dIn then
    local all = RL.TrackerQuests()
    local kept = RL.DungeonLogQuests(dIn, all)
    dmode = { name = dIn.name, shown = #kept, total = #all, d = dIn }
    quests = kept
  end
  -- 0.57: the search box keeps the quests whose title, zone or objectives hold the text, and offers matching zones
  local sq = RL.TrackerSearchText()
  local searchLines
  if sq then
    local before = #quests
    local kept = {}
    for _, q in ipairs(quests) do if RL.TrackerQuestMatches(q, sq) then kept[#kept + 1] = q end end
    -- nothing found as typed: a near spelling ("blacr" finds Blackrock Depths)
    local near = false
    if #kept == 0 then
      for _, q in ipairs(quests) do if RL.TrackerQuestMatches(q, sq, true) then kept[#kept + 1] = q end end
      near = #kept > 0
    end
    quests = kept
    searchLines = RL.TrackerSearchLines(sq, #kept, before, near)
  end
  local lines = SummaryLines(quests)
  if searchLines then
    for i = #searchLines, 1, -1 do table.insert(lines, 1, searchLines[i]) end
    if #quests == 0 then return lines end
  end
  if dmode then
    table.insert(lines, 1, { text = ("|cff66ccffDungeon mode:|r %s - %d of your %d quests (Menu to turn off)"):format(dmode.name, dmode.shown, dmode.total) })
  end
  if #quests == 0 then
    -- two short lines rather than one long one, which the window would cut off
    if onlyHere and allCount > 0 and not dmode then
      lines[#lines + 1] = { text = "|cff9d9d9dNone of your quests are in this zone.|r" }
      lines[#lines + 1] = { text = ("|cff9d9d9dThe Tracker tab shows all %d.|r"):format(allCount) }
    elseif dmode then
      lines[#lines + 1] = { text = "|cff9d9d9dNone of your quests are for this dungeon.|r" }
    else
      lines[#lines + 1] = { text = "|cff9d9d9dNo quests in your log yet.|r" }
      lines[#lines + 1] = { text = "|cff9d9d9dAccept one and it appears here.|r" }
    end
    if dmode then DungeonTodo(lines, dmode.d) end
    return lines
  end
  local map = C_Map.GetBestMapForUnit("player")

  -- 0.29: three titled sections, each with its count and the XP it is worth.
  --   On your route     : quests the best route around here goes through (all the quests of this zone when it has no stop)
  --   Other zones       : quests elsewhere, grouped by zone, the order of your quest log
  --   Not on your route : grey quests, and quests of this zone the route leaves out
  -- Click a section or a zone to fold it.
  local here = (GetZoneText and GetZoneText()) or ""
  local plan = RL.RoutePlan and RL.RoutePlan()
  local used, anyLeg = {}, false
  for _, leg in ipairs((plan and plan.legs) or {}) do
    if leg.quest then used[leg.quest] = true; anyLeg = true end
  end
  local SECTIONS = {
    { key = "route", title = "On your route", quests = {} },
    { key = "other", title = "Other zones", quests = {} },
    { key = "off", title = "Not on your route", quests = {} },
  }
  local bySec = { route = SECTIONS[1], other = SECTIONS[2], off = SECTIONS[3] }
  if dmode then SECTIONS[1].title = "In " .. dmode.name end
  for _, q in ipairs(quests) do
    local key
    if dmode then key = "route"                      -- inside: every quest of the dungeon, unfolded with its objectives
    elseif used[q.id] then key = "route"
    elseif RL.QuestIsGrey and RL.QuestIsGrey(q.level) then key = "off"
    elseif not QuestIsHere(q, hereName, map) then key = "other"
    elseif anyLeg then key = "off"
    else key = "route" end
    local list = bySec[key].quests
    list[#list + 1] = q
  end
  local collapsed = (RouteLiteDB and type(RouteLiteDB.collapsed) == "table") and RouteLiteDB.collapsed or {}
  local function FoldLine(text, key, right)
    return {
      text = text, right = right,
      onClick = function()
        if not RouteLiteDB then return end
        if type(RouteLiteDB.collapsed) ~= "table" then RouteLiteDB.collapsed = {} end
        RouteLiteDB.collapsed[key] = (not RouteLiteDB.collapsed[key]) or nil
        RL.TrackerRefresh()
      end,
    }
  end

  local function QuestLines(q)
    local spots = map and RL.QuestSpots(q.id, map) or {}
    local turn = (map and q.complete) and RL.QuestTurnIn(q.id, map) or nil
    local xp = RL.QuestXPById(q.id, q.level)
    local headTarget
    if turn then
      headTarget = NearestPoint(map, turn.pts)
    else
      for _, o in ipairs(q.objectives) do
        local sp = (not o.finished) and spots[KIND[o.type] or ""]
        if sp and not headTarget then headTarget = NearestPoint(map, sp.pts) end
      end
    end
    local lit = Lit(q)
    lines[#lines + 1] = {
      text = ("|cff%s[%d]|r "):format(RL.DiffColor and RL.DiffColor(q.level) or "ffd100", q.level) ..
        (q.complete and "|cff40ff40" or "|cffffd100") .. q.title .. "|r" .. (RL.ChainTag and RL.ChainTag(q.id) or ""),
      right = xp and RL.XPText(xp) or "", glow = lit, questId = q.id, isTitle = true, complete = q.complete and true or nil,
      preview = q.id,                                            -- 0.57: click = what comes next; Shift-click = waypoint
      useItem = RL.QuestUseItem and RL.QuestUseItem(q.id) or nil,  -- 0.57: a button to use the quest's item
      watch = { qid = q.id, head = not q.complete or nil },      -- 0.47.4: the waypoint goes when this step is done
      -- nothing to point at on this map? point at the quest where it really is, so the click still works
      target = Target(map, headTarget) or (RL.QuestAnywhere and RL.QuestAnywhere(q.id)) or nil,
    }
    local left = RL.QuestTimeLeft and RL.QuestTimeLeft(q.id)        -- 0.39: a timed quest's countdown
    if left then lines[#lines + 1] = { text = "   " .. RL.QuestTimeText(left), glow = lit }; anyTimed = true end
    if q.complete then
      local p, d = NearestPoint(map, turn and turn.pts)
      lines[#lines + 1] = {
        text = "   " .. RL.IconText("complete") .. " |cff40ff40Turn in" .. ((turn and turn.npc) and (": " .. turn.npc) or "") .. "|r",
        right = d and Yd(d) or "", target = Target(map, p) or (RL.QuestAnywhere and RL.QuestAnywhere(q.id)) or nil, glow = lit,
        watch = { qid = q.id },
      }
    else
      for oi, o in ipairs(q.objectives) do
        local kind = KIND[o.type] or "talk"
        local sp = (not o.finished) and spots[kind] or nil
        local p, d = NearestPoint(map, sp and sp.pts)
        lines[#lines + 1] = {
          text = "   " .. RL.IconText(kind) .. " " .. (o.finished and "|cff40ff40" or "|cffffffff") .. (o.text or "") .. "|r",
          right = d and Yd(d) or "", target = Target(map, p) or (RL.QuestAnywhere and RL.QuestAnywhere(q.id)) or nil, glow = lit,
          prog = RL.ObjectiveCounts and { RL.ObjectiveCounts(o) } or nil,
          watch = { qid = q.id, obj = oi },
        }
        if lines[#lines].prog and not lines[#lines].prog[1] then lines[#lines].prog = nil end
      end
    end
  end

  for _, sec in ipairs(SECTIONS) do
    if #sec.quests > 0 then
      local xpSum = 0
      for _, q in ipairs(sec.quests) do xpSum = xpSum + (RL.QuestXPById(q.id, q.level) or 0) end
      local fkey = "#" .. sec.key
      local folded = collapsed[fkey]
      local color = (sec.key == "off") and "|cff9d9d9d" or "|cffffd100"
      lines[#lines + 1] = FoldLine(("%s%s %s|r |cff9d9d9d(%d)|r"):format(color, folded and "+" or "-", sec.title, #sec.quests),
        fkey, (xpSum > 0) and RL.XPText(xpSum) or "")
      lines[#lines].section = sec.key
      if not folded then
        if sec.key == "other" then
          -- grouped by zone, in quest log order
          local order, groups = {}, {}
          for _, q in ipairs(sec.quests) do
            local z = q.zone or "Other"
            if not groups[z] then groups[z] = {}; order[#order + 1] = z end
            groups[z][#groups[z] + 1] = q
          end
          for _, zoneName in ipairs(order) do
            SortZone(groups[zoneName], logOrder)
            local zf = collapsed[zoneName]
            lines[#lines + 1] = FoldLine(("|cffffa040  %s %s|r |cff9d9d9d(%d)|r"):format(zf and "+" or "-", zoneName, #groups[zoneName]), zoneName)
            if not zf then for _, q in ipairs(groups[zoneName]) do QuestLines(q) end end
          end
        else
          SortZone(sec.quests, logOrder)
          for _, q in ipairs(sec.quests) do QuestLines(q) end
        end
      end
    end
  end
  if dmode then DungeonTodo(lines, dmode.d) end
  return lines
end

-- A row is one line that never wraps, so a long line (a travel step, a note) is cut into rows at word breaks. The colour
-- that is open at the break is closed at the end of the row and opened again at the start of the next one, which is
-- indented so it reads as the same item. A row of the small font holds about 52 characters at the block width, 40 beside
-- the figures on the right.
local WRAP_CHARS, WRAP_RIGHT = 52, 40
local function WrapLine(line, maxChars)
  maxChars = maxChars or WRAP_CHARS
  local text = line.text or ""
  -- what shows on screen: colour codes take no room, an icon (|T...|t) about two letters
  local function Visible(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  ")) end
  local bare = Visible(text)
  if #bare <= maxChars then return { line } end
  local out, cur, curLen, color = {}, "", 0, nil
  local indent = "     "
  local function flush()
    out[#out + 1] = { text = cur .. (color and "|r" or ""), onClick = line.onClick, target = line.target, glow = line.glow, questId = line.questId, watch = line.watch, preview = line.preview }
    if #out == 1 then out[1].isTitle, out[1].complete, out[1].prog = line.isTitle, line.complete, line.prog end
    cur = indent .. (color or ""); curLen = #indent
  end
  -- split into words, keeping the spaces that lead them and the colour codes inside them
  for space, word in text:gmatch("(%s*)(%S+)") do
    local visible = Visible(word)
    if curLen > #indent and curLen + #space + #visible > maxChars then
      flush(); space = ""
    end
    cur = cur .. space .. word; curLen = curLen + #space + #visible
    -- the colour still open after this word
    for code in word:gmatch("|c%x%x%x%x%x%x%x%x") do color = code end
    local lastOpen = 0
    for i in word:gmatch("()|c%x%x%x%x%x%x%x%x") do lastOpen = i end
    local lastClose = 0
    for i in word:gmatch("()|r") do lastClose = i end
    if lastClose > lastOpen then color = nil end
  end
  if curLen > 0 then out[#out + 1] = { text = cur, onClick = line.onClick, target = line.target, glow = line.glow, questId = line.questId, watch = line.watch, preview = line.preview } end
  out[1].right = line.right
  out[1].useItem = line.useItem
  return out
end
RL.TrackerWrapLine = WrapLine

-- ===== Quests your route does not use =====
-- A quest of your log is offered for clean-up when the route around here has no stop for it and it is either grey (worth
-- little now) or in a zone you are neither in nor travelling to. Nothing is abandoned without a click on "Abandon".
local function UnusedQuests(plan)
  local used = {}
  for _, leg in ipairs((plan and plan.legs) or {}) do if leg.quest then used[leg.quest] = true end end
  local hereName = (GetZoneText and GetZoneText()) or ""
  local map = C_Map.GetBestMapForUnit("player")
  local d = RouteLiteDB and RouteLiteDB.dest
  local out = {}
  for _, q in ipairs(RL.TrackerQuests()) do
    if not used[q.id] then
      local grey = RL.QuestIsGrey ~= nil and RL.QuestIsGrey(q.level)
      local away = not QuestIsHere(q, hereName, map) and not (d and q.zone == d.name)
        and not (RL.LogTourHas and RL.LogTourHas(q.id))      -- 0.47.9: on the "From my log" tour, it is on your route
      if grey or away then out[#out + 1] = { q = q, grey = grey } end
    end
  end
  table.sort(out, function(a, b)
    if a.grey ~= b.grey then return a.grey end
    if a.q.level ~= b.q.level then return a.q.level < b.q.level end
    return tostring(a.q.title) < tostring(b.q.title)
  end)
  return out
end
RL.TrackerUnusedQuests = UnusedQuests

-- Abandons a quest of your log by its ID, with whichever API this client has. Returns true when the game was asked.
function RL.AbandonQuestById(id)
  local ok, done = pcall(function()
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
      C_QuestLog.SetSelectedQuest(id); C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest()
      return true
    end
    local idx = (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id))
             or (GetQuestLogIndexByID and GetQuestLogIndexByID(id))
    if idx and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
      SelectQuestLogEntry(idx); SetAbandonQuest(); AbandonQuest()
      return true
    end
    return false
  end)
  return ok and done == true
end

-- The question before abandoning: a small window of its own, with Abandon and Keep
local confirm
function RL.ConfirmAbandon(q)
  if not q then return end
  if not confirm then
    confirm = CreateFrame("Frame", "RouteLiteConfirm", UIParent, "BackdropTemplate")
    confirm:SetSize(300, 100); confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    confirm:SetFrameStrata("DIALOG")
    if RL.Style then RL.Style(confirm, 0.95) end
    confirm.text = confirm:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    confirm.text:SetPoint("TOPLEFT", 12, -12); confirm.text:SetWidth(276); confirm.text:SetJustifyH("LEFT"); confirm.text:SetWordWrap(true)
    confirm.yes = CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
    confirm.yes:SetSize(90, 22); confirm.yes:SetText("Abandon"); confirm.yes:SetPoint("BOTTOMLEFT", 40, 10)
    confirm.no = CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
    confirm.no:SetSize(90, 22); confirm.no:SetText("Keep"); confirm.no:SetPoint("BOTTOMRIGHT", -40, 10)
    confirm.no:SetScript("OnClick", function() confirm.quest = nil; confirm:Hide() end)
    confirm.yes:SetScript("OnClick", function()
      local cq = confirm.quest
      confirm.quest = nil; confirm:Hide()
      if not cq then return end
      if RL.AbandonQuestById(cq.id) then RL.Print(("Abandoned: %s."):format(cq.title))
      else RL.Print("This client did not let RouteLite abandon the quest: use the quest log's Abandon button.") end
      C_Timer.After(0.5, function() RL.TrackerRefresh() end)
    end)
  end
  confirm.quest = q
  confirm.text:SetText(("Abandon |cffffd100%s|r?\n|cff9d9d9dIt leaves your quest log. You can take it again from its giver.|r"):format(q.title))
  confirm:SetHeight(math.max(100, 12 + confirm.text:GetStringHeight() + 44))
  confirm:Show()
  if confirm.Raise then confirm:Raise() end
end
function RL.ConfirmFrame() return confirm end

local function CleanupLines(plan)
  local list = UnusedQuests(plan)
  if #list == 0 then return {} end
  local open = RouteLiteDB and RouteLiteDB.cleanupOpen
  local lines = { {
    text = ("|cffffa040%s Not on your route|r |cff9d9d9d(%d, click to %s)|r"):format(open and "-" or "+", #list, open and "fold" or "see"),
    onClick = function()
      if RouteLiteDB then RouteLiteDB.cleanupOpen = (not RouteLiteDB.cleanupOpen) or nil end
      RL.TrackerRefresh()
    end,
  } }
  if not open then return lines end
  for _, e in ipairs(list) do
    local q = e.q
    lines[#lines + 1] = {
      text = ("   |cff%s[%d]|r |cffd0d0d0%s|r"):format(RL.DiffColor and RL.DiffColor(q.level) or "ffd100", q.level, q.title),
      right = e.grey and "|cff9d9d9dgrey|r" or "|cff9d9d9dother zone|r",
      onClick = function() RL.ConfirmAbandon(q) end,
    }
  end
  lines[#lines + 1] = { text = "|cff9d9d9d   Click one to abandon it (you are asked first).|r" }
  return lines
end

local function RouteLines()
  -- a trip to another zone comes first: its travel steps, then what to do around here on the way
  local trip = (RL.JourneyActive and RL.JourneyActive() and RL.JourneyLines) and RL.JourneyLines() or {}
  local plan = RL.RoutePlan and RL.RoutePlan()
  local function withCleanup(lines)
    for _, l in ipairs(CleanupLines(plan)) do lines[#lines + 1] = l end
    -- 0.47.9: the "From my log" tour (or the line that turns it on) closes the Route tab
    if RL.LogRouteLines then for _, l in ipairs(RL.LogRouteLines()) do lines[#lines + 1] = l end end
    return lines
  end
  if not plan or #plan.legs == 0 then
    if #trip > 0 then return withCleanup(trip) end
    local empty = SummaryLines(RL.TrackerQuests())
    empty[#empty + 1] = { text = "|cff9d9d9dNo route yet: nothing to pick up or do around here.|r" }
    return withCleanup(empty)
  end
  local head = ("|cffffd100Best route|r  %d stops, %s, ~%s"):format(#plan.legs, Yd(plan.total), RL.RouteEta(plan.eta))
  if plan.xp > 0 then head = head .. "  " .. RL.XPText(plan.xp) end
  local lines
  if #trip > 0 then
    lines = trip
    head = ("|cffffd100Around here|r  %d stops, %s"):format(#plan.legs, Yd(plan.total))
  else
    lines = SummaryLines(RL.TrackerQuests())
  end
  lines[#lines + 1] = { text = head }
  for i, leg in ipairs(plan.legs) do
    local sub = (leg.l2 and leg.l2 ~= "") and (" |cff9d9d9d" .. leg.l2 .. "|r") or ""
    lines[#lines + 1] = {
      text = ("%d. %s %s%s"):format(i, RL.IconText(leg.kind), leg.l1, sub),
      right = Yd(leg.dist), target = { map = leg.map, x = leg.x, y = leg.y },
    }
  end
  return withCleanup(lines)
end

-- title 28, rows of 15, the hint and Reroute at the bottom; at 14 rows it is the size it always had
local function TrackerHeight(n)
  return 50 + math.max(2, math.min(n, MAX_ROWS)) * 15
end
RL.TrackerHeight = TrackerHeight

-- 0.43.3: the dungeon you stand in when dungeon mode is on, else nil. Inside one, the Route and Zone tabs show the
-- dungeon's quests (there is no route to plan: the game gives no position in an instance).
function RL.TrackerDungeon()
  if not (RL.CurrentDungeon and RL.DungeonModeEnabled and RL.DungeonModeEnabled()) then return nil end
  return RL.CurrentDungeon()
end

-- ===== 0.57: search =====
local search = nil          -- the text in the box, lower case, nil when empty
function RL.TrackerSearchText() return search end
-- 0.57: the text as typed anywhere in s, or (near) its letters in order inside one word that starts with the same letter,
-- so a missed letter still finds it: "blacr" -> "Blackrock Depths", "wstfal" -> "Westfall"
function RL.SearchMatch(s, text, near)
  if type(s) ~= "string" or type(text) ~= "string" or text == "" then return false end
  s = s:lower()
  if s:find(text, 1, true) then return true end
  if not near or #text < 3 then return false end
  local first = text:sub(1, 1)
  for word in s:gmatch("[%w']+") do
    if word:sub(1, 1) == first and #word >= #text then
      local i = 1
      for c = 1, #word do
        if word:sub(c, c) == text:sub(i, i) then i = i + 1; if i > #text then return true end end
      end
    end
  end
  return false
end
function RL.TrackerQuestMatches(q, text, near)
  local function has(s) return RL.SearchMatch(s, text, near) end
  if has(q.title) or has(q.zone) then return true end
  for _, o in ipairs(q.objectives or {}) do if has(o.text) then return true end end
  return false
end
function RL.TrackerSearchLines(text, shown, total, near)
  local lines = {
    { text = ("|cffffd100Search:|r \"%s\"  |cff9d9d9d%d of %d%s|r"):format(text, shown, total, near and " (close spelling)" or " quests"),
      right = "|cff9d9d9dclear|r", onClick = function() RL.TrackerSearchToggle(false) end },
  }
  -- zones and dungeons by that name (a close spelling too): click for their quests
  local places = RL.ZoneSearch and RL.ZoneSearch(text) or {}
  if #places == 0 and RL.ZoneSearch then places = RL.ZoneSearch(text, true) end
  for i, z in ipairs(places) do
    if i > 4 then break end
    lines[#lines + 1] = {
      text = ("   |cff66ccff%s|r |cff9d9d9d%s%d-%d|r"):format(z.name, z.dungeon and "dungeon " or "", z.min, z.max),
      right = "|cff9d9d9dits quests|r",
      onClick = function()
        if z.dungeon then if RL.DungeonDetach then RL.DungeonDetach(z.dungeon) end
        elseif RL.ZonePreview then RL.ZonePreview(z) end
      end,
    }
  end
  if shown == 0 then lines[#lines + 1] = { text = "|cff9d9d9dNo quest of your log matches.|r" } end
  return lines
end
function RL.TrackerSearchSet(text)
  text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", ""):lower() or ""
  local new = (text ~= "") and text or nil
  if new == search then return end
  search, offset = new, 0
  -- the Route tab lists stops, not quests: a search shows the Tracker
  if search and tab == "route" then tab = "tracker" end
  RL.TrackerRefresh()
end
function RL.TrackerSearchToggle(open)
  if not frame then return end
  local box = frame.search
  if open == nil then open = not (box and box:IsShown()) end
  if open then
    box:Show(); frame.title:Hide(); box:SetFocus()
  else
    if box then box:SetText(""); box:ClearFocus(); box:Hide() end
    frame.title:Show()
    RL.TrackerSearchSet("")
  end
end

-- ===== 0.57: quest items you can use, as buttons on the tracker =====
-- The game's own "use item" button (SecureActionButtonTemplate, type "item"), so a click uses the item, in combat too.
-- The game locks these buttons during a fight: they cannot be made, moved, shown or hidden then. So they are placed
-- out of combat only; in a fight they stay where they are (and keep working, cooldown and count kept up to date), and
-- catch up with the list when the fight ends. They hang on UIParent, not on the tracker, so the tracker itself stays
-- free to grow, shrink and hide in combat.
local ITEM_MAX = 8
local itemBtns, itemsPending = {}, false
local function InCombatNow() return InCombatLockdown ~= nil and InCombatLockdown() == true end
local function ItemCount(id)
  local f = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
  return f and tonumber(f(id)) or 0
end
local function ItemIcon(id)
  local f = (C_Item and C_Item.GetItemIconByID) or rawget(_G, "GetItemIcon")
  return f and f(id) or nil
end

-- { id, tex } of the item a quest gives you to use: the quest log's own (what the game's tracker shows), else the item the
-- quest hands you when it has a use and is in your bags
function RL.QuestUseItem(questId)
  local idx = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questId)
  local special = rawget(_G, "GetQuestLogSpecialItemInfo")
  if idx and special then
    local ok, link, tex = pcall(special, idx)
    local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    if id then return { id = id, tex = tex or ItemIcon(id) } end
  end
  local x = RL.QuestExtra and RL.QuestExtra(questId) or {}
  local g = x.given
  local spell = (C_Item and C_Item.GetItemSpell) or rawget(_G, "GetItemSpell")
  if g and ItemCount(g) > 0 and spell and spell(g) then return { id = g, tex = ItemIcon(g) } end
  return nil
end

local function ItemButton(i)
  if itemBtns[i] or InCombatNow() then return itemBtns[i] end
  local b = CreateFrame("Button", "RouteLiteQuestItem" .. i, UIParent, "SecureActionButtonTemplate")
  b:SetSize(15, 15)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "item")
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b)
  b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(b); b.hl:SetColorTexture(1, 1, 1, 0.25)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(b)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); b.count:SetPoint("BOTTOMRIGHT", 3, -2)
  b:SetScript("OnEnter", function(self)
    if not (GameTooltip and self.itemID) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetHyperlink("item:" .. self.itemID) end
    GameTooltip:AddLine("Click: use it.", 0.62, 0.62, 0.62)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  itemBtns[i] = b
  return b
end

local function ItemState(b)
  if not b.itemID then return end
  local n = ItemCount(b.itemID)
  b.count:SetText(n > 1 and tostring(n) or "")
  local cdf = (C_Item and C_Item.GetItemCooldown) or rawget(_G, "GetItemCooldown")
  if cdf and b.cd.SetCooldown then
    local start, dur = cdf(b.itemID)
    b.cd:SetCooldown(tonumber(start) or 0, tonumber(dur) or 0)
  end
  if b.icon.SetDesaturated then b.icon:SetDesaturated(n == 0) end
end

function RL.TrackerItemsPlace()
  local want = {}
  if frame and frame:IsShown() and rows then
    for _, row in ipairs(rows) do
      if row:IsShown() and row.useItem and #want < ITEM_MAX then want[#want + 1] = row end
    end
  end
  if InCombatNow() then
    itemsPending = true
    for _, b in pairs(itemBtns) do if b:IsShown() then ItemState(b) end end
    return
  end
  itemsPending = false
  for i = 1, ITEM_MAX do
    local row = want[i]
    local b = row and ItemButton(i) or itemBtns[i]
    if b then
      if row then
        b:ClearAllPoints(); b:SetPoint("LEFT", row, "LEFT", 0, 0)
        b:SetFrameStrata((frame.GetFrameStrata and frame:GetFrameStrata()) or "MEDIUM")
        b:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
        if b.itemID ~= row.useItem.id then
          b.itemID = row.useItem.id
          b:SetAttribute("item", "item:" .. row.useItem.id)
        end
        b.icon:SetTexture(row.useItem.tex or "Interface\\Icons\\INV_Misc_QuestionMark")
        ItemState(b)
        b:Show()
      elseif b:IsShown() then
        b:Hide()
      end
    end
  end
end
function RL.TrackerItemButtons() return itemBtns end

local itemEv = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED" }) do pcall(itemEv.RegisterEvent, itemEv, e) end
itemEv:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then
    if itemsPending then RL.TrackerRefresh(); RL.TrackerItemsPlace() end
  else
    for _, b in pairs(itemBtns) do if b:IsShown() then ItemState(b) end end
  end
end)

function RL.TrackerRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (frame and frame:IsShown()) then return end
  local raw
  anyTimed = false
  if RL.TrackerDungeon() then raw = TrackerLines(false)
  elseif tab == "route" then raw = RouteLines() else raw = TrackerLines(tab == "zone") end
  RL.anyTimedQuest = anyTimed
  -- a line too long for its row goes on to the next row instead of being cut (shorter when figures sit on the right)
  local lines = {}
  for _, l in ipairs(raw) do
    for _, piece in ipairs(WrapLine(l, (l.right and l.right ~= "") and WRAP_RIGHT or WRAP_CHARS)) do lines[#lines + 1] = piece end
  end
  local maxOffset = math.max(0, #lines - MAX_ROWS)
  if offset > maxOffset then offset = maxOffset end
  -- the window is as tall as its lines, from 2 rows up to its full 14: it grows as your log fills, then scrolls.
  -- The windows under it in the block follow (RL.BlockDock).
  local h = TrackerHeight(#lines)
  if frame:GetHeight() ~= h then
    frame:SetHeight(h)
    if RL.BlockDock then RL.BlockDock() end
  end
  -- more lines than rows: a scroll bar on the right edge and "1-14 of 20" in the bottom line say there is more
  local over = #lines > MAX_ROWS
  if frame.scrollBar then frame.scrollBar.Update(offset, #lines) end
  if frame.hint then
    if over then
      frame.hint:SetText(("|cffffd100Scroll for more: %d-%d of %d|r"):format(offset + 1, math.min(offset + MAX_ROWS, #lines), #lines))
    else
      frame.hint:SetText(RL.TrackerSearchText() and "|cff9d9d9dEsc: show every quest again.|r" or "|cff9d9d9dClick: waypoint. Quest: what's next.|r")
    end
  end
  frame.title:SetText((tab == "route" and "Route") or (tab == "zone" and "Zone Quests") or (RL.SkinName and RL.SkinName("tracker", "Quest Tracker")) or "Quest Tracker")
  if tabTracker then tabTracker:SetEnabled(tab ~= "tracker") end
  if tabZone then tabZone:SetEnabled(tab ~= "zone") end
  if tabRoute then tabRoute:SetEnabled(tab ~= "route") end
  for i, row in ipairs(rows) do
    local l = lines[offset + i]
    if l then
      -- a line with no figures on the right gets the whole row, so nothing is cut short
      local indent = l.useItem and 17 or 0      -- 0.57: room for the quest item button at the start of the title
      row.text:SetWidth(((l.right and l.right ~= "") and 246 or (RL.BLOCK_W - 26)) - indent)
      row.text:SetText(l.text or ""); row.right:SetText(l.right or ""); row.target = l.target; row.onClick = l.onClick; row:Show()
      row.questId = l.questId; row.watch = l.watch; row.preview = l.preview; row.useItem = l.useItem
      if not RL.SkinTrackerRow then row.text:ClearAllPoints(); row.text:SetPoint("LEFT", indent, 0) end   -- else the skin places it
      if RL.SkinTrackerRow then RL.SkinTrackerRow(row, l) end
      if row.glow then if l.glow then row.glow:Show() else row.glow:Hide() end end
    else
      row:Hide(); row.target = nil; row.onClick = nil; row.questId = nil; row.watch = nil; row.preview = nil; row.useItem = nil
      if RL.SkinTrackerRow then RL.SkinTrackerRow(row, nil) end
      if row.glow then row.glow:Hide() end
    end
  end
  RL.TrackerItemsPlace()
end

local function SetTab(t)
  if not TABS[t] then t = "tracker" end
  tab, offset = t, 0
  if RouteLiteDB then RouteLiteDB.trackerTab = t end
  RL.TrackerRefresh()
end

local function EnsureUI()
  if frame then return end
  if RouteLiteDB and TABS[RouteLiteDB.trackerTab] then tab = RouteLiteDB.trackerTab end
  frame = CreateFrame("Frame", "RouteLiteTracker", UIParent, "BackdropTemplate")
  frame:SetSize(RL.BLOCK_W, 50 + MAX_ROWS * 15)
  frame:SetWidth(RL.BLOCK_W)
  frame:SetPoint("TOPLEFT", RL.frame or UIParent, RL.frame and "BOTTOMLEFT" or "LEFT", 0, -2)
  if RL.Style then RL.Style(frame, 0.75) end
  frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  -- 0.57: the quest item buttons go with the window (once out of combat)
  frame:HookScript("OnHide", function() RL.TrackerItemsPlace() end)
  frame:HookScript("OnShow", function() RL.TrackerItemsPlace() end)
  -- the two windows are one block: dragging this one moves the guide, and this one follows
  frame:SetScript("OnDragStart", function(self)
    local g = RL.frame
    if g then g:StartMoving() else self:StartMoving() end
  end)
  frame:SetScript("OnDragStop", function(self)
    local g = RL.frame
    if g then
      g:StopMovingOrSizing()
      local p, _, rp, x, y = g:GetPoint()
      if RouteLiteDB and type(p) == "string" then RouteLiteDB.guidePos = { p, rp, x, y } end
    else
      self:StopMovingOrSizing()
    end
  end)
  RL.AddCloseX(frame, function() if RL.TrackerToggle then RL.TrackerToggle() else frame:Hide() end end,
    "Close the quest window", "Hides your quest list. The Menu brings it back, or type /rlite tracker.")
  if RL.AddHelpQ then RL.AddHelpQ(frame, "tracker", -200) end      -- 0.53: left of the tabs

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 10, -8)
  frame.title:SetWidth(136); frame.title:SetJustifyH("LEFT"); frame.title:SetWordWrap(false)

  -- three tabs, right to left: Route, Zone, Tracker (they read Tracker | Zone | Route)
  tabRoute = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabRoute:SetSize(56, 18); tabRoute:SetText("Route"); tabRoute:SetPoint("TOPRIGHT", -26, -5)
  tabRoute:SetScript("OnClick", function() SetTab("route") end)
  tabZone = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabZone:SetSize(50, 18); tabZone:SetText("Zone"); tabZone:SetPoint("TOPRIGHT", -84, -5)
  tabZone:SetScript("OnClick", function() SetTab("zone") end)
  tabTracker = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabTracker:SetSize(60, 18); tabTracker:SetText("Tracker"); tabTracker:SetPoint("TOPRIGHT", -136, -5)
  tabTracker:SetScript("OnClick", function() SetTab("tracker") end)

  local reroute = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reroute:SetSize(70, 18); reroute:SetText("Reroute"); reroute:SetPoint("BOTTOMRIGHT", -8, 6)
  reroute:SetScript("OnClick", function() if RL.RouteRebuild then RL.RouteRebuild() end; RL.TrackerRefresh() end)
  -- 0.57: a small arrow beside Reroute brings the direction arrow back after it was closed
  local arrowBtn = CreateFrame("Button", nil, frame)
  arrowBtn:SetSize(20, 18); arrowBtn:SetPoint("RIGHT", reroute, "LEFT", -4, 0)
  arrowBtn.icon = arrowBtn:CreateTexture(nil, "ARTWORK")
  arrowBtn.icon:SetSize(14, 14); arrowBtn.icon:SetPoint("CENTER")
  arrowBtn.icon:SetTexture("Interface\\Minimap\\MiniMap-QuestArrow")
  arrowBtn.hl = arrowBtn:CreateTexture(nil, "HIGHLIGHT"); arrowBtn.hl:SetAllPoints(arrowBtn); arrowBtn.hl:SetColorTexture(1, 0.82, 0.2, 0.2)
  arrowBtn:SetScript("OnClick", function() if RL.ArrowBringBack then RL.ArrowBringBack() end end)
  frame.arrowBtn = arrowBtn
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 10, 9); hint:SetText("|cff9d9d9dClick: waypoint. Quest: what's next.|r")
  hint:SetWidth(RL.BLOCK_W - 112); hint:SetJustifyH("LEFT"); hint:SetWordWrap(false)
  frame.hint = hint
  -- the scroll bar: a thin track along the rows and a gold thumb showing which part of the list is on screen
  if RL.AddTooltip then
    RL.AddTooltip(tabTracker, "Quest Tracker", "The quests in your log with live objective progress. A line shows the distance to the nearest spot to do it.")
    RL.AddTooltip(tabZone, "Zone", "Only the quests of the zone you stand in: the ones the quest log files under it, and any with something to do on this map.")
    RL.AddTooltip(tabRoute, "Route", "A trip to another zone shows its travel steps here. Then the best order for everything to do around here (pick up, objectives, turn in), like turn-by-turn directions.")
    RL.AddTooltip(arrowBtn, "Show the arrow", "Brings the direction arrow back if you closed it. Clicking a quest line also brings it back, pointing at what you clicked.")
    RL.AddTooltip(reroute, "Reroute", "Recalculates the best route from where you stand now. It also updates by itself as you move and when quests change.")
  end

  -- 0.57: search. The magnifier opens a box over the title; typing keeps only the matching quests (and offers zones)
  local find = CreateFrame("Button", nil, frame)
  find:SetSize(16, 16); find:SetPoint("TOPRIGHT", -218, -5)
  find.icon = find:CreateTexture(nil, "ARTWORK")
  find.icon:SetAllPoints(find); find.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
  find.hl = find:CreateTexture(nil, "HIGHLIGHT"); find.hl:SetAllPoints(find); find.hl:SetColorTexture(1, 0.82, 0.2, 0.2)
  find:SetScript("OnClick", function() RL.TrackerSearchToggle() end)
  frame.find = find
  local box = CreateFrame("EditBox", "RouteLiteTrackerSearch", frame, "InputBoxTemplate")
  box:SetSize(118, 18); box:SetPoint("TOPLEFT", 14, -5)
  box:SetAutoFocus(false); box:SetMaxLetters(40)
  box:SetScript("OnTextChanged", function(self) RL.TrackerSearchSet(self:GetText()) end)
  box:SetScript("OnEscapePressed", function() RL.TrackerSearchToggle(false) end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:Hide()
  frame.search = box
  if RL.AddTooltip then
    RL.AddTooltip(find, "Search", "Type part of a quest, a zone or a mob: only the matching quests stay, and matching zones show at the top (click one for its quests). Click again or Esc to show everything.")
  end

  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta); RL.TrackerRefresh() end)
  -- 0.47.3: the shared scroll bar, so its thumb drags like every other list's
  local bar = RL.ScrollBarAdd(frame, 28, MAX_ROWS, 15)
  frame.track, frame.thumb = bar.track, bar.thumb

  rows = {}
  for i = 1, MAX_ROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(RL.BLOCK_W - 18, 15)
    b:SetPoint("TOPLEFT", 8, -28 - (i - 1) * 15)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(246); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT"); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(80)
    -- the light behind a line that just moved on
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetPoint("TOPLEFT", -2, 0); b.glow:SetPoint("BOTTOMRIGHT", 2, 0)
    b.glow:SetColorTexture(1, 0.82, 0.2, 0.22)
    b.glow:Hide()
    b:SetScript("OnClick", function(self)
      local shift = IsShiftKeyDown and IsShiftKeyDown() and true or false
      if self.onClick then self.onClick()
      elseif self.preview and not shift and RL.QuestPreview then RL.QuestPreview(self.preview)
      elseif self.target and RL.SetManualWaypoint then
        local txt = self.text and self.text.GetText and self.text:GetText()
        if type(txt) == "string" then txt = (txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) else txt = nil end
        -- the arrow names what you clicked, so it is obvious it left the guide's route for your pick
        RL.SetManualWaypoint(self.target.map, self.target.x, self.target.y, txt or "Your waypoint", "you picked this", self.watch)
      elseif self.target and RL.SetWaypoint then RL.SetWaypoint(self.target) end
    end)
    rows[i] = b
  end
  -- 0.39.1: the 2-second timer rebuilds the list only when your log changed, you walked a few yards, a timed quest
  -- runs, or 10 seconds went by (so glows fade); a click or an event still refreshes it at once
  local gate = {}
  C_Timer.NewTicker(2, function()
    if frame and frame:IsShown() and (RL.anyTimedQuest or RL.ChangeGate(gate, 0.15, 10)) then RL.TrackerRefresh() end
    RL.BlizzTrackerApply()
  end)
end

-- ===== Blizzard's own quest tracker =====
-- Menu > "WoW tracker: hidden / shown" (or /rlite blizz on|off) decides whether the game's own tracker is shown.
-- 0.39: hidden for real, the way Questie and Polestar do it on Forever: out of combat the frame is hidden, and hidden
-- again each time the game shows it (an OnShow hook). In combat nothing is hidden (the tracker holds the quest item
-- buttons): it is only made invisible (alpha 0, allowed in combat) and really hidden once the fight ends. Before 0.39 it
-- was only made invisible, and its quest item buttons still caught clicks. Turning the option off hands the frame back
-- to the game's own Update, which shows it only when it has something to show.
local BLIZZ = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame" }   -- modern client, Classic, older Classic
local weFaded, weHid, hooked = {}, {}, {}
local pendingCombat = false
local function InCombat() return InCombatLockdown ~= nil and InCombatLockdown() == true end
RL.BlizzInCombat = InCombat

local function BlizzFrames()
  local out = {}
  for _, name in ipairs(BLIZZ) do
    local f = rawget(_G, name)
    if type(f) == "table" and f.SetAlpha and f.GetAlpha then out[#out + 1] = { name = name, frame = f } end
  end
  return out
end

-- on unless you turned it off (/rlite blizz off, or the Menu)
local function BlizzHideWanted()
  if not RouteLiteDB then return false end
  return RouteLiteDB.hideBlizz ~= false
end

-- 0.37.6: only the Menu's "WoW tracker" option decides, whatever RouteLite's own windows do (tabs layout included)
local function WantBlizzHidden()
  return BlizzHideWanted()
end

local function Busy(f) return InCombat() or (f.IsProtected and f:IsProtected() and InCombat()) end

local function HideOne(f)
  if not hooked[f] and f.HookScript then
    hooked[f] = true
    f:HookScript("OnShow", function(self)
      if WantBlizzHidden() then
        if InCombat() then pcall(self.SetAlpha, self, 0); weFaded[self] = true; pendingCombat = true
        else pcall(self.Hide, self); weHid[self] = true end
      end
    end)
  end
  if Busy(f) then
    weFaded[f] = true; pendingCombat = true
    if (f:GetAlpha() or 1) > 0 then f:SetAlpha(0) end
    return
  end
  if f.IsShown and f:IsShown() then f:Hide() end
  weHid[f] = true
  if weFaded[f] then weFaded[f] = nil; f:SetAlpha(1) end        -- hidden now: give it its alpha back for later
end

local function ShowOne(f)
  if weFaded[f] then weFaded[f] = nil; f:SetAlpha(1) end
  if weHid[f] then
    if Busy(f) then pendingCombat = true; return end
    weHid[f] = nil
    if f.Update then pcall(f.Update, f) elseif f.Show then f:Show() end
  end
end

function RL.BlizzTrackerApply()
  local hide = WantBlizzHidden()
  for _, item in ipairs(BlizzFrames()) do
    local f = item.frame
    pcall(function() if hide then HideOne(f) else ShowOne(f) end end)
  end
end

local blizzEv = CreateFrame("Frame")
blizzEv:RegisterEvent("PLAYER_REGEN_ENABLED")
blizzEv:SetScript("OnEvent", function()
  if pendingCombat then pendingCombat = false; RL.BlizzTrackerApply() end
end)
RL.BlizzWaiting = function() return false end

function RL.BlizzTrackerIsOn() return RouteLiteDB ~= nil and RouteLiteDB.hideBlizz ~= false end

function RL.BlizzTrackerToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.hideBlizz = (not RL.BlizzTrackerIsOn()) and true or false
  RL.BlizzTrackerApply()
end

-- /rlite blizz [on|off] : also reports which Blizzard tracker frames were found
function RL.BlizzTrackerCommand(arg)
  arg = (arg or ""):lower()
  if arg == "on" or arg == "off" then
    if RouteLiteDB then RouteLiteDB.hideBlizz = (arg == "on") end
    RL.BlizzTrackerApply()
  elseif arg == "" then
    RL.BlizzTrackerToggle()
  end
  RL.Print(RL.BlizzTrackerIsOn() and "The game's quest tracker is now hidden." or "The game's quest tracker is now shown.")
end

-- Sticks the quest window right under the guide, so the two make one block that moves together.
-- Called again whenever the guide changes height (a longer step, the guide folded away).
function RL.TrackerDock(f)
  if RL.BlockDock then RL.BlockDock() end
end

function RL.TrackerFrame() return frame end

function RL.TrackerToggle()
  EnsureUI()
  -- tabs mode: the tracker is a tab, so toggling it means going to it, or back to the guide
  if RL.TabsMode and RL.TabsMode() and RL.BlockTabSet then
    RL.BlockTabSet((RL.BlockTab() == "tracker") and "guide" or "tracker")
    RL.BlizzTrackerApply()
    return
  end
  if frame:IsShown() then frame:Hide() else frame:Show(); RL.TrackerRefresh() end
  if RouteLiteDB then RouteLiteDB.trackerHidden = not frame:IsShown() end
  if RL.BlockDock then RL.BlockDock() end
  RL.BlizzTrackerApply()
end
function RL.TrackerIsShown() return frame ~= nil and frame:IsShown() end

function RL.TrackerShow(tabName)
  EnsureUI()
  frame:Show()
  RL.BlizzTrackerApply()
  if RouteLiteDB then RouteLiteDB.trackerHidden = false end
  -- tabs mode: asking for one of its tabs (a trip shows its Route tab) opens the Tracker tab of the window
  if tabName and RL.TabsMode and RL.TabsMode() and RL.BlockTabSet then RL.BlockTabSet("tracker") end
  if tabName then SetTab(tabName) else RL.TrackerRefresh() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }) do
  ev:RegisterEvent(e)
end
local pending = false
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    EnsureUI()
    if RouteLiteDB and RouteLiteDB.trackerHidden then frame:Hide() end
    C_Timer.After(0.5, function() RL.TrackerRefresh(); RL.BlizzTrackerApply() end)
    return
  end
  if event == "ZONE_CHANGED_NEW_AREA" and RL.StopsClearCache then RL.StopsClearCache() end
  if pending then return end
  pending = true
  C_Timer.After(0.3, function() pending = false; RL.TrackerRefresh() end)
end)
