-- The farm history, kept for every character of the account (GoldFarmCalcHistory):
--   sessions  one line per finished session: who, zone, when, time, coin, items, total, items looted, kills, XP, the
--             curve of gold earned (one point a minute) and its best item. A session is saved when you start a new one.
--   loot      notable loot: blue items and better, or anything worth more than the threshold (Settings > Prices).
-- Menu > History shows them by zone, by session, as a chart, and the notable loot.
local _, GF = ...

local MAX_SESSIONS, MAX_LOOT, MAX_POINTS = 200, 200, 120

function GF.HistDB()
  if type(GoldFarmCalcHistory) ~= "table" then GoldFarmCalcHistory = {} end
  local h = GoldFarmCalcHistory
  if type(h.sessions) ~= "table" then h.sessions = {} end
  if type(h.loot) ~= "table" then h.loot = {} end
  return h
end

local function Now() return (time or os.time)() end

function GF.CharName()
  local n = UnitName and UnitName("player")
  local r = GetRealmName and GetRealmName()
  if type(n) ~= "string" then n = "?" end
  if type(r) == "string" and r ~= "" then return n .. "-" .. r end
  return n
end

-- the notable-loot threshold, in copper (Settings > Prices), 5 gold unless changed
function GF.NotableMin()
  local v = tonumber(GF.DB().notableMin)
  return v and math.max(0, v) or 50000
end
function GF.NotableSet(c) GF.DB().notableMin = math.max(0, math.floor(tonumber(c) or 0)) end

function GF.IsNotable(q, value)
  return (tonumber(q) or 0) >= 3 or (tonumber(value) or 0) >= GF.NotableMin()
end

-- an item was just looted: remembered in the running session's notable list when it qualifies
function GF.HistNoteLoot(s, e, n, v)
  if not (s and e) or not GF.IsNotable(e.q, v) then return end
  if type(s.notable) ~= "table" then s.notable = {} end
  table.insert(s.notable, 1, { name = e.name, link = e.link, q = e.q, n = n, v = v, src = e.src, t = Now() })
  while #s.notable > 30 do table.remove(s.notable) end
end

-- one point a minute while the session runs: { seconds into the session, gold so far (copper) }
function GF.HistTick(s, elapsed, total)
  if not s then return end
  if type(s.curve) ~= "table" then s.curve = {} end
  local c = s.curve
  local last = c[#c]
  if last and elapsed - last[1] < 60 then return end
  c[#c + 1] = { math.floor(elapsed), math.floor(total) }
  if #c > MAX_POINTS then                                   -- long session: keep every other point
    local keep = {}
    for i = 1, #c, 2 do keep[#keep + 1] = c[i] end
    s.curve = keep
  end
end

-- the session that just ended goes into the history (only one that ran at least a minute)
function GF.HistSave(s, dur, total)
  if not s or (dur or 0) < 60 then return nil end
  local h = GF.HistDB()
  local best
  for _, e in pairs(s.loot or {}) do if not best or e.v > best.v then best = e end end
  local rec = {
    char = GF.CharName(), zone = s.zone or "?", t = Now() - math.floor(dur), dur = math.floor(dur),
    cash = s.cash or 0, items = s.items or 0, quest = s.quest or 0, total = total or 0, count = s.count or 0,
    mobs = s.mobs or 0, xp = s.xp or 0, curve = s.curve,
    best = best and { name = best.name, q = best.q, v = best.v, n = best.n } or nil,
  }
  table.insert(h.sessions, 1, rec)
  while #h.sessions > MAX_SESSIONS do table.remove(h.sessions) end
  for i = #(s.notable or {}), 1, -1 do
    local l = s.notable[i]
    table.insert(h.loot, 1, { name = l.name, link = l.link, q = l.q, n = l.n, v = l.v, src = l.src, t = l.t,
      zone = rec.zone, char = rec.char })
  end
  while #h.loot > MAX_LOOT do table.remove(h.loot) end
  return rec
end

-- the filter at the top of the History pages: nil = every character, else one "Name-Realm"
-- whose history the lists show: this character by default ("*" in db.histChar: every character)
function GF.HistFilter()
  local v = GF.DB().histChar
  if v == "*" then return nil end
  return v or GF.CharName()
end
-- this character, then the others, then all of them, and round again
function GF.HistFilterCycle()
  local me = GF.CharName()
  local chars, seen = { me }, { [me] = true }
  local others = {}
  for _, r in ipairs(GF.HistDB().sessions) do if r.char and not seen[r.char] then seen[r.char] = true; others[#others + 1] = r.char end end
  for _, r in ipairs(GF.HistDB().loot) do if r.char and not seen[r.char] then seen[r.char] = true; others[#others + 1] = r.char end end
  table.sort(others)
  for _, c in ipairs(others) do chars[#chars + 1] = c end
  chars[#chars + 1] = "*"
  local cur = GF.DB().histChar or me
  local nxt = chars[1]
  for i, c in ipairs(chars) do if c == cur then nxt = chars[i % #chars + 1] end end
  GF.DB().histChar = (nxt ~= me) and nxt or nil
end
local function Pass(r) local f = GF.HistFilter(); return f == nil or r.char == f end

-- the running session as a history line (so "Now" shows in the lists)
local function Current()
  local f = GF.FarmDB and GF.FarmDB()
  if not f then return nil end
  local dur = GF.FarmElapsed()
  if dur < 1 then return nil end
  local best
  for _, e in pairs(f.s.loot or {}) do if not best or e.v > best.v then best = e end end
  return { char = GF.CharName(), zone = f.s.zone or (GetRealZoneText and GetRealZoneText()) or "?", t = Now() - dur, dur = dur,
           cash = f.s.cash, items = f.s.items, total = GF.FarmTotal(), count = f.s.count, mobs = f.s.mobs, xp = f.s.xp,
           curve = f.s.curve, best = best and { name = best.name, q = best.q, v = best.v, n = best.n }, now = true }
end
GF.HistCurrent = Current

-- sessions, newest first (the running one on top)
function GF.HistSessions()
  local out = {}
  local cur = Current()
  if cur and Pass(cur) then out[1] = cur end
  for _, r in ipairs(GF.HistDB().sessions) do if Pass(r) then out[#out + 1] = r end end
  -- "vs last": against the previous session in the same zone
  for i, r in ipairs(out) do
    for j = i + 1, #out do
      local o = out[j]
      if o.zone == r.zone and o.dur > 0 then
        r.prevGph = math.floor(o.total * 3600 / o.dur)
        break
      end
    end
  end
  return out
end

-- zones: every session added up, best gold per hour first
function GF.HistZones(sortKey)
  local by, out = {}, {}
  for _, r in ipairs(GF.HistSessions()) do
    local z = by[r.zone]
    if not z then z = { zone = r.zone, dur = 0, total = 0, n = 0 }; by[r.zone] = z; out[#out + 1] = z end
    z.dur, z.total, z.n = z.dur + r.dur, z.total + r.total, z.n + 1
    if r.now then z.now = true end
    if r.best and (not z.best or r.best.v > z.best.v) then z.best = r.best end
  end
  for _, z in ipairs(out) do z.gph = z.dur > 0 and math.floor(z.total * 3600 / z.dur) or 0 end
  sortKey = sortKey or "gph"
  table.sort(out, function(a, b)
    if sortKey == "zone" then return a.zone < b.zone end
    if a[sortKey] ~= b[sortKey] then return a[sortKey] > b[sortKey] end
    return a.zone < b.zone
  end)
  return out
end

-- notable loot, newest first (the running session's on top)
function GF.HistLoot()
  local out = {}
  local f = GF.FarmDB and GF.FarmDB()
  local mine = GF.HistFilter() == nil or GF.HistFilter() == GF.CharName()
  if f and mine and type(f.s.notable) == "table" then
    for _, l in ipairs(f.s.notable) do
      out[#out + 1] = { name = l.name, q = l.q, n = l.n, v = l.v, src = l.src, t = l.t, zone = f.s.zone or "?", now = true }
    end
  end
  for _, l in ipairs(GF.HistDB().loot) do if Pass(l) then out[#out + 1] = l end end
  return out
end

-- "Now", "Today 14:05", "Yesterday", "Mon 14"
function GF.HistWhen(t, now)
  if now then return "Now" end
  if not (date and t) then return "" end
  local today = date("%Y%m%d", Now())
  local d = date("%Y%m%d", t)
  if d == today then return date("Today %H:%M", t) end
  if d == date("%Y%m%d", Now() - 86400) then return "Yesterday" end
  return date("%a %d", t)
end

function GF.HistClearLoot() GF.HistDB().loot = {} end
function GF.HistClearAll() GoldFarmCalcHistory = nil; GF.HistDB() end
