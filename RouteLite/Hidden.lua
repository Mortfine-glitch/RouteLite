-- 0.47.9: quests you cannot take. Forever changed some quests (a new start, a reputation, a holiday...) that the quest
-- data still offers. Two ways to get rid of them, both for this character only:
--  * by hand: right-click the quest in the quest list;
--  * learned: when you talk to a quest giver and the game does not offer a quest RouteLite expected from them (you
--    have the level, it is not a grey quest the game may keep out of sight), that quest is hidden. Talk to them again
--    later and they offer it: it comes back by itself.
-- Settings > Quests lists them, with a button to bring each one (or all) back.
-- /rlite hidden            lists them in chat
-- /rlite hidden clear      brings them all back
-- /rlite hidden learn      turns the learning from quest givers on or off
local _, RL = ...

local function DB()
  if not RouteLiteDB then return nil end
  RouteLiteDB.hiddenQuests = RouteLiteDB.hiddenQuests or {}
  return RouteLiteDB.hiddenQuests
end

function RL.QuestHidden(id)
  local h = RouteLiteDB and RouteLiteDB.hiddenQuests
  return h ~= nil and id ~= nil and h[id] ~= nil
end

function RL.LearnGiversOn() return not (RouteLiteDB and RouteLiteDB.learnGivers == false) end
function RL.LearnGiversToggle()
  if not RouteLiteDB then return end
  RouteLiteDB.learnGivers = not RL.LearnGiversOn()
  RL.Print(("Learn from quest givers: %s."):format(RL.LearnGiversOn() and "on" or "off"))
end

-- every list, the arrow and the map follow the change right away
local function Changed()
  if RL.LogChanged then RL.LogChanged() end
  for _, name in ipairs({ "AvailRefresh", "TrackerRefresh", "ZonesRefresh", "DungeonsRefresh", "QuestMapRefresh", "SettingsRefresh" }) do
    if RL[name] then pcall(RL[name]) end
  end
  if RL.ArrowRetarget then pcall(RL.ArrowRetarget) end
end

local function Name(id)
  local n = RL.QuestNameById and RL.QuestNameById(id)
  return (type(n) == "string" and n ~= "") and n or ("quest " .. tostring(id))
end

-- how = "hand" (you hid it) or "giver" (its giver did not offer it); npc = the giver's name
function RL.QuestHide(id, how, npc, quiet)
  id = tonumber(id)
  local h = DB()
  if not (id and h) or h[id] then return false end
  h[id] = { how = how or "hand", npc = npc, lvl = UnitLevel and UnitLevel("player") or nil }
  if not quiet then
    if how == "giver" then
      RL.Print(("%s did not offer you \"%s\": it is hidden for this character. Settings > Quests > Hidden quests to bring it back."):format(
        npc or "The quest giver", Name(id)))
    else
      RL.Print(("\"%s\" is hidden for this character. Settings > Quests > Hidden quests to bring it back."):format(Name(id)))
    end
  end
  Changed()
  return true
end

function RL.QuestUnhide(id, quiet)
  local h = DB()
  if not (h and h[id]) then return false end
  h[id] = nil
  if not quiet then RL.Print(("\"%s\" is back in your quest lists."):format(Name(id))) end
  Changed()
  return true
end

function RL.QuestUnhideAll()
  local h = DB()
  if not h then return 0 end
  local n = 0
  for id in pairs(h) do h[id] = nil; n = n + 1 end
  RL.Print(("%d hidden quest%s back in your lists."):format(n, n == 1 and " is" or "s are"))
  Changed()
  return n
end

-- { { id, name, how, npc }... } by name
function RL.HiddenQuestList()
  local out = {}
  for id, v in pairs((RouteLiteDB and RouteLiteDB.hiddenQuests) or {}) do
    out[#out + 1] = { id = id, name = Name(id), how = type(v) == "table" and v.how or "hand", npc = type(v) == "table" and v.npc or nil }
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- ===== learning from quest givers =====
local function NpcId()
  local guid = UnitGUID and UnitGUID("npc")
  if type(guid) ~= "string" then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  if kind ~= "Creature" then return nil end
  return tonumber(id)
end

-- what the window that just opened offers: { ids = { [id] = true }, names = { [lower name] = true } }, or nil when it
-- cannot be read (then nothing is learned)
local function Offered(event)
  local o = { ids = {}, names = {} }
  if event == "GOSSIP_SHOW" then
    if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return nil end
    local ok, list = pcall(C_GossipInfo.GetAvailableQuests)
    if not ok or type(list) ~= "table" then return nil end
    for _, q in ipairs(list) do
      if q.questID then o.ids[q.questID] = true end
      if type(q.title) == "string" then o.names[q.title:lower()] = true end
    end
  else
    if not (GetNumAvailableQuests and GetAvailableTitle) then return nil end
    local ok, n = pcall(GetNumAvailableQuests)
    if not ok or type(n) ~= "number" then return nil end
    for i = 1, n do
      local t = GetAvailableTitle(i)
      if type(t) == "string" then o.names[t:lower()] = true end
      if GetAvailableQuestInfo then
        local ok2, a, b, c, d, qid = pcall(GetAvailableQuestInfo, i)
        if ok2 and type(qid) == "number" then o.ids[qid] = true end
      end
    end
  end
  return o
end

local function IsOffered(o, id)
  if o.ids[id] then return true end
  local n = RL.QuestNameById and RL.QuestNameById(id)
  return type(n) == "string" and o.names[n:lower()] == true
end

function RL.LearnFromGiver(event)
  if not (RL.LearnGiversOn() and RouteLiteDB) then return end
  local npc = NpcId()
  if not npc then return end
  local o = Offered(event)
  if not o then return end
  -- a quest learned as "not offered" that this giver offers now (a reputation reached, an event started): back it comes
  local h = DB()
  for id, v in pairs(h) do
    if type(v) == "table" and v.how == "giver" and IsOffered(o, id) then RL.QuestUnhide(id) end
  end
  local r = RL.QuestsFromGiver and RL.QuestsFromGiver(npc)
  if not (r and r.now) then return end
  local level = UnitLevel("player")
  local name = UnitName and UnitName("npc") or nil
  local missing = {}
  for _, e in ipairs(r.now) do
    -- a grey quest may only be out of sight (the game's low-level quest setting), never learned from
    local grey = RL.QuestIsGrey and RL.QuestIsGrey(RL.QuestLevelOf(e), level)
    if not grey and not e.season and level >= (e.lvl or 0) and not IsOffered(o, e.id) then missing[#missing + 1] = e.id end
  end
  for _, id in ipairs(missing) do RL.QuestHide(id, "giver", name) end
end

-- only the first page of a talk counts: a gossip option's page ("Tell me about...") lists no quests
local talking = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "GOSSIP_CLOSED", "QUEST_FINISHED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "GOSSIP_CLOSED" or event == "QUEST_FINISHED" then talking = false; return end
  if talking then return end
  talking = true
  pcall(RL.LearnFromGiver, event)
end)

function RL.HiddenCommand(arg)
  local sub = (arg or ""):match("^%s*(%S*)")
  if sub == "clear" then RL.QuestUnhideAll(); return end
  if sub == "learn" then RL.LearnGiversToggle(); return end
  local list = RL.HiddenQuestList()
  if #list == 0 then RL.Print("No hidden quests. Right-click a quest in the quest list to hide it.") return end
  RL.Print(("%d hidden quest%s (/rlite hidden clear brings them back):"):format(#list, #list == 1 and "" or "s"))
  for _, q in ipairs(list) do
    RL.Print(("  %s - %s"):format(q.name, q.how == "giver" and ((q.npc or "its giver") .. " did not offer it") or "you hid it"))
  end
end
