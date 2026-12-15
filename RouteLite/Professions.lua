-- Professions (0.40): your professions and their skill, each with a link to a 1-300 leveling guide on the web. An addon
-- can't open a browser, so a click shows the link already selected: Ctrl+C, then paste it in your browser.
-- Menu > Professions, or /rlite prof. The guides are wow-professions.com's (0.41.8: Wowhead was dropped, some of its
-- Forever guides did not open).
local _, RL = ...

-- 0.56.1: a secret value reads as nil (the old "X and Y(v) or v" handed the secret straight back)
local function Readable(v) if RL.HelperReadable then return RL.HelperReadable(v) end; return v end

-- key, name as the game shows it, guide slug, kind
local PROFS = {
  { "alchemy", "Alchemy", "alchemy", "craft" },
  { "blacksmithing", "Blacksmithing", "blacksmithing", "craft" },
  { "enchanting", "Enchanting", "enchanting", "craft" },
  { "engineering", "Engineering", "engineering", "craft" },
  { "leatherworking", "Leatherworking", "leatherworking", "craft" },
  { "tailoring", "Tailoring", "tailoring", "craft" },
  { "herbalism", "Herbalism", "herbalism", "gather" },
  { "mining", "Mining", "mining", "gather" },
  { "skinning", "Skinning", "skinning", "gather" },
  { "cooking", "Cooking", "cooking", "secondary" },
  { "firstaid", "First Aid", "first-aid", "secondary" },
  { "fishing", "Fishing", "fishing", "secondary" },
  -- 0.41.7: rogues only
  { "lockpicking", "Lockpicking", "lockpicking", "secondary" },
}
local WP = "https://www.wow-professions.com/forever/"
-- 0.41.7: the other guides of wow-professions.com/forever (not one profession each)
local EXTRA = {
  { "fishcook", "Fishing + Cooking", WP .. "fishing-and-cooking-leveling-guide", "Fishing and Cooking leveled together." },
  { "camping", "Camping", WP .. "camping-guide", "WoW Forever's Camping." },
  { "merchant", "Merchant's Favor", WP .. "merchants-favor-durotar-supply-azeroth-commerce", "Merchant's Favor: Durotar Supply and Azeroth Commerce." },
}
local BY_NAME = {}
for _, p in ipairs(PROFS) do BY_NAME[p[2]:lower()] = p end

local SITES = {
  ["wow-professions"] = { label = "wow-professions.com",
                          url = function(p) return "https://www.wow-professions.com/forever/" .. p[3] .. "-leveling-guide" end },
}

function RL.ProfSite()
  local s = RouteLiteDB and RouteLiteDB.profSite
  return SITES[s] and s or "wow-professions"      -- 0.41.7: wow-professions.com by default
end

function RL.ProfSetSite(s)
  if not (RouteLiteDB and SITES[s]) then return end
  RouteLiteDB.profSite = s
  if RL.WindowRefresh then RL.WindowRefresh("professions") end
end

function RL.ProfGuideURL(key)
  for _, p in ipairs(PROFS) do
    if p[1] == key or p[2]:lower() == tostring(key):lower() then
      return SITES["wow-professions"].url(p), p
    end
  end
  for _, e in ipairs(EXTRA) do
    if e[1] == key or e[2]:lower() == tostring(key):lower() then return e[3], e end
  end
  return nil
end

-- the next rank to train, from the skill cap
local function NextRank(max)
  if not max or max <= 0 or max >= 300 then return nil end
  if max <= 75 then return "Journeyman", 50 end
  if max <= 150 then return "Expert", 125 end
  if max <= 225 then return "Artisan", 200 end
  return "Master", 275
end

-- your professions: { { key, name, rank, max, kind } }, from the skill list (classic) or GetProfessions (newer clients)
function RL.ProfessionsKnown()
  local out, seen = {}, {}
  local function add(name, rank, max)
    name = Readable(name)
    local p = type(name) == "string" and BY_NAME[name:lower()]
    if p and not seen[p[1]] then
      seen[p[1]] = true
      out[#out + 1] = { key = p[1], name = p[2], rank = Readable(rank) or 0, max = Readable(max) or 0, kind = p[4] }
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() or 0 do
      local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
      if not header then add(name, rank, max) end
    end
  elseif GetProfessions and GetProfessionInfo then
    for _, idx in ipairs({ GetProfessions() }) do
      if idx then local name, _, rank, max = GetProfessionInfo(idx); add(name, rank, max) end
    end
  end
  local order = { craft = 1, gather = 2, secondary = 3 }
  table.sort(out, function(a, b)
    if order[a.kind] ~= order[b.kind] then return order[a.kind] < order[b.kind] end
    return a.name < b.name
  end)
  return out
end

-- 0.40.2: your rank in a skill line, by its ID (quests locked behind a profession). 0 when you don't have it, nil when
-- RouteLite can't tell (skill list unreadable, or a skill it does not know). Cached until your skills change.
local SKILL_ID = { [633] = "lockpicking", [171] = "alchemy", [164] = "blacksmithing", [333] = "enchanting", [202] = "engineering",
                   [165] = "leatherworking", [197] = "tailoring", [182] = "herbalism", [186] = "mining", [393] = "skinning",
                   [185] = "cooking", [129] = "firstaid", [356] = "fishing" }
local rankCache
function RL.SkillRank(id)
  local key = SKILL_ID[tonumber(id) or 0]
  if not key then return nil end
  -- the skill names are matched in English: on another language, leave every quest alone
  local loc = GetLocale and GetLocale() or "enUS"
  if type(loc) == "string" and loc:sub(1, 2) ~= "en" then return nil end
  if not rankCache then
    if not ((GetNumSkillLines and GetSkillLineInfo) or (GetProfessions and GetProfessionInfo)) then return nil end
    local n = (GetNumSkillLines and GetNumSkillLines()) or 1
    if not n or n == 0 then return nil end                  -- the skill list is not loaded yet
    rankCache = {}
    for _, k in ipairs(RL.ProfessionsKnown()) do rankCache[k.key] = k.rank end
  end
  return rankCache[key] or 0
end
function RL.SkillRanksChanged()
  rankCache = nil
  if RL.LogChanged then RL.LogChanged() end
end

function RL.ProfOpenGuide(key)
  local url, p = RL.ProfGuideURL(key)
  if not url then return nil end
  return RL.CopyBox and RL.CopyBox(p[2] .. (p[4] and p[4]:find(" ") and " guide" or " leveling guide"), url,
    "Press Ctrl+C to copy the link, then paste it in your browser's address bar. (Addons can't open a browser.)")
end

local function Lines()
  local lines = {}
  local site = SITES[RL.ProfSite()]
  lines[#lines + 1] = { text = "|cffffd100Click a profession for its 1-300 leveling guide.|r",
                        right = "|cff9d9d9dsite: " .. site.label .. "|r",
                        tip = { "Guide site", "The guides come from wow-professions.com/forever." } }
  local known, have = RL.ProfessionsKnown(), {}
  if #known == 0 then
    lines[#lines + 1] = { text = "|cff9d9d9dNo profession found on this character yet.|r" }
  end
  for _, k in ipairs(known) do
    have[k.key] = true
    local right = ("%d / %d"):format(k.rank, k.max)
    local rankName, at = NextRank(k.max)
    if rankName and k.rank >= at then right = ("|cffff9933train %s|r  "):format(rankName) .. right end
    lines[#lines + 1] = { text = k.name, right = right, onClick = function() RL.ProfOpenGuide(k.key) end,
                          tip = { k.name, "Click for the link to a 1-300 leveling guide for " .. k.name .. "." } }
  end
  lines[#lines + 1] = { text = "|cffffd100Other professions|r" }
  local _, class = nil, nil
  if UnitClass then _, class = UnitClass("player") end
  for _, p in ipairs(PROFS) do
    if not have[p[1]] and (p[1] ~= "lockpicking" or class == "ROGUE") then
      lines[#lines + 1] = { text = "|cff9d9d9d" .. p[2] .. "|r", right = "|cff9d9d9dguide|r",
                            onClick = function() RL.ProfOpenGuide(p[1]) end }
    end
  end
  lines[#lines + 1] = { text = "|cffffd100More guides|r  |cff9d9d9d(wow-professions.com)|r" }
  for _, e in ipairs(EXTRA) do
    lines[#lines + 1] = { text = e[2], right = "|cff9d9d9dguide|r", onClick = function() RL.ProfOpenGuide(e[1]) end,
                          tip = { e[2], e[4] .. " Click for the link." } }
  end
  return lines
end

function RL.ProfessionsOpen()
  if RL.WindowOpen then return RL.WindowOpen("professions", "Professions", Lines) end
end

-- /rlite prof
function RL.ProfCommand(arg)
  return RL.ProfessionsOpen()
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "SKILL_LINES_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
  RL.SkillRanksChanged()
  if RL.WindowRefresh then RL.WindowRefresh("professions") end
end)
