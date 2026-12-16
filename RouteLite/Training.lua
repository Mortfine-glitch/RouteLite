-- What to train.
-- 0.37: the trainer lists of every class (WoW Forever) and the weapon masters are built in (Data/Spells.lua, from the
-- MIT-licensed What's Training?): the list is right from level 1, no trainer visit needed. A visit still records the
-- trainer's own prices, which then replace the built-in ones. What follows is how the recorded list worked before:
-- The first time you open your class trainer's window, RouteLite records everything he teaches: the name and rank of each
-- spell, the level it needs, its price and the spell ID. Nothing is hard-coded: Forever changed several levels compared
-- with Classic (Victory Rush at 20, Tactical Mastery for every Warrior...), and the trainer's own list is always right.
-- The recorded list is then used to tell you what to train now, what comes in the next two levels, what it costs, and to
-- say it again at each level-up. Until you have visited a trainer, a Mage gets the verified list from Class_Tips.lua and
-- the other classes a reminder to visit the trainer once.
--
-- The trainer functions used here (GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost,
-- C_TooltipInfo.GetTrainerService) are the ones the Forever client offers to addons; the way they are read was checked
-- against the MIT-licensed addon "What Can I Train" (no code copied).
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

-- Weapon skills are taught by weapon masters, not by the class trainer: listed apart, not counted in "train now".
local WEAPON_SPELLS = {
  [196] = true, [197] = true, [198] = true, [199] = true, [200] = true, [201] = true, [202] = true, [227] = true,
  [264] = true, [266] = true, [1180] = true, [2567] = true, [5009] = true, [5011] = true, [15590] = true,
}
local VALID_STATUS = { available = true, unavailable = true, used = true }
local PROWS = 14

local frame, rows, offset = nil, nil, 0
local view = "spells"            -- "spells" (what to train) or "trainers" (where the trainers are)
local scanQueued = false

-- The recorded list. Reading never creates it; only a scan does (create = true).
local function Rec(create)
  local db = RouteLiteDB
  if not db then return nil end
  if create then
    db.train = db.train or { services = {} }
    db.train.services = db.train.services or {}
  end
  local rec = db.train
  if rec and type(rec.services) == "table" then return rec end
  return nil
end

local function Coins(c)
  c = tonumber(c) or 0
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
  if s > 0 or g > 0 then out[#out + 1] = ("|cffc0c0c0%ds|r"):format(s) end
  out[#out + 1] = ("|cffb87333%dc|r"):format(k)
  return table.concat(out, " ")
end
RL.TrainCoins = Coins

-- ===== Reading the trainer window =====
local function NonEmpty(t) if type(t) == "string" and t ~= "" then return t end end

local function SpellRef(index)
  if not (C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetTrainerService, index)
  if ok and type(data) == "table" and type(data.id) == "number" and data.id > 0 then
    local types = Enum and Enum.TooltipDataType
    if (not types) or data.type == types.Spell then return data.id end
  end
end

-- Profession and pet trainers are not class trainers
local function IsOtherTrainer()
  if IsTradeskillTrainer then
    local ok, v = pcall(IsTradeskillTrainer)
    if ok and v then return true end
  end
  if C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType then
    local ok, t = pcall(C_Trainer.GetTrainerType)
    if ok and (t == Enum.TrainerType.Pet or t == Enum.TrainerType.Tradeskills) then return true end
  end
  return false
end

-- 0.37.7: pet abilities you have learned (Beast Training lists them at the pet trainer; a grimoire's spell is announced
-- in chat with its link). Kept per character.
local function PetLearned()
  if not RouteLiteDB then return {} end
  if type(RouteLiteDB.petLearned) ~= "table" then RouteLiteDB.petLearned = {} end
  return RouteLiteDB.petLearned
end
RL.TrainPetLearned = PetLearned

local function IsPetTrainer()
  if C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType then
    local ok, t = pcall(C_Trainer.GetTrainerType)
    return ok and t == Enum.TrainerType.Pet
  end
  return false
end

function RL.TrainScanPet()
  if not (IsPetTrainer() and GetNumTrainerServices and C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return 0 end
  local okN, n = pcall(GetNumTrainerServices)
  local got, learned = 0, PetLearned()
  for i = 1, (okN and tonumber(n) or 0) do
    local ok, data = pcall(C_TooltipInfo.GetTrainerService, i)
    if ok and type(data) == "table" and type(data.id) == "number" then learned[data.id] = true; got = got + 1 end
  end
  if got > 0 and RL.TrainRefresh then RL.TrainRefresh() end
  return got
end

function RL.TrainScan()
  local rec = Rec(true)
  if not rec then return 0 end
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return 0 end
  if IsPetTrainer() then RL.TrainScanPet(); return 0 end
  if IsOtherTrainer() then return 0 end
  local okN, n = pcall(GetNumTrainerServices)
  n = okN and tonumber(n) or 0
  if n <= 0 then return 0 end

  local added, seen = 0, 0
  for i = 1, n do
    local ok, name, status, _, reqLevel, subText = pcall(GetTrainerServiceInfo, i)
    if ok and NonEmpty(name) and VALID_STATUS[status] then
      seen = seen + 1
      local id = SpellRef(i)
      local sub = NonEmpty(subText)
      local key = id and ("s" .. id) or ("n:" .. name .. ":" .. (sub or ""))
      local okC, cost = pcall(GetTrainerServiceCost, i)
      local svc = rec.services[key]
      if not svc then svc = {}; rec.services[key] = svc; added = added + 1 end
      svc.name, svc.sub, svc.id = name, sub, id
      svc.level = tonumber(reqLevel) or 0
      svc.cost = okC and tonumber(cost) or svc.cost or 0
      svc.weapon = (id and WEAPON_SPELLS[id]) and true or svc.weapon
      if status == "used" then svc.learned = true end
    end
  end
  if seen == 0 then return 0 end
  local npc = UnitName and UnitName("npc") or nil
  rec.trainer, rec.time = npc, (time and time()) or 0
  if added > 0 then
    RL.Print(("Recorded %d spell%s from %s. Open the list with the Spells button."):format(added, added > 1 and "s" or "", npc or "your trainer"))
  end
  if RL.TrainRefresh then RL.TrainRefresh() end
  if RL.Refresh then RL.Refresh() end
  return added
end

local function QueueScan()
  if scanQueued then return end
  scanQueued = true
  C_Timer.After(0.3, function() scanQueued = false; RL.TrainScan() end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("TRAINER_SHOW")
ev:RegisterEvent("TRAINER_UPDATE")
ev:SetScript("OnEvent", function(_, e, msg)
  if e == "CHAT_MSG_SYSTEM" then
    -- "Your pet has learned [Firebolt]" / "You have learned [...]": Forever sends the spell as a link
    if issecretvalue and issecretvalue(msg) then return end
    local id = type(msg) == "string" and tonumber(msg:match("|Hspell:(%d+)"))
    if id and RL.TrainIsPetSpell and RL.TrainIsPetSpell(id) then PetLearned()[id] = true; if RL.TrainRefresh then RL.TrainRefresh() end end
    return
  end
  QueueScan()
end)
pcall(ev.RegisterEvent, ev, "CHAT_MSG_SYSTEM")

-- ===== The recorded list =====
local function Known(svc)
  if svc.learned then return true end
  if svc.id then
    if C_SpellBook and C_SpellBook.IsSpellKnown then
      local ok, v = pcall(C_SpellBook.IsSpellKnown, svc.id)
      if ok and v then return true end
    end
    if IsSpellKnown then
      local ok, v = pcall(IsSpellKnown, svc.id)
      if ok and v then return true end
    end
  end
  return false
end

local function ByLevel(a, b)
  if a.level ~= b.level then return a.level < b.level end
  if a.name ~= b.name then return a.name < b.name end
  return (a.sub or "") < (b.sub or "")
end

-- ===== Built in (0.37): every class's trainer list and the weapon masters, no trainer visit needed =====
-- RL.DATA.SPELLS (Data/Spells.lua) comes from the Forever class files of What's Training? (Sveng, MIT licence).
-- Each row: { id, level, cost, requiredIds, race, requiredTalentId, side }. Names and ranks come from the game.
local WEAPON_NAMES = {
  [196] = "One-Handed Axes", [197] = "Two-Handed Axes", [198] = "One-Handed Maces", [199] = "Two-Handed Maces",
  [200] = "Polearms", [201] = "One-Handed Swords", [202] = "Two-Handed Swords", [227] = "Staves", [264] = "Bows",
  [266] = "Guns", [1180] = "Daggers", [2567] = "Thrown", [5011] = "Crossbows", [15590] = "Fist Weapons",
}
-- the order the weapon masters' list shows them in
local WEAPON_ORDER = { 196, 197, 198, 199, 201, 202, 1180, 15590, 227, 200, 264, 266, 5011, 2567 }
-- who may learn each weapon in Forever (Rogues also get One-Handed Axes, Shamans Two-Handed Axes and Maces)
local WEAPON_CLASSES = {
  [196] = "WARRIOR PALADIN HUNTER SHAMAN ROGUE", [197] = "WARRIOR PALADIN HUNTER SHAMAN",
  [198] = "WARRIOR PALADIN ROGUE PRIEST SHAMAN DRUID", [199] = "WARRIOR PALADIN DRUID SHAMAN",
  [200] = "WARRIOR PALADIN HUNTER DRUID", [201] = "WARRIOR PALADIN HUNTER ROGUE MAGE WARLOCK",
  [202] = "WARRIOR PALADIN HUNTER", [227] = "WARRIOR HUNTER PRIEST SHAMAN DRUID WARLOCK MAGE",
  [264] = "WARRIOR HUNTER ROGUE", [266] = "WARRIOR HUNTER ROGUE",
  [1180] = "WARRIOR HUNTER ROGUE PRIEST SHAMAN DRUID WARLOCK MAGE", [2567] = "WARRIOR HUNTER ROGUE",
  [5011] = "WARRIOR HUNTER ROGUE", [15590] = "WARRIOR HUNTER ROGUE SHAMAN DRUID",
}
local WEAPON_LEVEL = { [200] = 20 }
local WEAPON_COST = { [200] = 10000 }          -- every other weapon skill costs 10 silver
-- the weapon masters: name, side, map, x, y, weapons taught (Stormwind's map in Forever includes the harbour)
local MASTERS = {
  { "Buliwyf Stonehand", "A", 1455, 61.2, 89.5, { 196, 197, 198, 199, 266, 15590 } },
  { "Bixi Wobblebonk", "A", 1455, 62.2, 89.6, { 1180, 2567, 5011 } },
  { "Woo Ping", "A", 1453, 63.9, 69.1, { 200, 201, 202, 227, 1180, 5011 } },
  { "Ilyenia Moonfire", "A", 1457, 57.7, 46.0, { 227, 264, 1180, 2567, 15590 } },
  { "Hanashi", "H", 1454, 81.5, 19.6, { 196, 197, 227, 264, 2567 } },
  { "Sayoc", "H", 1454, 81.7, 19.6, { 196, 197, 227, 264, 1180, 2567, 15590 } },
  { "Ansekhwa", "H", 1456, 40.0, 63.1, { 198, 199, 227, 266 } },
  { "Archibald", "H", 1458, 57.3, 32.8, { 200, 201, 202, 1180, 5011 } },
}
RL.WEAPON_MASTERS = MASTERS

local function MySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return (f == "Alliance" and "A") or (f == "Horde" and "H") or nil
end

-- 0.37.7: your spellbook, read once and again when it changes: the spell IDs in it, and for each spell name the
-- highest rank you have. The game only keeps the highest rank of a spell in the book, so "is rank 1 known?" can say no
-- while rank 6 is there: a rank at or under the one in your book counts as known.
local book                         -- { ids = { [id] = true }, rank = { [name] = highest rank number } } or nil
local function RankNo(sub)
  return type(sub) == "string" and tonumber(sub:match("(%d+)")) or nil
end

local function AddBook(b, id, name, sub)
  if id then b.ids[id] = true end
  if type(name) == "string" and name ~= "" then
    local r = RankNo(sub) or 1
    if (b.rank[name] or 0) < r then b.rank[name] = r end
  end
end

local function ReadBook()
  local b = { ids = {}, rank = {} }
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  -- the new client: C_SpellBook skill lines
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo then
    local okN, n = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    for line = 1, (okN and tonumber(n) or 0) do
      local okL, info = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
      if okL and type(info) == "table" then
        local first = (info.itemIndexOffset or 0) + 1
        for i = first, first + (info.numSpellBookItems or 0) - 1 do
          local okI, it = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
          if okI and type(it) == "table" then
            local id = it.spellID or it.actionID
            local sub = it.subName
            if (not sub or sub == "") and id and GetSpellSubtext then
              local okS, r = pcall(GetSpellSubtext, id); if okS then sub = r end
            end
            AddBook(b, id, it.name, sub)
          end
        end
      end
    end
  end
  -- the older one: spell tabs
  if GetNumSpellTabs and GetSpellTabInfo then
    local okT, tabs = pcall(GetNumSpellTabs)
    for t = 1, (okT and tonumber(tabs) or 0) do
      local okI, _, _, offset, num = pcall(GetSpellTabInfo, t)
      if okI and offset and num then
        for i = offset + 1, offset + num do
          local id
          if GetSpellBookItemInfo then
            local okB, kind, sid = pcall(GetSpellBookItemInfo, i, BOOKTYPE_SPELL or "spell")
            if okB and kind ~= "FLYOUT" then id = sid end
          end
          local name, sub
          if GetSpellBookItemName then
            local okN2, n2, r2 = pcall(GetSpellBookItemName, i, BOOKTYPE_SPELL or "spell")
            if okN2 then name, sub = n2, r2 end
          end
          AddBook(b, id, name, sub)
        end
      end
    end
  end
  return b
end

local function Book()
  if not book then book = ReadBook() end
  return book
end
function RL.TrainBookReset() book = nil end
RL.TrainBook = Book

local bookEv = CreateFrame("Frame")
for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP", "PLAYER_LOGIN" }) do pcall(bookEv.RegisterEvent, bookEv, e) end
bookEv:SetScript("OnEvent", function() book = nil; if RL.TrainRefresh then RL.TrainRefresh() end end)

local function IdKnown(id)
  if Book().ids[id] then return true end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local ok, v = pcall(C_SpellBook.IsSpellKnown, id, bank)
    if ok and v then return true end
  end
  if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local ok, v = pcall(C_SpellBook.IsSpellInSpellBook, id, bank, false)
    if ok and v then return true end
  end
  if IsSpellKnown then
    local ok, v = pcall(IsSpellKnown, id)
    if ok and v then return true end
  end
  if IsPlayerSpell then
    local ok, v = pcall(IsPlayerSpell, id)
    if ok and v then return true end
  end
  return false
end

-- ranks that replace each other in the spellbook: knowing a later rank means the earlier ones are known
local groupOf
local function RankGroups(token)
  groupOf = {}
  local groups = RL.DATA and RL.DATA.SPELL_GROUPS and RL.DATA.SPELL_GROUPS[token]
  for _, g in ipairs(groups or {}) do
    for i, id in ipairs(g) do groupOf[id] = { g, i } end
  end
end

local function BuiltInKnown(id)
  if IdKnown(id) then return true end
  local g = groupOf and groupOf[id]
  if g then
    for i = g[2] + 1, #g[1] do if IdKnown(g[1][i]) then return true end end
  end
  return false
end
RL.TrainKnown = BuiltInKnown

local function SpellName(id)
  local name, sub
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok then name = n end
  end
  if not name and GetSpellInfo then
    local ok, n, r = pcall(GetSpellInfo, id)
    if ok then name = n; sub = r end
  end
  if GetSpellSubtext then
    local ok, r = pcall(GetSpellSubtext, id)
    if ok and type(r) == "string" and r ~= "" then sub = r end
  end
  if type(sub) ~= "string" or sub == "" then sub = nil end
  return name, sub
end

-- this class's trainer list from the built-in data, or nil (no data for the class)
function RL.TrainBuiltIn()
  local _, token = UnitClass("player")
  local data = RL.DATA and RL.DATA.SPELLS and token and RL.DATA.SPELLS[token]
  if type(data) ~= "table" then return nil end
  RankGroups(token)
  local _, _, race = UnitRace("player")
  local side = MySide()
  local list, byName = {}, {}
  for _, r in ipairs(data) do
    local id, level, cost, req, rRace, talent, rSide = r[1], r[2], r[3], r[4], r[5], r[6], r[7]
    if (not rRace or rRace == race) and (not rSide or rSide == side) and (not talent or BuiltInKnown(talent)) then
      local name, sub = SpellName(id)
      list[#list + 1] = { id = id, level = level, cost = cost, req = req, name = name or ("Spell " .. id), sub = sub, builtin = true }
    end
  end
  -- no rank from the game: count the earlier spells of the same name
  table.sort(list, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.id < b.id end)
  -- the rank: the game's own text ("Rank 7") when it has it; otherwise counted along the chain of spells needed first.
  -- Rank 1 is often taught by no trainer (you start with it): a first trained rank that needs a spell not in the list
  -- is rank 2, not rank 1.
  local byId = {}
  for _, svc in ipairs(list) do byId[svc.id] = svc; byName[svc.name] = (byName[svc.name] or 0) + 1 end
  local function ChainRank(svc, depth)
    if depth > 30 then return 1 end
    for _, r in ipairs(svc.req or {}) do
      local prev = byId[r]
      if prev and prev.name == svc.name then return ChainRank(prev, depth + 1) + 1 end
    end
    if svc.req and #svc.req > 0 and byName[svc.name] then
      for _, r in ipairs(svc.req) do if not byId[r] then return 2 end end     -- the rank before it is not taught
    end
    return 1
  end
  for _, svc in ipairs(list) do
    svc.realRank = RankNo(svc.sub)                 -- the game's own rank, when it gave one
    svc.rankNo = svc.realRank or ChainRank(svc, 0)
    if not svc.sub and (byName[svc.name] > 1 or svc.rankNo > 1) then svc.sub = "Rank " .. svc.rankNo end
  end
  return list
end

-- the weapon skills your class can learn: { id, name, level, cost, known, masters = { master rows of your side } }
function RL.TrainWeapons()
  local _, token = UnitClass("player")
  local side = MySide()
  local out = {}
  if not token then return out end
  for _, id in ipairs(WEAPON_ORDER) do
    if (" " .. WEAPON_CLASSES[id] .. " "):find(" " .. token .. " ", 1, true) then
      local masters = {}
      for _, m in ipairs(MASTERS) do
        if m[2] == side then
          for _, w in ipairs(m[6]) do if w == id then masters[#masters + 1] = m end end
        end
      end
      local name = SpellName(id)
      out[#out + 1] = { id = id, name = name or WEAPON_NAMES[id], level = WEAPON_LEVEL[id] or 1,
        cost = WEAPON_COST[id] or 1000, known = IdKnown(id), masters = masters, weapon = true }
    end
  end
  return out
end

-- the master to go to for a weapon: one in the city you are in, else the first one
function RL.TrainWeaponMaster(w)
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _, m in ipairs(w.masters or {}) do if m[3] == here then return m end end
  return w.masters and w.masters[1]
end

-- short, for one line of the window: the master you would go to, his city, and how many other masters teach it
function RL.TrainWeaponShort(w)
  local m = RL.TrainWeaponMaster(w)
  if not m then return "no weapon master for your side" end
  local city = (RL.MapName and RL.MapName(m[3])) or tostring(m[3])
  city = city:gsub(" City$", "")
  local more = #(w.masters or {}) - 1
  return m[1] .. ", " .. city .. (more > 0 and (" +" .. more) or "")
end

function RL.TrainWeaponWhere(w)
  local cities, seen = {}, {}
  for _, m in ipairs(w.masters or {}) do
    local city = (RL.MapName and RL.MapName(m[3])) or tostring(m[3])
    if not seen[city] then seen[city] = {}; cities[#cities + 1] = city end
    table.insert(seen[city], m[1])
  end
  local parts = {}
  for _, c in ipairs(cities) do parts[#parts + 1] = c .. " (" .. table.concat(seen[c], ", ") .. ")" end
  if #parts == 0 then return "no weapon master for your side" end
  return table.concat(parts, " or ")
end

local SvcKnown

-- 0.37.7: a mage's city teleports and portals, in a section of their own
local TELEPORTS = { [3561] = true, [3562] = true, [3563] = true, [3565] = true, [3566] = true, [3567] = true }
local PORTALS = { [10059] = true, [11416] = true, [11417] = true, [11418] = true, [11419] = true, [11420] = true }
local function TravelKind(svc)
  if TELEPORTS[svc.id] or (svc.name and svc.name:match("^Teleport")) then return "teleports" end
  if PORTALS[svc.id] or (svc.name and svc.name:match("^Portal")) then return "portals" end
  return nil
end

local PET_FAMILY_ORDER = { "Imp", "Voidwalker", "Succubus", "Felhunter" }
function RL.TrainIsPetSpell(id)
  local _, token = UnitClass("player")
  local p = RL.DATA and RL.DATA.PET_SPELLS and RL.DATA.PET_SPELLS[token]
  if p and p[id] then return true end
  if token == "WARLOCK" and RL.DATA and RL.DATA.TOMES then
    for _, t in ipairs(RL.DATA.TOMES) do if t[5] == id then return true end end
  end
  return false
end

local function PetKnown(id)
  if not id then return false end
  if PetLearned()[id] then return true end
  local petBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  if C_SpellBook and C_SpellBook.IsSpellKnown and petBank then
    local ok, v = pcall(C_SpellBook.IsSpellKnown, id, petBank)
    if ok and v then return true end
  end
  if IsSpellKnown then
    local ok, v = pcall(IsSpellKnown, id, true)
    if ok and v then return true end
  end
  return false
end

-- the pet section: { groups = { { title, now = {...}, soon = {...}, later = n, known = n } }, now = n }
local function PetList(builtinPets, level)
  local _, token = UnitClass("player")
  local out = { groups = {}, now = 0 }
  local function group(title)
    for _, g in ipairs(out.groups) do if g.title == title then return g end end
    local g = { title = title, now = {}, soon = {}, later = 0, known = 0 }
    out.groups[#out.groups + 1] = g
    return g
  end
  local function place(g, e)
    if PetKnown(e.id) then g.known = g.known + 1
    elseif e.level <= level then g.now[#g.now + 1] = e; out.now = out.now + 1
    elseif e.level <= level + 2 then g.soon[#g.soon + 1] = e
    else g.later = g.later + 1 end
  end
  for _, svc in ipairs(builtinPets or {}) do place(group("Beast Training"), svc) end
  if token == "WARLOCK" and RL.DATA and RL.DATA.TOMES then
    local seen = {}
    for _, t in ipairs(RL.DATA.TOMES) do
      local level, item, cost, family, spell = t[1], t[2], t[3], t[4], t[5]
      if family == "Incubus" then family = "Succubus" end        -- the same book teaches both
      if not seen[item] then
        seen[item] = true
        local name, sub = nil, nil
        if spell then name, sub = SpellName(spell) end
        local itemName = GetItemInfo and GetItemInfo(item)
        place(group("Grimoire: " .. (family == "Succubus" and "Succubus / Incubus" or family)), {
          id = spell, level = level, cost = cost, item = item,
          name = name or itemName or ("Grimoire " .. item), sub = sub })
      end
    end
    table.sort(out.groups, function(a, b)
      local function rank(g) for i, f in ipairs(PET_FAMILY_ORDER) do if g.title:find(f, 1, true) then return i end end return 99 end
      return rank(a) < rank(b)
    end)
  end
  for _, g in ipairs(out.groups) do table.sort(g.now, ByLevel); table.sort(g.soon, ByLevel) end
  return out
end

-- { now, soon (next two levels), later, needs, weapons, weaponsSoon, weaponsKnown, known, total, nowCost, builtin }
-- or nil when there is neither built-in data nor a recorded list
function RL.TrainList()
  local level = UnitLevel("player")
  local out = { now = {}, soon = {}, later = {}, needs = {}, weapons = {}, weaponsSoon = {}, weaponsKnown = {},
                known = 0, total = 0, nowCost = 0 }
  local rec = Rec()
  local builtin = RL.TrainBuiltIn()
  if builtin then
    out.builtin = true
    local byId = {}
    for _, svc in ipairs(builtin) do byId[svc.id] = svc end
    -- known: its ID is, a later rank of its group is, or your book has this spell at this rank or higher
    -- the ranks of each spell in level order: a later rank in your book means this one is known
    local ladder = {}
    for _, svc in ipairs(builtin) do
      ladder[svc.name] = ladder[svc.name] or {}
      table.insert(ladder[svc.name], svc)
    end
    for _, l in pairs(ladder) do
      table.sort(l, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.id < b.id end)
      for i, svc in ipairs(l) do svc.step = i end
    end
    function SvcKnown(svc)
      if BuiltInKnown(svc.id) then return true end
      local b = Book()
      for _, other in ipairs(ladder[svc.name] or {}) do
        if other.step >= svc.step and b.ids[other.id] then return true end
      end
      -- by rank number, only when the game gave the rank (a rank we counted ourselves could be off by one)
      local have = b.rank[svc.name]
      return have ~= nil and svc.realRank ~= nil and have >= svc.realRank
    end
    local function ReqKnown(r)
      if BuiltInKnown(r) then return true end
      return byId[r] ~= nil and SvcKnown(byId[r])
    end
    local pets = {}
    local petIds = RL.DATA and RL.DATA.PET_SPELLS and RL.DATA.PET_SPELLS[select(2, UnitClass("player"))] or {}
    out.travel = { teleports = {}, portals = {}, now = 0 }
    for _, svc in ipairs(builtin) do
      if petIds[svc.id] then svc.pet = true; pets[#pets + 1] = svc end
      local kind = TravelKind(svc)
      if kind then
        svc.pet = true                                   -- kept out of the main list, like the pet spells
        table.insert(out.travel[kind], svc)
      end
    end
    out.pets = PetList(pets, level)
    for _, svc in ipairs(builtin) do
      if svc.pet then
        out.total = out.total + 1                      -- listed in the Pets or Teleports section
      else
      -- the trainer's own price, when you visited one (reputation discounts)
      local seen = rec and rec.services["s" .. svc.id]
      if seen and seen.cost and seen.cost > 0 then svc.cost = seen.cost end
      out.total = out.total + 1
      if SvcKnown(svc) or (seen and seen.learned) then
        out.known = out.known + 1
      elseif svc.level > level + 2 then
        out.later[#out.later + 1] = svc
      elseif svc.level > level then
        out.soon[#out.soon + 1] = svc
      else
        local ok = true
        for _, r in ipairs(svc.req or {}) do
          if not (ReqKnown(r) or (byId[r] and byId[r].level <= level)) then ok = false; svc.needs = r end
        end
        if ok then out.now[#out.now + 1] = svc; out.nowCost = out.nowCost + (svc.cost or 0)
        else out.needs[#out.needs + 1] = svc end
      end
      end
    end
  elseif rec then
    for _, svc in pairs(rec.services) do
      if not svc.weapon then
        out.total = out.total + 1
        if Known(svc) then
          out.known = out.known + 1
        elseif svc.level <= level then
          out.now[#out.now + 1] = svc; out.nowCost = out.nowCost + (svc.cost or 0)
        elseif svc.level <= level + 2 then
          out.soon[#out.soon + 1] = svc
        else
          out.later[#out.later + 1] = svc
        end
      end
    end
  end
  for _, w in ipairs(RL.TrainWeapons()) do
    if w.known then out.weaponsKnown[#out.weaponsKnown + 1] = w
    elseif w.level <= level then out.weapons[#out.weapons + 1] = w
    else out.weaponsSoon[#out.weaponsSoon + 1] = w end
  end
  if out.total == 0 then return nil end
  for _, list in ipairs({ out.now, out.soon, out.later, out.needs }) do table.sort(list, ByLevel) end
  if out.travel then
    for _, kind in ipairs({ "teleports", "portals" }) do
      table.sort(out.travel[kind], ByLevel)
      for _, svc in ipairs(out.travel[kind]) do
        svc.known = SvcKnown(svc)
        if not svc.known and svc.level <= level then out.travel.now = out.travel.now + 1 end
      end
    end
  end
  return out
end

local function Label(svc)
  return svc.name .. (svc.sub and (" |cff9d9d9d(" .. svc.sub .. ")|r") or "")
end

local function Names(list, max)
  local parts = {}
  for i, svc in ipairs(list) do
    if i > max then parts[#parts + 1] = ("+%d more"):format(#list - max); break end
    local rank = svc.sub and tonumber(svc.sub:match("(%d+)"))
    parts[#parts + 1] = svc.name .. ((rank and rank >= 2) and (" R" .. rank) or "")
  end
  return table.concat(parts, ", ")
end

-- A line for the guide window: what to train now
function RL.TrainGuideTip()
  local list = RL.TrainList()
  if not list then return nil end
  if #list.now == 0 then return nil end
  return ("Train now: %s (%s)"):format(Names(list.now, 4), (Coins(list.nowCost):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
end

local hinted = false
-- Called when you reach a new level
function RL.TrainLevelUp()
  if not RouteLiteDB then return end
  local level = UnitLevel("player")
  local list = RL.TrainList()
  if not list then
    if not hinted and level >= 2 then
      hinted = true
      RL.Print("Visit your class trainer once: RouteLite will record what he teaches and tell you what to train at each level.")
    end
    return
  end
  local fresh, cost = {}, 0
  for _, svc in ipairs(list.now) do
    if svc.level == level or svc.level == level - 1 then fresh[#fresh + 1] = svc; cost = cost + (svc.cost or 0) end
  end
  if #fresh > 0 then
    RL.Print(("Level %d: your trainer has %d new spell%s for you: %s (%s). %d to train in all."):format(
      level, #fresh, #fresh > 1 and "s" or "", Names(fresh, 6), (Coins(cost):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), #list.now))
  end
end

-- ===== Window =====
local function GoTo(t)
  local how = RL.GoToTrainer(t)
  if how == "trip" and frame then frame:Hide() end     -- the guide window shows the travel steps
end

-- One line: the closest trainer, click to go
local function NearestLine()
  local list = RL.NearestTrainers and RL.NearestTrainers(1)
  if list == nil then
    local pct = RL.TrainerSearchPercent and RL.TrainerSearchPercent()
    return { text = ("|cff9d9d9dLooking for your class trainers%s...|r"):format(pct and (" " .. pct .. "%") or "") }
  end
  local t = list[1]
  if not t then return nil end
  return { text = ("|cff66ccffNearest trainer:|r %s  |cff9d9d9d%s|r"):format(t.name, RL.TrainerWhere(t)),
           right = RL.TrainerDistanceText(t) .. "  |cff66ccffclick|r", onClick = function() GoTo(t) end, share = t }
end

local function TrainerLines()
  local className = UnitClass("player")
  local faction = UnitFactionGroup and UnitFactionGroup("player") or ""
  local lines = { { text = ("|cffffd100Class trainers near you|r  %s, %s"):format(className or "?", faction) } }
  local list = RL.NearestTrainers and RL.NearestTrainers(12)
  if list == nil then
    local pct = RL.TrainerSearchPercent and RL.TrainerSearchPercent()
    lines[#lines + 1] = { text = ("|cff9d9d9dLooking for your class trainers%s...|r"):format(pct and (" " .. pct .. "%") or "") }
    return lines
  end
  if #list == 0 then
    lines[#lines + 1] = { text = "|cff9d9d9dNo class trainer found for you in the database.|r" }
    return lines
  end
  lines[#lines + 1] = { text = "|cff9d9d9dClick one: a waypoint on this map, or the travel steps to its zone.|r" }
  for i, t in ipairs(list) do
    lines[#lines + 1] = {
      text = ("%s%s|r  |cff9d9d9d%s|r"):format(i == 1 and "|cff40ff40" or "|cffffffff", t.name, RL.TrainerWhere(t)),
      right = RL.TrainerDistanceText(t), onClick = function() GoTo(t) end, share = t,
    }
  end
  return lines
end

local PetLines
-- 0.37.7: Teleports and Portals for a mage: every city of your side, known or not
local function TravelLines(lines, list, money)
  local t = list.travel
  if not (t and (#t.teleports + #t.portals) > 0) then return end
  local level = UnitLevel("player")
  lines[#lines + 1] = { text = ("|cff69ccf0Teleports and portals|r |cff9d9d9d(%d to learn now)|r"):format(t.now) }
  for _, kind in ipairs({ "teleports", "portals" }) do
    if #t[kind] > 0 then
      lines[#lines + 1] = { text = "  |cffffd100" .. (kind == "teleports" and "Teleports" or "Portals") .. "|r" }
      for _, svc in ipairs(t[kind]) do
        local right
        if svc.known then right = "|cff40ff40known|r"
        elseif svc.level <= level then
          right = (((svc.cost or 0) <= money) and "" or "|cffff5050!|r ") .. Coins(svc.cost or 0)
        else right = ("|cff9d9d9dlevel %d|r  %s"):format(svc.level, Coins(svc.cost or 0)) end
        local color = svc.known and "|cff9d9d9d" or (svc.level <= level and "|cffffd100" or "|cffffffff")
        lines[#lines + 1] = { text = ("    %s[%d]|r %s"):format(color, svc.level, svc.name), right = right }
      end
    end
  end
end
-- the weapon master section: what you can learn now (click: go to a master), what comes later, what you know
local function WeaponLines(lines, list, money)
  local n = #list.weapons + #list.weaponsSoon
  if n == 0 and #list.weaponsKnown == 0 then return end
  lines[#lines + 1] = { text = ("|cff66ccffWeapon master|r |cff9d9d9d(%d to learn) - click one: go to a master|r"):format(#list.weapons) }
  local function add(w, color)
    local m = RL.TrainWeaponMaster(w)
    local afford = (w.cost or 0) <= money
    lines[#lines + 1] = {
      text = ("%s[%d]|r %s  |cff9d9d9d%s|r"):format(color, w.level, w.name, RL.TrainWeaponShort(w)),
      right = (afford and "" or "|cffff5050!|r ") .. Coins(w.cost),
      onClick = m and function()
        local how = RL.GoToPoint and RL.GoToPoint(m[3], m[4], m[5], ("learn %s from %s"):format(w.name, m[1]))
        if how == "waypoint" then RL.Print(("Waypoint set: %s, %s."):format(m[1], w.name))
        elseif how == "trip" and frame then frame:Hide() end
      end or nil,
      share = m and { map = m[3], x = m[4], y = m[5], name = m[1] } or nil,
    }
  end
  for _, w in ipairs(list.weapons) do add(w, "|cffffd100") end
  for _, w in ipairs(list.weaponsSoon) do add(w, "|cff9d9d9d") end
  if #list.weaponsKnown > 0 then
    local names = {}
    for _, w in ipairs(list.weaponsKnown) do names[#names + 1] = w.name end
    lines[#lines + 1] = { text = "|cff9d9d9dYou know: " .. table.concat(names, ", ") .. "|r" }
  end
end

-- 0.37.7: the Pets section: Beast Training for a hunter, one Grimoire part per demon for a warlock
PetLines = function(lines, list, money)
  local p = list.pets
  if not (p and #p.groups > 0) then return end
  lines[#lines + 1] = { text = ("|cffb48cffPets|r |cff9d9d9d(%d to learn now)|r"):format(p.now) }
  for _, g in ipairs(p.groups) do
    local more = {}
    if g.later > 0 then more[#more + 1] = g.later .. " later" end
    if g.known > 0 then more[#more + 1] = g.known .. " known" end
    lines[#lines + 1] = { text = ("  |cffffd100%s|r%s"):format(g.title, #more > 0 and (" |cff9d9d9d(" .. table.concat(more, ", ") .. ")|r") or "") }
    for _, e in ipairs(g.now) do
      local afford = (e.cost or 0) <= money
      lines[#lines + 1] = { text = ("    |cffffd100[%d]|r %s"):format(e.level, Label(e)),
        right = (e.cost and e.cost > 0) and ((afford and "" or "|cffff5050!|r ") .. Coins(e.cost)) or "|cff9d9d9dfree|r" }
    end
    for _, e in ipairs(g.soon) do
      lines[#lines + 1] = { text = ("    |cff9d9d9d[%d]|r %s"):format(e.level, Label(e)),
        right = (e.cost and e.cost > 0) and Coins(e.cost) or "" }
    end
  end
end

local function SpellLines()
  local level = UnitLevel("player")
  local _, classToken = UnitClass("player")
  local lines = {}
  local list = RL.TrainList()
  local money = (GetMoney and GetMoney()) or 0
  if not list then
    lines[1] = { text = ("|cffffd100What to train|r  you are level %d"):format(level) }
    lines[2] = { text = "|cffffd100Nothing recorded yet.|r Visit your class trainer once (any city or camp):" }
    lines[3] = { text = "RouteLite reads everything he teaches, with levels and prices, and keeps it." }
    lines[4] = { text = "From then on this list tells you what to train now and what comes next." }
    local near = NearestLine()
    if near then lines[#lines + 1] = near end
    local tips = RL.CLASS_TIPS and RL.CLASS_TIPS[classToken]
    if tips then
      lines[#lines + 1] = { text = "|cff66ccffUntil then, verified levels for your class (Warcraft Wiki, no prices):|r" }
      local levels = {}
      for l in pairs(tips) do levels[#levels + 1] = l end
      table.sort(levels)
      for _, l in ipairs(levels) do
        if l <= level + 2 then
          local tip = tips[l]
          if #tip > 52 then tip = tip:sub(1, 49) .. "..." end        -- one row: the whole list is in the class tips
          lines[#lines + 1] = { text = ("|cffffd100[%d]|r %s"):format(l, tip), right = l <= level and "|cffffd100train now|r" or "|cff9d9d9dsoon|r" }
        end
      end
    end
    return lines
  end
  local rec = Rec()
  if list.builtin then
    lines[1] = { text = ("|cffffd100What to train|r  you are level %d  |cff9d9d9d(%d spells for your class, %d known)|r"):format(level, list.total, list.known) }
  else
    lines[1] = { text = ("|cffffd100What to train|r  you are level %d  |cff9d9d9d(%d recorded, %d known)|r"):format(level, list.total, list.known) }
    if rec and rec.trainer then
      lines[#lines + 1] = { text = ("|cff9d9d9dRecorded at %s%s. Visit a trainer again to add new ranks.|r"):format(rec.trainer, (rec.time and rec.time > 0 and date) and (" on " .. date("%Y-%m-%d", rec.time)) or "") }
    end
  end
  local function section(title, items, colorLevel)
    if #items == 0 then return end
    lines[#lines + 1] = { text = title }
    for _, svc in ipairs(items) do
      local afford = (svc.cost or 0) <= money
      lines[#lines + 1] = {
        text = ("%s[%d]|r %s"):format(colorLevel, svc.level, Label(svc)),
        right = (svc.cost and svc.cost > 0) and ((afford and "" or "|cffff5050!|r ") .. Coins(svc.cost)) or "|cff9d9d9dfree|r",
      }
    end
  end
  if #list.now == 0 then
    lines[#lines + 1] = { text = "|cff40ff40Nothing to train right now.|r" }
  else
    lines[#lines + 1] = { text = ("|cff40ff40Train now|r |cff9d9d9d(%d)|r   total %s"):format(#list.now, Coins(list.nowCost)),
                          right = (list.nowCost <= money) and "|cff40ff40you can afford it|r" or "|cffff5050more gold needed|r" }
    local near = NearestLine()
    if near then lines[#lines + 1] = near end
    for _, svc in ipairs(list.now) do
      local afford = (svc.cost or 0) <= money
      lines[#lines + 1] = { text = ("|cffffd100[%d]|r %s"):format(svc.level, Label(svc)),
                            right = (svc.cost and svc.cost > 0) and ((afford and "" or "|cffff5050!|r ") .. Coins(svc.cost)) or "|cff9d9d9dfree|r" }
    end
  end
  section(("|cffffd100Next two levels|r |cff9d9d9d(%d)|r"):format(#list.soon), list.soon, "|cffffffff")
  WeaponLines(lines, list, money)
  TravelLines(lines, list, money)
  PetLines(lines, list, money)
  section(("|cffff9933Needs a quest or another spell first|r |cff9d9d9d(%d)|r"):format(#list.needs), list.needs, "|cff9d9d9d")
  section(("|cff9d9d9dLater|r |cff9d9d9d(%d)|r"):format(#list.later), list.later, "|cff9d9d9d")
  return lines
end

local function Lines()
  if view == "trainers" then return TrainerLines() end
  return SpellLines()
end

function RL.TrainRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (frame and frame:IsShown()) then return end
  local lines = Lines()
  local maxOffset = math.max(0, #lines - PROWS)
  if offset > maxOffset then offset = maxOffset end
  if frame.scrollBar then frame.scrollBar.Update(offset, #lines) end
  frame.viewBtn:SetText(view == "spells" and "Trainers near you" or "Back to the spells")
  for i, row in ipairs(rows) do
    local l = lines[offset + i]
    if l then
      -- a line with no figures on the right gets the whole row, so nothing is cut short
      row.text:SetWidth((l.right and l.right ~= "") and 360 or 530)
      row.text:SetText(l.text or ""); row.right:SetText(l.right or ""); row.onClick = l.onClick; row.share = l.share; row:Show()
    else row:Hide(); row.onClick = nil; row.share = nil end
  end
end

local function EnsureFrame()
  if frame then return end
  frame = CreateFrame("Frame", "RouteLiteTrain", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("train", frame) end
  frame:SetSize(560, 56 + PROWS * 16)
  frame:SetFrameStrata("DIALOG")
  -- to the left of the guide: the quest window is docked under it, and the game's own tracker owns the right side
  if RL.frame then frame:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -6, 0) else frame:SetPoint("CENTER") end
  if RL.Style then RL.Style(frame, 0.92) end
  frame.viewBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.viewBtn:SetSize(130, 18); frame.viewBtn:SetPoint("TOPLEFT", 8, -5)
  frame.viewBtn:SetScript("OnClick", function()
    view = (view == "spells") and "trainers" or "spells"
    offset = 0
    if view == "trainers" and RL.TrainerListEnsure then RL.TrainerListEnsure(function() RL.TrainRefresh() end) end
    RL.TrainRefresh()
  end)
  if RL.AddTooltip then
    RL.AddTooltip(frame.viewBtn, "Trainers or spells", "Switch between the list of spells to train and the list of class trainers close to you, with the way to each one.")
  end
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 10, 8)
  hint:SetText("|cff9d9d9dRed !: too expensive for now. Click a trainer: go there. Shift-click: share in party chat.|r")
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta); RL.TrainRefresh() end)
  if RL.ScrollBarAdd then RL.ScrollBarAdd(frame, 26, PROWS, 16) end
  rows = {}
  for i = 1, PROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(542, 16); b:SetPoint("TOPLEFT", 8, -26 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(360); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT"); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(170); b.right:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
      if self.share and IsShiftKeyDown and IsShiftKeyDown() and RL.ShareSpot then RL.ShareSpot(self.share.map, self.share.x, self.share.y, self.share.name)
      elseif self.onClick then self.onClick() end
    end)
    rows[i] = b
  end
  -- money changes while you shop: keep the "can you afford it" marks right
  local money = CreateFrame("Frame")
  money:RegisterEvent("PLAYER_MONEY")
  money:SetScript("OnEvent", function() RL.TrainRefresh() end)
  frame:Hide()
end

function RL.TrainFrame() return frame end

function RL.TrainToggle()
  EnsureFrame()
  if frame:IsShown() then frame:Hide(); return end
  offset = 0
  frame:Show()
  RL.TrainRefresh()
  if RL.TrainerListEnsure then RL.TrainerListEnsure(function() RL.TrainRefresh() end) end   -- find the trainers while you read
end

function RL.TrainIsShown() return frame ~= nil and frame:IsShown() end

-- /rlite train            open the list
-- /rlite train scan       read the open trainer window now
-- /rlite train forget     delete the recorded list (it is recorded again at the next visit)
-- /rlite train go         route to the closest class trainer
-- /rlite train where      the closest class trainers, in chat
-- /rlite train weapons    every weapon skill of your class, and every master who teaches it
-- /rlite train addon      open another trainer addon (What's Training? and similar)
function RL.TrainCommand(arg)
  local sub = (arg or ""):match("^(%S*)")
  if sub == "scan" then
    local n = RL.TrainScan()
    if n == 0 then RL.Print("Nothing new to record. Open your class trainer's window first.") end
  elseif sub == "forget" then
    if RouteLiteDB then RouteLiteDB.train = nil end
    RL.Print("Recorded trainer list deleted.")
    RL.TrainRefresh()
  elseif sub == "go" or sub == "where" then
    if RL.TrainerCommand then RL.TrainerCommand(sub) end
  elseif sub == "weapons" or sub == "weapon" then
    local list = RL.TrainWeapons()
    if #list == 0 then RL.Print("No weapon skill for your class.") end
    for _, w in ipairs(list) do
      RL.Print(("%s%s (level %d, %s): %s"):format(w.name, w.known and " |cff40ff40known|r" or "", w.level,
        (Coins(w.cost):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), RL.TrainWeaponWhere(w)))
    end
  elseif sub == "addon" then
    RL.OpenTraining()
  else
    RL.TrainToggle()
  end
end
