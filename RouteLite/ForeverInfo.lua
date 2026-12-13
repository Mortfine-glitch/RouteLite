-- Forever extras (0.48.2), read from Data\ForeverExtra.lua (DonData; see Data\CREDITS.txt):
--   drop rates  quest item drop rates measured on WoW Forever (Data from ForeverDB.net, https://foreverdb.net)
--   starts      quests that start from an item or an object, and who drops the item
--   hints       hand-written hints for quests whose way is hard to see
local _, RL = ...

local function X() return RL.DATA and RL.DATA.FEXTRA end

-- ===== Drop rates =====
-- RL.ForeverDrops(item) -> { { npc = id, pct = 43.2, n = corpses }, ... } likeliest first, or nil
local dropCache = {}
function RL.ForeverDrops(item)
  item = tonumber(item)
  local x = X()
  if not (item and x and x.drops) then return nil end
  if dropCache[item] ~= nil then return dropCache[item] or nil end
  local s, out = x.drops[item], {}
  if type(s) == "string" then
    for npc, c, n in s:gmatch("(%d+):(%d+):(%d+)") do
      out[#out + 1] = { npc = tonumber(npc), pct = tonumber(c) / 100, n = tonumber(n) }
    end
    table.sort(out, function(a, b) return a.pct > b.pct end)
  end
  dropCache[item] = (#out > 0) and out or false
  return dropCache[item] or nil
end

-- the Forever rate of one mob for one item, or nil
function RL.ForeverDropOf(item, npc)
  npc = tonumber(npc)
  for _, d in ipairs(RL.ForeverDrops(item) or {}) do if d.npc == npc then return d end end
  return nil
end

-- "43%", "8.5%", "0.4%"
function RL.PctText(p)
  if p >= 10 then return ("%d%%"):format(math.floor(p + 0.5)) end
  local s = ("%.1f"):format(p):gsub("%.0$", "")
  return s .. "%"
end

local function NpcName(id)
  local lib = RL.Lib and RL.Lib()
  if lib and lib.Npc and lib.Npc.name then
    local ok, n = pcall(lib.Npc.name, id)
    if ok and type(n) == "string" then return n end
  end
  local n = RL.DATA and RL.DATA.N and RL.DATA.N[id]
  return type(n) == "table" and n[1] or nil
end
RL.ForeverNpcName = NpcName

-- tooltip lines for an item a quest needs: "Drops on Forever: 43% Bloodscalp Warrior (1778 kills)"
function RL.ForeverDropLines(item)
  local d = RL.ForeverDrops(item)
  if not d then return nil end
  local out = {}
  for i, e in ipairs(d) do
    out[#out + 1] = ("%s%s %s (%d looted)"):format(i == 1 and "Drops on Forever: " or "   ", RL.PctText(e.pct),
      NpcName(e.npc) or ("mob " .. e.npc), e.n)
  end
  return out
end

-- The quest items a quest needs (quest data objectives, items part)
local function QuestItems(qid)
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Quest and lib.Quest.objectives) then return {} end
  local ok, o = pcall(lib.Quest.objectives, qid)
  local out = {}
  if ok and type(o) == "table" and type(o[3]) == "table" then
    for _, it in ipairs(o[3]) do
      local id = tonumber(type(it) == "table" and it[1] or it)
      if id then out[#out + 1] = id end
    end
  end
  return out
end
RL.ForeverQuestItems = QuestItems

-- For a Classic drop entry of Kills.lua (mob, count, chance): the Forever numbers when ForeverDB measured that item.
-- The mob is the best Forever dropper RouteLite knows the level of (so the route goes there first), else the same mob.
-- -> npc, chance (%), item   or nil when Forever has no rate for it
function RL.ForeverDropFor(qid, npc, known)
  for _, item in ipairs(QuestItems(qid)) do
    local d = RL.ForeverDrops(item)
    if d then
      local mine = RL.ForeverDropOf(item, npc)
      local lib = RL.Lib and RL.Lib()
      local classic = false
      if not mine and lib and lib.Item and lib.Item.npcDrops then
        local ok, list = pcall(lib.Item.npcDrops, item)
        for _, n in ipairs(ok and type(list) == "table" and list or {}) do if tonumber(n) == npc then classic = true end end
      end
      if mine or classic then
        for _, e in ipairs(d) do
          if not known or known[e.npc] then return e.npc, e.pct, item end
        end
        if mine then return mine.npc, mine.pct, item end
      end
    end
  end
  return nil
end

-- Mobs to send the route to for an item: the Forever droppers within half of the best rate, best first; nil without data
function RL.ForeverGoodDroppers(item)
  local d = RL.ForeverDrops(item)
  if not d then return nil end
  local out, best = {}, d[1].pct
  for _, e in ipairs(d) do if e.pct >= best * 0.5 then out[#out + 1] = e.npc end end
  return out
end

-- ===== Quests started by an item or an object =====
function RL.ForeverStart(qid)
  local x = X()
  local s = x and x.starts and x.starts[tonumber(qid) or 0]
  return type(s) == "table" and s or nil
end

-- "Starts from the item Sharptalon's Claw: dropped by Sharptalon (31)." / "...: a world drop (level 11-20)." /
-- "Starts at the object Old Footlocker."
function RL.ForeverStartText(qid)
  local s = RL.ForeverStart(qid)
  if not s then return nil end
  if s[1] == "o" then return ("Starts at the object %s."):format(s[3] ~= "" and s[3] or "?") end
  local name = (s[3] ~= "" and s[3]) or "an item"
  local by = {}
  for _, d in ipairs(s.drops or {}) do
    local lv = (d[2] or 0) > 0 and ((d[2] == d[3]) and (" (" .. d[2] .. ")") or (" (" .. d[2] .. "-" .. d[3] .. ")")) or ""
    by[#by + 1] = (d[4] ~= "" and d[4] or NpcName(d[1]) or ("mob " .. d[1])) .. lv
  end
  local where
  if #by > 0 then where = "dropped by " .. table.concat(by, ", ")
  elseif s.world then where = ("a world drop (mobs level %d-%d)"):format(s.world[1], s.world[2])
  elseif s.objects and s.objects[1] then where = "found in " .. table.concat(s.objects, ", ") end
  return ("Starts from the item %s%s."):format(name, where and (": " .. where) or "")
end

-- ===== Hints =====
function RL.QuestHint(qid)
  local x = X()
  local h = x and x.hints and x.hints[tonumber(qid) or 0]
  return type(h) == "string" and h or nil
end

-- adds the start and hint lines of a quest to a tooltip (wrapped, light blue)
function RL.ForeverTipAdd(tip, qid)
  if not (tip and tip.AddLine) then return end
  local s = RL.ForeverStartText(qid)
  if s then tip:AddLine(s, 1, 0.82, 0, true) end
  local h = RL.QuestHint(qid)
  if h then tip:AddLine("Hint: " .. h, 0.55, 0.8, 1, true) end
end

-- Where to list a quest that starts from an item or an object (Available.lua): the first place of a mob that drops the
-- item, or of the object. by = the quest data's startedBy ({ npcs, objects, items }). -> { map, x, y, npc, kind } or nil
function RL.ForeverItemStartSpot(lib, qid, by)
  if not (lib and RL.FirstSpawn) then return nil end
  local s = RL.ForeverStart(qid)
  local objs, droppers, kind = {}, {}, nil
  if s and s[1] == "o" then objs[1] = s[2]; kind = "o" end
  if s and s[1] == "i" then
    kind = "i"
    for _, d in ipairs(s.drops or {}) do droppers[#droppers + 1] = d[1] end
    if #droppers == 0 then return nil end           -- a world drop or a chest: no one place to send you
  end
  if not kind and type(by) == "table" then
    if type(by[2]) == "table" and by[2][1] then
      kind = "o"; for _, o in ipairs(by[2]) do objs[#objs + 1] = o end
    elseif type(by[3]) == "table" and by[3][1] and lib.Item and lib.Item.npcDrops then
      local ok, list = pcall(lib.Item.npcDrops, by[3][1])
      if ok and type(list) == "table" and #list > 0 and #list <= 6 then
        kind = "i"; for _, n in ipairs(list) do droppers[#droppers + 1] = n end
      end
    end
  end
  local spot
  if kind == "o" then spot = RL.FirstObjectSpawn and RL.FirstObjectSpawn(lib, objs)
  elseif kind == "i" then spot = RL.FirstSpawn(lib, droppers) end
  if spot then spot.kind = kind end
  return spot
end
