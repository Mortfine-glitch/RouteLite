-- Hero Book rules (0.55, campaign 0.56): a gamebook where you are the hero, on the fifth edition rules core.
-- This work includes material from the System Reference Document 5.2.1 ("SRD 5.2.1") by Wizards of the Coast LLC,
-- available at https://www.dndbeyond.com/srd. The SRD 5.2.1 is licensed under the Creative Commons Attribution 4.0
-- International License (https://creativecommons.org/licenses/by/4.0/legalcode). Written here by hand: no other
-- addon's code. The setting, story, names and items are RouteLite's own.
--   Used: the six abilities and their modifiers, d20 checks against a difficulty, advantage and disadvantage, Armor
--   Class, hit points and hit dice, weapon damage dice, critical hits, short and long rests, levels 1 to 5 of the
--   Fighter, Wizard and Rogue (cut down for one hero: Ability Score Improvement at 4, Extra Attack, Fireball, Uncanny
--   Dodge at 5), proficiency bonus +3 from level 5, and monster numbers adapted from the SRD's stat blocks.
-- 0.56: a campaign. Books are registered with HB.AddBook; one hero walks from book to book and keeps level, XP, gold,
-- bag and flags. The save keeps a list of heroes and, per book, the endings found.
-- The logic (RL.HB) knows nothing of frames, so it can be driven and checked on its own; HeroBook.lua draws it.
local _, RL = ...

local HB = {}
RL.HB = HB

-- ===== Dice =====
function HB.rand(n) return math.random(n) end         -- the tests replace this with a queue of set rolls

-- "2d6+3" -> total, { each die }
function HB.Roll(spec)
  local n, sides, plus = tostring(spec):match("^(%d*)d(%d+)([%+%-]?%d*)$")
  if not sides then return tonumber(spec) or 0, {} end
  n = tonumber(n) or 1
  local t, dice = 0, {}
  for i = 1, n do local r = HB.rand(tonumber(sides)); dice[i] = r; t = t + r end
  return t + (tonumber(plus) or 0), dice
end

function HB.Mod(score) return math.floor(((score or 10) - 10) / 2) end
local function Signed(n) return (n >= 0 and "+" or "") .. n end
HB.Signed = Signed

HB.ABILITIES = { "str", "dex", "con", "int", "wis", "cha" }
HB.AB_NAME = { str = "Strength", dex = "Dexterity", con = "Constitution", int = "Intelligence", wis = "Wisdom", cha = "Charisma" }
HB.AB_SHORT = { str = "Str", dex = "Dex", con = "Con", int = "Int", wis = "Wis", cha = "Cha" }
HB.SKILL_NAME = { athletics = "Athletics", acrobatics = "Acrobatics", stealth = "Stealth", thieves = "Thieves' Tools",
  arcana = "Arcana", history = "History", investigation = "Investigation", insight = "Insight",
  perception = "Perception", persuasion = "Persuasion", intimidation = "Intimidation", survival = "Survival" }
-- how hard a check is: the words on the choice, the number on the roll
HB.DC = { easy = 10, medium = 13, hard = 16 }
HB.DC_WORD = { [10] = "easy", [13] = "medium", [16] = "hard" }
HB.PROF = 2                                           -- proficiency bonus, levels 1 to 4 (HB.Prof: +3 from level 5)
HB.XP_LEVEL = { 0, 300, 900, 2700, 6500 }             -- XP needed for level 1 to 5
HB.MAX_LEVEL = 3                                      -- a book that says nothing stops here (each book has maxLevel)
function HB.Prof(h) return (h and (h.lvl or 1) >= 5) and 3 or HB.PROF end

-- ===== Classes =====
-- order: where the standard array (15 14 13 12 10 8) goes; the first gets +2 and the second +1 (background bonus)
HB.ARRAY = { 15, 14, 13, 12, 10, 8 }
HB.CLASSES = {
  fighter = { name = "Fighter", color = "c79c6e", hd = 10, order = { "str", "con", "dex", "wis", "cha", "int" },
    armor = "Chain mail", ac = 16, acDex = false,
    weapon = { name = "Longsword", ab = "str", dice = "1d8" },
    skills = { athletics = 1, intimidation = 1, perception = 1, survival = 1 },
    blurb = "Tough and well armoured. Second Wind heals you once per rest; at level 2, Action Surge strikes twice." },
  wizard = { name = "Wizard", color = "69ccf0", hd = 6, order = { "int", "con", "dex", "wis", "cha", "str" },
    armor = "Mage Armor", ac = 13, acDex = true,      -- the Mage Armor spell, cast each morning
    weapon = { name = "Quarterstaff", ab = "str", dice = "1d6" },
    skills = { arcana = 1, history = 1, investigation = 1, insight = 1 },
    blurb = "The hardest class, frail but deadly: Mage Armor, Fire Bolt at will, Magic Missile never misses, Shield turns blows aside." },
  rogue = { name = "Rogue", color = "fff569", hd = 8, order = { "dex", "con", "wis", "int", "cha", "str" },
    armor = "Leather armour", ac = 11, acDex = true,
    weapon = { name = "Dagger", ab = "dex", dice = "1d4" },
    skills = { stealth = 2, thieves = 2, acrobatics = 1, perception = 1, persuasion = 1 },   -- 2 = expertise
    blurb = "Quick and sly: expert at sneaking and locks. Strike from hiding for Sneak Attack damage." },
}
HB.CLASS_ORDER = { "fighter", "wizard", "rogue" }

-- the class's own spread: the standard array in its order, plus the background bonus
function HB.BestSpread(cls)
  local c = HB.CLASSES[cls]; local ab = {}
  for i, k in ipairs(c.order) do ab[k] = HB.ARRAY[i] + (i == 1 and 2 or (i == 2 and 1 or 0)) end
  return ab
end
-- 4d6, drop the lowest, six times; the best go where the class wants them (then the same bonus)
function HB.RolledSpread(cls)
  local c = HB.CLASSES[cls]; local vals = {}
  for i = 1, 6 do
    local d = { HB.rand(6), HB.rand(6), HB.rand(6), HB.rand(6) }
    table.sort(d)
    vals[i] = d[2] + d[3] + d[4]
  end
  table.sort(vals, function(a, b) return a > b end)
  local ab = {}
  for i, k in ipairs(c.order) do ab[k] = math.min(20, vals[i] + (i == 1 and 2 or (i == 2 and 1 or 0))) end
  return ab
end

-- ===== Monsters (adapted from the SRD 5.2.1 stat blocks, made lighter for one hero alone; Harl is built on the Wight) =====
-- atk = attack bonus, dmg = damage dice, plus = extra damage dice (another kind), xp = experience for the hero,
-- multi = attacks a turn (1), save = its Dexterity saving throw bonus against Fireball (1)
HB.MONSTERS = {
  goblin = { name = "Goblin", ac = 12, hp = 7, atk = 4, dmg = "1d4+2", xp = 50, how = "stabs with its knife" },
  bats   = { name = "Swarm of Bats", ac = 12, hp = 11, atk = 4, dmg = "1d4+2", xp = 50, how = "bites in a whirl of wings" },
  spider = { name = "Giant Spider", ac = 13, hp = 16, atk = 4, dmg = "1d6+1", plus = "1d4", plusKind = "poison", xp = 200, how = "bites" },
  zombie = { name = "Drowned Miner", ac = 8, hp = 15, atk = 3, dmg = "1d6+1", xp = 50, how = "swings a rusted pick" },
  ghoul  = { name = "Tunnel Ghoul", ac = 12, hp = 16, atk = 4, dmg = "1d6+2", xp = 200, how = "claws", freeze = 10 },
  ooze   = { name = "Gray Ooze", ac = 9, hp = 16, atk = 3, dmg = "1d6+2", xp = 100, how = "lashes out with acid" },
  harl   = { name = "Harl, the Bound Foreman", ac = 13, hp = 32, atk = 4, dmg = "1d8+2", plus = "1d4", plusKind = "necrotic",
             xp = 400, how = "swings his foreman's sword", boss = true },
  -- 0.56, book II (levels 3 to 5). Built on the SRD's Wolf, Tough, Cultist Fanatic, Hell Hound, Will-o'-Wisp, Magma
  -- Mephit, Gargoyle, Animated Armor, Shadow and Mage; the Warden on the Animated Armor and Gargoyle, scaled up.
  ashwolf  = { name = "Ash-Mad Wolf", ac = 13, hp = 12, atk = 4, dmg = "2d4", xp = 100, how = "bites", save = 2 },
  thug     = { name = "Brass Hand Thug", ac = 12, hp = 18, atk = 4, dmg = "1d6+2", xp = 100, how = "swings a cudgel" },
  zealot   = { name = "Circle Zealot", ac = 13, hp = 20, atk = 4, dmg = "1d6+1", plus = "1d4", plusKind = "fire", xp = 200,
               how = "strikes with a burning knife", save = 1 },
  hound    = { name = "Cinder Hound", ac = 14, hp = 24, atk = 4, dmg = "1d6+2", plus = "1d4", plusKind = "fire", xp = 400,
               how = "bites with burning jaws", save = 1 },
  wisp     = { name = "Ember Wisp", ac = 16, hp = 18, atk = 4, dmg = "2d6", xp = 300, how = "brushes you with cold fire", save = 6 },
  mephit   = { name = "Ash Mephit", ac = 11, hp = 12, atk = 3, dmg = "1d4+1", plus = "1d4", plusKind = "fire", xp = 100,
               how = "rakes with hot claws", save = 1 },
  gargoyle = { name = "Spire Gargoyle", ac = 15, hp = 30, atk = 4, dmg = "1d6+2", multi = 2, xp = 450, how = "claws", save = 0 },
  sentinel = { name = "Hollow Sentinel", ac = 16, hp = 26, atk = 4, dmg = "1d8+2", xp = 300, how = "slams a brass fist", save = 0 },
  shade    = { name = "Ash Shade", ac = 12, hp = 22, atk = 4, dmg = "2d6", xp = 200, how = "reaches through you", save = 2 },
  calda    = { name = "Magister Calda Veyne", ac = 13, hp = 44, atk = 6, dmg = "2d8", plus = "1d6", plusKind = "fire", xp = 700,
               how = "hurls sunfire", save = 2, boss = true },
  warden   = { name = "The Ashen Warden", ac = 17, hp = 72, atk = 5, dmg = "1d10+3", multi = 2, xp = 1800,
               how = "swings a fist of brass and glass", save = 0, boss = true },
  warden_weak = { name = "The Ashen Warden", ac = 15, hp = 54, atk = 5, dmg = "1d10+3", multi = 2, xp = 1800,
               how = "swings a cracked fist of brass and glass", save = 0, boss = true },
}

-- ===== The books =====
-- each story file calls HB.AddBook(id, story); story.num is its place on the shelf, story.after the book before it
RL.HB_BOOKS = RL.HB_BOOKS or {}
RL.HB_BOOK_ORDER = RL.HB_BOOK_ORDER or {}
function HB.AddBook(id, st)
  st.id = id
  RL.HB_BOOKS[id] = st
  local o = RL.HB_BOOK_ORDER
  for i = #o, 1, -1 do if o[i] == id then table.remove(o, i) end end
  o[#o + 1] = id
  table.sort(o, function(a, b) return (RL.HB_BOOKS[a].num or 99) < (RL.HB_BOOKS[b].num or 99) end)
  if st.endings then st.endingOf = {}; for _, e in ipairs(st.endings) do st.endingOf[e.key] = e end end
  -- the first page of each chapter (where its picture goes)
  st.chFirst = {}
  for _, pid in ipairs(st.order or {}) do local p = st.pages[pid]; if p and p.ch and not st.chFirst[p.ch] then st.chFirst[p.ch] = pid end end
  return st
end
function HB.Book(id) return id and RL.HB_BOOKS[id] or nil end
function HB.Books() return RL.HB_BOOK_ORDER end
function HB.FirstBook() return RL.HB_BOOK_ORDER[1] or "lantern" end

-- ===== The saved state =====
-- RouteLiteDB.herobook = { heroes = { hero, ... }, active = index, books = { [book] = { endings = { key = true }, done } } }
-- (an index, not the hero itself twice: the game's saved variables would write two separate copies)
HB.MAX_HEROES = 12
local function DB()
  if not RouteLiteDB then RouteLiteDB = {} end
  local d = RouteLiteDB.herobook
  if type(d) ~= "table" then d = {}; RouteLiteDB.herobook = d end
  d.books = d.books or {}
  d.heroes = d.heroes or {}
  -- 0.55's save: one hero and Book I's endings
  if type(d.hero) == "table" then
    d.hero.book = d.hero.book or "lantern"
    d.heroes[#d.heroes + 1] = d.hero
    d.active = #d.heroes
    d.hero = nil
  end
  if type(d.endings) == "table" then
    local b = d.books.lantern or {}
    d.books.lantern = b
    b.endings = b.endings or {}
    for k, v in pairs(d.endings) do if v then b.endings[k] = true; b.done = true end end
    d.endings = nil
  end
  if d.active and not d.heroes[d.active] then d.active = nil end
  return d
end
HB.DB = DB
function HB.BookDB(id)
  local d = DB()
  id = id or HB.FirstBook()
  local b = d.books[id]
  if type(b) ~= "table" then b = {}; d.books[id] = b end
  b.endings = b.endings or {}
  return b
end
function HB.Hero() local d = DB(); return d.active and d.heroes[d.active] or nil end
function HB.Heroes() return DB().heroes end
function HB.SetActive(i) local d = DB(); if d.heroes[i] then d.active = i; return d.heroes[i] end end
function HB.ActiveIndex() return DB().active end
function HB.BookId(h) h = h or HB.Hero(); return (h and h.book) or HB.FirstBook() end
function HB.Endings(book) return HB.BookDB(book or HB.BookId()).endings end

function HB.Story(h) return RL.HB_BOOKS[HB.BookId(h)] or RL.HB_STORY end
function HB.Page(id, h) local st = HB.Story(h); return st and st.pages[id] end

local function Say(h, line) h.note = line end         -- the line under the story: what just happened

-- ===== Making a hero =====
function HB.ArmorClass(h)
  local c = HB.CLASSES[h.cls]
  return c.ac + (c.acDex and HB.Mod(h.ab.dex) or 0)
end
-- a hero in a book has no party to share the blows, so hit points are doubled (HB.HERO_HP)
HB.HERO_HP = 2
function HB.MaxHP(cls, lvl, con)
  local c = HB.CLASSES[cls]; local m = HB.Mod(con)
  return HB.HERO_HP * math.max(1, c.hd + m + (lvl - 1) * (math.floor(c.hd / 2) + 1 + m))
end
-- a wizard's spell slots by level: 1st-level, 2nd-level, 3rd-level
local SLOTS = { 2, 3, 4, 4, 4 }
local SLOTS2 = { 0, 0, 2, 3, 3 }
local SLOTS3 = { 0, 0, 0, 0, 2 }
HB.SLOTS, HB.SLOTS2, HB.SLOTS3 = SLOTS, SLOTS2, SLOTS3

-- the oldest heroes go first when the list is full (never the one playing; fallen and finished ones before the others)
local function Trim(d)
  while #d.heroes > HB.MAX_HEROES do
    local drop
    for i, x in ipairs(d.heroes) do if i ~= d.active and (x.dead or x.ended) then drop = i; break end end
    if not drop then for i in ipairs(d.heroes) do if i ~= d.active then drop = i; break end end end
    if not drop then break end
    table.remove(d.heroes, drop)
    if d.active and d.active > drop then d.active = d.active - 1 end
  end
end

-- book: where the hero starts (the first book when nil)
function HB.NewHero(name, cls, ab, book)
  local c = HB.CLASSES[cls]
  if not c then return nil end
  ab = ab or HB.BestSpread(cls)
  book = (book and RL.HB_BOOKS[book]) and book or HB.FirstBook()
  local st = RL.HB_BOOKS[book] or RL.HB_STORY
  local h = {
    name = (name and name ~= "") and name or "Hero", cls = cls, lvl = 1, xp = 0, ab = ab,
    gold = 15, bag = { potion = 1 }, flags = {}, hitDice = 1, seen = {}, book = book, past = {}, log = {},
    page = st and st.start or "road", camp = st and st.firstCamp or nil,
  }
  if cls == "wizard" then h.slots = SLOTS[1]; h.slots2 = 0; h.slots3 = 0; h.bag.potion = 2 end    -- the frailest starts with a spare
  if cls == "fighter" then h.wind = 1; h.surge = 0 end
  if cls == "rogue" then h.bag.picks = 1 end
  h.maxhp = HB.MaxHP(cls, 1, ab.con); h.hp = h.maxhp
  local d = DB()
  d.heroes[#d.heroes + 1] = h
  d.active = #d.heroes
  Trim(d)
  HB.Enter(h, h.page)
  Say(h, ("%s the %s sets out. Good luck."):format(h.name, c.name))
  return h
end

-- the hero playing now is gone (Start over); the others and every ending found stay
function HB.StartOver()
  local d = DB()
  if d.active then table.remove(d.heroes, d.active) end
  d.active = nil
end

-- ===== Bonuses and checks =====
function HB.SkillBonus(h, skill)
  local c = HB.CLASSES[h.cls]
  local lvl = skill and c.skills[skill] or 0
  return lvl * HB.Prof(h)
end
function HB.CheckBonus(h, ab, skill)
  local b = HB.Mod(h.ab[ab]) + HB.SkillBonus(h, skill)
  return b
end

-- one d20 check. opts: adv, dis. Returns a result the window shows as it is.
function HB.Check(h, ab, skill, dc, opts)
  opts = opts or {}
  local adv, dis = opts.adv and true or false, opts.dis and true or false
  if adv and dis then adv, dis = false, false end
  local r1 = HB.rand(20)
  local r2 = (adv or dis) and HB.rand(20) or nil
  local keep = r1
  if r2 then keep = adv and math.max(r1, r2) or math.min(r1, r2) end
  local abm, sk = HB.Mod(h.ab[ab]), HB.SkillBonus(h, skill)
  local total = keep + abm + sk
  local r = { kind = "check", ab = ab, skill = skill, dc = dc, d1 = r1, d2 = r2, keep = keep, abm = abm, sk = sk,
              total = total, adv = adv, dis = dis, why = opts.why }
  r.ok = total >= dc
  if keep == 20 then r.ok = true; r.nat = 20 elseif keep == 1 then r.ok = false; r.nat = 1 end
  return r
end

-- "d20 13 + Dex 3 + Stealth 4 = 20 vs 16"
function HB.CheckSum(r)
  local s = ("d20 %d %s %s %d"):format(r.keep, r.abm >= 0 and "+" or "-", HB.AB_SHORT[r.ab], math.abs(r.abm))
  if r.sk and r.sk ~= 0 then s = s .. (" + %s %d"):format(HB.SKILL_NAME[r.skill] or "skill", r.sk) end
  return s .. (" = %d"):format(r.total)
end
-- the line kept under the story after the roll
function HB.CheckLine(r)
  local word = r.ok and "success" or "failed"
  local s = ("%s %d vs %d: %s"):format(HB.AB_NAME[r.ab], r.total, r.dc, word)
  if r.nat == 20 then s = s .. " (a natural 20)" elseif r.nat == 1 then s = s .. " (a natural 1)" end
  return s
end

-- how the choice reads: "Dex check - hard", and the chance of it
function HB.CheckTag(ch)
  local c = ch.check
  local dc = c.dc or HB.DC[c.diff or "medium"] or 13
  return ("%s check - %s"):format(HB.AB_SHORT[c[1]], HB.DC_WORD[dc] or ("need " .. dc)), dc
end
function HB.Chance(h, ab, skill, dc, adv)
  local need = dc - HB.CheckBonus(h, ab, skill)
  local p = math.max(1, math.min(19, 21 - need)) / 20
  if adv then p = 1 - (1 - p) * (1 - p) end
  return math.floor(p * 100 + 0.5)
end

-- ===== Levels =====
-- the highest level in the hero's book (XP past it is kept for the next book)
function HB.LevelCap(h)
  local st = HB.Story(h)
  return (st and st.maxLevel) or HB.MAX_LEVEL
end
function HB.GainXP(h, n)
  if not n or n < 0 then return nil end
  h.xp = h.xp + n
  local up
  while h.lvl < HB.LevelCap(h) and HB.XP_LEVEL[h.lvl + 1] and h.xp >= HB.XP_LEVEL[h.lvl + 1] do
    h.lvl = h.lvl + 1
    local old = h.maxhp
    h.maxhp = HB.MaxHP(h.cls, h.lvl, h.ab.con)
    h.hp = h.hp + (h.maxhp - old)
    h.hitDice = (h.hitDice or 0) + 1
    if h.cls == "wizard" then
      local l = h.lvl
      h.slots = (h.slots or 0) + SLOTS[l] - SLOTS[l - 1]
      h.slots2 = (h.slots2 or 0) + SLOTS2[l] - SLOTS2[l - 1]
      h.slots3 = (h.slots3 or 0) + SLOTS3[l] - SLOTS3[l - 1]
    end
    if h.cls == "fighter" and h.lvl == 2 then h.surge = 1 end
    if h.lvl == 4 then h.asi = (h.asi or 0) + 1 end          -- the Ability Score Improvement waits for the player's pick
    up = h.lvl
  end
  return up
end
function HB.LevelText(h)
  local c = h.cls
  if h.lvl == 4 then return "Choose how your abilities grow." end
  if h.lvl == 5 then
    if c == "fighter" then return "Extra Attack: two blows each time you attack. Proficiency +3." end
    if c == "wizard" then return "Fireball (a 3rd-level slot) burns every foe, and Fire Bolt grows to 2d10. Proficiency +3." end
    if c == "rogue" then return "Uncanny Dodge halves the first hit each round, Sneak Attack grows to 3d6. Proficiency +3." end
  end
  if h.lvl == 2 then
    if c == "fighter" then return "Action Surge: once per rest, attack twice in one turn." end
    if c == "wizard" then return "One more spell slot." end
    if c == "rogue" then return "Cunning: hiding before a strike gets easier (advantage on the Stealth roll)." end
  elseif h.lvl == 3 then
    if c == "fighter" then return "Champion: your hits are critical on a 19 or 20." end
    if c == "wizard" then return "Scorching Ray: three rays of fire (a 2nd-level spell slot)." end
    if c == "rogue" then return "Sneak Attack grows to 2d6." end
  end
  return ""
end

-- Level 4: Ability Score Improvement. Three ways, from the class's own order: +2 to its main ability, +1 to it and +1
-- Constitution, or +2 to its third ability. A score never goes past 20.
function HB.AsiOptions(h)
  local o = HB.CLASSES[h.cls].order
  local a, third = o[1], o[3]
  local function grow(k, n) local v = h.ab[k] or 10; return ("%d to %d"):format(v, math.min(20, v + n)) end
  return {
    { key = "main", label = ("%s +2"):format(HB.AB_SHORT[a]), add = { [a] = 2 }, what = grow(a, 2) },
    { key = "split", label = ("%s +1, Con +1"):format(HB.AB_SHORT[a]), add = { [a] = 1, con = 1 }, what = "more health" },
    { key = "third", label = ("%s +2"):format(HB.AB_SHORT[third]), add = { [third] = 2 }, what = grow(third, 2) },
  }
end
function HB.ChooseAsi(h, key)
  if not ((h.asi or 0) > 0) then return false end
  local pick
  for _, o in ipairs(HB.AsiOptions(h)) do if o.key == key then pick = o end end
  if not pick then return false end
  for k, n in pairs(pick.add) do h.ab[k] = math.min(20, (h.ab[k] or 10) + n) end
  local old = h.maxhp
  h.maxhp = HB.MaxHP(h.cls, h.lvl, h.ab.con)
  h.hp = math.max(1, h.hp + (h.maxhp - old))
  h.asi = h.asi - 1
  if h.asi <= 0 then h.asi = nil end
  Say(h, ("Level 4: %s."):format(pick.label))
  return true
end

-- ===== Rests =====
-- short rest: spend one hit die (your class's die + Con), Second Wind and Action Surge come back
function HB.ShortRest(h)
  if h.fight then return false, "Not during a fight." end
  if h.hp >= h.maxhp then return false, "You are not hurt." end
  if (h.hitDice or 0) < 1 then return false, "No hit dice left: you need a long rest at a camp page." end
  h.hitDice = h.hitDice - 1
  local r = HB.Roll("1d" .. HB.CLASSES[h.cls].hd)
  local heal = math.max(1, r + HB.Mod(h.ab.con))
  h.hp = math.min(h.maxhp, h.hp + heal)
  if h.cls == "fighter" then h.wind = 1; if h.lvl >= 2 then h.surge = 1 end end
  Say(h, ("Short rest: you heal %d (hit die %d %s Con %d). Hit dice left: %d."):format(heal, r,
    HB.Mod(h.ab.con) >= 0 and "+" or "-", math.abs(HB.Mod(h.ab.con)), h.hitDice))
  return true
end
function HB.LongRest(h)
  h.hp = h.maxhp
  h.hitDice = h.lvl
  if h.cls == "wizard" then h.slots = SLOTS[h.lvl]; h.slots2 = SLOTS2[h.lvl]; h.slots3 = SLOTS3[h.lvl] end
  if h.cls == "fighter" then h.wind = 1; h.surge = h.lvl >= 2 and 1 or 0 end
  Say(h, "Long rest: full health, hit dice and abilities back.")
end

-- ===== Moving through the book =====
-- what a choice needs before it can be taken; returns ok, why (shown on a locked choice)
function HB.ChoiceShown(h, ch)
  if ch.onlyIf and not h.flags[ch.onlyIf] then return false end
  if ch.hideIf and h.flags[ch.hideIf] then return false end
  if ch.cls and ch.cls ~= h.cls and ch.clsHide then return false end
  return true
end
function HB.ChoiceOpen(h, ch)
  if ch.need and not ((h.bag[ch.need] or 0) > 0) then
    return false, "needs: " .. (HB.ITEMS[ch.need] and HB.ITEMS[ch.need].short or ch.need)
  end
  if ch.cost and h.gold < ch.cost then return false, ("needs %d gold"):format(ch.cost) end
  if ch.cls and ch.cls ~= h.cls then return false, HB.CLASSES[ch.cls].name .. " only" end
  return true
end
function HB.Choices(h, id)
  local p = HB.Page(id or h.page, h)
  local out = {}
  if not p then return out end
  for i, ch in ipairs(p.choices or {}) do
    if HB.ChoiceShown(h, ch) then out[#out + 1] = { i = i, ch = ch } end
  end
  return out
end

HB.ITEMS = {
  potion = { name = "Potion of Healing", short = "Potion", text = "Heals 2d4+2. Drink it here or in a fight.", color = "ffffff" },
  torch = { name = "Torch", short = "Torch", text = "Lights dark places and burns webs.", color = "1eff00" },
  oil = { name = "Lamp oil", short = "Lamp oil", text = "Relights a mine lantern, or burns.", color = "1eff00" },
  picks = { name = "Thieves' tools", short = "Tools", text = "You can try any lock.", color = "ffffff" },
  key = { name = "Foreman's brass key", short = "Brass key", text = "Harl Quell's key, from his desk.", color = "0070dd" },
  journal = { name = "Harl's journal", short = "Journal", text = "The foreman's last pages.", color = "0070dd" },
  map = { name = "Goblin map", short = "Map", text = "Scratched on hide: big water, gold light.", color = "1eff00" },
}

-- page effects, on arriving
local function Apply(h, on)
  if not on then return end
  local bits = {}
  if on.gold then h.gold = math.max(0, h.gold + on.gold); bits[#bits + 1] = (on.gold >= 0 and "+" or "") .. on.gold .. " gold" end
  if on.give then for k, n in pairs(on.give) do h.bag[k] = (h.bag[k] or 0) + n; bits[#bits + 1] = "+" .. (HB.ITEMS[k] and HB.ITEMS[k].name or k) end end
  if on.take then for k, n in pairs(on.take) do h.bag[k] = math.max(0, (h.bag[k] or 0) - n); if h.bag[k] == 0 then h.bag[k] = nil end end end
  if on.flag then
    if type(on.flag) == "table" then for _, f in ipairs(on.flag) do h.flags[f] = true end else h.flags[on.flag] = true end
  end
  if on.hurt then
    local d = HB.Roll(on.hurt)
    h.hp = math.max(1, h.hp - d)                       -- the story's knocks never kill: fights do that
    bits[#bits + 1] = ("-%d health"):format(d)
  end
  if on.heal then h.hp = math.min(h.maxhp, h.hp + (on.heal == "full" and h.maxhp or on.heal)) end
  if on.xp then
    local up = HB.GainXP(h, on.xp)
    bits[#bits + 1] = ("+%d XP"):format(on.xp)
    if up then bits[#bits + 1] = ("level %d! %s"):format(up, HB.LevelText(h)) end
  end
  -- a milestone: whatever the road, the hero is at least this level here (never above the book's cap)
  if on.milestone then
    local lv = math.min(on.milestone, HB.LevelCap(h))
    local need = HB.XP_LEVEL[lv] or 0
    if h.xp < need then
      local add = need - h.xp
      local up = HB.GainXP(h, add)
      bits[#bits + 1] = ("+%d XP"):format(add)
      if up then bits[#bits + 1] = ("level %d! %s"):format(up, HB.LevelText(h)) end
    end
  end
  return bits
end

-- a page may read differently after an earlier choice: alt = { { flag, text }, ... }, the first flag the hero has wins
function HB.PageText(h, p)
  if not p then return "" end
  if p.alt and h then
    for _, a in ipairs(p.alt) do if h.flags[a[1]] then return a[2] end end
  end
  return p.text
end

function HB.Enter(h, id, keepNote)
  local p = HB.Page(id, h)
  if not p then return false end
  h.page = id
  h.seen = h.seen or {}
  local first = not h.seen[id]
  h.seen[id] = true
  if p.camp then h.camp = id end
  local bits
  if first or p.repeatOn then bits = Apply(h, p.on) end
  if p.ending then
    local st = HB.Story(h)
    local b = HB.BookDB(h.book)
    b.endings[p.ending] = true
    b.done = true
    h.ended = p.ending
    local e = st and st.endingOf and st.endingOf[p.ending]
    if e and e.fatal then h.dead = true end
    -- the campaign log: one line per book the hero finished
    h.log = h.log or {}
    local last = h.log[#h.log]
    if not (last and last.book == h.book) then
      h.log[#h.log + 1] = { book = h.book, ending = p.ending, lvl = h.lvl, gold = h.gold }
    end
  end
  if bits and #bits > 0 then
    local s = table.concat(bits, ", ")
    h.note = (keepNote and h.note) and (h.note .. "  " .. s) or s
  elseif not keepNote then
    h.note = nil
  end
  return true
end

-- take choice number i (its place in the page's own list). Returns what happened: "page", "roll", "fight", "locked"
function HB.Choose(h, i)
  local p = HB.Page(h.page, h)
  local ch = p and p.choices and p.choices[i]
  if not ch then return "none" end
  if not HB.ChoiceShown(h, ch) then return "none" end
  local okc, why = HB.ChoiceOpen(h, ch)
  if not okc then Say(h, "You can't do that: " .. why .. "."); return "locked" end
  if ch.go == "_new" then return "new" end
  if ch.go == "_shelf" then return "shelf" end
  if ch.go == "_next" then return "next" end
  h.roll, h.fallen, h.rested = nil, nil, nil
  local plain = not (ch.check or ch.fight or ch.cost or ch.give or ch.take or ch.set or ch.rest)
  local from = h.page
  if ch.cost then h.gold = h.gold - ch.cost end
  if ch.give then for k, n in pairs(ch.give) do h.bag[k] = (h.bag[k] or 0) + n end end
  if ch.take then for k, n in pairs(ch.take) do h.bag[k] = math.max(0, (h.bag[k] or 0) - n); if h.bag[k] == 0 then h.bag[k] = nil end end end
  if ch.set then h.flags[ch.set] = true end
  if ch.rest == "long" then HB.LongRest(h); h.rested = true end
  if ch.check then
    local c = ch.check
    local dc = c.dc or HB.DC[c.diff or "medium"] or 13
    local adv = c.adv or (c.advIf and (h.flags[c.advIf] or (h.bag[c.advIf] or 0) > 0))
    if c.skill == "stealth" and h.cls == "rogue" and h.lvl >= 2 then adv = true end
    local r = HB.Check(h, c[1], c.skill, dc, { adv = adv })
    r.label = ch.t
    h.roll = r
    h.prev, h.canBack = nil, false
    HB.Enter(h, r.ok and ch.ok or ch.fail)
    h.lastRoll = HB.CheckLine(r)
    return "roll", r
  end
  if ch.fight then
    h.prev, h.canBack = nil, false
    HB.FightStart(h, ch.fight, ch.win, ch.flee)
    return "fight"
  end
  if ch.give or ch.cost then
    Say(h, ch.say or "Done.")
    if ch.go and ch.go ~= h.page then HB.Enter(h, ch.go, true) end
    h.prev, h.canBack = nil, false
    return "page"
  end
  local keep = ch.rest ~= nil
  HB.Enter(h, ch.go or h.page, keep)
  if plain and not (HB.Page(h.page, h) or {}).on then h.prev, h.canBack = from, true else h.prev, h.canBack = nil, false end
  return "page"
end

-- one step back, only after a plain move (never after a roll, a fight or a purchase: no taking a bad roll back)
function HB.Back(h)
  if not (h.canBack and h.prev) then return false end
  h.page, h.prev, h.canBack = h.prev, nil, false
  h.note, h.roll = nil, nil
  return true
end

function HB.DrinkPotion(h)
  if (h.bag.potion or 0) < 1 then return false, "No potion left." end
  if h.hp >= h.maxhp and not h.fight then return false, "You are not hurt." end
  h.bag.potion = h.bag.potion - 1; if h.bag.potion == 0 then h.bag.potion = nil end
  local heal, d = HB.Roll("2d4+2")
  h.hp = math.min(h.maxhp, h.hp + heal)
  local line = ("You drink a potion: 2d4+2 = %d health back."):format(heal)
  if not h.fight then Say(h, line) end
  return true, line
end

-- ===== Fights =====
function HB.FightStart(h, list, win, flee)
  local f = { foes = {}, round = 1, log = {}, win = win, flee = flee }
  for _, k in ipairs(type(list) == "table" and list or { list }) do
    local m = HB.MONSTERS[k]
    if m then
      local foe = { key = k, name = m.name, hp = m.hp, max = m.hp, ac = m.ac }
      f.foes[#f.foes + 1] = foe
    end
  end
  local n = #f.foes
  for i, foe in ipairs(f.foes) do if n > 1 then foe.name = foe.name .. " " .. string.char(64 + i) end end
  h.fight = f
  h.shield = nil
  f.log[1] = "|cffb9b2a2Round 1: your turn.|r"
  return f
end

local function Log(f, s) f.log[#f.log + 1] = s; while #f.log > 40 do table.remove(f.log, 1) end end
HB.FightLog = Log

function HB.Target(f)
  for _, foe in ipairs(f.foes) do if foe.hp > 0 then return foe end end
end

-- the hero's attack bonus and damage with the weapon (or a spell attack)
function HB.WeaponBonus(h)
  local w = HB.CLASSES[h.cls].weapon
  local ab = w.ab
  if h.cls == "rogue" then ab = "dex" end
  return HB.Mod(h.ab[ab]) + HB.Prof(h), HB.Mod(h.ab[ab]), w
end
function HB.CritOn(h) return (h.cls == "fighter" and h.lvl >= 3) and 19 or 20 end

-- one attack roll; returns hit, crit, the text "d20 16 + 5 = 21 vs AC 12"
local function AttackRoll(h, bonus, ac, adv)
  local r1 = HB.rand(20)
  local r2 = adv and HB.rand(20) or nil
  local keep = r2 and math.max(r1, r2) or r1
  local crit = keep >= HB.CritOn(h)
  local hit = crit or (keep ~= 1 and keep + bonus >= ac)
  local s = ("d20 %d%s %s %d = %d vs AC %d"):format(keep, r2 and (" (and " .. math.min(r1, r2) .. ")") or "",
    bonus >= 0 and "+" or "-", math.abs(bonus), keep + bonus, ac)
  return hit, crit, s
end
local function Damage(spec, crit)
  local n, sides, plus = spec:match("^(%d*)d(%d+)([%+%-]?%d*)$")
  n = tonumber(n) or 1
  if crit then n = n * 2 end
  return HB.Roll(n .. "d" .. sides .. (plus or ""))
end
local function Hurt(f, foe, dmg)
  foe.hp = math.max(0, foe.hp - dmg)
  if foe.hp == 0 then Log(f, ("|cff8fd16a%s falls.|r"):format(foe.name)) end
end

function HB.SpellDC(h) return 8 + HB.Mod(h.ab.int) + HB.Prof(h) end
function HB.WindBonus(h) return h.lvl end
function HB.SneakDice(h) return (h.lvl >= 5 and "3d6") or (h.lvl >= 3 and "2d6") or "1d6" end
function HB.FireBoltDice(h) return h.lvl >= 5 and "2d10" or "1d10" end
function HB.Attacks(h) return (h.cls == "fighter" and h.lvl >= 5) and 2 or 1 end

local function WeaponAttack(h, f, adv, sneak)
  local foe = HB.Target(f)
  if not foe then return end
  local bonus, m, w = HB.WeaponBonus(h)
  local hit, crit, s = AttackRoll(h, bonus, foe.ac, adv)
  if not hit then Log(f, ("You attack: %s, |cffff7a5cmiss|r."):format(s)); return end
  local base = math.max(1, (Damage(w.dice .. (m >= 0 and "+" or "") .. m, crit)))
  local dmg, extra = base, ""
  if h.cls == "rogue" and sneak then
    local sd = Damage(HB.SneakDice(h), crit)
    dmg = dmg + sd
    extra = (" + Sneak Attack %d"):format(sd)
  end
  Log(f, ("You attack: %s, |cff8fd16a%s|r. %s %d%s = |cffffffff%d damage|r."):format(s, crit and "critical hit" or "hit",
    w.name, base, extra, dmg))
  Hurt(f, foe, dmg)
end

-- the Attack action: one blow, two for a fighter of level 5 (Extra Attack)
local function AttackAction(h, f, adv, sneak)
  WeaponAttack(h, f, adv, sneak)
  for _ = 2, HB.Attacks(h) do if HB.Target(f) then WeaponAttack(h, f) end end
end

-- the foes' turn
local function FoesTurn(h, f)
  local dodged = false
  for _, foe in ipairs(f.foes) do
    local m = HB.MONSTERS[foe.key]
    for _ = 1, (m.multi or 1) do
    if foe.hp > 0 and h.hp > 0 then
      local ac = HB.ArmorClass(h) + (h.shield and 5 or 0)
      local r = HB.rand(20)
      local hit = r == 20 or (r ~= 1 and r + m.atk >= ac)
      local s = ("d20 %d + %d = %d vs your AC %d"):format(r, m.atk, r + m.atk, ac)
      if hit then
        local dmg = Damage(m.dmg, r == 20)
        local extra = ""
        if m.plus then local p = HB.Roll(m.plus); dmg = dmg + p; extra = (" + %d %s"):format(p, m.plusKind) end
        local dodge = ""
        if h.cls == "rogue" and h.lvl >= 5 and not dodged then
          dodged = true
          dmg = math.floor(dmg / 2)
          dodge = " Uncanny Dodge: halved."
        end
        h.hp = math.max(0, h.hp - dmg)
        Log(f, ("%s %s: %s, |cffff7a5chit|r. You take |cffffffff%d|r%s.%s"):format(foe.name, m.how, s, dmg, extra ~= "" and (" (" .. extra:sub(4) .. " included)") or "", dodge))
        if m.freeze and h.hp > 0 then
          local sv = HB.Check(h, "con", nil, m.freeze)
          if not sv.ok then
            f.frozen = true
            Log(f, ("Its touch numbs you: Con save %d vs %d, |cffff7a5cfailed|r. You lose your next turn."):format(sv.total, m.freeze))
          end
        end
      else
        Log(f, ("%s %s: %s, miss."):format(foe.name, m.how, s))
      end
    end
    end
  end
  h.shield = nil
end

-- what the hero can do this turn: { key, label, tag, tip, off }
function HB.FightActions(h)
  local f = h.fight
  if not f then return {} end
  local out = {}
  if f.frozen then
    out[1] = { key = "shake", label = "Shake off the numbness", tag = "lose this turn", tip = "The ghoul's touch froze you: this turn is lost." }
    return out
  end
  local bonus, _, w = HB.WeaponBonus(h)
  out[#out + 1] = { key = "attack", label = "Attack", tag = ("%s %s"):format(w.name, Signed(bonus)),
    tip = ("Roll a d20 %s against the foe's Armor Class. A 20 is a critical hit: double dice.%s"):format(Signed(bonus),
      HB.Attacks(h) > 1 and " Extra Attack: you strike twice." or "") }
  if h.cls == "rogue" then
    out[#out + 1] = { key = "hide", label = "Hide, then strike", tag = "Stealth check",
      tip = "Stealth check, need 12. Hidden: you attack with advantage and add Sneak Attack. Seen: a plain attack." }
  end
  if h.cls == "wizard" then
    out[#out + 1] = { key = "firebolt", label = "Fire Bolt", tag = HB.FireBoltDice(h) .. " fire",
      tip = ("A spell attack (d20 + Int + %d), %s fire. No slot needed."):format(HB.Prof(h), HB.FireBoltDice(h)) }
    out[#out + 1] = { key = "missile", label = "Magic Missile", tag = ("slots: %d"):format(h.slots or 0), off = (h.slots or 0) < 1,
      tip = "Three darts that never miss, 1d4+1 each. Uses a spell slot." }
    out[#out + 1] = { key = "shield", label = "Shield", tag = "+5 AC", off = (h.slots or 0) < 1,
      tip = "+5 Armor Class until your next turn, then a Fire Bolt. Uses a spell slot." }
    if h.lvl >= 3 then
      out[#out + 1] = { key = "ray", label = "Scorching Ray", tag = ("big slots: %d"):format(h.slots2 or 0), off = (h.slots2 or 0) < 1,
        tip = "Three rays, each a spell attack for 2d6 fire. Uses a 2nd-level slot." }
    end
    if h.lvl >= 5 then
      out[#out + 1] = { key = "fireball", label = "Fireball", tag = ("slots: %d"):format(h.slots3 or 0), off = (h.slots3 or 0) < 1,
        tip = ("8d6 fire on every foe; each makes a Dex save against %d for half. Uses a 3rd-level slot."):format(HB.SpellDC(h)) }
    end
  end
  if h.cls == "fighter" then
    out[#out + 1] = { key = "wind", label = "Second Wind", tag = h.wind == 1 and "ready" or "used", off = h.wind ~= 1,
      tip = ("Heal 1d10 + %d, then attack. Back after a rest."):format(HB.WindBonus(h)) }
    if h.lvl >= 2 then
      out[#out + 1] = { key = "surge", label = "Action Surge", tag = h.surge == 1 and "ready" or "used", off = h.surge ~= 1,
        tip = "Attack twice this turn. Back after a rest." }
    end
  end
  local n = h.bag.potion or 0
  out[#out + 1] = { key = "potion", label = "Drink potion", tag = n > 0 and (n .. " left") or "none", off = n < 1,
    tip = "Heals 2d4+2. Takes your turn." }
  if f.flee then
    out[#out + 1] = { key = "flee", label = "Run", tag = "Dex check", tip = "Acrobatics check, need 12. Fail: the foes strike as you turn." }
  end
  return out
end

local function SpellBonus(h) return HB.Mod(h.ab.int) + HB.Prof(h) end

local function SpellAttack(h, f, name, dice)
  local foe = HB.Target(f)
  if not foe then return end
  local hit, crit, s = AttackRoll(h, SpellBonus(h), foe.ac)
  if not hit then Log(f, ("%s: %s, |cffff7a5cmiss|r."):format(name, s)); return end
  local dmg = Damage(dice, crit)
  Log(f, ("%s: %s, |cff8fd16a%s|r. |cffffffff%d fire damage|r."):format(name, s, crit and "critical hit" or "hit", dmg))
  Hurt(f, foe, dmg)
end

-- do one action, then the foes answer. Returns "fight" (still on), "won", "lost", "fled"
function HB.FightAct(h, key)
  local f = h.fight
  if not f then return "none" end
  if key == "shake" then
    f.frozen = nil
    Log(f, "You force your limbs to move again.")
  elseif key == "attack" then
    AttackAction(h, f)
  elseif key == "hide" and h.cls == "rogue" then
    local r = HB.Check(h, "dex", "stealth", 12, { adv = h.lvl >= 2 })
    if r.ok then
      Log(f, ("You slip into the shadows: %s vs 12, |cff8fd16ahidden|r."):format(HB.CheckSum(r)))
      WeaponAttack(h, f, true, true)
    else
      Log(f, ("You try to hide: %s vs 12, |cffff7a5cseen|r."):format(HB.CheckSum(r)))
      WeaponAttack(h, f)
    end
  elseif key == "firebolt" and h.cls == "wizard" then
    SpellAttack(h, f, "Fire Bolt", HB.FireBoltDice(h))
  elseif key == "missile" and h.cls == "wizard" then
    if (h.slots or 0) < 1 then return "fight" end
    h.slots = h.slots - 1
    local foe = HB.Target(f)
    local t = 0
    for i = 1, 3 do t = t + HB.Roll("1d4+1") end
    Log(f, ("Magic Missile: three darts strike %s, |cffffffff%d force damage|r. Slots left: %d."):format(foe.name, t, h.slots))
    Hurt(f, foe, t)
  elseif key == "shield" and h.cls == "wizard" then
    if (h.slots or 0) < 1 then return "fight" end
    h.slots = h.slots - 1
    Log(f, ("You raise a Shield: +5 Armor Class until your next turn. Slots left: %d."):format(h.slots))
    SpellAttack(h, f, "Fire Bolt", HB.FireBoltDice(h))
  elseif key == "ray" and h.cls == "wizard" and h.lvl >= 3 then
    if (h.slots2 or 0) < 1 then return "fight" end
    h.slots2 = h.slots2 - 1
    for i = 1, 3 do if HB.Target(f) then SpellAttack(h, f, "Scorching Ray " .. i, "2d6") end end
  elseif key == "fireball" and h.cls == "wizard" and h.lvl >= 5 then
    if (h.slots3 or 0) < 1 then return "fight" end
    h.slots3 = h.slots3 - 1
    local dmg = HB.Roll("8d6")
    local dc = HB.SpellDC(h)
    Log(f, ("Fireball: 8d6 = |cffffffff%d fire|r. Slots left: %d."):format(dmg, h.slots3))
    for _, foe in ipairs(f.foes) do
      if foe.hp > 0 then
        local m = HB.MONSTERS[foe.key]
        local r = HB.rand(20)
        local sv = m.save or 1
        local okSave = r ~= 1 and (r == 20 or r + sv >= dc)
        local d = okSave and math.floor(dmg / 2) or dmg
        Log(f, ("%s: Dex save %d vs %d, %s: %d damage."):format(foe.name, r + sv, dc, okSave and "half" or "|cffff7a5cfailed|r", d))
        Hurt(f, foe, d)
      end
    end
  elseif key == "wind" and h.cls == "fighter" then
    if h.wind ~= 1 then return "fight" end
    h.wind = 0
    local heal = HB.Roll("1d10") + HB.WindBonus(h)
    h.hp = math.min(h.maxhp, h.hp + heal)
    Log(f, ("Second Wind: you heal |cff8fd16a%d|r."):format(heal))
    AttackAction(h, f)
  elseif key == "surge" and h.cls == "fighter" then
    if h.surge ~= 1 then return "fight" end
    h.surge = 0
    Log(f, "Action Surge!")
    AttackAction(h, f)
    if HB.Target(f) then AttackAction(h, f) end
  elseif key == "potion" then
    local okp, line = HB.DrinkPotion(h)
    if not okp then return "fight" end
    Log(f, line)
  elseif key == "flee" and f.flee then
    local r = HB.Check(h, "dex", "acrobatics", 12)
    if r.ok then
      Log(f, ("You run: %s vs 12, |cff8fd16aaway|r."):format(HB.CheckSum(r)))
      return HB.FightEnd(h, "fled")
    end
    Log(f, ("You try to run: %s vs 12, |cffff7a5cnot fast enough|r."):format(HB.CheckSum(r)))
  else
    return "fight"
  end
  if h.cls == "wizard" and key == "shield" then h.shield = true end
  if not HB.Target(f) then return HB.FightEnd(h, "won") end
  FoesTurn(h, f)
  if h.hp <= 0 then return HB.FightEnd(h, "lost") end
  f.round = f.round + 1
  Log(f, ("|cffb9b2a2Round %d: your turn.|r"):format(f.round))
  return "fight"
end

function HB.FightEnd(h, how)
  local f = h.fight
  h.fight = nil
  h.shield = nil
  h.lastFight = f
  if how == "won" then
    local xp = 0
    for _, foe in ipairs(f.foes) do xp = xp + (HB.MONSTERS[foe.key].xp or 0) end
    local up = HB.GainXP(h, xp)
    HB.Enter(h, f.win)
    local s = ("You win the fight: +%d XP."):format(xp)
    if up then s = s .. (" Level %d! %s"):format(up, HB.LevelText(h)) end
    h.note = h.note and (s .. "  " .. h.note) or s
    return "won"
  elseif how == "fled" then
    HB.Enter(h, f.flee)
    h.note = "You got away."
    return "fled"
  end
  -- fallen: you wake at the last camp with half your gold and half your health
  local lost = math.floor(h.gold / 2)
  h.gold = h.gold - lost
  h.hp = math.max(1, math.floor(h.maxhp / 2))
  h.fallen = true
  local st = HB.Story(h)
  h.page = h.camp or (st and st.firstCamp) or h.page
  h.note = ("You fell. You wake at %s, %d gold lighter."):format((HB.Page(h.page, h) or {}).place or "the last camp", lost)
  return "lost"
end

-- the endings in the book's order: { key, title, found, fatal }
function HB.EndingList(book)
  local out, st = {}, RL.HB_BOOKS[book or HB.BookId()] or RL.HB_STORY
  if not st then return out end
  local got = HB.BookDB(st.id).endings
  for _, e in ipairs(st.endings) do out[#out + 1] = { key = e.key, title = e.title, found = got[e.key] == true, fatal = e.fatal } end
  return out
end
function HB.EndingCount(book)
  local n, t = 0, 0
  for _, e in ipairs(HB.EndingList(book)) do t = t + 1; if e.found then n = n + 1 end end
  return n, t
end
function HB.EndingTitle(book, key)
  local st = RL.HB_BOOKS[book]
  local e = st and st.endingOf and st.endingOf[key]
  return e and e.title or key
end
function HB.PageNumber(id, h)
  local st = HB.Story(h)
  return st and st.number and st.number[id] or 0
end

-- ===== The campaign: from one book to the next =====
-- may this hero go on into book `to`? ok, or false and the reason in the player's words
function HB.CanContinue(h, to)
  local st = RL.HB_BOOKS[to]
  if not (h and st) then return false, "no such book" end
  if h.book == to then return true end
  if h.dead then return false, ("%s fell in %s."):format(h.name, (RL.HB_BOOKS[h.book] or {}).title or "the last book") end
  if st.after and h.book ~= st.after then
    local before = RL.HB_BOOKS[st.after]
    return false, ("First finish %s."):format(before and before.title or "the book before")
  end
  if not h.ended then return false, ("First finish %s."):format((RL.HB_BOOKS[h.book] or {}).title or "your book") end
  return true
end

-- the hero walks into the next book: level, XP, gold, bag and flags stay; hit dice, slots and health come back
function HB.ContinueTo(h, to)
  local okc, why = HB.CanContinue(h, to)
  if not okc then return false, why end
  if h.book == to then return true end
  local st = RL.HB_BOOKS[to]
  h.past = h.past or {}
  h.past[h.book] = h.ended
  h.book = to
  h.ended, h.fight, h.roll, h.prev, h.canBack, h.lastRoll, h.fallen = nil, nil, nil, nil, false, nil, nil
  h.seen = {}
  h.page, h.camp = st.start, st.firstCamp
  if st.remember then st.remember(h) end                 -- what the coast remembers: the book sets its flags
  HB.GainXP(h, 0)                                        -- XP kept past the last book's cap counts now
  HB.LongRest(h)
  HB.Enter(h, h.page)
  Say(h, ("%s walks into %s."):format(h.name, st.title))
  return true
end

-- a ready-made hero for a book (the book's `ready`: { xp, gold, bag, past, flags }), for players who skip the book before
function HB.ReadyHero(cls, to, name)
  local st = RL.HB_BOOKS[to]
  if not (st and HB.CLASSES[cls]) then return nil end
  local h = HB.NewHero(name, cls, nil, to)
  local r = st.ready or {}
  h.ready = true
  HB.GainXP(h, r.xp or 0)
  h.gold = r.gold or h.gold
  for k, n in pairs(r.bag or {}) do h.bag[k] = (h.bag[k] or 0) + n end
  for k, v in pairs(r.past or {}) do h.past[k] = v end
  for _, f in ipairs(r.flags or {}) do h.flags[f] = true end
  for b, e in pairs(r.past or {}) do h.log[#h.log + 1] = { book = b, ending = e, lvl = h.lvl, ready = true } end
  if st.remember then st.remember(h) end
  HB.LongRest(h)
  Say(h, ("%s the %s, a ready-made hero, walks into %s."):format(h.name, HB.CLASSES[cls].name, st.title))
  return h
end
