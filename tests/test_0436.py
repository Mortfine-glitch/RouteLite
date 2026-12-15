"""0.43.6 (+0.43.7 Guild and Party tabs): one click sets up the chat tabs (General, Whispers, Loot, Trade/LFG), a second click changes nothing more,
other tabs are left alone, nothing in combat, a full chat is refused; Remove puts things back. Farm label wording."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""PRINTS = {}; local p = RL.Print; RL.Print = function(s) PRINTS[#PRINTS + 1] = s end
NUM_CHAT_WINDOWS = 10
WIN = {}
for i = 1, 10 do
  local f = CreateFrame('ScrollingMessageFrame', 'ChatFrame' .. i); f.groups = {}; f.chans = {}
  _G['ChatFrame' .. i] = f
  WIN[i] = { name = (i == 1 and 'General') or (i == 2 and 'Combat Log') or '', shown = i <= 2, docked = i <= 2 }
end
-- a tab of the player's own
WIN[3] = { name = 'Guild stuff', shown = true, docked = true }
ChatFrame3.groups.GUILD = true
ChatFrame1.groups.LOOT = true; ChatFrame1.chans.Trade = true; ChatFrame1.chans.MyChannel = true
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
SELECTED = nil; FCF_SelectDockFrame = function(f) SELECTED = f end
InCombatLockdown = function() return false end""")

print("=== 1. SET UP ===")
run("M, K = RL.ChatSetup()")
ok("6 new tabs (0.52.1: Auctions)", lua("M") == 6 and lua("K") == 0, (lua("M"), lua("K")))
ok("   Whispers: whispers only", lua("(function() local f = RL.ChatFindTab('Whispers'); return f and f.groups.WHISPER and not f.groups.SAY and not f.groups.LOOT end)()") is True)
ok("   Loot: loot, money, XP, reputation", lua("(function() local f = RL.ChatFindTab('Loot'); return f and f.groups.LOOT and f.groups.MONEY and f.groups.COMBAT_XP_GAIN and f.groups.COMBAT_FACTION_CHANGE and not f.groups.SAY end)()") is True)
ok("   Trade/LFG: General, Trade, LookingForGroup channels", lua("(function() local f = RL.ChatFindTab('Trade/LFG'); return f and f.chans.General and f.chans.Trade and f.chans.LookingForGroup and next(f.groups) == nil end)()") is True)
ok("main tab: social yes, loot and Trade no", lua("ChatFrame1.groups.SAY and ChatFrame1.groups.GUILD and ChatFrame1.groups.WHISPER and not ChatFrame1.groups.LOOT and not ChatFrame1.chans.Trade") is True)
ok("   your own channel stays in the main tab", lua("ChatFrame1.chans.MyChannel") is True)
ok("your own tab is left alone", lua("WIN[3].name == 'Guild stuff' and ChatFrame3.groups.GUILD and not ChatFrame3.groups.SAY") is True)
ok("Combat Log untouched", lua("WIN[2].name == 'Combat Log' and next(ChatFrame2.groups) == nil") is True)
ok("0.56.1: the dock is left alone (no addon-selected tab)", lua("SELECTED == nil") is True)
ok("a line in chat says what was done", "Chat tabs set up" in clean(lua("PRINTS[#PRINTS - 1]")) and "/reload" in lua("PRINTS[#PRINTS]"), lua("PRINTS[#PRINTS - 1]"))

ok("Guild: guild and officer only", lua("(function() local f = RL.ChatFindTab('Guild'); return f and f.groups.GUILD and f.groups.OFFICER and not f.groups.SAY and not f.groups.PARTY end)()") is True)
ok("Party: party, raid, instance", lua("(function() local f = RL.ChatFindTab('Party'); return f and f.groups.PARTY and f.groups.RAID and f.groups.INSTANCE_CHAT and not f.groups.GUILD end)()") is True)
ok("   guild and party also stay in General", lua("ChatFrame1.groups.GUILD and ChatFrame1.groups.PARTY") is True)

print()
print("=== 2. AGAIN: NOTHING MORE ===")
run("ChatFrame_RemoveMessageGroup(RL.ChatFindTab('Loot'), 'MONEY'); M, K = RL.ChatSetup()")
ok("no new tab, 6 kept", lua("M") == 0 and lua("K") == 6)
ok("   and a messed-up tab is reset", lua("RL.ChatFindTab('Loot').groups.MONEY") is True)
ok("   9 windows used in all (General, Combat Log, yours, 6 RouteLite)", lua("RL.ChatTabsUsed()") == 9, lua("RL.ChatTabsUsed()"))

print()
print("=== 3. REFUSED ===")
run("InCombatLockdown = function() return true end; R, WHY = RL.ChatSetup(); InCombatLockdown = function() return false end")
ok("in combat: nothing done", lua("R") is None and lua("WHY") == "combat")
run("RL.ChatRemove(); for i = 6, 10 do WIN[i] = { name = 'Mine' .. i, shown = true, docked = true } end; R, WHY = RL.ChatSetup()")
ok("chat full: refused with a message", lua("R") is None and lua("WHY") == "full" and "allows 10" in clean(lua("PRINTS[#PRINTS]")))
run("for i = 6, 10 do WIN[i] = { name = '', shown = false, docked = false } end")

print()
print("=== 4. REMOVE ===")
run("RL.ChatSetup(); N = RL.ChatRemove()")
ok("6 tabs closed", lua("N") == 6 and lua("RL.ChatFindTab('Loot')") is None)
ok("   loot and Trade back in the main tab", lua("ChatFrame1.groups.LOOT and ChatFrame1.chans.Trade") is True)
ok("   your own tab still there", lua("WIN[3].name") == "Guild stuff")

print()
print("=== 5. COMMAND, SETTINGS, NEWER CLIENT ===")
run("RL.SlashCommand = RL.SlashCommand; ChatFrame_AddMessageGroup = nil; ChatFrame_RemoveAllMessageGroups = nil; "
    "for i = 1, 10 do local f = _G['ChatFrame' .. i]; f.AddMessageGroup = function(self, g) self.groups[g] = true end; f.RemoveAllMessageGroups = function(self) self.groups = {} end end; "
    "M = RL.ChatCommand('setup')")
ok("/rlite chat setup works, with the frame's own methods on a newer client", lua("M") == 6 and lua("RL.ChatFindTab('Loot').groups.LOOT") is True)
core = open(os.path.join(ADDON, "Core.lua")).read()
ok("Settings > Look has the two buttons", "Set up chat tabs" in core and "Remove RouteLite chat tabs" in core)
ok("/rlite chat is wired", 'cmd == "chat"' in core and "chat [setup|remove]" in core)
ok("Chat.lua is in the .toc", "Chat.lua" in open(os.path.join(ADDON, "RouteLite.toc")).read())

print()
print("=== 6. FARM LABEL ===")
farm = open(os.path.join(ADDON, "Farm.lua")).read()
ok("'Prices: auction house, else vendor'", "Prices: auction house, else vendor" in farm and "Prices: Auctionator, else vendor" not in farm)

summary()
