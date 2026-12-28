# 担当M：旅の扉（中身は B0_gate.asm。rgbds で組み立ててバンク6Cに入れる）
#  48 扉の中では右上に「いまの階/全部の階」（例 3/12）をいつも出す。担当SN：ウィンドウ（9C00）に出す（前はスプライトで、
#     テリーが画面のいちばん上にいると 1行10個の決まりで欠けた）。VBlank の 00:0373 → 00:0098 → 6C:01 で WY/WX/LYC、
#     STAT 割り込み 00:32C3 → 00:00BE → 6C:04 で 8〜24 行目から下を切る。字は毎フレームの 00:043A call $17F7 → 00:00A0 → 6C:02
#  担当AR：扉の中で「N/M」の下に次の階段（おとしあな）の方向の矢印（せってい「かいだんの ほうこう」＝SRAM BFF6 bit3。
#     タイルは VBlank の 6C:01 → ArrowTile、置くのは 6C:02 → ArrowPrep/ArrowRows（担当SN：ウィンドウの 行1・2）。中身は B0_gate.asm）
#  114 扉の中を歩くと、4歩ごとに手持ちのHPが1回復（FLAG_WALKHEAL=SRAM BFF6 bit0、せっていは担当B）
import os, subprocess, tempfile
BANK = 0x6C
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'B0_gate.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'B0_gate.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    return b[BANK*0x4000:(BANK+1)*0x4000]

def rd(rom, bank, addr, n=1):
    o = off(bank, addr); return rom[o:o+n]

def gate_levels(rom):
    """扉 g の、ぬしの階より手前の階で出る敵（出やすさ>0、1〜4番目）のレベルのいちばん高いもの"""
    out = []
    for g in range(32):
        floors = rd(rom, 0x16, 0x70A6 + g*8 + 3)[0]
        first = rd(rom, 0x01, 0x6A21 + g)[0]
        p = rd(rom, 0x01, 0x6A41 + g*2, 2); sp = p[0] | p[1] << 8
        best = 0
        for f in range(max(floors - 2, 1)):
            c = -1; i = 0
            while True:
                c += 1
                v = rd(rom, 0x01, sp + i)[0]; i += 1
                if not (f + 1 >= v): break
            t = (first + c) & 0xFF
            rec = rd(rom, 0x01, 0x6AAD + t*26, 26)
            for k in range(4):
                e = rec[10+2*k] | rec[11+2*k] << 8
                if rec[5+k] and e:
                    o = 0x14*0x4000 + 0x0C1D + e*25
                    best = max(best, rom[o+4])     # 敵の表 14:4C1D、1体25バイト、+4 = レベル
        out.append(min(best, 99))
    return out

def floor_table(rom, g, f, first, sp):
    c = -1; i = 0
    while True:
        c += 1
        v = rd(rom, 0x01, sp + i)[0]; i += 1
        if not (f + 1 >= v): break
    return (first + c) & 0xFF

def monster_lists(rom):
    """31：扉ごとの「階 → 出現表」と、出現表ごとの種類（出やすさ>0 の5体、同じ種類は1つ）、名前"""
    gatefl = {}; tables = set()
    for g in range(32):
        floors = rd(rom, 0x16, 0x70A6 + g*8 + 3)[0]
        first = rd(rom, 0x01, 0x6A21 + g)[0]
        p = rd(rom, 0x01, 0x6A41 + g*2, 2); sp = p[0] | p[1] << 8
        n = max(floors - 2, 0)                     # ぬしの階から先は出さない
        ids = [floor_table(rom, g, f, first, sp) for f in range(n)]
        gatefl[g] = ids; tables.update(ids)
    sptab = {}
    for t in tables:
        rec = rd(rom, 0x01, 0x6AAD + t*26, 26)
        sp = []
        for k in range(5):
            e = rec[10+2*k] | rec[11+2*k] << 8
            if rec[5+k] and e:
                s = rom[0x14*0x4000 + 0x0C1D + e*25]
                if s < 221 and s not in sp: sp.append(s)
        sptab[t] = sp
    # 名前：40 の「？？？？ F0 F0」のあとから F0 区切り（種類0〜220）
    b = 0x40*0x4000
    i = bytes(rom[b:b+0x4000]).find(bytes([0x98]*4 + [0xF0, 0xF0])) + b + 6
    names = []
    for k in range(221):
        e = rom.index(0xF0, i); names.append(bytes(rom[i:e+1])); i = e + 1
    return gatefl, sptab, names

def apply(rom):
    base = BANK*0x4000
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 6C is not empty'
    rom[base:base+0x4000] = assemble()
    # 55 扉ごとの目安のレベル → 6C:7F00（32バイト）
    lv = gate_levels(rom)
    put(rom, BANK, 0x7F00, lv, expect=[0]*32)
    # 31 この階で出会うモンスターの一覧 → 6C:6000 名前、6C:7000 扉ごとの階、6C:7800 表ごとの種類
    gatefl, sptab, names = monster_lists(rom)
    offs = []; data = b''; a = 0x6000 + 221*2
    for nm in names: offs += [(a+len(data)) & 0xFF, (a+len(data)) >> 8]; data += nm
    blob = bytes(offs) + data
    assert 0x6000 + len(blob) <= 0x7000
    put(rom, BANK, 0x6000, blob, expect=[0xFF]*len(blob))
    ptrs = []; arr = b''; a = 0x7040
    for g in range(32):
        ptrs += [(a+len(arr)) & 0xFF, (a+len(arr)) >> 8]
        arr += bytes([len(gatefl[g])] + gatefl[g])
    blob = bytes(ptrs) + arr
    assert 0x7000 + len(blob) <= 0x7800
    put(rom, BANK, 0x7000, blob, expect=[0xFF]*len(blob))
    st = bytearray([0xFF]*256*5)
    for t, sp in sptab.items():
        st[t*5:t*5+len(sp)] = bytes(sp)
    put(rom, BANK, 0x7800, st, expect=[0xFF]*len(st))
    # 01:5A51 ld a,(C92E) / inc a / ld (C92E),a → ld hl,$6C00 / rst $10 / ld a,(C92E)
    put(rom, 0x01, 0x5A51, [0x21, 0x00, BANK, 0xD7, 0xFA, 0x2E, 0xC9],
        expect=[0xFA, 0x2E, 0xC9, 0x3C, 0xEA, 0x2E, 0xC9])
    # 00:0373 call $1602（VBlank で WX/WY を書く）→ call $0098
    put(rom, 0x00, 0x0373, [0xCD, 0x98, 0x00], expect=[0xCD, 0x02, 0x16])
    # 00:0098-009F：call $1602 / ld hl,$6C01 / rst $10 / ret（00:0098-00A7 は空き）
    put(rom, 0x00, 0x0098, [0xCD, 0x02, 0x16, 0x21, 0x01, BANK, 0xD7, 0xC9], expect=[0xFF]*8)
    # 00:043A call $17F7 → call $00A0（00:00A0-00A7：call $17F7 / ld hl,$6C02 / rst $10 / ret）
    put(rom, 0x00, 0x043A, [0xCD, 0xA0, 0x00], expect=[0xCD, 0xF7, 0x17])
    put(rom, 0x00, 0x00A0, [0xCD, 0xF7, 0x17, 0x21, 0x02, BANK, 0xD7, 0xC9], expect=[0xFF]*8)
    # 担当SN：「N/M」と矢印をウィンドウに出す。STAT 割り込み（00:32B9）の C892=1 の飛び先（00:32C3 の表、元は 32C9＝127 行目でスプライトを消す）を
    # 00:00BE へ：LY が 127 より前なら 6C:04 StatBox（ウィンドウを切る）、127 からは元の 32C9。
    #   00:00BE-00CB：ldh a,[$44] / cp $7F / jp nc,$32C9 / ld hl,$6C04 / rst $10 / jp $330F
    put(rom, 0x00, 0x00BE, [0xF0, 0x44, 0xFE, 0x7F, 0xD2, 0xC9, 0x32, 0x21, 0x04, BANK, 0xD7, 0xC3, 0x0F, 0x33], expect=[0xFF]*14)
    put(rom, 0x00, 0x32C3, [0xBE, 0x00], expect=[0xC9, 0x32])
    # 担当FL：右上の「N/M」・矢印が 歩くと点滅した件（v1.11.1 の報告）。
    #  ① 処理落ちのフレーム（00:035C で C8A2 bit0 が立っている＝前のフレームの処理の途中に VBlank が来た）は 00:041C で
    #     LCDC と音だけ行い、BoxApply が動かず消えていた → 00:041C-042A を
    #     ld hl,$6C05 / rst $10（6C:05 LagHook＝元の 00:1613・BoxApply・音）/ ei / jr $0412 / nop×8
    put(rom, 0x00, 0x041C, [0x21, 0x05, BANK, 0xD7, 0xFB, 0x18, 0xEF] + [0x00]*8,
        expect=[0xCD, 0x13, 0x16, 0xFA, 0xB9, 0xC8, 0xB7, 0x20, 0x03, 0xCD, 0x42, 0x38, 0xFB, 0x18, 0xE7])
    #  ② VBlank の順を 00:161F（パレット）→ 00:0098（WY/WX・BoxApply）から 00:0098 → 00:161F に（カラーでパレットが変わる
    #     フレームは 161F が 20 行目ごろまでかかり、BoxApply が遅れて出せなかった）
    put(rom, 0x00, 0x0370, [0xCD, 0x98, 0x00, 0xCD, 0x1F, 0x16], expect=[0xCD, 0x1F, 0x16, 0xCD, 0x98, 0x00])
    #  ③ そのパレットを送る間は di のままなので、7 行目（矢印の最後の行）で窓を切る STAT 割り込みが来ない。バンク17 の
    #     パレットの処理が色ごとに呼ぶ「モード2・3 の間は待つ」00:1E79 を 17:7F00 PalWait に：STAT の要求（IF bit1）が
    #     止まっていて、C892=1・BOXON・LYC<127・LY<127 なら IF bit1 を消して 6C:04 StatBox を呼んでから、元の 1E79 と同じく待つ
    #  ④ 画面の切り替え（06:66E5：FFB6=$80、下の帯を 06:671F で 9C00 の 行0・1 に書いてウィンドウの 128 行目から出す）の間も出す。
    #     06:66E9-66EF：ld hl,$9C00 / call $671F / ret → jp $7FF0 / nop×4、
    #     06:7FF0-7FFD：ld hl,$6C07 / rst $10（6C:07 SwPre、DE＝帯を書く所）/ ld h,d / ld l,e / call $671F / ld hl,$6C06 / rst $10（SwDone）/ ret
    put(rom, 0x06, 0x66E9, [0xC3, 0xF0, 0x7F, 0x00, 0x00, 0x00, 0x00], expect=[0x21, 0x00, 0x9C, 0xCD, 0x1F, 0x67, 0xC9])
    put(rom, 0x06, 0x7FF0, [0x21, 0x07, BANK, 0xD7, 0x62, 0x6B, 0xCD, 0x1F, 0x67, 0x21, 0x06, BANK, 0xD7, 0xC9], expect=[0xFF]*14)
    pw = palwait()
    put(rom, 0x17, 0x7F00, pw, expect=[0xFF]*len(pw))
    n = 0
    for a in range(0x4000, 0x6C75 - 2):
        o = off(0x17, a)
        if rom[o:o+3] == bytes([0xCD, 0x79, 0x1E]):
            rom[o+1:o+3] = bytes([0x00, 0x7F]); n += 1
    assert n == 30, n
    # ---- 37 ぬしと再戦 ／ 20 図鑑に出る扉（担当M）
    rem = boss_rooms(rom)
    put(rom, BANK, 0x7D00, rem, expect=[0xFF]*len(rem))
    # 26 一度行った階の記録の詰め方（担当GT）→ 6C:7F40（扉×4バイト：バイトの位置・ずらし・マスク・いちばん深い値）
    fp = fp_table(rom)
    put(rom, BANK, 0x7F40, fp, expect=[0xFF]*len(fp))
    # 担当GT2：前の形（BFED=$C5、ぬしの階の1つ手前まで）の詰め方 → 6C:5F00 FPTABO（写しかえに使う）
    fpo = fp_table(rom, boss=False)
    put(rom, BANK, 0x5F00, fpo, expect=[0xFF]*len(fpo))
    boss_join(rom)
    dg, gn = dex_tables(rom)
    put(rom, BANK, 0x7300, dg, expect=[0xFF]*len(dg))
    assert 0x7680 + len(gn) <= 0x7800
    put(rom, BANK, 0x7680, gn, expect=[0xFF]*len(gn))

def palwait():
    """担当FL：17:7F00 PalWait（A・F だけ壊す。HL・BC・DE は元の 1E79 と同じく そのまま）"""
    c = []; lab = {}; fix = []
    def b(*x): c.extend(x)
    def jr(op, l): c.append(op); fix.append((len(c), l)); c.append(0)
    lab['top'] = 0
    b(0xF0, 0x0F, 0xE6, 0x02); jr(0x28, 'm')          # ldh a,[IF] / and 2 / jr z,.m
    b(0xF0, 0xFF, 0xE6, 0x02); jr(0x28, 'm')          # ldh a,[IE] / and 2 / jr z,.m
    b(0xFA, 0x92, 0xC8, 0x3D); jr(0x20, 'm')          # ld a,[C892] / dec a / jr nz,.m
    b(0xFA, 0xEB, 0xDE, 0xB7); jr(0x28, 'm')          # ld a,[BOXON] / or a / jr z,.m
    b(0xF0, 0x45, 0xFE, 0x7F); jr(0x30, 'm')          # ldh a,[LYC] / cp 127 / jr nc,.m
    b(0xF0, 0x44, 0xFE, 0x7F); jr(0x30, 'm')          # ldh a,[LY] / cp 127 / jr nc,.m
    b(0xF0, 0x0F, 0xE6, 0xFD, 0xE0, 0x0F)              # IF bit1 を消す
    b(0xE5, 0xC5, 0xD5, 0x21, 0x04, BANK, 0xD7, 0xD1, 0xC1, 0xE1)   # push hl,bc,de / ld hl,$6C04 / rst $10 / pop
    lab['m'] = len(c)
    b(0xF0, 0x41, 0xCB, 0x4F, 0xC8)                    # ldh a,[STAT] / bit 1,a / ret z
    jr(0x18, 'top')
    for p, l in fix:
        d = lab[l] - (p + 1); assert -128 <= d < 128; c[p] = d & 0xFF
    return c

def fp_table(rom, boss=True):
    """26：扉ごとに「前回 行った いちばん深い階」（0始まり、ぬしの階 C93A-2 まで。担当GT2）を
    SRAM BFDC- に詰める幅（担当GT）。17バイト（BFDC-BFEC）に収まること。
    boss=False は前の形（BFED=$C5、ぬしの階の手前 C93A-3 まで）"""
    out = b''; pos = 0
    for g in range(32):
        floors = rd(rom, 0x16, 0x70A6 + g*8 + 3)[0]
        mx = max(floors - (2 if boss else 3), 1)
        w = mx.bit_length()
        out += bytes([pos // 8, pos % 8, (1 << w) - 1, mx])
        pos += w
    assert pos <= 17*8, pos
    return out

# ---------------------------------------------------------------- 担当M（37・20）
H = "あいうえおかきくけこさしすせそたちつってとなにぬねのはひふへほまみむめもやゃゆゅよょらりるれろわをん"
K = "アァイィウゥエェオォカキクケコサシスセソタチツッテトナニヌネノハヒフヘホマミムメモヤャユュヨョラリルレロワヲン"
DK = dict(zip("がぎぐげござじずぜぞだぢづでどばびぶべぼガギグゲゴザジズゼゾダヂヅデドバビブベボ",
              "かきくけこさしすせそたちつてとはひふへほカキクケコサシスセソタチツテトハヒフヘホ"))
HD = dict(zip("ぱぴぷぺぽパピプペポ", "はひふへほハヒフヘホ"))
def enc(s):
    out = []
    for c in s:
        if c in DK: out += enc(DK[c]) + [0x8D]
        elif c in HD: out += enc(HD[c]) + [0x8E]
        elif c in H: out.append(0x24 + H.index(c))
        elif c in K: out.append(0x56 + K.index(c))
        elif c == '　': out.append(0x90)
        elif c == 'ー': out.append(0x9C)
        else: raise ValueError(c)
    return out

# 扉の番号 → 名前（00〜0F 以外の名前は ROM の会話文にある「〜のとびら」、隠し扉は行き方の場所の名前。1F は入る道が見つからないので出さない）
GATE_NAMES = ['たびだち', 'まちびと', 'まもり', 'おもいで', 'とまどい', 'バザー', 'やすらぎ', 'ゆうき',
              'いど', 'ちから', 'いかり', 'ぼくじょう', 'よろこび', 'ちえ', 'かくとうひだり', 'しあわせ',
              'さそい', 'メダル', 'まよい', 'さばき', 'としょかん', 'かがみ', 'やぼう', 'はかい',
              'あやつり', 'しはい', 'ねだやし', 'ねむり', 'バザーのはし', 'かくとうみぎ', 'じいさん', None]

def wd(rom, bank, a):
    o = off(bank, a); return rom[o] | rom[o+1] << 8

def room_regions(rom):
    """ぬしの部屋 30〜4F の台本の範囲（同じバンクの次の部屋の台本まで）"""
    st = {}
    for m in range(0x30, 0x50):
        bk = 0x0E if m < 0x40 else 0x0F
        t = wd(rom, bk, 0x41BA + 2*m); evs = []
        for i in range(12):
            e = wd(rom, bk, t + 2*i)
            if not (0x4000 <= e < 0x8000): break
            evs.append(e)
        st[m] = (bk, min(evs))
    reg = {}
    for m, (bk, lo) in st.items():
        nxt = [l for mm, (b2, l) in st.items() if b2 == bk and l > lo]
        reg[m] = (bk, lo, min(nxt) if nxt else lo + 0x800)
    return reg

def boss_rooms(rom):
    """37 の表（扉×16バイト）。ぬしを倒したあとの値は、お城へ戻す FF3B の前で部屋の状態を書く所から取る"""
    reg = room_regions(rom)
    rem = bytearray([0xFF]*512)
    for g in range(32):
        t = off(0x16, 0x70A6 + g*8)
        room, px, py = rom[t+4], rom[t+5], rom[t+6]
        ent = bytearray([0, 0, 0xFF, 0, 0xFF, 0, room, 0] + [0xFF]*8)
        if 0x30 <= room < 0x50 and room != 0x40:      # 40（メダルの3つの扉）は部屋が2つに分かれるので触らない
            bk, lo, hi = reg[room]
            W = lambda a: wd(rom, bk, a)
            b5a, b05, sets, warps = [], [], [], []
            a = lo
            while a < hi:
                x = W(a)
                if x == 0xFF5A: b5a.append((a, W(a+2)))
                if x == 0xFF05: b05.append((a, W(a+2)))
                if x == 0xFF12 and 0xD976 <= W(a+2) <= 0xD997: sets.append((a, W(a+2), W(a+4)))
                if x == 0xFF3B and (W(a+2), W(a+4), W(a+6)) == (0, 0xE8, 0x58): warps.append(a)
                a += 2
            main = [(a, v, 0x80) for a, v in b5a] or [(a, v, 0) for a, v in b05]
            finals = []
            for w in warps:
                pre = [s for s in sets if 0 < w - s[0] <= 0x60]
                if not pre: continue
                sa, var, val = pre[-1]
                finals.append((sa, var, val))
            # 37：倒したあとの値ごとに、それより前にある ぬしの戦闘（同じ番号は1回）
            seen = []; outv = []
            for sa, var, val in finals:
                if any(v == val for v, n in outv): continue
                lst = []
                for a, grp, k in main:
                    if a < sa and (grp, k) not in lst: lst.append((grp, k))
                outv.append((val, lst[:3]))
            if finals and main and len({f[1] for f in finals}) == 1:
                var = finals[0][1]
                allb = []
                for v, lst in outv:
                    for b in lst:
                        if b not in allb: allb.append(b)
                allb = allb[:3]
                ent[0:2] = var.to_bytes(2, 'little')
                for i, (v, lst) in enumerate(outv[:2]):
                    ent[2+2*i] = v; ent[3+2*i] = len(lst)
                for i, (grp, k) in enumerate(allb):
                    assert grp < 0x80*0x100
                    ent[8+2*i] = grp & 0xFF; ent[9+2*i] = (grp >> 8) | k
                # 値ごとの戦闘は「先頭から n 個」なので、並びが前から順であることを確かめる
                for v, lst in outv[:2]:
                    assert allb[:len(lst)] == lst, (g, outv)
        rem[g*16:g*16+16] = ent
    return bytes(rem)

def dex_tables(rom):
    """20：種類ごとに出る扉のビット（4バイト）と、扉の名前の表"""
    gatefl, sptab, names = monster_lists(rom)
    dg = bytearray(221*4)
    for g in range(32):
        if GATE_NAMES[g] is None: continue
        for t in set(gatefl[g]):
            for s in sptab[t]:
                dg[s*4 + g//8] |= 1 << (g % 8)
    ptrs = b''; data = b''; a = 0x7680 + 64
    for g in range(32):
        ptrs += (a + len(data)).to_bytes(2, 'little')
        data += bytes(enc(GATE_NAMES[g] or '') + [0xF0])
    # 文の長さ（MSGBUF 128 バイト）に収まるか
    for s in range(221):
        n = sum(1 for g in range(32) if dg[s*4 + g//8] >> (g % 8) & 1)
        ln = 17 + 3 + 34 + sum(len(enc(GATE_NAMES[g])) + 3 for g in range(32) if dg[s*4 + g//8] >> (g % 8) & 1) + n//4*2
        assert ln <= 128, (s, n, ln)
    return bytes(dg), ptrs + data

# 担当M（ユーザーの指示）：仲間にならない ぬし を仲間にできるように。敵の表 14:4C1D（1体25バイト）の +3 が
# 「仲間になりにくさ」0〜7（51:47DE で DB85 へ。7＝ならない、0＝かならず。54:55BB で判定）。
# 元から仲間にできる ぬし はそのまま（ほとんど 0。ギガンテス 6・ダークホーン 5）。7 の ぬし を 0 に（元の ぬし と同じ）。
# かがみ（まおうのつかい→テリー？→デュラン）・いかり（ドラゴンキッズ→バトルレックス）は最後の1体だけ。
# はかい は ハーゴン・シドー が別々の回の ぬし なので両方。さそい（3体いっしょ、元は 095 だけ 5）は 097・098 も 5 に。
BOSS_JOIN = {0x04D: 0, 0x063: 0, 0x07D: 0, 0x093: 0, 0x0B1: 0, 0x0B3: 0, 0x0C7: 0, 0x0C9: 0, 0x0CB: 0, 0x0CD: 0,
             0x0CF: 0, 0x0D1: 0, 0x0D3: 0, 0x0D5: 0, 0x0D7: 0, 0x0D9: 0, 0x0DB: 0, 0x097: 5, 0x098: 5}
def boss_join(rom):
    for e, v in BOSS_JOIN.items():
        o = 0x14*0x4000 + 0x0C1D + e*25 + 3
        assert rom[o] == 7, (hex(e), rom[o])
        rom[o] = v
