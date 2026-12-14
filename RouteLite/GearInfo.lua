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

function RL.ForeverGearTip(tip, item)
  if not (RL.HelperOn("gear") and tip and tip.AddLine and item) then return end
  local lines = RL.ForeverGearLines(item)
  if #lines == 0 then return end
  for _, l in ipairs(lines) do tip:AddLine(l[1], l[2], l[3], l[4], true) end
  if tip.Show then tip:Show() end
end
