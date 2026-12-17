"""Builds GoldFarmCalc/Data/Nodes.lua: every herb and ore spot of the open world, per zone, for the Routes page.

  python3 GoldFarmCalc-tests/tools/nodes.py path/to/ClassicDB_1_12_1_z2815.sql
Run from the repository root (it reads RouteLite/Data/Npcs.lua too).

How: the CMaNGOS Classic-DB has every node spawn in world yards (gameobject) and the pools that decide how many of
them are up at once (pool_gameobject, pool_template). Zone map coordinates come from a fit per zone: QuestieDB (through
RouteLite's Npcs.lua) gives, in map percent, the spawn of every NPC that stands in one place; the Classic-DB gives the
same NPC in yards. A least-squares line per axis turns yards into map percent (map x follows world y, map y world x).
Each node goes to the zone whose NPCs stand closest to it, so zones whose map rectangles overlap are told apart."""
import re, sys, math
from collections import defaultdict
import numpy as np

SQL = sys.argv[1]
OUT = "GoldFarmCalc/Data/Nodes.lua"
AREA_TO_MAP = {85:1420,130:1421,267:1424,45:1417,33:1434,14:1411,215:1412,17:1413,331:1440,406:1442,405:1443,15:1445,
  440:1446,490:1449,361:1448,618:1452,28:1422,139:1423,400:1441,357:1444,47:1425,3:1418,8:1435,16:1447,46:1428,51:1427,
  1377:1451,4:1419,36:1416,10:1431,1:1426,11:1437,12:1429,38:1432,40:1436,41:1430,44:1433,141:1438,148:1439}

# node name -> (kind, skill needed, item it gives, about how many a node)
NODES = {
  "Copper Vein": ("m", 1, 2770, 2.0), "Tin Vein": ("m", 65, 2771, 2.0), "Incendicite Mineral Vein": ("m", 65, 3340, 2.0),
  "Silver Vein": ("m", 75, 2775, 1.5), "Lesser Bloodstone Deposit": ("m", 75, 4278, 2.0), "Iron Deposit": ("m", 125, 2772, 2.0),
  "Indurium Mineral Vein": ("m", 150, 5833, 2.0), "Gold Vein": ("m", 155, 2776, 1.5), "Mithril Deposit": ("m", 175, 3858, 2.0),
  "Truesilver Deposit": ("m", 230, 7911, 1.5), "Dark Iron Deposit": ("m", 230, 11370, 2.0), "Small Thorium Vein": ("m", 245, 10620, 2.0),
  "Rich Thorium Vein": ("m", 275, 10620, 3.0),
  "Ooze Covered Silver Vein": ("m", 75, 2775, 1.5), "Ooze Covered Iron Deposit": ("m", 125, 2772, 2.0),
  "Ooze Covered Gold Vein": ("m", 155, 2776, 1.5), "Ooze Covered Mithril Deposit": ("m", 175, 3858, 2.0),
  "Ooze Covered Truesilver Deposit": ("m", 230, 7911, 1.5), "Ooze Covered Thorium Vein": ("m", 245, 10620, 2.0),
  "Ooze Covered Rich Thorium Vein": ("m", 275, 10620, 3.0),
  "Peacebloom": ("h", 1, 2447, 2.0), "Silverleaf": ("h", 1, 765, 2.0), "Earthroot": ("h", 15, 2449, 2.0),
  "Mageroyal": ("h", 50, 785, 2.0), "Briarthorn": ("h", 70, 2450, 2.0), "Stranglekelp": ("h", 85, 3820, 2.0),
  "Bruiseweed": ("h", 100, 2453, 2.0), "Wild Steelbloom": ("h", 115, 3355, 2.0), "Grave Moss": ("h", 120, 3369, 2.0),
  "Kingsblood": ("h", 125, 3356, 2.0), "Liferoot": ("h", 150, 3357, 2.0), "Fadeleaf": ("h", 160, 3818, 2.0),
  "Goldthorn": ("h", 170, 3821, 2.0), "Khadgar's Whisker": ("h", 185, 3358, 2.0), "Wintersbite": ("h", 195, 3819, 2.0),
  "Firebloom": ("h", 205, 4625, 2.0), "Purple Lotus": ("h", 210, 8831, 2.0), "Arthas' Tears": ("h", 220, 8836, 2.0),
  "Sungrass": ("h", 230, 8838, 2.0), "Blindweed": ("h", 235, 8839, 2.0), "Ghost Mushroom": ("h", 245, 8845, 2.0),
  "Gromsblood": ("h", 250, 8846, 2.0), "Golden Sansam": ("h", 260, 13464, 2.0), "Dreamfoil": ("h", 270, 13463, 2.0),
  "Mountain Silversage": ("h", 280, 13465, 2.0), "Plaguebloom": ("h", 285, 13466, 2.0), "Icecap": ("h", 290, 13467, 2.0),
  "Black Lotus": ("h", 300, 13468, 1.0),
}
TYPES = sorted(NODES, key=lambda n: (NODES[n][0], NODES[n][1], n))
TYPE_ID = {n: i + 1 for i, n in enumerate(TYPES)}

text = open(SQL, encoding="utf-8", errors="replace").read()
def columns(table):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\n\) " % table, text, re.S)
    return re.findall(r"^\s+`(\w+)`", m.group(1), re.M)
def rows(table):
    cols = columns(table)
    for m in re.finditer(r"INSERT INTO `%s` VALUES (.*?);\n" % table, text, re.S):
        s, i, n = m.group(1), 0, len(m.group(1))
        while i < n:
            if s[i] != "(":
                i += 1; continue
            i += 1; vals, cur, q = [], [], False
            while i < n:
                ch = s[i]
                if q:
                    if ch == "\\": cur.append(s[i + 1]); i += 2; continue
                    if ch == "'": q = False
                    else: cur.append(ch)
                elif ch == "'": q = True
                elif ch == ",": vals.append("".join(cur)); cur = []
                elif ch == ")": vals.append("".join(cur)); i += 1; break
                else: cur.append(ch)
                i += 1
            yield dict(zip(cols, vals))

# ---- zone fits from NPCs that stand in one place in both sources ----
npc_pct = {}          # npc -> (area, x%, y%) when Questie has exactly one point
zone_pts = defaultdict(list)   # area -> all Questie npc points (%), to tell zones apart
for m in re.finditer(r'^t\[(\d+)\]=\{"(?:[^"\\]|\\.)*",\{(.*?)\}', open("RouteLite/Data/Npcs.lua").read(), re.M):
    pts = []
    for area, p in re.findall(r'\[(\d+)\]="([^"]*)"', m.group(2)):
        a = [int(v) / 100 for v in p.split()]
        for k in range(0, len(a) - 1, 2):
            pts.append((int(area), a[k], a[k + 1]))
            zone_pts[int(area)].append((a[k], a[k + 1]))
    if len(pts) == 1:
        npc_pct[int(m.group(1))] = pts[0]
spawns = defaultdict(list)
for r in rows("creature"):
    spawns[int(r["id"])].append((int(r["map"]), float(r["position_x"]), float(r["position_y"])))
pairs = defaultdict(list)
for npc, (area, x, y) in npc_pct.items():
    s = spawns.get(npc)
    if s and len(s) == 1 and s[0][0] in (0, 1) and area in AREA_TO_MAP:
        pairs[area].append((s[0][0], s[0][1], s[0][2], x, y))
fit = {}   # area -> (cont, ax, bx, ay, by): x% = ax*wy + bx, y% = ay*wx + by
for area, ps in pairs.items():
    if len(ps) < 6: continue
    cont = max(set(p[0] for p in ps), key=[p[0] for p in ps].count)
    ps = [p for p in ps if p[0] == cont]
    P = np.array([(p[1], p[2], p[3], p[4]) for p in ps])
    keep = np.ones(len(P), bool)
    for _ in range(4):   # drop the pairs that do not fit (a moved NPC, a wrong match)
        ax, bx = np.polyfit(P[keep, 1], P[keep, 2], 1)
        ay, by = np.polyfit(P[keep, 0], P[keep, 3], 1)
        err = np.hypot(P[:, 2] - (ax * P[:, 1] + bx), P[:, 3] - (ay * P[:, 0] + by))
        keep = err < max(0.5, np.percentile(err[keep], 80) * 2)
    if keep.sum() >= 5 and np.median(err[keep]) < 0.5:
        fit[area] = (cont, ax, bx, ay, by)
print(len(fit), "zones fitted of", len(AREA_TO_MAP))

# Questie NPC points of each zone in yards, on a coarse grid, to find which zone a node is in
grid = defaultdict(list)
CELL = 200.0
for area, (cont, ax, bx, ay, by) in fit.items():
    for x, y in zone_pts[area]:
        wy, wx = (x - bx) / ax, (y - by) / ay
        grid[(cont, int(wx // CELL), int(wy // CELL))].append((wx, wy, area))
def zone_of(cont, wx, wy):
    best, bd = None, 1e18
    cx, cy = int(wx // CELL), int(wy // CELL)
    for r in (1, 2, 4):
        for i in range(cx - r, cx + r + 1):
            for j in range(cy - r, cy + r + 1):
                for px, py, area in grid.get((cont, i, j), ()):
                    d = (px - wx) ** 2 + (py - wy) ** 2
                    if d < bd: best, bd = area, d
        if best is not None: break
    if best is None: return None
    cont2, ax, bx, ay, by = fit[best]
    x, y = ax * wy + bx, ay * wx + by
    return (best, x, y) if 0 <= x <= 100 and 0 <= y <= 100 else None

# ---- nodes, their pools, and spots ----
tmpl = {}
for r in rows("gameobject_template"):
    if r["type"] == "3" and r["name"] in NODES:
        tmpl[int(r["entry"])] = r["name"]
# what a node gives (ore or herb, stone, gems...): the loot of its first template, as expected counts a node
lootid = {}
for r in rows("gameobject_template"):
    if r["type"] == "3" and r["name"] in NODES and r["name"] not in lootid and int(r["data1"]) > 0:
        lootid[r["name"]] = int(r["data1"])
glt, rlt = defaultdict(list), defaultdict(list)
for r in rows("gameobject_loot_template"): glt[int(r["entry"])].append(r)
for r in rows("reference_loot_template"): rlt[int(r["entry"])].append(r)
def expand(lst, depth=0):
    out = defaultdict(float)
    groups = defaultdict(list)
    def add(r, ch):
        mn, mx = int(r["mincountOrRef"]), int(r["maxcount"])
        if mn < 0:
            if depth < 3:
                for it, c in expand(rlt[-mn], depth + 1).items(): out[it] += ch * mx * c
        else:
            out[int(r["item"])] += ch * (mn + mx) / 2
    for r in lst:
        g = int(r["groupid"])
        if g: groups[g].append(r)
        else: add(r, abs(float(r["ChanceOrQuestChance"])) / 100)
    for g, lst2 in groups.items():
        fixed = sum(abs(float(r["ChanceOrQuestChance"])) for r in lst2)
        zero = [r for r in lst2 if float(r["ChanceOrQuestChance"]) == 0]
        share = max(0.0, 100 - fixed) / len(zero) if zero else 0
        for r in lst2: add(r, (abs(float(r["ChanceOrQuestChance"])) or share) / 100)
    return out
NODELOOT = {}
for n, lid in lootid.items():
    got = expand(glt[lid])
    NODELOOT[n] = ",".join("%d:%d" % (it, round(c * 1000)) for it, c in sorted(got.items(), key=lambda kv: -kv[1]) if round(c * 1000) > 0)
pool_of = {int(r["guid"]): int(r["pool_entry"]) for r in rows("pool_gameobject")}
limit = {int(r["entry"]): int(r["max_limit"]) for r in rows("pool_template")}
members = defaultdict(int)
for g, p in pool_of.items(): members[p] += 1
spots = {}   # (area, rx, ry) -> {"x","y","types":set,"up":float}
for r in rows("gameobject"):
    gid, mp = int(r["id"]), int(r["map"])
    if gid not in tmpl or mp not in (0, 1): continue
    wx, wy = float(r["position_x"]), float(r["position_y"])
    z = zone_of(mp, wx, wy)
    if not z: continue
    area, x, y = z
    g = int(r["guid"])
    p = pool_of.get(g)
    up = 1.0 if p is None else min(1.0, (limit.get(p) or members[p]) / max(1, members[p]))
    key = (area, round(x, 1), round(y, 1))
    s = spots.setdefault(key, {"x": x, "y": y, "types": set(), "up": 0.0})
    s["types"].add(TYPE_ID[tmpl[gid]])
    s["up"] = min(1.0, s["up"] + up)

byzone = defaultdict(list)
for (area, _, _), s in spots.items(): byzone[AREA_TO_MAP[area]].append(s)
out = ["-- Gold Farm & Calculator data, herb and ore spots per zone (uiMapID): \"x,y,up,types;...\" with x and y in map percent",
       "-- x100, up the chance something is there (0-9, from the game's spawn pools) and the node types (index into NODETYPE,",
       "-- joined by '.'). Built by GoldFarmCalc-tests/tools/nodes.py from the CMaNGOS Classic-DB (gameobject, pool tables)",
       "-- and QuestieDB through RouteLite (zone placement), both GPLv3, see Data/CREDITS.txt. Generated file: do not edit by hand.",
       "local _, GF = ...", "GF.DATA = GF.DATA or {}",
       "-- { name, kind (h herb, m ore), skill, item, how many a node, \"item:count a node x1000,...\" (all it gives) }", "GF.DATA.NODETYPE = {"]
for n in TYPES:
    k, sk, it, c = NODES[n]
    out.append('  {"%s","%s",%d,%d,%.1f,"%s"},' % (n.replace('"', '\\"'), k, sk, it, c, NODELOOT.get(n, "")))
out.append("}")
out.append("-- each zone's size in yards (width, height), from the same fit")
out.append("GF.DATA.ZONEYARDS = {")
for area, (cont, ax, bx, ay, by) in sorted(fit.items(), key=lambda kv: AREA_TO_MAP[kv[0]]):
    out.append("  [%d] = { %d, %d }," % (AREA_TO_MAP[area], round(abs(100 / ax)), round(abs(100 / ay))))
out.append("}")
out.append("GF.DATA.NODES = {")
total = 0
for mp in sorted(byzone):
    lst = sorted(byzone[mp], key=lambda s: (s["x"], s["y"]))
    total += len(lst)
    out.append('  [%d] = "%s",' % (mp, ";".join("%d,%d,%d,%s" % (round(s["x"] * 100), round(s["y"] * 100), min(9, round(s["up"] * 9)),
                                                   ".".join(str(t) for t in sorted(s["types"]))) for s in lst)))
out += ["}", ""]
open(OUT, "w").write("\n".join(out))
print(total, "spots in", len(byzone), "zones")
for mp in (1418, 1446, 1448):
    print(mp, len(byzone[mp]))
