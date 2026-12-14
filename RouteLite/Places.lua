-- Places of interest: the NPCs you need besides quests, closest first, with the way to them.
--   innkeepers, flight masters, stable masters, bankers, auctioneers, battlemasters, repair vendors, weapon masters,
--   profession trainers, and the vendors by what they SELL: ammo, reagents, trade supplies, recipes, food and drink,
--   poisons, general goods. A search box finds any NPC of the database by name.
-- QuestieDB provides everything: each NPC's service flags and title, where it stands, which side it is friendly to, and
-- (Item.vendors) which NPCs sell each item. Items are grouped by their class (projectile = ammo, reagent, trade goods,
-- recipe), so "ammo vendor" means an NPC that really sells arrows or bullets, whatever its title.
-- The search runs once per session, a little at a time; nothing here touches the game's own interface.
local _, RL = ...

local PROWS = 14
local frame, rows, offset, edit = nil, nil, 0, nil
local view, viewCat = "home", nil          -- what the window shows: "home", "cat" (one category) or "search"
local WALK_SPEED = 7                       -- yards per second, same estimate as the route

-- The NPC flags of this database are Questie's own (not the game's): found by looking at the titles that carry each bit.
local FLAG = { vendor = 4, flight = 8, trainer = 16, spirit = 32, inn = 128, bank = 256, battle = 2048, auction = 4096, stable = 8192, repair = 16384 }

-- key, label, help
local CATS = {
  { "inn",        "Innkeeper",                    "Set your hearthstone and rest." },
  { "flight",     "Flight master",                "Fly to other places you have discovered." },
  { "repair",     "Repair (armor and weapon vendors)", "Vendors that repair your gear." },
  { "ammo",       "Ammo vendors",                 "NPCs that sell arrows or bullets." },
  { "reagent",    "Reagent vendors",              "Class reagents: runes, ankhs, powders, candles..." },
  { "trade",      "Trade supplies",               "Thread, vials, dyes, flux, rods, spices and other crafting supplies." },
  { "camp",       "Camping supplies",             "Simple Wood, Flint and Tinder, Star Wood: what Forever's camping needs." },
  { "recipe",     "Recipe and pattern vendors",   "Profession recipes and patterns for sale." },
  { "food",       "Food and drink",               "Bakers, butchers, food and drink vendors." },
  { "general",    "General goods",                "General goods and supplies." },
  { "poison",     "Poison vendors",               "Poisons for rogues." },
  { "profession", "Profession trainers",          "Train alchemy, blacksmithing, cooking, first aid, mining..." },
  { "weapon",     "Weapon masters",               "Learn weapon skills." },
  { "stable",     "Stable master",                "Stable your pet." },
  { "bank",       "Banker",                       "Your bank." },
  { "auction",    "Auctioneer",                   "The auction house." },
  { "battle",     "Battlemaster",                 "Enter battlegrounds." },
  { "rare",       "Rare mobs",                    "Forever's rares: level, respawn time and loot on hover." },
  { "spirit",     "Spirit healers",               "Where a ghost can come back to life without its body." },
  { "vendor",     "Any vendor",                   "Every NPC that sells something." },
}
local CAT_LABEL, CAT_HELP = {}, {}
for _, c in ipairs(CATS) do CAT_LABEL[c[1]], CAT_HELP[c[1]] = c[2], c[3] end

-- words that mean a category, for /rlite poi <word>
local ALIASES = {
  inn = "inn", innkeeper = "inn", hearth = "inn", flight = "flight", fp = "flight", flightmaster = "flight", taxi = "flight",
  repair = "repair", ammo = "ammo", arrows = "ammo", bullets = "ammo", reagent = "reagent", reagents = "reagent",
  trade = "trade", supplies = "trade", camp = "camp", camping = "camp", wood = "camp", tinder = "camp", recipe = "recipe", recipes = "recipe", pattern = "recipe", patterns = "recipe",
  food = "food", drink = "food", water = "food", general = "general", goods = "general", poison = "poison", poisons = "poison",
  profession = "profession", professions = "profession", weapon = "weapon", weapons = "weapon", stable = "stable",
  bank = "bank", banker = "bank", auction = "auction", ah = "auction", auctioneer = "auction", battle = "battle",
  battlemaster = "battle", pvp = "battle", rare = "rare", rares = "rare", spirit = "spirit", healer = "spirit", graveyard = "spirit", vendor = "vendor", vendors = "vendor", shop = "vendor",
}

-- Forever's camping needs these three reagent-class items; they are sold almost everywhere and are not class reagents
local CAMPING = { ["Simple Wood"] = true, ["Flint and Tinder"] = true, ["Star Wood"] = true }
local RECIPE_PROF = { [1] = "Leatherworking", [2] = "Tailoring", [3] = "Engineering", [4] = "Blacksmithing", [5] = "Cooking",
                      [6] = "Alchemy", [7] = "First Aid", [8] = "Enchanting", [9] = "Fishing" }
local PROFESSIONS = { "alchemy", "blacksmithing", "cooking", "enchanting", "engineering", "first aid", "fishing", "herbalism",
                      "leatherworking", "mining", "skinning", "tailoring", "poisons", "lockpicking" }
local RANKS = { apprentice = true, journeyman = true, expert = true, artisan = true, master = true, grand = true }
local CRAFTERS = { "blacksmith", "alchemist", "leatherworker", "tailor", "engineer", "enchanter", "herbalist", "cook",
                   "miner", "skinner", "fisherman", "armorsmith", "weaponsmith", "gnomish engineer", "goblin engineer" }

local state = { phase = "idle", done = 0, total = 0, members = {}, byId = {}, waiting = {} }
local npcIds, side = nil, "H"

-- ===== Search of the database =====
local function Has(s, part) return s:find(part, 1, true) ~= nil end

-- Lua 5.1 (the game's) has no bit operators: a flag is set when its bit is odd after dividing
local function Flag(flags, bit) return math.floor(flags / bit) % 2 == 1 end

-- categories an NPC belongs to from its flags and title: key -> short text
local function TitleCats(flags, sub)
  local out = {}
  local t = (sub or ""):lower()
  if Flag(flags, FLAG.inn) or t == "innkeeper" or t == "assistant innkeeper" then out.inn = (sub ~= "" and sub) or "Innkeeper" end
  if Flag(flags, FLAG.flight) then out.flight = sub end
  if Flag(flags, FLAG.stable) or t == "stable master" then out.stable = sub end
  if Flag(flags, FLAG.bank) or t == "banker" then out.bank = sub end
  if Flag(flags, FLAG.auction) then out.auction = sub end
  if Flag(flags, FLAG.battle) or t:sub(-12) == "battlemaster" then out.battle = sub end
  if Flag(flags, FLAG.repair) then out.repair = sub end
  if Flag(flags, FLAG.spirit) or t == "spirit healer" then out.spirit = (sub ~= "" and sub) or "Spirit Healer" end
  if Flag(flags, FLAG.vendor) then out.vendor = sub end
  if t == "weapon master" then out.weapon = sub end
  if Has(t, "reagent") then out.reagent = sub end
  if t == "bowyer" or t == "gunsmith" or Has(t, "ammunition") or t == "ammo vendor" then out.ammo = sub end
  if t == "food & drink" or t == "food & drink vendor" or t == "baker" or t == "butcher" then out.food = sub end
  if t == "general goods" or t == "general goods vendor" or t == "general supplies" or t == "general merchant" then out.general = sub end
  if (Has(t, "supplies") and not Has(t, "general")) or Has(t, "trade goods") or Has(t, "supplier") then out.trade = sub end
  -- profession trainers: "Alchemy Trainer", "Journeyman Blacksmith", "Expert Alchemist"...
  if t ~= "" then
    for _, p in ipairs(PROFESSIONS) do
      if t == p .. " trainer" then out.profession = sub end
    end
    local rank, rest = t:match("^(%a+) (.+)$")
    if rank and RANKS[rank] then
      for _, c in ipairs(CRAFTERS) do if rest == c then out.profession = sub end end
    end
  end
  return out
end

local function AddSeller(sellers, npc, cat, tag, name)
  local per = sellers[npc]
  if not per then per = {}; sellers[npc] = per end
  local c = per[cat]
  if not c then c = { n = 0, tags = {}, tagList = {}, names = {} }; per[cat] = c end
  c.n = c.n + 1
  if tag and not c.tags[tag] then c.tags[tag] = true; c.tagList[#c.tagList + 1] = tag end
  if name and #c.names < 3 then c.names[#c.names + 1] = name end
end

-- start the search (once per session); cb is called when it is over
function RL.PlacesEnsure(cb)
  if state.phase == "done" then if cb then cb() end; return true end
  if cb then state.waiting[#state.waiting + 1] = cb end
  if state.phase ~= "idle" then return false end

  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Npc and lib.Npc.GetAllIds and lib.Item and lib.Item.GetAllIds and RL.FirstSpawn) then
    state.phase = "failed"; return false
  end
  local function List(src)
    local ok, all = pcall(src.GetAllIds)
    if not (ok and type(all) == "table") then return nil end
    local ids = {}
    if #all > 0 then for i = 1, #all do ids[i] = all[i] end
    else for k in pairs(all) do if type(k) == "number" then ids[#ids + 1] = k end end end
    return ids
  end
  local itemIds, npcList = List(lib.Item), List(lib.Npc)
  if not (itemIds and npcList) then state.phase = "failed"; return false end
  npcIds = npcList
  side = (UnitFactionGroup and UnitFactionGroup("player") == "Alliance") and "A" or "H"

  local sellers = {}
  state.phase, state.done, state.total = "items", 0, #itemIds + #npcList
  local function Call(tbl, fname, id)
    local f = tbl and tbl[fname]
    if not f then return nil end
    local ok, v = pcall(f, id)
    if ok then return v end
    return nil
  end

  local pos = 1
  local function items()
    local last = math.min(pos + 399, #itemIds)
    for i = pos, last do
      local id = itemIds[i]
      local cls = Call(lib.Item, "class", id)
      local sub = Call(lib.Item, "subClass", id)
      local cat, tag
      if cls == 6 and (sub == 2 or sub == 3) then cat, tag = "ammo", (sub == 2) and "arrows" or "bullets"
      elseif cls == 5 then
        local nm = Call(lib.Item, "name", id)
        cat = CAMPING[nm] and "camp" or "reagent"
      elseif cls == 7 then cat = "trade"
      elseif cls == 9 and RECIPE_PROF[sub] then cat, tag = "recipe", RECIPE_PROF[sub]      -- (class 9 sub 0 = books such as demon grimoires)
      elseif cls == 0 then cat = "maybe" end
      if cat then
        local vend = Call(lib.Item, "vendors", id)
        if type(vend) == "table" and #vend > 0 then
          local name = Call(lib.Item, "name", id)
          if cat == "maybe" then
            if sub == 5 then cat = "food"
            elseif type(name) == "string" and name:match("^[%a%-]+ Poison[ IVX]*$") then cat = "poison"     -- not "Rune of the Poisoned Blade"
            else cat = nil end
          end
          if cat then for _, npc in ipairs(vend) do AddSeller(sellers, npc, cat, tag, name) end end
        end
      end
    end
    pos, state.done = last + 1, last
    if pos <= #itemIds then C_Timer.After(0, items) else pos = 1; state.phase = "npcs"; RL.PlacesStep() end
  end

  -- the number of different items an NPC must sell to count in a category (a single common item does not make a specialist)
  local NEED = { ammo = 1, reagent = 2, camp = 2, trade = 3, recipe = 1, food = 1, poison = 1 }

  function RL.PlacesStep()
    local last = math.min(pos + 399, #npcIds)
    for i = pos, last do
      local id = npcIds[i]
      local friendly = Call(lib.Npc, "friendlyToFaction", id)
      if type(friendly) == "string" and friendly:find(side, 1, true) then
        local flags = tonumber(Call(lib.Npc, "npcFlags", id)) or 0
        local sub = Call(lib.Npc, "subName", id)
        sub = (type(sub) == "string") and sub or ""
        local cats = TitleCats(flags, sub)
        -- the spirit healer flag of this database is read from Questie's own list; the name backs it up
        if not cats.spirit and Call(lib.Npc, "name", id) == "Spirit Healer" then cats.spirit = "Spirit Healer" end
        local sold = sellers[id]
        if sold then
          for cat, c in pairs(sold) do
            if c.n >= (NEED[cat] or 1) then
              local text
              if cat == "ammo" or cat == "recipe" then text = table.concat(c.tagList, ", ")
              else text = table.concat(c.names, ", ") end
              cats[cat] = (text ~= "" and text) or cats[cat] or sub
            end
          end
        end
        if next(cats) then
          local spot = RL.FirstSpawn(lib, { id })
          if spot and not (RL.IsOtherStartZone and RL.IsOtherStartZone(spot.map))
              and not (RL.IsExcludedNpcName and RL.IsExcludedNpcName(spot.npc)) then
            local rec = { id = id, name = spot.npc or ("NPC " .. id), map = spot.map, x = spot.x, y = spot.y, sub = sub, cats = cats }
            state.byId[id] = rec
            for cat in pairs(cats) do
              local list = state.members[cat]
              if not list then list = {}; state.members[cat] = list end
              list[#list + 1] = rec
            end
          end
        end
      end
    end
    state.done = #itemIds + last
    pos = last + 1
    if pos <= #npcIds then
      C_Timer.After(0, RL.PlacesStep)
    else
      pcall(RL.PlacesAddForever)
      state.phase = "done"
      for _, fn in ipairs(state.waiting) do pcall(fn) end
      state.waiting = {}
      if RL.PlacesRefresh then pcall(RL.PlacesRefresh) end
    end
  end

  items()
  return state.phase == "done"
end

-- 0.49: what Forever's data adds (Data\ForeverPlaces.lua): a service place where the quest data has none of that kind
-- within 3 map percent (a Forever inn, flight master, trainer...), and the rares
local NEAR = 3
function RL.PlacesAddForever()
  local function Add(rec)
    for cat in pairs(rec.cats) do
      local list = state.members[cat]
      if not list then list = {}; state.members[cat] = list end
      list[#list + 1] = rec
    end
  end
  local added = 0
  for _, rec in ipairs(RL.FServicePlaces and RL.FServicePlaces(side) or {}) do
    local cat = next(rec.cats)
    local near = false
    for _, o in ipairs(state.members[cat] or {}) do
      if o.map == rec.map and math.abs(o.x - rec.x) <= NEAR and math.abs(o.y - rec.y) <= NEAR then near = true; break end
    end
    if not near then Add(rec); added = added + 1 end
  end
  for _, rec in ipairs(RL.FRarePlaces and RL.FRarePlaces() or {}) do Add(rec) end
  state.foreverAdded = added
end
function RL.PlacesForeverAdded() return state.foreverAdded or 0 end

-- forget everything found and search again next time (after the other-version filter was switched)
function RL.PlacesReset()
  if state.phase == "items" or state.phase == "npcs" then return false end
  state = { phase = "idle", done = 0, total = 0, members = {}, byId = {}, waiting = {} }
  npcIds = nil
  return true
end

function RL.PlacesReady() return state.phase == "done" end
function RL.PlacesPercent()
  if state.phase == "idle" then return nil end
  if state.phase == "done" then return 100 end
  return math.floor(state.done / math.max(state.total, 1) * 100)
end
function RL.PlacesCategories() return CATS end
function RL.PlacesCount(cat) local l = state.members[cat]; return l and #l or 0 end

-- ===== Ranking: the closest first =====
local function Rank(list, n)
  local here = C_Map.GetBestMapForUnit("player")
  local px, py, w, h
  if here and RL.PlayerPos then px, py = RL.PlayerPos(here) end
  if here and RL.MapSize then w, h = RL.MapSize(here) end
  local costByMap, stepsByMap = {}, {}
  local out = {}
  for _, t in ipairs(list or {}) do
    local e = { id = t.id, name = t.name, map = t.map, x = t.x, y = t.y, sub = t.sub, cats = t.cats }
    if t.map == here then
      e.kind = "here"
      if px and w then e.dist = (((t.x / 100 - px) * w) ^ 2 + ((t.y / 100 - py) * h) ^ 2) ^ 0.5 end
      e.cost = (e.dist or 0) / WALK_SPEED
    else
      if costByMap[t.map] == nil then
        local c = RL.TravelCost and RL.TravelCost(here, t.map)
        local plan = RL.TravelPlan and RL.TravelPlan(here, t.map)
        if c and plan then costByMap[t.map], stepsByMap[t.map] = c, #plan else costByMap[t.map] = false end
      end
      local c = costByMap[t.map]
      if c then e.kind, e.cost, e.steps = "trip", c, stepsByMap[t.map] else e.kind, e.cost = "noroute", 1e9 end
    end
    out[#out + 1] = e
  end
  table.sort(out, function(a, b)
    if a.cost ~= b.cost then return a.cost < b.cost end
    return a.name < b.name
  end)
  if n then while #out > n do table.remove(out) end end
  return out
end

function RL.PlacesNearest(cat, n)
  if state.phase ~= "done" then return nil end
  return Rank(state.members[cat], n)
end

local function Where(t) return ("%s (%.1f, %.1f)"):format(RL.MapName(t.map), t.x, t.y) end
local function Distance(e)
  if e.kind == "here" then
    if not e.dist then return "|cff40ff40this zone|r" end
    return ("|cff40ff40%d yd|r |cff9d9d9d(%d s)|r"):format(math.floor(e.dist + 0.5), math.floor(e.cost + 0.5))
  elseif e.kind == "trip" then
    return ("|cffffd100%d step%s|r"):format(e.steps, e.steps > 1 and "s" or "")
  end
  return "|cffff5050no known route|r"
end
RL.PlacesWhere, RL.PlacesDistance = Where, Distance

function RL.GoToPlace(t)
  local label = ("go to %s (%s)"):format(t.name, RL.MapName(t.map))
  local how = RL.GoToPoint(t.map, t.x, t.y, label)
  if how == "waypoint" then RL.Print(("Waypoint set: %s."):format(label)) end
  return how
end

-- ===== Search by name (any NPC of the database) =====
local search = { text = nil, running = false, results = nil }

function RL.PlacesSearch(text)
  text = (type(text) == "string") and text:lower():match("^%s*(.-)%s*$") or ""
  if #text < 2 then return end
  local lib = RL.Lib and RL.Lib()
  if not (lib and lib.Npc and lib.Npc.GetAllIds and RL.FirstSpawn) then return end
  RL.PlacesEnsure()
  local ids = npcIds
  if not ids then
    local ok, all = pcall(lib.Npc.GetAllIds)
    if not (ok and type(all) == "table") then return end
    ids = {}
    if #all > 0 then for i = 1, #all do ids[i] = all[i] end else for k in pairs(all) do ids[#ids + 1] = k end end
  end
  search = { text = text, running = true, results = {}, done = 0, total = #ids }
  view, offset = "search", 0
  local mine = search
  local sideLetter = (UnitFactionGroup and UnitFactionGroup("player") == "Alliance") and "A" or "H"
  local pos = 1
  local function step()
    if search ~= mine then return end                     -- a newer search replaced this one
    local last = math.min(pos + 799, #ids)
    for i = pos, last do
      local id = ids[i]
      local okN, name = pcall(lib.Npc.name, id)
      if okN and type(name) == "string" and name:lower():find(text, 1, true) and not (RL.IsExcludedNpcName and RL.IsExcludedNpcName(name)) then
        local okF, friendly = pcall(lib.Npc.friendlyToFaction, id)
        if okF and type(friendly) == "string" and friendly:find(sideLetter, 1, true) then
          local spot = RL.FirstSpawn(lib, { id })
          if spot and not (RL.IsOtherStartZone and RL.IsOtherStartZone(spot.map)) then
            local okS, sub = pcall(lib.Npc.subName, id)
            mine.results[#mine.results + 1] = { id = id, name = name, map = spot.map, x = spot.x, y = spot.y, sub = okS and sub or nil }
          end
        end
      end
    end
    pos, mine.done = last + 1, last
    if pos <= #ids then C_Timer.After(0, step) else mine.running = false end
    if RL.PlacesRefresh then pcall(RL.PlacesRefresh) end
  end
  step()
end

-- ===== Window =====

local function Go(t)
  local how = RL.GoToPlace(t)
  if how == "trip" and frame then frame:Hide() end
end

local function PlaceRow(t, i, extra)
  local info = extra and extra ~= "" and ("  |cff66ccff" .. extra .. "|r") or ""
  return {
    text = ("%s%s|r  |cff9d9d9d%s|r%s"):format(i == 1 and "|cff40ff40" or "|cffffffff", t.name, Where(t), info),
    right = Distance(t), onClick = function() Go(t) end, share = t,
  }
end

local function Progress()
  local pct = RL.PlacesPercent()
  return { text = ("|cff9d9d9dLooking through the database%s...|r"):format(pct and (" " .. pct .. "%") or "") }
end

local function HomeLines()
  local _, faction = UnitClass("player"), UnitFactionGroup and UnitFactionGroup("player") or ""
  local lines = { { text = ("|cffffd100Places of interest|r  %s  |cff9d9d9d(click a category, or type a name above)|r"):format(faction) } }
  if state.phase ~= "done" then
    if state.phase == "failed" then lines[#lines + 1] = { text = "|cffff5050The quest data is not ready: cannot list places.|r" }
    else lines[#lines + 1] = Progress() end
    return lines
  end
  for _, c in ipairs(CATS) do
    local key, label = c[1], c[2]
    local n = RL.PlacesCount(key)
    if n > 0 then
      local near = Rank(state.members[key], 1)[1]
      lines[#lines + 1] = {
        text = ("|cffffffff%s|r |cff9d9d9d(%d)|r"):format(label, n),
        right = near and ("%s  %s"):format(near.name:sub(1, 22), Distance(near)) or "",
        onClick = function() view, viewCat, offset = "cat", key, 0; RL.PlacesRefresh() end,
      }
    end
  end
  return lines
end

local function CatLines()
  local key = viewCat
  local lines = { { text = ("|cffffd100%s|r |cff9d9d9d(%d)|r"):format(CAT_LABEL[key] or key, RL.PlacesCount(key)) } }
  lines[#lines + 1] = { text = "|cff9d9d9d" .. (CAT_HELP[key] or "") .. " Click one to go there.|r" }
  local list = Rank(state.members[key], 80)
  for i, t in ipairs(list) do
    lines[#lines + 1] = PlaceRow(t, i, t.cats and t.cats[key] or nil)
  end
  return lines
end

local function SearchLines()
  local lines = { { text = ("|cffffd100Search:|r %s"):format(search.text or "") } }
  if search.running then lines[#lines + 1] = { text = ("|cff9d9d9dSearching... %d%%|r"):format(math.floor((search.done or 0) / math.max(search.total or 1, 1) * 100)) } end
  local list = Rank(search.results or {}, 80)
  if #list == 0 and not search.running then
    lines[#lines + 1] = { text = "|cff9d9d9dNo NPC with that name for your side (or it has no known position).|r" }
  end
  for i, t in ipairs(list) do lines[#lines + 1] = PlaceRow(t, i, t.sub) end
  return lines
end

function RL.PlacesRefresh()
  if RL.SkinFontsSoon then RL.SkinFontsSoon() end     -- 0.53.1: new rows get the skin lettering
  if not (frame and frame:IsShown()) then return end
  local lines
  if view == "search" then lines = SearchLines()
  elseif view == "cat" and viewCat then lines = CatLines()
  else lines = HomeLines() end
  local maxOffset = math.max(0, #lines - PROWS)
  if offset > maxOffset then offset = maxOffset end
  if frame.scrollBar then frame.scrollBar.Update(offset, #lines) end
  frame.homeBtn:SetText(view == "home" and "All places" or "< All places")
  for i, row in ipairs(rows) do
    local l = lines[offset + i]
    if l then
      -- a line with no figures on the right gets the whole row, so nothing is cut short
      row.text:SetWidth((l.right and l.right ~= "") and 352 or 530)
      row.text:SetText(l.text or ""); row.right:SetText(l.right or ""); row.onClick = l.onClick; row.share = l.share; row:Show()
    else row:Hide(); row.onClick = nil; row.share = nil end
  end
end

local function EnsureFrame()
  if frame then return end
  frame = CreateFrame("Frame", "RouteLitePlaces", UIParent, "BackdropTemplate")
  if RL.PanelBind then RL.PanelBind("places", frame) end
  frame:SetSize(560, 56 + PROWS * 16)
  frame:SetFrameStrata("DIALOG")
  -- to the left of the guide: the quest window is docked under it, and the game's own tracker owns the right side
  if RL.frame then frame:SetPoint("TOPRIGHT", RL.frame, "TOPLEFT", -6, 0) else frame:SetPoint("CENTER") end
  if RL.Style then RL.Style(frame, 0.92) end
  frame.homeBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.homeBtn:SetSize(100, 18); frame.homeBtn:SetPoint("TOPLEFT", 8, -5)
  frame.homeBtn:SetScript("OnClick", function() view, viewCat, offset = "home", nil, 0; RL.PlacesRefresh() end)
  edit = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  edit:SetSize(220, 18); edit:SetPoint("TOPLEFT", 122, -5)
  edit:SetAutoFocus(false); edit:SetMaxLetters(32)
  local function submit(self)
    local text = self:GetText()
    if type(text) == "string" and #text >= 2 then view, offset = "search", 0; RL.PlacesSearch(text); RL.PlacesRefresh() end
    self:ClearFocus()
  end
  edit:SetScript("OnEnterPressed", submit)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("BOTTOMLEFT", 10, 8)
  hint:SetText("|cff9d9d9dType a name and press Enter. Click: go there. Shift-click: share it in party chat.|r")
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta); RL.PlacesRefresh() end)
  if RL.ScrollBarAdd then RL.ScrollBarAdd(frame, 26, PROWS, 16) end
  rows = {}
  for i = 1, PROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(542, 16); b:SetPoint("TOPLEFT", 8, -26 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT"); b.text:SetJustifyH("LEFT"); b.text:SetWidth(352); b.text:SetWordWrap(false)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.right:SetPoint("RIGHT"); b.right:SetJustifyH("RIGHT"); b.right:SetWidth(186); b.right:SetWordWrap(false)
    b:SetScript("OnClick", function(self)
      if self.share and IsShiftKeyDown and IsShiftKeyDown() and RL.ShareSpot then RL.ShareSpot(self.share.map, self.share.x, self.share.y, self.share.name)
      elseif self.onClick then self.onClick() end
    end)
    rows[i] = b
  end
  frame:Hide()
end

function RL.PlacesFrame() return frame end

function RL.PlacesToggle()
  EnsureFrame()
  if frame:IsShown() then frame:Hide(); return end
  offset = 0
  frame:Show()
  RL.PlacesRefresh()
  RL.PlacesEnsure(function() RL.PlacesRefresh() end)
end
function RL.PlacesIsShown() return frame ~= nil and frame:IsShown() end

-- /rlite poi                  open the list
-- /rlite poi ammo             one category (ammo, reagent, trade, inn, flight, repair, food, bank, ah, stable...)
-- /rlite poi go ammo          route to the closest of a category
-- /rlite poi <name>           search every NPC by name
function RL.PlacesCommand(arg)
  arg = (arg or ""):match("^%s*(.-)%s*$")
  local go, rest = arg:match("^go%s+(.+)$")
  local word = (go or arg):lower()
  local cat = ALIASES[word]
  if arg == "" then RL.PlacesToggle(); return end
  if go then
    if not cat then RL.Print("No place type called \"" .. tostring(go or arg) .. "\". Try: inn, flight, repair, ammo, reagent, trade, recipe, food, general, poison, profession, weapon, stable, bank, ah, battle, vendor."); return end
    local function run()
      local best = RL.PlacesNearest(cat, 1)
      if best and best[1] then RL.GoToPlace(best[1]) else RL.Print("None found for your side: " .. (CAT_LABEL[cat] or cat) .. ".") end
    end
    if RL.PlacesEnsure() then run() else RL.PlacesEnsure(run); RL.Print("Finding places near you... one moment.") end
    return
  end
  EnsureFrame()
  if not frame:IsShown() then frame:Show() end
  if cat then view, viewCat, offset = "cat", cat, 0
  else view, offset = "search", 0; RL.PlacesSearch(arg) end
  RL.PlacesEnsure(function() RL.PlacesRefresh() end)
  RL.PlacesRefresh()
end
