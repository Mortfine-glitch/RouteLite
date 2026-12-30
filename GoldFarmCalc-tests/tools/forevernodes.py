"""Rebuilds GoldFarmCalc/Data/Nodes.lua and Data/Fish.lua's spots from what players recorded on WoW Forever (1.13.0).

  python3 -I GoldFarmCalc-tests/tools/forevernodes.py path/to/polestar
Run from the repository root. Source: Polestar (https://github.com/fitzforge/polestar, GPL-3.0),
tools/lib/professions/gathering/gathering-nodes.json: every herb, ore and pool spot per zone, the chance each is up and
what one node gave players. Its spots merge the MIT node table of Forever Nodes / GatherLite with recorded gathers.
Read as data, nothing of it is run. The node types (skill, item) and rare gems too scarce to be in the recordings stay
those of the file being replaced (nodes.py, fish.py). Running it twice gives the same files."""
import json, math, re, subprocess, sys

src = sys.argv[1]
G = json.load(open(src + "/tools/lib/professions/gathering/gathering-nodes.json", encoding="utf-8"))
commit = subprocess.run(["git", "-C", src, "rev-parse", "--short=10", "HEAD"], capture_output=True, text=True).stdout.strip() or "?"
NODES, FISH = "GoldFarmCalc/Data/Nodes.lua", "GoldFarmCalc/Data/Fish.lua"
SKIP = {"1414", "1415", "1453", "1454", "1455", "1456", "1457", "1458", "1459"}   # continents, cities, battlegrounds
JOIN = 12      # yards: nodes closer than this are one stop

# Classic (Era) map edges in yards, from Polestar's MapFrames.lua
era = {}
for m in re.finditer(r"\[(\d+)\] = \{ c = \d+, left = ([-\d.]+), right = ([-\d.]+), top = ([-\d.]+), bottom = ([-\d.]+) \}",
                     open(src + "/addon/Polestar_Guides/MapFrames.lua").read()):
    era[m.group(1)] = tuple(float(v) for v in m.groups()[1:])
# Forever redrew these three zone maps, so the same place has other map coordinates. Edges fitted from the spots of the
# Classic-DB placed with QuestieDB's Forever edition (hundreds of matches a zone, median error under 4 yards).
FOREVER = {"1412": (2478.6, -3672.5, 266.0, -3834.3), "1423": (-2256.9, -6556.0, 3690.0, 828.7),
           "1433": (-1680.2, -3850.5, -8572.5, -10023.5)}

# new on Forever: name -> (kind, skill, item)
NEW = [("Poor Copper Vein", "m", 1, 2770), ("Heavy Thorium Vein", "m", 300, 248815), ("Chunk of Amber", "m", 1, 2770),
       ("Large Chunk of Amber", "m", 1, 2770), ("Wilted Peacebloom", "h", 1, 2447), ("Stunted Silverleaf", "h", 1, 765),
       ("Demonsage", "h", 300, 248821), ("Marefoil", "h", 300, 248823)]
# not in the recordings yet: Herb Forever's Loot.lua (GPL-3.0, players' counts on Wowhead's Forever pages)
EXTRA = {"Demonsage": {13465: 1.88, 248821: 1.76, 249274: .13, 248822: .07},
         "Marefoil": {13463: 1.86, 248823: 1.78, 249274: .12, 248822: .07}}

# The recordings say what ONE mine of a vein gives (about one ore), but a vein is mined several times before it is gone.
# Ore a whole vein gives (1.13.1), approximate: 2 to 3 for the usual veins and a bit more for the rich ones, as players
# say; Incendicite from the gather counts of Gathering Guide Forever's NodeYields.lua (GPL-3.0). A poor vein is one mine.
# How often the amber chunks of Teldrassil (copper) can be mined is not known: counted like a usual vein.
VEIN, VEINS = 2.5, {"Rich Thorium Vein": 3, "Heavy Thorium Vein": 3, "Incendicite Mineral Vein": 1.65, "Poor Copper Vein": None}

# Blizzard's hotfix of 17 December 2026 doubled the herbs a node gives, except scarce ones and those of one zone, and put
# a bonus Black Lotus in 1-3% of nine high herbs. The recordings are from before it (they average the old 2), so the herbs
# are doubled here. Take this out when Polestar's herbs average about 4. Which herbs are left out is an assumption.
SAME = {"Black Lotus", "Demonsage", "Marefoil"}
LOTUS = {"Gromsblood", "Golden Sansam", "Dreamfoil", "Mountain Silversage", "Plaguebloom", "Icecap", "Black Lotus", "Demonsage", "Marefoil"}
SWIFT = 2452     # Swiftthistle, a herb found in others

old = open(NODES, encoding="utf-8").read()
types = [[a, b, int(c), int(d), float(e), f] for a, b, c, d, e, f in
         re.findall(r'^  \{"([^"]+)","(\w)",(\d+),(\d+),([\d.]+),"([^"]*)"\},', old, re.M)]
have = {t[0] for t in types}
types += [[n, k, s, i, 1.0, ""] for n, k, s, i in NEW if n not in have]
for t in types:
    base = t[0].replace("Ooze Covered Thorium", "Small Thorium").replace("Ooze Covered ", "")
    y = G["yields"].get(t[0]) or G["yields"].get(base)
    got = {int(k): v for k, v in y["items"].items()} if y else EXTRA.get(t[0])
    if not got: continue                       # nobody recorded one: stays as it was
    for it, n in re.findall(r"(\d+):(\d+)", t[5]):
        if int(n) <= 20 and int(it) not in got: got[int(it)] = int(n) / 1000     # gems rarer than the recordings list
    if t[1] == "h":
        if t[0] not in SAME:
            assert got[t[3]] < 3, t[0] + ": already doubled in the recordings"
            for it in (t[3], SWIFT):
                if it in got: got[it] *= 2
        if t[0] == "Black Lotus": got[13468] = 1.02
        elif t[0] in LOTUS: got[13468] = .02
    t[4] = got[t[3]]
    if t[1] == "m": t[4] = VEINS.get(t[0].replace("Ooze Covered ", ""), VEIN) or t[4]
    t[5] = ",".join("%d:%d" % (i, round(n * 1000)) for i, n in sorted(got.items(), key=lambda kv: -kv[1]))
TID = {t[0]: i + 1 for i, t in enumerate(types)}

fold = open(FISH, encoding="utf-8").read()
ftypes = re.findall(r'^  \{"([^"]+)",\d+,', fold, re.M)
fzone, fcount = {}, {}
for mp, raw in re.findall(r'\[(\d+)\] = "([^"]*)"', fold):
    for q in raw.split(";"):
        for t in q.split(",")[3].split("."):
            n = ftypes[int(t) - 1]
            for d, k in ((fzone, (mp, n)), (fcount, n)):
                d.setdefault(k, {}); d[k][int(t)] = d[k].get(int(t), 0) + 1
def pool(mp, name):    # a pool gives by the zone's level: the type it had in this zone, else its usual one
    if name == "School of Fish": return None    # a leftover object: its loot is a placeholder (Peacebloom)
    c = fzone.get((mp, name)) or fcount.get(name)
    return max(sorted(c), key=lambda t: c[t]) if c else (ftypes.index(name) + 1 if name in ftypes else None)

def size(mp):
    f = FOREVER.get(mp) or era.get(mp)
    return (abs(f[1] - f[0]), abs(f[3] - f[2])) if f else None

def spots(mp, want):
    z = G["maps"][mp]
    w, h = size(mp) or (3000, 2000)
    out = []
    for name in sorted(z["kinds"]):
        t = want(name)
        if not t: continue
        for p in z["kinds"][name]["pts"].split():
            x, y, u = (float(v) for v in p.split(","))
            if mp in FOREVER:
                e, f = era[mp], FOREVER[mp]
                x = (e[0] + (e[1] - e[0]) * x / 100 - f[0]) / (f[1] - f[0]) * 100
                y = (e[2] + (e[3] - e[2]) * y / 100 - f[2]) / (f[3] - f[2]) * 100
            if 0 <= x <= 100 and 0 <= y <= 100: out.append((-u, x, y, t))
    stops = []
    for u, x, y, t in sorted(out):             # the likeliest first: it gives the stop its place
        near = [s for s in stops if math.hypot((s[0] - x) / 100 * w, (s[1] - y) / 100 * h) < JOIN]
        if near:
            s = min(near, key=lambda s: math.hypot((s[0] - x) / 100 * w, (s[1] - y) / 100 * h))
        else:
            s = (x, y, {}); stops.append(s)
        s[2][t] = min(1.0, s[2].get(t, 0) - u)
    res = []
    for x, y, ts in sorted(stops, key=lambda s: (s[0], s[1])):
        ks = sorted(ts, key=lambda t: (-ts[t], t))
        res.append("%d,%d,%s,%s" % (round(x * 100), round(y * 100), ".".join(str(max(1, round(ts[k] * 1000))) for k in ks), ".".join(map(str, ks))))
    return res

maps = sorted((m for m in G["maps"] if m not in SKIP), key=int)
FMT = ['"x,y,up,types;..." with x and y in map percent',
       "-- x100, the node types a spot can be (index into %s, joined by '.', likeliest first) and the chance each is up",
       "-- (x1000, joined by '.', same order)."]
out = ["-- Gold Farm & Calculator data, herb and ore spots per zone (uiMapID): " + FMT[0], FMT[1] % "NODETYPE",
       FMT[2] + " Spots and yields as players recorded them on WoW Forever: Polestar",
       "-- (github.com/fitzforge/polestar, commit " + commit + ", GPLv3; its spots hold Forever Nodes' and GatherLite's, MIT). Built by",
       "-- GoldFarmCalc-tests/tools/forevernodes.py, see Data/CREDITS.txt. Generated file: do not edit by hand.",
       "local _, GF = ...", "GF.DATA = GF.DATA or {}", 'GF.DATA.NODEBUILT = "%s"' % commit,
       "-- { name, kind (h herb, m ore), skill, item, how many a node, \"item:count a node x1000,...\" (all it gives) }", "GF.DATA.NODETYPE = {"]
out += ['  {"%s","%s",%d,%d,%s,"%s"},' % (t[0], t[1], t[2], t[3], ("%.2f" % t[4]).rstrip("0").rstrip("."), t[5]) for t in types]
out += ["}", "-- each zone's size in yards (width, height); Forever's own zones are measured in game", "GF.DATA.ZONEYARDS = {"]
out += ["  [%s] = { %d, %d }," % (m, round(size(m)[0]), round(size(m)[1])) for m in maps if size(m)]
out += ["}", "GF.DATA.NODES = {"]
n = 0
for m in maps:
    s = spots(m, TID.get)
    n += len(s)
    if s: out.append('  [%s] = "%s",' % (m, ";".join(s)))
open(NODES, "w", encoding="utf-8").write("\n".join(out + ["}", ""]))

head = fold[fold.index("local _, GF"):fold.index("GF.DATA.FISH = {")]
fl = ["-- Gold Farm & Calculator data, fishing pool spots per zone (uiMapID), written like Nodes.lua with types from FISHTYPE.",
      "-- Spots as recorded on WoW Forever: Polestar (github.com/fitzforge/polestar, commit " + commit + ", GPLv3; its spots hold Forever",
      "-- Nodes' and GatherLite's, MIT). What a catch gives is still Classic's: CMaNGOS Classic-DB (GPLv3) and VMaNGOS (GPLv2 or",
      "-- later). Built by GoldFarmCalc-tests/tools/fish.py, then forevernodes.py, see Data/CREDITS.txt. Generated: do not edit."]
f = 0
rows = []
for m in maps:
    s = spots(m, lambda name: pool(m, name))
    f += len(s)
    if s: rows.append('  [%s] = "%s",' % (m, ";".join(s)))
open(FISH, "w", encoding="utf-8").write("\n".join(fl) + "\n" + head + "GF.DATA.FISH = {\n" + "\n".join(rows) + "\n}\n")
print(n, "herb and ore stops,", f, "pool stops,", len(maps), "zones")
print("left out, nothing known of what they give:", sorted({k for m in maps for k in G["maps"][m]["kinds"] if k not in TID and not pool(m, k)}))
