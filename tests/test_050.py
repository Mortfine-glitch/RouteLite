"""0.50: item tooltips say what Forever changed (Forever Gear Database by Rothirr, MIT): "New in Forever", what changed
since Classic Era, and the vendor that sells it. Settings > Helpers > "New and changed items on tooltips"."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""TIP = {}; T = { AddLine = function(self, t) TIP[#TIP+1] = t end, Show = function() end }
function Tip(id) TIP = {}; RL.QuestTipItem(T, id); return table.concat(TIP, '|') end""")
ok("the gear data is loaded", lua("RL.DATA.FGEAR ~= nil and RL.ForeverGear(260210) ~= nil") is True)
ok("a new item says so (A Bigger Shield 260210)", "New in Forever" in lua("Tip(260210)"), lua("Tip(260210)"))
t = lua("Tip(19307)")
ok("a changed item says so in one line, Shift: more (0.53)", t == "Changed in Forever|Shift: more", t)
run("IsShiftKeyDown = function() return true end")
t = lua("Tip(19307)")
ok("   with Shift: what Classic Era had (Alterac Heavy Runecloth Bandage)", "Changed in Forever. Classic Era: Heals 2000 damage over 8 sec." in t, t)
run("IsShiftKeyDown = function() return false end")
t = lua("Tip(13518)")
ok("a vendor item says who sells it", "Sold by Pix Xizzix, Booty Bay: 50 Tarnished Undermine Real" in t, t)
ok("an old item says nothing", lua("Tip(25)") == "")
run("RL.HelperSet('tips', false)")
ok("   it works with the quest lines off", "New in Forever" in lua("Tip(260210)"))
run("RL.HelperSet('gear', false)")
ok("the helper turns it off", lua("Tip(260210)") == "")
ok("the helper is in Settings > Helpers", "New and changed items on tooltips" in lua("(function() local o = {} for _, l in ipairs(RL.SettingsTopicLines('Helpers')) do o[#o+1] = l.label or '' end return table.concat(o, '|') end)()"))
ok("licence and credits are shipped", os.path.isfile(os.path.join(ADDON, "Data", "ForeverGearDB-LICENSE.txt"))
   and "Forever Gear Database by Rothirr" in open(os.path.join(ADDON, "Data", "CREDITS.txt")).read())
ok("files are ASCII", all(ord(c) < 128 for f in ("Data/ForeverGear.lua", "GearInfo.lua") for c in open(os.path.join(ADDON, f)).read()))
import sys
sys.exit(summary())
