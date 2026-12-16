-- Disenchant results on item tooltips (0.54), only for a character who knows Enchanting. Green, blue and purple armor
-- and weapons: the most likely result on one line ("Disenchant: 1-2 Strange Dust 75%"), Shift for every result with its
-- chance, and a warning when your Enchanting skill is too low for the item.
-- The table is the 1.12 disenchant table by item level (game data, written out here by hand; no other addon's code).
local _, RL = ...
-- 0.57.1: the Forever client has no global GetItemInfo (only C_Item.GetItemInfo)
local function GetItemInfo(...) local f = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if f then return f(...) end end

-- item ids
local DUST = { strange = 10940, soul = 11083, vision = 11137, dream = 11176, illusion = 16204 }
local ESS = { lmagic = 10938, gmagic = 10939, lastral = 10998, gastral = 11082, lmystic = 11134, gmystic = 11135,
              lnether = 11174, gnether = 11175, leternal = 16202, geternal = 16203 }
local SHARD = { sglim = 10978, lglim = 11084, sglow = 11138, lglow = 11139, srad = 11177, lrad = 11178,
                sbril = 14343, lbril = 14344, nexus = 20725 }
local NAME = {
  [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust",
  [10938] = "Lesser Magic Essence", [10939] = "Greater Magic Essence", [10998] = "Lesser Astral Essence",
  [11082] = "Greater Astral Essence", [11134] = "Lesser Mystic Essence", [11135] = "Greater Mystic Essence",
  [11174] = "Lesser Nether Essence", [11175] = "Greater Nether Essence", [16202] = "Lesser Eternal Essence",
  [16203] = "Greater Eternal Essence",
  [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard", [11138] = "Small Glowing Shard",
  [11139] = "Large Glowing Shard", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard", [20725] = "Nexus Crystal",
}

-- green items, by item level: { up to level, skill needed, dust {id, min, max}, essence {id, min, max}, shard id or nil }
local GREEN = {
  { 15, 1,   { DUST.strange, 1, 2 },  { ESS.lmagic, 1, 2 },   nil },
  { 20, 1,   { DUST.strange, 2, 3 },  { ESS.gmagic, 1, 2 },   SHARD.sglim },
  { 25, 25,  { DUST.strange, 4, 6 },  { ESS.lastral, 1, 2 },  SHARD.sglim },
  { 30, 50,  { DUST.soul, 1, 2 },     { ESS.gastral, 1, 2 },  SHARD.lglim },
  { 35, 75,  { DUST.soul, 2, 5 },     { ESS.lmystic, 1, 2 },  SHARD.sglow },
  { 40, 100, { DUST.vision, 1, 2 },   { ESS.gmystic, 1, 2 },  SHARD.lglow },
  { 45, 125, { DUST.vision, 2, 5 },   { ESS.lnether, 1, 2 },  SHARD.srad },
  { 50, 150, { DUST.dream, 1, 2 },    { ESS.gnether, 1, 2 },  SHARD.lrad },
  { 55, 175, { DUST.dream, 2, 5 },    { ESS.leternal, 1, 2 }, SHARD.sbril },
  { 60, 200, { DUST.illusion, 1, 2 }, { ESS.geternal, 1, 2 }, SHARD.lbril },
  { 99, 225, { DUST.illusion, 2, 5 }, { ESS.geternal, 2, 3 }, SHARD.lbril },
}
-- blue items: one shard (a Nexus Crystal now and then from level 56)
local BLUE = {
  { 25, 25, SHARD.sglim }, { 30, 50, SHARD.lglim }, { 35, 75, SHARD.sglow }, { 40, 100, SHARD.lglow },
  { 45, 125, SHARD.srad }, { 50, 150, SHARD.lrad }, { 55, 175, SHARD.sbril }, { 99, 200, SHARD.lbril },
}
-- purple items: shards or Nexus Crystals
local PURPLE = {
  { 45, 125, { SHARD.srad, 2, 4 } }, { 50, 150, { SHARD.lrad, 2, 4 } }, { 55, 175, { SHARD.sbril, 2, 4 } },
  { 60, 200, { SHARD.nexus, 1, 1 } }, { 99, 225, { SHARD.nexus, 1, 2 } },
}

local function Pick(t, lvl)
  for _, row in ipairs(t) do if lvl <= row[1] then return row end end
  return t[#t]
end

-- what disenchanting gives: { skill = needed, { id, min, max, pct }, ... } most likely first, or nil when the item
-- cannot be disenchanted (not armor or a weapon, grey or white, or no item level)
function RL.DisenchantResults(quality, ilvl, isWeapon)
  ilvl = tonumber(ilvl)
  if not ilvl or ilvl < 5 then return nil end
  if quality == 2 then
    local r = Pick(GREEN, ilvl)
    local dustPct, essPct = isWeapon and 20 or 75, isWeapon and 75 or 20
    local shardPct = r[5] and 5 or 0
    if not r[5] then if isWeapon then essPct = 80 else dustPct = 80 end end
    local out = { skill = r[2] }
    out[#out + 1] = { r[3][1], r[3][2], r[3][3], dustPct }
    out[#out + 1] = { r[4][1], r[4][2], r[4][3], essPct }
    if r[5] then out[#out + 1] = { r[5], 1, 1, shardPct } end
    table.sort(out, function(a, b) return a[4] > b[4] end)
    return out
  elseif quality == 3 then
    if ilvl < 11 then return nil end
    local r = Pick(BLUE, ilvl)
    local out = { skill = r[2] }
    if ilvl >= 56 then
      out[1] = { r[3], 1, 1, 99.5 }; out[2] = { SHARD.nexus, 1, 1, 0.5 }
    else
      out[1] = { r[3], 1, 1, 100 }
    end
    return out
  elseif quality == 4 then
    if ilvl < 40 then return nil end
    local r = Pick(PURPLE, ilvl)
    return { skill = r[2], { r[3][1], r[3][2], r[3][3], 100 } }
  end
  return nil
end

-- your Enchanting skill, or nil when you do not know Enchanting
local enchName
function RL.EnchantingSkill()
  if not enchName then
    local n = GetSpellInfo and GetSpellInfo(7411)                 -- Enchanting (Apprentice): its name in your language
    enchName = (type(n) == "string" and n ~= "") and n or "Enchanting"
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank = GetSkillLineInfo(i)
      if not header and (name == enchName or name == "Enchanting") then return tonumber(rank) or 1 end
    end
  end
  -- clients without the skill list: knowing the Disenchant spell is enough (skill unknown)
  local known = (IsPlayerSpell and IsPlayerSpell(13262)) or (IsSpellKnown and IsSpellKnown(13262))
  return known and 0 or nil
end

-- 0.54.1: the game itself writes "Disenchantable" (or the skill it needs) on the tooltip of an enchanter: when the
-- skill list says nothing, that line is enough
local function TipSaysDisenchant(tip)
  local name = tip and tip.GetName and tip:GetName()
  if not (name and tip.NumLines) then return false end
  local any = rawget(_G, "ITEM_DISENCHANT_ANY_SKILL") or "Disenchantable"
  local min = rawget(_G, "ITEM_DISENCHANT_MIN_SKILL")
  local minPre = type(min) == "string" and min:match("^([^%%]+)") or nil      -- the words before the skill number
  for i = 2, tip:NumLines() do
    local fs = rawget(_G, name .. "TextLeft" .. i)
    local ok, t = pcall(function() return fs and fs:GetText() end)
    if ok and type(t) == "string" and (t == any or (minPre and t:find(minPre, 1, true) == 1)) then return true end
  end
  return false
end
RL.DisenchantTipSays = TipSaysDisenchant

local function Name(id)
  local n = GetItemInfo and GetItemInfo(id)
  return (type(n) == "string" and n ~= "") and n or NAME[id] or ("item " .. id)
end
local function Count(r) return r[2] == r[3] and tostring(r[2]) or (r[2] .. "-" .. r[3]) end
local function Pct(p) return (p == math.floor(p)) and (p .. "%") or (("%.1f%%"):format(p)) end

-- the tooltip lines: the first one always, the others with Shift (returned for the "Shift: more" hint)
function RL.DisenchantTip(tip, itemId, shift)
  if not (itemId and tip and tip.AddLine and RL.HelperOn and RL.HelperOn("disenchant")) then return nil end
  local skill = RL.EnchantingSkill()
  if not skill and TipSaysDisenchant(tip) then skill = 0 end
  if not skill then return nil end
  local _, _, quality, ilvl, _, _, _, _, _, _, _, cls = GetItemInfo(itemId)
  if not quality then return nil end
  if not (cls == 2 or cls == 4) then
    local instant = rawget(_G, "GetItemInfoInstant") or (C_Item and C_Item.GetItemInfoInstant)
    if instant then cls = select(6, instant(itemId)) end
  end
  if not (cls == 2 or cls == 4) then return nil end
  local res = RL.DisenchantResults(quality, ilvl, cls == 2)
  if not res then return nil end
  local low = skill > 0 and skill < res.skill
  local first = res[1]
  local line = ("Disenchant: %s %s |cff9d9d9d%s|r"):format(Count(first), Name(first[1]), Pct(first[4]))
  if low then line = line .. (" |cffff6060(needs %d)|r"):format(res.skill) end
  tip:AddLine(line, 0.75, 0.6, 1)
  local more = {}
  for i = 2, #res do
    local r = res[i]
    local l = ("   or %s %s |cff9d9d9d%s|r"):format(Count(r), Name(r[1]), Pct(r[4]))
    if shift then tip:AddLine(l, 0.75, 0.6, 1) else more[#more + 1] = { l, 0.75, 0.6, 1 } end
  end
  if tip.Show then tip:Show() end
  return more
end

-- /rlite de [item link or id]: what RouteLite sees (for a report when the line does not show)
function RL.DisenchantCommand(arg)
  local id = tonumber((arg or ""):match("item:(%d+)") or (arg or ""):match("(%d+)"))
  local skill = RL.EnchantingSkill()
  RL.Print(("Disenchant: helper %s, Enchanting %s, skill lines %s, Disenchant spell %s."):format(
    RL.HelperOn("disenchant") and "on" or "off", skill == nil and "not found" or (skill == 0 and "known (skill not read)" or tostring(skill)),
    tostring(GetNumSkillLines and GetNumSkillLines() or "none"),
    tostring((IsPlayerSpell and IsPlayerSpell(13262)) or (IsSpellKnown and IsSpellKnown(13262)) or false)))
  if not id then RL.Print("Add an item: /rlite de [shift-click an item]."); return end
  local n, _, q, ilvl, _, _, _, _, _, _, _, cls = GetItemInfo(id)
  local res = q and RL.DisenchantResults(q, ilvl, cls == 2)
  RL.Print(("%s: quality %s, item level %s, class %s -> %s"):format(tostring(n or id), tostring(q), tostring(ilvl), tostring(cls),
    res and (Count(res[1]) .. " " .. Name(res[1][1]) .. " " .. Pct(res[1][4]) .. ", skill " .. res.skill) or "nothing"))
end
