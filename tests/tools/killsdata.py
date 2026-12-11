# Writes RouteLite/Data/Kills.lua from a CMaNGOS Classic-DB dump: for each quest RouteLite knows, the mobs to kill
# (and how many) and the mobs that drop its quest items (how many items, drop chance), plus those mobs' levels.
# usage: killsdata.py full.sql RouteLite/Data
import re, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
src = open(sys.argv[1], encoding='latin-1').read()
data = sys.argv[2]
def tuples(s, i):
    out = []; n = len(s)
    while i < n:
        while i < n and s[i] in ' ,\n\r\t': i += 1
        if i >= n or s[i] == ';': break
        i += 1; row = []; cur = ''; inq = False
        while True:
            c = s[i]
            if inq:
                if c == '\\': cur += s[i+1]; i += 2; continue
                if c == "'": inq = False; i += 1; continue
                cur += c; i += 1; continue
            if c == "'": inq = True; i += 1; continue
            if c == ',': row.append(cur); cur = ''; i += 1; continue
            if c == ')': row.append(cur); i += 1; break
            cur += c; i += 1
        out.append(row)
    return out, i
def table(name):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % name, src, re.S)
    cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    rows = []
    for mm in re.finditer(r"INSERT INTO `%s` VALUES " % name, src):
        r, _ = tuples(src, mm.end()); rows += r
    ix = {c: k for k, c in enumerate(cols)}
    return [{c: r[ix[c]] for c in cols} for r in rows if len(r) == len(cols)]
quests = table('quest_template'); ct = table('creature_template'); loot = table('creature_loot_template'); spawns = table('creature')
known = set(int(x) for x in re.findall(r"^t\[(\d+)\]=", open(os.path.join(data, 'Quests.lua'), encoding='latin-1').read(), re.M))
spawned = {}
for s in spawns: spawned[int(s['id'])] = spawned.get(int(s['id']), 0) + 1
mob = {int(c['Entry']): c for c in ct}
credit = {}
for c in ct:
    for k in ('KillCredit1', 'KillCredit2'):
        v = int(c[k])
        if v: credit.setdefault(v, []).append(int(c['Entry']))
lootBy = {}   # loot id -> [(item, chance)]
for l in loot:
    if int(l['mincountOrRef']) < 0: continue
    lootBy.setdefault(int(l['entry']), []).append((int(l['item']), abs(float(l['ChanceOrQuestChance']))))
dropsOf = {}  # item -> [(creature, chance)]
for e, c in mob.items():
    lid = int(c['LootId'])
    if not lid or e not in spawned: continue
    for item, ch in lootBy.get(lid, []):
        if ch > 0: dropsOf.setdefault(item, []).append((e, ch))
used = set(); out = []
for q in quests:
    qid = int(q['entry'])
    if qid not in known: continue
    objs = []
    for k in range(1, 5):
        cid, cnt, spell = int(q['ReqCreatureOrGOId%d' % k]), int(q['ReqCreatureOrGOCount%d' % k]), int(q['ReqSpellCast%d' % k])
        if cid <= 0 or cnt <= 0 or spell: continue
        real = [cid] if cid in spawned else [e for e in credit.get(cid, []) if e in spawned]
        if not real: continue
        if int(mob[real[0]]['NpcFlags']) and int(mob[real[0]]['MinLevel']) == 0: continue
        objs.append('{%d,%d}' % (real[0], cnt)); used.add(real[0])
    for k in range(1, 5):
        item, cnt = int(q['ReqItemId%d' % k]), int(q['ReqItemCount%d' % k])
        if not item or cnt <= 0: continue
        src_ = [d for d in dropsOf.get(item, []) if d[1] >= 1]
        if not src_: continue
        best = max(src_, key=lambda d: (d[1], spawned.get(d[0], 0)))
        objs.append('{%d,%d,%d}' % (best[0], cnt, max(1, round(best[1])))); used.add(best[0])
    if objs: out.append('t[%d]={%s}' % (qid, ','.join(objs)))
lv = []
for e in sorted(used):
    c = mob[e]
    rank = int(c['Rank']); elite = 1 if rank in (1, 2, 3) else 0
    xpm = float(c['ExperienceMultiplier'] or 1)
    lv.append('m[%d]={%d,%d%s}' % (e, int(c['MinLevel']), int(c['MaxLevel']), (',1' if elite else (',0' if xpm == 0 else ''))))
hdr = ("-- RouteLite quest data, kills: per quest { mob, how many to kill } and { mob, how many items, drop chance in % } for\n"
       "-- the quest items a mob drops (the mob with the best chance), and per mob { min level, max level, 1 = elite }\n"
       "-- (0 in third place = gives no XP). Built by RouteLite's tools/killsdata.py from the CMaNGOS Classic-DB (GPLv3, see\n"
       "-- Data/CREDITS.txt). Generated file: do not edit by hand.\n"
       "local _, RL = ...\nRL.DATA = RL.DATA or {}\nRL.DATA.KILLS = RL.DATA.KILLS or {}\nRL.DATA.MOBLVL = RL.DATA.MOBLVL or {}\n")
body = ("do local t = RL.DATA.KILLS; (function()\n" + "\n".join(out) + "\nend)() end\n"
        "do local m = RL.DATA.MOBLVL; (function()\n" + "\n".join(lv) + "\nend)() end\n")
open(os.path.join(data, 'Kills.lua'), 'w').write(hdr + body)
print(len(out), 'quests with kills or drops,', len(lv), 'mobs', file=sys.stderr)
