"""0.52.1: the Auctions chat tab. Only the auction house lines (sold, expired, outbid, won, cancelled) show there, and
they leave the other tabs while it exists. Without the tab, nothing changes."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""NUM_CHAT_WINDOWS = 10
WIN = {}
for i = 1, 10 do
  local f = CreateFrame('ScrollingMessageFrame', 'ChatFrame' .. i); f.groups = {}; f.chans = {}
  _G['ChatFrame' .. i] = f
  WIN[i] = { name = (i == 1 and 'General') or (i == 2 and 'Combat Log') or '', shown = i <= 2, docked = i <= 2 }
end
GetChatWindowInfo = function(i) local w = WIN[i]; return w.name, 14, 1, 1, 1, 1, w.shown, false, w.docked end
FCF_OpenNewWindow = function(name)
  for i = 3, 10 do if not WIN[i].shown and not WIN[i].docked then WIN[i] = { name = name, shown = true, docked = true }; return _G['ChatFrame' .. i] end end
end
FCF_Close = function(f) for i = 1, 10 do if _G['ChatFrame' .. i] == f then WIN[i] = { name = '', shown = false, docked = false } end end end
ChatFrame_RemoveAllMessageGroups = function(f) f.groups = {} end
ChatFrame_RemoveAllChannels = function(f) f.chans = {} end
ChatFrame_AddMessageGroup = function(f, g) f.groups[g] = true end
ChatFrame_RemoveMessageGroup = function(f, g) f.groups[g] = nil end
ChatFrame_AddChannel = function(f, c) f.chans[c] = true end
ChatFrame_RemoveChannel = function(f, c) f.chans[c] = nil end
InCombatLockdown = function() return false end
ERR_AUCTION_SOLD_S = 'A buyer has been found for your auction of %s.'
SOLD = 'A buyer has been found for your auction of [Linen Cloth].'""")
F = "RL.ChatAuctionFilter"
ok("a sold line is an auction line", lua("RL.ChatIsAuctionLine(SOLD)") is True)
ok("   expired and outbid too (game's English when the client has no string)",
   lua("RL.ChatIsAuctionLine('Your auction of Silk Cloth has expired.') and RL.ChatIsAuctionLine('You have been outbid on Iron Ore.')") is True)
ok("   another system line is not", lua("RL.ChatIsAuctionLine('You are now AFK.')") is False)
ok("   a non-text value is not", lua("RL.ChatIsAuctionLine(nil)") is False)
ok("no Auctions tab: General keeps the sold line", lua(F + "(ChatFrame1, 'CHAT_MSG_SYSTEM', SOLD)") is False)
run("RL.ChatSetup()")
ok("Set up chat tabs adds the Auctions tab with the system lines", lua("(function() local f = RL.ChatFindTab('Auctions'); return f ~= nil and f.groups.SYSTEM == true end)()") is True)
ok("   the sold line shows in Auctions", lua(F + "(RL.ChatFindTab('Auctions'), 'CHAT_MSG_SYSTEM', SOLD)") is False)
ok("   other system lines do not", lua(F + "(RL.ChatFindTab('Auctions'), 'CHAT_MSG_SYSTEM', 'You are now AFK.')") is True)
ok("   the sold line leaves General", lua(F + "(ChatFrame1, 'CHAT_MSG_SYSTEM', SOLD)") is True)
ok("   other system lines stay in General", lua(F + "(ChatFrame1, 'CHAT_MSG_SYSTEM', 'You are now AFK.')") is False)
run("RL.ChatRemove()")
ok("Remove: the tab is gone and the sold line is back in General", lua("RL.ChatFindTab('Auctions')") is None and lua(F + "(ChatFrame1, 'CHAT_MSG_SYSTEM', SOLD)") is False)
import sys
sys.exit(summary())
