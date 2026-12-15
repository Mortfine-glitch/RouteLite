-- Quest chains: the steps you have to do, in order, before a quest becomes available.
-- A quest "hidden behind a chain" is one the NPC does not offer until another quest is done. QuestieDB knows the quests
-- that must come first (preQuestSingle: any one of them, preQuestGroup: all of them), so the whole path can be rebuilt,
-- with who gives each step and where. A prerequisite missing from the database is reported as "chain may be incomplete".
local _, RL = ...

local entryCache = {}

local function Lib() return RL.Lib and RL.Lib() end
local function Call(tbl, fname, ...)
  local f = tbl and tbl[fname]
  if not f then return nil end
  local ok, v = pcall(f, ...)
  if ok then return v end
  return nil
end

function RL.ChainCacheClear() entryCache = {}; if RL.ChainShapeClear then RL.ChainShapeClear() end end

-- Base data of any quest for your race and class (cached)
local function Entry(id)
  local e = entryCache[id]
  if e == nil then
    local lib = Lib()
    local rm, cm = RL.PlayerMasks()
    local exists = true
    if lib and lib.Quest and lib.Quest.Exists then          -- a prerequisite the database does not know about
      local ok, v = pcall(lib.Quest.Exists, id)
      if ok and v == false then exists = false end
    end
    e = (lib and exists and RL.QuestBaseEntry(lib, id, rm, cm)) or false
    entryCache[id] = e
  end
  return e or nil
end

-- Who gives a quest and where: { kind = "npc"|"item"|"object", npc/name, map, x, y }
local function Giver(id)
  local lib = Lib()
  local by = lib and Call(lib.Quest, "startedBy", id)
  if type(by) ~= "table" then return nil end
  if type(by[1]) == "table" and #by[1] > 0 then
    local spot = RL.FirstSpawn(lib, by[1])
    if spot then return { kind = "npc", npc = spot.npc, map = spot.map, x = spot.x, y = spot.y } end
    return { kind = "npc", npc = Call(lib.Npc, "name", by[1][1]) }
  end
  if type(by[3]) == "table" and by[3][1] then
    return { kind = "item", name = Call(lib.Item, "name", by[3][1]) or "an item" }
  end
  if type(by[2]) == "table" and by[2][1] then
    local oid, g = by[2][1], { kind = "object", name = nil }
    g.name = Call(lib.Object, "name", oid) or "an object"
    local spawns = Call(lib.Object, "spawns", oid)
    if type(spawns) == "table" and RL.AREA_TO_MAP then
      for area, pts in pairs(spawns) do
        local map = RL.AREA_TO_MAP[area]
        if map and type(pts) == "table" and type(pts[1]) == "table" then g.map, g.x, g.y = map, pts[1][1], pts[1][2]; break end
      end
    end
    return g
  end
end

RL.QuestGiver = Giver

-- ===== 0.35: what the dungeon list tells about one quest =====
-- shareable  true / false, or nil when not known (the new Forever quests, ID 90000 and up, carry no flags in the
--            data yet: 0 there means "not recorded", not "not shareable")
-- repeatable true for a quest you can do again
-- breadcrumbs the quests that lead to this one (an optional "go and see X" quest), breadcrumbFor the other way round
-- bring      items you need that are not objectives (a key, a reagent), given the item the quest hands you
-- next       the quest that follows, alts the other quests that would do instead of a prerequisite
local extraCache = {}
local function List(v)
  if type(v) == "table" then local out = {} for _, x in ipairs(v) do out[#out + 1] = x end return out end
  if type(v) == "number" and v > 0 then return { v } end
  return {}
end
local function Bit(v, b) v = tonumber(v) or 0; return math.floor(v / b) % 2 == 1 end
function RL.QuestExtra(id)
  local x = extraCache[id]
  if x then return x end
  local lib = Lib()
  if not (lib and lib.Quest) then return {} end
  local flags = tonumber(Call(lib.Quest, "questFlags", id)) or 0
  local shareable
  if Bit(flags, 8) then shareable = true elseif id < 90000 then shareable = false end
  local nxt = Call(lib.Quest, "nextQuestInChain", id)
  if type(nxt) == "table" then nxt = nxt[1] end
  x = {
    shareable = shareable,
    repeatable = Bit(Call(lib.Quest, "specialFlags", id), 1),
    breadcrumbs = List(Call(lib.Quest, "breadcrumbs", id)),
    breadcrumbFor = tonumber(Call(lib.Quest, "breadcrumbForQuestId", id)),
    bring = List(Call(lib.Quest, "requiredSourceItems", id)),
    given = tonumber(Call(lib.Quest, "sourceItemId", id)),
    next = (tonumber(nxt) or 0) > 0 and tonumber(nxt) or nil,
  }
  if x.given == 0 then x.given = nil end
  extraCache[id] = x
  return x
end
function RL.QuestExtraClear() extraCache = {} end

-- Item names for a list of item IDs: "Fathom Core, Blackfathom Mana Oil"
function RL.ItemNames(ids)
  local lib, out = Lib(), {}
  for _, id in ipairs(ids or {}) do out[#out + 1] = (lib and Call(lib.Item, "name", id)) or ("item " .. id) end
  return table.concat(out, ", ")
end

-- { steps = { {id, name, e, st, blocker, giver}, ... root first, the asked quest last }, incomplete = bool }
function RL.QuestChain(questId)
  local check = RL.StatusChecker()
  local steps, visited, incomplete = {}, {}, false
  local altsFor = {}

  local function expand(id, depth)
    if visited[id] then return end
    visited[id] = true
    local e = Entry(id)
    if not e then incomplete = true; return end
    if depth < 12 then
      if #e.preG > 0 then
        for _, p in ipairs(e.preG) do expand(p, depth + 1) end                      -- all of them are needed
      elseif #e.pre1 > 0 then
        local pick = e.pre1[1]                                                      -- any one is enough: follow the one you did
        for _, p in ipairs(e.pre1) do
          local pe = Entry(p)
          if pe and check(pe) == "done" then pick = p; break end
        end
        expand(pick, depth + 1)
        -- 0.35: the other quests that would do as well ("you just need 1 of these")
        if #e.pre1 > 1 then
          local alts = {}
          local pickName = RL.QuestNameById(pick)
          for _, p in ipairs(e.pre1) do
            -- another version of the same quest (for another race or class) is not a real choice
            if p ~= pick and Entry(p) and RL.QuestNameById(p) ~= pickName then alts[#alts + 1] = p end
          end
          if #alts > 0 then altsFor[pick] = alts end
        end
      end
    end
    steps[#steps + 1] = { id = id, e = e }
  end
  expand(questId, 0)
  if #steps == 0 then return nil end
  for _, s in ipairs(steps) do
    s.name = RL.QuestNameById(s.id)
    s.st, s.blocker = check(s.e)
    s.giver = Giver(s.id)
    s.alts = altsFor[s.id]
  end
  -- where the asked quest sits in its chain: step N of M (the quests after it count too)
  local after, seen, cur = 0, {}, questId
  while after < 12 do
    local x = RL.QuestExtra(cur)
    if not (x.next and not seen[x.next] and Entry(x.next)) then break end
    seen[x.next] = true; cur = x.next; after = after + 1
  end
  return { steps = steps, incomplete = incomplete, after = after, total = #steps + after }
end

-- The first thing to do in a chain: returns index, step, kind
--   "pick"    the step can be picked up now          "level"  it needs a higher level first
--   "log"     you have it: finish it                 "blocked" something else is missing
function RL.ChainNext(chain)
  for i, s in ipairs(chain.steps) do
    if s.st == "ok" then return i, s, "pick"
    elseif s.st == "level" then return i, s, "level"
    elseif s.st == "log" then return i, s, "log"
    elseif s.st ~= "done" then return i, s, "blocked" end
  end
end

function RL.ChainWhere(g)
  if not g then return "start unknown" end
  if g.kind == "npc" then
    local where = g.map and (" in " .. RL.MapName(g.map)) or ""
    return ("from %s%s"):format(g.npc or "an NPC", where)
  elseif g.kind == "item" then
    return ("started by the item %s"):format(g.name or "?")
  end
  return ("at %s%s"):format(g.name or "an object", g.map and (" in " .. RL.MapName(g.map)) or "")
end

-- /rlite chain <quest name or ID> : prints the chain in chat
function RL.ChainCommand(arg)
  local lib = Lib()
  if not (lib and lib.Quest) then RL.Print("Quest info is still loading. Try again in a few seconds."); return end
  local id = tonumber(arg)
  if not id and arg and arg ~= "" then
    local ids = Call(lib.Quest, "IdsByName", arg)
    id = type(ids) == "table" and ids[1] or (type(ids) == "number" and ids) or nil
  end
  if not id then RL.Print("Usage: /rlite chain Quest Name  (or an ID)"); return end
  local ch = RL.QuestChain(id)
  if not ch then RL.Print("No quest by that name, or your race or class can't take it."); return end
  RL.Print(("Chain for %s: %d step%s%s"):format(RL.QuestNameById(id), #ch.steps, #ch.steps > 1 and "s" or "", ch.incomplete and " (may be incomplete)" or ""))
  for i, s in ipairs(ch.steps) do
    print(("  %d. [%d] %s - %s - %s"):format(i, RL.QuestLevelOf(s.e), s.name, s.st, RL.ChainWhere(s.giver)))
  end
end

-- ===== Position in a chain: "Chain 3/6" =====
-- Which quests unlock which: built once from the prerequisites of every quest (a little at a time, so the game never stalls).
-- When a quest unlocks several others the chain forks: the count stops there and the tag gets a "+".
local children, childState, waiting = nil, "idle", {}
local shapeCache = {}
local HUB = 2

local function BuildChildren()
  local lib = Lib()
  if not (lib and lib.Quest and lib.Quest.GetAllIds) then childState = "failed"; return end
  local ok, all = pcall(lib.Quest.GetAllIds)
  if not (ok and type(all) == "table") then childState = "failed"; return end
  local ids = {}
  if #all > 0 then for i = 1, #all do ids[i] = all[i] end
  else for k in pairs(all) do if type(k) == "number" then ids[#ids + 1] = k end end end
  childState = "running"
  local map, pos, total = {}, 1, #ids
  local function step()
    local last = math.min(pos + 399, total)
    for i = pos, last do
      local id = ids[i]
      for _, fname in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        local v = Call(lib.Quest, fname, id)
        if type(v) == "number" then v = { v } end
        if type(v) == "table" then
          for _, p in ipairs(v) do
            p = tonumber(p)
            if p then p = math.abs(p); map[p] = map[p] or {}; map[p][#map[p] + 1] = id end
          end
        end
      end
    end
    pos = last + 1
    if pos <= total then
      C_Timer.After(0, step)
    else
      children, childState = map, "ready"
      shapeCache = {}
      for _, fn in ipairs(waiting) do pcall(fn) end
      waiting = {}
      -- the lists that show the tag redraw themselves now that the numbers exist
      for _, name in ipairs({ "TrackerRefresh", "AvailRefresh", "DungeonsRefresh", "ZonesRefresh" }) do
        if RL[name] then pcall(RL[name]) end
      end
    end
  end
  step()
end

function RL.ChainsReady() return childState == "ready" end
function RL.ChainShapeClear() shapeCache = {}; children, childState, waiting = nil, "idle", {} end

local function EnsureChildren()
  if childState == "idle" then BuildChildren() end
end

-- { pos, total, incomplete } for a quest that belongs to a chain of 2 or more quests; nil otherwise (or not ready yet)
function RL.ChainShape(id)
  local cached = shapeCache[id]
  if cached ~= nil then return cached or nil end
  if not children then EnsureChildren(); return nil end
  local lib = Lib()
  if not lib then return nil end

  local function kidsOf(q)
    local out = {}
    for _, k in ipairs(children[q] or {}) do if Entry(k) then out[#out + 1] = k end end
    return out
  end

  local seen, before, incomplete = { [id] = true }, {}, false
  local function back(q, depth)
    local e = Entry(q)
    if not e then incomplete = true; return end
    if depth >= 12 then return end
    local list = (#e.preG > 0) and e.preG or ((#e.pre1 > 0) and { e.pre1[1] } or {})
    for _, p in ipairs(list) do
      if not seen[p] then
        if Entry(p) then
          seen[p] = true
          back(p, depth + 1)
          before[#before + 1] = p
        else
          incomplete = true
        end
      end
    end
  end
  back(id, 0)

  local after, cur, branch = 0, id, false
  for _ = 1, 30 do
    local kids = {}
    for _, k in ipairs(kidsOf(cur)) do if not seen[k] then kids[#kids + 1] = k end end
    if #kids == 0 then break end
    if #kids > 1 then branch = true end                    -- the chain continues in several ways
    if #kids > HUB then break end                          -- too many to follow: a hub, the count stops here
    local pick = kids[1]
    local nx = Call(lib.Quest, "nextQuestInChain", cur)
    if type(nx) == "table" then nx = nx[1] end
    nx = tonumber(nx)
    for _, k in ipairs(kids) do if k == nx then pick = k end end
    seen[pick] = true; after = after + 1; cur = pick
  end

  local total = #before + 1 + after
  local shape = (total >= 2) and { pos = #before + 1, total = total, incomplete = incomplete, branch = branch } or false
  shapeCache[id] = shape
  return shape or nil
end

-- " (Chain 3/6)" in blue, or "" when the quest is not part of a chain
function RL.ChainTag(id)
  local s = RL.ChainShape(id)
  if not s then return "" end
  -- "+" : the chain goes on in more than one way after this quest    "?" : a prerequisite is missing from the database
  return (" |cff66ccff(Chain %d/%d%s%s)|r"):format(s.pos, s.total, s.branch and "+" or "", s.incomplete and "?" or "")
end

-- 0.57: for the quest preview (Previews.lua): a quest's base data, and the quests it opens (nil until the index is built)
RL.ChainEntry = Entry
function RL.ChainKids(id)
  if not children then EnsureChildren(); return nil end
  local out = {}
  for _, k in ipairs(children[id] or {}) do if Entry(k) then out[#out + 1] = k end end
  return out
end

function RL.ChainsOnReady(fn) if childState == "ready" then fn() else waiting[#waiting + 1] = fn end end
