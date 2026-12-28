"""Builds GoldFarmCalc/Data/Professions.lua: every recipe of the crafting professions on Forever (what it makes, its
reagents, the skill where it turns orange, yellow, green and grey, the pattern that teaches it), the prices of the
reagents vendors sell, the vendors of patterns, the trainers that teach Artisan, and the fishing level and catch of
every zone. Sources (see GoldFarmCalc/Data/CREDITS.txt):
  AtlasLoot Forever 1.60.1 (github.com/SonePjamith/AtlasLootOctoForever, AtlasLoot Classic for the Forever client,
    GPLv2 or later): AtlasLootClassic/Data/Profession.lua and Recipe.lua
  Forever Gear Database (github.com/Marantle/ForeverGearDatabase, MIT): Forever item names, crafted item -> pattern,
    Forever vendors
  CMaNGOS Classic-DB (GPLv3): item names and vendor prices, npc_vendor, npc_trainer, skill_fishing_base_level,
    fishing_loot_template
  RouteLite Data/Npcs.lua and Zones.lua (QuestieDB, GPLv3): where an NPC stands, who it is friendly to

  python3 GoldFarmCalc-tests/tools/professions.py ATLASLOOT_DIR FGDB_DIR ClassicDB.sql
Run from the repository root."""
import re, sys, os, statistics
from collections import defaultdict

ATL, FGDB, SQL = sys.argv[1:4]
DST = "GoldFarmCalc/Data/Professions.lua"

# AtlasLoot profession index -> key, the game's name, skill line
PROFS = {1: ("firstaid", "First Aid", 129), 2: ("blacksmithing", "Blacksmithing", 164), 3: ("leatherworking", "Leatherworking", 165),
         4: ("alchemy", "Alchemy", 171), 6: ("cooking", "Cooking", 185), 8: ("tailoring", "Tailoring", 197),
         9: ("engineering", "Engineering", 202), 10: ("enchanting", "Enchanting", 333), 7: ("smelting", "Smelting", 186)}
ORDER = [4, 2, 10, 9, 3, 8, 6, 1, 7]   # 1.9.0: Smelting (Mining) last, so the older indices stay

def read(p): return open(p, encoding="utf-8", errors="replace").read()

def block(text, start):
    b = text[text.index(start):]
    return b[:b.index("\n}")]

def nums(s): return [int(x) for x in re.findall(r"-?\d+", s)]

# ===== AtlasLoot Forever =====
prof_src = block(read(os.path.join(ATL, "AtlasLootClassic/Data/Profession.lua")), "PROFESSION_DATA.CLASSIC = {")
spells = {}
for m in re.finditer(r"^\s*\[(\d+)\]\s*=\s*\{\s*(nil|\d+)\s*,\s*(\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*\{([^}]*)\}\s*,\s*\{([^}]*)\}\s*(?:,\s*(\d+))?",
                     prof_src, re.M):
    sp, made, prof, lo, ye, gr = int(m[1]), (None if m[2] == "nil" else int(m[2])), int(m[3]), int(m[4]), int(m[5]), int(m[6])
    reag, cnt = nums(m[7]), nums(m[8])
    if prof not in PROFS or not reag or len(reag) != len(cnt) or lo <= 0:
        continue
    spells[sp] = dict(made=made, prof=prof, orange=lo, yellow=ye, grey=gr, reag=list(zip(reag, cnt)), n=int(m[9] or 1))

rec_src = block(read(os.path.join(ATL, "AtlasLootClassic/Data/Recipe.lua")), "RECIPE_DATA.CLASSIC = {")
recipe_of = {}  # spell -> recipe item
for m in re.finditer(r"\[(\d+)\]\s*=\s*\{\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)", rec_src):
    if int(m[4]) in spells:
        recipe_of.setdefault(int(m[4]), int(m[1]))

# specialization recipes (AtlasLoot's crafting menus): only once you know them
SPECS = ["Gnomish Engineering", "Goblin Engineering", "Dragonscale Leatherworking", "Elemental Leatherworking",
         "Tribal Leatherworking", "Armorsmith", "Weaponsmith", "Master Axesmith", "Master Hammersmith", "Master Swordsmith"]
spec_of = {}
cur = None
for line in read(os.path.join(ATL, "AtlasLootClassic_Crafting/data.lua")).splitlines():
    m = re.search(r'name = "([^"]+)"', line)
    if m: cur = m[1] if m[1] in SPECS else None; continue
    m = re.match(r"\s*\{\s*\d+\s*,\s*(\d+)\s*\}", line)
    if m and cur and int(m[1]) in spells: spec_of[int(m[1])] = cur

# ===== Forever Gear Database =====
fg_items = read(os.path.join(FGDB, "Data/Items.lua"))
fg_name, fg_pattern = {}, {}
for line in fg_items.splitlines():
    m = re.match(r'\s*\{\s*(\d+),\s*"((?:[^"\\]|\\.)*)",\s*(\d+)', line)
    if not m:
        continue
    iid = int(m[1]); fg_name[iid] = (m[2].replace('\\"', '"'), int(m[3]))
    c = re.search(r'"crafted",\s*"[^"]*",\s*\d+,\s*(\d+)\s*\}', line)
    if c and int(c[1]) > 0:
        fg_pattern[iid] = int(c[1])
fg_vend = {}
for m in re.finditer(r'\[(\d+)\]\s*=\s*\{\s*"((?:[^"\\]|\\.)*)",\s*(\d+),\s*"(\w+)",\s*(\d+),\s*(\d+),\s*(\d+),\s*"((?:[^"\\]|\\.)*)"', read(os.path.join(FGDB, "Data/Vendors.lua"))):
    fg_vend[int(m[1])] = dict(where=m[2], more=int(m[3]), kind=m[4], copper=int(m[7]), other=m[8])
for sp, s in spells.items():
    if sp not in recipe_of and s["made"] in fg_pattern:
        recipe_of[sp] = fg_pattern[s["made"]]

# ===== CMaNGOS Classic-DB =====
src = read("GoldFarmCalc-tests/tools/fullloot.py")
exec(src[src.index("def columns"):src.index("text = open")])
text = read(SQL)
def table(name):
    cols = columns(text, name)
    return [dict(zip(cols, r)) for r in rows(text, name)]

items = {int(r["entry"]): r for r in table("item_template")}
ctpl = {int(r["Entry"]): r for r in table("creature_template")}
vend_rows = defaultdict(list)  # item -> [(creature, maxcount)]
vtpl = defaultdict(list)
for r in table("npc_vendor_template"): vtpl[int(r["entry"])].append(r)
for r in table("npc_vendor"): vend_rows[int(r["item"])].append((int(r["entry"]), int(r["maxcount"])))
for cid, c in ctpl.items():
    t = int(c.get("VendorTemplateId") or 0)
    for r in vtpl.get(t, []): vend_rows[int(r["item"])].append((cid, int(r["maxcount"])))

# ===== RouteLite NPCs and zones =====
npcs = {}
for m in re.finditer(r'^t\[(\d+)\]=(\{.*\})$', read("RouteLite/Data/Npcs.lua"), re.M):
    body = m[2]
    nm = re.match(r'\{"((?:[^"\\]|\\.)*)",\{\[(\d+)\]="(\d+) (\d+)', body) or re.match(r'\{\[1\]="((?:[^"\\]|\\.)*)",\[2\]=\{\[(\d+)\]="(\d+) (\d+)', body)
    fr = re.search(r',"(A|H|AH)"', body) or re.search(r'\[4\]="(A|H|AH)"', body)
    if nm:
        npcs[int(m[1])] = (nm[1], int(nm[2]), int(nm[3]) / 100, int(nm[4]) / 100, fr[1] if fr else "AH")
area_map = {int(a): int(b) for a, b in re.findall(r"^t\[(\d+)\]=(\d+)$", read("RouteLite/Data/Zones.lua"), re.M)}

def npc_where(cid):
    n = npcs.get(cid)
    if not n: return None
    return n[0], area_map.get(n[1], 0), n[2], n[3], n[4]

# ===== colours of Forever recipes: AtlasLoot gives only the skill they are learned at =====
offs = defaultdict(list)
for s in spells.values():
    if s["yellow"] > s["orange"] and s["grey"] > s["yellow"]:
        offs[(s["prof"], min(5, s["orange"] // 50))].append((s["yellow"] - s["orange"], s["grey"] - s["orange"]))
        offs[(0, min(5, s["orange"] // 50))].append((s["yellow"] - s["orange"], s["grey"] - s["orange"]))
for s in spells.values():
    s["est"] = 0
    if not (s["yellow"] >= s["orange"] and s["grey"] > s["yellow"]):
        o = offs.get((s["prof"], min(5, s["orange"] // 50))) or offs[(0, min(5, s["orange"] // 50))]
        s["yellow"] = s["orange"] + int(statistics.median(x[0] for x in o))
        s["grey"] = s["orange"] + int(statistics.median(x[1] for x in o))
        s["est"] = 1
    if s["yellow"] < s["orange"]: s["yellow"] = s["orange"]

# ===== items: names, vendor buy price (unlimited vendors), sell price, quality =====
need = set()
for sp, s in spells.items():
    if s["made"]: need.add(s["made"])
    for i, _ in s["reag"]: need.add(i)
    if sp in recipe_of: need.add(recipe_of[sp])
BOOKS = {16083: "fishing", 16084: "firstaid", 16072: "cooking"}  # Expert Fishing, Expert First Aid, Expert Cookbook
need |= set(BOOKS)

def vendor_buy(iid):
    """copper for one from a vendor that never runs out, or 0"""
    it = items.get(iid)
    if it and any(mc == 0 for _, mc in vend_rows.get(iid, [])):
        return int(int(it["BuyPrice"]) / max(1, int(it["BuyCount"])))
    v = fg_vend.get(iid)
    if v and v["kind"] == "gold" and v["copper"] > 0 and not v["other"]:
        return v["copper"]
    return 0

ritem = {}
for iid in sorted(need):
    it = items.get(iid)
    name, q = (it["name"], int(it["Quality"])) if it else fg_name.get(iid, (None, 1))
    if iid in fg_name and not it: name, q = fg_name[iid]
    if not name: continue
    ritem[iid] = (name, vendor_buy(iid), int(it["SellPrice"]) if it else 0, q)

# ===== where a pattern comes from =====
def pattern_sources(iid):
    """every vendor of a pattern: ("v", vendor, place or "", uiMap, x, y, copper, 1 when limited, friendly to)"""
    out = []
    v = fg_vend.get(iid)
    if v and v["kind"] == "gold":
        nm, place = (v["where"].split(", ", 1) + [""])[:2]
        unlimited = any(mc == 0 for _, mc in vend_rows.get(iid, []))
        out.append(("v", nm, place, 0, 0, 0, v["copper"], 0 if unlimited else 1, "AH"))
    it = items.get(iid)
    for cid, mc in vend_rows.get(iid, []):
        w = npc_where(cid)
        if w and not any(o[1] == w[0] for o in out):
            out.append(("v", w[0], "", w[1], w[2], w[3], int(it["BuyPrice"]) if it else 0, 1 if mc > 0 else 0, w[4]))
    rep = 1 if it and int(it["RequiredReputationFaction"] or 0) > 0 else 0
    return [o + (rep,) for o in out[:4]]

# ===== trainers that teach Artisan: RouteLite's NPCs titled "Artisan Tailor" and so on =====
TITLE = {"Artisan Alchemist": 171, "Artisan Blacksmith": 164, "Artisan Enchanter": 333, "Artisan Engineer": 202,
         "Artisan Leatherworker": 165, "Artisan Tailor": 197}
artisan = defaultdict(list)
for m in re.finditer(r'^t\[(\d+)\]=(\{.*\})$', read("RouteLite/Data/Npcs.lua"), re.M):
    for title, line in TITLE.items():
        if '"%s"' % title in m[2]:
            w = npc_where(int(m[1]))
            if w and w[1]: artisan[line].append((w[0], w[1], w[2], w[3], w[4]))
books = {}
for iid, key in BOOKS.items():
    out = []
    for cid, mc in vend_rows.get(iid, []):
        w = npc_where(cid)
        if w and w[1]: out.append((w[0], w[1], w[2], w[3], w[4]))
    books[key] = (iid, sorted(set(out))[:6])

# ===== fishing: each zone's level and catch =====
base = {int(r["entry"]): int(r["skill"]) for r in table("skill_fishing_base_level")}
fl = defaultdict(list)
for r in table("fishing_loot_template"): fl[int(r["entry"])].append(r)
rl = defaultdict(list)
for r in table("reference_loot_template"): rl[int(r["entry"])].append(r)
def resolve(rowsx, mult, out, depth=0):
    groups = defaultdict(list)
    for r in rowsx:
        if int(r["condition_id"]) != 0: continue
        groups[int(r["groupid"])].append(r)
    for g, rs in groups.items():
        if g == 0:
            for r in rs:
                ch = float(r["ChanceOrQuestChance"]) / 100
                if ch <= 0: continue
                add(r, ch * mult, out, depth)
        else:
            fixed = sum(max(0, float(r["ChanceOrQuestChance"])) for r in rs) / 100
            eq = [r for r in rs if float(r["ChanceOrQuestChance"]) == 0]
            rest = max(0, 1 - fixed) / len(eq) if eq else 0
            for r in rs:
                ch = float(r["ChanceOrQuestChance"]) / 100 or rest
                if ch > 0: add(r, ch * mult, out, depth)
def add(r, ch, out, depth):
    mc = int(r["mincountOrRef"])
    if mc < 0:
        if depth < 3: resolve(rl.get(-mc, []), ch * max(1, int(r["maxcount"])), out, depth + 1)
    else:
        out[int(r["item"])] += ch * (mc + int(r["maxcount"])) / 2
fishing = {}
for area, sk in sorted(base.items()):
    m = area_map.get(area)
    if not m: continue
    out = defaultdict(float)
    resolve(fl.get(area, []), 1, out)
    if not out: continue
    keep = sorted(out.items(), key=lambda kv: -kv[1])[:8]
    # one line per map: the zone's own area (the lowest id) wins
    if m in fishing and fishing[m][0] < area: continue
    fishing[m] = (area, sk, keep)
for _, (_, _, keep) in fishing.items():
    for iid, _ in keep:
        if iid not in ritem:
            it = items.get(iid)
            if it: ritem[iid] = (it["name"], vendor_buy(iid), int(it["SellPrice"]), int(it["Quality"]))

# ===== write =====
def q(s): return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'
L = []
w = L.append
w("-- Gold Farm & Calculator data, professions: every Forever recipe of the crafting professions, the prices vendors ask for")
w("-- reagents, pattern sources, Artisan trainers and the fishing level and catch of each zone. Built by")
w("-- GoldFarmCalc-tests/tools/professions.py from AtlasLoot Forever 1.60.1 (GPLv2 or later), Forever Gear Database (MIT),")
w("-- the CMaNGOS Classic-DB (GPLv3) and QuestieDB (GPLv3): see Data/CREDITS.txt. Generated file: do not edit by hand.")
w("local _, GF = ...")
w("GF.DATA = GF.DATA or {}")
w("-- { key, the game's name, skill line }")
w("GF.DATA.PROF = {")
for p in ORDER:
    k, n, line = PROFS[p]
    w("  {%s,%s,%d}," % (q(k), q(n), line))
w("}")
w("-- [spell] = { profession (index in PROF), made item, how many, orange, yellow, grey, \"reagent:count,...\", pattern item or 0,")
w("--             1 when yellow and grey are estimates (Forever recipes: AtlasLoot gives only the skill to learn them),")
w("--             the specialization it needs or nil }")
w("GF.DATA.RECIPE = {")
pidx = {p: i + 1 for i, p in enumerate(ORDER)}
for sp in sorted(spells):
    s = spells[sp]
    w("  [%d]={%d,%d,%d,%d,%d,%d,%s,%d,%d%s}," % (sp, pidx[s["prof"]], s["made"] or 0, s["n"], s["orange"], s["yellow"], s["grey"],
        q(",".join("%d:%d" % rc for rc in s["reag"])), recipe_of.get(sp, 0), s["est"], ("," + q(spec_of[sp])) if sp in spec_of else ""))
w("}")
w("-- [item] = { name, copper a vendor asks for one (vendors that never run out; 0: none), vendor pays, quality }")
w("GF.DATA.RITEM = {")
for iid in sorted(ritem):
    n, b, sp_, qq = ritem[iid]
    w("  [%d]={%s,%d,%d,%d}," % (iid, q(n), b, sp_, qq))
w("}")
w("-- [pattern] = { { \"v\", vendor, place (Forever data) or \"\", uiMap, x, y, copper, 1 when limited, friendly to,")
w("--                 1 when it needs a reputation }, ... }")
w("GF.DATA.RPATTERN = {")
for iid in sorted(set(recipe_of.values())):
    ps = pattern_sources(iid)
    if ps:
        w("  [%d]={%s}," % (iid, ",".join("{%s,%s,%s,%d,%s,%s,%d,%d,%s,%d}" % (q(p[0]), q(p[1]), q(p[2]), p[3], p[4], p[5], p[6], p[7], q(p[8]), p[9]) for p in ps)))
w("}")
w("-- [skill line] = { { trainer, uiMap, x, y, friendly to }, ... }: who teaches Artisan")
w("GF.DATA.ARTISAN = {")
for line in sorted(artisan):
    w("  [%d]={%s}," % (line, ",".join("{%s,%d,%s,%s,%s}" % (q(a[0]), a[1], a[2], a[3], q(a[4])) for a in sorted(set(artisan[line]))[:8])))
w("}")
w("-- [key] = { book item, { { vendor, uiMap, x, y, friendly to }, ... } }: the Expert books of the secondary professions")
w("GF.DATA.EXPERTBOOK = {")
for k, (iid, vs) in sorted(books.items()):
    w("  %s={%d,{%s}}," % (k, iid, ",".join("{%s,%d,%s,%s,%s}" % (q(a[0]), a[1], a[2], a[3], q(a[4])) for a in vs)))
w("}")
w("-- [uiMap] = { area, fishing base skill (catch chance = skill - base + 5 %%, none lost from base + 95), \"item:per catch x1000,...\" }")
w("GF.DATA.FISHZONE = {")
for m in sorted(fishing):
    area, sk, keep = fishing[m]
    w("  [%d]={%d,%d,%s}," % (m, area, sk, q(",".join("%d:%d" % (i, max(1, round(c * 1000))) for i, c in keep))))
w("}")
open(DST, "w", encoding="utf-8").write("\n".join(L) + "\n")
print("specialization", len(spec_of), "recipes", len(spells), "estimated", sum(s["est"] for s in spells.values()), "patterns", len(set(recipe_of.values())),
      "items", len(ritem), "artisan lines", len(artisan), "fishing zones", len(fishing), "bytes", os.path.getsize(DST))
