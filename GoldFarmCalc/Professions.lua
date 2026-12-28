-- Profession guides (1.8.0): the cheapest way from your skill to 300, worked out from every Forever recipe
-- (Data/Professions.lua, from AtlasLoot Forever) at today's Auctionator prices, a shopping list of what you still need
-- (to chat or as an Auctionator shopping list), the cheapest skill-up beside the game's own profession window,
-- and for Fishing the zones to fish at your skill.
--   Recipe colours: orange (always a point) up to yellow, yellow and green give a point with the chance
--   (grey - skill) / (grey - yellow), grey never. Forever's new recipes only say when they are learned: their yellow and
--   grey are estimates from similar recipes, corrected from what your profession window shows.
--   Fishing: a catch is lost unless skill >= zone base + 95 (chance skill - base + 5 %); a catch gives a point always
--   under 75, then with 2500 / (skill - 50) % (CMaNGOS).
-- The page is in Menu.lua (BUILD.profs); the bench panel and the chat lines live here.
local _, GF = ...

local function D() return GF.DATA or {} end
local function Readable(v) if GF.FarmReadable and not GF.FarmReadable(v) then return nil end; return v end
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

local RANKS = {   -- skill cap, the rank that lifts it, skill and level it needs (glevel: Mining, Herbalism, Skinning)
  { cap = 75, rank = "Journeyman", at = 50, level = 10, glevel = 1 },
  { cap = 150, rank = "Expert", at = 125, level = 20, glevel = 10 },
  { cap = 225, rank = "Artisan", at = 200, level = 35, glevel = 25 },
}
GF.PROF_RANKS = RANKS
local CITY = { [1453] = "Stormwind", [1454] = "Orgrimmar", [1455] = "Ironforge", [1456] = "Thunder Bluff", [1457] = "Darnassus",
  [1458] = "Undercity", [1450] = "Moonglade" }
-- the secondary professions' Expert and Artisan: a book and a quest
local SECONDARY = {
  cooking = { artisan = { { "Dirge Quikcleave", 1446, 52.6, 29.0, "AH" } }, quest = "his quest" },
  firstaid = { artisan = { { "Doctor Gregory Victor", 1417, 73.4, 36.9, "H" }, { "Doctor Gustaf VanHowzen", 1445, 67.8, 49.0, "A" } }, quest = "the Triage quest" },
  fishing = { artisan = { { "Nat Pagle", 1445, 58.6, 60.1, "AH" } }, quest = "his quest" },
}
-- recipes with a cooldown (transmutes, Mooncloth): never in a path
local COOLDOWN = { [11479] = true, [11480] = true, [17187] = true, [17559] = true, [17560] = true, [17561] = true, [17562] = true,
  [17563] = true, [17564] = true, [17565] = true, [17566] = true, [25146] = true, [18560] = true }
local nameIndex = {}
local HYST = 1.2         -- keep the recipe you are on while it costs at most 20 % more a point than the best
local SHOP_STEPS = 3     -- the shopping list covers this many steps from where you are

local function Opt()
  local db = GF.DB()
  if type(db.prof) ~= "table" then db.prof = {} end
  local o = db.prof
  if type(o.known) ~= "table" then o.known = {} end     -- [key] = { [spell] = true }: read from your profession window
  if type(o.seen) ~= "table" then o.seen = {} end       -- [spell] = { yellow, grey } learned from the window's colours
  if o.bench == nil then o.bench = true end             -- the cheapest skill-up beside the profession window
  if o.chat == nil then o.chat = true end               -- a chat line when a step is done or a trainer is needed
  o.view = o.view or "path"
  if o.view == "shop" then o.view = "mat" end              -- 1.11.0: Shopping became Materials
  if o.ownFree == nil then o.ownFree = true end           -- what you gather yourself counts as free
  o.matRange = o.matRange or "next"                       -- Materials for: "step" | "next" (trainer) | "300"
  return o
end
GF.ProfOpt = Opt

function GF.ZoneName(map)
  if CITY[map] then return CITY[map] end
  local n = GF.WhereZoneName and GF.WhereZoneName(map)
  if n and not n:find("^map ") then return n end
  if C_Map and C_Map.GetMapInfo then
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if ok and type(info) == "table" and type(info.name) == "string" then return info.name end
  end
  return n or "?"
end

-- ===== Professions =====
-- the gathering professions and Fishing have no recipes: their "index" is their key (a string)
GF.PROF_FISHING = { "fishing", "Fishing", 356 }
GF.PROF_GATHER = { { "mining", "Mining", 186, "m" }, { "herbalism", "Herbalism", 182, "h" }, { "skinning", "Skinning", 393, "s" } }
local OTHER = { fishing = GF.PROF_FISHING }
for _, g in ipairs(GF.PROF_GATHER) do OTHER[g[1]] = g end
-- index, key, name, skill line
function GF.ProfInfo(i)
  if type(i) == "string" then local g = OTHER[i]; if g then return i, g[1], g[2], g[3] end; return nil end
  local p = D().PROF and D().PROF[i]
  if p then return i, p[1], p[2], p[3] end
end
function GF.ProfIndex(key)
  local k = tostring(key or ""):lower()
  for i, p in ipairs(D().PROF or {}) do if p[1] == k or p[2]:lower() == k then return i end end
  for g, d in pairs(OTHER) do if g == k or d[2]:lower() == k then return g end end
end
-- skill line ID -> key (Mining's line is Mining here, not Smelting)
local BY_LINE = { [171] = "alchemy", [164] = "blacksmithing", [333] = "enchanting", [202] = "engineering", [165] = "leatherworking",
  [197] = "tailoring", [185] = "cooking", [129] = "firstaid", [356] = "fishing", [186] = "mining", [182] = "herbalism", [393] = "skinning" }
function GF.ProfKeyByLine(line) return BY_LINE[tonumber(line) or 0] end
-- the key of a profession name or index
function GF.ProfKey(x)
  local idx = GF.ProfIndex(x) or x
  if type(idx) == "string" then return OTHER[idx] and idx or nil end
  local p = D().PROF and D().PROF[idx]
  return p and p[1]
end
function GF.ProfIsCraft(key) return type(GF.ProfIndex(key)) == "number" end
function GF.ProfGatherKind(key) local g = OTHER[key]; return g and g[4] or nil end

-- Your skills. The game only lists the skill lines under an open header of the character's Skills tab: a closed
-- "Professions" or "Secondary Skills" header hides them. So a closed header is opened for a moment and closed again
-- (at most once every 30 seconds, as that fires SKILL_LINES_CHANGED), and every skill seen, here or in a profession
-- window, is kept for this character: a skill the list does not show is taken from there.
local lastOpen = -1000
local skillsAt, skillsLast     -- the last reading and its frame time (see GF.ProfSkills)
local function Saved()
  local o = GF.DB()
  if type(o.prof) ~= "table" then o.prof = {} end
  if type(o.prof.skills) ~= "table" then o.prof.skills = {} end
  local me = (GF.CharName and GF.CharName()) or "?"
  if type(o.prof.skills[me]) ~= "table" then o.prof.skills[me] = {} end
  return o.prof.skills[me]
end
function GF.ProfSkillSeen(name, rank, max, line)
  local key = GF.ProfKeyByLine(line) or GF.ProfKey(name)
  rank, max = tonumber(rank), tonumber(max)
  if not (key and rank) then return nil end
  local s = Saved()
  skillsAt = nil
  local was = s[key]
  if not max or max < rank then max = (was and was[2] and was[2] >= rank) and was[2] or rank end
  s[key] = { rank, max }
  return key
end
local function ReadLines(out)
  local ok, n = pcall(GetNumSkillLines)
  local closed = {}
  for i = 1, (ok and tonumber(n) or 0) do
    local okI, name, header, expanded, rank, _, _, max = pcall(GetSkillLineInfo, i)
    name = okI and Readable(name)
    if type(name) == "string" then
      if header then
        if not expanded then closed[#closed + 1] = name end
      else
        local key = GF.ProfKey(name)
        if key then out[key] = { tonumber(Readable(rank)) or 0, tonumber(Readable(max)) or 0 } end
      end
    end
  end
  return closed
end
-- Newer clients (the Forever client among them) have no Skills-tab list: GetProfessions gives the (up to 5) profession
-- slots, GetProfessionInfo each one's name, rank, max and skill line ID.
local function ReadProfessions(out)
  if not (GetProfessions and GetProfessionInfo) then return false end
  local ok, a, b, c, d, e = pcall(GetProfessions)
  if not ok then return false end
  for _, idx in pairs({ a, b, c, d, e }) do
    idx = Readable(idx)
    if idx then
      local okI, name, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
      if okI then
        local key = GF.ProfKeyByLine(Readable(line)) or GF.ProfKey(Readable(name))
        if key then out[key] = { tonumber(Readable(rank)) or 0, tonumber(Readable(max)) or 0 } end
      end
    end
  end
  return true
end
GF.ProfSkillSource = "none"
local function OpenClosed(out, closed)
  if not (ExpandSkillHeader and CollapseSkillHeader) or #closed == 0 then return end
  if InCombatLockdown and InCombatLockdown() then return end
  local now = (GetTime and GetTime()) or 0
  if now - lastOpen < 30 then return end
  lastOpen = now
  local want = {}
  for _, n in ipairs(closed) do want[n] = true end
  -- open them from the bottom up (opening one moves the lines under it), read, close them from the bottom up again
  local function Each(fn)
    local ok, n = pcall(GetNumSkillLines)
    for i = (ok and tonumber(n) or 0), 1, -1 do
      local okI, name, header = pcall(GetSkillLineInfo, i)
      if okI and header and want[Readable(name) or ""] then pcall(fn, i) end
    end
  end
  Each(ExpandSkillHeader)
  ReadLines(out)
  Each(CollapseSkillHeader)
end
-- { [key] = { rank, max } } of every profession you have (crafting, gathering, Cooking, First Aid, Fishing).
-- Read once a frame at most (Routes asks for Mining and Herbalism many times while it works out its zones); a skill
-- change or a profession window reads again.
function GF.ProfSkillsDirty() skillsAt = nil end
function GF.ProfSkills()
  local now = GetTime and GetTime() or nil
  if now and skillsAt == now and skillsLast then
    local copy = {}
    for k, v in pairs(skillsLast) do copy[k] = { v[1], v[2] } end
    return copy
  end
  local out = {}
  if GetNumSkillLines and GetSkillLineInfo then
    local closed = ReadLines(out)
    OpenClosed(out, closed)
    GF.ProfSkillSource = "skill list"
  end
  if not next(out) and ReadProfessions(out) then GF.ProfSkillSource = "professions" end
  local s = Saved()
  for k, v in pairs(out) do s[k] = { v[1], v[2] } end
  for k, v in pairs(s) do if not out[k] and type(v) == "table" then out[k] = { v[1], v[2] } end end
  skillsAt, skillsLast = now, {}
  for k, v in pairs(out) do skillsLast[k] = { v[1], v[2] } end
  return out
end
function GF.ProfForget(key) Saved()[key] = nil; skillsAt = nil end

-- ===== Recipes =====
local recipe = setmetatable({}, { __mode = "v" })
-- { spell, prof, made, n, orange, yellow, green, grey, reag = { {id, n} }, pattern, est }
function GF.ProfRecipe(sp)
  sp = tonumber(sp)
  if not sp then return nil end
  local r = recipe[sp]
  if r then return r end
  local d = D().RECIPE and D().RECIPE[sp]
  if not d then return nil end
  r = { spell = sp, prof = d[1], made = d[2] ~= 0 and d[2] or nil, n = d[3], orange = d[4], yellow = d[5], grey = d[6],
        pattern = d[8] ~= 0 and d[8] or nil, est = d[9] == 1, spec = d[10], reag = {} }
  for id, c in tostring(d[7]):gmatch("(%d+):(%d+)") do r.reag[#r.reag + 1] = { tonumber(id), tonumber(c) } end
  -- what your profession window showed corrects the estimates
  local s = Opt().seen[sp]
  if s then
    if s[1] then r.yellow = s[1] end
    if s[2] then r.grey = s[2] end
  end
  if r.yellow < r.orange then r.yellow = r.orange end
  if s and s[2] and r.grey <= r.yellow then r.yellow = math.max(r.orange, r.grey - 10) end   -- grey seen before the guessed yellow
  if r.grey <= r.yellow then r.grey = r.yellow + 1 end
  r.green = math.floor(r.yellow + (r.grey - r.yellow) / 2)
  recipe[sp] = r
  return r
end
function GF.ProfRecipesOf(idx)
  local out = {}
  for sp, d in pairs(D().RECIPE or {}) do if d[1] == idx then out[#out + 1] = sp end end
  table.sort(out)
  return out
end

function GF.ProfItemName(id)
  local n = Readable((GetItemInfo(id)))
  if type(n) == "string" then return n end
  local d = D().RITEM and D().RITEM[id]
  if d then return d[1] end
  return GF.LootItemName and GF.LootItemName(id) or ("item " .. tostring(id))
end
function GF.ProfItemQuality(id)
  local _, _, q = GetItemInfo(id)
  q = tonumber(Readable(q))
  if q then return q end
  local d = D().RITEM and D().RITEM[id]
  return d and d[4] or 1
end

local PREFIX = { "Pattern: ", "Plans: ", "Formula: ", "Recipe: ", "Schematic: ", "Manual: " }
function GF.ProfRecipeName(sp)
  local name
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, sp)
    if ok and type(info) == "table" then name = Readable(info.name) end
  end
  if not name and GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, sp)
    if ok then name = Readable(n) end
  end
  if type(name) == "string" and name ~= "" then return name end
  local r = GF.ProfRecipe(sp)
  if r and r.made then return GF.ProfItemName(r.made) end
  if r and r.pattern then
    local n = GF.ProfItemName(r.pattern)
    for _, p in ipairs(PREFIX) do if n:sub(1, #p) == p then return n:sub(#p + 1) end end
    return n
  end
  return "Recipe " .. tostring(sp)
end

-- the colour at a skill: "orange", "yellow", "green", "grey" (nil: can't make it yet)
function GF.ProfColor(r, skill)
  if skill < r.orange then return nil end
  if skill < r.yellow then return "orange" end
  if skill < r.green then return "yellow" end
  if skill < r.grey then return "green" end
  return "grey"
end
-- the chance that one craft gives a point
function GF.ProfChance(r, skill)
  if skill < r.orange or skill >= r.grey then return 0 end
  if skill < r.yellow then return 1 end
  return math.max(0, math.min(1, (r.grey - skill) / (r.grey - r.yellow)))
end
GF.PROF_COL = { orange = "ff8040", yellow = "ffff00", green = "40c040", grey = "808080" }

-- ===== What you gather yourself =====
-- [item] = "mine" | "herb" | "skin" | "smelt": every item a node, a skinned beast or a smelting recipe (from those
-- and vendor reagents only) gives. Built once.
local ownMap
local function OwnMap()
  if ownMap then return ownMap end
  ownMap = {}
  for _, t in ipairs(D().NODETYPE or {}) do
    local how = t[2] == "m" and "mine" or t[2] == "h" and "herb" or nil
    if how then
      if t[4] then ownMap[t[4]] = ownMap[t[4]] or how end
      for id in tostring(t[6] or ""):gmatch("(%d+):") do id = tonumber(id); ownMap[id] = ownMap[id] or how end
    end
  end
  if GF.SkinRows then
    for item in pairs(D().DROP or {}) do
      for _, e in ipairs((GF.WhereDrops and GF.WhereDrops(item)) or {}) do
        if e.skin then ownMap[item] = ownMap[item] or "skin"; break end
      end
    end
  end
  local smelt = GF.ProfIndex and GF.ProfIndex("smelting")
  for _ = 1, 3 do                  -- bars from bars (Bronze from Copper and Tin)
    for sp, d in pairs(D().RECIPE or {}) do
      if d[1] == smelt and d[2] and d[2] ~= 0 and not ownMap[d[2]] then
        local all, any = true, false
        for id in tostring(d[7]):gmatch("(%d+):") do
          id = tonumber(id)
          local it = D().RITEM and D().RITEM[id]
          if ownMap[id] == "mine" or ownMap[id] == "smelt" then any = true
          elseif not (it and it[2] > 0) then all = false end
        end
        if all and any then ownMap[d[2]] = "smelt" end
      end
    end
  end
  return ownMap
end
local OWN_PROF = { mine = "mining", smelt = "mining", herb = "herbalism", skin = "skinning" }
-- how you get an item yourself, when one of your professions gathers it: "mine" | "herb" | "skin" | "smelt" | nil
function GF.ProfOwnSource(id)
  local how = OwnMap()[tonumber(id) or 0]
  if not how then return nil end
  local skills = GF.ProfSkills and GF.ProfSkills() or {}
  if skills[OWN_PROF[how]] then return how end
end
GF.PROF_OWN_TEXT = { mine = "you mine it", smelt = "you smelt it", herb = "you pick it", skin = "you skin it" }
function GF.ProfOwnClear() ownMap = nil; GF.ProfCacheClear() end

-- ===== Prices =====
-- what one costs to get: a vendor that never runs out, else Auctionator, else a guess (3 x what a vendor pays)
-- copper, and "vendor" | "ah" | "guess" | nil
function GF.ProfBuyPrice(id, real)
  local d = D().RITEM and D().RITEM[id]
  if d and d[2] > 0 then return d[2], "vendor" end
  -- what you gather yourself: next to free (a copper, so the path still prefers fewer of them and a better chance)
  if not real and Opt().ownFree and GF.ProfOwnSource(id) then return 1, "own" end
  if GF.AuctionPrice then
    local ok, ah = pcall(GF.AuctionPrice, nil, id, GF.ProfItemName(id))
    if ok and type(ah) == "number" then return ah, "ah" end
  end
  local sell = d and d[3] or 0
  if sell == 0 then
    local _, _, _, _, _, _, _, _, _, _, s = GetItemInfo(id)
    sell = tonumber(Readable(s)) or 0
  end
  if sell > 0 then return sell * 3, "guess" end
  return nil
end
local function SellPrice(id)
  local d = D().RITEM and D().RITEM[id]
  if d and d[3] > 0 then return d[3] end
  local _, _, _, _, _, _, _, _, _, _, s = GetItemInfo(id)
  return tonumber(Readable(s)) or 0
end
-- one craft: reagents cost, what the result sells back to a vendor, cost after that (never under 5 % of the
-- reagents), and how many reagents have no price at all. real: what you gather yourself at its price too
function GF.ProfCraftCost(r, real)
  local cost, missing = 0, 0
  for _, rc in ipairs(r.reag) do
    local p = GF.ProfBuyPrice(rc[1], real)
    if p then cost = cost + p * rc[2] else missing = missing + 1 end
  end
  local back = r.made and SellPrice(r.made) * (r.n or 1) or 0
  return cost, back, math.max(math.floor(cost * 0.05), cost - back), missing
end

-- ===== Known recipes (read from the profession window) =====
function GF.ProfKnown(key) return Opt().known[key] end
local function Available(r, key)
  if COOLDOWN[r.spell] then return false end    -- once a day or less: no way to level with it
  local known = Opt().known[key]
  if known and known[r.spell] then return true end
  if r.spec then return false end                -- Dragonscale, Armorsmith, Goblin...: only once you know it
  -- the trainer teaches every recipe that has no pattern; Forever's new recipes count once you know them (some come
  -- from quests or drops the data does not say)
  -- (Smelting: every one comes from the Mining trainer, only its colours are estimates)
  if not r.pattern then return not r.est or key == "smelting" end
  -- a pattern a friendly vendor always has counts too (bought on the way)
  return GF.ProfVendorPattern(r) ~= nil
end
local function Side()
  local side = UnitFactionGroup and Readable(UnitFactionGroup("player"))
  return side == "Horde" and "H" or side == "Alliance" and "A" or nil
end
-- the vendors of a pattern, friendly ones first
function GF.ProfPatternVendors(pattern)
  local out, tag = {}, Side()
  for _, v in ipairs((D().RPATTERN and D().RPATTERN[pattern]) or {}) do
    if not tag or tostring(v[9]):find(tag) then table.insert(out, 1, v) else out[#out + 1] = v end
  end
  return out
end
-- a friendly vendor that never runs out of the pattern (and you don't know it yet), or nil
function GF.ProfVendorPattern(r)
  if not r.pattern or COOLDOWN[r.spell] then return nil end
  local known = Opt().known[select(2, GF.ProfInfo(r.prof))]
  if known and known[r.spell] then return nil end
  local tag = Side()
  for _, v in ipairs(GF.ProfPatternVendors(r.pattern)) do
    if v[8] == 0 and v[10] ~= 1 and (not tag or tostring(v[9]):find(tag)) then return v end
  end
end

-- ===== The path to 300 =====
-- steps: { kind = "craft", from, to, spell, crafts, each, cost, missing } and { kind = "train", at, rank, who }
local pathCache, pathAt = {}, 0
function GF.ProfCacheClear() pathCache = {}; nameIndex = {} end
local function Now() return (GetTime and GetTime()) or (time and time()) or 0 end
function GF.ProfPath(idx, from, maxRank, opts)
  opts = opts or {}
  local ck = table.concat({ tostring(idx), tostring(from), tostring(maxRank), opts.all and "a" or "", Opt().ownFree and "o" or "" }, ":")
  if Now() - pathAt > 30 then pathCache = {}; pathAt = Now() end
  if pathCache[ck] then return pathCache[ck] end
  local res = GF.ProfPathBuild(idx, from, maxRank, opts)
  pathCache[ck] = res
  return res
end
function GF.ProfPathBuild(idx, from, maxRank, opts)
  local _, key = GF.ProfInfo(idx)
  if not key then return {} end
  from = math.max(1, tonumber(from) or 1)
  local cands = {}
  for _, sp in ipairs(GF.ProfRecipesOf(idx)) do
    local r = GF.ProfRecipe(sp)
    if r and (opts.all or Available(r, key)) and r.grey > from then
      local _, _, net, missing = GF.ProfCraftCost(r)
      cands[#cands + 1] = { r = r, net = net, missing = missing }
    end
  end
  local per, pick = {}, nil
  for x = from, 299 do
    local best, bestV
    local function V(c)
      local ch = GF.ProfChance(c.r, x)
      if ch <= 0 then return nil end
      return (c.net + c.missing * 1e7) / ch
    end
    for _, c in ipairs(cands) do
      local v = V(c)
      if v and (not bestV or v < bestV or (v == bestV and c.r.spell < best.r.spell)) then best, bestV = c, v end
    end
    if pick then
      local v = V(pick)
      if v and bestV and v <= bestV * HYST then best = pick end
    end
    pick = best
    per[x] = best
  end
  -- runs of the same recipe make the steps; runs under 3 points join the step before when it still works there
  local steps = {}
  local function Run(x, c)
    local n = 0
    for y = x, math.min(299, x + 2) do if per[y] == c then n = n + 1 else break end end
    return n
  end
  for x = from, 299 do
    local c, last = per[x], steps[#steps]
    if c and last and last.c == c then last.to = x + 1
    elseif c and last and last.c and GF.ProfChance(last.c.r, x) > 0 and Run(x, c) < 3 then last.to = x + 1
    elseif c then steps[#steps + 1] = { kind = "craft", c = c, from = x, to = x + 1 }
    elseif last and last.kind == "none" then last.to = x + 1
    else steps[#steps + 1] = { kind = "none", from = x, to = x + 1 } end
  end
  -- caps: a step that crosses 75, 150 or 225 is cut there, with what to train in between
  local out = {}
  local secondary = SECONDARY[key]
  for _, s in ipairs(steps) do
    local a = s.from
    for _, rk in ipairs(RANKS) do
      if rk.cap > a and rk.cap < s.to then
        out[#out + 1] = { kind = s.kind, c = s.c, from = a, to = rk.cap }
        a = rk.cap
      end
    end
    out[#out + 1] = { kind = s.kind, c = s.c, from = a, to = s.to }
  end
  local final = {}
  for _, s in ipairs(out) do
    for _, rk in ipairs(RANKS) do
      if s.from == rk.cap and (maxRank or 0) <= rk.cap then
        final[#final + 1] = { kind = "train", at = rk.cap, rank = rk.rank, need = rk.at, level = rk.level, key = key,
                              secondary = secondary and true or false }
      end
    end
    if s.kind == "craft" then
      local crafts = 0
      for x = s.from, s.to - 1 do crafts = crafts + 1 / GF.ProfChance(s.c.r, x) end
      s.spell, s.crafts, s.each, s.missing = s.c.r.spell, crafts, s.c.net, s.c.missing
      s.cost = math.floor(s.c.net * math.ceil(crafts - 0.001))
    end
    s.c = nil
    final[#final + 1] = s
  end
  -- join "nothing to make" runs into one line
  local joined = {}
  for _, s in ipairs(final) do
    local last = joined[#joined]
    if s.kind == "none" and last and last.kind == "none" then last.to = s.to else joined[#joined + 1] = s end
  end
  return joined
end

-- the step your skill is in (index), from a path
function GF.ProfStepAt(path, skill)
  for i, s in ipairs(path) do
    if s.kind ~= "train" and skill >= s.from and skill < s.to then return i end
  end
end

-- ===== Shopping list =====
local function Count(id)
  if not GetItemCount then return 0 end
  local ok, n = pcall(GetItemCount, id, true)
  return ok and tonumber(Readable(n)) or 0
end
function GF.ProfHave(id) return Count(id) end
-- the reagents of the next steps from the skill: { id, need, have, missing, each, src, total }, total copper
function GF.ProfShopping(path, skill, steps, toSkill)
  steps = steps or SHOP_STEPS
  toSkill = toSkill or 300
  local need, order = {}, {}
  local i, n = GF.ProfStepAt(path, skill) or 1, 0
  while path[i] and n < steps and (path[i].from or path[i].at or 0) < toSkill do
    local s = path[i]
    if s.kind == "craft" then
      n = n + 1
      local r = GF.ProfRecipe(s.spell)
      local from = math.max(s.from, skill)
      local crafts = 0
      for x = from, math.min(s.to, toSkill) - 1 do crafts = crafts + 1 / GF.ProfChance(r, x) end
      crafts = math.ceil(crafts - 0.001)
      for _, rc in ipairs(r.reag) do
        if not need[rc[1]] then need[rc[1]] = 0; order[#order + 1] = rc[1] end
        need[rc[1]] = need[rc[1]] + rc[2] * crafts
      end
    end
    i = i + 1
  end
  local out, total = {}, 0
  for _, id in ipairs(order) do
    local have = Count(id)
    local each, src = GF.ProfBuyPrice(id)
    local missing = math.max(0, need[id] - have)
    local t = (each and src ~= "own") and each * missing or 0
    total = total + t
    out[#out + 1] = { id = id, need = need[id], have = have, missing = missing, each = each, src = src, total = t }
  end
  table.sort(out, function(a, b) if (a.missing > 0) ~= (b.missing > 0) then return a.missing > 0 end; return a.total > b.total end)
  return out, total
end

-- 1.11.0 Materials: the range to buy for, "step" | "next" (to the next trainer) | "300", as a skill and a label
function GF.ProfMatRange(skill, range)
  range = range or Opt().matRange
  if range == "step" then return nil, "this step" end
  if range == "next" then
    for _, rk in ipairs(RANKS) do if rk.cap > skill then return rk.cap, ("to %d"):format(rk.cap) end end
  end
  return 300, "to 300"
end
-- the materials of a profession from your skill: list, total to buy (copper), the range's label
function GF.ProfMaterials(idx, skill, maxRank, range)
  local path = GF.ProfPath(idx, skill, maxRank)
  local to, label = GF.ProfMatRange(skill, range)
  local list, total
  if to then list, total = GF.ProfShopping(path, skill, 999, to) else list, total = GF.ProfShopping(path, skill, 1) end
  return list, total, label, path
end

-- farm a reagent instead: the best place an hour (Where to farm), or nil
function GF.ProfFarmRow(id)
  if not (GF.WhereRows and GF.WhereDrops and GF.WhereDrops(id)) then return nil end
  local rows = GF.WhereRows(id, "hour")
  local r = rows and rows[1]
  if r and r.per and r.per >= 0.5 then r.item = id; return r end
end

-- The shopping list as an Auctionator shopping list (exact names, how many), else in chat. Returns true when
-- Auctionator took it.
function GF.ProfToAuctionator(list, title)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  local items = {}
  for _, e in ipairs(list) do if e.missing > 0 and e.src ~= "vendor" and e.src ~= "own" then items[#items + 1] = e end end
  if #items == 0 then GF.Print("Nothing to buy at the auction house: you have it all, a vendor sells it, or you gather it."); return false end
  if type(api) == "table" and type(api.CreateShoppingList) == "function" and type(api.ConvertToSearchString) == "function" then
    local searches = {}
    for _, e in ipairs(items) do
      local ok, s = pcall(api.ConvertToSearchString, "GoldFarmCalc", { searchString = GF.ProfItemName(e.id), isExact = true, quantity = e.missing })
      if ok and type(s) == "string" then searches[#searches + 1] = s end
    end
    local ok, err = pcall(api.CreateShoppingList, "GoldFarmCalc", title, searches)
    if ok then
      GF.Print(("Auctionator shopping list \"%s\": %d item%s. Open it in Auctionator's Shopping tab at the auction house."):format(title, #searches, #searches == 1 and "" or "s"))
      return true
    end
    GF.Print("Auctionator did not take the list (" .. tostring(err) .. "). Here it is in chat:")
  else
    GF.Print("Auctionator not found. The list to buy:")
  end
  for _, e in ipairs(items) do print(("  %d %s  %s"):format(e.missing, GF.ProfItemName(e.id), e.each and GF.FarmMoney(e.each * e.missing) or "?")) end
  return false
end

-- where a recipe comes from, in words
function GF.ProfSource(r)
  if r.spec and not r.pattern then return "Needs " .. r.spec end
  if not r.pattern then return r.est and "A Forever recipe: where it is taught is not known yet" or "No pattern: taught by a trainer (a few come from quests)" end
  local p = GF.ProfPatternVendors(r.pattern)[1]
  local name = GF.ProfItemName(r.pattern)
  if p and p[1] == "v" then
    local place = (p[3] ~= "" and p[3]) or (p[4] ~= 0 and GF.ZoneName(p[4])) or ""
    return ("%s: %s%s%s, %s%s"):format(name, p[2], place ~= "" and ", " or "", place, p[8] == 1 and "few in stock" or GF.FarmMoney(p[7]),
      p[10] == 1 and " (needs reputation)" or ""), true
  end
  if GF.WhereDrops and GF.WhereDrops(r.pattern) then return name .. ": a drop (Where to farm knows the mobs)", true end
  return name .. ": a drop, quest or reputation", true
end

-- who teaches a rank, in words, friendly ones first
function GF.ProfTrainerText(step)
  local side = UnitFactionGroup and Readable(UnitFactionGroup("player"))
  local tag = side == "Horde" and "H" or side == "Alliance" and "A" or nil
  local function Pick(list)
    for _, t in ipairs(list or {}) do if not tag or t[5]:find(tag) then return ("%s, %s"):format(t[1], GF.ZoneName(t[2])) end end
    local t = list and list[1]
    return t and ("%s, %s"):format(t[1], GF.ZoneName(t[2]))
  end
  local _, _, name, line = GF.ProfInfo(GF.ProfIndex(step.key))
  name = (step.key == "smelting" and "Mining") or name or "Fishing"
  if step.secondary then
    local sec = SECONDARY[step.key]
    if step.rank == "Expert" then
      local b = D().EXPERTBOOK and D().EXPERTBOOK[step.key]
      return ("Expert %s: the book %s (%s)"):format(name, b and GF.ProfItemName(b[1]) or "", b and Pick(b[2]) or "a vendor")
    elseif step.rank == "Artisan" then
      return ("Artisan %s: %s from %s"):format(name, sec.quest, Pick(sec.artisan) or "?")
    end
    return ("Journeyman %s at a %s trainer"):format(name, name)
  end
  if step.rank == "Artisan" then
    local who = Pick(D().ARTISAN and D().ARTISAN[line])
    return ("Artisan %s at %s"):format(name, who or "an Artisan trainer")
  end
  return ("%s %s at any %s trainer"):format(step.rank, name, name)
end
-- 1.12.0 (Jacob: "pin vendor for those books on maps"): the NPC a trainer line names, as a map pin, or nil
-- (Journeyman and Expert at "any trainer" have none). Friendly first, like the text.
--   { name, map, x, y, item (the book), icon, what (a tooltip line), key, cap (gone once your max skill passes it) }
local function Friendly(list)
  local tag = Side and Side() or nil
  for _, t in ipairs(list or {}) do if not tag or tostring(t[5]):find(tag) then return t end end
  return list and list[1]
end
function GF.ProfTrainerNpc(step)
  if not step then return nil end
  local _, _, name, line = GF.ProfInfo(GF.ProfIndex(step.key))
  name = (step.key == "smelting" and "Mining") or name or "Fishing"
  local key = step.key == "smelting" and "mining" or step.key
  local t, item, what, icon
  if step.secondary and step.rank == "Expert" then
    local b = D().EXPERTBOOK and D().EXPERTBOOK[step.key]
    t = b and Friendly(b[2]); item = b and b[1]
    what = item and ("Sells %s"):format(GF.ProfItemName(item))
  elseif step.secondary and step.rank == "Artisan" then
    local sec = SECONDARY[step.key]
    t = sec and Friendly(sec.artisan)
    what = ("Artisan %s: %s"):format(name, sec and sec.quest or "a quest"); icon = "Interface\\GossipFrame\\AvailableQuestIcon"
  elseif step.rank == "Artisan" then
    t = Friendly(D().ARTISAN and D().ARTISAN[line])
    what = ("Teaches Artisan %s"):format(name); icon = "Interface\\GossipFrame\\TrainerGossipIcon"
  end
  if not (t and t[2] and t[3] and t[4]) then return nil end
  return { name = t[1], map = t[2], x = t[3], y = t[4], item = item, icon = icon, what = what, key = key, cap = step.at,
    from = name .. " path" }
end
-- the vendor of a recipe's plans (GF.ProfVendorPattern's row) as a map pin, or nil when the data has no place
function GF.ProfPatternNpc(v, r)
  if not (v and r and tonumber(v[4]) and v[4] ~= 0 and tonumber(v[5]) and tonumber(v[6])) then return nil end
  local _, key, name = GF.ProfInfo(r.prof)
  return { name = v[2], map = v[4], x = v[5], y = v[6], item = r.pattern, what = ("Sells %s"):format(GF.ProfItemName(r.pattern)),
    key = key, spell = r.spell, from = (name or "Profession") .. " path" }
end

-- the same, short, in two parts for table cells: "Train Expert", "any trainer" / "Train Artisan", "Ironforge" /
-- "Expert book", "Tanaris" / "Artisan quest", "Dustwallow Marsh"
function GF.ProfTrainerShort(step)
  local side = UnitFactionGroup and Readable(UnitFactionGroup("player"))
  local tag = side == "Horde" and "H" or side == "Alliance" and "A" or nil
  local function Where(list)
    for _, t in ipairs(list or {}) do if not tag or t[5]:find(tag) then return GF.ZoneName(t[2]) end end
    return list and list[1] and GF.ZoneName(list[1][2]) or nil
  end
  local _, _, _, line = GF.ProfInfo(GF.ProfIndex(step.key))
  if step.secondary then
    if step.rank == "Expert" then
      local b = D().EXPERTBOOK and D().EXPERTBOOK[step.key]
      return "Expert book", (b and Where(b[2]) or "a vendor")
    elseif step.rank == "Artisan" then
      local sec = SECONDARY[step.key]
      return "Artisan quest", (sec and Where(sec.artisan) or "?")
    end
  end
  if step.rank == "Artisan" then
    local w = Where(D().ARTISAN and D().ARTISAN[line])
    if w then return "Train Artisan", w end
  end
  return "Train " .. step.rank, "any trainer"
end

-- ===== Fishing =====
function GF.FishSkillChance(skill)
  if skill < 75 then return 1 end
  return math.min(1, 25 / math.max(1, skill - 50))
end
-- zones: { map, zone, base, catch (0-1), value (copper a catch), best item }, the ones you lose none in first,
-- then by value a catch
function GF.FishZones(skill)
  local out = {}
  for map, d in pairs(D().FISHZONE or {}) do
    local catch = math.max(0, math.min(1, (skill - d[2] + 5) / 100))
    if catch > 0 then
      local value, best, bestV = 0, nil, -1
      for id, per in tostring(d[3]):gmatch("(%d+):(%d+)") do
        id, per = tonumber(id), tonumber(per) / 1000
        local p = GF.WhereItemValue and GF.WhereItemValue(id) or 0
        value = value + p * per
        if per > bestV then best, bestV = id, per end
      end
      out[#out + 1] = { map = map, zone = GF.ZoneName(map), base = d[2], catch = catch, value = value * catch, best = best }
    end
  end
  table.sort(out, function(a, b)
    if (a.catch >= 1) ~= (b.catch >= 1) then return a.catch >= 1 end
    if a.catch < 1 and a.catch ~= b.catch then return a.catch > b.catch end
    if a.value ~= b.value then return a.value > b.value end
    return a.map < b.map
  end)
  return out
end
-- the fishing ranks as path lines
function GF.FishTrainSteps(skill, maxRank)
  local out = {}
  for _, rk in ipairs(RANKS) do
    if (maxRank or 0) <= rk.cap and rk.cap + 75 > skill then
      out[#out + 1] = { kind = "train", at = rk.cap, rank = rk.rank, need = rk.at, level = rk.level, key = "fishing", secondary = true }
    end
  end
  return out
end

-- ===== The profession window: what you know, its colours, the cheapest skill-up =====
local function WindowAPI()
  if CraftFrame and CraftFrame.IsShown and CraftFrame:IsShown() and GetNumCrafts then
    return { n = GetNumCrafts, info = function(i) local name, _, kind, avail = GetCraftInfo(i); return name, kind, avail end,
             line = function() if GetCraftDisplaySkillLine then return GetCraftDisplaySkillLine() end end,
             select = function(i) if CraftFrame_SetSelection then CraftFrame_SetSelection(i) end; if CraftFrame_Update then CraftFrame_Update() end end,
             frame = CraftFrame }
  end
  -- newer clients: the Professions window (C_TradeSkillUI), recipes by their ID (the spell that makes them)
  if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo and not GetNumTradeSkills then
    local ids
    local DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }
    local function IDs()
      if not ids then local ok, t = pcall(C_TradeSkillUI.GetAllRecipeIDs); ids = ok and type(t) == "table" and t or {} end
      return ids
    end
    return { n = function() return #IDs() end,
             info = function(i)
               local ok, r = pcall(C_TradeSkillUI.GetRecipeInfo, IDs()[i])
               if not (ok and type(r) == "table") then return nil end
               if r.learned == false then return nil end
               local d = Readable(r.relativeDifficulty)
               return r.name, DIFF[d] or (type(d) == "string" and d) or nil, r.numAvailable, r.recipeID or IDs()[i]
             end,
             line = function()
               local f = C_TradeSkillUI.GetBaseProfessionInfo or C_TradeSkillUI.GetChildProfessionInfo
               local ok, p = pcall(f)
               if ok and type(p) == "table" then return p.professionName, p.skillLevel, p.maxSkillLevel, p.professionID end
             end,
             select = function(i) local id = IDs()[i]; if C_TradeSkillUI.OpenRecipe then pcall(C_TradeSkillUI.OpenRecipe, id) end end,
             id = function(i) return IDs()[i] end,
             frame = (ProfessionsFrame and ProfessionsFrame.IsShown and ProfessionsFrame:IsShown() and ProfessionsFrame) or TradeSkillFrame }
  end
  if GetNumTradeSkills then
    return { n = GetNumTradeSkills, info = function(i) local name, kind, avail = GetTradeSkillInfo(i); return name, kind, avail end,
             line = function() if GetTradeSkillLine then return GetTradeSkillLine() end end,
             select = function(i)
               if TradeSkillFrame_SetSelection then TradeSkillFrame_SetSelection(i) elseif SelectTradeSkill then SelectTradeSkill(i) end
               if TradeSkillFrame_Update then TradeSkillFrame_Update() end end,
             frame = TradeSkillFrame }
  end
end
local function SpellByName(idx, name)
  local t = nameIndex[idx]
  if not t then
    t = {}
    for _, sp in ipairs(GF.ProfRecipesOf(idx)) do
      local n = GF.ProfRecipeName(sp)
      if n then t[n:lower()] = t[n:lower()] or sp end
      local r = GF.ProfRecipe(sp)
      if r and r.made then local m = GF.ProfItemName(r.made):lower(); t[m] = t[m] or sp end
    end
    nameIndex[idx] = t
  end
  return type(name) == "string" and t[name:lower()] or nil
end
GF.ProfSpellByName = SpellByName
local KIND = { optimal = "orange", medium = "yellow", easy = "green", trivial = "grey" }

-- reads the open window: which profession, its skill, the recipes in it {spell, name, index, color, avail}
function GF.ProfScan()
  local api = WindowAPI()
  if not api then return nil end
  local okL, lname, rank, lmax, lline = pcall(api.line)
  lname, rank = okL and Readable(lname), okL and tonumber(Readable(rank))
  -- the window shows your skill: kept, in case the Skills tab does not list it
  if lname or lline then GF.ProfSkillSeen(lname, rank, okL and tonumber(Readable(lmax)), okL and Readable(lline)) end
  local idx = lname and GF.ProfIndex(lname)
  if not idx and okL then idx = GF.ProfIndex(GF.ProfKeyByLine(Readable(lline)) or "") end
  if idx == "mining" then idx = GF.ProfIndex("smelting") end     -- Mining's window is Smelting
  if type(idx) ~= "number" then return nil end
  local _, key = GF.ProfInfo(idx)
  local o = Opt()
  o.known[key] = o.known[key] or {}
  local list = {}
  local okN, n = pcall(api.n)
  for i = 1, (okN and tonumber(n) or 0) do
    local ok, name, kind, avail, rid = pcall(api.info, i)
    name, kind = ok and Readable(name), ok and Readable(kind)
    if type(name) == "string" and kind ~= "header" then
      rid = ok and tonumber(Readable(rid))
      local sp = (rid and D().RECIPE and D().RECIPE[rid] and rid) or SpellByName(idx, name)
      if sp then
        if not o.known[key][sp] then o.known[key][sp] = true; pathCache = {} end
        local col = KIND[kind]
        list[#list + 1] = { spell = sp, name = name, index = i, color = col, avail = tonumber(Readable(avail)) or 0 }
        -- the colour the game shows corrects the recipe's limits (estimates first of all)
        local r = GF.ProfRecipe(sp)
        if r and rank and col then
          local s = o.seen[sp] or {}
          if col == "orange" and r.yellow <= rank then s[1] = rank + 1
          elseif (col == "yellow" or col == "green") and r.yellow > rank then s[1] = rank
          end
          if col ~= "grey" and r.grey <= rank then s[2] = rank + 1
          elseif col == "grey" and r.grey > rank then s[2] = rank end
          if s[1] or s[2] then o.seen[sp] = s; recipe[sp] = nil; pathCache = {} end
        end
      end
    end
  end
  return { idx = idx, key = key, skill = rank or 0, list = list, api = api }
end

-- what one point costs at the bench (1.11.1): every material at its price (what you gather too: you could sell it),
-- less what the result sells to a vendor, divided by the chance. Under 0: the craft pays. Not floored, so recipes can
-- be compared; the path keeps its own count (Menu > Professions > Options: what you gather counts as free).
function GF.ProfPointCost(r, ch)
  local cost, back, _, missing = GF.ProfCraftCost(r, true)
  return (cost - back) / ch, cost, back, missing
end
-- the recipes you know at the bench, cheapest a point first: { spell, name, index, color, chance, perPoint, missing }
function GF.ProfBench(scan)
  local out = {}
  for _, e in ipairs(scan and scan.list or {}) do
    local r = GF.ProfRecipe(e.spell)
    if r and e.color ~= "grey" then
      local ch = (e.color == "orange") and 1 or GF.ProfChance(r, scan.skill)
      if e.color and e.color ~= "orange" and ch >= 1 then ch = 0.95 end
      if ch > 0 then
        local pp, cost, back, missing = GF.ProfPointCost(r, ch)
        out[#out + 1] = { spell = e.spell, name = e.name, index = e.index, color = e.color or GF.ProfColor(r, scan.skill),
                          chance = ch, perPoint = pp, cost = cost, back = back, missing = missing, avail = e.avail }
      end
    end
  end
  table.sort(out, function(a, b)
    if (a.missing > 0) ~= (b.missing > 0) then return a.missing == 0 end
    if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end
    return a.spell < b.spell
  end)
  return out
end

-- ===== The bench panel (beside the game's profession window, which it never changes) =====
local bench
local BROWS0, BW0 = 6, 250
local BROWS = BROWS0
local BH0 = 40 + BROWS0 * 15 + 42      -- 1.10.1: room for the note line above "Select it"
local BenchFill
local BGROW = 0           -- letters more a recipe name may have on a wider panel (1.10.0)
-- lays the rows out for the panel's size: taller = more recipes, wider = longer names (corner grip, 1.10.0)
local function BenchLayout(w, h)
  w, h = math.max(BW0, w or BW0), math.max(BH0, h or BH0)
  BROWS = BROWS0 + math.floor((h - BH0) / 15)
  BGROW = math.floor((w - BW0) / 6)
  bench.head:SetWidth(w - 110); bench.headCh:SetPoint("TOPLEFT", w - 106, -24); bench.headPp:SetPoint("TOPLEFT", w - 68, -24)
  for i = 1, math.max(BROWS, #bench.rows) do
    local b = bench.rows[i]
    if not b and i <= BROWS then
      b = CreateFrame("Button", nil, bench)
      b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 0.82, 0, 0.12); b.hl:Hide()
      b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
      b.ch = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.ch:SetWidth(36); b.ch:SetJustifyH("RIGHT")
      b.pp = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.pp:SetWidth(54); b.pp:SetJustifyH("RIGHT")
      b:SetScript("OnClick", function(self) if self.e then bench.sel = self.e.spell; GF.BenchRefresh() end end)
      b:SetScript("OnEnter", function(self) if self.e and GF.ProfRecipeTip then GF.ProfRecipeTip(self, self.e.spell, bench.scan and bench.scan.skill, self.e) end end)
      b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      bench.rows[i] = b
    end
    if b then
      b:SetSize(w - 12, 15); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 6, -38 - (i - 1) * 15)
      b.name:ClearAllPoints(); b.name:SetPoint("LEFT", 2, 0); b.name:SetWidth(w - 110)
      b.ch:ClearAllPoints(); b.ch:SetPoint("LEFT", w - 106, 0)
      b.pp:ClearAllPoints(); b.pp:SetPoint("LEFT", w - 68, 0)
      if i > BROWS then b:Hide(); b.e = nil end
    end
  end
  bench.note:ClearAllPoints(); bench.note:SetPoint("TOPLEFT", 8, -40 - BROWS * 15); bench.note:SetWidth(w - 16)
  if bench.list then BenchFill() end
end
local function BenchBuild()
  bench = CreateFrame("Frame", "GoldFarmCalcBench", UIParent, "BackdropTemplate")
  bench:SetSize(BW0, BH0)
  bench:SetFrameStrata("HIGH")
  GF.Style(bench, 0.95)
  bench.title = bench:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  bench.title:SetPoint("TOPLEFT", 8, -7); bench.title:SetText("Cheapest skill-up")
  local function Head(x, w, text, justify)
    local fs = bench:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", x, -24); fs:SetWidth(w); fs:SetJustifyH(justify); fs:SetText("|cff9d9d9d" .. text .. "|r")
    return fs
  end
  bench.head = Head(8, 140, "Recipe", "LEFT")
  bench.headCh = Head(144, 42, "Chance", "RIGHT")
  bench.headPp = Head(182, 60, "Per point", "RIGHT")
  -- 1.11.1: what the columns mean, on the headers
  local function HeadTip(fs, title, text)
    local h = CreateFrame("Frame", nil, bench)
    h:SetAllPoints(fs); h:EnableMouse(true)
    GF.AddTooltip(h, title, text)
    return h
  end
  bench.tipCh = HeadTip(bench.headCh, "Chance", "The chance that one craft gives a skill point. Orange: always.")
  bench.tipPp = HeadTip(bench.headPp, "Per point", "What one skill point costs you: the materials at their price (Auctionator, or the "
    .. "vendor's), the ones you gather too, less what the item sells to a vendor, divided by the chance. "
    .. "|cff40c040+ green|r: selling the item to a vendor pays more than the materials. Point at a recipe for the sum.")
  bench.rows = {}
  bench.note = bench:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bench.note:SetJustifyH("LEFT"); bench.note:SetWordWrap(false)
  BenchLayout(BW0, BH0)
  bench.selBtn = CreateFrame("Button", nil, bench, "UIPanelButtonTemplate")
  bench.selBtn:SetSize(90, 18); bench.selBtn:SetPoint("BOTTOMLEFT", 6, 6); bench.selBtn:SetText("Select it")
  bench.selBtn:SetScript("OnClick", function() GF.BenchSelect() end)
  GF.AddTooltip(bench.selBtn, "Select it", "Picks the recipe in the game's profession window. Craft it with the game's own button.")
  -- 1.11.0 (Jacob): the shopping list straight to Auctionator, from the profession window
  bench.ahBtn = CreateFrame("Button", nil, bench, "UIPanelButtonTemplate")
  bench.ahBtn:SetSize(112, 18); bench.ahBtn:SetPoint("BOTTOMLEFT", 100, 6); bench.ahBtn:SetText("To Auctionator")
  bench.ahBtn:SetScript("OnClick", function() GF.BenchToAuctionator() end)
  GF.AddTooltip(bench.ahBtn, "To Auctionator", "The materials you're missing for the path (bags and bank counted) as an Auctionator shopping list. "
    .. "The range is the one picked in Menu > Professions > Materials. Vendor items and what you gather yourself are left out.")
  bench.close = CreateFrame("Button", nil, bench, "UIPanelButtonTemplate")
  bench.close:SetSize(18, 18); bench.close:SetPoint("TOPRIGHT", -4, -4); bench.close:SetText("x")
  bench.close:SetScript("OnClick", function() bench.dismissed = true; bench:Hide() end)
  GF.AddTooltip(bench.close, "Close", "Until the profession window opens again. Menu > Professions > Options turns it off.")
  GF.AddResizeGrip(bench, "bench", nil, { w = BW0, h = BH0, cheap = true, apply = BenchLayout })
  bench:Hide()
end
function GF.BenchFrame() return bench end
function GF.BenchToAuctionator()
  local sc = bench and bench.scan
  if not sc then GF.Print("Open your profession window first."); return false end
  local _, _, name = GF.ProfInfo(sc.idx)
  if sc.key == "smelting" then name = "Mining" end
  local s = (GF.ProfSkills() or {})[sc.key == "smelting" and "mining" or sc.key]
  local list, _, lab = GF.ProfMaterials(sc.idx, sc.skill, s and s[2] or 300)
  return GF.ProfToAuctionator(list, ("Gold Farm: %s %d %s"):format(name or "?", sc.skill, lab))
end

-- a row's Per point: ? without a price, green + when the craft pays
function GF.BenchPointText(e)
  if e.missing > 0 then return "|cff9d9d9d?|r" end
  if e.perPoint < 0 then return "|cff40c040+|r" .. GF.FarmMoney(-e.perPoint) end
  return GF.FarmMoney(e.perPoint)
end
-- the rows from the list already read (cheap: also run while the panel is being resized)
BenchFill = function()
  local rows = bench.list or {}
  for i, b in ipairs(bench.rows) do
    local e = i <= BROWS and rows[i] or nil
    b.e = e
    if e then
      b.name:SetText(("|cff%s%s|r"):format(GF.PROF_COL[e.color] or "ffffff", GF.FarmShort and GF.FarmShort(e.name, 24 + BGROW) or e.name))
      b.ch:SetText(e.color == "orange" and "100%" or ("~%d%%"):format(math.floor(e.chance * 100 + 0.5)))
      b.pp:SetText(GF.BenchPointText(e))
      b.hl:SetShown(e.spell == bench.sel); b:Show()
    else b:Hide() end
  end
end

function GF.BenchRefresh()
  if not Opt().bench then if bench then bench:Hide() end; return end
  local scan = GF.ProfScan()
  if not scan then if bench then bench:Hide() end; return end
  if not bench then BenchBuild() end
  if bench.dismissed then return end
  bench.scan = scan
  local rows = GF.ProfBench(scan)
  bench.list = rows
  if not bench.sel or not (function() for _, e in ipairs(rows) do if e.spell == bench.sel then return true end end end)() then
    bench.sel = rows[1] and rows[1].spell
  end
  BenchFill()
  local note
  if #rows == 0 then note = "|cff9d9d9dNo recipe you know gives a point now.|r"
  else
    local path = GF.ProfPath(scan.idx, scan.skill, 300)
    local st = path[GF.ProfStepAt(path, scan.skill) or 0]
    if st and st.spell then
      local same = st.spell == rows[1].spell
      note = ("|cff9d9d9dThe path says|r %s%s"):format(GF.FarmShort and GF.FarmShort(GF.ProfRecipeName(st.spell), 22 + BGROW) or GF.ProfRecipeName(st.spell),
        same and "|cff9d9d9d: also the cheapest.|r" or "")
    end
  end
  bench.note:SetText(note or "")
  local api = scan.api
  local anchor = api and api.frame
  bench:ClearAllPoints()
  if anchor then bench:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -30, -14) else bench:SetPoint("CENTER", UIParent, "CENTER", 300, 0) end
  bench:Show()
end

-- the recipe shown in the game's window now (by spell ID when it can be read, else by list index)
local function ShownRecipe()
  local cp = ProfessionsFrame and ProfessionsFrame.CraftingPage
  local sf = cp and cp.SchematicForm
  if sf and sf.GetRecipeInfo then
    local ok, r = pcall(sf.GetRecipeInfo, sf)
    if ok then return "id", type(r) == "table" and r.recipeID or nil end
  end
  if GetTradeSkillSelectionIndex then local ok, i = pcall(GetTradeSkillSelectionIndex); if ok and i then return "index", i end end
  if GetCraftSelectionIndex then local ok, i = pcall(GetCraftSelectionIndex); if ok and i then return "index", i end end
end
local function Picked(e, spellID)
  local how, v = ShownRecipe()
  if how == "id" then return v == spellID or v == e.spell end
  if how == "index" then return v == e.index end
  return nil                                 -- cannot tell
end
-- the search box of the game's profession window (whichever the client has)
local function SearchBox()
  local cp = ProfessionsFrame and ProfessionsFrame.CraftingPage
  local rl = cp and cp.RecipeList
  return (rl and rl.SearchBox) or rawget(_G, "TradeSkillFrameSearchBox") or (TradeSkillFrame and TradeSkillFrame.SearchBox)
    or rawget(_G, "TradeSearchInputBox")
end

-- 1.10.1: "Select it" did nothing on Forever's profession window. Now every way the clients have is tried in turn,
-- the result is checked, and when nothing worked the recipe's name goes in the window's search box (with a chat line).
function GF.BenchSelect()
  if not (bench and bench.scan and bench.sel) then return end
  local e
  for _, x in ipairs(bench.list or {}) do if x.spell == bench.sel then e = x end end
  if not e then return end
  local api = bench.scan.api or {}
  local id = api.id and api.id(e.index) or e.spell
  local tries = {
    function() if api.select then api.select(e.index) end end,
    function()                                -- the newer Professions window: its list selects a recipe itself
      local rl = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.RecipeList
      if rl and rl.SelectRecipe and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
        local r = C_TradeSkillUI.GetRecipeInfo(id)
        if r then rl:SelectRecipe(r, true) end
      end
    end,
    function() if C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then C_TradeSkillUI.OpenRecipe(id) end end,
    function()
      if TradeSkillFrame_SetSelection then TradeSkillFrame_SetSelection(e.index) end
      if TradeSkillFrame_Update then TradeSkillFrame_Update() end
    end,
  }
  for _, t in ipairs(tries) do
    pcall(t)
    local ok = Picked(e, id)
    if ok == true then return true end
    if ok == nil then return true end         -- the client does not say which is shown: trust the first way
  end
  -- nothing picked it: search for it in the window instead
  local box = SearchBox()
  if box and box.SetText then
    box:SetText(e.name or "")
    if box.GetScript and box:GetScript("OnTextChanged") then pcall(box:GetScript("OnTextChanged"), box, true) end
    GF.Print(("Could not pick %s in the profession window, so it is searched there: click it in the list."):format(e.name or "the recipe"))
  else
    GF.Print(("Could not pick %s in the profession window: look for it in the list."):format(e.name or "the recipe"))
  end
  return false
end

-- ===== A recipe's tooltip =====
function GF.ProfRecipeTip(owner, sp, skill, be)
  if not GameTooltip then return end
  local r = GF.ProfRecipe(sp)
  if not r then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(GF.ProfRecipeName(sp), 1, 0.82, 0)
  GameTooltip:AddLine(("|cffff8040%d|r  |cffffff00%d|r  |cff40c040%d|r  |cff808080%d|r%s"):format(r.orange, r.yellow, r.green, r.grey,
    r.est and "  |cff9d9d9d(about: a Forever recipe)|r" or ""))
  -- from the bench (be = its row): every material at its price, what you gather too, and the sum of Per point
  local cost, back, net, missing = GF.ProfCraftCost(r, be and true or nil)
  for _, rc in ipairs(r.reag) do
    local p, src = GF.ProfBuyPrice(rc[1], be and true or nil)
    local own = GF.ProfOwnSource(rc[1])
    local ownText = own and Opt().ownFree and ("|cffffd100" .. (GF.PROF_OWN_TEXT[own] or "you gather it") .. "|r")
    GameTooltip:AddDoubleLine(("%d %s"):format(rc[2], GF.ProfItemName(rc[1])),
      src == "own" and ownText
      or p and ((ownText and be) and (ownText .. " ") or "") .. (GF.FarmMoney(p * rc[2]) .. (src == "vendor" and " |cff9d9d9dvendor|r" or src == "guess" and " |cff9d9d9d~|r" or "")) or "|cff9d9d9dno price|r", 0.9, 0.9, 0.9, 1, 1, 1)
  end
  GameTooltip:AddDoubleLine("One craft", GF.FarmMoney(cost), 1, 1, 1, 1, 1, 1)
  if back > 0 then GameTooltip:AddDoubleLine("Sells back to a vendor", GF.FarmMoney(back), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6) end
  if r.made then
    local ah = GF.AuctionPrice and GF.AuctionPrice(nil, r.made, GF.ProfItemName(r.made))
    if ah then GameTooltip:AddDoubleLine("Auction price of the result", GF.FarmMoney(ah * (r.n or 1)), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6) end
  end
  if be then
    if be.missing == 0 then
      GameTooltip:AddLine(("At %d: (%s - %s) / %d%% = %s a point"):format(skill or 0, GF.FarmMoney(be.cost), GF.FarmMoney(be.back),
        math.floor(be.chance * 100 + 0.5), GF.BenchPointText(be)), 0.6, 1, 0.6)
    end
  elseif skill then
    local ch = GF.ProfChance(r, skill)
    if ch > 0 then GameTooltip:AddLine(("At %d: %d%% a point, %s a point"):format(skill, math.floor(ch * 100 + 0.5), GF.FarmMoney(net / ch)), 0.6, 1, 0.6) end
  end
  if missing > 0 then GameTooltip:AddLine("Scan the auction house with Auctionator for the missing prices.", 1, 0.6, 0.2, true) end
  GameTooltip:AddLine((GF.ProfSource(r)), 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

-- ===== Step done, trainer needed: one chat line; the farm bar's step line =====
local last = {}
function GF.ProfSkillCheck()
  local skills = GF.ProfSkills()
  for key, s in pairs(skills) do
    local was = last[key]
    last[key] = s[1]
    if was and s[1] > was and Opt().chat and GF.ProfIsCraft(key) then
      local idx = GF.ProfIndex(key)
      local _, _, name = GF.ProfInfo(idx)
      local path = GF.ProfPath(idx, was, s[2])
      local i = GF.ProfStepAt(path, was)
      local st = i and path[i]
      if s[1] >= s[2] and s[2] < 300 then
        local tr
        for _, p in ipairs(path) do if p.kind == "train" then tr = p; break end end
        GF.Print(("%s %d: you can't go higher yet. %s."):format(name, s[1], tr and GF.ProfTrainerText(tr) or "Train the next rank"))
      elseif st and st.kind == "craft" and s[1] >= st.to then
        local nxt = GF.ProfPath(idx, s[1], s[2])
        local n1 = nxt[GF.ProfStepAt(nxt, s[1]) or 0]
        if n1 and n1.spell then
          GF.Print(("%s %d. Next: |cff1eff00%s|r to %d (about %d, %s). /gfc prof"):format(name, s[1], GF.ProfRecipeName(n1.spell), n1.to,
            math.ceil(n1.crafts), GF.FarmMoney(n1.cost)))
        end
      end
      if GF.FarmBarRefresh then GF.FarmBarRefresh() end
      if GF.MenuFrame and GF.MenuFrame() and GF.MenuPage() == "profs" and GF.MenuFrame():IsShown() then GF.MenuFrame().Refresh() end
    end
  end
end

function GF.ProfBarText()
  local o = Opt()
  if not o.bar or not o.barKey then return nil end
  local idx = GF.ProfIndex(o.barKey)
  if type(idx) ~= "number" then return nil end
  local s = GF.ProfSkills()[o.barKey]
  if not s then return nil end
  local path = GF.ProfPath(idx, s[1], s[2])
  local st = path[GF.ProfStepAt(path, s[1]) or 0]
  local _, _, name = GF.ProfInfo(idx)
  if not (st and st.spell) then return ("|cffffd100%s %d|r"):format(name, s[1]) end
  return ("|cffffd100%s %d|r %s |cff9d9d9dto %d|r"):format(name, s[1], GF.FarmShort and GF.FarmShort(GF.ProfRecipeName(st.spell), 18) or GF.ProfRecipeName(st.spell), st.to)
end

function GF.ProfCommand(rest)
  rest = (rest or ""):lower()
  if rest == "bench" then
    local o = Opt(); o.bench = not o.bench
    GF.Print("Cheapest skill-up beside the profession window: " .. (o.bench and "on." or "off."))
    GF.BenchRefresh(); return
  end
  if rest == "skills" then
    local t = {}
    for k, v in pairs(GF.ProfSkills()) do t[#t + 1] = ("%s %d/%d"):format(select(3, GF.ProfInfo(GF.ProfIndex(k))) or k, v[1], v[2]) end
    table.sort(t)
    local api = (GetNumSkillLines and GetSkillLineInfo and "skill list") or (GetProfessions and "GetProfessions") or "no skill API"
    GF.Print((#t > 0 and ("Your professions: " .. table.concat(t, ", ") .. ".")
      or "No profession found. Open one of your profession windows once, then try again.") .. " (read from: " .. api .. ")")
    return
  end
  GF.MenuToggle("profs")
  local key = rest ~= "" and GF.ProfKey(rest)
  if key == "smelting" then key = "mining" end
  if key then Opt().sel = key; Opt().selOther = not GF.ProfSkills()[key]; if GF.MenuFrame() then GF.MenuFrame().Refresh() end end
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e)
  if e == "SKILL_LINES_CHANGED" or e == "CHAT_MSG_SKILL" or e == "PLAYER_LOGIN" then skillsAt = nil end
  if e == "TRADE_SKILL_SHOW" or e == "CRAFT_SHOW" then
    if bench then bench.dismissed = nil end
    if not Opt().bench then pcall(GF.ProfScan) end     -- the skill it shows is kept even with the panel off
    GF.BenchRefresh()
  elseif e == "TRADE_SKILL_UPDATE" or e == "TRADE_SKILL_LIST_UPDATE" or e == "CRAFT_UPDATE" or e == "BAG_UPDATE_DELAYED" then if bench and bench:IsShown() then GF.BenchRefresh() end
  elseif e == "TRADE_SKILL_CLOSE" or e == "CRAFT_CLOSE" then
    if bench then bench:Hide() end
    if (TradeSkillFrame and TradeSkillFrame.IsShown and TradeSkillFrame:IsShown()) or (CraftFrame and CraftFrame.IsShown and CraftFrame:IsShown())
      or (ProfessionsFrame and ProfessionsFrame.IsShown and ProfessionsFrame:IsShown()) then GF.BenchRefresh() end
  elseif e == "SKILL_LINES_CHANGED" or e == "CHAT_MSG_SKILL" then GF.ProfSkillCheck()
  elseif e == "PLAYER_LOGIN" then for k, s in pairs(GF.ProfSkills()) do last[k] = s[1] end
  end
end)
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "CRAFT_UPDATE", "CRAFT_CLOSE",
  "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "PLAYER_LOGIN", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
