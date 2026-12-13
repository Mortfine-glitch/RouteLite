-- Content that belongs to another version of the game and does not exist in Forever.
-- QuestieDB's data also holds Season of Discovery's Nightmare Incursions event (the "Duskwood / Feralas / Hinterlands Mission"
-- quests, their Field Captains, quartermasters and scout). Forever does not have that event, so RouteLite leaves it all out:
-- of the quest lists, the zone recommendations, the chains, the dungeons and the places of interest.
-- /rlite sod            how many quests were left out
-- 0.48.1: RouteLite is for WoW Forever only, so this is always on (no show / hide any more).
local _, RL = ...

-- quest names that start with one of these belong to the event ("Maxwell's Mission" or "Fillion's Mission" do not)
local QUEST_PREFIXES = {
  "Duskwood Mission", "Ashenvale Mission", "Feralas Mission", "Hinterlands Mission",
  "Fight the Nightmare Incursions", "Recover Incursion Field Report", "Nightmare Incursions:",
}
local NPC_NAMES = {
  ["Field Captain Palandar"] = true, ["Field Captain Hannalah"] = true, ["Field Captain Korlian"] = true, ["Field Captain Arunnel"] = true,
  ["Quartermaster Falinar"] = true, ["Quartermaster Kyleen"] = true, ["Quartermaster Alandra"] = true, ["Quartermaster Valdane"] = true,
  ["Emerald Warden"] = true, ["Dreamwarden Sanathel"] = true,
}

-- true while the other-version content is hidden (the default)
function RL.ExclusionsOn() return true end

function RL.IsExcludedQuestName(name)
  if type(name) ~= "string" then return false end
  for _, prefix in ipairs(QUEST_PREFIXES) do
    if name:sub(1, #prefix) == prefix then return true end
  end
  return false
end

-- 0.48.1: Classic + Forever quests (Data/Forever.lua, from DonData: All The Things' Forever data and player reports).
-- "always": quests Forever re-numbered (duplicates), never offers or never finished; always left out.
-- "strict": Classic quests Forever's data does not list; left out only with the strict switch (off by default).
function RL.ForeverFilterOn() return true end
function RL.ForeverStrictOn() return RouteLiteDB ~= nil and RouteLiteDB.foreverStrict == true end
function RL.NotInForever(id)
  local f = RL.DATA and RL.DATA.FOREVER
  if not f then return false end
  if f.always and f.always[id] then return true end
  return RL.ForeverStrictOn() and f.strict ~= nil and f.strict[id] ~= nil
end
local foreverOut = 0
function RL.ForeverOutCount() return foreverOut end

local cache = {}
local function CacheReset() cache = {}; foreverOut = 0 end
function RL.IsExcludedQuest(lib, id)
  if RL.NotInForever(id) then
    if cache[id] == nil then foreverOut = foreverOut + 1; cache[id] = "f" end
    return true
  end
  if not RL.ExclusionsOn() then return false end
  local c = cache[id]
  if c == "f" then c = nil end
  if c ~= nil then return c end
  local ok, name = pcall(lib.Quest.name, id)
  c = (ok and RL.IsExcludedQuestName(name)) or false
  cache[id] = c
  return c
end

function RL.IsExcludedNpcName(name)
  return RL.ExclusionsOn() and type(name) == "string" and NPC_NAMES[name] == true
end

local function Count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
function RL.ForeverStrictToggle(v)
  if not RouteLiteDB then return end
  if v == nil then v = not RL.ForeverStrictOn() end
  RouteLiteDB.foreverStrict = v and true or nil
  CacheReset()
  for _, name in ipairs({ "AvailRebuild", "PlacesReset", "DungeonsReset" }) do
    if RL[name] then pcall(RL[name]) end
  end
  for _, name in ipairs({ "AvailRefresh", "TrackerRefresh", "ZonesRefresh", "QuestMapRefresh", "SettingsRefresh" }) do
    if RL[name] then pcall(RL[name]) end
  end
  if RL.ArrowRetarget then pcall(RL.ArrowRetarget) end
  RL.Print(("Only quests in Forever's data (strict): %s."):format(RL.ForeverStrictOn() and "on" or "off"))
end

function RL.ForeverCommand(arg)
  arg = (arg or ""):lower()
  if arg == "strict" or arg == "on" then return RL.ForeverStrictToggle(true) end
  if arg == "all" or arg == "off" then return RL.ForeverStrictToggle(false) end
  local f = RL.DATA and RL.DATA.FOREVER
  RL.Print(("Classic + Forever quests: %d quests Forever re-numbered, never offers or never finished are always left out, and Forever's own quest givers are used (data from DonData)."):format(Count(f and f.always)))
  RL.Print(("Strict: %s. %d more Classic quests are not in Forever's data; /rlite forever strict leaves them out, /rlite forever all shows them."):format(RL.ForeverStrictOn() and "on" or "off", Count(f and f.strict)))
end

function RL.ExclusionsCommand()
  local n = RL.AvailExcludedCount and RL.AvailExcludedCount() or 0
  RL.Print(("Season of Discovery content (Nightmare Incursions) is not in WoW Forever: %d quest%s left out of the lists."):format(n, n == 1 and "" or "s"))
end
