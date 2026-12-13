"""Builds RouteLite/Data/Forever.lua from DonData (WoW-Forever-Addons/dondata): which of RouteLite's quests WoW Forever
does not have, and the quest givers Forever changed.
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
gone = sorted((rl_all - forever) | (rl_all & not_here))

givers = {}
for qid, f in att.items():
    if qid not in rl or len(f) < 7 or f[6] == "nil":
        continue
    g = [int(x) for x in re.findall(r"\d+", f[6])]
    # only when Forever's giver is a different NPC that RouteLite knows (it needs its place on the map)
    if g and not (set(g) & rl[qid]) and all(n in npcs_known for n in g):
        givers[qid] = g

lines = [
    "-- Quests of RouteLite's data that WoW Forever does not have, and quest givers Forever changed. Built by",
    "-- tools/foreverquests.py from DonData (github.com/WoW-Forever-Addons/dondata): its Forever quest list from All The",
    "-- Things (MIT, ATT commit %s; licence in ATT-LICENSE.txt) and its Extra_Quests (GPLv3: quests ATT lacks, and" % commit[:10],
    "-- quests players reported their giver never offers). This file is GPLv3 like the rest of RouteLite's data; see CREDITS.txt.",
    "local _, RL = ...", "RL.DATA = RL.DATA or {}",
    "RL.DATA.FOREVER = { built = %r, gone = {}, givers = {} }" % commit[:10],
    "do local g = RL.DATA.FOREVER.gone",
]
row = []
for i, q in enumerate(gone):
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
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "Forever.lua"), "w", encoding="ascii").write(text)
print("Forever.lua: %d quests not in Forever (of %d), %d givers changed" % (len(gone), len(rl_all), len(givers)))
