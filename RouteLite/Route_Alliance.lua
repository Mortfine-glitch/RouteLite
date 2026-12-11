-- Alliance leveling routes for WoW Forever (1-60), one per starting zone.
-- Same shape as the Horde routes: deliberately zone-level, the quests to pick up are listed in the quest window.
-- Each one was written from a real scout of its zone (/rlite scout) on Forever, so every name below exists there.
local _, RL = ...
RL.routes = RL.routes or {}

local function Concat(...)
  local out = {}
  for _, chapter in ipairs({ ... }) do
    for _, s in ipairs(chapter) do out[#out + 1] = s end
  end
  return out
end

local dunmorogh = {
  { txt = "Coldridge Valley: talk to Sten Stoutarm and accept 'Dwarven Outfitters'.", go = "Sten Stoutarm", accept = "Dwarven Outfitters", lvl = 2 },
  { txt = "Coldridge Valley: do the valley quests. Grelin Whitebeard starts the troll cave chain, Talin Keeneye has the boars.", go = "Grelin Whitebeard", accept = "The Troll Cave", lvl = 5 },
  { txt = "Camping (level ~6): Eric Brighthammer outside Kharanos gives 'The Great Outdoors'.", go = "Eric Brighthammer", accept = "The Great Outdoors", lvl = 7, optional = true },
  { txt = "Kharanos (Dun Morogh 1-12): set your hearthstone at the Thunderbrew Distillery and do the Dun Morogh quests. Senir Whitebeard and Pilot Bellowfiz have the longest chains.", go = "Senir Whitebeard", lvl = 11 },
  { txt = "Levels 10-12: the tram or the road takes you to Ironforge for your class trainer, then choose your next zone.", lvl = 12 },
}

local teldrassil = {
  { txt = "Shadowglen: talk to Conservator Ilthalaine and accept 'The Balance of Nature'.", go = "Conservator Ilthalaine", accept = "The Balance of Nature", lvl = 2 },
  { txt = "Shadowglen: do the glade quests. Melithar Staghelm has the spiders, Tenaron Stormgrip starts the long 'Crown of the Earth' chain that walks you to Dolanaar.", go = "Tenaron Stormgrip", accept = "Crown of the Earth", lvl = 5 },
  { txt = "Camping (level ~6): Lyreena Duskblade in Dolanaar gives 'The Great Outdoors'.", go = "Lyreena Duskblade", accept = "The Great Outdoors", lvl = 7, optional = true },
  { txt = "Dolanaar (Teldrassil 1-12): set your hearthstone at Innkeeper Keldamyr and do the Teldrassil quests. Tallonkai Swiftroot and Athridas Bearmantle have the chains, Denalan is out at Lake Al'Ameth.", go = "Innkeeper Keldamyr", lvl = 11 },
  { txt = "Levels 10-12: 'The Road to Darnassus' from Moon Priestess Amara takes you to the city and your class trainer, then choose your next zone.", go = "Moon Priestess Amara", accept = "The Road to Darnassus", lvl = 12 },
}

local elwynn = {
  { txt = "Northshire: talk to Deputy Willem and accept 'A Threat Within'.", go = "Deputy Willem", accept = "A Threat Within", lvl = 2 },
  { txt = "Northshire: follow Marshal McBride's chain through the abbey grounds, and take Brother Paxton's errands while you are there.", go = "Marshal McBride", accept = "Kobold Camp Cleanup", lvl = 5 },
  { txt = "Camping (level ~6): Sam Sarsaparilla by Goldshire gives 'The Great Outdoors'.", go = "Sam Sarsaparilla", accept = "The Great Outdoors", lvl = 7, optional = true },
  { txt = "Goldshire (Elwynn Forest 1-12): set your hearthstone at Innkeeper Farley and do the Elwynn quests. Marshal Dughan sends you to the mines, the Stonefield and Maclure farms are south, Guard Thomas is east.", go = "Marshal Dughan", lvl = 11 },
  { txt = "Levels 10-12: the road north takes you to Stormwind for your class trainer, then choose your next zone.", lvl = 12 },
}

-- From here on the player chooses: the Zones button lists every zone for the current level.
local PICK = {
  { pick = true, txt = "Choose where to quest next.", lvl = 60 },
  { txt = "Level 60. End-game dungeons: Stratholme, Scholomance, Upper Blackrock Spire, Shaper's Terrace (58-60, new)." },
}

RL.routes.ALLIANCE_DUNMOROGH  = { name = "Alliance: Dun Morogh (Dwarf, Gnome)", steps = Concat(dunmorogh, PICK) }
RL.routes.ALLIANCE_TELDRASSIL = { name = "Alliance: Teldrassil (Night Elf)",    steps = Concat(teldrassil, PICK) }
RL.routes.ALLIANCE_ELWYNN     = { name = "Alliance: Elwynn Forest (Human)",     steps = Concat(elwynn, PICK) }
