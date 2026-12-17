AH Charts 1.0.1 (WoW Forever, Interface 16001)

Price charts of every item Auctionator has priced, in the same window as RouteLite's Market: search, sort (A-Z,
biggest moves, price), categories, prices in gold / silver / copper columns with the week's move, the item's price big,
Low / High / Avg / listed, and a chart in four styles (Line, Range, Candle, Table) over 3, 7 or 21 days.
Works on its own: RouteLite is not needed. Auctionator is: AH Charts only reads the prices Auctionator saves.

New in 1.0.1
  * Fix: macros using /tm (raid markers) and other protected slash commands were blocked ("AddOn 'AHCharts' tried to
    call the protected function"). AH Charts no longer touches the game's slash command list.

Install
  Unzip into World of Warcraft\_classic_\Interface\AddOns\ (you get an AHCharts folder). Keep Auctionator installed.

Use
  * At the auction house: the "Charts" tab at the bottom (next to Auctionator's tabs).
  * Anywhere: /ahc opens or closes the window. /ahc <item name> opens it on a search.
  * Click an item for its chart. Hover a day for its numbers. Hover an item for its tooltip; Shift-click links it in chat.
  * New prices: scan with Auctionator (its Full Scan, or any search). AH Charts reads them again when Auctionator says it
    saved new prices, when the auction house opens or closes, and when you click Refresh.
  * /ahc spark | listed | avg | band: chart extras (the window also has buttons for listed / avg / band).
  * /ahc export: the prices as text; paste them into RouteLite-Market.html (in this folder) for a chart in your browser.
  * /ahc status: where the prices come from (helps when something looks wrong).

What the numbers mean (Auctionator keeps less than RouteLite's own scans)
  * Price of a day: the highest "cheapest buyout for one" Auctionator saw that day; today's ends on the newest scan.
  * Lowest: the lowest cheapest buyout that day (the same as the price when Auctionator saw only one).
  * Listed: how many were up for sale at the biggest scan of the day.
  * Candles open on the day before's price (Auctionator keeps no first price of a day).
  * About 21 days are kept by Auctionator, so 21d shows everything there is.
  * Item names come from the game (Auctionator saves none); new names load in the background ("names N to load").
  * Gear by item level and battle pets are not shown (Auctionator keeps gear under its plain item ID too).

Without Auctionator
  The window still opens and says what is missing: "not installed" or "turned off" (AddOns list, then /reload).

Nothing is copied from Auctionator: AH Charts only reads its saved prices (AUCTIONATOR_PRICE_DATABASE).
