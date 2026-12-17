"""Builds GoldFarmCalc/Data from RouteLite/Data: Loot.lua and Mobs.lua as they are, and Spawns.lua with the
spawn points (uiMapID, x, y on 0-100) of every mob that has a loot table. Run from the repository root."""
import re, shutil, os
SRC, DST = "RouteLite/Data", "GoldFarmCalc/Data"
AREA_TO_MAP = {85:1420,130:1421,267:1424,45:1417,33:1434,14:1411,215:1412,17:1413,331:1440,406:1442,405:1443,15:1445,
  440:1446,490:1449,361:1448,618:1452,28:1422,139:1423,400:1441,357:1444,47:1425,3:1418,8:1435,16:1447,46:1428,51:1427,
  1377:1451,4:1419,36:1416,10:1431,1:1426,11:1437,12:1429,38:1432,40:1436,41:1430,44:1433,141:1438,148:1439}
shutil.copy(os.path.join(SRC, "gpl-3.0.md"), os.path.join(DST, "gpl-3.0.md"))
for f in ("Mobs.lua",):   # the same tables, read through the addon's own namespace
    t = open(os.path.join(SRC, f)).read().replace("local _, RL = ...", "local _, GF = ...").replace("RL.DATA", "GF.DATA")
    t = t.replace("(read by RL.LootOf)", "(read by GF.LootOf)")
    open(os.path.join(DST, f), "w").write(t)
loot = open(os.path.join(SRC, "Loot.lua")).read()
mobs = set(int(m) for m in re.findall(r'\nt\[(\d+)\]="', loot))
# every hostile mob RouteLite knows a level for (Mobs.lua), so fullloot.py can list all their drops
mobs |= set(int(m) for m in re.findall(r'\nm\[(\d+)\]=', open(os.path.join(SRC, "Mobs.lua")).read()))
npc = open(os.path.join(SRC, "Npcs.lua")).read()
out = ["-- Gold Farm & Calculator data, spawns: where each hostile mob stands. Per mob { name, { [uiMapID] = \"x y x y ...\" } }",
       "-- with x and y on a 0-100 scale times 100. Built by GoldFarmCalc-tests/tools/makedata.py from RouteLite's Npcs.lua, which",
       "-- was decoded from QuestieDB (GPLv3, see Data/CREDITS.txt). Generated file: do not edit by hand.",
       "local _, GF = ...", "GF.DATA = GF.DATA or {}", "GF.DATA.SPAWN = GF.DATA.SPAWN or {}",
       "do local s = GF.DATA.SPAWN; (function()"]
n = 0
for m in re.finditer(r'\nt\[(\d+)\]=\{"((?:[^"\\]|\\.)*)",\{([^}]*)\}', npc):
    mob = int(m.group(1))
    if mob not in mobs: continue
    zones = []
    for z in re.finditer(r'\[(\d+)\]="([^"]*)"', m.group(3)):
        mp = AREA_TO_MAP.get(int(z.group(1)))
        if mp and z.group(2).strip(): zones.append('[%d]="%s"' % (mp, z.group(2).strip()))
    if zones:
        out.append('s[%d]={"%s",{%s}}' % (mob, m.group(2), ",".join(zones))); n += 1
out += ["end)() end", ""]
open(os.path.join(DST, "Spawns.lua"), "w").write("\n".join(out))
print(n, "mobs with spawns of", len(mobs), "with loot")
