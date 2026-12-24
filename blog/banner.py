from PIL import Image, ImageDraw, ImageFont
import glob, random
def nat(f,side):
    a=Image.open(f); a=a.crop((0,0,320,288)) if side==0 else a.crop((336,0,656,288))
    return a.resize((160,144),Image.NEAREST)
title=nat(glob.glob('img/01*')[0],0)
bg=title.getpixel((1,1)); px=title.load(); xs=[];ys=[]
for y in range(144):
    for x in range(160):
        if px[x,y]!=bg: xs.append(x); ys.append(y)
logo=title.crop((min(xs)-2,min(ys)-2,max(xs)+3,max(ys)+3))
W,H=720,350
im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
for y in range(H):
    t=y/H; d.line([(0,y),(W,y)],fill=(int(14+20*t),int(30+40*t),int(80+60*t)))
random.seed(3)
for _ in range(90):
    x,y=random.randrange(W),random.randrange(H); r=random.choice([1,1,1,2]); d.ellipse([x,y,x+r,y+r],fill=(220,230,255))
L=logo.resize((logo.size[0]*2,logo.size[1]*2),Image.NEAREST)
lx,ly=24,20
d.rounded_rectangle([lx-8,ly-8,lx+L.size[0]+8,ly+L.size[1]+8],radius=10,fill=(232,163,23))
d.rectangle([lx-2,ly-2,lx+L.size[0]+1,ly+L.size[1]+1],fill=bg); im.paste(L,(lx,ly))
F=lambda s: ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc',s,index=0)
x0=lx+L.size[0]+30
def ol(xy,txt,font,fill,w=4): d.text(xy,txt,font=font,fill=fill,stroke_width=w,stroke_fill=(10,20,60))
fs=30
while F(fs).getlength('テリーのワンダーランド')>W-x0-16: fs-=1
ol((x0,20),'ドラゴンクエストモンスターズ',F(min(20,int(fs*0.6))),(255,255,255))
ol((x0,50),'テリーのワンダーランド',F(fs),(255,214,90))
d.rounded_rectangle([x0,98,x0+180,138],radius=8,fill=(232,163,23))
d.text((x0+16,98),'改良パッチ',font=F(28),fill=(20,30,80))
th=[nat(glob.glob('img/04*')[0],0),nat(glob.glob('img/11*')[0],0),nat(glob.glob('img/16*')[0],1),nat(glob.glob('img/02*')[0],1)]
y=max(ly+L.size[1]+8,140)+20
for i,t in enumerate(th):
    x=24+i*168; d.rectangle([x-3,y-3,x+162,y+146],fill=(232,163,23)); im.paste(t,(x,y))
im.crop((0,0,W,y+164)).save('img/banner.png')
