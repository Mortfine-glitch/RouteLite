RouteLite - test harness
========================
The addon is Lua for World of Warcraft, so there is no way to run it here for real.
These files stand in for the game: wow.lua fakes the frames, events and API the
addon calls, harness.py loads every module of RouteLite in the order of the .toc,
and each test_*.py drives it and prints one line per check.

The tests find the addon in a RouteLite folder next to this folder (or inside it); set ROUTELITE_DIR to point
anywhere else.

Run them (needs python3 and "pip install lupa"):
    python3 test_windows.py          one suite
    for t in test_*.py; do python3 $t; done | grep -c '^OK'

audit.py walks every window and flags any label wider than the room it has;
audit2.py repeats that audit in seven different states (guide folded, tabs,
categories, a quest log full of long titles). Both are also run from inside test_wording.py and test_windows_026.py.

test_028.py covers 0.28.0 (Within gone, the minimap arrow, the Tracker sorted by progress, the game's colours).
test_027.py covers 0.27.0 (route steps, the ghost arrow, flight timers, log clean-up) and test_calc.py the
calculator, including texts it must refuse.

test_windows_026.py covers 0.26.0: the trip in the Route tab and its end on arrival, the arrow's x, the buttons of the
folded guide, the Zone tab, and long lines wrapping instead of being cut.

qdbload.py is an unfinished attempt to load the real QuestieDB outside the game:
43 of its 54 files load, the rest trip on the corrections loader. Not needed for
the suites above. The reliable way to get real data is /rlite scout in game.

What this CANNOT check: how anything actually looks or behaves in the real client.
Fonts, textures, the taxi API, trainer reading, map pins and the blue button skin
are all unverified until someone runs the addon in game.
