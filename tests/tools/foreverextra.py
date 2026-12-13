"""Builds RouteLite/Data/ForeverExtra.lua from DonData (WoW-Forever-Addons/dondata), read as text, never run:
  drops   Data/Quest_Rates.lua: drop rates of quest items measured on WoW Forever. Data from ForeverDB.net
          (https://foreverdb.net), GPLv3 with ForeverDB's attribution term (keep the credit line on top of the file).
  starts  Data/Item_Starts.lua: quests that start from an item or an object, and who drops the item (DonData, MIT;
          built from All The Things (MIT), CMaNGOS classic-db (GPLv3) and ForeverDB (GPLv3)).
  hints   Data/Quest_Hints.lua: hand-written hints for quests whose way is hard to see (DonData, MIT). English only.
usage: python3 -I foreverextra.py <DonData folder> <RouteLite dir>"""
import os, re, subprocess, sys

dd, dst = sys.argv[1], sys.argv[2]


def read(name):
    return open(os.path.join(dd, "Data", name), encoding="utf-8").read()


def lua_str(s):
    s = s.encode("ascii", "replace").decode("ascii")
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


try:
    commit = subprocess.run(["git", "-C", dd, "rev-parse", "--short=10", "HEAD"], capture_output=True, text=True).stdout.strip() or "?"
except OSError:
    commit = "?"

rates_src = read("Quest_Rates.lua")
credit = rates_src.splitlines()[0]
assert "ForeverDB.net" in credit
drops = {}
for m in re.finditer(r'^\[(\d+)\]="([n\d:;]+)"', rates_src, re.M):
    drops[int(m.group(1))] = m.group(2).replace("n", "")

starts = {}
for line in read("Item_Starts.lua").splitlines():
    m = re.match(r'^\[(\d+)\]=\{"([io])",(\d+),"((?:[^"\\]|\\.)*)"(.*)\},?$', line)
    if not m:
        continue
    q, kind, sid, name, rest = int(m.group(1)), m.group(2), int(m.group(3)), m.group(4), m.group(5)
    row = {"kind": kind, "id": sid, "name": name}
    d = re.search(r"drops=\{(.*?)\}\}", rest)
    if d:
        row["drops"] = []
        for e in re.finditer(r'\{(\d+),(\d+),(\d+),\d+,\d+,"((?:[^"\\]|\\.)*)"\}', d.group(1) + "}"):
            row["drops"].append((int(e.group(1)), int(e.group(2)), int(e.group(3)), e.group(4)))
    w = re.search(r"world=\{(\d+),(\d+)\}", rest)
    if w:
        row["world"] = (int(w.group(1)), int(w.group(2)))
    o = re.search(r"objects=\{(.*?)\}", rest)
    if o:
        row["objects"] = re.findall(r'"((?:[^"\\]|\\.)*)"', o.group(1))
    starts[q] = row

hints = {}
for m in re.finditer(r'^\[(\d+)\]=\{enUS="((?:[^"\\]|\\.)*)"', read("Quest_Hints.lua"), re.M):
    hints[int(m.group(1))] = m.group(2)

lines = [
    credit,
    "-- RouteLite: Forever extras, built by tools/foreverextra.py from DonData (github.com/WoW-Forever-Addons/dondata,",
    "-- commit %s). Generated file: do not edit by hand. See CREDITS.txt." % commit,
    "--   drops  [item] = \"npc:chance in 1/100 %:corpses;...\" likeliest first: quest item drop rates measured on WoW",
    "--          Forever. Data from ForeverDB.net (https://foreverdb.net), GPLv3 with ForeverDB's attribution term.",
    "--   starts [quest] = { kind \"i\" item / \"o\" object, id, name, drops = { {npc, min level, max level, name} },",
    "--          world = { min, max } (a world drop), objects = { chest names } }  (DonData Item_Starts: All The Things",
    "--          MIT, CMaNGOS classic-db GPLv3, ForeverDB GPLv3)",
    "--   hints  [quest] = text, hand-written hints for quests whose way is hard to see (DonData, MIT)",
    "local _, RL = ...", "RL.DATA = RL.DATA or {}",
    "RL.DATA.FEXTRA = { built = %s, drops = {}, starts = {}, hints = {} }" % lua_str(commit),
    "do local t = RL.DATA.FEXTRA.drops",
]
for i in sorted(drops):
    lines.append('t[%d]="%s"' % (i, drops[i]))
lines.append("end")
lines.append("do local t = RL.DATA.FEXTRA.starts")
for q in sorted(starts):
    r = starts[q]
    parts = ['"%s",%d,%s' % (r["kind"], r["id"], lua_str(r["name"]))]
    if r.get("drops"):
        parts.append("drops={%s}" % ",".join("{%d,%d,%d,%s}" % (a, b, c, lua_str(n)) for a, b, c, n in r["drops"]))
    if r.get("world"):
        parts.append("world={%d,%d}" % r["world"])
    if r.get("objects"):
        parts.append("objects={%s}" % ",".join(lua_str(n) for n in r["objects"]))
    lines.append("t[%d]={%s}" % (q, ",".join(parts)))
lines.append("end")
lines.append("do local t = RL.DATA.FEXTRA.hints")
for q in sorted(hints):
    lines.append("t[%d]=%s" % (q, lua_str(hints[q])))
lines.append("end")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "ForeverExtra.lua"), "w", encoding="ascii").write(text)
print("ForeverExtra.lua: %d drop rates, %d item/object starts (%d items, %d objects), %d hints, %d bytes" % (
    len(drops), len(starts), sum(1 for r in starts.values() if r["kind"] == "i"),
    sum(1 for r in starts.values() if r["kind"] == "o"), len(hints), len(text)))
