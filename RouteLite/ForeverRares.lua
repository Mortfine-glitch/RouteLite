-- Forever rares and services (0.49), read from Data\ForeverPlaces.lua (DonData; see Data\CREDITS.txt):
--   rares     where Forever's rare mobs stand, their level, respawn time and best loot (Data from ForeverDB.net,
--             https://foreverdb.net): on the world map (Settings > Helpers), in the rare alert and in Places of interest
--   services  inns, flight masters, banks, auction houses, repair, food, reagents, ammo, stables and profession trainers
--             seen in Forever: they fill the gaps of Places of interest
local _, RL = ...

local function P() return RL.DATA and RL.DATA.FPLACES end
local ICON_RARE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
RL.RARE_ICON = ICON_RARE

-- ===== Rares =====
function RL.FRare(npc)
  local p = P()
  local r = p and p.rares and p.rares[tonumber(npc) or 0]
  return type(r) == "table" and r or nil
end

-- the places of a rare: { { map, x, y }, ... } (x, y in percent)
local ptCache = {}
function RL.FRarePoints(npc)
  npc = tonumber(npc)
  if ptCache[npc] then return ptCache[npc] end
  local r, out = RL.FRare(npc), {}
  if r then
    for map, s in r[8]:gmatch("(%d+):([0-9a-z]+)") do
      for i = 1, #s - 3, 4 do
        local x, y = tonumber(s:sub(i, i + 1), 36), tonumber(s:sub(i + 2, i + 3), 36)
        if x and y then out[#out + 1] = { tonumber(map), x / 10, y / 10 } end
      end
    end
  end
  ptCache[npc] = out
  return out
end

local byName
function RL.FRareByName(name)
  if type(name) ~= "string" then return nil end
  if not byName then
    byName = {}
    local p = P()
    for id, r in pairs((p and p.rares) or {}) do byName[r[1]:lower()] = id end
  end
  return byName[name:lower()]
end

-- the rares with a place on one map: { { npc, name, x, y, r }, ... } (every place of every rare)
function RL.FRaresOnMap(map)
  local out, p = {}, P()
  map = tonumber(map)
  if not (map and p and p.rares) then return out end
  for id, r in pairs(p.rares) do
    if r[8]:find(map .. ":", 1, true) then
      for _, pt in ipairs(RL.FRarePoints(id)) do
        if pt[1] == map then out[#out + 1] = { npc = id, name = r[1], x = pt[2], y = pt[3], r = r } end
      end
    end
  end
  table.sort(out, function(a, b) if a.npc ~= b.npc then return a.npc < b.npc end return a.x < b.x end)
  return out
end

local function Hours(s)
  if s >= 3600 then
    local h = s / 3600
    return (h == math.floor(h)) and ("%d h"):format(h) or ("%.1f h"):format(h)
  end
  return ("%d min"):format(math.floor(s / 60 + 0.5))
end

function RL.FRareLevelText(r)
  local lv = (r[2] ~= r[3] and r[3] > 0) and (r[2] .. "-" .. r[3]) or tostring(r[2])
  return ("Level %s %s"):format(lv, r[4] == 1 and "rare elite" or "rare")
end

function RL.FRareRespawnText(r, short)
  if (r[5] or 0) <= 0 then return nil end
  if short and (r[6] or 0) > r[5] then
    local a, b = Hours(r[5]), Hours(r[6])
    if a:sub(-2) == b:sub(-2) then a = a:sub(1, -3) end
    return ("Respawn %s-%s"):format(a, b)
  end
  if (r[6] or 0) > r[5] then return ("Respawn %s to %s"):format(Hours(r[5]), Hours(r[6])) end
  return "Respawn " .. Hours(r[5])
end

-- tooltip lines of a rare: level, respawn, new in Forever, best loot
function RL.FRareLines(npc)
  local r = RL.FRare(npc)
  if not r then return {} end
  local out = { RL.FRareLevelText(r) }
  local rs = RL.FRareRespawnText(r)
  if rs then out[#out + 1] = rs end
  if r[7] == 1 then out[#out + 1] = "New in Forever" end
  for _, l in ipairs(r[9] or {}) do
    local q = ({ [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee" })[l[2]] or "|cffffffff"
    out[#out + 1] = ("%s%s|r (%s%%)"):format(q, l[1], l[3])
  end
  return out
end

-- ===== Services: the Places of interest categories they fill =====
local SERV_CAT = { i = "inn", a = "auction", f = "flight", b = "bank", r = "repair", d = "food", g = "reagent",
                   m = "ammo", s = "stable", p = "profession" }
local SERV_NAME = { inn = "Innkeeper", auction = "Auctioneer", flight = "Flight master", bank = "Banker", repair = "Repair",
                    food = "Food and drink", reagent = "Reagents", ammo = "Ammunition", stable = "Stable master",
                    profession = "Profession trainer" }

-- the places of Data\ForeverPlaces.lua for one side ("A" or "H"), as Places records:
-- { name, map, x, y, sub, cats = { [cat] = text } }
function RL.FServicePlaces(side)
  local out, p = {}, P()
  for map, rows in pairs((p and p.serv) or {}) do
    for i, s in ipairs(rows) do
      local cat = SERV_CAT[s[1]]
      if cat and (s[4] == "N" or s[4] == side) and not (RL.IsOtherStartZone and RL.IsOtherStartZone(map)) then
        local name, title = (s[5] or ""):match("^([^%^]*)%^?(.*)$")
        if not name or name == "" then name = SERV_NAME[cat] end
        out[#out + 1] = { id = "s" .. map .. ":" .. i, name = name, map = map, x = s[2], y = s[3], sub = title or "",
                          cats = { [cat] = (title ~= "" and title) or SERV_NAME[cat] }, forever = true }
      end
    end
  end
  return out
end

-- the rares as Places records, at their first place
function RL.FRarePlaces()
  local out, p = {}, P()
  for id, r in pairs((p and p.rares) or {}) do
    local pt = RL.FRarePoints(id)[1]
    if pt and not (RL.IsOtherStartZone and RL.IsOtherStartZone(pt[1])) then
      out[#out + 1] = { id = "r" .. id, npc = id, name = r[1], map = pt[1], x = pt[2], y = pt[3],
                        sub = RL.FRareLevelText(r), cats = { rare = RL.FRareLevelText(r) } }
    end
  end
  return out
end
