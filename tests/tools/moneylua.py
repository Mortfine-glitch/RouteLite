# Writes RouteLite/Data/Money.lua: for each quest RouteLite knows, {coin, vendor value of the item rewards} in copper.
# usage: moneylua.py qm.json qm_sell.json RouteLite/Data
import json, sys, os, re
qm = json.load(open(sys.argv[1])); sell = {int(k): v for k, v in json.load(open(sys.argv[2])).items()}
data = sys.argv[3]
known = set(int(x) for x in re.findall(r"^t\[(\d+)\]=", open(os.path.join(data, 'Quests.lua'), encoding='latin-1').read(), re.M))
out = []
for k in sorted(qm, key=int):
    q = int(k)
    if q not in known: continue
    v = qm[k]
    coin = max(0, v['money'])
    items = sum(sell.get(i, 0) * max(1, c) for i, c in v['items'])
    best = max([sell.get(i, 0) * max(1, c) for i, c in v['choice']] or [0])
    worth = items + best
    out.append(('t[%d]={%d,%d}' % (q, coin, worth)) if (coin or worth) else ('t[%d]=Z' % q))
hdr = ("-- RouteLite quest data, quest rewards in copper: { coin, vendor value of the reward items (the best choice when you pick one) }.\n-- Z = a quest that gives neither. A quest missing here (most of them newer than 1.12) has no known figure.\n"
       "-- Built by RouteLite from the CMaNGOS Classic-DB (GPLv3, see Data/CREDITS.txt). Generated file: do not edit by hand.\n"
       "local _, RL = ...\nRL.DATA = RL.DATA or {}\nRL.DATA.MONEY = RL.DATA.MONEY or {}\ndo local t = RL.DATA.MONEY; local Z = { 0, 0 }; (function()\n")
open(os.path.join(data, 'Money.lua'), 'w').write(hdr + "\n".join(out) + "\nend)() end\n")
print(len(known), 'quests known,', len(out), 'with a reward value', file=sys.stderr)
