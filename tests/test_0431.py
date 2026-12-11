"""0.43.1: the XP bar text is easier to read: outlined letters on a dark strip, above the bar's dividers; it can sit on,
above or below the bar, in three sizes (Settings > XP bar)."""
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""LEVEL = 40; UnitLevel = function() return LEVEL end
UnitXP = function() return 1000 end; UnitXPMax = function() return 4000 end
BAR = CreateFrame('StatusBar', 'MainMenuExpBar'); BAR._w = 1024; BAR._h = 12; BAR:Show(); RL.XPOverlayRefresh(); O = RL.XPOverlay()""")
ok("the text is written", "25%" in clean(lua("O.text._text")), lua("O.text._text"))
ok("   on a frame above the bar's own parts", lua("O.textFrame:GetFrameLevel()") >= lua("O:GetFrameLevel()") + 10)
ok("   with a dark strip behind it", lua("O.textBg:IsShown()") and lua("O.textBg._col[4]") >= 0.6)
ok("   outlined letters, normal size", lua("O.text._fontFlags") in ("OUTLINE", None) and lua("O.text.size") == 12)
ok("on the bar by default", lua("O.text.pos") == "on" and lua("O.text._pt[1]") == "CENTER")
run("RL.XPBarPosCycle()")
ok("next: above the bar", lua("O.text.pos") == "above" and lua("O.text._pt[1]") == "BOTTOM" and lua("O.text._pt[3]") == "TOP")
run("RL.XPBarPosCycle()")
ok("then below", lua("O.text._pt[1]") == "TOP" and lua("O.text._pt[3]") == "BOTTOM")
run("RL.XPBarPosCycle(); RL.XPBarSizeCycle()")
ok("back on the bar; size large", lua("O.text.pos") == "on" and lua("O.text.size") == 14)
run("RL.XPBarSizeCycle()")
ok("   then small", lua("O.text.size") == 10)
run("RL.XPBarSet('text', false)")
ok("no text: no strip", not lua("O.textBg:IsShown()"))
run("RL.XPBarSet('text', true); ST = RL.SettingsOpen('xp bar')")
lab = [clean(l) for l in lua("(function() local t = {} for _, l in ipairs(RouteLiteSettings.lines) do t[#t + 1] = l.label or '' end return t end)()").values()]
ok("Settings > XP bar has Text position and Text size", "   Text position" in lab and "   Text size" in lab, lab)
summary()
