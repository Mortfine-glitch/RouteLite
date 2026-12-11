import os, sys, re
sys.path.insert(0, sys.argv[1])
ROOT = sys.argv[2]
from decode import Store
S = Store(os.path.join(ROOT, 'QuestieDB_Forever.toc'))
def norm(v):
    if isinstance(v,(bytes,bytearray)): return v.decode('utf-8','replace')
    if isinstance(v,list): return [norm(x) for x in v]
    if isinstance(v,dict): return {k: norm(x) for k,x in v.items()}
    return v
out = {}
for id in S.ids('Quest'):
    row = S.row('Quest', id)
    if row is None: continue
    if isinstance(row, list): row = {i+1: v for i,v in enumerate(row) if v is not None}
    p0 = row; row = norm(row); p = p0.get('p', p0.get(b'p', 0))
    if (p >> 17) & 1:
        v = norm(S.field('Quest', id, 18))
        if isinstance(v, dict): v = [v.get(1), v.get(2)]
        if v and v[0]: out[id] = (int(v[0]), int(v[1] or 0))
print(len(out))
import collections; print(collections.Counter(s for s,_ in out.values()).most_common())
print(list(out.items())[:10])
import json; json.dump(out, open('/tmp/rlscripts/qskill.json','w'))
