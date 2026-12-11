"""Builds RouteLite's own quest data (RouteLite/Data/*.lua) from a QuestieDB folder, reading it as data only.
usage: build.py <QuestieDB folder> <RouteLite folder>"""
import os, sys, re, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from decode import Store
from lualit import tokens, Parser, ClassMap, Unknown
from corrections import dynamic

ROOT, OUT = sys.argv[1], sys.argv[2]
S = Store(os.path.join(ROOT, 'QuestieDB_Forever.toc'))
CAP = 30   # spawn points kept per zone for one NPC or object (sampled evenly)

def txt(v): return v.decode('utf-8', 'replace') if isinstance(v, (bytes, bytearray)) else v
def norm(v):
    """CBOR -> python: bytes to str, maps with 1..n int keys to lists where dense"""
    if isinstance(v, (bytes, bytearray)): return txt(v)
    if isinstance(v, list): return [norm(x) for x in v]
    if isinstance(v, dict): return {(txt(k) if isinstance(k, bytes) else k): norm(x) for k, x in v.items()}
    return v

def full(ent, id, fields, types):
    row = S.row(ent, id)
    if row is None: return None
    if isinstance(row, list): row = {i + 1: v for i, v in enumerate(row) if v is not None}
    row = norm(row); out = {}
    for f in fields:
        if types[f] == 'table':
            p = row.get('p', 0)
            if (p >> (f - 1)) & 1:
                out[f] = norm(S.field(ent, id, f))
        elif f in row:
            out[f] = row[f]
    return out

def types_of(ent):
    src = open(os.path.join(ROOT, 'src/meta/%sMeta.lua' % ent.lower()), encoding='utf-8').read()
    block = src.split('types = {', 1)[1].split('}', 1)[0]
    return {int(k): v for k, v in re.findall(r"\[(\d+)\]='(\w+)'", block)}
QT, NT, OT, IT = types_of('Quest'), types_of('Npc'), types_of('Object'), types_of('Item')

def lst(x):
    """a Lua array from a CBOR value: list as is, int-keyed map to a 1..n list with None holes"""
    if isinstance(x, list): return x
    if isinstance(x, dict) and x and all(isinstance(k, int) for k in x):
        n = max(x); return [x.get(i) for i in range(1, n + 1)]
    return x

def ids_in(x):
    out = []
    if isinstance(x, (list, dict)):
        for v in (x.values() if isinstance(x, dict) else x):
            if isinstance(v, int): out.append(v)
    return out

# ---------- quests ----------
QF = [1, 2, 3, 4, 5, 6, 7, 10, 12, 13, 16, 17, 22, 32, 23, 24, 27, 28, 11, 21]   # 0.35: flags, breadcrumbs, quest items
quests = {}
for id in S.ids('Quest'):
    q = full('Quest', id, QF, QT)
    if q: quests[id] = q
print('quests', len(quests))

need_npc, need_obj, need_item = set(), set(), set()
def givers(v):
    v = lst(v) or []
    n = ids_in(v[0]) if len(v) > 0 and v[0] else []
    o = ids_in(lst(v[1])) if len(v) > 1 and v[1] else []
    i = ids_in(lst(v[2])) if len(v) > 2 and v[2] else []
    return n, o, i
for q in quests.values():
    for f in (2, 3):
        if f in q:
            n, o, i = givers(q[f]); need_npc.update(n); need_obj.update(o); need_item.update(i)
    if isinstance(q.get(11), int): need_item.add(q[11])
    need_item.update(ids_in(lst(q.get(21))))
    ob = lst(q.get(10)) or []
    for gi, kind in ((0, need_npc), (1, need_obj), (2, need_item), (4, need_npc)):
        if len(ob) > gi and ob[gi]:
            for entry in lst(ob[gi]):
                entry = lst(entry)
                if isinstance(entry, list) and entry and isinstance(entry[0], int): kind.add(entry[0])
                elif isinstance(entry, list) and entry and isinstance(lst(entry[0]), list):
                    kind.update(x for x in lst(entry[0]) if isinstance(x, int))

fixes, problems = dynamic(ROOT)
def cls_values(v):
    return list(v.values()) if isinstance(v, ClassMap) else [v]
for side in 'AH':
    for id, fx in fixes[side].get('Quest', {}).items():
        for f in (2, 3):
            for v in cls_values(fx.get(f)) if f in fx else []:
                if v: n, o, i = givers(v); need_npc.update(n); need_obj.update(o); need_item.update(i)
        if 10 in fx:
            for v in cls_values(fx[10]):
                ob = lst(v) or []
                for gi, kind in ((0, need_npc), (1, need_obj), (2, need_item), (4, need_npc)):
                    if len(ob) > gi and ob[gi]:
                        for entry in lst(ob[gi]):
                            entry = lst(entry)
                            if isinstance(entry, list) and entry and isinstance(entry[0], int): kind.add(entry[0])

# ---------- items ----------
IF = [1, 2, 3, 12, 13, 14]
items = {}
for id in S.ids('Item'):
    it = full('Item', id, IF, IT)
    if not it: continue
    keep = id in need_item or (it.get(12) in (0, 5, 6, 7, 9) and it.get(14))
    if keep:
        items[id] = it
        if id in need_item:
            need_npc.update(ids_in(lst(it.get(2)))); need_obj.update(ids_in(lst(it.get(3))))
for it in items.values(): need_npc.update(ids_in(lst(it.get(14))))
print('items', len(items))

def cap_spawns(sp):
    if not isinstance(sp, dict): return sp
    out = {}
    for z, pts in sp.items():
        pts = lst(pts) or []
        pts = [[round(p[0], 2), round(p[1], 2)] for p in (lst(x) for x in pts) if isinstance(p, list) and len(p) >= 2 and isinstance(p[0], (int, float))]
        if len(pts) > CAP:
            step = len(pts) / CAP; pts = [pts[int(k * step)] for k in range(CAP)]
        out[z] = pts
    return out

# ---------- npcs ----------
NF = [1, 7, 9, 13, 14, 15]
npcs = {}
for id in S.ids('Npc'):
    n = full('Npc', id, NF, NT)
    if not n: continue
    service = n.get(13) and (n.get(15) or n.get(14) or n.get(1) == 'Spirit Healer')
    if id in need_npc or service:
        if 7 in n: n[7] = cap_spawns(n[7])
        npcs[id] = n
print('npcs', len(npcs))

# ---------- objects ----------
OF = [1, 4]
objects = {}
for id in S.ids('Object'):
    if id not in need_obj: continue
    o = full('Object', id, OF, OT)
    if o:
        if 4 in o: o[4] = cap_spawns(o[4])
        objects[id] = o
print('objects', len(objects))

# ---------- support data (Lua literals read as data) ----------
def lit_after(src, marker):
    i = src.index(marker) + len(marker)
    return Parser(tokens(src[src.index('{', i):]), {}).table()
z = open(os.path.join(ROOT, 'support/Forever/Zones/areaIdToUiMapId.lua'), encoding='utf-8').read()
area_to_map = lit_after(z, 'ZoneDB.private.areaIdToUiMapId = [[return')
d = open(os.path.join(ROOT, 'support/Forever/Zones/dungeons.lua'), encoding='utf-8').read()
dun, bad = Parser(tokens(d[d.index('local dungeons = {') + len('local dungeons = '):]), {}).entries()
print('areas', len(area_to_map), 'dungeons', len(dun), 'skipped', len(bad))
xp = {}
for f in ('xpDB-classic.lua', 'xpDB-traces.lua'):
    s = open(os.path.join(ROOT, 'support/Forever/QuestXP', f), encoding='utf-8').read()
    for k, a, b in re.findall(r'\[(\d+)\]\s*=\s*\{\s*(-?\d+)\s*,\s*(-?\d+)\s*\}', s): xp[int(k)] = [int(a), int(b)]
print('xp', len(xp))
print('fixes', {s: {e: len(v) for e, v in fixes[s].items()} for s in fixes}, 'problems', len(problems))

# ---------- Lua writer ----------
def lua(v):
    if v is None: return 'nil'
    if v is True: return 'true'
    if v is False: return 'false'
    if isinstance(v, int): return str(v)
    if isinstance(v, float):
        r = round(v, 2); return str(int(r)) if r == int(r) else repr(r)
    if isinstance(v, str):
        b = v.encode('utf-8'); out = ''
        for c in b:
            if c == 34: out += '\\"'
            elif c == 92: out += '\\\\'
            elif 32 <= c < 127: out += chr(c)
            else: out += '\\%d' % c
        return '"' + out + '"'
    if isinstance(v, ClassMap):
        return '{__class=' + lua(dict(v)) + '}'
    if isinstance(v, list):
        while v and v[-1] is None: v = v[:-1]
        if any(x is None for x in v):
            return '{' + ','.join('[%d]=%s' % (i + 1, lua(x)) for i, x in enumerate(v) if x is not None) + '}'
        return '{' + ','.join(lua(x) for x in v) + '}'
    if isinstance(v, dict):
        if v and all(isinstance(k, int) for k in v) and sorted(v) == list(range(1, len(v) + 1)):
            return lua([v[i] for i in range(1, len(v) + 1)])
        parts = []
        for k in sorted(v, key=lambda k: (isinstance(k, str), k)):
            key = ('[%s]' % lua(k)) if not (isinstance(k, str) and re.match(r'^[A-Za-z_]\w*$', k)) else k
            parts.append('%s=%s' % (key, lua(v[k])))
        return '{' + ','.join(parts) + '}'
    raise TypeError(type(v))

def rows(d, fields):
    """id -> positional row over `fields` (None holes kept as nil)"""
    out = {}
    for id, r in d.items():
        out[id] = [r.get(f) for f in fields]
    return out

TOCV = re.search(r'## Version: (\S+)', open(os.path.join(ROOT, 'QuestieDB_Forever.toc'), encoding='utf-8-sig').read()).group(1)
HEAD = '-- RouteLite quest data, %s. Built by RouteLite from QuestieDB ' + TOCV + ' (Forever) data, GPLv3, credit: the Questie\n-- and QuestieDB teams (see Data/CREDITS.txt). Generated file: do not edit by hand.\nlocal _, RL = ...\nRL.DATA = RL.DATA or {}\n'
def write(name, what, var, d, per=400):
    path = os.path.join(OUT, 'Data', name)
    ids = sorted(d)
    with open(path, 'w', encoding='ascii') as fh:
        fh.write(HEAD % what)
        fh.write('RL.DATA.%s = RL.DATA.%s or {}\n' % (var, var))
        for k in range(0, len(ids), per):
            fh.write('do local t = RL.DATA.%s; (function()\n' % var)
            for id in ids[k:k + per]:
                fh.write('t[%s]=%s\n' % (lua(id), lua(d[id])))
            fh.write('end)() end\n')
    return os.path.getsize(path)

os.makedirs(os.path.join(OUT, 'Data'), exist_ok=True)
sizes = {}
sizes['Quests'] = write('Quests.lua', 'quests (name, givers, levels, races, classes, objectives, prerequisites, zone, next, max level)', 'Q', rows(quests, QF))
sizes['Npcs'] = write('Npcs.lua', 'NPCs (name, spawns, zone, friendly to, title, flags)', 'N', rows(npcs, NF))
sizes['Objects'] = write('Objects.lua', 'objects (name, spawns)', 'O', rows(objects, OF))
sizes['Items'] = write('Items.lua', 'items (name, dropped by NPCs and objects, class, subclass, sold by)', 'I', rows(items, IF))
sizes['XP'] = write('XP.lua', 'quest XP (quest level, base XP)', 'XP', xp, per=2000)
sizes['Zones'] = write('Zones.lua', 'area -> map', 'AREA', area_to_map, per=2000)
with open(os.path.join(OUT, 'Data', 'Zones.lua'), 'a', encoding='ascii') as fh:
    fh.write('RL.DATA.DUNGEONS = %s\n' % lua(dun))
POS = {'Quest': QF, 'Npc': NF, 'Object': OF, 'Item': IF}
def positional(side):
    out = {}
    for ent, d in fixes[side].items():
        fields = POS[ent]
        for id, fx in d.items():
            row = {}
            for f, v in fx.items():
                if f in fields:
                    if ent in ('Npc', 'Object') and f in (7, 4) and fields[0] == 1 and ((ent == 'Npc' and f == 7) or (ent == 'Object' and f == 4)):
                        v = cap_spawns(v)
                    row[fields.index(f) + 1] = v
            if row: out.setdefault(ent, {})[id] = row
    return out
fixes = {'A': positional('A'), 'H': positional('H')}
with open(os.path.join(OUT, 'Data', 'Fixes.lua'), 'w', encoding='ascii') as fh:
    fh.write(HEAD % 'the per-side corrections (Horde and Alliance values that differ), by field number')
    fh.write('RL.DATA.FIX = { A = %s, H = %s }\n' % (lua(fixes['A']), lua(fixes['H'])))
sizes['Fixes'] = os.path.getsize(os.path.join(OUT, 'Data', 'Fixes.lua'))
print({k: '%.1f MB' % (v / 1e6) for k, v in sizes.items()})
print(json.dumps({'quests': len(quests), 'npcs': len(npcs), 'objects': len(objects), 'items': len(items), 'xp': len(xp),
           'areas': len(area_to_map), 'dungeons': len(dun), 'fixesA': {e: len(v) for e, v in fixes['A'].items()},
           'fixesH': {e: len(v) for e, v in fixes['H'].items()}}))

# NPC and object map points are packed into strings (see packspawns.py and Data/Lib.lua)
import subprocess
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'packspawns.py'), OUT], check=True)
