"""Builds RouteLite/Data/DungeonMaps.lua from Dungeon Journal's FDJ.DUNGEON_MAPS (by Exehn, used with the author's permission):
for each dungeon (and wing), its floors drawn with the game's own map tiles, where you enter, the bosses and the
turn-in NPCs inside, as fractions of the map. 0.47: floors that only exist as Dungeon Journal's own pictures (Zul'Farrak,
Sunken Temple, Blackrock Spire, the new Forever dungeons) are copied to RouteLite/Media/DJ, the TGA ones made smaller
(512 wide, run-length packed) so the addon stays light.
Usage: python3 tests/tools/djmaps.py /path/to/ForeverDungeonJournal/Core/Journal.lua"""
import re, sys, os, shutil
from lupa.lua51 import LuaRuntime
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
DJ_MEDIA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(sys.argv[1]))), "Media")
OUT_MEDIA = os.path.join(here, "..", "..", "RouteLite", "Media", "DJ")
os.makedirs(OUT_MEDIA, exist_ok=True)
copied = {}
# 0.47.3: floors that Dungeon Journal draws from its own copy of a picture the game has: RouteLite uses the game's own
# tiles instead (checked in game: Interface\WorldMap\<folder>\<name>N exists). Key = the picture's name in Dungeon Journal.
GAME_TILES = {
    "ZulFarrakMap": "Interface\\WorldMap\\ZulFarrak\\ZulFarrak",
    "SunkenTempleMap": "Interface\\WorldMap\\TheTempleOfAtalHakkar\\TheTempleOfAtalHakkar1_",
    "UpperBlackrockSpireMap": "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire7_",
    "ShadowfangKeep313Fresh": "Interface\\WorldMap\\ShadowfangKeep\\ShadowfangKeep4_",
}
for i in range(1, 7):
    GAME_TILES["LowerBlackrockSpire%d" % i] = "Interface\\WorldMap\\BlackrockSpire\\BlackrockSpire%d_" % i

def picture(texture, right, bottom):
    """copies one of Dungeon Journal's pictures into RouteLite/Media/DJ; returns (file, right, bottom) for the game"""
    base = texture.split("\\")[-1]
    if base in copied: return copied[base]
    rel = texture.split("ForeverDungeonJournal\\Media\\")[-1].replace("\\", "/")
    src = os.path.join(DJ_MEDIA, rel)
    if os.path.isfile(src + ".blp"):
        shutil.copyfile(src + ".blp", os.path.join(OUT_MEDIA, base + ".blp"))
        r = (base, right, bottom)
    else:
        im = Image.open(src + ".tga")
        W, H = im.size
        cw, ch = int(round(W * right)), int(round(H * bottom))
        im = im.convert("RGB").crop((0, 0, cw, ch))
        nw = 512
        nh = int(round(ch * nw / cw))
        canvas = Image.new("RGB", (512, 512))
        canvas.paste(im.resize((nw, nh), Image.LANCZOS), (0, 0))
        canvas.save(os.path.join(OUT_MEDIA, base + ".tga"), compression="tga_rle")
        r = (base, 1.0, nh / 512)
    copied[base] = r
    return r
src = open(sys.argv[1], encoding="utf-8").read()
i = src.index("FDJ.DUNGEON_MAPS = {")
depth, j = 0, src.index("{", i)
k = j
while True:
    c = src[k]
    if c == "{": depth += 1
    elif c == "}":
        depth -= 1
        if depth == 0: break
    elif c == '"':
        k = src.index('"', k + 1)
        while src[k - 1] == "\\": k = src.index('"', k + 1)
    k += 1
block = src[j:k + 1]
lua = LuaRuntime(unpack_returned_tuples=True)
T = lua.eval("function(s) return assert(loadstring('return ' .. s))() end")(block)

def wing_of(name):
    base, _, wing = name.partition(": ")
    if name in ("Lower Blackrock Spire", "Upper Blackrock Spire"): return "Blackrock Spire", name.split()[0]
    if base == "Excavation Site": return "Excavation Site", ""
    return base, wing

def num(v): return round(float(v), 4)
def clean(s): return re.sub(r'[^\x20-\x7e]|"', "", str(s))

out = {}
for name in sorted(T.keys()):
    e = T[name]
    dungeon, wing = wing_of(name)
    floors = []
    for fi in sorted((e.floors or {}).keys()):
        f = e.floors[fi]
        if f.tiles: floors.append((fi, f.uiMapID, f.tiles, None))
        elif f.texture and f.texture.split("\\")[-1] in GAME_TILES:
            floors.append((fi, f.uiMapID, GAME_TILES[f.texture.split("\\")[-1]], None))
        elif f.texture:
            floors.append((fi, None, None, picture(f.texture, f.texRight or 1, f.texBottom or 1) + (clean(f.label or ""),)))
    rec = {"wing": wing, "floors": floors, "bosses": [], "turnins": [], "entrance": None}
    if e.entrance: rec["entrance"] = (e.entrance.floor or 1, num(e.entrance.x), num(e.entrance.y))
    for bi in sorted((e.bosses or {}).keys()):
        b = e.bosses[bi]
        if b.alt or b.x is None: continue
        rec["bosses"].append((clean(b.name), b.floor or 1, num(b.x), num(b.y)))
    for ti in sorted((e.turnins or {}).keys()):
        t = e.turnins[ti]
        if t.x is None: continue
        rec["turnins"].append((clean(t.npc or ""), t.floor or 1, num(t.x), num(t.y)))
    out.setdefault(dungeon, []).append(rec)

L = ["-- RouteLite data, dungeon maps: for each dungeon (each wing), the floors drawn with the game's own map tiles, where",
     "-- you enter, the bosses and the turn-in NPCs inside (x, y: fractions of the map). From Dungeon Journal by Exehn",
     "-- (https://www.curseforge.com/wow/addons/dungeonjournal), used with the author's permission; positions measured in game by",
     "-- its author and community. Built by RouteLite's tools/djmaps.py. Generated file: do not edit by hand.",
     "local _, RL = ...", "RL.DATA = RL.DATA or {}", "RL.DATA.DMAPS = {"]
for d in sorted(out):
    L.append('  ["%s"] = {' % clean(d))
    for r in out[d]:
        def one(fi, m, t, pic):
            if pic:
                return '{ floor = %d, image = "%s", right = %s, bottom = %s%s }' % (fi, pic[0], round(pic[1], 4), round(pic[2], 4), (', label = "%s"' % pic[3]) if pic[3] else "")
            return '{ floor = %d, map = %s, tiles = "%s" }' % (fi, m if m is not None else "nil", t.replace("\\", "\\\\"))
        fl = ", ".join(one(*f) for f in r["floors"])
        ent = ("{ %d, %s, %s }" % r["entrance"]) if r["entrance"] else "nil"
        bo = ", ".join('{ "%s", %d, %s, %s }' % b for b in r["bosses"])
        tu = ", ".join('{ "%s", %d, %s, %s }' % t for t in r["turnins"])
        L.append('    { wing = "%s", floors = { %s }, entrance = %s,' % (clean(r["wing"]), fl, ent))
        L.append('      bosses = { %s },' % bo)
        L.append('      turnins = { %s } },' % tu)
    L.append("  },")
L.append("}")
open(os.path.join(here, "..", "..", "RouteLite", "Data", "DungeonMaps.lua"), "w").write("\n".join(L) + "\n")
print(len(out), "dungeons,", sum(len(v) for v in out.values()), "wings,", sum(len(r["floors"]) for v in out.values() for r in v), "floors,", len(copied), "pictures copied")
