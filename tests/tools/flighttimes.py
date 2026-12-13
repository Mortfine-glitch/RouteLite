"""Builds RouteLite/Data/FlightTimes.lua from InFlight's Defaults.lua (LudiusMaximus, MIT licence): the Classic Era
flight times with WoW Forever's own changes on top, as InFlight applies them on Forever. The Lua file is read as
text, never run. usage: python3 -I flighttimes.py <InFlight Defaults.lua> <RouteLite dir>"""
import os, re, sys
src = open(sys.argv[1], encoding="utf-8").read()
dst = sys.argv[2]


def block(name):
    i = src.index("local %s = {" % name)
    j = src.index("\nlocal ", i + 10)
    return src[i:j]


def parse(text):
    """{ faction: { node: { "name": str, dest: seconds } } }; gossip flights keyed by name are left out"""
    out, fac, node, depth = {}, None, None, 0
    for raw in text.split("\n"):
        line = raw.split("--")[0].strip()
        if not line:
            continue
        m = re.match(r'\["(Horde|Alliance)"\]\s*=\s*\{', line)
        if m:
            fac = m.group(1); out[fac] = {}; depth = 2; continue
        if depth == 2:
            m = re.match(r'\[(\d+)\]\s*=\s*\{\s*(\},?)?$', line)
            if m:
                node = int(m.group(1)); out[fac].setdefault(node, {})
                depth = 2 if m.group(2) else 3
                continue
            if re.match(r'\["([^"]+)"\]\s*=\s*\{', line):
                node = None; depth = 3; continue
            if line.startswith("}"):
                depth = 1
            continue
        if depth == 3:
            m = re.match(r'\["name"\]\s*=\s*"((?:[^"\\]|\\.)*)",?$', line)
            if m and node is not None:
                out[fac][node]["name"] = m.group(1).replace("\\'", "'"); continue
            m = re.match(r'\[(\d+)\]\s*=\s*(\d+),?$', line)
            if m and node is not None:
                out[fac][node][int(m.group(1))] = int(m.group(2)); continue
            if line.startswith("}"):
                depth = 2; node = None
    return out


classic, forever = parse(block("global_classic")), parse(block("global_forever"))
merged = {}
for era in (classic, forever):
    for fac, nodes in era.items():
        f = merged.setdefault(fac, {})
        for node, row in nodes.items():
            f.setdefault(node, {}).update(row)


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


lines = ["-- Flight times in WoW Forever, in seconds, by side, from flight master to flight master (node IDs), and the",
         "-- name of each flight master. Built by tools/flighttimes.py from the addon InFlight (TotalPackage, Deranjata,",
         "-- LudiusMaximus; MIT licence, see InFlight-LICENSE.txt and CREDITS.txt): its Classic Era times with WoW Forever's",
         "-- changes on top. Your own timed flights always win over these.",
         "local _, RL = ...", "RL.DATA = RL.DATA or {}", "RL.DATA.FLIGHT_NAMES = {}", "RL.DATA.FLIGHT_TIMES = {}"]
total = 0
for fac in ("Horde", "Alliance"):
    nodes = merged.get(fac, {})
    names = {n: r["name"] for n, r in nodes.items() if "name" in r}
    lines.append("RL.DATA.FLIGHT_NAMES.%s = {" % fac)
    for n in sorted(names):
        lines.append("  [%d] = %s," % (n, q(names[n])))
    lines.append("}")
    lines.append("RL.DATA.FLIGHT_TIMES.%s = {" % fac)
    for n in sorted(nodes):
        dests = sorted((d, s) for d, s in nodes[n].items() if d != "name")
        if not dests:
            continue
        total += len(dests)
        lines.append("  [%d] = { %s }," % (n, ", ".join("[%d] = %d" % ds for ds in dests)))
    lines.append("}")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "FlightTimes.lua"), "w", encoding="ascii").write(text)
print("FlightTimes.lua:", total, "flight times,", sum(len(v) for v in merged.values()), "flight masters")
