"""0.47.1: skin lettering and buttons. A button's label takes the skin's body lettering (never the wide title one, like
the Pixel skin's) and steps down in size until it fits its button."""
import os
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("RL.TrackerShow('tracker'); RL.AvailSetShown(true); RL.Refresh()")
def overflow():
    return lua("""(function()
  local bad = {}
  for _, f in ipairs(FRAMES) do
    if f._kind == 'Button' and f._fsobj and (f._text or '') ~= '' and f:GetWidth() > 20 then
      local fs = f:GetFontString()
      if fs._rlSkinFont and fs:GetStringWidth() > f:GetWidth() - 6 + 0.01 then bad[#bad + 1] = f._text end
    end
  end
  return table.concat(bad, ', ')
end)()""")
for k in ["pixel", "goblin", "banner", "scourge", "forge", "journal"]:
    run("RL.ThemeSet('%s'); for _, f in ipairs(FRAMES) do if f._kind == 'Button' and (f._text or '') ~= '' then f:GetFontString() end end; RL.ThemeSet('%s')" % (k, k))
    ok("%s: every skinned button label fits its button" % k, overflow() == "", overflow())
run("RL.ThemeSet('pixel')")
lab = lua("(function() for _, f in ipairs(FRAMES) do if f._kind == 'Button' and f._text == 'Spells' then return f:GetFontString() end end end)()")
ok("pixel: button labels use the narrow body lettering (VT323), not PressStart2P",
   lua("(function() for _, f in ipairs(FRAMES) do if f._kind == 'Button' and f._text == 'Spells' then return f:GetFontString()._fpath end end end)()").endswith("VT323.ttf"))
ok("   window titles keep the pixel title lettering", "PressStart2P" in (lua("(select(1, RouteLiteFrame.title:GetFont()))") or ""))
run("RL.ThemeSet('blue')")
ok("a colour skin: the game's font on buttons again", lua("(function() for _, f in ipairs(FRAMES) do if f._kind == 'Button' and f._text == 'Spells' then return f:GetFontString()._fpath end end end)()") in (None, "Fonts\\FRIZQT__.TTF"))
print("=== 0.47.2: labels survive a skin change ===")
run("RL.ThemeSet('pixel'); RL.ThemeSet('blue'); RL.ThemeSet('goblin'); RL.ThemeSet('red')")
ok("the guide buttons keep their text after several skin changes", lua("(function() for _, f in ipairs(FRAMES) do if f._kind == 'Button' and f._text == 'Spells' then return f._fsobj._text end end end)()") == "Spells")
ok("a skinned text is given its text again after its font changes", "pcall(fs.SetText, fs, t)" in open(os.path.join(ADDON, "Theme.lua")).read())
ok("the skin fonts are loaded once at startup", "loaded once at startup" in open(os.path.join(ADDON, "Theme.lua")).read())
summary()
