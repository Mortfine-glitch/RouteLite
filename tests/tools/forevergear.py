"""Builds RouteLite/Data/ForeverGear.lua from Forever Gear Database by Rothirr (github.com/Marantle/ForeverGearDatabase,
MIT; licence in Data/ForeverGearDB-LICENSE.txt), read as text, never run:
  items    Data/Items.lua: gear, recipes and consumables that are new in Forever or changed since Classic Era, with
           what changed (old items are left out: nothing to say about them)
  vendors  Data/Vendors.lua: the first vendor that sells an item of that list, and its price
usage: python3 -I forevergear.py <ForeverGearDatabase folder> <RouteLite dir>"""
import os, re, subprocess, sys

src_dir, dst = sys.argv[1], sys.argv[2]


def read(name):
    return open(os.path.join(src_dir, "Data", name), encoding="utf-8").read()


def lua_str(s):
    s = s.encode("ascii", "replace").decode("ascii")
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def fields(body):
    """top-level comma split of a Lua table body, strings kept quoted"""
    out, cur, depth, i, q = [], "", 0, 0, False
    while i < len(body):
        ch = body[i]
        if q:
            cur += ch
            if ch == "\\":
                cur += body[i + 1]; i += 1
            elif ch == '"':
                q = False
        elif ch == '"':
            q = True; cur += ch
        elif ch == "{":
            depth += 1; cur += ch
        elif ch == "}":
            depth -= 1; cur += ch
        elif ch == "," and depth == 0:
            out.append(cur.strip()); cur = ""
        else:
            cur += ch
        i += 1
    if cur.strip():
        out.append(cur.strip())
    return out


def unq(v):
    if v.startswith('"') and v.endswith('"'):
        return v[1:-1].replace('\\"', '"').replace("\\\\", "\\")
    return None if v == "nil" else v


commit = subprocess.run(["git", "-C", src_dir, "rev-parse", "--short=10", "HEAD"], capture_output=True, text=True).stdout.strip() or "?"
items_src = read("Items.lua")
build = re.search(r'FG.BUILD = "([^"]+)"', items_src).group(1)
body = items_src[items_src.index("FG.ITEMS = {"):]
rows = {}
for m in re.finditer(r"^    \{ (.*) \},?$", body, re.M):
    f = fields(m.group(1))
    if len(f) < 16 or not f[0].isdigit():
        continue
    iid, status, kind = int(f[0]), int(f[3]), unq(f[5]) or ""
    if status not in (1, 2):
        continue
    what = unq(f[9]) or ""
    era = unq(f[10]) or ""
    if status == 2 and not what and era:
        what = "was: " + era
    skill = ""
    if kind == "Recipe":
        n = f[15] if f[15].isdigit() else "0"
        skill = "%s %s" % (unq(f[4]) or "", n) if n != "0" else (unq(f[4]) or "")
    craft = ""
    if "\"crafted\"" in f:
        i = f.index("\"crafted\"")
        if i + 1 < len(f):
            c = re.match(r"([A-Za-z ]+?)(?: \((\d+)\))?$", unq(f[i + 1]) or "")
            if c:
                craft = c.group(1) + ((" " + c.group(2)) if c.group(2) else "")
    rows[iid] = (status, what, skill, unq(f[1]) or "", int(f[2]) if f[2].isdigit() else 1, craft)

vend = {}
vsrc = read("Vendors.lua")
for m in re.finditer(r'^    \[(\d+)\] = \{ (.*) \},?$', vsrc, re.M):
    iid = int(m.group(1))
    f = fields(m.group(2))
    if len(f) < 7:
        continue
    who, more, kind = unq(f[0]) or "", int(f[1]) if f[1].isdigit() else 0, unq(f[2]) or ""
    copper = int(f[5]) if f[5].isdigit() else 0
    extra = unq(f[6]) or ""
    vend[iid] = (who, more, copper, extra)

lines = [
    "-- RouteLite: what Forever changed in gear, recipes and consumables. Built by tools/forevergear.py from Forever Gear",
    "-- Database by Rothirr (github.com/Marantle/ForeverGearDatabase, commit %s, MIT: licence in" % commit,
    "-- ForeverGearDB-LICENSE.txt), Forever %s. Generated file: do not edit by hand. See CREDITS.txt." % build,
    "--   items [item] = { 1 new / 2 changed, what changed, recipe skill (\"Tailoring 250\"), name, quality,",
    "--                    crafted by (\"Tailoring 300\": profession and skill, when a profession makes it) }",
    "--   vend  [item] = { \"vendor, place\", how many more sell it, price in copper, other cost }",
    "local _, RL = ...", "RL.DATA = RL.DATA or {}",
    "RL.DATA.FGEAR = { build = %s, items = {}, vend = {} }" % lua_str(build),
    "do local t = RL.DATA.FGEAR.items",
]
for iid in sorted(rows):
    s, w, k, name, q, craft = rows[iid]
    parts = [str(s), lua_str(w), lua_str(k), lua_str(name), str(q)]
    if craft:
        parts.append(lua_str(craft))
    lines.append("t[%d]={%s}" % (iid, ",".join(parts)))
lines.append("end")
lines.append("do local t = RL.DATA.FGEAR.vend")
for iid in sorted(vend):
    who, more, copper, extra = vend[iid]
    lines.append("t[%d]={%s,%d,%d,%s}" % (iid, lua_str(who), more, copper, lua_str(extra)))
lines.append("end")
text = "\n".join(lines) + "\n"
assert all(ord(c) < 128 for c in text), "ASCII only"
open(os.path.join(dst, "Data", "ForeverGear.lua"), "w", encoding="ascii").write(text)
print("ForeverGear.lua: %d items (%d new, %d changed, %d recipes, %d crafted), %d vendor items, %d bytes" % (
    len(rows), sum(1 for r in rows.values() if r[0] == 1), sum(1 for r in rows.values() if r[0] == 2),
    sum(1 for r in rows.values() if r[2]), sum(1 for r in rows.values() if r[5]), len(vend), len(text)))
