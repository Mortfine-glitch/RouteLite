"""0.51.1: Forever items in the Market (Forever Gear Database): the items new or changed in Forever that have an auction
house price, dearest first, and what your professions can make that is new or changed in Forever."""
import os
os.environ["RL_OWN_DATA"] = "1"
from harness import *
fire("ADDON_LOADED", "RouteLite"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD")
run("""RL.MarketRecord(273904, 'Manaflare Pants', 4, 1500000, 1)
RL.MarketRecord(19307, 'Alterac Heavy Runecloth Bandage', 1, 2500, 20)
RL.MarketRecord(2589, 'Linen Cloth', 1, 10, 200)""")
ok("the gear data knows who crafts an item", lua("RL.ForeverGear(273904)[6]") == "Tailoring 300")
ok("Forever items with a price, dearest first", lua("(function() local l = RL.ForeverMarketList(); return #l == 2 and l[1].id == 273904 and l[2].id == 19307 end)()") is True,
   lua("#RL.ForeverMarketList()"))
lines = lua("(function() local o = {} for _, l in ipairs(RL.ForeverMarketLines()) do o[#o+1] = l.text end return table.concat(o, '|') end)()")
ok("   its window lists them, tagged new / changed", "Manaflare Pants" in lines and "changed" in lines, clean(lines)[:200])
run("RL.ProfessionsKnown = function() return { { key = 'tailoring', name = 'Tailoring', rank = 250, max = 300, kind = 'craft' } } end")
ok("Forever crafts of your professions (Tailoring)", lua("(function() local l = RL.ForeverCraftList(); return #l > 10 and l[1].id == 273904 end)()") is True, lua("#RL.ForeverCraftList()"))
cl = clean(lua("(function() local o = {} for _, l in ipairs(RL.ForeverCraftLines()) do o[#o+1] = l.text end return table.concat(o, '|') end)()"))
ok("   it says the skill each needs", "Tailoring 300" in cl, cl[:200])
mk = lua("(function() local o = {} for _, l in ipairs(RL.WindowLinesForTest and {} or {}) do end return 1 end)()")
run("RL.MarketOpen()")
ok("the Market window links both", lua("RL.ForeverMarketOpen ~= nil and RL.ForeverCraftOpen ~= nil") is True)
run("RL.ForeverMarketOpen(); RL.ForeverCraftOpen()")
ok("both windows open without an error", True)
import sys
sys.exit(summary())
