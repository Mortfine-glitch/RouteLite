-- Gold Farm & Calculator: the chat commands, and what happens at login.
--   /gfc                       the commands
--   /gfc farm                  the farm bar (click it for the full window); /gfc farm full opens the window
--   /gfc farm start|pause|new|report|prices ah|prices vendor
--   /gfc calc [sum]            the calculator, or a sum answered in chat; /calc does the same
--   /gfc skin [auto|gold|alliance|blue|minimal|undead|moonwood|magma]
--   /gfc size [farm|calc] N    a window's size in percent (60-160); /gfc size reset
--   /gfc minimap               hides or shows the gold coin on the minimap
--   /gfc menu                  the menu: session, history (zones, sessions, chart, loot), settings, calculator
--   /gfc xp [move|lock|reset|bg 0-100|size N|on|off]   the XP text on the game's XP bar
--   /gfc where [item]          where to farm an item (menu page); /gfc where clear takes the pins off
--   /gfc route [stop|skip|skill mining|herbalism N]   herb and ore loops (menu page)
--   /gfc mail [add Name|remove Name|list|on|off]       favourite names beside the mailbox
--   /gfc prof [tailoring|fishing|...|bench]           profession guides (menu page); bench: the panel at the profession window
--   /gfc pin [off]             the NPC pinned from the Professions path (book vendor, trainer): map, or off
local _, GF = ...

local function Help()
  local P = GF.Print
  P("Gold Farm & Calculator " .. GF.Version() .. ". " .. (GF.Auctionator() and "Auctionator found: auction prices are on."
    or "Auctionator not found: items are valued at vendor prices."))
  print("  Minimap coin: click menu and settings, right-click farm, Shift-click calculator.   /gfc minimap  hide or show it")
  print("  /gfc farm  the farm bar (click it to drop the window down)   /gfc farm full  bar and window")
  print("  /gfc farm start | pause | new | report | prices ah | prices vendor")
  print("  /gfc calc  the calculator   /calc 12*(3+4)  a sum in chat")
  print("  /gfc menu  history and settings   /gfc xp move | lock | reset | bg 0-100 | on | off")
  print("  /gfc where Mageweave Cloth  where to farm it, with spawn pins   /gfc where clear  pins off   /gfc where debug")
  print("  /gfc route  herb and ore loops   /gfc route stop | skip | skill mining|herbalism N")
  print("  /gfc prof [tailoring|mining|skinning...]  profession guides   /gfc prof skills  which ones were found")
  print("  /gfc prof bench  cheapest skill-up at the bench on/off")
  print("  /gfc pin  the NPC pinned from the Professions path, on the map   /gfc pin off  take it off")
  print("  /gfc mail add Name | remove Name | list | on | off  favourites beside the mailbox")
  print("  /gfc skin " .. table.concat(GF.SKINS, "|") .. "   /gfc size farm|calc 60-160 | reset")
end

local function SizeCommand(arg)
  if arg == "reset" then
    GF.SetWindowScale("farm", 1); GF.SetWindowScale("calc", 1); GF.SetWindowScale("menu", 1)
    GF.ResetWindowSizes()
    GF.Print("Every Gold Farm window is back to its normal size.")
    return
  end
  local key, n = arg:match("^(%a+)%s+(%d+)$")
  if key and GF.SetWindowScale(key, tonumber(n) / 100) then
    GF.Print(("Size of %s: %d%%."):format(key, math.floor(GF.WindowScale(key) * 100 + 0.5)))
  else
    GF.Print("Drag the corner of a window to resize it (Shift + drag: bigger text), or: /gfc size farm|calc|menu N (60-160), /gfc size reset.")
  end
end

function GF.Command(msg)
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = msg:match("^(%S+)%s*(.*)$")
  cmd = (cmd or ""):lower()
  if cmd == "farm" or cmd == "gold" then GF.FarmCommand(rest)
  elseif cmd == "calc" or cmd == "calculator" then GF.CalcCommand(rest)
  elseif cmd == "skin" or cmd == "theme" then
    local name = rest:lower()
    if GF.ThemeSet(name) then GF.Print("Skin: " .. name .. ".")
    else GF.Print("/gfc skin " .. table.concat(GF.SKINS, "|")) end
  elseif cmd == "size" then SizeCommand(rest:lower())
  elseif cmd == "minimap" or cmd == "icon" then GF.MinimapToggle()
  elseif cmd == "menu" or cmd == "history" or cmd == "settings" or cmd == "options" then
    GF.MenuToggle(cmd == "history" and "zones" or (cmd == "settings" or cmd == "options") and "prices" or nil)
  elseif cmd == "charts" or cmd == "chart" or cmd == "ahc" then GF.Charts.Command(rest)
  elseif cmd == "xp" then GF.XPCommand(rest)
  elseif cmd == "route" or cmd == "routes" then GF.RouteCommand(rest)
  elseif cmd == "mail" or cmd == "mailbox" then GF.MailCommand(rest)
  elseif cmd == "prof" or cmd == "profs" or cmd == "profession" or cmd == "professions" then GF.ProfCommand(rest)
  elseif cmd == "pin" or cmd == "pins" then GF.NpcPinCommand(rest)
  elseif cmd == "where" or cmd == "find" then
    if rest:lower() == "clear" then GF.WhereClear(); GF.Print("Where to farm: pins off."); return end
    if rest:lower() == "debug" then GF.WhereDebug(); return end
    GF.MenuToggle("where")
    local p = GF.MenuPageFrame("where")
    if p and rest ~= "" then p.edit:SetText(rest); p.Search() end
  else Help() end
end

SLASH_GOLDFARMCALC1 = "/gfc"
SLASH_GOLDFARMCALC2 = "/goldfarm"
SlashCmdList.GOLDFARMCALC = function(msg) GF.Command(msg) end
SLASH_GOLDFARMCALCCALC1 = "/calc"
SLASH_GOLDFARMCALCCALC2 = "/gfcalc"
SlashCmdList.GOLDFARMCALCCALC = function(msg) GF.CalcCommand(msg) end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(self, e, name)
  if e == "ADDON_LOADED" then
    if name == "Auctionator" then GF.AuctionatorHook() end
  elseif e == "PLAYER_LOGIN" then
    GF.DBLoggedIn()
    GF.AuctionatorHook()
    if GF.MinimapSetup then GF.MinimapSetup() end
    if GF.DB().barShown and GF.FarmToggle and not (GF.FarmBar and GF.FarmBar() and GF.FarmBar():IsShown()) then
      GF.FarmToggle()
    end
  end
end)
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
