"""Put WoW Forever's own recipe colours into Data/Professions.lua.

Forever moved where hundreds of recipes turn yellow and grey (Classic numbers made Gold Farm propose recipes that
were already grey). LibForeverRecipes-1.0 (https://github.com/Spotnick2/LibForeverRecipes, MIT, Spotnick2) holds
the thresholds read from the Forever client's tables. This reads only its numbers (orange, yellow, grey) and writes
them over the colours of the recipes Gold Farm has; nothing else changes. A recipe it gives becomes exact (est 0).

  python3 -I GoldFarmCalc-tests/tools/forevercolours.py <LibForeverRecipes.lua> GoldFarmCalc/Data/Professions.lua
"""
import re, sys

LIB, DATA = sys.argv[1:3]
lib = open(LIB, encoding="utf-8").read()
F = {}
for m in re.finditer(r"^\s*\[(\d+)\]=\{(\d+),(nil|\d+),(nil|\d+),(nil|\d+),(nil|\d+),(nil|\d+)", lib, re.M):
    v = [None if x == "nil" else int(x) for x in m.groups()]
    F[v[0]] = v[3:7]           # orange, yellow, green, grey

src = open(DATA, encoding="utf-8").read()
changed = exact = 0
def fix(m):
    global changed, exact
    sp = int(m.group(1))
    f = F.get(sp)
    if not f or None in (f[0], f[1], f[3]):
        return m.group(0)
    o, y, g = f[0], f[1], f[3]
    if y < o: y = o
    if g <= y: g = y + 1        # the game's grey-at-yellow recipes: one skill point of yellow, then grey
    old = (int(m.group(3)), int(m.group(4)), int(m.group(5)), int(m.group(8)))
    if old != (o, y, g, 0): changed += 1
    exact += 1
    return "[%d]={%s,%d,%d,%d%s,%s,0%s" % (sp, m.group(2), o, y, g, m.group(6), m.group(7), m.group(9))
# [spell]={prof,made,n,orange,yellow,grey,"reag",pattern,est...
pat = re.compile(r'\[(\d+)\]=\{(\d+,\d+,\d+),(\d+),(\d+),(\d+)(,"[^"]*"),(\d+),(\d+)([,}])')
src = pat.sub(fix, src)
note = "-- Recipe colours (orange, yellow, grey): WoW Forever's own, from LibForeverRecipes-1.0 (MIT, Spotnick2) by tools/forevercolours.py.\n"
if note not in src:
    src = src.replace("local _, GF = ...", note + "local _, GF = ...", 1)
open(DATA, "w", encoding="utf-8").write(src)
print("recipes with Forever colours:", exact, "changed:", changed)
