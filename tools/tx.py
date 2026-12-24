cs="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZあいうえおかきくけこさしすせそたちつってとなにぬねのはひふへほまみむめもやゃゆゅよょらりるれろわをんアァイィウゥエェオォカキクケコサシスセソタチツッテトナニヌネノハヒフヘホマミムメモヤャユュヨョラリルレロワヲン゛゜。"
T={i:c for i,c in enumerate(cs)}
T.update({0x90:' ',0x91:'ぁ',0x92:'ぃ',0x93:'ぅ',0x94:'ぇ',0x95:'ぉ',0x96:'「',0x97:'」',0x98:'？',0x99:'！',0x9a:'.',0x9b:'・',0x9c:'ー',0x9d:'～',0x9e:'／',0x9f:'＊',0xa0:'（',0xa1:'）',0xa2:'＋',0xa3:'：',0xa4:'…'})
def dec(b): return ''.join(T.get(x,'{%02X}'%x) for x in b)
DAK={}
for k,v in zip("かきくけこさしすせそたちつてとはひふへほカキクケコサシスセソタチツテトハヒフヘホウ","がぎぐげござじずぜぞだぢづでどばびぶべぼガギグゲゴザジズゼゾダヂヅデドバビブベボヴ"): DAK[k]=v
HAN={}
for k,v in zip("はひふへほハヒフヘホ","ぱぴぷぺぽパピプペポ"): HAN[k]=v
def dec2(b):
    s=''
    for x in b:
        if x==0x8D and s and s[-1] in DAK: s=s[:-1]+DAK[s[-1]]
        elif x==0x8E and s and s[-1] in HAN: s=s[:-1]+HAN[s[-1]]
        else: s+=T.get(x,'{%02X}'%x)
    return s
INV={}
for i,c in T.items(): INV.setdefault(c,i)
def enc(s):
    out=[]
    for ch in s:
        if ch in INV: out.append(INV[ch]); continue
        for k,v in DAK.items():
            if v==ch: out+= [INV[k],0x8D]; break
        else:
            for k,v in HAN.items():
                if v==ch: out+=[INV[k],0x8E]; break
            else: raise KeyError(ch)
    return bytes(out)
