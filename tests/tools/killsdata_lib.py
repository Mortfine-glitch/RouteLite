import re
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
def table_rows(src, name):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\) ENGINE" % name, src, re.S)
    cols = re.findall(r"^\s*`(\w+)`", m.group(1), re.M)
    rows = []
    for mm in re.finditer(r"INSERT INTO `%s` VALUES " % name, src):
        r, _ = tuples(src, mm.end()); rows += r
    ix = {c: k for k, c in enumerate(cols)}
    return [{c: r[ix[c]] for c in cols} for r in rows if len(r) == len(cols)]
