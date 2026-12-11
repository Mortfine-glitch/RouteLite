"""Reads QuestieDB's baked TOC metadata as data (base64 + CBOR, ID lists zlib/deflate). Executes nothing from it."""
import base64, zlib, struct, sys, re

def cbor(b, i=0):
    ib = b[i]; mt, ai = ib >> 5, ib & 31; i += 1
    def arg(ai, i):
        if ai < 24: return ai, i
        n = {24: 1, 25: 2, 26: 4, 27: 8}[ai]
        return int.from_bytes(b[i:i+n], 'big'), i + n
    if mt == 7:
        if ai == 20: return False, i
        if ai == 21: return True, i
        if ai in (22, 23): return None, i
        if ai == 25:
            import numpy  # unlikely
        if ai == 26: return struct.unpack('>f', b[i:i+4])[0], i + 4
        if ai == 27: return struct.unpack('>d', b[i:i+8])[0], i + 8
        if ai == 25:
            h = int.from_bytes(b[i:i+2], 'big'); return struct.unpack('>e', b[i:i+2])[0], i + 2
        raise ValueError('simple %d' % ai)
    if ai == 31:
        raise ValueError('indefinite')
    v, i = arg(ai, i)
    if mt == 0: return v, i
    if mt == 1: return -1 - v, i
    if mt == 2: return b[i:i+v], i + v
    if mt == 3: return b[i:i+v].decode('utf-8', 'replace'), i + v
    if mt == 4:
        out = []
        for _ in range(v):
            x, i = cbor(b, i); out.append(x)
        return out, i
    if mt == 5:
        out = {}
        for _ in range(v):
            k, i = cbor(b, i); x, i = cbor(b, i); out[k] = x
        return out, i
    if mt == 6:
        return cbor(b, i)
    raise ValueError(mt)

def load_toc(path):
    meta = {}
    for line in open(path, encoding='utf-8-sig'):
        if line.startswith('## X-'):
            k, _, v = line[3:].rstrip('\n').partition(': ')
            meta[k] = v
    return meta

class Store:
    def __init__(self, path):
        self.m = load_toc(path)
    def get(self, key):
        v = self.m.get(key)
        if v is None: return None
        mm = re.match(r'^~(\d+)~$', v)
        if mm:
            v = ''.join(self.m[key + '-' + str(i)] for i in range(1, int(mm.group(1)) + 1))
        return v
    def ids(self, ent):
        raw = base64.b64decode(self.get('X-%s-IDS' % ent))
        for w in (15, -15, 31):
            try: data = zlib.decompress(raw, w); break
            except Exception: pass
        return cbor(data)[0]
    def row(self, ent, id):
        s = self.get('X-%s-%d-S' % (ent, id))
        return None if s is None else cbor(base64.b64decode(s))[0]
    def field(self, ent, id, f):
        s = self.get('X-%s-%d-%d' % (ent, id, f))
        return None if s is None else cbor(base64.b64decode(s))[0]
