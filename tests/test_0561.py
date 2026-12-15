"""0.56.1: Jacob's BugSack errors. Secret GUIDs read as nil (QuestTips.lua:76, 6,035 hits), a plain-string row tip shows
(Windows.lua:87), a shared step line goes to chat without textures (Invalid escape code), the chat dock is left alone
and the auction filter only sits in the chat code while an Auctions tab exists."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")

print("=== secret values ===")
# a secret is a real string in the game; here one marked string stands for it (reading it would be the error)
run("""SECRET = 'Creature-0-1-2-3-9999-00SECRET'
issecretvalue = function(v) return v == SECRET end
canaccessvalue = function(v) return v ~= SECRET end""")
ok("a secret GUID gives no npc, and no error", lua("(function() local ok, r = pcall(RL.NpcIdFromGUID, SECRET) return ok and r == nil end)()") is True)
ok("   a real creature GUID still gives its npc", lua("RL.NpcIdFromGUID('Creature-0-1-2-3-4776-0000ABCD')") == 4776)
ok("   a player GUID gives none", lua("RL.NpcIdFromGUID('Player-1-0ABC')") is None)
run("""UnitGUID = function() return SECRET end
SEEN = 0; RL.SeasonGiverNpc = function(n) SEEN = SEEN + 1 end""")
for ev in ("PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT"):
    ok("   %s with a secret GUID: no error" % ev, lua("(function() local ok = pcall(FireEvent, '%s') return ok end)()" % ev) is True)
ok("   nameplate added with a secret GUID: no error", lua("(function() return pcall(FireEvent, 'NAME_PLATE_UNIT_ADDED', 'nameplate1') end)()") is True)
ok("   the secret GUID was never read", lua("SEEN") == 0)
ok("   the shared check gives nil for a secret, the value otherwise", lua("RL.HelperReadable(SECRET) == nil and RL.HelperReadable(5) == 5") is True)
run("issecretvalue = function() error('boom') end")
ok("   a check that itself errs reads as unknown", lua("RL.HelperReadable('x')") is None)
run("issecretvalue = nil; canaccessvalue = nil; UnitGUID = function() return nil end")

print("=== row tips ===")
run("""TIPS = {}
function GameTooltip:SetText(t) TIPS[#TIPS + 1] = t end
function GameTooltip:AddLine(t) TIPS[#TIPS + 1] = t end""")
run("TIPS = {}; RL.ShowRowTip(UIParent, '37% per kill. About 13 of them here. Click: arrow there.')")
ok("a plain-string tip shows as one text", lua("TIPS[1]") == "37% per kill. About 13 of them here. Click: arrow there." and lua("#TIPS") == 1)
run("TIPS = {}; RL.ShowRowTip(UIParent, { 'Title', 'Body' })")
ok("   a { title, body } tip shows both", lua("TIPS[1] == 'Title' and TIPS[2] == 'Body'") is True)

print("=== a step line shared to chat ===")
line = "1. |TInterface\\\\Icons\\\\INV_Misc_Bag_08:13:13|t Collect: Tear of Mennar Ley of the"
ok("textures, colours and links are taken out of the label",
   lua("RL.ChatSafeText('%s')" % line) == "1. Collect: Tear of Mennar Ley of the", lua("RL.ChatSafeText('%s')" % line))
ok("   a coloured link keeps its words", lua("RL.ChatSafeText('Go to |cffffd100|Hquest:1|h[Kobolds]|h|r now')") == "Go to [Kobolds] now")
ok("   an atlas goes", lua("RL.ChatSafeText('|A:Waypoint-MapPin-ChatIcon:13:13:0:0|a Pin')") == "Pin")
ok("   nothing left gives nil", lua("RL.ChatSafeText('|T x:1|t')") is None)
run("""SENT = nil; SendChatMessage = function(m, c) SENT = m end
C_Map.HasUserWaypoint = function() return true end
C_Map.GetUserWaypoint = function() return { uiMapID = 1447, position = { x = 0.3915, y = 0.7735 } } end
C_Map.GetUserWaypointHyperlink = function() return '|cffffff00|Hworldmap:1447:3915:7735|h[Map Pin Location]|h|r' end
RL.ArrowManual = function() return { map = 1447, x = 39.15, y = 77.35, l1 = '%s' } end
RL.SharePin('say')""" % line)
ok("/rlite share say: plain label, then the game's own pin link",
   lua("SENT") == "1. Collect: Tear of Mennar Ley of the: |cffffff00|Hworldmap:1447:3915:7735|h[Map Pin Location]|h|r", lua("SENT"))

print("=== chat tabs ===")
run("""WIN = {}
for i = 1, 10 do WIN[i] = { name = i == 1 and 'General' or (i == 2 and 'Combat Log' or ''), shown = i <= 2, docked = i <= 2 }
  _G['ChatFrame' .. i] = _G['ChatFrame' .. i] or CreateFrame('Frame', 'ChatFrame' .. i) end
GetChatWindowInfo = function(i) local w = WIN[i]; return w.name, 14, 1, 1, 1, 1, w.shown, false, w.docked end
FCF_OpenNewWindow = function(name) for i = 3, 10 do if WIN[i].name == '' then WIN[i] = { name = name, shown = true, docked = true }; return _G['ChatFrame' .. i] end end end
FCF_Close = function(f) for i = 3, 10 do if _G['ChatFrame' .. i] == f then WIN[i] = { name = '', shown = false, docked = false } end end end
SELECTED = nil; FCF_SelectDockFrame = function(f) SELECTED = f end
FILTERS = {}
ChatFrame_AddMessageEventFilter = function(e, fn) FILTERS[fn] = true end
ChatFrame_RemoveMessageEventFilter = function(e, fn) FILTERS[fn] = nil end
PRINTED = {}; local p = RL.Print; RL.Print = function(m) PRINTED[#PRINTED + 1] = m end""")
fire("PLAYER_ENTERING_WORLD")
ok("no Auctions tab: the filter is not in the chat code", lua("FILTERS[RL.ChatAuctionFilter] == nil") is True)
run("RL.ChatSetup()")
ok("set up: the filter goes in with the Auctions tab", lua("FILTERS[RL.ChatAuctionFilter] == true") is True)
ok("   the dock is left alone", lua("SELECTED == nil") is True)
ok("   a /reload is suggested", "/reload" in lua("PRINTED[#PRINTED]"))
run("RL.ChatRemove()")
ok("removed: the filter comes out", lua("FILTERS[RL.ChatAuctionFilter] == nil") is True)

import sys
sys.exit(summary())
