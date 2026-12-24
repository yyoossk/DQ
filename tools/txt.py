H="あいうえおかきくけこさしすせそたちつってとなにぬねのはひふへほまみむめもやゃゆゅよょらりるれろわをん"
K="アァイィウゥエェオォカキクケコサシスセソタチツッテトナニヌネノハヒフヘホマミムメモヤャユュヨョラリルレロワヲン"
T={}
for i in range(10): T[i]=str(i)
for i in range(26): T[0x0A+i]=chr(65+i)
for i,c in enumerate(H): T[0x24+i]=c
for i,c in enumerate(K): T[0x56+i]=c
T.update({0x8D:'゛',0x8E:'゜',0x8F:'。',0x90:'　',0x96:'「',0x97:'」',0x98:'？',0x99:'！',0x9B:'・',0x9C:'ー',0x9D:'～',0x9E:'／',0x9F:'＊',0xA0:'（',0xA1:'）',0xA2:'＋',0xA3:'：',0xA4:'…',0xA7:'♂',0xA8:'♀'})
DK={'゛':{'か':'が','き':'ぎ','く':'ぐ','け':'げ','こ':'ご','さ':'ざ','し':'じ','す':'ず','せ':'ぜ','そ':'ぞ','た':'だ','ち':'ぢ','つ':'づ','て':'で','と':'ど','は':'ば','ひ':'び','ふ':'ぶ','へ':'べ','ほ':'ぼ'},'゜':{'は':'ぱ','ひ':'ぴ','ふ':'ぷ','へ':'ぺ','ほ':'ぽ'}}
def dec(bs):
    out=''
    for b in bs:
        if b==0xF0: break
        c=T.get(b,'{%02X}'%b)
        if c in DK and out:
            p=out[-1]; k=p
            if 'ァ'<=p<='ヶ': k=chr(ord(p)-0x60)
            r=DK[c].get(k)
            if r: out=out[:-1]+(r if k==p else chr(ord(r)+0x60)); continue
        out+=c
    return out
REV={}
for k,v in T.items(): REV.setdefault(v,k)
def enc(s):
    out=[]
    for ch in s:
        if ch in REV: out.append(REV[ch]); continue
        base=None
        for mk,tbl in DK.items():
            for a,b in tbl.items():
                if ch==b: base=(a,mk)
                if ch==chr(ord(b)+0x60): base=(chr(ord(a)+0x60),mk)
        if base: out+= [REV[base[0]], REV[base[1]]]; continue
        raise KeyError(ch)
    return bytes(out)
d=open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','b.gbc'),'rb').read()
def monname(sp):
    o=0x41*0x4000; p=o+(d[o+0x34C+2*sp]|d[o+0x34D+2*sp]<<8)-0x4000
    return dec(d[p:p+12])
if __name__=='__main__':
    import sys
    for a in sys.argv[1:]: print(a, monname(int(a,16)))

def locate(mid):
    hi,e=mid>>8,mid&0xff
    if hi==0: return (0x42,0,e) if e<0xE2 else (0x43,0,e-0xE2)
    if hi==1: return (0x43,1,e) if e<0x98 else (0x44,0,e-0x98)
    if hi==2: return (0x44,1,e) if e<0x44 else (0x45,0,e-0x44)
    if hi==3: return (0x46,0,e) if e<0xC8 else (0x47,0,e-0xC8)
    if hi==4: return (0x47,1,e) if e<0x74 else (0x48,0,e-0x74)
    if hi==5: return (0x48,1,e) if e<0x12 else (0x49,0,e-0x12) if e<0xE0 else (0x4A,0,e-0xE0)
    if hi==6: return (0x4A,1,e)
    if hi==7: return (0x4A,2,e) if e<0xC0 else (0x4B,0,e-0xC0)
    if hi==8: return (0x4B,1,e) if e<0x68 else (0x4E,0,e-0x68)
    if hi==9: return (0x4E,1,e)
def rw(b,a): o=b*0x4000+a-0x4000; return d[o]|d[o+1]<<8
def msgaddr(mid):
    b,t,i=locate(mid)
    tt=rw(b,0x401C+2*t); p=rw(b,tt+2*i); return b,p
def msg(mid,n=200):
    b,p=msgaddr(mid); o=b*0x4000+p-0x4000
    bs=d[o:o+n]; out=''
    for x in bs:
        if x==0xF0: break
        if x in (0xEF,): out+='/'; continue
        if x==0xEE: continue
        if x==0xFA: out+='▼'; continue
        if x==0xF7: out+='|'; continue
        out+=dec(bytes([x])) if x in T else '{%02X}'%x
    # fix dakuten
    return fixdk(out)
def fixdk(s):
    out=''
    for c in s:
        if c in DK and out:
            p=out[-1]; k=p
            if 'ァ'<=p<='ヶ': k=chr(ord(p)-0x60)
            r=DK[c].get(k)
            if r: out=out[:-1]+(r if k==p else chr(ord(r)+0x60)); continue
        out+=c
    return out
