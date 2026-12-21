RouteLite 0.57.2  -  leveling helper for World of Warcraft: Forever (Horde and Alliance)
=========================================================================

WHAT IS IN THIS ZIP
  RouteLite\   the addon, with its own quest data in RouteLite\Data

Nothing else is needed: no Questie, no QuestieDB. If you already use Questie, RouteLite shows its icons.

INSTALL (2 minutes)
  1. Close the game.
  2. Open your WoW Forever folder, then Interface\AddOns
     (the folder that already holds your other addons).
  3. Copy the RouteLite folder into it (replace the old one). The QuestieDB folder of older packages can be
     deleted if nothing else uses it.
  4. Start the game. On the character screen click "AddOns" and make sure RouteLite is ticked.
  5. Log in. You should see the guide window on the left. Click "Menu" for every setting.

WHAT YOU GET
  New in 0.57.2   Farm and gold is now a small bar: gold per hour, gold earned, kills and time, with a pause /
                  resume button and a new session button (asks first). Hover it for coin, quest gold, items, XP
                  per hour, instances and your best 3 drops; click it for the full window (or /rlite farm full);
                  drag it anywhere. Amounts show in gold, silver and copper again (in 0.57.1 every money line
                  showed the gold in your bags as a plain number).

  New in 0.57.1   Farm and gold counts your loot again. On Forever the "You receive loot" and coin lines in chat
                  can be hidden from addons, and the window then counted no items and no coin. It now reads what
                  you take from the loot window and the coin you pick up, so items, coin, gold per hour and Best
                  loot fill in again. Quest rewards still count from chat when it can be read; nothing counts twice.
                  Fixes the Farm.lua:107 error on every loot (the Forever client names an item lookup differently),
                  which also left item names and prices blank in Market, Restock, Disenchant and quest item tips.
                  The Hero Book has left RouteLite: it is becoming a game of its own (Menu > Extras and
                  /rlite book no longer open it). The addon is about 0.8 MB smaller.

  New in 0.57.0   Previews. In "Where do you want to quest?", click a zone to see its quests in a window of its
                  own: the quests of your log there, the ones ready to pick up (with XP, or "hard"), the ones that
                  open at a higher level, and the later steps of chains (folded). Click a quest for a waypoint to
                  its giver; Shift-click a zone to travel there at once. In the Quest Tracker, click a quest for
                  what comes next in its chain: each next step, where it starts, the level it needs, and what to
                  prepare (items to keep or bring, a next step in another zone). Shift-click a quest sets the
                  waypoint as before. The tracker has a search box (the magnifier at the top): type part of a
                  quest, a zone or a mob and only the matching quests stay; matching zones show on top (click one
                  for its quests); Esc shows everything again. The arrow comes back on by itself when you click a
                  quest line, and a small arrow button next to Reroute brings it back too. New arrow look: the arrow
                  floats over the world with the distance and the target under it; hover it for the quest, XP,
                  Skip, Share and close. Settings > Arrow > Arrow look (or /rlite arrow look card) brings back the
                  window. Quest items you use (a rod, a flare, a sample jar) get a button at the start of their
                  quest in the tracker: click it to use the item, in combat too, with its cooldown and count. In a
                  fight the buttons stay put (the game locks them) and catch up with the list right after. The
                  search box also finds a close spelling ("blacr" finds Blackrock Depths) and offers dungeons.

  New in 0.56.1   Fixes from BugSack. No more "secret string" error on every target, mouseover and nameplate
                  (thousands a session). Farm and grind spot tooltips in the detached windows show again. Sharing a
                  step's map pin to /say no longer fails with "Invalid escape code": the step's icon is left out.
                  Chat tabs: setting them up no longer leaves the chat dock with an addon's value (the cause of the
                  blocked ChatFrame1 and the secret lineID errors); type /reload once after setting them up. The
                  auction filter only runs while you have an Auctions tab.

  New in 0.56.0   Hero Book is a campaign. It opens on a bookshelf: each book with its levels, the endings you
                  found and where your hero stands. Your hero walks from book to book and keeps level, XP, gold,
                  bag and the deals made; a "Previously..." page says what the coast remembers. Book II, Ashes of
                  Aurenth (levels 3 to 5): a fallen sky-city on the Ashfall Moor, 6 endings. Never played book I?
                  Take a ready-made level 3 hero. Levels 4 and 5: choose how your abilities grow, then Extra
                  Attack (Fighter), Fireball (Wizard), Uncanny Dodge and Sneak Attack 3d6 (Rogue). Heroes lists
                  every hero you made; Campaign log shows each book finished. /rlite book shelf.
                  Pictures by Jacob: book covers, chapter pictures, speakers' portraits, foes and bosses in
                  fights, ending pictures for each class, item icons in the bag and faction emblems
                  (Settings > Look > Hero Book pictures, or /rlite book pictures, to turn them off).

  New in 0.55.6   Quest pins on the minimap: the big pins, the spawn dots and the ! and ? around you, in each
                  quest's colour. They turn with the minimap if yours turns, fade near its edge, and show the same
                  tooltip as on the world map. New pin look on both maps: WoW's own attack sword, use cog and loot
                  bag on a dark disc ringed in the quest's colour. Settings > World map > Quest pins on the minimap.

  New in 0.55.5   The quest dots and grind squares no longer fade on the world map: they are drawn at the level of
                  the map's own points of interest, so the game's map art no longer covers them.

  New in 0.55.4   Quest pins like pfQuest: a big pin in the middle of each thing's biggest camp, and a small dot in
                  the quest's colour at every other spawn (up to 40 per thing), so you see the whole camp. Each
                  quest of your log has its own colour. Hover a pin: the other quests' pins fade. The pins no
                  longer blink while the map is open (they were drawn again each time the game updated the log).
                  Settings > World map > Pin size. /rlite pins: how many pins the open map shows.

  New in 0.55.3   The objective pins look like WoW: the game's own icons (gear, crossed swords, bag), round, in
                  the gold ring of the minimap buttons. Game files only: no restart needed.

  New in 0.55.2   A map pin for each thing to kill, click or loot. Each tablet, chest or mob of a quest has its own
                  pin (one per spawn area), with icons by kind: a cog for things to click (an item that comes
                  from an object counts), a sword for mobs to kill, a bag for items that drop from mobs. The tooltip
                  shows that thing's own objective; once it is done its pins go away. Settings > World map >
                  A pin for each objective (off: one pin per area for the whole quest, as before).

  New in 0.55.1   "Plan from my quest log": a trip the route started by itself is dropped as soon as the zone
                  you are in has log quests to do (it kept sending you to the next zone). A trip you pick stays.

  New in 0.55.0   Hero Book replaces Sky Raid (Menu > Extras > Hero Book, or /rlite book): a short adventure in which
                  you are the hero, to read between crafts. One page of story at a time, then two to five choices.
                  - Make a hero: Fighter, Wizard or Rogue, a name, and the six abilities (the class's best spread or
                    4d6 for each). Hover a class for what it does.
                  - Risky choices say what they test and how hard ("Dex check - hard"); hover for your bonus and your
                    chance. The roll is shown with its sum: d20 13 + Dex 3 + Stealth 4 = 20 vs 16, success.
                    Advantage rolls two dice and keeps the best; the other die is shown too.
                  - Fights: you and the foe with health bars, a log that explains every hit, and your class's moves
                    (Second Wind and Action Surge, Fire Bolt, Magic Missile, Shield and Scorching Ray, Hide then
                    strike with Sneak Attack), potions and, sometimes, running away.
                  - Short rests (Rest: spend a hit die), long rests at camp pages, levels 1 to 3, a bag whose items
                    open new choices. Fall in a fight and you wake at the last camp with half your gold.
                  - Book 1, The Lantern Mine, on the Ember Coast: 61 pages, 4 chapters, 6 endings. It saves on every
                    page, per character; Hero > Endings shows the ones you found (kept when you start over).
                  - Back a page after a plain move (never after a roll, a fight or a purchase). Start over asks first.
                  - /rlite book new (a new hero), /rlite book reset (hero and endings, asks first).
                  Rules from the System Reference Document 5.2.1 by Wizards of the Coast LLC (CC-BY-4.0), cut down
                  for one hero; the story, setting and names are RouteLite's own (Data/CREDITS.txt).
                  Sky Raid is gone, with its scores and camp upgrades.
  New in 0.54.1   Disenchant results now show for every enchanter: when the game writes "Disenchantable" on the
                  tooltip, that is enough. /rlite de [item] says what RouteLite sees.
                  Market list: the change is from the middle price of the days before, so one odd cheap day no
                  longer makes +400%. Jumps of 300% or more say "spike", items usually listed once or twice say
                  "rare"; both go after the real moves. Items the game has no name for (Forever's own items)
                  take their name from the auction house.

  New in 0.54.0   A clean look. Buttons are flat and take the skin's colours in every window (Settings > Look >
                  Flat buttons brings the game's red buttons back). The Menu is a list of rows with short hints.
                  Settings: small switches for choices, lighter toggles. Market window: one top bar with a single
                  Scan button, prices in gold / silver / copper columns, the price once and big, a chart with
                  price lines, days, dots and the average, and style / days switches under it. Items with too
                  little data say "new" instead of +6567%. Trip steps show the flight time on the right.
                  Enchanters see what green, blue and purple armor and weapons disenchant into (Shift: chances).

  New in 0.53.1   Shorter mob tooltips. Many objectives for the same thing (the Green Hills of Stranglethorn pages)
                  are one line, finished ones are left out and at most 3 quests show. Shift: everything.
                  Skin fonts fixed: the guide's step kept falling back to the game's font after each refresh, a
                  skin change could bring back the wrong lettering, and rows made after a window opened (tracker
                  lines, settings rows, chart labels) now get the skin's lettering too.

  New in 0.53.0   Easier to use. Forget, Remove and Reload ask first, then say what was done. Each Settings page
                  ends with "Reset this page" and how many of its settings you changed. A small ? on each window
                  explains it. Item tooltips show one line per topic: hold Shift for the details. The Market chart
                  comes in 5 styles (price line, range bars, candles, day by day, ticker) with options under it
                  (listed, average, band, last 3 days or the week), also in Settings > Market. /rlite new lists
                  what changed after an update.

  New in 0.52.1   An Auctions chat tab. Settings > Look > Set up chat tabs now adds it: only the auction house lines
                  (sold, expired, outbid, won, cancelled) show there, and they leave General. Already set up? Click
                  Set up chat tabs once more: only the new tab is added.

  New in 0.52.0   Clearer words. Chat messages speak the game's language and say how to fix a problem; /rlite
                  opens the menu, /rlite help lists the common commands (/rlite help all for every one); Settings >
                  Helpers is split into Tooltips, Merchants, Alerts and Gold farming; Settings > Advanced > Credits
                  lists where RouteLite's information comes from.

  New in 0.51.1   Forever items for gold. Menu > Market has two new lists: "Forever items on the auction house"
                  (the items new or changed in Forever you have a price for, dearest first: most players still price
                  them from Classic memory) and "Forever crafts for your professions" (what you can make that is new
                  or changed in Forever, with its price and the skill it needs). Click a line for its price chart.

  New in 0.51.0   An optional full leveling guide. Settings > Guide & route > Guide: "start routes" (levels 1-12,
                  then you choose your zones: as before, the default), "full 1-60 guide" (after the start route, a
                  zone-by-zone guide to 60 with a waypoint on most steps; it starts at the zone for your level), or
                  "off" (only the zone picker). /rlite guide start | full | off. The full guide is Alliance 12-60 for
                  now; Horde follows when its authors publish it. From vanilla-1-60-guidelime (MIT).
                  Quest markers on the world map: one per spawn area of the mob or object (up to 8 per quest),
                  instead of the first 4 spawn points, so a mob that stands in several places shows them all.

  New in 0.50.0   What Forever changed in items. Item tooltips say "New in Forever" (about 3,600 items: gear,
                  recipes, consumables) or what Forever changed since Classic Era (about 2,000, with the Classic
                  stats), and which vendor sells it and for what. Settings > Helpers > "New and changed items on
                  tooltips". Data from Forever Gear Database by Rothirr (MIT).

  New in 0.49.0   Forever's rares and services. A skull on the world map wherever one of Forever's 375 rares can
                  stand; hover it for its level, respawn time and best loot, click it for the arrow (Settings >
                  Helpers > "Forever's rares on the world map"). The rare alert adds the rare's respawn time. Places
                  of interest has a "Rare mobs" list, and Forever's own inns, flight masters, banks, vendors and
                  trainers fill the places the quest data missed. Data from DonData and ForeverDB.net
                  (https://foreverdb.net, GPLv3).

  New in 0.48.3   Holiday quests only during their holiday. Winter Veil, Hallow's End, Darkmoon Faire, Lunar
                  Festival, Midsummer, Love is in the Air and Children's Week quests leave the quest list, the arrow
                  and the map while the game's calendar says the event is not running. Until the calendar answers,
                  they show once you meet their giver. Settings > Quests > "Seasonal quests": only during the event
                  (default) or always. /rlite season says which holidays run today.

  New in 0.48.2   Forever's own numbers. Quest item drop rates measured on WoW Forever (762 items, from
                  ForeverDB.net) replace the Classic ones in the quest tooltips ("69% drop on Forever"); a mob's
                  tooltip says its drop chance, an item's tooltip lists where it drops, and the route sends you to
                  the mobs with the best rate first. Quests that start from an item or an object now show in the
                  quest list, marked (item) or (object), at the mob that drops the item or at the object, and their
                  tooltip says where the item comes from. Hints for quests whose way is hard to see show in the
                  quest tooltip and on the quest map pin. Data from DonData (MIT) and ForeverDB.net
                  (https://foreverdb.net, GPLv3).

  New in 0.48.1   Classic + Forever quests. About 250 quests Forever re-numbered (duplicates), never offers or
                  never finished are left out of every list, Forever's own quest givers are used where they changed,
                  and Forever's "Praise from the Emerald Circle" is added. Settings > Quests has a new switch, "Only
                  quests in Forever's data (strict)", off by default: on, it also hides about 780 Classic quests
                  Forever's data does not list (/rlite forever strict | all). Data from DonData (All The Things'
                  Forever data, MIT, and player reports, GPLv3).

  New in 0.48.0   Flight times built in: every flight of WoW Forever has its time from the start (from the addon
                  InFlight, MIT licence), so the arrow counts a flight down and the trip planner weighs it right
                  without timing it first. Your own timed flights still win. New helpers (Settings > Helpers):
                  a round campfire icon counts down the minute until Camp Benefits start and chat warns you 5
                  minutes before they end; a sleeping bag icon shows Well Rested filling up and says when it
                  reaches 3% (/rlite camp target N to change it, /rlite camp test to place the icons).

  New in 0.47.9   Route from your quest log: turn on "Plan from my quest log" (Route tab, or Settings > Guide &
                  route, or /rlite fromlog). RouteLite lists every zone and city your log quests still need, in the
                  best travel order, and plans their objectives and turn-ins without new pickups ("Pick up quests on
                  the way" adds only the givers close to the route). When nothing of your log is left where you are,
                  the trip to the next zone starts by itself. Grey quests and quests with no known spot are listed
                  apart. Also: right-click a quest in the quest list to hide one you cannot take, and RouteLite
                  hides a quest by itself when its giver does not offer it to you (Settings > Quests > Hidden
                  quests to bring them back, /rlite hidden).

  New in 0.47.8   Fix: the map pin from a quest line you clicked stayed on the map. When you reached the spot before
                  the objective was done, the arrow let go and nothing removed the pin afterwards. Now a quest line's
                  pin stays while you work there and goes when that objective is done, a quest giver's pin goes once
                  you take the quest, and any other pin goes when you arrive.

  New in 0.47.7   Fix: the turn-in "?" was missing on the map (and the tracker said nothing about turning in) for
                  quests where you only have to go and talk to someone, and for some quests whose objectives were
                  all done. Quests handed in at an object (a board, a chest) now get their "?" too.

  New in 0.47.6   The dungeon map over the world map now covers the whole map area on a solid background and is
                  drawn above the map's own icons, so nothing of the game's map shows around or through it.
                  Right-click it to see the game's map just this once (it comes back next time you press M).

  New in 0.47.5   Inside a dungeon, M now draws the RouteLite dungeon map right over the world map (picture, floor
                  tabs, bosses, entrance, quest NPCs, and your quests and bosses on the right) instead of opening a
                  second window. It moves and closes with the map. The "RouteLite: on/off" button in the map's lower
                  left corner hides it to show the game's own map (remembered; also /rlite dmap overlay).
                  /rlite dmap NAME and the dungeon list still open the separate window.

  New in 0.47.4   Fix: a waypoint you set by clicking a quest line in the tracker now goes away by itself once that
                  objective is done, the quest is complete (title line), or the quest is turned in or abandoned. The
                  map pin goes too, unless you moved it yourself.

  New in 0.47.3   Scroll bars you can drag: hold the gold thumb and pull it, or click anywhere on the bar to jump
                  there. Works on every list (Quests here, Dungeons, Places, Training, the zone picker, detached
                  windows), the quest tracker and the settings; the thumb brightens under the mouse and the wheel
                  still works. The classic dungeons (Zul'Farrak, Sunken Temple, Lower and Upper Blackrock Spire,
                  Shadowfang Keep's upper floor) now use the game's own maps, so the download is smaller.

  New in 0.47.2   Fix: after a skin change, button labels could go blank until /reload. The skin fonts now load once at
                  startup, and every text whose font changes is drawn again right away.

  New in 0.47.1   Skin lettering fix: button labels no longer spill out of their buttons with the Pixel skin (or any
                  wide lettering). Buttons now use the skin's narrow body lettering and step down in size until they
                  fit; titles keep the skin's title lettering.

  New in 0.47.0   Gold farming. "What do you want to farm today?" (Farm window button, Settings > Helpers, /rlite want)
                  shows the best spots near you for gold or for one item: gold an hour with a likely range, or items an
                  hour, the mob, its level and where. Quick picks for your level (gold, the cloth of your level, leather
                  when you skin) or any drop: /rlite want silk cloth 40 sets a goal with a countdown ("12 / 40, about 25
                  min") and says when you have them. Click a spot for the arrow; the world map lights the spots in blue to
                  magenta while a target is set. A kill's value comes from the game's loot tables (coin, junk at vendor
                  price, trade goods and skinning at auction prices when Market or Auctionator knows them); greens and
                  blues are shown apart as bonus chances. RouteLite also learns what each mob drops for you and blends it
                  in, fully after about 50 kills. Kills an hour come from your farm sessions (50 until it has seen you).
                  Dungeon maps: every dungeon now has a picture. The ones the game has no map for (Zul'Farrak, Sunken
                  Temple, Blackrock Spire, the new Forever dungeons) use Dungeon Journal's pictures by Exehn, used with
                  the author's permission (see RouteLite\Media\DJ\CREDITS.txt).

  New in 0.46.0   The full skins now look like their mockups everywhere, not just on the frame. Each one has its own
                  arrow picture (iron and gold, compass, wax seal, chevrons, pixel, spearhead, rune circle, crescent,
                  gear and needle; Settings > Arrow > "Arrow style" keeps the classic arrow). The guide's "Now" heading
                  changes per skin: a big step number (Forge), Roman numerals (War banner), a segmented bar (Pixel,
                  Scourge), moon phases (Kaldorei), a timeline of the next steps (Arcane), a work order with XP, gold
                  and time tiles (Goblin) and a small route sketch (Field journal). The quest window gets a marker
                  before each quest (diamond, skull, leaf), a stamp on finished quests ("PAID OUT", "COMPLETE!",
                  "done!") and progress under each objective as a bar, a ring, ticks or blocks. "Quests here" rows get
                  chips, pills, pennants or a note tint. Windows take the skin's names (Contracts, LOG, Orders, Ledger,
                  Tasks...). New in Settings > XP bar: "RouteLite XP bar (skinned)", a second bar in your skin's style
                  with quest XP and kills to level; the game's own bar is never touched. All pictures are original,
                  drawn for RouteLite.

  New in 0.45.0   Nine new skins and a cleaner Settings window. Settings > Look shows every skin as a small card:
                  Forge, Arcane glass, Field journal, Ghost HUD, Pixel quest, War banner, Scourge, Kaldorei and
                  Goblin. A full skin changes the frame (square, clipped or deeply cut corners, thin or thick border, a
                  band along the top, Goblin's hazard stripes), the colour of the titles and the arrow, and brings its
                  own lettering (switch "Skin font" off to keep the game's font). Ghost HUD drops the background: the
                  text sits on the world. Your 8 colour skins are still there. The Settings window is bigger, with a
                  search box ("arrow", "xp", "skin"...), the topics regrouped (Guide & route, Quests, Arrow, World map,
                  XP bar, Helpers, Market, Look, Advanced), section titles, a grey line under each setting saying what it
                  does, switches, buttons on the right for actions, and the mouse wheel to scroll a long page. Fonts:
                  open-licence fonts, see RouteLite\Media\Fonts\FONTS-LICENSE.txt.

  New in 0.44.0   Less memory, same addon. The map points of NPCs and objects are stored packed and read back when
                  needed (about 6.5 MB less), and at login RouteLite leaves out the quests your character can never do,
                  other races and other classes (about 3.5 MB less; a quest in your log is always kept). /rlite mem says
                  how much RouteLite uses, /rlite clean empties its caches, and Settings > Advanced has both plus a
                  Reload UI button and "Keep quests of other races and classes". Small caches empty by themselves when
                  you change zone, and one line in chat tells you when RouteLite goes over 60 MB.

  New in 0.43.9   Dungeon map window. Forever's world map does not show dungeon maps, so RouteLite draws them in a
                  window of its own from the game's own map tiles: where you come in, the bosses numbered in order (the
                  ones your quests need in orange), quest NPCs inside, and beside the map your quests there with their
                  progress and the boss list. One tab per wing and floor (Scarlet Monastery, Dire Maul, Blackfathom
                  Deeps...). Open it with "Dungeon map" on a dungeon's page or /rlite dmap NAME; inside a dungeon it
                  opens with the world map. The new Forever dungeons have no map picture in the game: their bosses are
                  listed. Positions from Dungeon Journal by Exehn, used with the author's permission (thank you!).
                  Entrances: the icons now show the first time the map opens (they waited for another map before),
                  a dungeon's name is written once per map (Dire Maul's other doors are the icon alone, "Another door
                  of it"), and the icons are bigger. /rlite dmap check says why a map shows no entrance.

  New in 0.43.8   Dungeons on the map. Every dungeon entrance has a portal icon with the dungeon's name and levels
                  on the zone's world map (two dungeons behind one door share an icon; Stratholme, Uldaman and others
                  show each door); on a continent map the icons are smaller, without text. Hover: levels, your quests
                  there and the entrance; click: the arrow to the entrance; Shift-click: its page in Dungeons.
                  Settings > Guide > Dungeon entrances on the map.
                  Dungeon maps: a "Dungeon map" button on a dungeon's page, or /rlite dmap NAME, opens the game's own
                  map of it. Inside a dungeon the world map opens on it (the game cannot tell where you are there).
                  On a dungeon's map the zone box lists your quests there with their progress, how many more you can
                  pick up, and its bosses in order; the ones your quests need are marked *. Bosses: CMaNGOS Classic-DB.
                  The quest data has no positions inside dungeons, so nothing is pinned on a dungeon's own map.

  New in 0.43.7   Chat tabs: Guild (guild and officer chat) and Party (party, raid, raid warnings and instance chat)
                  join Whispers, Loot and Trade/LFG. Like whispers, they also stay in General. Click Set up chat
                  tabs again to add them.

  New in 0.43.6   Chat tabs in one click: Settings > Look > Set up chat tabs (or /rlite chat). General keeps talk,
                  party, raid, guild, whispers and system messages; Whispers shows only whispers; Loot gets loot,
                  money, XP, reputation and skill-ups; Trade/LFG gets the General, Trade and LookingForGroup
                  channels. Your other tabs, your own channels and the Combat Log are left alone. Click again to
                  reset the tabs; "Remove RouteLite chat tabs" closes them and puts everything back in General.
                  Not during a fight. Farm window: the price setting now reads "auction house, else vendor".

  New in 0.43.5   Optimization pass, nothing changes on screen. A burst of quest events (one kill fires several)
                  gives one refresh instead of one per event (XP bar, nameplate stars, Quests here). The grind
                  squares, quest icons and zone box share one world map watcher that sleeps while the map is closed.
                  The arrow only redraws its texts when they change. The zones of your log quests are worked out
                  once per quest (about 10x less work after each kill). The quest giver preview is remembered until
                  your log or level changes. The guide's tab counts are only updated while the guide is shown.

  New in 0.43.4   Quest data updated to QuestieDB 1.1.13 (latest fixes for Forever).
                  Quest giver preview: hover an NPC to see the quests you can turn in to it, then the quests it
                  gives you now (with XP), and "N more later (next at level X)". Hold Shift for what each asks.
                  Low-level quests: Settings > Quest list > Low-level quests: hide grey, hide grey and green, or
                  show all. Applies to Quests here and to the world map icons.
                  World map: quest icons keep the same size in the small and full-screen map; hovering an
                  objective shows the quest, the objective and your progress (several quests in one tooltip).
                  Zone box on the world map (Settings > Guide): the open zone, or the zone under the mouse on a
                  continent, with the same info as the Zones tab and a "Travel here" button. Click its title to fold it.

  New in 0.43.3   Dungeons: the game gives no position inside an instance, so the Route tab found nothing ("No route
                  yet") and filed every quest under "Not on your route". Now, inside a dungeon (dungeon mode on),
                  the Route, Zone and Tracker tabs all list the dungeon's quests unfolded with live objectives
                  ("Troll Temper: 3/20"). Quests filed under the dungeon's name in your log count at once, without
                  waiting for the dungeon list. The guide says "In Zul'Farrak: 2 of your quests are here", and
                  Quests here becomes "Quests for Zul'Farrak" with the dungeon's quests you can still take.
                  Fixes: pressing Shift no longer asks the game to rebuild the tooltip (that broke the game's tooltip
                  code: "secret table value", "UnitPlayerControlled"); the Shift lines are added to the item tooltip
                  instead. No more "GetPlayerMapPosition" error inside an instance (there is no map there).

  New in 0.43.2   Fix: pressing Shift while a player's or a mob's tooltip was shown made the game's tooltip code fail
                  ("UnitPlayerControlled ... Secret values"). Shift now redraws only an item tooltip RouteLite priced.

  New in 0.43.1   XP bar text easier to read: outlined letters on a dark strip, drawn above the bar's dividers.
                  Settings > XP bar: Text position (on, above or below the bar) and Text size (small, normal, large).

  New in 0.43.0   Mob grinding map (Settings > Guide): coloured squares on the world map where mobs give the most XP
                  for your level (green some, yellow good, orange best). Hover a square for its mob and XP, click it
                  for the arrow. Options: count elites, mob levels (-2 to +3, -4 to +2, 0 to +4), opacity.
                  /rlite grind lists the best spots near you. Built from mob spawn points and levels (new
                  Data/Mobs.lua, CMaNGOS Classic-DB): it shows how many mobs stand there, not respawn speed.
                  Quest icons on the world map (Settings > Quest list, on by default): ! to pick up, ? to turn in,
                  dots for objectives. Hover: name and level; click: the arrow. Off by itself while Questie runs.
                  XP bar (new Settings topic): text on the game's bar ("42% - 81.3k to go - 3 ready +12.4k -
                  ~281 kills - 50: +10 quests"), each part on or off, shown always, on mouse over or out of combat.
                  Kills counted for a mob of your level, your target or the best grind spot (rested XP counted).
                  The bar's tooltip adds kills to level and the quests that open at the next level, by zone.
                  After a level-up the guide says for 3 minutes what it opened ("Level 50: 10 new quests ...").
                  AH tooltip: one line, the latest scan price. Hold Shift: this stack, all you own, a full stack.
                  (The typical price and the week's range stay in the RouteLite tab of the auction house.)

  New in 0.42.1   Market tooltip: what a stack is worth. Hovering a stack in your bags adds "AH x12 (this stack)"
                  and "AH stack of 20" (the item's full stack), at the typical price (today's when there is none yet).
                  Hold Shift for x5, x10, the full stack and all you own (bags + bank), each at today's / typical.

  New in 0.42.0   Zones: the quests already in your log count for their zone. Before, a zone only counted the quests
                  you could still pick up, so taking the last one made it say "little left for you (0 quests)".
                  A log quest counts where the quest log files it, where its objectives are, and where you turn it in
                  once complete. "Where do you want to quest?" gets a "Quests in your log" part (every zone where
                  they still wait, with their count and XP; click to travel) and a "(2 in log)" tag on zone lines.
                  The guide line and the Zone tab say "1 quest in your log, 0 to pick up" instead of "nothing left".

  New in 0.41.8   Professions: Wowhead is gone (some of its Forever guides, Herbalism for one, did not open). Every
                  guide link is wow-professions.com/forever; the site switch is removed from the window, from
                  Settings > Market and from /rlite prof.

  New in 0.41.7   Professions: the guide links now open wow-professions.com/forever by default (Alchemy, Blacksmithing,
                  Enchanting, Engineering, Leatherworking, Tailoring, Mining, Herbalism, Skinning, First Aid,
                  Cooking, Fishing).
                  New in the Professions window: Lockpicking (rogues), and a "More guides" part with Fishing +
                  Cooking, Camping and Merchant's Favor, all from wow-professions.com.

  New in 0.41.6   Market: a "typical" price beside the cheapest one. The full scan reads every listing, so it now also
                  keeps what the cheapest quarter of all the units listed cost on average: one cheap listing of 1
                  no longer sets the price alone. It shows in the item tooltip ("AH (typical)"), under the item's
                  name and in the day table ("Typical" column; the day's highest is still in the hover). Browse
                  lists and the category scan only see the cheapest price of each item, so the typical price comes
                  from full scans only.

  New in 0.41.5   The Menu starts with Settings..., then the windows in three groups: Leveling (quests to do here,
                  choose a zone, dungeons, what to train, places of interest), Gold and professions (farm and gold,
                  market, professions) and Extras (calculator, Hero Book since 0.55).

  New in 0.41.4   Market: the item's week as a table, and sparklines in the list (option 5 of the chart mockups):
                  - Each item in the list has a small line of its week's prices (green going up, red going down)
                    and its change over the week, so the items that move stand out while you scroll.
                  - Clicking an item shows its days one per line: lowest, highest and last price, the change from
                    the day before, and how many were listed. Hover a day for its first price too. This replaces
                    the candles, which looked like a flat line when an item had only one scan.
                  - The RouteLite tab and the charts window are plain black.

  New in 0.41.3   Market fixes:
                  - Most scanned items were missing (465 of 7240): an item scanned before the game had loaded it was
                    saved with an unknown quality, and RouteLite then could not read it back. Those items now show
                    in the list, in every category, and their price shows in the tooltip again. Nothing to rescan:
                    the prices you already saved are read correctly.
                  - Items listed as "item 14457": the name is taken from the game as soon as it knows the item
                    (it is asked when the row is shown) and saved with the price.
                  - The count under the list says how many saved items could not be read, if any.

  New in 0.41.2   Fixes for the RouteLite tab of the auction house:
                  - "Cannot anchor to itself": the tab is now added correctly next to Buy, Sell and Auctions.
                  - Its page is opaque and on top: the game's browse list no longer shows (or catches clicks) under
                    it, and clicking Buy, Sell or Auctions closes it.
                  - The item list showed only the items known when it was first opened (454 of 7200): it now
                    follows every new price.
                  - Category filter under the search box: Weapons, Armor, Consumables, Trade Goods and their kinds
                    (Metal and Stone for ore and bars, Herbs, Cloth, Leather, Elemental, Enchanting...), Recipes...
                  - Coins with the gold, silver and copper icons everywhere, drawn by RouteLite (on Forever the
                    game's own coin text fell back to plain "4s 92c").
  New in 0.41.1   The RouteLite tab of the auction house is added a moment after the window opens, and if it can't
                  be added the reason is said in chat. /rlite market tab (with the auction house open) reports what
                  RouteLite sees and opens the tab.
  New in 0.41.0   Settings window (Menu > Settings..., or /rlite settings): every setting by topic down the left
                  (Guide, Quest tracker, Arrow, Quest list, Helpers, Market, Look, Advanced), with checkboxes for
                  on / off and a value to click through for a choice. The start routes are in Settings > Guide.
                  The Menu now only opens windows, so it is about a third as tall.
                  - RouteLite tab at the bottom of the auction house (next to Buy, Sell, Auctions): the scans, every
                    item you priced with a search box (sort A-Z, biggest moves or price), and a chart of the
                    item's last 7 days drawn in game: one candle per day, bars for how many were listed, hover a
                    day for its prices. It replaces the side panel of 0.40.3. With Auctionator installed, the tab
                    lines up with Auctionator's own tabs. Market > Charts opens the same in a window of its own.
                  - AH prices on tooltips, in the list and on the chart use the game's coin display (gold, silver
                    and copper icons).
                  - The export box now takes up to 6000 items.
                  - Fix: in Thunder Bluff, "Nearest trainer" pointed to Mulgore. A trainer on the map you stand on
                    now always comes before one in another zone.
  New in 0.40.3   Market sits next to the auction house: a panel opens on its right with the item count, Full scan,
                  Scan by category, Export and the week's biggest moves. Its x hides it; the RouteLite button on
                  the auction house window brings it back (or /rlite market dock).
                  - The full scan no longer hangs on "Scanning..." when the server refuses it ("Internal auction
                    error"): it stops at the error, or after a minute without an answer.
                  - Scan by category: searches each category page by page, like clicking them yourself. Slower,
                    but it works whenever searching works.
  New in 0.40.2   Quests that need a profession (about 230: Blacksmithing, Leatherworking, Engineering, Fishing,
                  Cooking...) are no longer suggested when you don't have it, or not enough skill. Learn it and they
                  come back at once. (English game only for now: on another language they are left as before.)
  New in 0.40.1   Fix: "Attempt to register unknown event AUCTION_ITEM_LIST_UPDATE" at login. WoW Forever has the
                  newer auction house, so Market now uses it: the full scan asks the game for every auction at once
                  (about every 15 minutes), and every list you browse updates the prices. The sell box helper is only
                  for the old auction house: Forever's own sell box already suggests the cheapest price.
  New in 0.40.0   Market (Menu > Market (AH prices), or /rlite market): a light auction house helper, written from
                  scratch (Auctionator's code is not used).
                  - Every auction house page you look at is read. "Scan the whole auction house" reads it all at
                    once (the game allows that about every 15 minutes, with the auction house open).
                  - For each item, 7 days of prices: per day the first, highest, lowest and last cheapest buyout,
                    and how many were listed. One short line of text per item, so it stays small.
                  - Item tooltips show the AH price and the low / high of the week. The auction house sell box is
                    filled with the cheapest price minus 1 copper. Both are lines in Menu > Helpers.
                  - Farm and gold values loot at these prices first (then Auctionator, then vendor).
                  - The window shows the biggest price moves of the week.
                  - Charts: open RouteLite-Market.html (in this zip) in your browser, click Load file and pick
                    WTF\Account\(your account)\SavedVariables\RouteLite.lua (written when you log out or /reload).
                    Click an item for a stock-market style chart of its week. Or /rlite market export, Ctrl+C,
                    and Paste export in the page. Nothing is uploaded.
                  Professions (Menu > Professions, or /rlite prof): your professions with their skill, and when to
                  train the next rank. Click one for a 1-300 leveling guide link (Wowhead, or wow-professions.com:
                  click the top line to switch), shown selected: Ctrl+C and paste it in your browser.
  New in 0.39.1   Lighter on your game. The timers that rebuild the quest tracker, the quests here and the route now
                  skip the work when nothing changed (your quest log, level, zone, or where you stand): standing
                  still or fighting in one spot, the route planner runs every 30 seconds instead of every 4, the
                  tracker every 10 instead of every 2. Quest events and clicks still update everything at once.
                  The list of completed quests is read once and kept until you turn in, take or drop a quest.
  New in 0.39.0   Helpers (Menu > Helpers..., or /rlite helpers): each one has its own on / off line, all on at first.
                  - The game's quest tracker is now hidden for real (out of combat, and again whenever the game
                    shows it), so its invisible quest item buttons no longer catch clicks. In a fight it is only
                    made invisible, and hidden once the fight ends.
                  - Quest XP on the game's XP bar: a green part shows the XP of the quests ready to turn in, and
                    hovering the bar gives the numbers. The game's bar itself is never hidden or changed.
                  - Hover a mob or an item: the quests of your log that need it, with the count. A small star on
                    the nameplate of every mob a quest still needs.
                  - At a merchant: grey items sold, gear repaired, and your restock list topped up
                    (/rlite restock [item] 1000, /rlite restock list | clear | remove [item]). Hold Shift to skip.
                  - Sold an item a quest needs: RouteLite offers to buy it back. Deleting one: the game's box says
                    which quest needs it.
                  - Timed quests: the time left in RouteLite's tracker, and a warning in chat at 5 and 1 minute.
                  - Rare alerts: a box (and a sound) when a rare or a treasure shows up on the minimap or on a
                    nameplate. Click it to put the arrow on it.
                  Ideas from Polestar (GPLv3); the code is RouteLite's own.
  New in 0.38.2   Less on screen in "Where do you want to quest?": the zone lines are back to "16q  +28.9k XP  +38%".
                  The quest gold and the quest XP / kill XP split now show only when you hover a zone.
  New in 0.38.1   XP per kill. "Where do you want to quest?" now counts the XP of the mobs the quests have you kill:
                  kill objectives (10 Kobold Vermin), and for a quest item that drops, the kills its drop chance asks
                  for on average (8 items at 80% = 10 kills). The XP and level gain of each zone include them; hover
                  a zone for quest XP and kill XP apart. In Quests here, hover a quest to see each mob, its level, the
                  XP per kill at your level and the total. Classic formula: grey mobs give nothing, elites double,
                  rested XP not counted. Mob data from the CMaNGOS Classic-DB (1.12).
  New in 0.38.0   Quest gold in "Where do you want to quest?": each zone now also shows what its quests are worth,
                  the coin they give plus the vendor value of their reward
                  items (the best one when you pick). Hover a zone (or a zone button of the guide) for the split and
                  how many quests have no known figure. The figures are the 1.12 ones (CMaNGOS Classic-DB, see
                  RouteLite\Data\CREDITS.txt); each time a quest window shows its coin in game, that coin replaces it.
                  Quests newer than 1.12 have no figure until you see them in game.
  New in 0.37.8   Every window that scrolls has a scroll bar on its right edge, like the quest tracker's: What to
                  train, Places, Dungeons, the zone picker, Quests here and the windows you open on their own. The
                  gold thumb shows where you are in the list. It only shows when the list is longer than the window.
  New in 0.37.7   What to train reads your spellbook: the game keeps only the highest rank of a spell in it, so every
                  rank at or under the one you own now counts as known (a level 49 hunter no longer sees level 1
                  spells). It reads the book again whenever your spells change.
                  Pets: a section of its own. Hunters: Beast Training (what the pet trainer lists counts as known).
                  Warlocks: one Grimoire part per demon (Imp, Voidwalker, Succubus / Incubus, Felhunter).
                  Mages: a Teleports and portals section, every city of your side, known ones marked.
  New in 0.37.6   The game's own quest tracker now follows only the Menu option "WoW tracker: hidden / shown" (or
                  /rlite blizz on|off). Before, it came back whenever RouteLite's quest window was not on screen,
                  for example on the Guide or Here tab of the tabs layout.
  New in 0.37.5   Dungeons window: the buttons along the top (Journal list, New window, LFG, LFM chat, Travel, Back)
                  no longer overlap and their labels fit. A dungeon opened in its own window (New window) now has a
                  corner grip to resize it, is as wide as the Dungeons window, shows the same quest tooltips, and a
                  click on a quest of a chain opens its steps in a window of its own.
  New in 0.37.4   Fix for "[ADDON_ACTION_FORBIDDEN] RouteLite tried to call the protected function" at login: the Farm
                  window registered the combat log, which the Forever client closes to addons. It no longer does. A
                  kill now counts when a creature that fought you dies (in a dungeon every creature's death counts).
                  Values the game marks as secret are never read.
  New in 0.37.3   Blocked-action fix, second try: the game's quest tracker is no longer hidden at all. While RouteLite's
                  quest window is open it is made invisible instead (and comes back when you close ours). Hiding it
                  ran the game's own code from inside RouteLite, which "tainted" it, and the game later blocked one
                  of its own actions and blamed RouteLite. /rlite blizz off leaves the game's tracker fully alone.
  New in 0.37.2   Fix for "RouteLite has been blocked from an action only available to the Blizzard UI": RouteLite hides
                  the game's own quest tracker while its own is open, and the game shows it again when a quest moves
                  on, often in a fight. Hiding it in combat is not allowed (it holds the quest item buttons). Now
                  nothing is done to it in combat; it is hidden once the fight ends. The Group Finder button also
                  waits for the end of a fight.
  New in 0.37.1   Sky Raid boss fixed: the Ember Drake sweeps slower (40 instead of 70 pixels a second), so a shot
                  aimed at it lands; before, it moved out of the way while the bolt flew. It has fewer hit points
                  (26 at wave 5, 36 at wave 10). It flashes white when hit, a small burst shows where each bolt
                  struck, and its health bar along the top is wider, with "Ember Drake 18 / 26" on it.
  New in 0.37.0   What to train, built in (Menu > What to train, or /rlite train):
                  - Every class's trainer list for WoW Forever is now inside RouteLite: what to train now, in the
                    next two levels and later, with prices, from level 1. No trainer visit needed any more.
                    Spells for another race or the other side are left out; a talent's next ranks show once
                    you have the talent; a spell that needs a quest or another spell first is listed apart.
                  - Visiting a trainer still records his own prices, which then replace the built-in ones.
                  - New Weapon master section: the weapon skills your class can learn, the price (10 silver,
                    polearms 1 gold at level 20), the master to see and his city. Click one: a waypoint, or
                    the trip there. The weapons you already know are listed under it.
                  - /rlite train weapons prints every weapon skill and every master who teaches it.
                  Data from What's Training? by Sveng (MIT licence, see RouteLite\Data\CREDITS.txt).
  New in 0.36.0   Farm and gold window (Menu > Farm and gold, or /rlite farm):
                  - Start, Pause and New. While it runs it counts mobs you killed, items looted, coin looted
                    and quest gold, then the total and the gold per hour, and XP per hour with the time to level.
                  - Items are valued at their Auctionator price (the current Auctionator or the old Classic one),
                    or at the vendor price when Auctionator has none. Grey items always use the vendor price.
                    The button at the bottom switches to vendor prices only.
                  - The 8 items worth the most, marked AH or V for where their price came from.
                  - Instances entered this hour (5 per hour) and today (30 per day), and when a slot frees.
                  - /rlite farm start | pause | new | prices ah | prices vendor | report
                  Ideas from KiwiFarm (GPLv3); the code is RouteLite's own.
  New in 0.35.0   Dungeon quests, more to know at a glance (Dungeons window):
                  - each quest says "shareable" or "not shareable" (nothing for the newest Forever quests, whose data
                    does not say yet); hover a quest for a tooltip: sharing, lead-in quests, items, the next quest.
                  - lead-in quests: under a dungeon quest, the optional quest that sends you to it and where its giver
                    stands (click: go there).
                  - items: "bring: Candle of Beckoning" for an item you need that is not an objective, "you are given:
                    Glowing Shard" for the item a quest hands you.
                  - chains: "step 2 of 6" on a quest hidden behind a chain; click any quest of a chain for its steps,
                    "This quest is step 6 of 6", "You just need 1 of these: ...", and the next quest after it.
                  - list: a green check before a dungeon whose quests are all done; buttons "Hide outlevelled" and
                    "Hide finished" (kept per character, also /rlite dungeons hide outlevelled | hide finished);
                    repeatable quests are folded at the end of a dungeon (click to show).
                  - inside a dungeon, the tracker's dungeon mode now also lists the dungeon's quests you have NOT picked
                    up yet (click: go to the giver), "ask to share" on the shareable ones, and how many wait for a
                    chain or a level.
  New in 0.34.1   Quest data updated to QuestieDB 1.1.12 (Forever): 5 new quests ("You're Hired!", "Special
                  Deliveries", "Field of Honor: Week 5"), 47 new NPCs, 6 new objects, 2 new items. Objective spots
                  added for "Helping Hands", "From Seed to Sprout", "In Memoriam", "Abominable Magics" and others;
                  quest chains fixed (The Vile Reef, The Hunt Begins, Cenarion Aid, The Platinum Discs for both sides);
                  The Battle of / for Alterac updated; Craftsman's Writ levels updated; 375 NPCs with new positions
                  (Lost Horse among them); quest XP for 5 more quests.
  New in 0.34.0   RouteLite has its own quest data and no longer needs QuestieDB. Everything RouteLite used from
                  QuestieDB 1.1.11 was decoded into RouteLite\Data: 6,106 quests, 9,186 NPCs (quest givers, quest
                  mobs and every service NPC), 1,257 objects, 3,995 items (quest items and what vendors sell), quest
                  XP, zones and dungeons, and the Horde / Alliance corrections (a quest given by another NPC for one
                  side). Mob positions keep up to 30 points per zone. About 3 MB on disk, about 22 MB in memory.
                  At login the chat says "Quest data ready (built in, no other addon needed)."
  New in 0.33.0   Alliance or Horde: RouteLite reads your side and works for it. The zone list offers your side's
                  zones (Alliance: Elwynn, Dun Morogh, Teldrassil, Westfall, Loch Modan, Darkshore, Redridge, Duskwood,
                  Wetlands, plus the contested ones) and never the other side's (an Alliance character no longer sees
                  the Barrens or Silverpine; you can still type /rlite zone barrens). Dungeons: the Alliance ones were
                  added (Hall of Thanes, The Deadmines, The Stockade, Excavation Site, Gnomeregan) and a dungeon under
                  the other side's capital is not offered (Ragefire, Ruins of Lordaeron for the Alliance). Trips use
                  your side's transport: tram and Menethil / Auberdine / Rut'theran / Theramore boats for the Alliance,
                  zeppelins for the Horde. Quests whose givers are all friendly to the other side only are left out.
                  Alliance inns for the Hearthstone, Alliance teleports in the mage tips.
                  Alliance and Blue skins: brighter crest blue on the buttons. The Zones window's bottom text now fits
                  (two lines), and the Dungeons, Places and Train windows got shorter bottom lines too.
  New in 0.32.0   Resize: every RouteLite window has a small grip in its bottom-right corner. Drag it right to make the
                  window bigger, left to make it smaller (60% to 160%); double-click it for the normal size. The guide's
                  grip sizes the whole block (guide, quest window, quests here) so they stay lined up. Text and buttons
                  grow with the window, so nothing gets cut. Kept per character. Also /rlite size N (the block),
                  /rlite size calc N (one window: calc, places, zones, dungeons, train, menu, skyraid), /rlite size reset.
  New in 0.31.3   The calculator is laid out like a desktop one: the sum on the top line (you can still type there,
                  ( ) and ^ included), its result in large figures under it as you go, a memory row (MC MR M+ M- MS,
                  an "M" shows what is stored), and a 4 x 6 keypad: % CE C Del / 1/x x2 sqrt divide / 7 8 9 times /
                  4 5 6 - / 1 2 3 + / +/- 0 . =. % turns the number you are typing into a percentage; 1/x, x2, sqrt and
                  +/- act on the line's value. The History button shows the last three sums.
  New in 0.31.2   Past level 12 the "Start routes" section leaves the Menu (the rest moves up, the Menu gets shorter).
                  /rlite route still lists and switches routes.
  New in 0.31.1   Alliance skin: the buttons are now the game's own buttons (same shape, shine and gold text as the red
                  ones), recoloured blue. Only the real buttons change: the rows of the lists, the tracker lines and the
                  small x are left alone, so there is no more blue everywhere. The other skins tint the buttons the same
                  way (Minimal grey, Undead purple, Moonwood green, Magma orange). Horde / Gold keeps the red buttons.
  New in 0.31.0   Sky Raid, a small game to pass the time while you craft (Menu > "Sky Raid (mini-game)", or /rlite game).
                  Up to 10 waves of winged creatures (whelps, harpies, bats, cave spiders) that sweep side to side and
                  step down; three shelters wear away under fire; a boss, the Ember Drake, at waves 5 and 10.
                  Mouse only, and only on the game window: move to steer, click or hold to fire. The mouse leaves the
                  window and the game pauses by itself, so your crafting clicks are never caught.
                  Roguelite: after each wave pick 1 boon out of 3 (green common, blue rare, purple epic): Swift Shot,
                  Rapid Fire, Mending, Frost Bolts, Piercing, Ember Ward, Twin Shot, Chain Spark. Reroll them for 10
                  shards, or skip for a heart. A run ends when your hearts run out or wave 10 falls; its shards stay.
                  Camp upgrades, bought once with shards: start with 4 hearts (30), 1 free reroll per run (40), rare
                  boons more often (60), start with Twin Shot (120). Best score, best wave and shards are per character.
                  /rlite game new starts a run, /rlite game reset clears the camp.
  New in 0.30.0   Skins. Menu > "Skin: ..." opens a short list beside the Menu: Auto (your side), Gold (Horde),
                  Alliance, Blue, and four new colour skins: Minimal (grey), Undead (green with purple buttons),
                  Moonwood (silver-blue with green buttons) and Magma (orange). A click recolours every RouteLite window at
                  once and is kept per character. /rlite theme NAME still works (/rlite theme alone lists them).
                  Colours only, no image: the "material" skins (parchment, wood) and the Normal / Compact density are
                  for later.
  New in 0.29.0   Layout. The guide puts the step you are on in a "Now" frame: a light gold box, the step in a larger font,
                  "Step 3 of 12" and a thin gold route bar that fills as you go (during a trip: "Travelling" and how many
                  steps are left). The NPC, "Still to do" and the class tip sit under it in the normal font.
                  The flights box is now a single line ("Learn flights: open a flight master", Show me, x); its tooltip
                  has the full explanation.
                  The Tracker tab is split in three titled sections, each with its number of quests and the XP they are
                  worth: On your route (the quests the best route around here goes through; all the quests of the zone
                  when it has no stop), Other zones (grouped by zone), Not on your route (grey quests, and quests of
                  this zone the route leaves out). Click a section title or a zone to fold it.
                  Quests here lists the quests under their giver: the giver once, in green, with their number of quests
                  and their XP; a click on the giver puts the waypoint on them. The All view is unchanged.
                  Tabs mode (off by default): Menu > "Layout: column / tabs" or /rlite tabs [on|off]. The guide, the
                  Tracker and Quests here share one shorter window, with Guide, Tracker (n) and Here (n) tabs under the
                  title. A trip opens the Tracker tab on its Route; the x of the Tracker or of Quests here goes back to
                  the Guide tab. Back to column, everything is as you left it.
  New in 0.28.2   The Menu only offers your side's start routes (and /rlite route only lists them).
                  The arrow is RouteLite's own (Media\Arrow.tga): a gold arrow drawn at 128 x 128 and shown at 40 px, so it
                  stays sharp. The minimap's arrow is still there: /rlite arrow texture Interface\Minimap\MinimapArrow.
                  /rlite arrow size N (16-128) sets the size, /rlite arrow texture reset comes back to RouteLite's own.
  New in 0.28.1   The quest tracker is only as tall as its lines: small with an empty log, it grows as quests come in, up to
                  the size it always had, then scrolls. When it scrolls, a thin gold bar on its right edge shows where you
                  are, and the bottom line says so ("Scroll for more: 1-14 of 20").
  New in 0.28.0   Tracker sorted by progress: in each zone, the quests that just moved on (3/10 -> 4/10) come first, the
                  latest on top and lit for a moment; then the quests ready to turn in; then the rest in quest log order.
                  A quest you just finished stays on top for 5 seconds, then joins the ready ones. Nothing moves while the
                  mouse is over the window. Menu > "Sort: recent progress / quest log" switches it (per character).
                  Arrow: the gold arrow of the minimap, drawn at 76 px because its file has a wide transparent margin. The
                  old arrow comes back if the client lacks it. /rlite arrow size N (16-128) sets the size by hand.
                  Quests here: the Within - 12 + control left the window (Here and All took its place). It stays at 12,
                  /rlite avail range N still changes it.
                  The game's colours: XP purple, rested bonus blue (now shown next to your level), quest givers green,
                  quest levels in the game's own grey-to-red colours.
  New in 0.27.0   Calculator: Menu > Calculator (or /rlite calc) opens a small calculator window, and /rlite calc 12*(3+4)
                  answers in chat. Only numbers, the decimal point, spaces, ( ) and + - * / % ^ are accepted; the text is
                  read by RouteLite's own little parser and never run as code. Division by zero and mistakes are told
                  plainly. Like every RouteLite window it opens left of the guide, moves, remembers its place and has its x.
                  Back to life: as a ghost the arrow leads to your corpse. Menu > "When dead" (or /rlite arrow healer |
                  corpse) makes it lead to the closest spirit healer of the map instead. Places lists spirit healers too.
                  Flight timers: RouteLite times each flight you take and keeps the time per flight. The arrow then counts
                  the flight down ("1:05 left"), a flight not timed yet shows its running time, and the travel planner
                  uses the real time (shown in the step, "Fly from ... (1:40)"). /rlite flights forget clears the times too.
                  Log clean-up: the Route tab of the quest window ends with "Not on your route": the quests of your log that
                  the route here does not use and that are grey or in a zone you are neither in nor heading to. Click one
                  to abandon it; a window asks first (Abandon / Keep).
                  Richer route steps (for route writers): a step can be only for some races or classes, optional (the
                  next step's quest moves the guide past it; the camping steps are optional now), or stay on screen as
                  "Still to do" until a later step is passed. See "Who a step is for" in Core.lua.
  New in 0.26.0   Trips live in the quest window: pick a zone, a trainer or a place in another zone and the quest window
                  opens on its Route tab with the travel steps, what waits for you there and a "Cancel this trip" line.
                  The guide keeps one line ("Trip to Durotar: see the Route tab"). The trip ends as soon as you stand in
                  the zone, also inside a cave, a building or a town of it that has a map of its own, and it is checked
                  every 3 seconds from login and at every change of area.
                  The direction arrow has its own x: it turns the arrow off, Menu > Direction arrow brings it back.
                  The folded guide keeps its Spells, Zones, Dungeons and Places buttons; only < and > go away.
                  The quest window has three tabs: Tracker (every quest of your log), Zone (only the quests of the zone
                  you stand in) and Route. A line too long for the window goes on to the next line instead of being cut.
  Guide window    your current step, with the class spell reminders and a Spells button.
                  From your first levels on it offers the best zones for your level as three buttons.
                  (it opens your trainer addon, for example What's Training? (Forever) - optional)
  Zones button    pick the zone you want to quest in (and dungeons): you get the travel steps (run, zeppelin,
                  boat) and a map waypoint, and the zone quest tracker starts when you arrive.
                  Each zone shows how many quests you can really do there (right level, not too hard), the XP
                  they give (it shrinks as you level up during the zone) and how much of a level that is,
                  for example "16q  +28.9k XP  +38%". Zones where most quests are already grey for you are
                  not recommended. Everything follows your level and updates when you level up.
  What to train   the Spells button (and Menu > What to train, /rlite train) lists the spells and ranks your class
                  trainer has for you: train now (with the total price and whether you can afford it), the next two
                  levels, later levels, and weapon skills apart. RouteLite records the list the first time you open
                  your class trainer's window (every spell, its level, its price): nothing is hard-coded, so it always
                  matches Forever. The guide window and a chat line at each level-up tell you what is new.
                  Until you have visited a trainer, a Mage gets the verified list from the Warcraft Wiki and the other
                  classes a reminder. /rlite train go | where | scan | forget | addon (opens What's Training? and similar).
  Trainers        in the What to train window, "Trainers near you" lists the class trainers of your class and side,
                  closest first (walking time on this map, travel steps to another zone), with their zone and
                  coordinates. Click one: a waypoint, or the travel steps ending with a waypoint on the trainer. The
                  spells list also shows the nearest trainer. /rlite train go routes to the nearest one, /rlite train
                  where lists the closest in chat. Trainers of another race's starting zone are left out.
  Places          the Places button (Menu > Places of interest, /rlite poi) lists the NPCs you need besides quests, closest
                  first, with the way there: innkeepers, flight masters, repair vendors, bankers, auctioneers, stable
                  masters, battlemasters, weapon masters, profession trainers, and the vendors by what they SELL: ammo
                  (arrows, bullets), class reagents, trade supplies, camping supplies (Simple Wood, Flint and Tinder, Star
                  Wood), recipes, food and drink, poisons, general goods, or any vendor. Click a place: a waypoint, or the
                  travel steps ending with a waypoint on the NPC. Type a name in the box to search every NPC of the
                  database. /rlite poi go ammo | reagent | inn | flight | repair | trade | bank | ah ... routes to the closest.
                  What a vendor sells comes from QuestieDB's vendor lists; NPCs without a known position are not listed.
  Your waypoint   a waypoint set from RouteLite (a place, a trainer, a chain step, a line of the tracker or of the quest
                  list) or put on the map by you (Ctrl-click) takes over the arrow even when the route is on: the arrow
                  points at it and shows its name. It ends when you arrive ("Arrived: ...", the arrow goes back to the
                  route), when you click Skip, or when you leave the zone. A trip between zones keeps priority. The route
                  itself is not changed.
  Share a pin     the Share button on the arrow (it appears when you have a map pin) or /rlite share sends your pin to your
                  party chat as a clickable map-pin link: whoever clicks it gets the pin on their map, with or without
                  RouteLite (with it, their arrow points at it too). Raid and instance groups use their own channel;
                  alone, the link goes into your chat box so you can pick guild, a whisper... /rlite share guild | say |
                  yell | raid | instance forces a channel. Shift-click a place or a trainer in the lists to share THAT spot
                  without setting the pin on your own map.
  Window style    every window has a dark warm background and a thin gold line with clipped corners, like the action bar
                  slots, drawn with plain colored squares (no game art). /rlite theme blue brings back the first look, a
                  plain blue line; /rlite theme gold returns to the gold one. The choice is remembered.
  Flights         travel routes now use flight paths and your Hearthstone, not only running, zeppelins and boats. The game
                  shows an addon which flight paths you can take only when a flight master's map is open, so RouteLite
                  records the places you can fly to each time you open one (and the way back): nothing is guessed, and the
                  more flight masters you open, the more flights your routes know. The first leg of a trip by air sends
                  your waypoint to the closest flight master. The Hearthstone counts when it is in your bags, bound
                  somewhere useful and off cooldown (or with under 2 minutes left), and only from where you stand.
                  /rlite flights shows what is known (/rlite flights forget starts again); /rlite hearth shows the stone
                  (/rlite hearth set binds it to the map you stand on if RouteLite does not recognise your inn).
                  While a trip is planned and no flight is known yet, a bright orange box with a pulsing "!" appears under
                  the guide text: "Faster routes need your flights", with a Show me button that puts a waypoint and the arrow
                  on the closest flight master. It disappears by itself once you have opened a flight master, and the small x
                  hides it until you log in again (the note then stays in the text).
                  The trip text in the guide window ends with a "Note:" saying what the route could not know: flights
                  are not counted until you open a flight master, only the flights you opened count, and a Hearthstone whose
                  bind place RouteLite does not recognise is not counted. Opening more flight masters updates the route.
  Guide title     past level 12 the start-zone routes no longer apply: the guide window's title says "Level 33 Priest" and
                  the zone you are in instead of a route name and step count, and the Menu's start routes are greyed out.
                  The Menu opens right of the quest tracker when it is on screen, so it never covers it.
  Fixed in 0.18.2 The folded guide was saved under the same name as the quest window's folded zones, which made the
                  quest window throw an error (Tracker.lua:123). It now has its own name, an affected save is repaired
                  at login with the setting kept, and the quest window no longer trusts that value blindly.
  Alliance routes Dun Morogh (Dwarf, Gnome), Teldrassil (Night Elf) and Elwynn Forest (Human), each written
                  from a real scout of its zone on Forever: every quest and NPC named in them was checked against
                  that data. The race decides which one starts, with no setting to touch. A race not covered yet is
                  told so plainly rather than given a made-up route.
  Alliance        A Dwarf or a Gnome now starts on the Dun Morogh route, written from a real scout of the zone,
                  with no setting to touch. Other Alliance races say so plainly instead of being given a made-up
                  route. The windows keep their gold borders on both sides; on an Alliance character the buttons are
                  redrawn blue, since tinting the game's own red button art does not take on every client.
  Scouting        /rlite scout writes what it finds into your saved variables so a route can be written from it:
                  every quest of the zone you stand in for your race and class, with the giver and coordinates, the
                  level, who takes it back, the prerequisite and what follows in the chain. "scout here" adds the
                  useful NPCs around you, "scout zones" the zone list and your flight map, "scout clear" forgets it.
                  Log out or /reload, then the file is WTF/Account/<ACCOUNT>/SavedVariables/RouteLite.lua.
  Your side's look One addon, the right look per character, chosen from the side you play with no setting to
                  touch: Horde keeps the warm gold windows and the game's red buttons, Alliance gets blue windows
                  and blue buttons. /rlite theme gold | alliance | blue picks one by hand, auto hands it back to
                  your side. Alliance leveling routes are not written yet; everything else already follows your side.
  Your own route  Click any quest in the Tracker tab and the arrow goes to it, even a quest of another zone: the
                  arrow then names the quest and the zone it is in, and the map pin leads you there. Your pick comes
                  before the guide's route and survives crossing other zones. Arriving, Skip, or clicking something
                  else hands the arrow back to the guide.
  Nothing cut off A heading or a message with no figures beside it now takes the whole row, in every list. The
                  direction arrow wraps a long travel step over two lines and grows to fit. The quest list's buttons
                  and tabs were widened for their labels. A width check runs over every window in the test suite.
  Fixed in 0.20.1 Clicking a quest now moves the arrow onto it even while the guide has a trip planned: your own
                  click comes first, and the arrow names the quest you clicked. The guide takes the arrow back when
                  you arrive, press Skip, or leave the zone.
  The Menu        Sorted into groups: Open a window, Show or hide, How it guides you, Start routes, Other. A button
                  that opens a window closes the Menu and never closes a window that is already up; a setting keeps the
                  Menu open and its label shows the state (Direction arrow: on). Labels are capped to the button width.
  Reads as state  The quest list's buttons say what the list is doing now, not what to do: Area: close by / whole zone,
                  Soon: hidden / shown. Their tooltips say that clicking switches to the other one.
  Plain words     The quest list is now called "Quests you can get here - <place>", or "All quests in this zone" on its
                  other tab. Its buttons say Here / Everything, Close by / Whole zone, Soon: yes / no,
                  and the tooltips explain each one without jargon. The window is only as tall as the list needs.
  The block       Three windows make one column, all 348 wide so their edges line up: the guide on top, the quest
                  window under it, the zone quest list under that. They stack like this from the first launch, they
                  move together, and the column closes up when one of them is hidden or the guide is folded.
                  The game's own objective tracker is hidden by default while RouteLite's quest window is open; it
                  comes back the moment you close that window, and /rlite blizz off keeps it for good.
  Left side       Panels, detached windows and the Menu all open to the LEFT of the guide. The game's own objective
                  tracker sits on the right of the screen, where people expect it, so RouteLite keeps that side free.
                  A fresh install puts the guide block far enough from the left edge for the wide panels to fit beside it.
                  Anywhere you drag a window yourself wins over this, right side included.
  Many windows    Every panel (Zones, Dungeons, Places, What to train, the zone quest list, the Menu) is a window of its
                  own: drag it anywhere, keep several open at once showing different things, and each one remembers where
                  you put it. Opening one no longer closes the others. A panel can also open a window for one subject:
                  shift-click a dungeon, or use its New window button, and that dungeon's quests get their own window, so
                  two dungeons can sit side by side. Detached windows stay live and each closes with its own x.
                  /rlite windows lists what is open, windows close closes the detached ones, windows reset puts every
                  window back in its usual place (use it if one ends up off screen).
  Windows         The guide and the quest window are one block: the quest window is stuck under the guide, dragging either
                  one moves both, and the position is remembered. The chevron at the top left of the guide folds it away,
                  leaving the title and the step you are on; the quest window moves up with it. /rlite fold does the same.
                  Every window an option opens (Zones, Dungeons, Places, What to train, the zone quest list and the Menu)
                  carries its own x, and opens to the RIGHT of the block so it never covers your quests. The Menu always
                  opens from the guide. The guide's x hides all of RouteLite; typing /rlite brings it back.
                  The direction arrow is unchanged: its own small window, placed wherever you like.
  Forever only    QuestieDB's data also holds Season of Discovery's Nightmare Incursions event, which Forever does not have.
                  RouteLite leaves it out everywhere: the Duskwood / Ashenvale / Feralas / Hinterlands Mission quests, the
                  starter and daily quests (55 in all), and their NPCs (Field Captains, Emerald Warden quartermasters, the
                  scout), in the quest lists, zone recommendations, chains, dungeons and places of interest. /rlite sod
                  shows how many quests are left out; /rlite sod show | hide switches it, applied right away.
  Side panels     the zone quest list, the zone picker (Zones), the Dungeons list, What to train and Places open in the same
                  place under the guide window, and the Menu opens right of it. They replace one another: opening one
                  closes the others, so they never overlap. Each is opaque and in front. The quest tracker (your quest
                  log) is separate: a panel covers it while open, and it comes back when the panel closes. Drag the
                  tracker elsewhere if you want to see both.
  Chain tags      next to a quest that belongs to a chain, in the RouteLite tracker, the quest lists, the
                  route steps, the arrow and the dungeon menu: (Chain 3/6) = the 3rd quest of a 6-quest chain.
                  A "+" (Chain 2/3+) means the chain forks after it; a "?" means a quest of the chain is
                  missing from the database. The numbers appear a moment after login, once they are computed.
  Dungeons button the dungeons for your level, read from the game's Looking For Group tool when it exposes them.
                  For each one: the quests that exist for YOUR race and class, how many you can pick up now, and
                  the next level that unlocks more (a reason to come back). Click a dungeon for its quest list.
                  LFG opens the game's Looking For Group window; LFM chat fills your chat box with "LFM <dungeon>".
                  Forever has no automatic dungeon finder, and the game does not let addons list a group for you.
                  By default the window shows the JOURNAL list: the quests you really do for the dungeon. Quests given
                  by NPCs outside (in a city, a camp: Deviate Hides), quests picked up inside the dungeon itself (marked
                  "(in dungeon)": The Glowing Shard, the Crest of Lordaeron) and the end of each chain, with its chain
                  tag (Chain 6/6). A step in the middle of a chain that is only "go and talk to someone" is left out;
                  the chain view of the quest that follows lists it. The button at the top (or /rlite dungeons quests
                  all|journal) switches to ALL RELATED quests: the same plus those steps and a few extras.
                  In that wider list, only quests SPECIFIC to a dungeon are listed: filed under it by the database, given or handed in
                  only inside it, or asking for monsters or items that exist only inside it. Cloth, leather and
                  mining turn-ins, Argent Dawn scourgestones, profession and festival quests are left out.
                  Each dungeon shows YOUR PROGRESS: done/total, like 2/5 done, in green when every quest is done
                  (4/4 done), white while you are partway and grey when nothing is done. Before it: how many quests are
                  in your log, available now, hidden behind a chain, and the next level that unlocks more.
                  Quests hidden behind a chain are listed apart ("Hidden behind a chain"). Click one to see every
                  step in order, who gives it and where, and click a step to get there: a waypoint on this map,
                  or the travel steps when it is in another zone, ending with a waypoint on the quest giver.
                  Dungeon mode (Menu): inside a dungeon the tracker shows only that dungeon's quests.
  Quest window    Now / All tabs, Subzone / Zone, Soon, Radius, quest XP in purple, (chain) marks
  Quest tracker   your level progress, what the zone you stand in is still worth, and your quests grouped by zone (the zone you stand in first, click a zone to fold it), with live
                  objectives, plus the Route tab (a GPS plan: pick up, do, turn in)
  Blizzard tracker  Menu > "Blizzard tracker": Auto-hide hides the game's own quest tracker while the RouteLite
                  tracker is on screen (it comes back when you hide ours). Off by default. /rlite blizz shows
                  which game frames were found.
  Arrow           points to the next stop of the route, or to the closest quest giver
  Difficulty      quests are rated by their REAL level, not the level needed to pick them up. A quest more than 2
                  levels above you is marked "too hard" and is never suggested (arrow, route, zone picker).
                  Change the limit in Menu: up to yellow (+2), orange (+4) or any.
  Menu            routes for Orc, Troll, Tauren, Undead and Skyborne, and every option as a button

SLASH COMMANDS (everything is also available from the Menu button)
  /rlite                         list of commands
  /rlite dungeons [name]         open the dungeon list (or one dungeon); /rlite lfg shows what the LFG tool exposes
  /rlite zone <name>             travel to a zone (for example /rlite zone tanaris); /rlite zone cancel to stop
  /rlite avail where             why a quest is shown or hidden near you
  /rlite icons                   which quest icons were found
  /rlite spots <quest name>      where a quest's objectives and turn-in are
  /rlite check                   checks the names used by your route against the database

IF SOMETHING IS WRONG
  - No window at all: RouteLite must be ticked in the AddOns list, and the game fully restarted.
  - Chat says "Quest data not found": the RouteLite\Data folder is missing; copy the whole RouteLite folder again.
  - A quest is missing from the list: stand next to its NPC and type /rlite avail where.
  - Lua errors: install BugSack, then send the error text to whoever gave you this addon.

CREDITS AND LICENSES
  RouteLite's quest data (RouteLite\Data) was decoded from QuestieDB 1.1.12 (Forever), built by the Questie
  team and its many contributors. The Questie team allows copying it under the GPLv3: see
  RouteLite\Data\CREDITS.txt and RouteLite\Data\gpl-3.0.md. The Questie name and logo belong to the Questie team.
  Zone and dungeon levels used by the routes come from the Warcraft Wiki (World of Warcraft: Forever).
  RouteLite is for personal use. If you ever share or publish it, it must be under the GPLv3 too, with those files.

RouteLite is an unofficial fan addon. It only displays information; it never plays the game for you.

Credits for the trainer list: the way the trainer window is read was checked against "What Can I Train" by
HexToolFactory (MIT licence), which also reads the trainer instead of shipping spell data. No code was copied.
