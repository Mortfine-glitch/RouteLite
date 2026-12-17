Gold Farm & Calculator 1.0.0
============================
RouteLite's "Farm and gold" window and its Calculator, as an addon of their own: same windows, same buttons, same
counting. You do not need RouteLite. Item prices come from Auctionator.

Install
  Close the game. Unzip into Interface\AddOns\ so you get Interface\AddOns\GoldFarmCalc\GoldFarmCalc.toc.
  Auctionator is optional but recommended: with it, the loot you farm is valued at auction prices.

Minimap button
  A gold coin on the edge of the minimap. Left-click: farm and gold. Right-click: the calculator.
  Drag it around the minimap; /gfc minimap hides or shows it.

Farm and gold
  /gfc farm         the farm bar: gold per hour, gold earned, kills and time, with Start/Pause, New session and x.
                    Click the bar and the full window drops down under it (click again to fold it up); drag the
                    bar to move both, the grip in the window's corner sizes both. Hover the folded bar for a summary.
  /gfc farm full    the bar with its window open: session time, zone, mobs killed, items looted, coin looted, quest gold, item
                    value by quality, total, gold per hour, XP per hour and time to level, instances this hour (5)
                    and today (30), and your best loot.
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

Look
  /gfc skin auto | gold | alliance | blue | minimal | undead | moonwood | magma   (auto follows your side)
  Drag the grip in a window's corner to resize it (double-click: normal size), or /gfc size farm|calc 60-160,
  /gfc size reset. Windows remember where you put them. Escape closes them.

Saved per character in GoldFarmCalcDB.
Ideas for the farm counter from KiwiFarm (MiCHaeL, GPLv3), written again in RouteLite: no code of KiwiFarm is used.
