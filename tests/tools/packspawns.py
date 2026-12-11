"""Pack NPC and object map points into short strings, to save memory in game.
[area]={{25.06,38.2},{-1,-1}} becomes [area]="2506 3820 -100 -100" (coordinates times 100).
Data/Lib.lua turns them back into tables when a spawn list is read.
Usage: python3 packspawns.py <RouteLite dir>   (run by build.py after it writes the data files)"""
import re, sys, os

NUM = r'-?\d+(?:\.\d+)?'
PAIR = r'\{%s,%s\}' % (NUM, NUM)
ZONE = re.compile(r'((?:\[\d+\]=)?)\{(%s(?:,%s)*)\}' % (PAIR, PAIR))
ONE = re.compile(r'\{(%s),(%s)\}' % (NUM, NUM))

def c(v):
    n = round(float(v) * 100)
    return str(int(n))

def pack_line(line):
    def rep(m):
        pts = ONE.findall(m.group(2))
        return '%s"%s"' % (m.group(1), ' '.join('%s %s' % (c(x), c(y)) for x, y in pts))
    return ZONE.sub(rep, line)

def pack_file(path):
    out = []
    n = 0
    with open(path, encoding='ascii') as fh:
        for line in fh:
            if line.startswith('t['):
                new = pack_line(line)
                if new != line: n += 1
                line = new
            out.append(line)
    with open(path, 'w', encoding='ascii') as fh:
        fh.writelines(out)
    return n

if __name__ == '__main__':
    root = sys.argv[1]
    for name in ('Npcs.lua', 'Objects.lua'):
        p = os.path.join(root, 'Data', name)
        b = os.path.getsize(p)
        n = pack_file(p)
        print(name, 'rows packed', n, 'bytes', b, '->', os.path.getsize(p))
