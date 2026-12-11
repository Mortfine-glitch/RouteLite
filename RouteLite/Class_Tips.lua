-- Level-based spell reminders. Mage: levels verified on the "Mage abilities (Forever)" page of the Warcraft Wiki.
-- Other classes get a generic reminder; add one table per class following the same pattern.
local _, RL = ...

local TIPS = {
  MAGE = {
    [4]  = "Frostbolt, Conjure Water",
    [6]  = "Fire Blast, Conjure Food, Comprehend Scroll",
    [8]  = "Arcane Missiles, Polymorph",
    [10] = "Frost Nova",
    [12] = "Slow Fall, Dampen Magic",
    [14] = "Arcane Explosion",
    [16] = "Flamestrike",
    [18] = "Amplify Magic, Remove Lesser Curse",
    [20] = "Blizzard, Blink, Evocation, Mana Shield, Fire Ward, Teleport: Orgrimmar (Thuul) / Undercity (Lexington Mortaim), quest 'Research Access'",
    [22] = "Scorch, Frost Ward",
    [24] = "Counterspell",
    [26] = "Cone of Cold",
    [28] = "Conjure Mana Agate",
    [30] = "Ice Armor, Teleport: Thunder Bluff (Birgitte Cranston)",
    [34] = "Mage Armor",
    [38] = "Conjure Mana Jade",
    [40] = "Frostfire Bolt, Portal: Orgrimmar / Undercity, dual specialization",
    [48] = "Conjure Mana Citrine",
    [50] = "Portal: Thunder Bluff",
    [56] = "Arcane Brilliance (Tome of Arcane Brilliance)",
    [58] = "Conjure Mana Ruby",
    [60] = "Polymorph: Pig (quest 'Fragmented Magic'), Polymorph: Turtle (tome)",
  },
}

RL.CLASS_TIPS = TIPS
-- The same levels for an Alliance mage: the teleports and portals lead to the Alliance capitals.
local ALLIANCE = {
  MAGE = {
    [20] = "Blizzard, Blink, Evocation, Mana Shield, Fire Ward, Teleport: Stormwind / Ironforge",
    [30] = "Ice Armor, Teleport: Darnassus",
    [40] = "Frostfire Bolt, Portal: Stormwind / Ironforge, dual specialization",
    [50] = "Portal: Darnassus",
  },
}
RL.CLASS_TIPS_ALLIANCE = ALLIANCE

function RL.ClassTip()
  -- the list recorded from your own trainer comes first (levels and prices as Forever really has them)
  if RL.TrainList and RL.TrainList() then return RL.TrainGuideTip and RL.TrainGuideTip() or nil end
  local _, class = UnitClass("player")
  local lvl = UnitLevel("player")
  local tips = TIPS[class]
  if tips then
    local parts = {}
    local mine = (UnitFactionGroup and UnitFactionGroup("player") == "Alliance") and ALLIANCE[class] or nil
    for l = lvl - 1, lvl do
      local t = (mine and mine[l]) or tips[l]
      if t then parts[#parts + 1] = ("Lv %d: %s"):format(l, t) end
    end
    if #parts > 0 then return table.concat(parts, "  |  ") end
    return nil
  end
  if lvl % 2 == 0 and lvl <= 40 then return "Even level: check your class trainer for new spells." end
end
