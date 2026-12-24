# 担当L：新しい道具「たからのちず」（ID 2C）
#  旅の扉の中で使うと、その階に残っている宝箱の数と、いちばん近い宝箱の方向（矢印）を知らせる。
#  何度でも使える（なくならない）。バザーの道具屋（レミラーマそう・たびのしおりの店）で 300G。
#  ※ 階段（おとしあな）の方向は、元のゲームの「ももんじゃのしっぽ」が同じ働きをするので作らない。
#
# 書き換える場所（LOCKS.md に記載）
#  03:73EA-73F5  道具の表の後ろに 2C のデータ12バイト
#  03:73F6-      フック（使えるか判定・効き目の飛び先）
#  03:69A8-69AB  使えるか判定の飛び先 → フック
#  03:6E2D-6E30  効き目の飛び先 → フック
#  41:4030/4032/4036  文字のグループ 8（道具名）・9（説明）・13（道具を使ったときの文）の表を、41:7E00- の新しい表へ
#  41:7E00-7FFF  新しい表と文字
#  09:4743-4744  道具屋（バザー2）の品物の表 → 09:7FF0 の新しい表
#  09:7FF0-7FF9  新しい品物の表
#  バンク 6B 全体（宝箱を数えて方向を決める処理）
#  03:7339      113：キメラのつばさ（道具 1D）のデータ [3]（使ったときに なくなる確率 %）を 100→0。使っても減らない
#              （元のゲームで ももんじゃのしっぽ・ぎんのたてごと が [3]=0 で、使ってもなくならない作りと同じ）

H = "あいうえおかきくけこさしすせそたちつってとなにぬねのはひふへほまみむめもやゃゆゅよょらりるれろわをん"
K = "アァイィウゥエェオォカキクケコサシスセソタチツッテトナニヌネノハヒフヘホマミムメモヤャユュヨョラリルレロワヲン"
DAK = {'が':'か','ぎ':'き','ぐ':'く','げ':'け','ご':'こ','ざ':'さ','じ':'し','ず':'す','ぜ':'せ','ぞ':'そ','だ':'た','ぢ':'ち','づ':'つ','で':'て','ど':'と',
       'ば':'は','び':'ひ','ぶ':'ふ','べ':'へ','ぼ':'ほ','ガ':'カ','ギ':'キ','グ':'ク','ゲ':'ケ','ゴ':'コ','ザ':'サ','ジ':'シ','ズ':'ス','ゼ':'セ','ゾ':'ソ',
       'ダ':'タ','ヂ':'チ','ヅ':'ツ','デ':'テ','ド':'ト','バ':'ハ','ビ':'ヒ','ブ':'フ','ベ':'ヘ','ボ':'ホ'}
HAN = {'ぱ':'は','ぴ':'ひ','ぷ':'ふ','ぺ':'へ','ぽ':'ほ','パ':'ハ','ピ':'ヒ','プ':'フ','ペ':'ヘ','ポ':'ホ'}
SYM = {'。':0x8F,'　':0x90,'「':0x96,'」':0x97,'？':0x98,'！':0x99,'・':0x9B,'ー':0x9C,'…':0xA4}

def enc(s):
    out = []; i = 0
    while i < len(s):
        c = s[i]
        if c == '{':                       # {F9} のような制御コード
            j = s.index('}', i); out.append(int(s[i+1:j], 16)); i = j + 1; continue
        if c in DAK: out += enc(DAK[c]); out.append(0x8D)
        elif c in HAN: out += enc(HAN[c]); out.append(0x8E)
        elif c in H: out.append(0x24 + H.index(c))
        elif c in K: out.append(0x56 + K.index(c))
        elif c.isdigit(): out.append(int(c))
        elif c in SYM: out.append(SYM[c])
        else: raise ValueError(c)
        i += 1
    return out

ITEM = 0x2C
MSG_FOUND, MSG_NONE = 0x30, 0x31   # 文字グループ13（バンク41）に足す番号
MSG_OKURU = 0x70                   # 文字グループ2（宝箱などのフィールドの文。元は 0x00-0x6F）に足す番号

def off(bank, addr): return bank * 0x4000 + (addr - 0x4000)
def w16(rom, bank, addr): return rom[off(bank, addr)] | rom[off(bank, addr) + 1] << 8
def put(rom, bank, addr, data):
    o = off(bank, addr)
    for i, b in enumerate(data): rom[o + i] = b

class Asm:
    """とても小さなアセンブラ（ラベルと相対ジャンプだけ）"""
    def __init__(s, base): s.base = base; s.b = []; s.lab = {}; s.fix = []
    def here(s): return s.base + len(s.b)
    def L(s, n): s.lab[n] = s.here()
    def db(s, *x): s.b += list(x)
    def jr(s, op, n): s.b += [op, 0]; s.fix.append(('r', len(s.b) - 1, n))
    def jp(s, op, n): s.b += [op, 0, 0]; s.fix.append(('a', len(s.b) - 2, n))
    def done(s):
        for k, p, n in s.fix:
            t = s.lab[n]
            if k == 'r':
                d = t - (s.base + p + 1); assert -128 <= d < 128, n; s.b[p] = d & 0xFF
            else: s.b[p] = t & 0xFF; s.b[p + 1] = t >> 8
        return bytes(s.b)

def finder_code():
    """バンク6B：宝箱を数え、いちばん近いものの方向を {F9}す（C1B0）と {F9}ふ（C1C0）に書く"""
    a = Asm(0x4040)   # 6B:4001-403F は飛び先表（01〜 は A1_stack の 119）
    # 作業用：C1BC=数 C1BD=いちばん近い距離 C1BE=dx C1BF=dy（C1B0〜C1BF は {F9}す の領域。最後に数字を書く）
    a.db(0xFA, 0x69, 0xC9)          # ld a,(C969)  旅の扉の中か
    a.db(0xB7); a.jr(0x20, 'in')     # or a ; jr nz,in
    a.L('cant')
    a.db(0x3E, 0xFF, 0xEA, 0x5E, 0xDA, 0xC9)  # ld a,FF ; ld (DA5E),a ; ret（なにも おこらなかった）
    a.L('in')
    a.db(0xF0, 0x92, 0x47)           # ldh a,(FF92) ; ld b,a
    a.db(0xF0, 0x93, 0xCB, 0x37, 0xE6, 0xF0, 0x4F)  # ldh a,(FF93); swap a; and F0; ld c,a
    a.db(0x78, 0xCB, 0x37, 0xE6, 0x0F, 0xB1, 0x57)  # ld a,b; swap a; and 0F; or c; ld d,a  -> d = テリーのマスX
    a.db(0xF0, 0x95, 0x47)
    a.db(0xF0, 0x96, 0xCB, 0x37, 0xE6, 0xF0, 0x4F)
    a.db(0x78, 0xCB, 0x37, 0xE6, 0x0F, 0xB1, 0x5F)  # e = テリーのマスY
    a.db(0xAF, 0xEA, 0xBC, 0xC1)     # xor a ; ld (C1BC),a
    a.db(0x3D, 0xEA, 0xBD, 0xC1)     # dec a ; ld (C1BD),a  （FF）
    a.db(0x21, 0x93, 0xD7)           # ld hl,D793  旅の扉の宝箱の表（4バイトずつ、FFで終わり）
    a.L('loop')
    a.db(0x7E, 0xFE, 0xFF); a.jr(0x28, 'end')       # ld a,(hl); cp FF; jr z,end
    a.db(0xCB, 0x7F); a.jr(0x20, 'next')            # bit 7,a（開けた宝箱） ; jr nz,next
    a.db(0xE5)                                      # push hl
    a.db(0xFA, 0xBC, 0xC1, 0x3C, 0xEA, 0xBC, 0xC1)  # 数を1ふやす
    a.db(0x23, 0x23, 0x7E, 0x92, 0x47)              # inc hl x2 ; ld a,(hl) ; sub d ; ld b,a   (dx)
    a.db(0x23, 0x7E, 0x93, 0x4F)                    # inc hl ; ld a,(hl) ; sub e ; ld c,a      (dy)
    # |dx| -> h , |dy| -> l
    a.db(0x78, 0xCB, 0x7F); a.jr(0x28, 'ax')        # ld a,b; bit 7,a; jr z
    a.db(0x2F, 0x3C)                                # cpl; inc a
    a.L('ax'); a.db(0x67)                           # ld h,a
    a.db(0x79, 0xCB, 0x7F); a.jr(0x28, 'ay')
    a.db(0x2F, 0x3C)
    a.L('ay'); a.db(0x6F)                           # ld l,a
    a.db(0x7C, 0xBD); a.jr(0x30, 'mx')              # ld a,h; cp l; jr nc,mx  (a=max)
    a.db(0x7D)                                      # ld a,l
    a.L('mx')
    a.db(0x21, 0xBD, 0xC1, 0xBE); a.jr(0x30, 'far') # ld hl,C1BD; cp (hl); jr nc,far
    a.db(0x22, 0x78, 0x22, 0x79, 0x77)              # ld (hl+),a ; ld a,b ; ld (hl+),a ; ld a,c ; ld (hl),a
    a.L('far')
    a.db(0xE1)                                      # pop hl
    a.L('next')
    a.db(0x23, 0x23, 0x23, 0x23); a.jr(0x18, 'loop')
    a.L('end')
    a.db(0xFA, 0xBC, 0xC1, 0xB7); a.jr(0x20, 'some')
    a.db(0x3E, MSG_NONE, 0xEA, 0x6A, 0xDA, 0xC9)    # 1つもない：文を「もうない」に
    a.L('some')
    # 数を10進で C1B0 に（最大 2けた）
    a.db(0x21, 0xB0, 0xC1, 0x06, 0x00)              # ld hl,C1B0 ; ld b,0
    a.L('tens'); a.db(0xFE, 10); a.jr(0x38, 'ones')  # cp 10 ; jr c,ones
    a.db(0xD6, 10, 0x04); a.jr(0x18, 'tens')         # sub 10 ; inc b ; jr tens
    a.L('ones')
    a.db(0x4F, 0x78, 0xB7); a.jr(0x28, 'one1')       # ld c,a ; ld a,b ; or a ; jr z
    a.db(0x22)                                       # ld (hl+),a  十の位
    a.L('one1'); a.db(0x79, 0x22, 0x3E, 0xF0, 0x77)  # ld a,c ; ld (hl+),a ; ld a,F0 ; ld (hl),a
    # 方向：b=dx c=dy（符号つき）、h=|dx| l=|dy|
    a.db(0xFA, 0xBE, 0xC1, 0x47, 0xFA, 0xBF, 0xC1, 0x4F)
    a.db(0x78, 0xCB, 0x7F); a.jr(0x28, 'px'); a.db(0x2F, 0x3C)
    a.L('px'); a.db(0x67)
    a.db(0x79, 0xCB, 0x7F); a.jr(0x28, 'py'); a.db(0x2F, 0x3C)
    a.L('py'); a.db(0x6F)
    a.db(0x1E, 0x00)                                 # e = 表の番号
    # 横の向き：|dx|*2 >= |dy| かつ dx!=0 のとき
    a.db(0x78, 0xB7); a.jr(0x28, 'noh')              # ld a,b ; or a ; jr z
    a.db(0x7C, 0x87, 0xBD); a.jr(0x38, 'noh')        # ld a,h ; add a,a ; cp l ; jr c
    a.db(0x1E, 0x01, 0xCB, 0x78); a.jr(0x20, 'noh')  # e=1（左）; bit 7,b ; jr nz（dx<0 なら左のまま）
    a.db(0x1E, 0x02)                                 # e=2（右）
    a.L('noh')
    a.db(0x79, 0xB7); a.jr(0x28, 'nov')
    a.db(0x7D, 0x87, 0xBC); a.jr(0x38, 'nov')        # ld a,l ; add a,a ; cp h ; jr c
    a.db(0x3E, 0x03, 0xCB, 0x79); a.jr(0x20, 'up')   # a=3（上） ; bit 7,c ; jr nz
    a.db(0x3E, 0x06)                                 # a=6（下）
    a.L('up'); a.db(0x83, 0x5F)                      # add a,e ; ld e,a
    a.L('nov')
    a.db(0x16, 0x00, 0x21); a.b += [0, 0]; a.fix.append(('a', len(a.b) - 2, 'tbl'))  # ld d,0 ; ld hl,tbl
    a.db(0x19, 0x7E)                                 # add hl,de ; ld a,(hl)
    a.db(0x21, 0xC0, 0xC1, 0x22, 0x3E, 0xF0, 0x77)   # C1C0 = 矢印, F0
    a.db(0x3E, MSG_FOUND, 0xEA, 0x6A, 0xDA, 0xC9)
    a.L('tbl')
    # ももんじゃのしっぽ と同じ矢印（文字グループ2 の 3B〜42）：0=なし 1=← 2=→ 3=↑ 4=↖ 5=↗ 6=↓ 7=↙ 8=↘
    a.db(0xA9, 0xAE, 0xAF, 0xA9, 0xB0, 0xB1, 0xAD, 0xB2, 0xB3)
    return a.done()

ITEM_TBL = 0x71DA          # 03:71DA から 1つ12バイト（03:6987 の add a,$DA / adc a,$71）
CHIMERA = 0x1D

# 斜めの矢印（フォント 4F:4010 + 文字×16、B0↖ B1↗ B2↙ B3↘）を、細い軸つきの見やすい形に描き直す
#   元の形は塗りつぶしの三角で、小さく ◆ のように見えた。ももんじゃのしっぽ の矢印も同じ字なので、こちらも見やすくなる
ARROW_SE = ["00000000", "01100000", "01110000", "00111010", "00011110", "00001110", "00111110", "00000000"]
def _arrows():
    hm = lambda r: [x[::-1] for x in r]
    vm = lambda r: r[::-1]
    return {0xB3: ARROW_SE, 0xB2: hm(ARROW_SE), 0xB1: vm(ARROW_SE), 0xB0: vm(hm(ARROW_SE))}

def chest_to_storage():
    """170：宝箱の道具を、持ち物がいっぱいなら預かり所（CA65-CA8C、40枠）の空きへ送る（01:7E00）"""
    a = Asm(0x7E00)
    a.db(0xE5)                                     # push hl（宝箱の記録）
    a.db(0x11, 0x65, 0xCA, 0x06, 40)               # ld de,CA65 ; ld b,40
    a.L('lp')
    a.db(0x1A, 0xB7); a.jr(0x28, 'found')          # ld a,(de) ; or a ; jr z
    a.db(0xFE, 0xFF); a.jr(0x28, 'found')          # cp FF ; jr z
    a.db(0x13, 0x05); a.jr(0x20, 'lp')             # inc de ; dec b ; jr nz
    a.db(0xE1, 0xC3, 0xFC, 0x5B)                   # pop hl ; jp 5BFC（預かり所もいっぱい：元のまま）
    a.L('found')
    a.db(0xFA, 0x8F, 0xD7, 0x12, 0xE1)             # ld a,(D78F) ; ld (de),a ; pop hl
    a.db(0xCB, 0xFE, 0x7E, 0xE6, 0x78); a.jr(0x28, 'snd')   # set 7,(hl)（開けた） ; ld a,(hl) ; and 78 ; jr z
    a.db(0xCB, 0xEE, 0x23, 0x36, 0x20, 0x3E, 0x53, 0xCD, 0xFF, 0x1E)  # 元の 5B5D-5B64 と同じ
    a.L('snd')
    a.db(0x21, 0xEB, 0xC8, 0xCB, 0xC6, 0xAF, 0xEA, 0x15, 0xC9, 0xEA, 0x16, 0xC9)  # C8EB bit0, C915/C916=0
    a.db(0xFA, 0x8F, 0xD7, 0x6F, 0x26, 0x08, 0x11, 0x80, 0xC1, 0xCD, 0x67, 0x0D)  # 道具の名前を C180 へ
    a.db(0x3E, MSG_OKURU, 0xEA, 0x17, 0xC9, 0x3E, 0x02, 0xEA, 0x18, 0xC9, 0xC9)   # 文章 グループ2 の MSG_OKURU（バンク41）
    return a.done()

def apply(rom):
    # ---- 170：宝箱の道具を、持ち物がいっぱいなら預かり所へ
    assert rom[off(1, 0x5B53):off(1, 0x5B56)] == bytes([0xC3, 0xFC, 0x5B])
    code = chest_to_storage()
    assert all(b == 0xFF for b in rom[off(1, 0x7E00):off(1, 0x7E00) + len(code)])
    put(rom, 1, 0x7E00, code)
    put(rom, 1, 0x5B53, [0xC3, 0x00, 0x7E])
    # ---- 斜めの矢印の字を描き直す（色1＝地、色3＝線：下位バイト FF、上位バイト＝線の形）
    for c, rows in _arrows().items():
        o = off(0x4F, 0x4010 + c * 16)
        for r, bits in enumerate(rows):
            rom[o + 2 * r] = 0xFF
            rom[o + 2 * r + 1] = int(bits, 2)
    # ---- 113：キメラのつばさを使っても減らないように（[3] = なくなる確率）
    o = off(3, ITEM_TBL + CHIMERA * 12 + 3)
    assert rom[o] == 0x64, hex(rom[o])
    rom[o] = 0x00
    # ---- バンク6B
    put(rom, 0x6B, 0x4000, [0x6B])
    code = finder_code()
    put(rom, 0x6B, 0x4001, [0x40, 0x40])     # 飛び先表 0 → 4040
    assert len(code) < 0x200 - 0x40
    put(rom, 0x6B, 0x4040, code)

    # ---- 道具のデータ（ももんじゃのしっぽ・レミラーマそう と同じ種類。値段300G、なくならない）
    data = [0x07, 0x2C, 0x01, 0x00, 0x01, 0x01, 0x07, 0x1E, MSG_FOUND, 0x00, 0x00, 0x00]
    put(rom, 3, 0x73EA, data)

    # ---- バンク03のフック
    a = Asm(0x73F6)
    a.L('chk')
    a.db(0xFA, 0x5E, 0xDA, 0xFE, ITEM); a.jr(0x20, 'chk_o')
    a.db(0x21, 0x00, 0x6B, 0xD7, 0xC9)          # ld hl,6B00 ; rst 10 ; ret
    a.L('chk_o'); a.db(0x21, 0xAC, 0x69); a.jr(0x18, 'disp')
    a.L('eff')
    a.db(0xFA, 0x5E, 0xDA, 0xFE, ITEM, 0xC8)    # 2C の効き目はなし（ももんじゃのしっぽと同じ）
    a.db(0x21, 0x31, 0x6E)
    a.L('disp')                                  # rst 00 と同じ：a 番目の飛び先へ
    a.db(0x87, 0x85, 0x6F, 0x3E, 0x00, 0x8C, 0x67, 0x2A, 0x66, 0x6F, 0xE9)
    hook = a.done()
    assert 0x73F6 + len(hook) <= 0x7440
    put(rom, 3, 0x73F6, hook)
    put(rom, 3, 0x69A8, [0xC3, a.lab['chk'] & 0xFF, a.lab['chk'] >> 8, 0x00])
    put(rom, 3, 0x6E2D, [0xC3, a.lab['eff'] & 0xFF, a.lab['eff'] >> 8, 0x00])

    # ---- 文字（バンク41）
    B = 0x41
    gt = 0x401C
    g8, g9, g13 = w16(rom, B, gt + 16), w16(rom, B, gt + 18), w16(rom, B, gt + 26)
    assert (g9 - g8) // 2 == 0x2C and w16(rom, B, gt + 28) - g13 == 0x60
    p = 0x7E00
    n8, p = p, p + 0x2D * 2
    n9, p = p, p + 0x2D * 2
    n13, p = p, p + 0x32 * 2
    strs = {}
    def S(key, text):
        nonlocal p
        b = enc(text) + [0xF0]; strs[key] = p; put(rom, B, p, b); p += len(b)
    S('name', 'たからのちず')
    S('desc', 'たからばこの{F1}ありかを{F1}しめす')
    S('found', '{F9}{20}に　よると{F1}たからばこは　あと{F9}{30}こ。{F7}{F2}いちばん　ちかいのは{F1}{F9}{40}の　ほうこうだ。{F7}')
    S('none', 'しかし　このかいには{F1}もう　たからばこは　ないようだ。{F7}')
    assert p <= 0x8000, hex(p)
    def table(dst, src, n, extra):
        for i in range(n): put(rom, B, dst + 2 * i, [rom[off(B, src) + 2 * i], rom[off(B, src) + 2 * i + 1]])
        for j, v in enumerate(extra): put(rom, B, dst + 2 * (n + j), [v & 0xFF, v >> 8])
    table(n8, g8, 0x2C, [strs['name']])
    table(n9, g9, 0x2C, [strs['desc']])
    table(n13, g13, 0x30, [strs['found'], strs['none']])
    put(rom, B, gt + 16, [n8 & 0xFF, n8 >> 8])
    put(rom, B, gt + 18, [n9 & 0xFF, n9 >> 8])
    put(rom, B, gt + 26, [n13 & 0xFF, n13 >> 8])

    # ---- 170 の文：グループ2 の表を 41:7A00 へ移して 0x70 番を足す（41:78E5-7DFF は空き）
    g2 = w16(rom, B, gt + 4)
    assert (w16(rom, B, gt + 6) - g2) // 2 == MSG_OKURU
    n2 = 0x7A00
    q = n2 + (MSG_OKURU + 1) * 2
    okuru = enc('{F6}は　{F9}{00}を{EF}{EE}みつけた。{FA}{F7}{EF}{EE}もちものが　いっぱいなので{EF}{EE}あずかりじょに　おくった。{F7}') + [0xF0]
    assert all(rom[off(B, a)] == 0xFF for a in range(n2, q + len(okuru)))
    table(n2, g2, MSG_OKURU, [q])
    put(rom, B, q, okuru)
    put(rom, B, gt + 4, [n2 & 0xFF, n2 >> 8])

    # ---- バザーの道具屋（レミラーマそう・たびのしおり の店）に置く
    assert rom[off(9, 0x4742)] == 0x21 and w16(rom, 9, 0x4743) == 0x4777
    old = []
    q = off(9, 0x4777)
    while rom[q] != 0xFF: old.append(rom[q]); q += 1
    new = []
    for x in old:
        new.append(x)
        if x == 0x2B: new.append(ITEM)
    if ITEM not in new: new.append(ITEM)
    new.append(0xFF)
    put(rom, 9, 0x7FF0, new)
    put(rom, 9, 0x4743, [0xF0, 0x7F])
