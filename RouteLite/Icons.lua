-- Quest icons. When Questie is installed its own icons are reused (the "!" for quest givers, the sword for kill
-- objectives, the cogwheel for objects, ...), so the addon looks like the map you already know.
-- Without Questie, built-in game textures are used instead. /rlite icons shows what was found.
local _, RL = ...

local FALLBACK = {
  available = "Interface\\GossipFrame\\AvailableQuestIcon",
  gray      = "Interface\\GossipFrame\\IncompleteQuestIcon",
  complete  = "Interface\\GossipFrame\\ActiveQuestIcon",
  slay      = "Interface\\Icons\\INV_Sword_04",
  object    = "Interface\\Icons\\INV_Misc_Gear_01",
  loot      = "Interface\\Icons\\INV_Misc_Bag_08",
  talk      = "Interface\\GossipFrame\\GossipGossipIcon",
  event     = "Interface\\GossipFrame\\DailyQuestIcon",
}

-- Which Questie icon (by the suffix of Questie.ICON_TYPE_<NAME>) matches each of our kinds, in order of preference.
local PREFER = {
  available = { "available" },
  gray      = { "available_gray" },
  complete  = { "complete" },
  slay      = { "slay" },
  object    = { "object", "interact" },
  loot      = { "loot" },
  talk      = { "talk" },
  event     = { "event" },
}

local found

-- Questie keeps its icon paths in Questie.icons[iconType] and the type numbers in Questie.ICON_TYPE_*.
local function Discover()
  local Q = rawget(_G, "Questie")
  if type(Q) ~= "table" or type(Q.icons) ~= "table" then return nil end
  local map = {}
  for key, val in pairs(Q) do
    if type(key) == "string" and type(val) == "number" then
      local suffix = key:match("^ICON_TYPE_(.+)$")
      if suffix and type(Q.icons[val]) == "string" then map[suffix:lower()] = Q.icons[val] end
    end
  end
  if next(map) then return map end
end

function RL.IconPath(kind)
  if not found then found = Discover() end
  if found then
    for _, name in ipairs(PREFER[kind] or {}) do
      if found[name] then return found[name] end
    end
  end
  return FALLBACK[kind] or FALLBACK.talk
end

-- Inline texture usable inside any text: "|Tpath:size:size|t"
function RL.IconText(kind, size)
  size = size or 13
  return ("|T%s:%d:%d|t"):format(RL.IconPath(kind), size, size)
end

function RL.IconsReport()
  found = nil
  local q = rawget(_G, "Questie")
  RL.Print("(testing) Questie.icons table: " .. ((type(q) == "table" and type(q.icons) == "table") and "found" or "missing (built-in icons used)"))
  for _, kind in ipairs({ "available", "gray", "complete", "slay", "object", "loot", "talk", "event" }) do
    print(("  %-9s %s %s"):format(kind, RL.IconText(kind, 16), RL.IconPath(kind)))
  end
end
