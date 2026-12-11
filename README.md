# RouteLite

The swiss knife of WoW Forever: a leveling guide with an arrow, a quest tracker, quests near you, dungeon maps, a
grind map, a farm planner ("What do you want to farm today?"), Auction House prices and nine full skins.

## Install

1. Download `RouteLite-only-X.Y.Z.zip` from the latest [release](../../releases/latest).
2. Unzip it into `World of Warcraft\_classic_\Interface\AddOns\` so you get `Interface\AddOns\RouteLite\RouteLite.toc`.
3. Restart the game, or `/reload`. Open it with `/rlite`.

What changed in each version: see `README.txt` ("New in ...").

## Repository

- `RouteLite/`: the addon (Lua 5.1, Interface 16001)
- `tests/`: the test suite (Python + lupa with a mocked game API), `tests/tools/`: the data builders
- Run the tests: `cd tests && for t in test_*.py; do python3 $t; done`

## Credits

- Quest, NPC, object and item data: QuestieDB (Forever) by the Questie and QuestieDB teams, GPLv3.
- Mob levels, loot, quest rewards, bosses: the CMaNGOS Classic-DB, GPLv3. See `RouteLite/Data/CREDITS.txt`.
- Dungeon map positions and the pictures in `RouteLite/Media/DJ`: Dungeon Journal by Exehn, used with the author's
  permission. See `RouteLite/Media/DJ/CREDITS.txt`.
- Fonts: SIL Open Font License, see `RouteLite/Media/Fonts/FONTS-LICENSE.txt`.

## License

GPL-3.0, see `LICENSE` (RouteLite carries GPLv3 data, so the addon is released under the same licence).
