# Writes RouteLite/Data/Mobs.lua: the level range of every hostile mob RouteLite has spawn points for (Data/Npcs.lua),
# from the creature_template table of the CMaNGOS Classic-DB (GPLv3). Used by the grinding map (0.43) and the
# "kills to level" count. usage: python3 -I mobsdata.py full.sql RouteLite/Data
import re, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from killsdata_lib import table_rows
from lupa.lua51 import LuaRuntime
sql, data = sys.argv[1], sys.argv[2]
src = open(sql, encoding='latin-1').read()
ct = table_rows(src, 'creature_template')
L = LuaRuntime(unpack_returned_tuples=True)
RL = L.eval("{}")
L.eval("function(src, RL) return loadstring(src)('RouteLite', RL) end")(open(os.path.join(data, 'Npcs.lua'), encoding='latin-1').read(), RL)
N = RL.DATA.N
spawned = set()
for k, row in N.items():
    if row[2] is not None and row[4] is None and row[6] is None:   # has spawns, friendly to nobody, no NPC services
        spawned.add(int(k))
out = []
for c in ct:
    e = int(c['Entry'])
    if e not in spawned: continue
    if int(c['CreatureType']) == 8: continue                       # critters
    lo, hi = int(c['MinLevel']), int(c['MaxLevel'])
    if lo <= 0: continue
    rank = int(c['Rank']); xpm = float(c['ExperienceMultiplier'] or 1)
    tail = ',1' if rank in (1, 2, 3) else (',0' if xpm == 0 else '')
    out.append('m[%d]=m[%d] or {%d,%d%s}' % (e, e, lo, hi, tail))
hdr = ("-- RouteLite data, mobs: the level range of every hostile mob with spawn points in Npcs.lua, { min level, max level,\n"
       "-- 1 = elite / 0 = gives no XP }. Built by RouteLite's tools/mobsdata.py from the creature_template table of the\n"
       "-- CMaNGOS Classic-DB (GPLv3, see Data/CREDITS.txt). Generated file: do not edit by hand.\n"
       "local _, RL = ...\nRL.DATA = RL.DATA or {}\nRL.DATA.MOBLVL = RL.DATA.MOBLVL or {}\n")
open(os.path.join(data, 'Mobs.lua'), 'w').write(hdr + "do local m = RL.DATA.MOBLVL; (function()\n" + "\n".join(out) + "\nend)() end\n")
print(len(out), 'mobs', file=sys.stderr)
