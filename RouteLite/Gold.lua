-- RouteLite 0.47: gold farming. What one kill of a mob is worth (the loot tables of Data/Loot.lua at today's prices,
-- blended with what YOU looted from that mob once you have about 50 kills of it), the best spots for gold or for one
-- item, a goal ("20 Silk Cloth") with a countdown, and the farm planner window: "What do you want to farm today?"
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local BLEND_KILLS = 50             -- your own loot counts fully after this many kills of a mob
local DEFAULT_KPH = 50             -- kills per hour when RouteLite has not seen you farm yet
local Z = 1.3                      -- the range is the value +/- 1.3 standard deviations (about 80 % of hours land in it)

-- the value itself, or nil when the game hands out one that cannot be read
local function Readable(v)
  if RL.FarmReadable and not RL.FarmReadable(v) then return nil end
  return v
end
local function DB()
  RouteLiteDB = RouteLiteDB or {}
  return RouteLiteDB
end

-- ===================== Data =====================
local cache = setmetatable({}, { __mode = "v" })
local function List(s)
  local a, o = {}, {}
  for v in (s or ""):gmatch("[^,]+") do a[#a + 1] = tonumber(v) end
  for k = 1, #a - 1, 2 do o[#o + 1] = { id = a[k], p = a[k + 1] / 1000 } end
  return o
end
-- one mob's loot table: { coin, junk, gp, gv, bp, bv, items = { { id, p } }, skin = { { id, p } } }  (p: per kill)
function RL.LootOf(id)
  id = tonumber(id)
  local raw = id and RL.DATA and RL.DATA.LOOT and RL.DATA.LOOT[id]
  if type(raw) ~= "string" then return nil end
  local c = cache[id]
  if c then return c end
  local head, it, sk = raw:match("^([^|]*)|([^|]*)|(.*)$")
  local h = {}
  for v in (head or ""):gmatch("[^,]+") do h[#h + 1] = tonumber(v) or 0 end
  c = { coin = h[1] or 0, junk = h[2] or 0, gp = (h[3] or 0) / 100, gv = h[4] or 0, bp = (h[5] or 0) / 100, bv = h[6] or 0,
        items = List(it), skin = List(sk) }
  cache[id] = c
  return c
end
function RL.LootCacheClear() for k in pairs(cache) do cache[k] = nil end end

function RL.LootItemName(id)
  local n = GetItemInfo and Readable((GetItemInfo(id))) or nil
  if type(n) == "string" then return n end
  local d = RL.DATA and RL.DATA.LOOTITEM and RL.DATA.LOOTITEM[id]
  return d and d[1] or ("item " .. tostring(id))
end
-- an item's value: the auction price when Market/Auctionator knows it (Settings > Farm prices), else its vendor price
function RL.LootItemValue(id)
  if RL.FarmPrice then
    local ok, v, src = pcall(RL.FarmPrice, id)
    if ok and type(v) == "number" then return v, src end
  end
  local d = RL.DATA and RL.DATA.LOOTITEM and RL.DATA.LOOTITEM[id]
  return d and d[2] or 0, "vendor"
end

-- skinning counts when you know it (Settings can force it on or off)
function RL.GoldSkinOn()
  local v = DB().goldSkin
  if v ~= nil then return v == true end
  for _, p in ipairs((RL.ProfessionsKnown and RL.ProfessionsKnown()) or {}) do
    if p.key == "skinning" then return true end
  end
  return false
end
function RL.GoldSkinToggle()
  local d = DB()
  d.goldSkin = not RL.GoldSkinOn()
  if RL.GrindReset then RL.GrindReset() end
end

-- ===================== Your own loot =====================
-- RouteLiteDB.lootLog[npcId] = { k = corpses looted, c = copper, i = { [item] = count }, g = greens, b = blues+ }
local MAX_MOBS = 300
local seen, seenOrder = {}, {}
local function Log()
  local d = DB()
  if type(d.lootLog) ~= "table" then d.lootLog = {} end
  return d.lootLog
end
local function NpcOf(guid)
  guid = Readable(guid)
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind ~= "Creature" then return nil end
  return tonumber(id)
end
function RL.LootParseCoin(text)
  text = Readable(text)
  if type(text) ~= "string" then return 0 end
  local g = tonumber(text:match("(%d+)%s*[Gg]")) or 0
  local s = tonumber(text:match("(%d+)%s*[Ss]")) or 0
  local c = tonumber(text:match("(%d+)%s*[Cc]")) or 0
  return g * 10000 + s * 100 + c
end
-- one loot window: every slot, credited to the corpse it came from (a corpse is counted once)
function RL.GoldLootOpened()
  if not (GetNumLootItems and GetLootSourceInfo) then return end
  local okN, n = pcall(GetNumLootItems)
  n = okN and Readable(n) or 0
  if type(n) ~= "number" then return end
  local log = Log()
  local corpses = {}
  for slot = 1, n do
    local okS, src = pcall(function() return { GetLootSourceInfo(slot) } end)
    local guid = okS and src[1]
    local npc = NpcOf(guid)
    if npc then
      local rec = log[npc]
      if not rec then
        local count = 0
        for _ in pairs(log) do count = count + 1 end
        if count >= MAX_MOBS then return end
        rec = { k = 0, c = 0, i = {}, g = 0, b = 0 }; log[npc] = rec
      end
      local g = Readable(guid)
      if not seen[g] and not corpses[g] then corpses[g] = rec end
      if not seen[g] then
        local okT, kind = pcall(GetLootSlotType or function() return nil end, slot)
        local _, _, name, qty, _, quality = pcall(GetLootSlotInfo, slot)
        if okT and kind == (LOOT_SLOT_MONEY or 2) then
          rec.c = rec.c + RL.LootParseCoin(name)
        else
          local okL, link = pcall(GetLootSlotLink, slot)
          local id = okL and type(Readable(link)) == "string" and tonumber(link:match("item:(%d+)"))
          quality = tonumber(Readable(quality)) or 1
          if id then
            if quality >= 3 then rec.b = rec.b + 1 elseif quality == 2 then rec.g = rec.g + 1 end
            rec.i[id] = (rec.i[id] or 0) + (tonumber(Readable(qty)) or 1)
          end
        end
      end
    end
  end
  for g, rec in pairs(corpses) do
    rec.k = rec.k + 1
    seen[g] = true; seenOrder[#seenOrder + 1] = g
  end
  while #seenOrder > 200 do seen[table.remove(seenOrder, 1)] = nil end
end
function RL.GoldLootLog() return Log() end
function RL.GoldLootForget()
  local kills = 0
  for _, rec in pairs(Log()) do if type(rec) == "table" then kills = kills + (tonumber(rec.k) or 0) end end
  DB().lootLog = {}
  return kills
end
-- 0.53: asks first, then says how many kills were forgotten
function RL.GoldLootForgetAsk()
  RL.Confirm("Forget what every mob dropped for you?\nRouteLite starts learning again from zero.", "Forget", function()
    local n = RL.GoldLootForget()
    RL.Print(("Loot records forgotten (%s kill%s)."):format(tostring(n), n == 1 and "" or "s"))
  end)
end

-- ===================== Value of a kill =====================
-- { ev, sd, coin, junk, items, skin, gp, gv, bp, bv, src = "data" / "yours" / "mixed", kills, top = { { id, p, v } } }
function RL.MobGold(id, skinOn)
  if skinOn == nil then skinOn = RL.GoldSkinOn() end
  local d = RL.LootOf(id)
  local own = Log()[tonumber(id) or -1]
  if own and (own.k or 0) <= 0 then own = nil end
  if not d and not (own and own.k >= 3) then return nil end
  local r = { coin = 0, junk = 0, items = 0, skin = 0, gp = 0, gv = 0, bp = 0, bv = 0, top = {}, kills = own and own.k or 0 }
  local var = 0
  if d then
    r.coin, r.junk = d.coin, d.junk
    var = var + d.coin * d.coin / 12
    local function add(list, field)
      for _, e in ipairs(list) do
        local v = RL.LootItemValue(e.id)
        r[field] = r[field] + e.p * v
        local p = math.min(1, e.p)
        var = var + p * (1 - p) * v * v
        r.top[#r.top + 1] = { id = e.id, p = e.p, v = v, skin = field == "skin" or nil }
      end
    end
    add(d.items, "items")
    if skinOn then add(d.skin, "skin") end
    r.gp, r.gv, r.bp, r.bv = d.gp, d.gv, d.bp, d.bv
  end
  local dataEV = r.coin + r.junk + r.items + r.skin
  r.src = d and "data" or "yours"
  if own then
    local w = d and math.min(1, own.k / BLEND_KILLS) or 1
    local v = own.c
    for item, n in pairs(own.i) do v = v + n * (RL.LootItemValue(item)) end
    local ownEV = v / own.k
    r.ev = (1 - w) * dataEV + w * ownEV
    if d and w > 0 then r.src = (w >= 1) and "yours" or "mixed" end
    if w > 0 then
      r.gp = (1 - w) * r.gp + w * (own.g or 0) / own.k
      r.bp = (1 - w) * r.bp + w * (own.b or 0) / own.k
    end
    if not d then var = (ownEV * 0.6) ^ 2 end
  else
    r.ev = dataEV
  end
  r.sd = math.sqrt(var)
  table.sort(r.top, function(a, b) return a.p * a.v > b.p * b.v end)
  return r
end

-- kills per hour: from your farm sessions once they are long enough, else 50
function RL.GoldKillsPerHour()
  local f = RouteLiteDB and RouteLiteDB.farm
  local s = type(f) == "table" and f.s
  if type(s) == "table" and (s.mobs or 0) >= 20 and RL.FarmElapsed then
    local t = RL.FarmElapsed()
    if t >= 600 then return math.max(10, math.min(150, s.mobs / t * 3600)), "your farming" end
  end
  local saved = DB().goldKph
  if type(saved) == "number" and saved > 0 then return saved, "your farming" end
  return DEFAULT_KPH, "an average pace"
end

-- per hour: value, low, high (copper)
function RL.GoldPerHour(g, kph)
  kph = kph or RL.GoldKillsPerHour()
  local v = g.ev * kph
  local sd = math.sqrt(kph) * (g.sd or 0)
  return v, math.max(0, v - Z * sd), v + Z * sd
end

-- ===================== Focus (gold or one item) =====================
local FOCUS
function RL.GoldFocusGold()
  return { key = "gold", kind = "gold", title = "Gold spot", lo = -10, hi = 2,
           value = function(id) local g = RL.MobGold(id); return g and g.ev or 0 end }
end
-- the chance per kill of one item from a mob (loot table, your own loot blended in)
function RL.MobItemChance(mob, item, skinOn)
  if skinOn == nil then skinOn = RL.GoldSkinOn() end
  local p = 0
  local d = RL.LootOf(mob)
  if d then
    for _, e in ipairs(d.items) do if e.id == item then p = p + e.p end end
    if skinOn then for _, e in ipairs(d.skin) do if e.id == item then p = p + e.p end end end
  end
  local own = Log()[mob]
  if own and (own.k or 0) > 0 then
    local mine = (own.i[item] or 0) / own.k
    if not d then return mine end
    local w = math.min(1, own.k / BLEND_KILLS)
    p = (1 - w) * p + w * mine
  end
  return p
end
function RL.GoldFocusItem(item)
  item = tonumber(item)
  if not item then return nil end
  return { key = "item:" .. item, kind = "item", item = item, title = RL.LootItemName(item), lo = -60, hi = 2,
           value = function(id) return RL.MobItemChance(id, item) end }
end
function RL.GrindFocus() return FOCUS end
function RL.GoldSetFocus(f)
  FOCUS = f
  local d = DB()
  d.goldFocus = f and (f.kind == "gold" and "gold" or f.item) or nil
  if RL.GrindMapRefresh then RL.GrindMapRefresh(true) end
  if RL.WindowRefresh then RL.WindowRefresh("goldplan") end
end

-- tooltip lines of a spot on the world map
function RL.GoldSpotTip(s, focus)
  local out = {}
  local kph = RL.GoldKillsPerHour()
  out[#out + 1] = RL.GrindSpotText and RL.GrindSpotText(s) or ""
  if focus.kind == "gold" then
    local g = RL.MobGold(s.mob)
    if g then
      local v, lo, hi = RL.GoldPerHour(g, kph)
      out[#out + 1] = ("About %s per kill, %s - %s an hour"):format(RL.FarmMoney(g.ev), RL.FarmMoney(lo), RL.FarmMoney(hi))
    end
  else
    local p = RL.MobItemChance(s.mob, focus.item)
    out[#out + 1] = ("%s: %s per kill, about %d an hour"):format(RL.LootItemName(focus.item), RL.GoldChanceText(p), math.floor(p * kph + 0.5))
  end
  out[#out + 1] = ("About %d of them here"):format(s.n or 0)
  return out
end

function RL.GoldChanceText(p)
  if p >= 1 then return ("%.1f"):format(p) end
  local pct = p * 100
  if pct >= 10 then return ("%d%%"):format(math.floor(pct + 0.5)) end
  return ("%.1f%%"):format(pct)
end

-- ===================== Finding an item =====================
local function Lower(s) return (type(s) == "string") and s:lower() or "" end
function RL.GoldFindItem(q)
  if q == nil then return nil end
  local id = tonumber(q) or (type(q) == "string" and tonumber(q:match("item:(%d+)")))
  if id then return id end
  q = Lower(q):gsub("^%s+", ""):gsub("%s+$", "")
  if q == "" then return nil end
  local names = RL.DATA and RL.DATA.LOOTITEM or {}
  local exact, prefix, part
  for item, d in pairs(names) do
    local n = Lower(d[1])
    if n == q then exact = (not exact or item < exact) and item or exact
    elseif n:sub(1, #q) == q then if not prefix or #names[prefix][1] > #d[1] or (#names[prefix][1] == #d[1] and item < prefix) then prefix = item end
    elseif n:find(q, 1, true) then if not part or #names[part][1] > #d[1] or (#names[part][1] == #d[1] and item < part) then part = item end end
  end
  return exact or prefix or part
end

-- quick picks for your level: cloth, leather when you skin, and gold
function RL.GoldQuickPicks(level)
  level = level or (Readable(UnitLevel and UnitLevel("player")) or 1)
  local cloth = (level < 15 and 2589) or (level < 25 and 2592) or (level < 36 and 4306) or (level < 48 and 4338) or 14047
  local leather = (level < 18 and 2318) or (level < 28 and 2319) or (level < 38 and 4234) or (level < 48 and 4304) or 8170
  local out = { { kind = "gold" }, { kind = "item", item = cloth, count = 20 } }
  if RL.GoldSkinOn() then out[#out + 1] = { kind = "item", item = leather, count = 20 } end
  return out
end

-- ===================== Goal =====================
local function Count(id)
  if C_Item and C_Item.GetItemCount then local ok, n = pcall(C_Item.GetItemCount, id); if ok then return tonumber(Readable(n)) or 0 end end
  if GetItemCount then local ok, n = pcall(GetItemCount, id); if ok then return tonumber(Readable(n)) or 0 end end
  return 0
end
RL.GoldItemCount = Count
local function Now() return (GetTime and GetTime()) or 0 end
function RL.GoldSetGoal(item, need)
  item, need = tonumber(item), tonumber(need)
  local d = DB()
  if not (item and need and need > 0) then d.goldGoal = nil; return end
  d.goldGoal = { id = item, need = need, start = Count(item), at = Now() }
end
function RL.GoldGoal() local g = DB().goldGoal; return type(g) == "table" and g or nil end
-- { have, need, left, perHour, minutes, done }
function RL.GoldGoalState(bestPerHour)
  local g = RL.GoldGoal()
  if not g then return nil end
  local have = Count(g.id)
  local st = { id = g.id, have = have, need = g.need, left = math.max(0, g.need - have), done = have >= g.need }
  local gained, t = have - (g.start or 0), Now() - (g.at or Now())
  if gained > 0 and t >= 120 then st.perHour, st.pace = gained / t * 3600, "your pace"
  elseif bestPerHour and bestPerHour > 0 then st.perHour, st.pace = bestPerHour, "the best spot" end
  if st.perHour and st.perHour > 0 then st.minutes = math.ceil(st.left / st.perHour * 60) end
  return st
end
local announced
function RL.GoldCheckGoal()
  local st = RL.GoldGoalState()
  if st and st.done and announced ~= st.id .. ":" .. st.need then
    announced = st.id .. ":" .. st.need
    if RL.Print then RL.Print(("Farm goal reached: %d %s."):format(st.need, RL.LootItemName(st.id))) end
  end
end

-- ===================== The planner window =====================
local function Hours(min)
  if not min then return "?" end
  if min < 60 then return min .. " min" end
  return ("%dh %02d"):format(math.floor(min / 60), min % 60)
end
local function Pick(p)
  if p.kind == "gold" then RL.GoldSetFocus(RL.GoldFocusGold()); RL.GoldSetGoal(nil)
  else RL.GoldSetFocus(RL.GoldFocusItem(p.item)); RL.GoldSetGoal(p.item, p.count) end
end
RL.GoldPick = Pick

local function SpotLine(s, focus, kph)
  local where = ("|cff9d9d9d(%d, %d)|r"):format(math.floor(s.x), math.floor(s.y))
  local right, tip
  local val
  if focus.kind == "gold" then
    local g = RL.MobGold(s.mob)
    if not g then return nil end
    local v, lo, hi = RL.GoldPerHour(g, kph)
    val = v
    right = RL.FarmMoney(v) .. "|cff9d9d9d/h|r"
    local parts = { ("%s - %s an hour at %d kills/h."):format(RL.FarmMoney(lo), RL.FarmMoney(hi), math.floor(kph + 0.5)) }
    parts[#parts + 1] = ("Per kill: coin %s, junk %s, goods %s%s."):format(RL.FarmMoney(g.coin), RL.FarmMoney(g.junk), RL.FarmMoney(g.items),
      g.skin > 0 and (", skinning " .. RL.FarmMoney(g.skin)) or "")
    for i = 1, math.min(3, #g.top) do
      local t = g.top[i]
      parts[#parts + 1] = ("%s %s"):format(RL.LootItemName(t.id), RL.GoldChanceText(t.p))
    end
    if g.gp > 0 or g.bp > 0 then
      local b = {}
      if g.gp > 0 then b[#b + 1] = ("a green every ~%d kills (%s at a vendor)"):format(math.max(1, math.floor(1 / g.gp + 0.5)), RL.FarmMoney(g.gv)) end
      if g.bp > 0 then b[#b + 1] = ("a blue every ~%d kills"):format(math.max(1, math.floor(1 / g.bp + 0.5))) end
      parts[#parts + 1] = "Bonus chances, not counted above: " .. table.concat(b, ", ") .. "."
    end
    parts[#parts + 1] = (g.src == "data" and "From the game's loot tables at today's prices."
      or (g.src == "mixed" and ("Loot tables blended with your own loot (%d kills)."):format(g.kills))
      or ("From your own loot (%d kills)."):format(g.kills))
    tip = table.concat(parts, " ")
  else
    local p = RL.MobItemChance(s.mob, focus.item)
    if p <= 0 then return nil end
    val = p * kph
    right = ("|cffffffff~%d|r|cff9d9d9d/h|r"):format(math.floor(p * kph + 0.5))
    tip = ("%s per kill. About %d of them here. Click: arrow there."):format(RL.GoldChanceText(p), s.n or 0)
  end
  return {
    val = val, map = s.map,
    text = ("  %s %s"):format(RL.GrindSpotText and RL.GrindSpotText(s) or "?", where), right = right, tip = tip,
    onClick = function() if RL.GoToPoint then RL.GoToPoint(s.map, s.x, s.y, "Farm: " .. (RL.GrindMobName and RL.GrindMobName(s.mob) or "")) end end,
  }
end

function RL.GoldPlanLines()
  local lines = {}
  local focus = FOCUS
  local kph, pace = RL.GoldKillsPerHour()
  local spots = focus and (RL.GrindNear and RL.GrindNear(12, focus)) or {}
  -- each spot's line and its value an hour; your zone first, then the best value first
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local entries = {}
  for _, sp in ipairs(spots) do
    local l = SpotLine(sp, focus, kph)
    if l then entries[#entries + 1] = l end
  end
  table.sort(entries, function(a, b)
    if (a.map == here) ~= (b.map == here) then return a.map == here end
    if a.map ~= b.map then return a.map < b.map end
    return a.val > b.val
  end)
  local best
  if focus and focus.kind == "item" then for _, e in ipairs(entries) do best = math.max(best or 0, e.val) end end
  local st = RL.GoldGoalState(best)
  if st then
    local name = RL.LootItemName(st.id)
    if st.done then lines[#lines + 1] = { text = ("|cff40ff40Goal reached: %d / %d %s|r"):format(st.have, st.need, name) }
    else
      lines[#lines + 1] = { text = ("|cffffd100Goal: %d / %d %s|r"):format(st.have, st.need, name),
        right = st.minutes and ("|cff9d9d9dabout %s|r"):format(Hours(st.minutes)) or "",
        tip = st.pace and ("Time left at %s (%d an hour)."):format(st.pace, math.floor(st.perHour + 0.5)) or nil }
    end
  end
  lines[#lines + 1] = { text = "|cffffd100Quick picks|r |cff9d9d9d(click one)|r" }
  for _, p in ipairs(RL.GoldQuickPicks()) do
    local on = focus and ((p.kind == "gold" and focus.kind == "gold") or (p.item and focus.item == p.item))
    local label = p.kind == "gold" and "Gold: the best spots" or ("%d %s"):format(p.count, RL.LootItemName(p.item))
    lines[#lines + 1] = { text = (on and "  |cff40ff40> " or "  |cffffffff") .. label .. "|r", onClick = function() Pick(p) end }
  end
  lines[#lines + 1] = { text = "|cff9d9d9dAnything else: /rlite want ITEM [count], e.g. /rlite want silk cloth 40|r" }
  if focus then
    lines[#lines + 1] = { text = " " }
    lines[#lines + 1] = { text = ("|cffffd100%s|r |cff9d9d9d- best spots near you|r"):format(focus.kind == "gold" and "Gold" or RL.LootItemName(focus.item)) }
    local n, lastMap = 0, nil
    for _, l in ipairs(entries) do
      if n >= 8 then break end
      if l.map ~= lastMap then
        lastMap = l.map
        lines[#lines + 1] = { text = "|cffffa040" .. ((RL.MapName and RL.MapName(l.map)) or ("map " .. tostring(l.map))) .. "|r" }
      end
      lines[#lines + 1] = l; n = n + 1
    end
    if n == 0 then lines[#lines + 1] = { text = "|cff9d9d9d  No mob that drops it is known around your level here.|r" } end
    lines[#lines + 1] = { text = ("|cff9d9d9d%d kills an hour (%s). The world map lights these spots.|r"):format(math.floor(kph + 0.5), pace) }
    lines[#lines + 1] = { text = "  |cffff8080Stop farming this|r", onClick = function() RL.GoldSetFocus(nil); RL.GoldSetGoal(nil) end }
  end
  return lines
end

function RL.GoldPlanOpen()
  if RL.WindowOpen then return RL.WindowOpen("goldplan", "What do you want to farm today?", RL.GoldPlanLines) end
end

-- /rlite want ITEM [count]   /rlite want gold   /rlite want stop
function RL.GoldWantCommand(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "" then return RL.GoldPlanOpen() end
  local low = arg:lower()
  if low == "stop" or low == "clear" or low == "none" then RL.GoldSetFocus(nil); RL.GoldSetGoal(nil); return RL.GoldPlanOpen() end
  if low == "gold" or low == "money" then Pick({ kind = "gold" }); return RL.GoldPlanOpen() end
  local count = tonumber(arg:match("%s(%d+)$")) or tonumber(arg:match("^(%d+)%s"))
  local q = arg:gsub("%s%d+$", ""):gsub("^%d+%s", "")
  local id = RL.GoldFindItem(q)
  if not id then
    if RL.Print then RL.Print(("No mob drop called \"%s\" is known. Try a trade good: cloth, leather, meat, herbs..."):format(q)) end
    return nil
  end
  Pick({ kind = "item", item = id, count = count or 20 })
  return RL.GoldPlanOpen()
end

-- ===================== Events =====================
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "LOOT_OPENED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    local f = RouteLiteDB and RouteLiteDB.goldFocus
    if f == "gold" then FOCUS = RL.GoldFocusGold() elseif tonumber(f) then FOCUS = RL.GoldFocusItem(f) end
  elseif e == "LOOT_OPENED" then
    pcall(RL.GoldLootOpened)
  elseif e == "BAG_UPDATE_DELAYED" then
    if RL.GoldGoal() then
      RL.GoldCheckGoal()
      if RL.WindowRefresh then RL.WindowRefresh("goldplan") end
    end
  end
end)
