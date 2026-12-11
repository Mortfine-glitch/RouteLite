-- Horde leveling routes for WoW Forever (1-60), one per starting zone.
-- Zone and dungeon levels: Warcraft Wiki, "World of Warcraft: Forever" (from the in-game Looking For Group tool).
-- Deliberately zone-level: the quests to pick up on the spot are listed in the "Available quests" window.
-- Fields: txt, lvl (step is done once you reach this level), accept / turnin (English quest name),
--         go (English NPC name, used to place the waypoint). Verify names with /rlite check.
--         race, class, optional, id, stay: see "Who a step is for" in Core.lua.
local _, RL = ...
RL.routes = RL.routes or {}

-- Inserts a step into a chapter after the given position (without modifying the original chapter).
local function InsertAfter(chapter, pos, step)
  local out = {}
  for i, s in ipairs(chapter) do
    out[#out + 1] = s
    if i == pos then out[#out + 1] = step end
  end
  return out
end

local function Concat(...)
  local out = {}
  for _, chapter in ipairs({ ... }) do
    for _, s in ipairs(chapter) do out[#out + 1] = s end
  end
  return out
end

local CAMPING = { txt = "Camping (level ~6): find the adventurer outside your starting village for the quest 'The Great Outdoors'.", accept = "The Great Outdoors", lvl = 8, optional = true }

local tirisfal = {
  { txt = "Deathknell: talk to Shadow Priest Sarvis and accept 'The Mindless Ones'.", go = "Shadow Priest Sarvis", accept = "The Mindless Ones", lvl = 3 },
  { txt = "Deathknell: finish the village quests, turn them in, then head to Brill.", lvl = 5 },
  { txt = "Brill (Tirisfal Glades 1-14): set your hearthstone at the inn and do the Tirisfal quests.", lvl = 11 },
}

local durotar = {
  { txt = "Valley of Trials: accept the starting quests and do the village quests up to level 5.", lvl = 5 },
  { txt = "Razor Hill and Sen'jin Village (Durotar 1-14): do the Durotar quests and set your hearthstone at Razor Hill.", lvl = 11 },
  { txt = "Levels 10-12: visit Orgrimmar to see your class trainer, then choose your next zone.", lvl = 12 },
}

local mulgore = {
  { txt = "Camp Narache: accept the starting quests and do the camp quests up to level 5.", lvl = 5 },
  { txt = "Bloodhoof Village (Mulgore 1-14): set your hearthstone and do the Mulgore quests. Thunder Bluff has your class trainer.", lvl = 12 },
}

local skyborne = {
  { txt = "Zephras Isle (1-12): Thendal Village. Accept the starting quests and do the whole zone up to level 12 (camping: quest 'The Great Outdoors' around level 6).", lvl = 12 },
  { txt = "Level 12: take the transport at Valanaar Skydocks to Skywatcher Plateau (Mulgore).", lvl = 13 },
  { txt = "Mulgore (1-14): a few quests around Thunder Bluff and Bloodhoof, then choose your next zone.", lvl = 14 },
}

-- From here on the player chooses: the Zones button lists every zone for the current level, with the steps to get there.
local PICK = {
  { pick = true, txt = "Choose where to quest next.", lvl = 60 },
  { txt = "Level 60. End-game dungeons: Stratholme, Scholomance, Upper Blackrock Spire, Shaper's Terrace (58-60, new)." },
}

RL.routes.HORDE_TIRISFAL = { name = "Horde: Tirisfal Glades (Undead)", steps = Concat(InsertAfter(tirisfal, 2, CAMPING), PICK) }
RL.routes.HORDE_DUROTAR  = { name = "Horde: Durotar (Orc, Troll)",     steps = Concat(InsertAfter(durotar, 1, CAMPING), PICK) }
RL.routes.HORDE_MULGORE  = { name = "Horde: Mulgore (Tauren)",         steps = Concat(InsertAfter(mulgore, 1, CAMPING), PICK) }
RL.routes.HORDE_SKYBORNE = { name = "Horde: Zephras Isle (Skyborne)",  steps = Concat(skyborne, PICK) }
