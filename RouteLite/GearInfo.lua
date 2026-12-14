-- 0.50: what Forever changed in an item (Data\ForeverGear.lua, from Forever Gear Database by Rothirr, MIT): item
-- tooltips say "New in Forever" or what changed since Classic Era, and which vendor sells it. Settings > Helpers.
local _, RL = ...

local function G() return RL.DATA and RL.DATA.FGEAR end

function RL.ForeverGear(item)
  local g = G()
  local r = g and g.items and g.items[tonumber(item) or 0]
  return type(r) == "table" and r or nil
end

function RL.ForeverVendor(item)
  local g = G()
  local r = g and g.vend and g.vend[tonumber(item) or 0]
  return type(r) == "table" and r or nil
end

-- { { text, r, g, b }, ... } for an item, or an empty list
function RL.ForeverGearLines(item)
  local out = {}
  local r = RL.ForeverGear(item)
  if r then
    if r[1] == 1 then
      out[#out + 1] = { "New in Forever", 0.4, 0.8, 1 }
    else
      local w = r[2] or ""
      if w:sub(1, 5) == "was: " then out[#out + 1] = { "Changed in Forever. Classic Era: " .. w:sub(6), 0.4, 0.8, 1 }
      elseif w ~= "" then out[#out + 1] = { "Changed in Forever: " .. w, 0.4, 0.8, 1 }
      else out[#out + 1] = { "Changed in Forever", 0.4, 0.8, 1 } end
    end
  end
  local v = RL.ForeverVendor(item)
  if v then
    local cost = {}
    if (v[3] or 0) > 0 then cost[#cost + 1] = RL.GoldText and RL.GoldText(v[3]) or (v[3] .. " c") end
    if v[4] and v[4] ~= "" then cost[#cost + 1] = v[4] end
    out[#out + 1] = { ("Sold by %s%s%s"):format(v[1], (v[2] or 0) > 0 and (" (+" .. v[2] .. " more)") or "",
      #cost > 0 and (": " .. table.concat(cost, " + ")) or ""), 0.8, 0.8, 0.8 }
  end
  return out
end

-- 0.53: one short line ("New in Forever" / "Changed in Forever"); what changed and the vendor are the Shift details.
-- Returns the detail lines it did not show ({ text, r, g, b }), for the Shift key.
function RL.ForeverGearTip(tip, item, shift)
  if not (RL.HelperOn("gear") and tip and tip.AddLine and item) then return nil end
  local lines = RL.ForeverGearLines(item)
  if #lines == 0 then return nil end
  if shift then
    for _, l in ipairs(lines) do tip:AddLine(l[1], l[2], l[3], l[4], true) end
    if tip.Show then tip:Show() end
    return nil
  end
  local r, more = RL.ForeverGear(item), {}
  local first = 1
  if r then
    tip:AddLine(r[1] == 1 and "New in Forever" or "Changed in Forever", 0.4, 0.8, 1, true)
    local what = lines[1][1]:match("^Changed in Forever[.:]%s*(.+)$")
    if what then more[#more + 1] = { "  " .. what, 0.4, 0.8, 1 } end
    first = 2
  end
  for i = first, #lines do more[#more + 1] = lines[i] end
  if not r and lines[1] then tip:AddLine(lines[1][1], lines[1][2], lines[1][3], lines[1][4], true); table.remove(more, 1) end
  if tip.Show then tip:Show() end
  return more
end

-- ===== 0.51.1: Forever items in the Market =====
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local function Named(id, r) return ("|cff%s%s|r"):format(QCOL[r[5] or 1] or "ffffff", (r[4] ~= "" and r[4]) or ("item " .. id)) end
local function Tag(r) return r[1] == 1 and "|cff66ccffnew|r" or "|cff66ccffchanged|r" end

-- the items new or changed in Forever that you have an auction house price for, dearest first:
-- { { id, name, price, ago, r } }
function RL.ForeverMarketList()
  local out, g = {}, G()
  for id, r in pairs((g and g.items) or {}) do
    local price, ago = RL.MarketPrice and RL.MarketPrice(id)
    if price and price > 0 then out[#out + 1] = { id = id, price = price, ago = ago, r = r } end
  end
  table.sort(out, function(a, b) if a.price ~= b.price then return a.price > b.price end return a.id < b.id end)
  return out
end

-- the items new or changed in Forever that one of your professions makes: { { id, prof, need, rank, price, r } },
-- priced ones first (dearest first), then by name
function RL.ForeverCraftList(known)
  known = known or (RL.ProfessionsKnown and RL.ProfessionsKnown()) or {}
  local mine = {}
  for _, k in ipairs(known) do mine[(k.name or ""):lower()] = k.rank or 0 end
  local out, g = {}, G()
  for id, r in pairs((g and g.items) or {}) do
    local craft = r[6]
    if craft then
      local prof, need = craft:match("^(.-)%s*(%d*)$")
      local rank = mine[(prof or ""):lower()]
      if rank then
        out[#out + 1] = { id = id, prof = prof, need = tonumber(need) or 0, rank = rank,
                          price = RL.MarketPrice and RL.MarketPrice(id) or nil, r = r }
      end
    end
  end
  table.sort(out, function(a, b)
    if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end
    if a.price and a.price ~= b.price then return a.price > b.price end
    return (a.r[4] or "") < (b.r[4] or "")
  end)
  return out
end

local MAX_LINES = 60
local function Coins(c) return RL.MarketCoins and RL.MarketCoins(c) or tostring(c) end
local function Chart(id) return function() if RL.MarketChartOpen then RL.MarketChartOpen(id) end end end

function RL.ForeverMarketLines()
  local list, lines = RL.ForeverMarketList(), {}
  lines[#lines + 1] = { text = ("|cffffd100%d|r items new or changed in Forever have a price. Few players know them yet: check them for a flip."):format(#list) }
  for i, e in ipairs(list) do
    if i > MAX_LINES then lines[#lines + 1] = { text = ("|cff9d9d9d+%d more|r"):format(#list - MAX_LINES) }; break end
    lines[#lines + 1] = { text = Named(e.id, e.r) .. "  " .. Tag(e.r), right = Coins(e.price) .. ((e.ago or 0) > 0 and (" |cff9d9d9d" .. e.ago .. " d|r") or ""),
      onClick = Chart(e.id), tip = { e.r[4], (e.r[2] ~= "" and e.r[2]) or (e.r[1] == 1 and "New in Forever." or "Changed in Forever.") } }
  end
  if #list == 0 then lines[#lines + 1] = { text = "|cff9d9d9dNo price yet: scan the auction house (Market > Scan).|r" } end
  return lines
end

function RL.ForeverCraftLines()
  local known = RL.ProfessionsKnown and RL.ProfessionsKnown() or {}
  local list, lines = RL.ForeverCraftList(known), {}
  if #known == 0 then
    lines[#lines + 1] = { text = "|cff9d9d9dNo profession found (open your skills once).|r" }
    return lines
  end
  lines[#lines + 1] = { text = ("|cffffd100%d|r things your professions can make are new or changed in Forever. Priced ones first; the materials show in your profession window."):format(#list) }
  for i, e in ipairs(list) do
    if i > MAX_LINES then lines[#lines + 1] = { text = ("|cff9d9d9d+%d more|r"):format(#list - MAX_LINES) }; break end
    local skill = e.need > 0 and ((e.rank >= e.need and "|cff40ff40" or "|cffff5050") .. e.prof .. " " .. e.need .. "|r") or e.prof
    lines[#lines + 1] = { text = Named(e.id, e.r) .. "  " .. skill, right = e.price and Coins(e.price) or "|cff9d9d9dno price|r",
      onClick = Chart(e.id), tip = { e.r[4], (e.r[1] == 1 and "New in Forever. " or "Changed in Forever. ") .. "Made with " .. e.prof .. (e.need > 0 and (" " .. e.need) or "") .. "." } }
  end
  return lines
end

function RL.ForeverMarketOpen() if RL.WindowOpen then return RL.WindowOpen("fmarket", "Forever items on the auction house", RL.ForeverMarketLines) end end
function RL.ForeverCraftOpen() if RL.WindowOpen then return RL.WindowOpen("fcraft", "Forever crafts for your professions", RL.ForeverCraftLines) end end
