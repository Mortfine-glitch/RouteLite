"""Builds RouteLite/Data/Forever.lua from DonData (WoW-Forever-Addons/dondata). RouteLite lists Classic + Forever quests:
  always  quests to leave out always: duplicates (Forever gave the quest a new ID: same name, same giver), quests
          players reported their giver never offers, unfinished <NYI> quests and other versions' quests
  strict  every other Classic quest Forever's data does not have (left out only with the "strict" switch)
  givers  quest givers Forever changed
  new     Forever quests the Classic data lacks, when their giver is known
Sources, read as text and never run:
  Data/ATT_Quests.lua    All The Things' Forever quest data (MIT), via DonData
  Data/Extra_Quests.lua  quests ATT lacks, and quests players reported a giver never offers (GPLv3), via DonData
usage: python3 -I foreverquests.py <DonData folder> <RouteLite dir>"""
import os, re, sys

dd, dst = sys.argv[1], sys.argv[2]
att_src = open(os.path.join(dd, "Data", "ATT_Quests.lua"), encoding="utf-8").read()
ext_src = open(os.path.join(dd, "Data", "Extra_Quests.lua"), encoding="utf-8").read()
rl_quests = open(os.path.join(dst, "Data", "Quests.lua"), encoding="utf-8").read()
rl_npcs = open(os.path.join(dst, "Data", "Npcs.lua"), encoding="utf-8").read()


def section(src, start, end):
    return src[src.index(start):src.index(end)]


def fields(body):
    out, depth, cur = [], 0, ""
    for ch in body:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        if ch == "," and depth == 0:
            out.append(cur); cur = ""
        else:
            cur += ch
    out.append(cur)
    return out


att = {}
for m in re.finditer(r"^\[(\d+)\]=\{(.*)\},?$", section(att_src, "ns.ATT_QUESTS = {", "ns.ATT_OBJECTIVES"), re.M):
    att[int(m.group(1))] = fields(m.group(2))
extra = set(int(x) for x in re.findall(r"^\[(\d+)\]=\{", section(ext_src, "ns.EXTRA_QUESTS = {", "ns.EXTRA_OBJECTIVES"), re.M))
not_here = set(int(x) for x in re.findall(r"\[(\d+)\]=true", section(ext_src, "ns.EXTRA_NOT_HERE = {", "ns.EXTRA_NOT_HERE_COUNT")))
commit = re.search(r'commit = "([0-9a-f]+)"', att_src)
commit = commit.group(1) if commit else "?"

rl = {}
for m in re.finditer(r'^t\[(\d+)\]=\{\[1\]="(?:[^"\\]|\\.)*",\[2\]=\{\{([\d,]*)\}', rl_quests, re.M):
    rl[int(m.group(1))] = set(int(x) for x in m.group(2).split(",") if x)
rl_all = set(int(x) for x in re.findall(r"^t\[(\d+)\]=", rl_quests, re.M))
npcs_known = set(int(x) for x in re.findall(r"^t\[(\d+)\]=", rl_npcs, re.M))

forever = set(att) | extra
names = {int(m.group(1)): m.group(2) for m in re.finditer(r'^t\[(\d+)\]=\{\[1\]="((?:[^"\\]|\\.)*)"', rl_quests, re.M)}
missing = rl_all - forever

# duplicates: same name and same giver under several IDs, Forever keeping some of them: the others go
groups = {}
for q, g in rl.items():
    for n in g:
        groups.setdefault((names.get(q, "").lower(), n), set()).add(q)
dupes = set()
for ids in groups.values():
    if len(ids) > 1 and (ids & forever) and (ids & missing):
        dupes |= ids & missing
odd = set(q for q in missing if q >= 70000 or re.search(r"<NYI>|<TXT>|\bUNUSED\b|\[DEPRECATED\]|\bTEST\b", names.get(q, "")))
always = sorted(dupes | (rl_all & not_here) | odd)
strict = sorted(missing - set(always))

givers = {}
for qid, f in att.items():
    if qid not in rl or len(f) < 7 or f[6] == "nil":
        continue
    g = [int(x) for x in re.findall(r"\d+", f[6])]
    # only when Forever's giver is a different NPC that RouteLite knows (it needs its place on the map)
    if g and not (set(g) & rl[qid]) and all(n in npcs_known for n in g):
        givers[qid] = g

# Forever quests the Classic data lacks: a plain name, a giver RouteLite knows, a level, not reported as never offered
ends = {}
for m in re.finditer(r"^\[(\d+)\]=\{(\d+),([\d.]+),([\d.]+),(\d+)\}", section(ext_src, "ns.QUEST_ENDS = {", "ns.EXTRA_PREREQS"), re.M):
    ends[int(m.group(1))] = int(m.group(5))
new = {}
for qid, f in att.items():
    if qid in rl_all or qid in not_here or len(f) < 13 or f[6] == "nil" or f[4] == "nil":
        continue
    name = f[12].strip().strip('"')
    if not name or re.search(r"[()\[\]/:]|Completed|Triggered|NYI", name):
        continue
    g = [int(x) for x in re.findall(r"\d+", f[6])]
    if not g or not all(n in npcs_known for n in g):
        continue
    end = ends.get(qid, g[0])
    pre = [int(x) for x in re.findall(r"\d+", f[5])] if f[5] != "nil" else []
    new[qid] = (name, g, end if end in npcs_known else g[0], int(f[4]), pre)

lines = [
    "-- Classic + Forever quests: what to leave out always, what only the strict switch leaves out, the quest givers",
    "-- Forever changed and the Forever quests the Classic data lacks. Built by",
    "-- tools/foreverquests.py from DonData (github.com/WoW-Forever-Addons/dondata): its Forever quest list from All The",
    "-- Things (MIT, ATT commit %s; licence in ATT-LICENSE.txt) and its Extra_Quests (GPLv3: quests ATT lacks, and" % commit[:10],
    "-- quests players reported their giver never offers). This file is GPLv3 like the rest of RouteLite's data; see CREDITS.txt.",
    "local _, RL = ...", "RL.DATA = RL.DATA or {}",
    "RL.DATA.FOREVER = { built = %r, always = {}, strict = {}, givers = {}, new = {} }" % commit[:10],
]
for key, ids in (("always", always), ("strict", strict)):
    lines.append("do local g = RL.DATA.FOREVER.%s" % key)
    row = []
    for q in ids:
        row.append("g[%d]=1" % q)
        if len(row) == 12:
            lines.append("  " + " ".join(row)); row = []
    if row:
        lines.append("  " + " ".join(row))
    lines.append("end")
lines.append("do local v = RL.DATA.FOREVER.givers")
for q in sorted(givers):
    lines.append("  v[%d]={%s}" % (q, ",".join(str(n) for n in givers[q])))
lines.append("end")
# new quests go into the quest table itself (same fields as Quests.lua: 1 name, 2 started by, 3 finished by, 4 required
# level, 5 quest level, 10 prerequisites), and are listed in FOREVER.new
lines.append("do local t, n = RL.DATA.Q, RL.DATA.FOREVER.new")
for q in sorted(new):
    name, g, end, lvl, pre = new[q]
    pre_s = (",[10]={%s}" % ",".join(map(str, pre))) if pre else ""
    lines.append('  if t and not t[%d] then t[%d]={[1]=%s,[2]={{%s}},[3]={{%d}},[4]=%d,[5]=%d%s} end n[%d]=1' % (
        q, q, '"' + name.replace('"', '\\"') + '"', ",".join(map(str, g)), end, lvl, lvl, pre_s, q))
lines.append("end")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "Forever.lua"), "w", encoding="ascii").write(text)
print("Forever.lua: %d always left out (%d duplicates, %d never offered, %d unfinished or other versions), %d more with strict, %d givers changed, %d new quests %s" % (
    len(always), len(dupes), len(rl_all & not_here), len(odd), len(strict), len(givers), len(new), sorted(new)))
