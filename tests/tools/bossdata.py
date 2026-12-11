"""Builds RouteLite/Data/Bosses.lua: the bosses of each dungeon, in encounter order, from the instance_encounters
table of the CMaNGOS Classic-DB (GPLv3) dump; the dungeon of each boss is its zone in Data/Npcs.lua.
Usage: python3 tests/tools/bossdata.py /path/to/full.sql"""
import re, sys, os
from lupa.lua51 import LuaRuntime
sql = open(sys.argv[1], encoding="utf-8", errors="replace").read()
m = re.search(r"INSERT INTO `instance_encounters` VALUES (.*?);\n", sql, re.S)
rows = re.findall(r"\((\d+),(\d+),(\d+),(\d+)\)", m.group(1))
here = os.path.dirname(os.path.abspath(__file__))
addon = os.path.join(here, "..", "..", "RouteLite")
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("RL = {}")
for name in ("Npcs.lua", "Zones.lua"):
    src = open(os.path.join(addon, "Data", name), encoding="utf-8").read()
    lua.eval("function(s) assert(loadstring(s))('RouteLite', RL) end")(src)
N = lua.eval("RL.DATA.N")
D = lua.eval("RL.DATA.DUNGEONS")
# names from creature_template (every INSERT of it: Entry, Name, ...)
NAMES = {}
for ins in re.finditer(r"INSERT INTO `creature_template` VALUES (.*?);\n", sql, re.S):
    for mm in re.finditer(r"\((\d+),'((?:[^'\\]|\\.)*)'", ins.group(1)):
        NAMES[int(mm.group(1))] = mm.group(2).replace("\\'", "'")
# the instance map each creature is spawned in (creature: guid, id, map, ...)
SPAWNMAP = {}
for ins in re.finditer(r"INSERT INTO `creature` VALUES (.*?);\n", sql, re.S):
    for mm in re.finditer(r"\((\d+),(\d+),(\d+),", ins.group(1)):
        SPAWNMAP.setdefault(int(mm.group(2)), int(mm.group(3)))
bosses = [int(r[2]) for r in sorted(rows, key=lambda r: int(r[0])) if r[1] == "0"]
ALT = {}
for k, v in D.items():
    for a in (v[2] or {}).values(): ALT[int(a)] = int(k)
def zone_of(c):
    npc = N[c]
    z = npc is not None and npc[3]
    if not z: return None
    z = int(z)
    if D[z] is not None: return z
    return ALT.get(z)
# instance map -> dungeon area, from the bosses whose zone Npcs.lua knows (the most common answer wins)
votes = {}
for c in bosses:
    z, m = zone_of(c), SPAWNMAP.get(c)
    if z is not None and m is not None: votes.setdefault(m, {}).setdefault(z, 0); votes[m][z] += 1
MAPZONE = {m: max(v, key=v.get) for m, v in votes.items() if m not in (0, 1)}   # 0, 1: the two continents
zs = []
for c in bosses:
    z = zone_of(c)
    if z is None and SPAWNMAP.get(c) in MAPZONE: z = MAPZONE[SPAWNMAP[c]]
    zs.append(z)
# a boss the game spawns by script (no spawn row, no zone): the dungeon of the bosses around it in encounter order
for i, z in enumerate(zs):
    if z is None:
        nxt = next((x for x in zs[i + 1:] if x is not None), None)
        zs[i] = nxt
by = {}
for c, z in zip(bosses, zs):
    if z is None: continue
    l = by.setdefault(z, [])
    if c not in l: l.append(c)
out = ["-- RouteLite data, dungeon bosses in encounter order: { [dungeon area id] = { { npc id, name }, ... } }. Built by RouteLite's",
       "-- tools/bossdata.py from the instance_encounters table of the CMaNGOS Classic-DB (GPLv3, see Data/CREDITS.txt), each",
       "-- boss placed in its dungeon by its zone in Npcs.lua. Generated file: do not edit by hand.",
       "local _, RL = ...", "RL.DATA = RL.DATA or {}", "RL.DATA.BOSSES = {"]
for z in sorted(by):
    items = ", ".join('{ %d, "%s" }' % (c, re.sub(r'[^\x20-\x7e]|"', "", NAMES.get(c, ""))) for c in by[z])
    out.append("  [%d] = { %s },   -- %s" % (z, items, re.sub(r"[^\x20-\x7e]", "", str(D[z][1]))))
out.append("}")
open(os.path.join(addon, "Data", "Bosses.lua"), "w").write("\n".join(out) + "\n")
print(len(by), "dungeons,", sum(len(v) for v in by.values()), "bosses")
