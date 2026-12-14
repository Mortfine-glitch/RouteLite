"""Builds RouteLite/Data/ForeverPlaces.lua from DonData (WoW-Forever-Addons/dondata), read as text, never run:
  rares     Data/Rares.lua: Forever's rare mobs with level, rank, respawn, places and best loot. Data from ForeverDB.net
            (https://foreverdb.net) and CMaNGOS classic-db, GPLv3 with ForeverDB's attribution term (credit line on top).
  services  Data/Services.lua: inns, auction houses, flight masters, banks, repair, food, reagents, ammunition, stable
            masters and profession trainers on Forever's zone maps (DonData; sources: its players' recordings,
            ForeverDB.net GPLv3, CMaNGOS classic-db GPLv3, positions via All The Things MIT).
usage: python3 -I foreverplaces.py <DonData folder> <RouteLite dir>"""
import os, re, subprocess, sys

dd, dst = sys.argv[1], sys.argv[2]


def read(name):
    return open(os.path.join(dd, "Data", name), encoding="utf-8").read()


def lua_str(s):
    s = s.encode("ascii", "replace").decode("ascii")
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


commit = subprocess.run(["git", "-C", dd, "rev-parse", "--short=10", "HEAD"], capture_output=True, text=True).stdout.strip() or "?"

src = read("Rares.lua")
credit = src.splitlines()[0]
assert "ForeverDB.net" in credit
rares = []
for m in re.finditer(r'^\[(\d+)\]="(.*)",?$', src, re.M):
    f = m.group(2).split("|")
    if len(f) != 11:
        continue
    name, lvl, _, rank, _, rmin, rmax, new, _, places, loot = f
    places = " ".join(p for p in places.split(" ") if re.match(r"^\d+:[0-9a-z]+$", p) and len(p.split(":")[1]) % 4 == 0)
    if not places:
        continue
    best = []
    for it in loot.split("~"):
        p = it.split(",", 4)
        if len(p) == 5 and p[1].isdigit() and int(p[1]) >= 2:
            best.append((p[4], int(p[1]), p[2]))
        if len(best) == 3:
            break
    lo, _, hi = lvl.partition("-")
    rares.append((int(m.group(1)), name, int(lo or 0), int(hi or lo or 0), 1 if rank == "2" else 0,
                  int(rmin or 0), int(rmax or 0), 1 if new == "n" else 0, places, best))

KINDS = {"i": "inn", "a": "auction", "f": "flight", "b": "bank", "r": "repair", "d": "food", "g": "reagent",
         "m": "ammo", "s": "stable", "p": "profession"}
serv = {}
for m in re.finditer(r"^\s*\[(\d+)\] = \{(.*)\},?$", read("Services.lua"), re.M):
    rows = []
    for e in re.finditer(r'\{ "([a-z])", ([\d.]+), ([\d.]+), "([AHN])"(?:, "((?:[^"\\]|\\.)*)")?(?:, "[A-Z]+")? \}', m.group(2)):
        k = e.group(1)
        if k not in KINDS:
            continue
        who = ""
        if e.group(5):
            first = e.group(5).split(";")[0].split("^")
            who = first[0] + ("^" + first[1] if len(first) > 1 and first[1] else "")
        rows.append((k, float(e.group(2)), float(e.group(3)), e.group(4), who))
    if rows:
        serv[int(m.group(1))] = rows

lines = [
    credit,
    "-- RouteLite: Forever rares and services, built by tools/foreverplaces.py from DonData (github.com/WoW-Forever-Addons/",
    "-- dondata, commit %s). Generated file: do not edit by hand. See CREDITS.txt." % commit,
    "--   rares [npc] = { name, min level, max level, elite (1), respawn min s, respawn max s, new in Forever (1),",
    "--         places \"uiMap:xxyy...\" (x, y in tenths of a percent, base 36), { {item name, quality, chance %}, ... } }",
    "--         Data from ForeverDB.net (https://foreverdb.net) and CMaNGOS classic-db, GPLv3 with ForeverDB's attribution term.",
    "--   serv [uiMap] = { { kind letter, x, y, side A/H/N, \"name^title\" }, ... }  i inn, a auction, f flight, b bank,",
    "--         r repair, d food, g reagents, m ammo, s stable, p profession trainer (DonData Services)",
    "local _, RL = ...", "RL.DATA = RL.DATA or {}",
    "RL.DATA.FPLACES = { built = %s, rares = {}, serv = {} }" % lua_str(commit),
    "do local t = RL.DATA.FPLACES.rares",
]
for r in rares:
    loot = ",".join("{%s,%d,%s}" % (lua_str(n), q, c) for n, q, c in r[9])
    lines.append("t[%d]={%s,%d,%d,%d,%d,%d,%d,%s,{%s}}" % (r[0], lua_str(r[1]), r[2], r[3], r[4], r[5], r[6], r[7], lua_str(r[8]), loot))
lines.append("end")
lines.append("do local t = RL.DATA.FPLACES.serv")
for mp in sorted(serv):
    lines.append("t[%d]={%s}" % (mp, ",".join('{"%s",%g,%g,"%s",%s}' % (k, x, y, s, lua_str(w)) for k, x, y, s, w in serv[mp])))
lines.append("end")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "ForeverPlaces.lua"), "w", encoding="ascii").write(text)
print("ForeverPlaces.lua: %d rares, %d maps with services (%d places), %d bytes" % (
    len(rares), len(serv), sum(len(v) for v in serv.values()), len(text)))
