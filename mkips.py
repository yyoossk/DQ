import os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
import sys,zlib
a=open('a.gbc','rb').read(); b=open('b.gbc','rb').read(); o=open('out/dqm_kai.gbc','rb').read()
assert len(a)==len(b)==len(o)
diff=[i for i in range(len(o)) if o[i]!=a[i] or o[i]!=b[i]]
recs=[];i=0
while i<len(diff):
    s=diff[i];e=s
    while i+1<len(diff) and diff[i+1]-e<=6: i+=1; e=diff[i]
    i+=1
    for p in range(s,e+1,0xFFFF):
        q=min(e+1,p+0xFFFF); recs.append((p,o[p:q]))
out=bytearray(b'PATCH')
for p,d in recs:
    assert p!=0x454F46
    out+=p.to_bytes(3,'big')+len(d).to_bytes(2,'big')+d
out+=b'EOF'
open('out/patch.ips','wb').write(out)
def apply(rom,ips):
    r=bytearray(rom);k=5
    while ips[k:k+3]!=b'EOF':
        p=int.from_bytes(ips[k:k+3],'big');n=int.from_bytes(ips[k+3:k+5],'big');k+=5
        r[p:p+n]=ips[k:k+n];k+=n
    return bytes(r)
ra=apply(a,out);rb=apply(b,out)
print(len(out),'bytes', ra==o, rb==o, hex(zlib.crc32(o)))
