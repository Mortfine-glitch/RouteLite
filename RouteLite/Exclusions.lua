-- Content that belongs to another version of the game and does not exist in Forever.
-- QuestieDB's data also holds Season of Discovery's Nightmare Incursions event (the "Duskwood / Feralas / Hinterlands Mission"
-- quests, their Field Captains, quartermasters and scout). Forever does not have that event, so RouteLite leaves it all out:
-- of the quest lists, the zone recommendations, the chains, the dungeons and the places of interest.
-- /rlite sod            says whether it is hidden and how many quests were left out
-- /rlite sod show|hide  shows or hides it again (applied right away)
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
function RL.ExclusionsOn() return not (RouteLiteDB and RouteLiteDB.showOtherVersions == true) end

function RL.IsExcludedQuestName(name)
  if type(name) ~= "string" then return false end
  for _, prefix in ipairs(QUEST_PREFIXES) do
    if name:sub(1, #prefix) == prefix then return true end
  end
  return false
end

-- 0.48.1: quests WoW Forever does not have (Data/Forever.lua, from DonData: All The Things' Forever data and player
-- reports). On by default; /rlite forever show | hide.
function RL.ForeverFilterOn() return not (RouteLiteDB and RouteLiteDB.showNotForever == true) end
function RL.NotInForever(id)
  local f = RL.DATA and RL.DATA.FOREVER
  return f ~= nil and RL.ForeverFilterOn() and f.gone[id] ~= nil
end
local foreverOut = 0
function RL.ForeverOutCount() return foreverOut end

local cache = {}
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

function RL.ForeverCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)")
  local f = RL.DATA and RL.DATA.FOREVER
  if sub == "show" or sub == "hide" then
    if RouteLiteDB then RouteLiteDB.showNotForever = (sub == "show") or nil end
    for k in pairs(cache) do cache[k] = nil end
    foreverOut = 0
    if RL.AvailRebuild then RL.AvailRebuild() end
    if RL.PlacesReset then RL.PlacesReset() end
    if RL.DungeonsReset then RL.DungeonsReset() end
  end
  local n = 0
  for _ in pairs((f and f.gone) or {}) do n = n + 1 end
  RL.Print(("Quests WoW Forever does not have: %s (%d in the data, from DonData). Forever's own quest givers: %s. /rlite forever show | hide"):format(
    RL.ForeverFilterOn() and "hidden" or "shown", n, RL.ForeverFilterOn() and "used" or "not used"))
end

function RL.ExclusionsCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)")
  if sub == "show" or sub == "hide" then
    if RouteLiteDB then RouteLiteDB.showOtherVersions = (sub == "show") end
    for k in pairs(cache) do cache[k] = nil end
    -- applied right away: the quest lists, the places and the dungeons are built again from the data
    if RL.AvailRebuild then RL.AvailRebuild() end
    if RL.PlacesReset then RL.PlacesReset() end
    if RL.DungeonsReset then RL.DungeonsReset() end
    RL.Print(("Season of Discovery content (Nightmare Incursions): %s. Applied now."):format(sub == "show" and "shown" or "hidden"))
    return
  end
  local n = RL.AvailExcludedCount and RL.AvailExcludedCount() or 0
  RL.Print(("Season of Discovery content (Nightmare Incursions): %s. %d quest%s left out of the lists. /rlite sod show | hide to change."):format(
    RL.ExclusionsOn() and "hidden" or "shown", n, n == 1 and "" or "s"))
end
