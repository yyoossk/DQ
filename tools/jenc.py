import re
tab={}
for i,c in enumerate("0123456789"): tab[c]=i
for i,c in enumerate("あいうえおかきくけこさしすせそたちつってとなにぬねのはひふへほまみむめもやゃゆゅよょらりるれろわをん"): tab[c]=0x24+i
for i,c in enumerate("アァイィウゥエェオォカキクケコサシスセソタチツッテトナニヌネノハヒフヘホマミムメモヤャユュヨョラリルレロワヲン"): tab[c]=0x56+i
D="がぎぐげござじずぜぞだぢづでどばびぶべぼガギグゲゴザジズゼゾダヂヅデドバビブベボ"
B="かきくけこさしすせそたちつてとはひふへほカキクケコサシスセソタチツテトハヒフヘホ"
P="ぱぴぷぺぽパピプペポ"; PB="はひふへほハヒフヘホ"
def enc(t):
    o=[]
    for c in t:
        if c in D: o+=[tab[B[D.index(c)]],0x8D]
        elif c in P: o+=[tab[PB[P.index(c)]],0x8E]
        elif c=='ー': o.append(0x9C)
        elif c==' ': o.append(0x90)
        elif c=='。': o.append(0x8F)
        else: o.append(tab[c])
    return bytes(o)
def find(d,t):
    e=enc(t.replace(' ',''))
    pat=b''.join(re.escape(bytes([x]))+b'\x90?' for x in e)
    return [m.start() for m in re.finditer(pat,d)]
def ad(x): return '%02X:%04X'%(x//0x4000,x%0x4000+(0x4000 if x>=0x4000 else 0))
inv={v:k for k,v in tab.items()}
def dec(b):
    s=''
    for x in b:
        if x==0x8D: s+='゛'
        elif x==0x8E: s+='゜'
        elif x==0x90: s+=' '
        elif x==0x9C: s+='ー'
        elif x in inv: s+=inv[x]
        else: s+='{%02X}'%x
    return s
def off(b,a): return b*0x4000+a-0x4000 if b else a
