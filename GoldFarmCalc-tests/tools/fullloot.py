"""Builds GoldFarmCalc/Data/Drops.lua: for every item a mob can drop, the mobs that drop it (open-world mobs with spawn
points in Data/Spawns.lua) and the chance a kill, from the full CMaNGOS Classic-DB loot tables (creature, skinning and
reference loot, loot groups worked out), so the "Where to farm" search knows essences, patterns, world drops and the rest.

  python3 GoldFarmCalc-tests/tools/fullloot.py path/to/ClassicDB_1_12_1_z2815.sql
  (https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz, gunzipped)
Run from the repository root, after makedata.py."""
import re, sys, os
from collections import defaultdict

SQL = sys.argv[1]
DST = "GoldFarmCalc/Data/Drops.lua"
TOP = 40          # mobs kept per item, the most an hour first
MIN = 0.0001      # 0.01 % a kill: anything rarer is left out

def columns(text, table):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\n\) " % table, text, re.S)
    return [c for c in re.findall(r"^\s+`(\w+)`", m.group(1), re.M)]

def rows(text, table):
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
            yield vals

text = open(SQL, encoding="utf-8", errors="replace").read()

def table(name, key=None):
    cols = columns(text, name)
    return [dict(zip(cols, r)) for r in rows(text, name)]

items = {}
for r in table("item_template"):
    # random gear (weapons and armour, green and better) is left out: pure luck, not something to farm for
    if int(r["class"]) in (2, 4) and int(r["Quality"]) >= 2:
        continue
    items[int(r["entry"])] = (r["name"], int(r["SellPrice"]), int(r["Quality"]))

def loot(name):
    t = defaultdict(list)
    for r in table(name):
        t[int(r["entry"])].append((int(r["item"]), float(r["ChanceOrQuestChance"]), int(r["groupid"]),
                                   int(r["mincountOrRef"]), int(r["maxcount"]), int(r["condition_id"])))
    return t

creature_loot, ref_loot, skin_loot = loot("creature_loot_template"), loot("reference_loot_template"), loot("skinning_loot_template")

def expected(entries, tables_ref, depth=0):
    """item -> how many a roll of this loot table gives, on average"""
    out = defaultdict(float)
    groups = defaultdict(list)
    for e in entries:
        item, chance, group, mn, mx, cond = e
        if chance < 0 or cond:           # quest-only drops and conditional loot are not farmable for everyone
            continue
        if group:
            groups[group].append(e); continue
        if mn < 0:                       # a reference: rolled maxcount times with this chance
            if depth < 4:
                for it, v in expected(tables_ref.get(-mn, []), tables_ref, depth + 1).items():
                    out[it] += chance / 100 * max(1, mx) * v
            continue
        out[item] += chance / 100 * (mn + mx) / 2
    for g in groups.values():            # one item of the group: explicit chances first, the rest shared equally
        explicit = sum(e[1] for e in g if e[1] > 0)
        rest = [e for e in g if e[1] == 0]
        share = max(0.0, 100 - explicit) / len(rest) if rest else 0
        for item, chance, group, mn, mx, cond in g:
            p = (chance if chance > 0 else share) / 100
            if mn < 0:
                if depth < 4:
                    for it, v in expected(tables_ref.get(-mn, []), tables_ref, depth + 1).items():
                        out[it] += p * v
            else:
                out[item] += p * (mn + mx) / 2
    return out

# per mob: its spawn points (most in one zone) and whether it is elite, to keep the mobs worth farming, the way the
# addon ranks them (up to 50 kills an hour, 12 a spawn point, a third for elites)
best_n = {}
for m in re.finditer(r'^s\[(\d+)\]=\{"(?:[^"\\]|\\.)*",\{(.*)\}\}$', open("GoldFarmCalc/Data/Spawns.lua").read(), re.M):
    best_n[int(m.group(1))] = max(len(z.split()) // 2 for z in re.findall(r'="([^"]*)"', m.group(2)))
elite = set(int(m) for m in re.findall(r"^m\[(\d+)\]=m\[\d+\] or \{\d+,\d+,1\}", open("GoldFarmCalc/Data/Mobs.lua").read(), re.M))
spawned = set(best_n)
def kph(mob): return min(50, best_n[mob] * 12) / (3 if mob in elite else 1)
drops = defaultdict(list)
for r in table("creature_template"):
    mob = int(r["Entry"])
    if mob not in spawned:
        continue
    got = defaultdict(float)
    lid, sid = int(r["LootId"] or 0), int(r["SkinningLootId"] or 0)
    if lid:
        for it, v in expected(creature_loot.get(lid, []), ref_loot).items(): got[it] += v
    skin = set()
    if sid:
        for it, v in expected(skin_loot.get(sid, []), ref_loot).items(): got[it] += v; skin.add(it)
    for it, v in got.items():
        if v >= MIN and it in items and items[it][2] >= 1:   # greys are junk, counted as coin elsewhere
            drops[it].append((v, mob, it in skin))

out = ["-- Gold Farm & Calculator data, drops: per item the mobs that drop it and how many a kill (x10000), best first,",
       "-- \"mob,n,mob,n,...\" (n with an s after it: from skinning). Per item { name, vendor price, quality }. Built by",
       "-- GoldFarmCalc-tests/tools/fullloot.py from the CMaNGOS Classic-DB (GPLv3, see Data/CREDITS.txt): creature, skinning",
       "-- and reference loot, loot groups worked out. Only open-world mobs with spawn points. Generated file: do not edit by hand.",
       "local _, GF = ...", "GF.DATA = GF.DATA or {}", "GF.DATA.DROP = GF.DATA.DROP or {}", "GF.DATA.DROPITEM = GF.DATA.DROPITEM or {}",
       "do local d = GF.DATA.DROP; (function()"]
for it in sorted(drops):
    lst = sorted(drops[it], key=lambda x: (-x[0] * kph(x[1]), x[1]))[:TOP]
    out.append('d[%d]="%s"' % (it, ",".join("%d,%d%s" % (mob, max(1, round(v * 10000)), "s" if sk else "") for v, mob, sk in lst)))
out.append("end)() end")
out.append("do local n = GF.DATA.DROPITEM; (function()")
for it in sorted(drops):
    name, sell, q = items[it]
    out.append('n[%d]={"%s",%d,%d}' % (it, name.replace("\\", "\\\\").replace('"', '\\"'), sell, q))
out += ["end)() end", ""]
open(DST, "w").write("\n".join(out))
print(len(drops), "items,", os.path.getsize(DST), "bytes")
