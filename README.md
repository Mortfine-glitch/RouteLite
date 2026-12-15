# RouteLite

An all-in-one helper for **World of Warcraft: Forever** (Interface 16001), Horde and Alliance. It levels you with a
step-by-step guide, an arrow and its own quest tracker, plans the best route around you or across zones, shows
dungeons with their quests and maps, helps you farm gold and read the auction house, and has a few extras such as a
pick-your-path Hero Book.

One addon, nothing else needed: the quest, NPC, item and mob data for Forever is built in. You do not need Questie
or QuestieDB (if you run Questie, RouteLite uses its icons).

## Install

1. Download `RouteLite-only-X.Y.Z.zip` from the latest [release](../../releases/latest).
2. Close the game. Unzip it into your WoW Forever folder's `Interface\AddOns\` so you get
   `Interface\AddOns\RouteLite\RouteLite.toc` (replace the old RouteLite folder).
3. Start the game, make sure RouteLite is ticked under AddOns, and log in. Type `/rlite` for the Menu.

What changed in each version: `README.txt` in the zip ("New in ..."), the release notes, or `/rlite new` in game.

## What it does

**Leveling**
- A guide window with the step you are on: start routes for levels 1 to 12 for every race, and an optional zone by
  zone guide to 60 (Alliance for now).
- A route planner: the shortest order for everything around you (pick up, do, turn in), or a plan built from your
  quest log alone.
- "Where do you want to quest?": the best zones for your level with their quests, XP and share of a level. Click a
  zone to see its quests (ready now, opening later, behind an earlier quest); Shift-click to travel there.
- Trips to any zone, trainer or place, with flight paths you know, flight times, Hearthstone, boats and zeppelins.
- A direction arrow to the next stop, the quest you clicked, your corpse, or the end of your flight. It floats over
  the world (hover it for Skip, Share and close) or sits in a small window.

**Quests**
- Its own quest tracker with live objectives, the distance to each, sections for your route and other zones, and a
  search box to find a quest, a zone or a mob. Click a quest for what comes next in its chain and what to prepare.
- The quests you can pick up near you or in the whole zone, chain tags ("Chain 3/6"), seasonal quests only while the
  event runs, Forever's own quests and drop rates, and quest hints.
- Quest pins on the world map and the minimap, a mob grinding map, Forever's rares and dungeon entrances.

**Dungeons**
- The dungeons for your level with their quests, lead-ins, items to bring and chain steps, plus maps for every
  dungeon (including Forever's new ones) with bosses and quest NPCs.

**Gold, professions and the market**
- Farm sessions (gold and XP per hour, lockouts) and a farm planner: "What do you want to farm today?" with goals.
- Auction house scans, seven days of prices, a price chart and a RouteLite tab in the auction house.
- What to train at your class trainer, professions with their next rank, disenchant results, places of interest,
  merchant helpers (sell greys, repair, restock), rare and treasure alerts, campfire and sleeping bag timers.

**Look and extras**
- Colour skins and full skins with their own frames, lettering and arrow; resizable windows; chat tab setup.
- A calculator and the Hero Book, a solo pick-your-path adventure with dice-rule fights (books I and II).

The full list, with every setting and command: `/rlite help all` in game.

## Repository

- `RouteLite/`: the addon (Lua 5.1, Interface 16001). `RouteLite/Data/`: the built-in data.
- `RouteLite-Market.html`: open it in a browser after `/rlite market export` for price charts (nothing is uploaded).
- `tests/`: the test suite (Python + lupa with a mocked game API); `tests/tools/`: the data builders.
- Run the tests: `cd tests && for t in test_*.py; do python3 $t; done`
- A change to `## Version:` in `RouteLite/RouteLite.toc` on `main` builds the release (both zips and the notes).

## Credits

- Quest, NPC, object and item data: QuestieDB (Forever) by the Questie and QuestieDB teams, GPLv3.
- Forever quests, drop rates, hints and rares: DonData, All The Things and ForeverDB.net. New and changed items:
  Forever Gear Database (MIT). Flight times: InFlight (MIT). Trainer lists: What's Training? (MIT). The 1-60 guide:
  vanilla-1-60-guidelime (MIT).
- Mob levels, loot, quest rewards and bosses: the CMaNGOS Classic-DB, GPLv3.
- Dungeon map positions and the pictures in `RouteLite/Media/DJ`: Dungeon Journal by Exehn, used with the author's
  permission.
- Hero Book rules: SRD 5.2.1 (CC-BY-4.0). Hero Book pictures by Jacob.
- Fonts: SIL Open Font License.

Details and licences: `RouteLite/Data/CREDITS.txt`, `RouteLite/Media/DJ/CREDITS.txt`,
`RouteLite/Media/Fonts/FONTS-LICENSE.txt`.

## License

GPL-3.0, see `LICENSE` (RouteLite carries GPLv3 data, so the addon is released under the same licence).
