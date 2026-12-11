"""Parses Lua table literals and simple expressions as DATA (no Lua is run)."""
import re

class ClassMap(dict): pass
class Unknown(Exception): pass

TOK = re.compile(r'''\s+|--\[(=*)\[.*?\]\1\]|--[^\n]*|(?P<num>0x[0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?)|(?P<str>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|(?P<lstr>\[(=*)\[.*?\]\5\])|(?P<name>[A-Za-z_][A-Za-z0-9_]*)|(?P<op>==|~=|<=|>=|\.\.|[{}\[\]()=,;.+\-*/:#<>])''', re.S)

def tokens(s):
    out, i = [], 0
    while i < len(s):
        m = TOK.match(s, i)
        if not m: raise Unknown('bad char %r at %d' % (s[i], i))
        i = m.end()
        if m.group('num'): out.append(('num', float(m.group('num')) if ('.' in m.group('num') or 'e' in m.group('num').lower()) and not m.group('num').startswith('0x') else int(m.group('num'), 0)))
        elif m.group('str'):
            out.append(('str', bytes(m.group('str')[1:-1], 'utf-8').decode('unicode_escape').encode('latin-1').decode('utf-8', 'replace')))
        elif m.group('lstr'):
            t = m.group('lstr'); k = t.index('[', 1) + 1; out.append(('str', t[k:-k]))
        elif m.group('name'): out.append(('name', m.group('name')))
        elif m.group('op'): out.append(('op', m.group('op')))
    return out

class Parser:
    def __init__(self, toks, env):
        self.t, self.i, self.env = toks, 0, env
    def peek(self, k=0):
        return self.t[self.i + k] if self.i + k < len(self.t) else (None, None)
    def take(self, v=None):
        tok = self.t[self.i]; self.i += 1
        if v is not None and tok[1] != v: raise Unknown('expected %s got %s' % (v, tok))
        return tok
    def expr(self):
        v = self.term()
        while self.peek()[1] in ('+', '-'):
            op = self.take()[1]; w = self.term()
            if not isinstance(v, (int, float)) or not isinstance(w, (int, float)): raise Unknown('arith')
            v = v + w if op == '+' else v - w
        return v
    def term(self):
        k, v = self.peek()
        if k == 'num': self.take(); return v
        if k == 'str': self.take(); return v
        if v == '-': self.take(); x = self.term(); return -x
        if v == '{': return self.table()
        if v == '(':
            self.take(); x = self.expr(); self.take(')')
            if self.peek()[1] == '[':
                self.take(); key = self.expr_name(); self.take(']')
                if key == 'playerClass' and isinstance(x, dict): return ClassMap(x)
                raise Unknown('index ' + str(key))
            return x
        if k == 'name':
            if v == 'true': self.take(); return True
            if v == 'false': self.take(); return False
            if v == 'nil': self.take(); return None
            path = [self.take()[1]]
            while self.peek()[1] == '.':
                self.take(); path.append(self.take()[1])
            if self.peek()[1] in ('(', ':'): raise Unknown('call ' + '.'.join(path))
            key = '.'.join(path)
            if self.peek()[1] == '[':
                self.take(); idx = self.expr(); self.take(']')
                key = '%s[%s]' % (key, idx)
            if key in self.env: return self.env[key]
            raise Unknown('name ' + key)
        raise Unknown('term %s' % (self.peek(),))
    def expr_name(self):
        k, v = self.take(); return v
    def table(self):
        self.take('{'); arr, d = [], {}
        while self.peek()[1] != '}':
            if self.peek()[1] == '[':
                self.take(); key = self.expr(); self.take(']'); self.take('='); d[key] = self.expr()
            elif self.peek()[0] == 'name' and self.peek(1)[1] == '=' and self.peek(1)[1] != '==':
                key = self.take()[1]; self.take('='); d[key] = self.expr()
            else:
                arr.append(self.expr())
            if self.peek()[1] in (',', ';'): self.take()
        self.take('}')
        for n, x in enumerate(arr, 1): d[n] = x
        return d
    def entries(self):
        """Top-level table of [id] = {...} entries, parsed one at a time; failures are reported, not fatal."""
        self.take('{'); out, bad = {}, []
        while self.peek()[1] != '}':
            start = self.i
            try:
                self.take('['); key = self.expr(); self.take(']'); self.take('='); val = self.expr()
                out[key] = val
            except Unknown as e:
                # skip to the matching end of this entry
                self.i = start; depth = 0
                while True:
                    tok = self.take()[1]
                    if tok == '{': depth += 1
                    elif tok == '}':
                        depth -= 1
                        if depth == 0: break
                bad.append(str(e))
            if self.peek()[1] in (',', ';'): self.take()
        self.take('}')
        return out, bad

def local_table(src, name, env):
    m = re.search(r'local\s+%s\s*=\s*\{' % re.escape(name), src)
    if not m: return None, ['missing ' + name]
    toks = tokens(src[m.end() - 1:])
    return Parser(toks, env).entries()

def return_table(src, func, env):
    m = re.search(r'function\s+[A-Za-z_]+:%s\s*\(\)' % func, src)
    if not m: return {}, []
    r = re.search(r'return\s*\{', src[m.end():])
    if not r: return {}, []
    toks = tokens(src[m.end() + r.end() - 1:])
    return Parser(toks, env).entries()

def enum_block(src, tname):
    """NAME = number pairs inside `<anything>.tname = {` ... `}` (flat)."""
    m = re.search(r'%s\s*=\s*\{' % re.escape(tname), src)
    if not m: return {}
    depth, j = 1, m.end()
    while depth:
        c = src[j]
        if c == '{': depth += 1
        elif c == '}': depth -= 1
        j += 1
    body = re.sub(r'--[^\n]*', '', src[m.end():j - 1])
    return {k: int(v) for k, v in re.findall(r'([A-Z_][A-Z0-9_]*)\s*=\s*(-?\d+)', body)}
