# Reads quest_template from a CMaNGOS classic-db dump and prints {questId: (money, moneyMaxLevel, rewItems...)} as JSON
import re, sys, json
src = open(sys.argv[1], encoding='latin-1').read()
m = re.search(r"CREATE TABLE `quest_template` \((.*?)\) ENGINE", src, re.S)
cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
def tuples(s, i):
    out = []
    n = len(s)
    while i < n:
        while i < n and s[i] in ' ,\n\r\t': i += 1
        if i >= n or s[i] == ';': break
        assert s[i] == '(', s[i:i+50]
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
rows = []
for mm in re.finditer(r"INSERT INTO `quest_template` VALUES ", src):
    r, _ = tuples(src, mm.end()); rows += r
ix = {c: k for k, c in enumerate(cols)}
print(len(cols), len(rows), [c for c in cols if 'Money' in c or c.startswith('RewItem') or c.startswith('RewChoice')], file=sys.stderr)
out = {}
for r in rows:
    if len(r) != len(cols): continue
    q = int(r[ix['entry']])
    out[q] = {'money': int(r[ix['RewOrReqMoney']]), 'maxlvl': int(r[ix['RewMoneyMaxLevel']]), 'lvl': int(r[ix['QuestLevel']]),
              'items': [(int(r[ix['RewItemId%d' % k]]), int(r[ix['RewItemCount%d' % k]])) for k in range(1, 5) if int(r[ix['RewItemId%d' % k]])],
              'choice': [(int(r[ix['RewChoiceItemId%d' % k]]), int(r[ix['RewChoiceItemCount%d' % k]])) for k in range(1, 7) if int(r[ix['RewChoiceItemId%d' % k]])]}
json.dump(out, open(sys.argv[2], 'w'))
# item sell prices
m = re.search(r"CREATE TABLE `item_template` \((.*?)\) ENGINE", src, re.S)
icols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
irows = []
for mm in re.finditer(r"INSERT INTO `item_template` VALUES ", src):
    r, _ = tuples(src, mm.end()); irows += r
ii = {c: k for k, c in enumerate(icols)}
sell = {int(r[ii['entry']]): int(r[ii['SellPrice']]) for r in irows if len(r) == len(icols)}
print(len(sell), 'items', file=sys.stderr)
json.dump(sell, open(sys.argv[2].replace('.json', '_sell.json'), 'w'))
