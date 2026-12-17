"""Builds GoldFarmCalc/Data/Fish.lua: every fishing pool spot of the open world (schools of fish, Floating Wreckage,
Floating Debris, Oil Spill, eel swarms...), per zone, for the Routes page's Fishing tab.

  python3 GoldFarmCalc-tests/tools/fish.py path/to/ClassicDB_1_12_1_z2815.sql path/to/vmangos-core
Run from the repository root.

Spawns: the CMaNGOS Classic-DB has almost no fishing pool spawns, so they come from VMaNGOS (GPLv2 or later), whose
world database migrations (sql/migrations/*_world.sql) add them with their pools: each spot holds one of a few pool
types at a time, and a zone's master pool says how many spots are up at once. Loot (what a catch gives) comes from the
Classic-DB's gameobject_loot_template, containers (Floating Wreckage's trunks) opened one level. Zone placement uses the
same fit as tools/nodes.py."""
import re, sys, glob, math
from collections import defaultdict

SQL, VM = sys.argv[1], sys.argv[2]
src = open("GoldFarmCalc-tests/tools/nodes.py").read().split("# ---- nodes, their pools")[0]
sys.argv = [sys.argv[0], SQL]
exec(src)      # rows(), fit, zone_of(), AREA_TO_MAP
OUT = "GoldFarmCalc/Data/Fish.lua"

POOLS = {}     # gameobject entry -> (name, loot id, min uses, max uses)
for r in rows("gameobject_template"):
    if r["type"] == "25":
        POOLS[int(r["entry"])] = (r["name"], int(r["data1"]), int(r["data2"]), int(r["data3"]))

# ---- VMaNGOS migrations: spawns and pools ----
def ev(expr, var):
    expr = re.sub(r"@(\w+)", lambda m: str(var.get(m.group(1), 0)), expr.strip())
    if not re.fullmatch(r"[\d\s+\-*]+", expr): return None
    return eval(expr)
def tuples(body):
    for t in re.finditer(r"\(((?:[^()']|'(?:[^'\\]|\\.)*')*)\)", body):
        yield [v.strip() for v in re.findall(r"'(?:[^'\\]|\\.)*'|[^,]+", t.group(1))]
spawn, pool_of, limit, mother = {}, {}, {}, {}
for f in sorted(glob.glob(VM + "/sql/migrations/*_world.sql")):
    text_ = open(f, encoding="utf-8", errors="replace").read()
    if not any(str(e) in text_ for e in POOLS): continue
    var = {}
    for st in re.split(r";\s*\n", text_):
        st = re.sub(r"^\s*--.*$", "", st, flags=re.M).strip()
        m = re.match(r"SET @(\w+)\s*:?=\s*([^;]+)", st, re.I)
        if m:
            v = ev(m.group(2), var)
            if v is not None: var[m.group(1)] = v
            continue
        m = re.match(r"INSERT INTO `(gameobject|pool_template|pool_gameobject|pool_pool)`\s*\(([^)]*)\)\s*VALUES(.*)", st, re.S | re.I)
        if not m: continue
        table, cols, body = m.group(1), [c.strip(" `") for c in m.group(2).split(",")], m.group(3)
        for vals in tuples(body):
            if len(vals) != len(cols): continue
            d = dict(zip(cols, vals))
            if "patch_max" in d and d["patch_max"].isdigit() and int(d["patch_max"]) < 10: continue
            key = lambda k: ev(d[k], var)
            if table == "gameobject":
                gid = key("id")
                if gid in POOLS:
                    spawn[(f, key("guid"))] = (gid, key("map"), float(d["position_x"]), float(d["position_y"]))
            elif table == "pool_template":
                limit[(f, key("entry"))] = key("max_limit")
            elif table == "pool_gameobject":
                pool_of[(f, key("guid"))] = (f, key("pool_entry"))
            elif table == "pool_pool":
                mother[(f, key("pool_id"))] = (f, key("mother_pool"))
print(len(spawn), "pool spawns from VMaNGOS")

# a spot: the spawns at one place (within 2 yards); up: the master pool's limit over its spot pools
kids = defaultdict(set)
for p, mp in mother.items(): kids[mp].add(p)
def up_of(key):
    p = pool_of.get(key)
    if not p: return 1.0
    mp = mother.get(p)
    if not mp: return min(1.0, (limit.get(p) or 1))
    return min(1.0, (limit.get(mp) or len(kids[mp])) / max(1, len(kids[mp])))
spots = {}
for key, (gid, mp, wx, wy) in spawn.items():
    if mp not in (0, 1): continue
    k = (mp, round(wx / 2), round(wy / 2))
    s = spots.setdefault(k, {"mp": mp, "wx": wx, "wy": wy, "types": set(), "up": 0.0})
    s["types"].add(gid)
    s["up"] = max(s["up"], up_of(key))

# ---- types and what a catch gives ----
item = {int(r["entry"]): r for r in rows("item_template")}
glt, ilt = defaultdict(list), defaultdict(list)
for r in rows("gameobject_loot_template"): glt[int(r["entry"])].append(r)
for r in rows("item_loot_template"): ilt[int(r["entry"])].append(r)
rlt = defaultdict(list)
for r in rows("reference_loot_template"): rlt[int(r["entry"])].append(r)
def expand(lst, depth=0):
    """expected count of each item a roll of this loot gives: {item: count}"""
    out = defaultdict(float)
    groups = defaultdict(list)
    for r in lst:
        g = int(r["groupid"])
        if g: groups[g].append(r); continue
        ch, mn, mx = abs(float(r["ChanceOrQuestChance"])) / 100, int(r["mincountOrRef"]), int(r["maxcount"])
        if mn < 0:
            if depth < 3:
                for it, c in expand(rlt[-mn], depth + 1).items(): out[it] += ch * mx * c
        else:
            out[int(r["item"])] += ch * (mn + mx) / 2
    for g, lst2 in groups.items():
        fixed = sum(abs(float(r["ChanceOrQuestChance"])) for r in lst2)
        zero = [r for r in lst2 if float(r["ChanceOrQuestChance"]) == 0]
        share = max(0.0, 100 - fixed) / len(zero) if zero else 0
        for r in lst2:
            ch = (abs(float(r["ChanceOrQuestChance"])) or share) / 100
            mn, mx = int(r["mincountOrRef"]), int(r["maxcount"])
            if mn < 0:
                if depth < 3:
                    for it, c in expand(rlt[-mn], depth + 1).items(): out[it] += ch * mx * c
            else:
                out[int(r["item"])] += ch * (mn + mx) / 2
    return out
used = sorted({t for s in spots.values() for t in s["types"]}, key=lambda e: POOLS[e][0])
types, tid = [], {}
for e in used:
    name, loot, lo, hi = POOLS[e]
    per = expand(glt[loot])
    got, money = defaultdict(float), 0.0
    for it, c in per.items():
        r = item.get(it)
        if r and int(r["maxMoneyLoot"] or 0) > 0 or (r and ilt.get(it) and int(r["class"]) == 15):
            money += c * (int(r["minMoneyLoot"]) + int(r["maxMoneyLoot"])) / 2      # a container: open it
            for it2, c2 in expand(ilt[it]).items(): got[it2] += c * c2
        elif r:
            got[it] += c
    main = max(got, key=got.get) if got else 0
    sig = (name, tuple(sorted((k, round(v, 3)) for k, v in got.items())))
    if sig in tid: tid[e] = tid[sig]; continue
    types.append((name, main, (lo + hi) / 2, got, money))
    tid[sig] = tid[e] = len(types)

byzone = defaultdict(list)
for s in spots.values():
    z = zone_of(s["mp"], s["wx"], s["wy"])
    if not z: continue
    area, x, y = z
    byzone[AREA_TO_MAP[area]].append((x, y, s["up"], sorted({tid[t] for t in s["types"]})))

out = ["-- Gold Farm & Calculator data, fishing pool spots per zone (uiMapID): \"x,y,up,types;...\" like Nodes.lua, types",
       "-- index FISHTYPE. Spawns and pools from VMaNGOS (GPLv2 or later) world database migrations, loot from the CMaNGOS",
       "-- Classic-DB (GPLv3), zone placement with QuestieDB (GPLv3); see Data/CREDITS.txt. Built by",
       "-- GoldFarmCalc-tests/tools/fish.py. Generated file: do not edit by hand.",
       "local _, GF = ...", "GF.DATA = GF.DATA or {}",
       "-- { name, main item, catches a pool (average), \"item:count a catch x1000,...\", copper a catch (opened containers) }",
       "GF.DATA.FISHTYPE = {"]
for name, main, uses, got, money in types:
    loot = ",".join("%d:%d" % (it, round(c * 1000)) for it, c in sorted(got.items(), key=lambda kv: -kv[1]) if round(c * 1000) > 0)
    out.append('  {"%s",%d,%.1f,"%s",%d},' % (name.replace('"', '\\"'), main, uses, loot, round(money)))
out.append("}")
out.append("GF.DATA.FISH = {")
total = 0
for mp in sorted(byzone):
    lst = sorted(byzone[mp])
    total += len(lst)
    out.append('  [%d] = "%s",' % (mp, ";".join("%d,%d,%d,%s" % (round(x * 100), round(y * 100), min(9, max(1, round(up * 9))), ".".join(map(str, t)))
                                                  for x, y, up, t in lst)))
out += ["}", ""]
open(OUT, "w").write("\n".join(out))
print(total, "pool spots in", len(byzone), "zones;", len(types), "types")
for mp in sorted(byzone): print(" ", mp, len(byzone[mp]))
