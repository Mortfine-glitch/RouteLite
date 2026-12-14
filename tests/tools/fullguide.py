"""Builds RouteLite/Data/FullGuide.lua from vanilla-1-60-guidelime (github.com/ayanverse-io/vanilla-1-60-guidelime, MIT;
licence in Data/Guidelime1-60-LICENSE.txt), read as text, never run. Each Guidelime line becomes one RouteLite step:
  [G x,y Zone]     the step's waypoint (map from RouteLite's Zones.lua)
  [QA id name]     accept, [QT id name] turn in, [QC id name] complete: the name shown is the guide's own text, else
                   the quest's name from RouteLite's Quests.lua; the step moves on when its last accept or turn-in is done
  [O]              optional step, [XP n] "reach level n" step, [P x] flight point, [S x] hearthstone
  [N lo-hi Zone]   a zone visit: a heading step that carries the level band (used to jump to your level)
usage: python3 -I fullguide.py <vanilla-1-60-guidelime folder> <RouteLite dir>"""
import os, re, subprocess, sys

src, dst = sys.argv[1], sys.argv[2]
commit = subprocess.run(["git", "-C", src, "rev-parse", "--short=10", "HEAD"], capture_output=True, text=True).stdout.strip() or "?"

zones_src = open(os.path.join(dst, "Zones.lua"), encoding="utf-8").read()
ZMAP = {m.group(2): int(m.group(1)) for m in re.finditer(r'\{ (\d+), "([^"]+)", "[^"]+", \d+, \d+, [KE]', zones_src)}
ZMAP.update({"Stormwind City": 1453, "Stormwind": 1453, "Ironforge": 1455, "Darnassus": 1457, "Moonglade": 1450})
qsrc = open(os.path.join(dst, "Data", "Quests.lua"), encoding="utf-8").read()
QNAME = {int(m.group(1)): m.group(2).replace('\\"', '"') for m in re.finditer(r'^t\[(\d+)\]=\{\[1\]="((?:[^"\\]|\\.)*)"', qsrc, re.M)}


def lua_str(s):
    s = s.encode("ascii", "replace").decode("ascii")
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def clean_text(s):
    s = (s.replace("—", "-").replace("–", "-").replace("→", "->").replace("’", "'")
         .replace("‘", "'").replace("“", '"').replace("”", '"').replace("…", "...").replace("﻿", ""))
    return s.encode("ascii", "replace").decode("ascii")


TAG = re.compile(r"\[([A-Z]+)([^\]]*)\]")
unknown = {}


def convert_line(line, zone):
    step = {"accept": [], "turnin": [], "optional": False}
    gx = None

    def repl(m):
        nonlocal gx
        tag, rest = m.group(1), m.group(2).strip()
        if tag == "G":
            g = re.match(r"([\d.]+),\s*([\d.]+)\s*(.*)", rest)
            if g and gx is None:
                gx = (float(g.group(1)), float(g.group(2)), g.group(3).strip() or zone)
            return ""
        if tag in ("QA", "QT", "QC", "Q"):
            q = re.match(r"(\d+)\s*(.*)", rest)
            if not q:
                return rest
            qid, label = int(q.group(1)), q.group(2).strip()
            name = QNAME.get(qid)
            if tag == "QA" and name:
                step["accept"].append(name)
            if tag == "QT" and name:
                step["turnin"].append(name)
            return "\x01" + (label or name or ("quest %d" % qid)) + "\x02"
        if tag == "O":
            step["optional"] = True
            return ""
        if tag == "XP":
            step["lvl"] = int(re.match(r"\d+", rest).group(0)) if re.match(r"\d+", rest) else None
            return ""
        if tag in ("P", "S"):
            return ""
        unknown[tag] = unknown.get(tag, 0) + 1
        return rest

    txt = TAG.sub(repl, line)
    txt = re.sub(r"\x02\s*\x01", "\x02, \x01", txt).replace("\x01", "'").replace("\x02", "'")
    txt = re.sub(r"\s+", " ", txt).strip(" ;,")
    txt = re.sub(r"\s+([.,;:])", r"\1", txt)
    txt = re.sub(r"\(\s*\)", "", txt).strip()
    if gx:
        step["map"] = ZMAP.get(gx[2])
        step["x"], step["y"] = gx[0], gx[1]
        if step["map"] is None:
            unknown["zone:" + gx[2]] = unknown.get("zone:" + gx[2], 0) + 1
        if not txt.lower().startswith(gx[2].lower()):
            txt = "%s: %s" % (gx[2], txt) if txt else gx[2]
    step["txt"] = txt
    return step


steps, blocks = [], 0
for fname in sorted(os.listdir(os.path.join(src, "Guidelime_Alliance_1_60")), key=lambda n: int(re.search(r"(\d+)_", n).group(1)) if re.search(r"(\d+)_", n) else 0):
    if not fname.endswith(".lua"):
        continue
    text = clean_text(open(os.path.join(src, "Guidelime_Alliance_1_60", fname), encoding="utf-8").read())
    for body in re.findall(r"registerGuide\(\[\[(.*?)\]\]", text, re.S):
        head = re.search(r"\[N(\d+)-(\d+) ([^\]]+)\]", body)
        desc = re.search(r"\[D ([^\]]+)\]", body)
        if not head:
            continue
        lo, hi, zone = int(head.group(1)), int(head.group(2)), head.group(3).strip()
        blocks += 1
        first = {"txt": "%s (levels %d-%d)%s" % (zone, lo, hi, (": " + desc.group(1).strip()) if desc else ""),
                 "band": (lo, hi), "accept": [], "turnin": [], "optional": False}
        steps.append(first)
        for line in body.splitlines():
            line = line.strip()
            if not line or re.match(r"^\[(N|NX|GA|D)[ \d]", line):
                continue
            s = convert_line(line, zone)
            if not s["txt"] and not s.get("lvl"):
                continue
            if s.get("lvl") and not s["txt"]:
                s["txt"] = "Reach level %d." % s["lvl"]
            steps.append(s)
        if "map" not in first:
            for s in steps[::-1]:
                if s is first:
                    break
                if s.get("map"):
                    first["map"], first["x"], first["y"] = s["map"], s["x"], s["y"]


def step_lua(s):
    parts = ["txt=" + lua_str(s["txt"])]
    if s.get("map"):
        parts.append("map=%d,x=%g,y=%g" % (s["map"], s["x"], s["y"]))
    if s["turnin"]:
        parts.append("turnin=" + lua_str(s["turnin"][-1]))
    elif s["accept"]:
        parts.append("accept=" + lua_str(s["accept"][-1]))
    if s.get("lvl"):
        parts.append("lvl=%d" % s["lvl"])
    if s["optional"]:
        parts.append("optional=true")
    if s.get("band"):
        parts.append("band={%d,%d}" % s["band"])
    return "{" + ",".join(parts) + "}"


lines = [
    "-- RouteLite: the optional full leveling guide (Settings > Guide & route > Guide: full). Alliance 12-60, converted by",
    "-- tools/fullguide.py from vanilla-1-60-guidelime (github.com/ayanverse-io/vanilla-1-60-guidelime, commit %s)," % commit,
    "-- MIT licence (copy in Guidelime1-60-LICENSE.txt). Generated file: do not edit by hand. See CREDITS.txt.",
    "local _, RL = ...", "RL.FULLGUIDE = RL.FULLGUIDE or {}",
    "RL.FULLGUIDE.ALLIANCE = { built = %s, from = 12, steps = {" % lua_str(commit),
]
lines += ["  " + step_lua(s) + "," for s in steps]
lines.append("} }")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "FullGuide.lua"), "w", encoding="ascii").write(text)
print("FullGuide.lua: Alliance %d zone visits, %d steps (%d with a waypoint, %d auto by quest), %d bytes; unknown: %s" % (
    blocks, len(steps), sum(1 for s in steps if s.get("map")), sum(1 for s in steps if s["accept"] or s["turnin"]),
    len(text), unknown))
