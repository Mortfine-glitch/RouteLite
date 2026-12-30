Gold Farm & Calculator 1.13.1
=============================
RouteLite's "Farm and gold" window and its Calculator, as an addon of their own: same windows, same buttons, same
counting. You do not need RouteLite. Item prices come from Auctionator.

Install
  Close the game. Unzip into Interface\AddOns\ so you get Interface\AddOns\GoldFarmCalc\GoldFarmCalc.toc.
  Auctionator is optional but recommended: with it, the loot you farm is valued at auction prices.

Minimap button
  A gold coin on the edge of the minimap. Click: the menu and settings (on the page you had open).
  Right-click: the farm bar and its window. Shift-click: the calculator.
  Drag it around the minimap; /gfc minimap hides or shows it.

Menu (/gfc menu, Menu under the farm bar, right-click the bar, or click the minimap coin)
  One window with a sidebar:
    Session      the running session in full (kills, quest gold, value by quality, XP...), Start/Pause, New, Report.
    History      for all your characters (or one: the button at the top right):
                   Zones     every zone you farmed, all sessions added up: time, gold per hour, total, best item.
                   Sessions  each session, with + or - against your last one in the same zone.
                   Chart     gold earned minute by minute this session, or gold per hour of your last sessions.
                   Loot      notable loot: blue and better, or worth at least 5g (change it in Settings > Prices).
                 A session goes into the history when you start a new one (if it ran a minute or more).
    Settings     Prices, Look (skins), Bar & minimap (sizes), XP bar, Charts, Mailbox.
    Calculator

Where to farm (Menu > Where to farm, or /gfc where Mageweave Cloth)
  Type part of an item's name: the matching items drop down (names starting with what you typed first), click one.
  Or shift-click an item while the box has the cursor. It knows the items mobs drop in the game's database (about
  1,000: cloth, leather, essences, elemental drops, gems, patterns, recipes, plans...; no random green+ gear), not herbs or ore
  from nodes. The best 40 mobs for the item are listed, one row per zone:
  level, drop chance a kill, spawn points, and about how many an hour with what that is worth (Auctionator, or the
  vendor). The hour counts up to 50 kills, fewer where a mob has few spawns, a third for elites. Sort: per hour,
  drop chance, level, or your zone first. Mobs found only in dungeons are not listed.
  Show spawns: skull pins on the world map and the minimap for the picked mob (click again to take them off).
  Start targeted farm: pins, the farm session running, and the bar shows the item in your bags against
  the goal (Goal - / +, 5 to 200) in place of the time, e.g. 23/40; it turns gold and says so in chat when done.
  Built for Leatrix Maps (the pins sit on the map's own canvas, so its moved, scaled or zoomed map carries them)
  and with a square minimap (Leatrix Plus and others): pins reach its corners. Pins can be turned off in
  Settings > Bar & minimap (also the size of a route spot, 6-20 px). Data: CMaNGOS Classic-DB and QuestieDB, GPLv3 (Data/CREDITS.txt).

Routes (Menu > Routes, or /gfc route): herb, ore and fishing pool loops
  Pick Mining, Herbs, Both or Fishing (pools: schools, Floating Wreckage, Floating Debris, Oil Spill, eel swarms;
  about 9 seconds a catch at each). Every zone with spots you can gather at your skill (read from your skills; set it by
  hand with /gfc route skill mining|herbalism N) is listed with its spot count, how long a lap takes and gold an
  hour at Auctionator prices (vendor without it), best first. Hover a zone: the lap time on foot and at 30%, 40%,
  60% and 100% speed. The speed button (top right) sets yours for the list. A lap is the shortest loop through the
  spots (nearest spot first, then shortened) plus 5 seconds at each node (3.5 more for each further time a vein is mined); gold an hour counts how often a spot
  really has a node up (the game's spawn pools) and all a node gives (stone and gems too).
  Click a zone to see its loop. Start route: the loop is drawn on the world map and the minimap (cut to its edge,
  spots as hollow rings so the game's Find Minerals / Find Herbs dot shows inside when a node is really there;
  round or square), the next spot has a green ring, it moves on when you get there, and the farm bar
  shows Node 7/47 (tick boxes on the Routes page: route on the world map, route on the minimap; the Ores / Herbs
  button picks which ones count). /gfc route skip
  goes to the next one, /gfc route stop ends it. Spots: every herb, ore and pool
  spot players recorded on WoW Forever, with Forever's own zones, and what a node really gives there (from Polestar,
  Data/CREDITS.txt). How often a spot is up comes from server data and is an estimate.

XP bar (Menu > Settings > XP bar, or /gfc xp)
  On the game's own XP bar (never hidden or changed): a green part for the quests ready to turn in, and a line of
  text: level %, XP to go, quests ready, XP per hour of your farm session, time to level (also: kills to level,
  rested XP). Hover the XP bar for more.
  Move the text anywhere: Menu > Settings > XP bar > Move the text (or /gfc xp move), drag it, then Lock
  (/gfc xp lock). Back on the bar: /gfc xp reset. Its background goes from 0 (none) to 100 (solid): the slider, or
  /gfc xp bg 0-100. Text size: the slider or /gfc xp size 8-20.

Farm and gold
  /gfc farm         the farm bar: gold per hour and time, and five small icons: calculator, start/pause,
                    new session, menu, close.
                    Click the bar and the full window drops down under it (click again to fold it up); drag the
                    bar to move both, the grip in the window's corner sizes both. Hover the folded bar for a summary.
  /gfc farm full    the bar with its window open: time, zone, items looted, coin, items worth, total, gold per
                    hour, dungeons this hour (5, with the time until a slot frees) and today (30), your best item,
                    and the Menu button.
  /gfc farm start | pause | new | report
  Loot is counted from the loot window and from the loot chat lines (the same item is never counted twice), coin
  from your money going up while you loot.

Prices (Auctionator)
  Auction house, else vendor (the default): each item is worth Auctionator's price from your last scans; when
  Auctionator has no price for it, or is not installed, what a vendor pays. Grey items always count at the vendor
  price. In the window the best loot shows AH (Auctionator) or V (vendor).
  When Auctionator finishes a scan, the session's loot is valued again with the new prices.
  /gfc farm prices vendor   vendor prices only;   /gfc farm prices ah   back to Auctionator.
  Works with the current Auctionator (Auctionator.API.v1) and with the old Classic Auctionator (Atr_GetAuctionPrice).

Calculator
  /calc (or /gfc calc) opens it: type or click a sum, Enter for the result. Memory keys (MC MR M+ M- MS), %, CE, C,
  Del, 1/x, x squared, square root, +/-, and History for your last three sums.
  /calc 12*(3+4) answers in chat. The text is never run as code: only numbers and + - * / % ^ ( ) are read.

Charts (Auctionator prices)
  Every item Auctionator has priced, with its price day by day: line, range, candles or a table, 3, 7 or 21 days,
  with listed amounts, a 7 day average and a low-high band. The same view in two places, like RouteLite's Market:
  a Gold Farm: Charts tab at the auction house, and a window of its own from the menu (Tools > Price charts),
  /ahc or /gfc charts. Settings > Charts holds the options. A click on an item in your notable loot, or the Chart
  button in Where to farm, opens it on that item. /ahc <name> searches, /ahc refresh reads the prices again,
  /ahc export copies them as text. Was the AH Charts addon: turn that one off, its settings start fresh here.

Mailbox favourites (Menu > Settings > Mailbox, or /gfc mail)
  Open a mailbox: a "Send to" list sits on the right of the mail window. Click a name: the Send Mail tab opens with
  that name in "To:" and the cursor in Subject, so you only have to put the items in and press Send.
    Favourites     the names you starred (bank alt, enchanter, guild bank...), in your order
    My characters  your other characters on this realm and side, in class colour (each one shows up once you have
                   logged in on it with this version)
    Recent         the last 5 people you sent mail to
  Shift-click or right-click a character or a recent name: it becomes a favourite. Right-click a favourite: it comes
  off the list (asks first). + Add stars the name typed in "To:" (or your target). The x hides the list.
  Settings > Mailbox: turn the list or its parts off, move favourites up or down, add or remove them anywhere.
  /gfc mail add Name | remove Name | list | on | off. Kept for the whole account, one list per realm.

Professions (Menu > Professions, or /gfc prof tailoring)
  The cheapest way from your skill to 300, at today's Auctionator prices, for Alchemy, Blacksmithing, Enchanting,
  Engineering, Leatherworking, Tailoring, Cooking and First Aid, from every Forever recipe (AtlasLoot Forever 1.60.1).
  Your professions are the tabs, with your skill; All... shows every profession (one you don't have: from skill 1).
  Your skills are read even under a closed header of the Skills tab, and the skill a profession window shows is
  kept. /gfc prof skills says which ones were found.
    Path       each step: the skill range, what to make, how many (crafts with a skill-up chance counted) and the cost,
               and under it a grey line: what one craft takes and how much of its main reagent you have (41/42).
               A recipe you still have to learn says "learn at a trainer" or "plans" with the vendor and price.
               The list scrolls with the mouse wheel. Your step is lit, done steps are grey. Blue lines say what to train and where (Artisan: the trainer
               near you; Cooking, First Aid and Fishing: the Expert book and the Artisan quest).
               Hover a step: the recipe's colours (orange yellow green grey), its reagents with prices, what the result
               sells back for, and where the recipe comes from.
    Materials  what the path takes for the range you pick (this step, to your next trainer, or to 300), less what
               is in your bags and bank: need, have, how to get it (vendor, auction house, or you mine/smelt/pick/
               skin it) and what it costs (~ a guess when Auctionator has no price). Click a reagent: Where to farm opens on it, and
               "Farm N" starts a targeted farm for what you still need.
    Send to Auctionator   the missing reagents as an Auctionator shopping list "Gold Farm: Tailoring 142" (exact
               names, how many; vendor reagents left out). Search it in Auctionator's Shopping tab. Without
               Auctionator the list goes to chat.
  The skill bar is the road to 300: blue marks are trainers, orange ones plans to buy, gold is you. Hover a mark,
  click it and the path goes there. What you gather yourself counts as free (Options, the gear, turns it off), so
  the path prefers recipes that use it; it is left out of the Auctionator list.
  The panel at the profession window has "To Auctionator": the same list, without opening the menu.
  Pin who you need (1.12.0): click a blue row that names a place (the Expert book of Cooking, First Aid or
  Fishing, an Artisan trainer or quest) or a recipe whose second line says "plans: vendor, zone". The world map opens
  on that zone with a round pin (the book's own icon), the same pin shows on the minimap while you are in that zone
  (on its rim in their direction until you are close), and the row carries a small pin. One NPC at a time, your
  faction's. It comes off when you click the row again, talk to that NPC, learn the rank or recipe, or /gfc pin off.
  /gfc pin opens the map on it. Places are from the classic data: not all checked on Forever yet.
  The path uses the trainer's recipes, patterns a vendor near you always has (marked "pattern") and every recipe you
  know: open your profession window once and the patterns you learned count too. Specialization recipes (Dragonscale,
  Armorsmith, Goblin...) and cooldowns (transmutes, Mooncloth) count only once you know them, or never.
  A recipe gives a point every time while orange, with the chance (grey - skill) / (grey - yellow) while yellow or
  green, never grey. Forever's new recipes only say when they are learned: their colours are estimates ("about" in
  the tooltip) until your profession window shows them, then they are corrected.
  Mining, Herbalism, Skinning: what to gather at each skill and the best place for it (most skill points an hour),
  with the gold an hour. Your step is lit, with another choice under it; click a step to pick it.
    Route      (Mining, Herbalism) starts the loop through that zone's nodes, like Routes: dots on the minimap.
    Farm       (Skinning) the beast's camps on the map and the minimap, and Where to farm for its skin.
    Smelting   (Mining's second view) the cheapest bars for points, as a path.
  A node or a beast turns yellow 25 points above the skill it needs, green 50 above, grey 100 above; orange and
  yellow always give a point. A beast needs its level x 5 (from level 21) or (level - 10) x 10. Rare veins (Silver,
  Gold, Truesilver) count for a small share of a spot they share with common ones.
  Fishing: the zones at your skill, how many fish get away there, what a catch is worth, the fish you catch most, and
  how many catches a point takes; Fishing routes opens the pool loops.
  At the profession window: "Cheapest skill-up" sits beside it, the recipes you know that still give a point, cheapest
  a point first, with the chance. Per point is what one skill point costs you: the materials at their price (the
  ones you gather too, since you could sell them), less what the item sells to a vendor, divided by the chance; a
  green + means the craft pays. Point at a recipe for the sum. Select it picks the recipe in the game's window (craft with the game's own button).
  Options (on the page): that panel, a chat line when a step is done or a trainer is needed, and the step on the farm
  bar in place of the time. /gfc prof bench turns the panel on or off.

Look
  /gfc skin auto | gold | alliance | blue | minimal | undead | moonwood | magma   (auto follows your side)
  Every window has a grip in its bottom-right corner. On the menu, the price charts, the bench panel and the
  mailbox list, dragging it makes the window really bigger: more rows, longer names, a bigger chart (it never goes
  smaller than its normal size). On the farm window and the calculator it makes everything bigger (scale).
  Shift + drag: scale on any window. Double-click the grip: that window back to normal. /gfc size reset, or
  Menu > Bar & minimap > "All windows: normal size": all of them. /gfc size farm|calc|menu 60-160 sets a scale.
  Windows remember where you put them and their size. Escape closes them.

Settings and the running session are saved per character (GoldFarmCalcDB); the history for the whole account
(GoldFarmCalcHistory), the mailbox names for the whole account (GoldFarmCalcMail).
Ideas for the farm counter from KiwiFarm (MiCHaeL, GPLv3), written again in RouteLite: no code of KiwiFarm is used.

What's new
  New in 1.13.1
    Ore per vein corrected. 1.13.0 counted one ore a vein, but that is what one mine gives, and a vein is mined several
    times. A usual vein now counts about 2.5 ore, Rich and Heavy Thorium about 3, Poor Copper 1, with the stone, the gems
    and the extra mining time that go with it. These are averages. The spots are unchanged.
    Herbs count twice as many a node, about 4: Blizzard doubled them on 17 December. Black Lotus stays 1, Demonsage and
    Marefoil about 2. The nine high herbs count their small chance (about 2 %) of a bonus Black Lotus.
    Fishing pools stay at about 4 catches a school and 3 a wreckage. A School of Fish that gave Peacebloom is gone.
    Fixed the error "tried to call the protected function Button:SetPassThroughButtons" on the world map: Gold Farm now
    asks the game to open its map instead of turning it itself. In combat the game does not allow that: open it with M.
  New in 1.13.0
    Routes checked against WoW Forever: the spots were Classic's. They are now the ones players recorded on Forever, so
    moved and missing spots are fixed, and Dun Morogh, Mount Hyjal, Zephras Isle, Riverglades and Shen'dralas have routes.
    Rare veins (Silver, Gold, Truesilver) count for how rarely they really show up. A route you had running is put away
    once: start it again from the Routes page.
  New in 1.11.1
    Bench panel: Per point is what a skill point really costs. Bars you smelt and ore you mine count at their price
    there (before, a copper each, so Bronze recipes showed 0c); the item's vendor price comes off; no more 5 % floor.
    When vendoring the item pays more than the materials, Per point shows it in green with a +. Pointing at a recipe
    shows the sum, (materials - sold to a vendor) / chance; pointing at Chance or Per point says what they mean.
    The path to 300 still counts what you gather as free (Options), so it can pick another recipe: its last line says so.
  New in 1.11.0
    Profession guides, rebuilt (layout A from the mockups): a second line under every step says what one craft
    takes and what you have; recipes to learn say where (trainer, or plans with vendor and price); the list scrolls.
    Shopping became Materials: pick the range (this step, to the next trainer, to 300); each material says how to
    get it. What you mine, smelt, pick or skin yourself counts as free (Options). The skill bar shows the trainers
    and plans on the road to 300. "To Auctionator" on the panel next to the profession window.
  New in 1.10.5
    No more game map pin (waypoint): Where to farm, routes and the gathering steps used to set one; the addon's own
    pins and rings show the way. The Set waypoint button is gone.
    Faster: a route is worked out about five times faster (the same loop; the Barrens took most of a second on a
    click). Resizing the menu or the price charts builds the page again only every 20 pixels or row, not on every
    move (each build made frames the game never frees). Routes and spawn pins on the world map and minimap are not
    drawn again while nothing moved. The farm window and bar refresh once a second instead of twice.
  New in 1.10.4
    A click anywhere on a Gold Farm window (its buttons and lists too) brings it in front of the others.
  New in 1.10.3
    Resizing: the window's page follows while you drag its corner (more rows, wider names), not only once you let go.
  New in 1.10.2
    Professions: recipe colours are WoW Forever's own now. Forever moved where about 1,500 recipes turn yellow and
    grey (Bolt of Silk Cloth is grey at 120, not 145), so the path proposed recipes that gave no points. It no longer does.
    Mining, Herbalism and Skinning trainers: Expert asks level 10 and Artisan level 25 (not 20 and 35); Journeyman
    has no level.
  New in 1.10.1
    Bench panel: "Select it" picks the recipe in the profession window again (it did nothing on Forever's window).
    If the window will not pick it, the recipe's name goes in its search box and a chat line says so.
    The panel's last line is no longer under the "Select it" button.
  New in 1.10.0
    Resizable windows: drag the corner of the menu, the price charts, the bench panel or the mailbox list and the
    window grows: more rows, full names, a bigger chart. The farm window and the calculator scale. Shift + drag
    scales any window. Sizes are kept; double-click a corner, /gfc size reset or Menu > Bar & minimap puts them back.
  New in 1.9.1
    Professions: found on the Forever client too (it has no Skills-tab list: they are read from your professions,
    and from the Professions window). /gfc prof skills says where they were read from.
    The menu window is a little taller and wider: the sidebar no longer runs past the bottom, and long lines were
    shortened so they fit.
  New in 1.9.0
    Professions: your professions are found even under a closed header (they showed as "not learned"). Mining,
    Herbalism and Skinning have guides that suggest a route or a beast for your skill; Mining also has Smelting.
    The page is cleaner: flat buttons as wide as their labels, tabs with your skill, a skill bar, nothing cut off.
    Minimap coin: click opens the menu and settings, right-click the farm, Shift-click the calculator.
  New in 1.8.0
    Profession guides: Menu > Professions (/gfc prof). The cheapest path to 300 at today's prices, a shopping list
    you can send to Auctionator, the cheapest skill-up beside your profession window, and where to fish at your skill.
  New in 1.7.1
    Mailbox: + Add now takes a name with a space in it (it said "Type a name" instead). The empty list's hint and
    the + Add tooltip no longer run off the panel or the screen.
  New in 1.7.0
    Mailbox favourites: a "Send to" list beside the mail window with your favourite names, your other characters
    and the last people you mailed. One click fills in "To:". Settings > Mailbox, /gfc mail.
  New in 1.6.0
    AH Charts is now part of the addon: price charts of everything Auctionator priced, in an auction house tab and
    in a window from the menu (Tools > Price charts, /ahc). Settings > Charts holds the chart options. Click an item
    in your notable loot, or the Chart button in Where to farm, to see its price over the last days.
  New in 1.5.3
    The route stays on the minimap again: early in loading the game could not say the realm yet, so your own character
    could be taken for another one and its route put away. One spot that cannot be drawn no longer takes the whole
    route off the minimap.
  New in 1.5.2
    Routes and spawn pins no longer get stuck on the map and minimap: the game's map pin a route or Where to farm sets
    is taken off when the route stops or the pins are cleared (a pin you set yourself stays), and when the game hides
    your position (combat, instances) the minimap drawing comes off instead of freezing in place.
  New in 1.5.1
    Each character keeps its own route, Where to farm pins, running session and skill settings, even when the game
    hands it another character's saved settings; switching back brings yours back. The History shows the character
    you are on by default (the button at the top goes through your other characters, then all of them).
    New session also takes the route and the Where to farm spawn pins off.
  New in 1.5.0
    Fishing routes: a Fishing tab on the Routes page with every pool spot (schools, Floating Wreckage, Floating Debris,
    Oil Spill, eel swarms), each pool's catches and what they give, and the time spent fishing it.
    Routes count all a node gives: Dense Stone and gems with the ore, trunks from wreckage. Ores and herbs the game had
    not loaded yet now take Auctionator's price at once (they could count as nothing before).
    Routes: pick which ores or herbs you want (say only Mithril and Truesilver). Zones, loops and gold an hour then
    count only those: a spot that is only sometimes Mithril counts for that share.
    Spawn pins and routes now show on the world map: they were drawn under the map's own tiles (and Leatrix Maps'
    revealed areas). Show on map previews a route before you start it. /gfc where debug and /gfc route debug.
  New in 1.4.0
    Routes: herb and ore loops for every zone, ranked by gold an hour at your skill, with lap times on foot and at
    30, 40, 60 and 100% speed. Start one and the loop is drawn on the world map and the minimap, a waypoint points
    at the next spot and the bar counts them.
  New in 1.3.0
    Where to farm finds far more: the items mobs drop in the game's database (about 1,000 instead of 474; random
    green and better gear is left out, it is pure luck), so essences, elemental drops, gems, ores and herbs that mobs drop, patterns, recipes and plans now show up. Typing drops down a list of
    the matching items to pick from, so "cloth" shows Linen, Wool, Silk, Mageweave, Runecloth and the rest.
  New in 1.2.0
    Where to farm (Menu > Where to farm, or /gfc where <item>): type an item and get every mob that drops it, one row
    per zone, with level, drop chance, spawn points and about how many an hour with their Auctionator value. Show
    spawns puts skull pins on the world map and the minimap (built to stay lined up with Leatrix Maps and square minimaps). Set
    waypoint marks the nearest spawn. Start targeted farm also starts the session and shows your goal on the bar
    (23/40), turning gold when you reach it.
  New in 1.1.1
    Icon buttons inside the farm bar: calculator, start/pause, new session, menu, close.
  New in 1.1.0
    A trimmed drop-down under the bar; the Menu window with History (zones, sessions, chart, notable loot) and
    Settings; XP text on the game's XP bar, movable, with a 0-100 background.
