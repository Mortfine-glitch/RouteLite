"""0.43.7: Guild and Party chat tabs (the full set-up is checked in test_0436)."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
names = [lua("RL.CHAT_TABS[%d].name" % i) for i in range(1, lua("#RL.CHAT_TABS") + 1)]
ok("tabs: Whispers, Guild, Party, Loot, Trade/LFG, Auctions (0.52.1)", names == ["Whispers", "Guild", "Party", "Loot", "Trade/LFG", "Auctions"], names)
ok("Guild keeps guild and officer chat", lua("(function() local s = table.concat(RL.CHAT_TABS[2].groups, ','); return s:find('GUILD') and s:find('OFFICER') end)()") is not None)
ok("Party keeps party, raid and raid warnings", lua("(function() local s = ',' .. table.concat(RL.CHAT_TABS[3].groups, ',') .. ','; return s:find(',PARTY,') and s:find(',RAID,') and s:find(',RAID_WARNING,') end)()") is not None)
ok("General still has guild and party", lua("(function() local s = ',' .. table.concat(RL.CHAT_MAIN_GROUPS, ',') .. ','; return s:find(',GUILD,') and s:find(',PARTY,') end)()") is not None)
ok("the settings tip names them", "Whispers, Guild, Party, Loot" in open(os.path.join(ADDON, "Core.lua")).read())
summary()
