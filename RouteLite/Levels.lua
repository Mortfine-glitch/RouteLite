-- Your level and what a pile of quests is worth: XP needed per level, progress, and a projection of the XP and
-- levels you would gain by doing a list of quests (the XP of a quest shrinks as you out-level it, so the
-- projection levels you up quest by quest instead of just adding the numbers).
-- XP per level: Warcraft Tavern, "Experience & Rested XP Guide" (WoW Forever). The current level uses the exact
-- value from the game (UnitXPMax) when available.
local _, RL = ...

local XP_TO_NEXT = {
  [1] = 400, [2] = 900, [3] = 1400, [4] = 2100, [5] = 2800, [6] = 3600, [7] = 4500, [8] = 5400, [9] = 6500, [10] = 7600,
  [11] = 8800, [12] = 10100, [13] = 11400, [14] = 12900, [15] = 14400, [16] = 16000, [17] = 17700, [18] = 19400, [19] = 21300, [20] = 23200,
  [21] = 25200, [22] = 27300, [23] = 29400, [24] = 31700, [25] = 34000, [26] = 36400, [27] = 38900, [28] = 41400, [29] = 44300, [30] = 47400,
  [31] = 50800, [32] = 54500, [33] = 58600, [34] = 62800, [35] = 67100, [36] = 71600, [37] = 76100, [38] = 80800, [39] = 85700, [40] = 90700,
  [41] = 95800, [42] = 101000, [43] = 106300, [44] = 111800, [45] = 117500, [46] = 123200, [47] = 129100, [48] = 135100, [49] = 141200, [50] = 147500,
  [51] = 153900, [52] = 160400, [53] = 167100, [54] = 173900, [55] = 180800, [56] = 187900, [57] = 195000, [58] = 202300, [59] = 209800,
}

function RL.XPNeeded(level)
  if UnitXPMax and level == UnitLevel("player") then
    local m = UnitXPMax("player")
    if m and m > 0 then return m end
  end
  return XP_TO_NEXT[level]
end

-- { level, xp, need, pct, remaining }  (or { level, cap = true } at level 60)
function RL.PlayerProgress()
  local level = UnitLevel("player")
  if level >= 60 then return { level = level, cap = true } end
  local need = RL.XPNeeded(level) or 1
  local xp = (UnitXP and UnitXP("player")) or 0
  return { level = level, xp = xp, need = need, pct = xp / need, remaining = need - xp }
end

function RL.XPShort(n)
  if n >= 1000 then return ("%.1fk"):format(n / 1000) end
  return tostring(math.floor(n + 0.5))
end

-- "+38%" of a level, or "+1.4 lv" once it is more than a level
function RL.LevelsShort(levels)
  if levels < 0.005 then return "+0%" end
  if levels < 1 then return ("+%d%%"):format(math.floor(levels * 100 + 0.5)) end
  return ("+%.1f lv"):format(levels)
end

function RL.LevelsText(levels)
  if levels < 0.005 then return "less than 1% of a level" end
  if levels < 1 then return ("%d%% of a level"):format(math.floor(levels * 100 + 0.5)) end
  return ("%.1f levels"):format(levels)
end

-- ===== XP per kill (0.38.1) =====
-- The classic formula. Same level: 45 + 5 x your level. A higher mob gives 5% more per level above you (up to 4);
-- a lower one gives less, down to nothing once it is grey. Elites give twice as much. Rested XP is not counted.
local function ZeroDiff(p)
  if p <= 7 then return 5 elseif p <= 9 then return 6 elseif p <= 11 then return 7 elseif p <= 15 then return 8
  elseif p <= 19 then return 9 elseif p <= 29 then return 11 elseif p <= 39 then return 12 elseif p <= 44 then return 13
  elseif p <= 49 then return 14 elseif p <= 54 then return 15 else return 16 end
end
function RL.GreyLevel(p)
  if p <= 5 then return 0 elseif p <= 39 then return p - 5 - math.floor(p / 10) else return p - 1 - math.floor(p / 5) end
end
function RL.MobXP(mob, player, elite)
  mob, player = tonumber(mob), tonumber(player) or UnitLevel("player")
  if not mob or player >= 60 then return 0 end
  local base = player * 5 + 45
  local xp
  if mob >= player then
    xp = base * (1 + 0.05 * math.min(mob - player, 4))
  elseif mob <= RL.GreyLevel(player) then
    xp = 0
  else
    xp = base * (1 - (player - mob) / ZeroDiff(player))
  end
  if elite then xp = xp * 2 end
  return math.max(0, math.floor(xp + 0.5))
end

-- The mobs a quest makes you kill (Data\Kills.lua): its kill objectives, and for an item that drops, the kills the drop
-- chance asks for on average (8 items at 80% = 10 kills).
-- RL.QuestKills(id, level) -> xp, kills, parts      parts = { { npc, kills, each, drop } }    nil when nothing to kill
function RL.QuestKills(id, level)
  local k = RL.DATA and RL.DATA.KILLS and RL.DATA.KILLS[tonumber(id) or 0]
  if type(k) ~= "table" then return nil end
  level = level or UnitLevel("player")
  local lv = RL.DATA.MOBLVL or {}
  local xp, kills, parts = 0, 0, {}
  for _, o in ipairs(k) do
    local npc, chance, forever = o[1], o[3], false
    -- 0.48.2: a drop ForeverDB measured on Forever uses Forever's rate and its best mob (Data\ForeverExtra.lua)
    if chance and RL.ForeverDropFor then
      local fn, fc = RL.ForeverDropFor(id, npc, lv)
      if fn then npc, chance, forever = fn, fc, true end
    end
    local m = lv[npc]
    if type(m) == "table" then
      local n = o[2]
      if chance then n = math.ceil(o[2] * 100 / math.max(0.1, chance)) end
      local mlvl = math.floor(((m[1] or 1) + (m[2] or m[1] or 1)) / 2)
      local each = (m[3] == 0) and 0 or RL.MobXP(mlvl, level, m[3] == 1)
      xp, kills = xp + each * n, kills + n
      parts[#parts + 1] = { npc = npc, kills = n, each = each, drop = chance ~= nil, level = mlvl, elite = m[3] == 1,
        count = o[2], chance = chance, forever = forever }
    end
  end
  if kills == 0 then return nil end
  return xp, kills, parts
end

-- Lines for a quest's tooltip: "Kill 10 Kobold Vermin (level 1-2): 50 XP each, 500 XP" and, for a drop,
-- "8 items from Bristleback Quilboar (80% drop): about 10 kills, 70 XP each, 700 XP". nil when nothing to kill.
function RL.QuestKillLines(id, level)
  local xp, kills, parts = RL.QuestKills(id, level)
  if not xp then return nil end
  local lv, names = RL.DATA.MOBLVL or {}, RL.DATA.N or {}
  local lines = {}
  for i, p in ipairs(parts) do
    local n = names[p.npc]
    local name = (type(n) == "table" and n[1]) or ("mob " .. p.npc)
    local m = lv[p.npc] or {}
    local lvText = (m[1] and m[2] and m[1] ~= m[2]) and (m[1] .. "-" .. m[2]) or tostring(m[1] or p.level)
    if p.elite then lvText = lvText .. " elite" end
    local each = (p.each > 0) and (RL.XPShort(p.each) .. " XP each, " .. RL.XPShort(p.each * p.kills) .. " XP") or "no XP (grey)"
    if p.drop then
      local pct = RL.PctText and RL.PctText(p.chance or 0) or (math.floor((p.chance or 0) + 0.5) .. "%")
      lines[#lines + 1] = ("%d items from %s (level %s, %s drop%s): about %d kills, %s"):format(p.count or 0, name, lvText, pct,
        p.forever and " on Forever" or "", p.kills, each)
    else
      lines[#lines + 1] = ("Kill %d %s (level %s): %s"):format(p.kills, name, lvText, each)
    end
  end
  if #parts > 1 then lines[#lines + 1] = ("Kills in all: about %s XP for %d mobs"):format(RL.XPShort(xp), kills) end
  return lines
end

-- items: { { id, qlvl, lvl }, ... } the quests you would do. Quests are done from the lowest level up and each one
-- is worth what it is worth AT THE LEVEL YOU HAVE REACHED by then. Returns { xp, levels, endLevel }.
function RL.ProjectXP(items)
  local level = UnitLevel("player")
  if level >= 60 or #items == 0 then return { xp = 0, levels = 0, endLevel = level } end
  local p = RL.PlayerProgress()
  local order = {}
  for i, it in ipairs(items) do order[i] = it end
  table.sort(order, function(a, b)
    local qa, qb = a.qlvl or a.lvl or 0, b.qlvl or b.lvl or 0
    if qa ~= qb then return qa < qb end
    return a.id < b.id
  end)
  local sim, xpIn, total = level, p.xp, 0
  for _, it in ipairs(order) do
    if sim >= 60 then break end
    local gain = RL.QuestXPRaw and RL.QuestXPRaw(it.id, it.qlvl or it.lvl, sim)
    if it.kills then                                   -- the mobs the quest has you kill, at the level reached by then
      local kx = RL.QuestKills(it.id, sim)
      if kx and kx > 0 then gain = (gain or 0) + kx end
    end
    if gain and gain > 0 then
      total = total + gain
      xpIn = xpIn + gain
      while sim < 60 do
        local need = RL.XPNeeded(sim)
        if need and xpIn >= need then xpIn = xpIn - need; sim = sim + 1 else break end
      end
    end
  end
  local endLevel = sim
  if sim < 60 then endLevel = sim + xpIn / (RL.XPNeeded(sim) or 1) end
  return { xp = total, levels = endLevel - (level + p.pct), endLevel = endLevel }
end
