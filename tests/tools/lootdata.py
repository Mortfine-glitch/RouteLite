"""Builds RouteLite/Data/Loot.lua from the CMaNGOS Classic-DB SQL dump (GPLv3, see Data/CREDITS.txt): what one kill of a
mob is worth, as the server rolls it.
  per mob   { coin (copper, the middle of its money range), junk (copper: grey and plain white items at vendor price),
              green %, green vendor value, blue+ %, blue vendor value, { item, chance in 0.1 % units, ... },
              { skinning: item, chance in 0.1 %, ... } }
  per item  { name, vendor price, quality } for the items kept in a list (trade goods, cloth, leather, herbs...)
Loot rules (CMaNGOS): group 0 entries roll on their own; in a group > 0 one entry drops (the ones with a chance first,
the ones with chance 0 share what is left); a negative mincountOrRef is a reference table rolled maxcount times.
Quest drops (negative chance) are left out (Kills.lua has them).
Usage: python3 tests/tools/lootdata.py /path/to/full.sql"""
import os, sys, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from killsdata_lib import table_rows

src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
here = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(here, "..", "..", "RouteLite", "Data", "Loot.lua")

def f(v):
    try: return float(v)
    except Exception: return 0.0
def i(v):
    try: return int(float(v))
    except Exception: return 0

items = {}
for r in table_rows(src, "item_template"):
    items[i(r["entry"])] = (r["name"], i(r["SellPrice"]), i(r["Quality"]), i(r["class"]), i(r["subclass"]))

def load(name):
    t = {}
    for r in table_rows(src, name):
        t.setdefault(i(r["entry"]), []).append((i(r["item"]), f(r["ChanceOrQuestChance"]), i(r["groupid"]), i(r["mincountOrRef"]), i(r["maxcount"])))
    return t
CLT, REF, SKIN = load("creature_loot_template"), load("reference_loot_template"), load("skinning_loot_template")

def ev(rows, mult, out, depth=0):
    """adds to out[item] the expected count per kill"""
    if depth > 6: return
    groups = {}
    for row in rows:
        groups.setdefault(row[2], []).append(row)
    for gid, rs in groups.items():
        if gid == 0:
            for item, ch, _, mc, mx in rs:
                if ch < 0: continue
                p = min(ch, 100) / 100
                if mc < 0:
                    ev(REF.get(-mc, []), mult * p * max(1, mx), out, depth + 1)
                else:
                    out[item] = out.get(item, 0) + mult * p * (mc + max(mc, mx)) / 2
        else:
            explicit = [r for r in rs if r[1] > 0]
            equal = [r for r in rs if r[1] == 0]
            left = max(0, 100 - sum(min(r[1], 100) for r in explicit))
            for item, ch, _, mc, mx in explicit + equal:
                p = (min(ch, 100) if ch > 0 else (left / len(equal))) / 100
                if mc < 0:
                    ev(REF.get(-mc, []), mult * p * max(1, mx), out, depth + 1)
                else:
                    out[item] = out.get(item, 0) + mult * p * (mc + max(mc, mx)) / 2

# the mobs RouteLite knows (Mobs.lua: hostile, with spawn points)
mobs_src = open(os.path.join(here, "..", "..", "RouteLite", "Data", "Mobs.lua")).read()
known = set(int(x) for x in re.findall(r"^m\[(\d+)\]", mobs_src, re.M))

KEEP_CLASS = {7, 5, 15}          # trade goods, reagents, misc (cloth, leather, meat, herbs, elemental, motes...)
rows_out, keep_items = {}, {}
for r in table_rows(src, "creature_template"):
    e = i(r["Entry"])
    if e not in known: continue
    coin = (i(r["MinLootGold"]) + i(r["MaxLootGold"])) // 2
    out = {}
    if i(r["LootId"]): ev(CLT.get(i(r["LootId"]), []), 1.0, out)
    junk, g_p, g_v, b_p, b_v, kept = 0.0, 0.0, 0.0, 0.0, 0.0, []
    for item, n in out.items():
        it = items.get(item)
        if not it or n <= 0: continue
        name, sell, q, cls, sub = it
        if q >= 3: b_p += n; b_v += n * sell
        elif q == 2: g_p += n; g_v += n * sell
        elif cls in KEEP_CLASS and n >= 0.005 and sell >= 0:
            kept.append((item, n)); keep_items[item] = it
        else: junk += n * sell
    skin = []
    if i(r["SkinningLootId"]):
        so = {}
        ev(SKIN.get(i(r["SkinningLootId"]), []), 1.0, so)
        for item, n in so.items():
            if item in items and n >= 0.005: skin.append((item, n)); keep_items[item] = items[item]
    if coin == 0 and junk == 0 and not kept and not skin and g_p == 0: continue
    kept.sort(key=lambda x: -x[1]); skin.sort(key=lambda x: -x[1])
    rows_out[e] = (coin, int(round(junk)), round(g_p * 100, 2), int(round(g_v / g_p)) if g_p else 0,
                   round(b_p * 100, 2), int(round(b_v / b_p)) if b_p else 0, kept[:8], skin[:4])

def per_mille(n): return max(1, int(round(n * 1000)))
def clean(s): return re.sub(r'[^\x20-\x7e]|"|\\', "", str(s))
L = ["-- RouteLite data, loot: what one kill is worth. Per mob, packed in a string (read by RL.LootOf):",
     "-- coin (copper), junk (copper at vendor price), green %, green vendor value, blue %, blue vendor value | item, chance",
     "-- per 1000, ... | skinning: item, chance per 1000, ... (a chance over 1000 means more than one per kill). Per item { name, vendor price, quality }. Built by RouteLite's",
     "-- tools/lootdata.py from the CMaNGOS Classic-DB (GPLv3, see Data/CREDITS.txt). Generated file: do not edit by hand.",
     "local _, RL = ...", "RL.DATA = RL.DATA or {}", "RL.DATA.LOOT = RL.DATA.LOOT or {}", "RL.DATA.LOOTITEM = RL.DATA.LOOTITEM or {}",
     "do local t = RL.DATA.LOOT; (function()"]
def num(v): return ("%g" % v)
for e in sorted(rows_out):
    c, j, gp, gv, bp, bv, kept, skin = rows_out[e]
    kl = ",".join("%d,%d" % (it, per_mille(n)) for it, n in kept)
    sl = ",".join("%d,%d" % (it, per_mille(n)) for it, n in skin)
    L.append('t[%d]="%d,%d,%s,%d,%s,%d|%s|%s"' % (e, c, j, num(gp), gv, num(bp), bv, kl, sl))
L.append("end)() end")
L.append("do local n = RL.DATA.LOOTITEM; (function()")
for it in sorted(keep_items):
    name, sell, q, _, _ = keep_items[it]
    L.append('n[%d]={"%s",%d,%d}' % (it, clean(name), sell, q))
L.append("end)() end")
open(OUT, "w").write("\n".join(L) + "\n")
print(len(rows_out), "mobs,", len(keep_items), "items,", os.path.getsize(OUT), "bytes")
