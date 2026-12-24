# 小さな LR35902 アセンブラ（担当I用）。asm(src, org) -> (bytes, labels)
import re
R8 = {'b':0,'c':1,'d':2,'e':3,'h':4,'l':5,'(hl)':6,'a':7}
R16 = {'bc':0,'de':1,'hl':2,'sp':3}
R16P = {'bc':0,'de':1,'hl':2,'af':3}
CC = {'nz':0,'z':1,'nc':2,'c':3}
ALU = {'add':0,'adc':1,'sub':2,'sbc':3,'and':4,'xor':5,'or':6,'cp':7}

def num(s, L, pc, need):
    s = s.strip()
    if s in L: return L[s]
    try:
        return int(eval(s.replace('$','0x'), {}, dict(L)))
    except Exception:
        if need: raise
        return 0

def asm(src, org, extern=None):
    lines = []
    for raw in src.split('\n'):
        l = raw.split(';')[0].strip()
        if l: lines.append(l)
    L = dict(extern or {})
    for npass in (0, 1):
        pc = org; out = bytearray()
        for l in lines:
            me = re.match(r'^([A-Za-z_][\w]*)\s*=\s*(.+)$', l)
            if me:
                L[me.group(1)] = num(me.group(2), L, pc, True); continue
            m = re.match(r'^([A-Za-z_.][\w.]*):\s*(.*)$', l)
            if m:
                if npass == 0: L[m.group(1)] = pc
                l = m.group(2).strip()
                if not l: continue
            b = enc(l, L, pc, npass == 1)
            out += b; pc += len(b)
    return bytes(out), L

def enc(l, L, pc, need):
    sp = l.split(None, 1); op = sp[0].lower(); args = [a.strip() for a in sp[1].split(',')] if len(sp) > 1 else []
    al = [a.lower() for a in args]
    N = lambda s: num(s, L, pc, need)
    if op == 'db': return bytes([N(a) & 255 for a in args])
    if op == 'dw':
        o = bytearray()
        for a in args: v = N(a); o += bytes([v & 255, (v >> 8) & 255])
        return bytes(o)
    if op == 'ds': return bytes([0xFF] * N(args[0]))
    if op == 'nop': return b'\x00'
    if op == 'ret':
        if not args: return b'\xc9'
        return bytes([0xC0 | CC[al[0]] << 3])
    if op == 'reti': return b'\xd9'
    if op == 'di': return b'\xf3'
    if op == 'ei': return b'\xfb'
    if op == 'scf': return b'\x37'
    if op == 'ccf': return b'\x3f'
    if op == 'cpl': return b'\x2f'
    if op == 'rst': return bytes([0xC7 | N(args[0])])
    if op == 'jp':
        if al[0] == 'hl' or al[0] == '(hl)': return b'\xe9'
        if len(args) == 2: v = N(args[1]); return bytes([0xC2 | CC[al[0]] << 3, v & 255, v >> 8])
        v = N(args[0]); return bytes([0xC3, v & 255, (v >> 8) & 255])
    if op == 'call':
        if len(args) == 2: v = N(args[1]); return bytes([0xC4 | CC[al[0]] << 3, v & 255, (v >> 8) & 255])
        v = N(args[0]); return bytes([0xCD, v & 255, (v >> 8) & 255])
    if op == 'jr':
        if len(args) == 2: c = 0x20 | CC[al[0]] << 3; t = N(args[1])
        else: c = 0x18; t = N(args[0])
        d = t - (pc + 2)
        if need and not -128 <= d <= 127: raise ValueError('jr range: ' + l)
        return bytes([c, d & 255])
    if op in ('push', 'pop'):
        return bytes([(0xC5 if op == 'push' else 0xC1) | R16P[al[0]] << 4])
    if op in ('inc', 'dec'):
        a = al[0]
        if a in R16: return bytes([(0x03 if op == 'inc' else 0x0B) | R16[a] << 4])
        return bytes([(0x04 if op == 'inc' else 0x05) | R8[a] << 3])
    if op in ALU:
        if op in ('add', 'adc', 'sbc') and len(args) == 2:
            if al[0] == 'hl': return bytes([0x09 | R16[al[1]] << 4])
            a = al[1]
        else:
            a = al[-1]
        if a in R8: return bytes([0x80 | ALU[op] << 3 | R8[a]])
        return bytes([0xC6 | ALU[op] << 3, N(args[-1]) & 255])
    if op in ('bit', 'res', 'set'):
        b = N(args[0]); r = R8[al[1]]; base = {'bit':0x40,'res':0x80,'set':0xC0}[op]
        return bytes([0xCB, base | b << 3 | r])
    if op in ('rlc','rrc','rl','rr','sla','sra','swap','srl'):
        i = ['rlc','rrc','rl','rr','sla','sra','swap','srl'].index(op)
        return bytes([0xCB, i << 3 | R8[al[0]]])
    if op in ('rlca','rrca','rla','rra'): return bytes([{'rlca':7,'rrca':0xf,'rla':0x17,'rra':0x1f}[op]])
    if op == 'ldh':
        if al[0] == 'a': return bytes([0xF0, N(args[1].strip('()')) & 255])
        return bytes([0xE0, N(args[0].strip('()')) & 255])
    if op == 'ld':
        d, s = al
        if d == 'a' and s == '(hl+)': return b'\x2a'
        if d == 'a' and s == '(hl-)': return b'\x3a'
        if d == '(hl+)' and s == 'a': return b'\x22'
        if d == '(hl-)' and s == 'a': return b'\x32'
        if d == 'a' and s == '(bc)': return b'\x0a'
        if d == 'a' and s == '(de)': return b'\x1a'
        if d == '(bc)' and s == 'a': return b'\x02'
        if d == '(de)' and s == 'a': return b'\x12'
        if d == 'sp' and s == 'hl': return b'\xf9'
        if d in R8 and s in R8: return bytes([0x40 | R8[d] << 3 | R8[s]])
        if d in R16: v = N(args[1]); return bytes([0x01 | R16[d] << 4, v & 255, (v >> 8) & 255])
        if d == 'a' and s.startswith('('): v = N(args[1][1:-1]); return bytes([0xFA, v & 255, v >> 8])
        if s == 'a' and d.startswith('('): v = N(args[0][1:-1]); return bytes([0xEA, v & 255, v >> 8])
        if d in R8: return bytes([0x06 | R8[d] << 3, N(args[1]) & 255])
    raise ValueError('cannot assemble: ' + l)
