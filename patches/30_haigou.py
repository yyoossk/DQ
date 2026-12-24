# 担当C：配合・お見合い
#  5) 配合の予告：元のゲームにある（ひみつの まもの以外は 名前と＋値が出る）→ 33) 限界レベルを足す
#  6) 通信お見合いの代わり：ほしふりのほこらの 子どもに話すと、せんとうの まものの「うつしみ」と お見合い
# 12) 孵化を無料に（ほこらの「ふかさせる」と、配合のあとの「このまま ふか」）
# 54) 配合したら すぐ ふか（「ひとばん」を省く。担当FK：「このまま ふか させるかの？」は元のとおり聞く。いいえ→タマゴは牧場へ）
# 13) 配合前の「けっかを きろくしても いいかいのう？」で いいえ → セーブせずに配合
# 75) 子が受け継ぐ特技を出す → 担当HY：予告は 生まれる子だけを 1つの窓に（種族名・NEW・＋値・限界・受け継ぐ特技。30_gen.inc）。
#     親を並べて比べる（70）・親の特技の文はやめた
# 69) おきにいり（担当F の 67 の表の4番）の親がいれば知らせ、「きろく」で いいえ なら配合をやめる
# 56) メニューの「あずかり」から配合したときの流れは 担当AZ（20_azukari.asm ScHai・D2_azquick）。前の「ほこらへ回して元の場所へ戻す」（04:7F40）は消した
import os, subprocess, tempfile, sys
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','tools'))
from txt import enc

HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x63

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def le(a): return [a & 0xFF, a >> 8]

def rw(rom, bank, addr): o = off(bank, addr); return rom[o] | rom[o+1] << 8

SKNAME, NSK, SKMAP = (0x40, 0x6113), 0xDE, (0x16, 0x4874)   # 特技は 00〜D9（DA〜DD は敵だけの特技。表は道具の名前とまじっている）

def write_data(rom):
    """30_gen.inc が使う表と文字列を 30_data.inc に書く（今の ROM から読む）"""
    o = off(*SKNAME); names = []
    for i in range(NSK):
        e = rom.index(0xF0, o); names.append(bytes(rom[o:e])); o = e + 1
    mp = rom[off(*SKMAP):off(*SKMAP) + NSK]
    width = [sum(1 for x in n if x not in (0x8D, 0x8E)) for n in names]
    L = ['; 30_haigou.py が作る（手で書きかえない）', 'DEF NSK EQU $%02X' % NSK]
    db = lambda b: 'db ' + ','.join('$%02X' % x for x in b)
    L.append('SkMap:'); L += ['    ' + db(mp[i:i+16]) for i in range(0, NSK, 16)]
    L.append('SkWidth:'); L += ['    ' + db(width[i:i+16]) for i in range(0, NSK, 16)]
    L.append('SkPtr:'); L += ['    dw sk%d' % i for i in range(NSK)]
    for i, n in enumerate(names): L.append('sk%d: %s' % (i, db(n + b'\xf0')))
    strs = {
        'sStar': S('＊「'), 'sInd': S('　　'), 'sNone': S('なし'),
        # 担当HY：予告の窓（30_gen.inc PvDraw）と文
        'sPv1': S('＊「こんな　まものが　うまれるぞい！'),
        'sPv2': S('　　とくぎは　') + b'\xae\xaf' + S('で　みられるぞ。'),
        'sNEW': S('NEW'), 'sQQ': S('？？？？'), 'sGly': S('＋げんかい'), 'sLab': S('うけつぐ　とくぎ'),
        # 「きろく」の問い（はい／いいえ が文章の窓の右に出るので 1行13字まで）
        'sQ1': S('＊「けっかを　きろくしても'), 'sQ2': S('　　いいかいのう？'),
        'sFav': S('は　おきにいりじゃぞ！'),
        'sFavQ1': S('＊「それでも　きろくして'), 'sFavQ2': S('　　はいごう　するかの？'),
        # お見合い（ほこらの子ども）の「きろく」の前
        'sOm1': S('＊「こんな　まものが　うまれますよ！'),
        'sOm2': S('　　とくぎは　') + b'\xae\xaf' + S('で　みられます。'),
        'sOm3': S('＊「けっかを　きろく'), 'sOm4': S('　　しても　いいですか？'),
        'sCombo': S('＊「いまの　なかまで　つくれる'), 'sNoCombo': S('　　いまは　つくれない'), 'sTo': S('と'),
    }
    for k, v in strs.items(): L.append('%s: %s' % (k, db(v + b'\xf0')))
    # 担当HY：種族名（バンク40 の名前の表 391+種類 番目。F9_species.py と同じ）と ひみつの まものの表（元の 0A:54EF、0 ならひみつ）
    b40 = rom[0x40*0x4000:0x41*0x4000]
    parts, st = [], 0
    for i, x in enumerate(b40):
        if x == 0xF0:
            parts.append(bytes(b40[st:i])); st = i + 1
    L.append('PvNames:')
    L += ['    dw ' + ', '.join('Pn%02X' % k for k in range(j, j+16)) for j in range(0, 256, 16)]
    for k in range(256):
        p = parts[391+k] if k <= 0xDB else b''
        assert len(p) <= 12 and 0xF0 not in p
        L.append('Pn%02X: %s' % (k, db(p + b'\xf0')))
    bk, pl = msgloc(rom, 0x607); o = off(bk, rw(rom, bk, pl))
    L.append('OmiOrig: ' + db(rom[o:rom.index(0xF0, o) + 1]))   # うつしみ でないお見合いの元の文（0607）
    o = off(0x0A, 0x54EF)
    L.append('SecretTab:'); L += ['    ' + db(rom[o+i:o+i+16]) for i in range(0, 256, 16)]
    open(os.path.join(HERE, '30_data_def.inc'), 'w').write(L[0] + '\n' + L[1] + '\n')
    open(os.path.join(HERE, '30_data.inc'), 'w').write('\n'.join([L[0]] + L[2:]) + '\n')

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, '30_haigou.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, '30_haigou.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    syms = {}
    for l in open(sym):
        p = l.split()
        if len(p) == 2 and ':' in p[0]:
            bk, ad = p[0].split(':'); syms[p[1]] = (int(bk, 16), int(ad, 16))
    return b, syms

# ---- 文章
EA, LINE, IND, WAIT, END = b'\xea', b'\xef\xee', b'\x90\x90', b'\xfa\xf7', b'\xf0'
def S(s): return enc(s)
STAR = S('＊「')

NEW_6FF = (EA + STAR + S('うまれたのは　なんと') + LINE + IND + b'\xf9\x20' + S('のタマゴじゃ！') + WAIT + LINE +
           STAR + S('このまま　ふか　させるかの？') + b'\xff' + END)
NEW_704 = (EA + STAR + S('この　タマゴを') + LINE + IND + S('ふかさせても　いいんじゃな？') + END)
# うつしみ お見合い（バンク4A の空きに置く）
M_671 = EA + STAR + b'\xf9\x00' + S('の　うつしみと') + LINE + IND + S('おみあい　させてみる？') + END
M_67A = EA + STAR + S('おなじ　せいべつ　どうしでは') + LINE + IND + S('おみあい　できないよ！') + WAIT + END
# 担当OM：最後のページ（問い「せんとうの まものの うつしみと／おみあい させてみる？」）は 0A16 に分けた（63:0D が説明を聞いた印を立てて出す）
M_67B = (EB := b'\xeb') + STAR + S('この　ふしぎな　かがみに') + LINE + IND + S('まものを　うつすとね…') + WAIT + LINE + \
        STAR + S('その　うつしみと　おみあいが') + LINE + IND + S('できるんだ。') + WAIT + END

def msgloc(rom, mid):
    # 0x600-0x6FF は バンク4A の表1、0x700-0x7BF は 表2
    B = 0x4A
    t = rw(rom, B, 0x401C + 2*(1 if mid < 0x700 else 2))
    i = mid - (0x600 if mid < 0x700 else 0x700)
    return B, t + 2*i

def replace_inplace(rom, mid, new):
    B, pl = msgloc(rom, mid); p = rw(rom, B, pl)
    o = off(B, p); old = rom.index(0xF0, o) - o + 1
    assert len(new) <= old, (hex(mid), len(new), old)
    rom[o:o+old] = new + b'\xf0' * (old - len(new))

def apply(rom):
    base = BANK*0x4000
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 63 is not empty'
    write_data(rom)
    img, sy = assemble()
    rom[base:base+0x4000] = img[base:base+0x4000]
    for bk, a, b in [(0x0A, 0x7F00, 0x8000), (0x0D, 0x7F00, 0x8000)]:
        o0, o1 = off(bk, a), off(bk, b)
        assert all(x == 0xFF for x in rom[o0:o1]), 'free space used: %02X' % bk
        rom[o0:o1] = img[o0:o1]
    pick, lim = sy['PickTramp'][1], sy['LimitTramp'][1]
    ev0, ev6 = sy['Ev0New'][1], sy['Ev6New'][1]
    # --- お見合い（バンク0A）
    put(rom, 0x0A, 0x4A8E, [0x21, 0x03, BANK, 0xD7], expect=[0x21, 0x02, 0x14, 0xD7])
    put(rom, 0x0A, 0x4BDA, [0x21, 0x02, BANK, 0xD7], expect=[0x21, 0x00, 0x14, 0xD7])
    put(rom, 0x0A, 0x48F7, [0xC3, pick & 0xFF, pick >> 8], expect=[0xFA, 0xC0, 0xCA])
    # --- 配合の予告に限界レベル
    put(rom, 0x0A, 0x54CD, [0xC3, lim & 0xFF, lim >> 8], expect=[0xFA, 0x71, 0xDA])
    # --- 13) 配合前の「きろく」：いいえ でも配合を続け、セーブは 63:05 で選ぶ
    fa = sy['FavAnswer'][1]   # 69) おきにいりが いて いいえ なら やめる（それ以外は 13 のとおり続ける）
    put(rom, 0x0A, 0x5675, [0xC3, fa & 0xFF, fa >> 8, 0x00, 0x00, 0x00, 0x00], expect=[0xFA, 0xDF, 0xC8, 0xFE, 0x81, 0x28, 0xDF])
    st = sy['SecretTramp'][1]  # ひみつの まものの予告でも「きろく」の文を作る
    put(rom, 0x0A, 0x54DD, [0xC3, st & 0xFF, st >> 8], expect=[0x21, 0x0A, 0x00])
    # 00:0068 バンク63 から バンク67 の おきにいり判定（67 の表の4番）を呼ぶ（C=番号 → A）
    put(rom, 0, 0x0068, [0x3E, 0x67, 0xEA, 0x00, 0x21, 0xFA, 0x09, 0x40, 0x6F, 0xFA, 0x0A, 0x40, 0x67,
                         0xCD, 0x0B, 0x00, 0x47, 0x3E, 0x63, 0xEA, 0x00, 0x21, 0x78, 0xC9], expect=[0xFF] * 24)
    put(rom, 0x0A, 0x574C, [0x21, 0x05, BANK, 0xD7, 0x00], expect=[0xF3, 0xCD, 0xF7, 0x24, 0xFB])
    # --- 12) 孵化を無料に
    put(rom, 0x0A, 0x5C38, [0xC3, 0x59, 0x5C], expect=[0xFA, 0x4B, 0xCA])
    put(rom, 0x04, 0x7028, [0x18, 0x0B], expect=[0x30, 0x06])
    # --- スクリプト：ほしふりのほこら（マップ09）の ev0 と ev6
    put(rom, 0x0D, 0x5D12, [ev0 & 0xFF, ev0 >> 8], expect=[0x2A, 0x5D])
    put(rom, 0x0D, 0x5D1E, [ev6 & 0xFF, ev6 >> 8], expect=[0x52, 0x61])
    # --- 文章：同じ場所で書き直し
    replace_inplace(rom, 0x6FF, NEW_6FF)
    replace_inplace(rom, 0x704, NEW_704)
    # --- 54) 「ひとばん まってくれんか」を省く
    replace_inplace(rom, 0x6FC, EA + STAR + S('よし　こころえた！') + b'\xf7')
    replace_inplace(rom, 0x700, EA + STAR + S('よし　こころえた！') + b'\xf7')
    replace_inplace(rom, 0x705, EA + STAR + S('さあ　うまれるぞい！') + b'\xf7')
    # --- 担当HY：予告の窓の ←→（配合の状態の振り分け 0A:4D2C の ld a,(C906) → call PvTick0A）
    pt = sy['PvTick0A'][1]
    put(rom, 0x0A, 0x4D2C, [0xCD, pt & 0xFF, pt >> 8], expect=[0xFA, 0x06, 0xC9])
    # 担当HY：「きろく」の はい／いいえ の窓（0A:7075。ここだけで使う）を 行8 列0 → 行13 列14（文章の窓の右。予告の窓 行5〜12 に重ねない）
    put(rom, 0x0A, 0x7075, [0xAE, 0x01], expect=[0x00, 0x01])
    put(rom, 0x0A, 0x5681, [0xCF, 0x01, 0x0F, 0x02], expect=[0x21, 0x01, 0x61, 0x01])   # カーソル 行9・11 列1 → 行14・16 列15
    # --- 担当HY：お見合い（うつしみ）でも 生まれる子を出す
    put(rom, 0x0A, 0x4455, [0xCD] + le(sy['PvTickOm'][1]), expect=[0xFA, 0x05, 0xC9])   # サブプログラム5 の頭 → ←→・窓を閉じる
    put(rom, 0x0A, 0x4773, [0xC3] + le(sy['OmiInfo'][1]), expect=[0xFA, 0xE3, 0xC8])    # 一覧の 選んでいる まものの窓
    put(rom, 0x0A, 0x49C2, [0xCD] + le(sy['OmiPvHook'][1]), expect=[0xCD, 0xC6, 0x4B])  # 「きろく」の前に 予告の窓
    put(rom, 0x0A, 0x49DE, le(sy['OmiYN'][1]), expect=[0x11, 0x6F])                     # その はい／いいえ の窓
    put(rom, 0x0A, 0x4A32, [0xCF, 0x01, 0x0F, 0x02], expect=[0x2F, 0x01, 0x6F, 0x01])   # カーソル 行9・11 → 行14・16
    # --- 文章：配合の予告（6F9/70C）と「きろく」（6FB）は WRAM で その場で作る（30_gen.inc）
    for mid, addr in [(0x6F9, 0xDC41), (0x70C, 0xDC41), (0x6FB, 0xD665)]:
        bk, pl = msgloc(rom, mid); put(rom, bk, pl, [addr & 0xFF, addr >> 8])
    # --- 担当HA：あいての一覧は 1ぴきめと異性・Lv10 以上だけ（せってい「はいごうで だれとでも」が する なら全員・断りなし）
    mt, al, ax = sy['MateTramp'][1], sy['AnyLv'][1], sy['AnySex'][1]
    put(rom, 0x0A, 0x50C8, [0xCD, mt & 0xFF, mt >> 8, 0x00, 0x00, 0x00], expect=[0xCD, 0xD9, 0x50, 0xCD, 0x0C, 0x51])
    put(rom, 0x0A, 0x591A, [0x21, 0x07, BANK, 0xD7, 0x00, 0x00], expect=[0xCD, 0xD9, 0x50, 0xCD, 0x0C, 0x51])
    put(rom, 0x0A, 0x5086, [0xCD, al & 0xFF, al >> 8], expect=[0x7E, 0xFE, 0x0A])   # 1ぴきめの Lv10
    put(rom, 0x0A, 0x53BD, [0xCD, al & 0xFF, al >> 8], expect=[0x7E, 0xFE, 0x0A])   # あいての Lv10
    put(rom, 0x0A, 0x5430, [0xCD, ax & 0xFF, ax >> 8], expect=[0xE6, 0x01, 0xB8])   # おなじ せいべつ
    # --- 文章：うつしみ お見合い（0x670〜0x67B。もとは使われていない重複）
    B = 0x4A
    free = 0x7EFB
    def newstr(data):
        nonlocal free
        o = off(B, free); assert free + len(data) <= 0x8000
        assert all(x == 0xFF for x in rom[o:o+len(data)])
        rom[o:o+len(data)] = data; a = free; free += len(data); return a
    def setptr(mid, addr):
        bk, pl = msgloc(rom, mid); put(rom, bk, pl, [addr & 0xFF, addr >> 8])
    for k, src in [(0, 0x600), (2, 0x602), (3, 0x603), (4, 0x604), (5, 0x605), (6, 0x606),
                   (7, 0x607), (8, 0x608), (9, 0x609)]:
        setptr(0x670 + k, rw(rom, B, msgloc(rom, src)[1]))
    setptr(0x677, 0xDC41)   # 担当HY：お見合いの「きろく」の前の文 → MSG1（63:0C OmiPv が作る）
    setptr(0x671, newstr(M_671))
    setptr(0x67A, newstr(M_67A))
    setptr(0x67B, newstr(M_67B))
