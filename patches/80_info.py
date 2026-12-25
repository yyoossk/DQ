# 担当I：ステータス画面の追加ページ（たいせい・せいちょう）／配合の本 など
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
from asm import asm
from tx import enc

BANK = 0x69
def off(bank, addr): return bank * 0x4000 + (addr - 0x4000) if bank else addr
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o + len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o + len(expect)].hex())
    rom[o:o + len(data)] = bytes(data)

FONT = 0x4F * 0x4000 + 0x10          # 4F:4010 1文字16バイト
SPECIES = 0x03 * 0x4000 + 0x0461     # 03:4461 1種43バイト
NSPECIES = 221

# ---- 共通：バンクをまたいで呼ぶ（00:00E0） B=バンク HL=アドレス
FARCALL = 0x00E0
FARCALL_SRC = '''
 ld a,($4000)
 push af
 ld a,b
 ld ($2100),a
 swap a
 rra
 and 3
 ld ($4100),a
 call $000B
 pop af
 ld ($2100),a
 swap a
 rra
 and 3
 ld ($4100),a
 ret
'''
# ---- ステータス画面からの入口（00:00A8〜）
ENTRY_SRC = '''
ENT_A:            ; 4ページ目で A：追加ページの番号を0にして次の状態へ
 xor a
 ld ($C910),a
 ld hl,$C90E
 inc (hl)
 ret
ENT_B:            ; 状態0C（元は閉じる処理）：追加ページの処理を呼び、E=0 なら元どおり閉じる
 ld hl,$6900
 rst $10
 ld a,e
 or a
 jr z,ENT_B_EXIT
 pop hl
 ret
ENT_B_EXIT:
 jp $694C
'''

RES_NAMES = ['メラ', 'ギラ', 'イオ', 'バギ', 'デイン', 'ヒャド', 'マヌーサ', 'ラリホー', 'ザキ', 'マホトラ',
             'マホトーン', 'メダパニ', 'ルカニ', 'ボミエ', 'メガンテ', 'マダンテ', 'ほのお', 'ふぶき', 'どく', 'マヒ',
             'のろい', 'やすみ', 'おどりふうじ', 'いきふうじ', 'なかまよび', 'ギガスラッシュ']

def glyph(rom, codes):
    """文字コード列（1文字＋濁点など）→ 16バイトのタイル"""
    t = bytearray(rom[FONT + codes[0] * 16: FONT + codes[0] * 16 + 16])
    for c in codes[1:]:
        g = rom[FONT + c * 16: FONT + c * 16 + 16]
        for i in range(1, 16, 2): t[i] |= g[i]
    return bytes(t)

def split_chars(b):
    out = []
    for x in b:
        if x in (0x8D, 0x8E) and out: out[-1] = out[-1] + (x,)
        else: out.append((x,))
    return out

SYM = {  # 記号のタイル（8x8）
    'sym3': [0x3C, 0x42, 0x99, 0xA5, 0xA5, 0x99, 0x42, 0x3C],   # ◎
    'sym2': [0x3C, 0x42, 0x81, 0x81, 0x81, 0x81, 0x42, 0x3C],   # ○
    'sym1': [0x00, 0x18, 0x24, 0x24, 0x42, 0x42, 0xFF, 0x00],   # △
}
def symtile(rows):
    t = bytearray()
    for r in rows: t += bytes([0xFF, r])
    return bytes(t)

POOL = list(range(0x50, 0x80)) + list(range(0x83, 0xB0))   # 文字を描くタイル（4C-4F は記号）
SYM_TILE = {3: 0x4C, 2: 0x4D, 1: 0x4E, 0: 0x4F}            # 0 は「ー」

class Page:
    """右側（列7〜19、行0〜17）の13x18の画面と、使う文字タイル"""
    def __init__(s, rom):
        s.rom = rom; s.map = [[0xE0] * 13 for _ in range(18)]; s.tiles = {}; s.next = 0
        m = s.map
        m[0][0] = 0xFA; m[0][12] = 0xFB; m[17][0] = 0xFC; m[17][12] = 0xFD
        for c in range(1, 12): m[0][c] = 0xEF; m[17][c] = 0xEE
        for r in range(1, 17): m[r][0] = 0xFE; m[r][12] = 0xFF
    def text(s, row, col, txt):
        for ch in split_chars(enc(txt)):
            if ch == (0x90,): s.map[row][col] = 0xE0
            else:
                if ch not in s.tiles:
                    s.tiles[ch] = POOL[s.next]; s.next += 1
                s.map[row][col] = s.tiles[ch]
            col += 1
    def blob(s):
        mp = bytes(x for r in s.map for x in r)
        tl = bytearray([len(s.tiles)])
        for ch, t in s.tiles.items():
            tl += bytes([t]) + glyph(s.rom, ch)
        return mp, bytes(tl)

RES_SHORT = ['メラ', 'ギラ', 'イオ', 'バギ', 'デイン', 'ヒャド', 'マヌーサ', 'ラリホー', 'ザキ', 'マホトラ',
             'マホトン', 'メダパニ', 'ルカニ', 'ボミエ', 'メガンテ', 'マダンテ', 'ほのお', 'ふぶき', 'どく', 'マヒ',
             'のろい', 'やすみ', 'おどり', 'いき', 'なかま', 'ギガ']
# たいせいのページ：2列×7行（行3,5,..15）。列1-4 名前・列5 記号、列7-10 名前・列11 記号
RES_POS = []
for pg in range(2):
    for colx in range(2):
        for r in range(7):
            i = pg * 14 + colx * 7 + r
            if i < 26: RES_POS.append((pg, 3 + r * 2, 5 + colx * 6, 1 + colx * 6, i))

def make_pages(rom):
    pages = []
    for pg in range(2):
        p = Page(rom)
        p.text(1, 2, 'たいせい')
        p.map[1][9] = 0xF1 + pg; p.text(1, 10, '／'); p.map[1][11] = 0xF2
        for (q, row, scol, ncol, i) in RES_POS:
            if q == pg: p.text(row, ncol, RES_SHORT[i])
        pages.append(p)
    p = Page(rom)
    p.text(1, 2, 'せいちょう')
    p.text(3, 1, 'げんかいレベル')
    p.text(5, 1, '＋ち')
    pages.append(p)
    p = Page(rom)
    p.text(1, 2, 'のびやすさ')
    for i, n in enumerate(['HP', 'MP', 'こうげき', 'しゅび', 'すばやさ', 'かしこさ']):
        p.text(3 + i * 2, 1, n)
    pages.append(p)
    for k in range(3):
        p = Page(rom)
        p.text(1, 2, 'とくぎ')
        p.map[1][9] = 0xF1 + k; p.text(1, 10, '／'); p.map[1][11] = 0xF3
        assert p.next == 4
        pages.append(p)
    return pages

def skill_tables(rom):
    from skilldesc import text
    names = rom[0x102113:0x102113 + 4000].split(b'\xf0')
    glyphs = []; gid = {}
    def g(ch):
        if ch == (0x90,): return 0xFD
        if ch not in gid:
            gid[ch] = len(glyphs); glyphs.append(ch)
        return gid[ch]
    nm = []; ds = []
    for i in range(0x98):
        nm.append(bytes(g(c) for c in split_chars(names[i])) + b'\xff')
        l1, l2 = text(rom, i)
        ds.append(bytes(g(c) for c in split_chars(enc(l1))) + b'\xfe' + bytes(g(c) for c in split_chars(enc(l2))) + b'\xff')
    assert len(glyphs) <= 0xFC, len(glyphs)
    gl = b''.join(glyph(rom, c) for c in glyphs)
    return nm, ds, gl

HANDLER_SRC = '''
FARCALL = $00E0
HANDLER:
 ld a,($C910)
 bit 7,a
 jr nz,H_INPUT
 call DRAW
 ld e,1
 ret
H_INPUT:
 ld a,($C910)
 and 7
 cp 4
 jr c,H_IN2
 ld a,($C846)
 ld b,a
 and $CF            ; 担当SK：とくぎのページは A・B・SELECT・START・上下 を 7A:01（並べ替え）へ
 jp nz,H_SORT
H_IN2:
 ld a,($C8DB)
 push af
 ld b,$07
 ld hl,$463A
 call FARCALL
 pop af
 ld hl,$C8DB
 cp (hl)
 jr z,H_KEYS
 ld b,$07
 ld hl,$45EE
 call FARCALL
 call DRAW
 ld b,$07
 ld hl,$466D
 call FARCALL
 ld b,$07
 ld hl,$4689
 call FARCALL
 ld e,1
 ret
H_KEYS:
 ld a,($C846)
 ld b,a
 ld a,($C910)
 and 7
 cp 4
 jp nc,H_SORT
H_KB:
 ld a,b
 bit 1,a
 jr z,H_A
 ld a,($C910)
 and 7
 jr nz,H_BACK1
 xor a
 ld ($C910),a
 ld a,$0E
 ld ($C90E),a
 ld e,1
 ret
H_BACK1:
 dec a
 ld ($C910),a
 call DRAW
 ld e,1
 ret
H_A:
 bit 0,a
 jr z,H_STAY
 ld a,$59
 call $1EFF
 ld a,($C910)
 and 7
 inc a
 cp 7
 jr z,H_EXIT
 cp 5
 jr c,H_A2
 ; とくぎの2・3ページ目：その最初の枠が空なら終わり
 push af
 sub 4
 ld b,a
 add a,a
 add a,b
 add a,$29
 ld e,a
 ld d,0
 call REC
 ld a,(hl)
 cp $98
 jr c,H_A1
 pop af
 jr H_EXIT
H_A1:
 pop af
H_A2:
 ld ($C910),a
 call DRAW
H_STAY:
 ld e,1
 ret
H_EXIT:
 xor a
 ld ($C910),a
 ld e,0
 ret

; ---- いまのモンスターの記録の先頭（CAC1 相当）+ DE を HL に
REC:
 ld hl,$CAC1
 add hl,de
 ld a,($C8EB)
 bit 1,a
 jr z,REC2
 jp $2635
REC2:
 ld a,($CAC0)
 jp $260A

; ---- 担当V2：画面（BG）に出ている右の窓（列7〜19）の字を先に空白 E0 に（C500 はそのまま）。字のタイルを先に描き替えるので、
; 窓を写し終えるまでの数コマ、前のページの字が化けて見えた。窓の線（EC-EF・FA-FF）と数字（F0-F9）は残す
BLANKP:
 ld a,($C911)
 ld l,a
 ld a,($C912)
 ld h,a
 ld de,$C500
 ld c,18
BPV_ROW:
 push hl
 ld b,32
BPV_COL:
 ld a,(de)
 inc de
 cp $E0
 jp z,BPV_NX
 cp $EC
 jp c,BPV_W
 cp $F0
 jp c,BPV_NX
 cp $FA
 jp nc,BPV_NX
 jp BPV_NX
BPV_W:
 ld a,b
 cp 26
 jp nc,BPV_NX
 cp 13
 jp c,BPV_NX
 ld a,$E0
 call $1E80
BPV_NX:
 push de
 ld a,l
 inc a
 and $1F
 ld d,a
 ld a,l
 and $E0
 or d
 ld l,a
 pop de
 dec b
 jr nz,BPV_COL
 pop hl
 push de
 ld de,32
 add hl,de
 pop de
 ld a,h
 and 3
 or $98
 ld h,a
 dec c
 jr nz,BPV_ROW
 ret

; ---- ページを描く
DRAW:
 call BLANKP
 ld a,($C910)
 and 7
 ld ($C910),a
 ld l,a
 ld h,0
 add hl,hl
 ld de,PAGETAB
 add hl,de
 ld a,(hl+)
 ld h,(hl)
 ld l,a          ; HL = ページの表（地図234バイト、タイル表）
 push hl
 ; 地図をバッファへ（C500 + 行*32 + 7）
 ld d,h
 ld e,l
 ld hl,$C507
 ld c,18
D_ROW:
 ld b,13
D_COL:
 ld a,(de)
 inc de
 ld (hl+),a
 dec b
 jr nz,D_COL
 push de
 ld de,19
 add hl,de
 pop de
 dec c
 jr nz,D_ROW
 ; 記号タイル 4C-4F
 push de
 ld de,SYMDATA
 ld hl,$94C0
 ld b,64
 call VCOPY
 pop de
 ; 文字タイル：[数] { [タイル番号] [16バイト] }...
 ld a,(de)
 inc de
 or a
 jr z,D_TDONE
 ld c,a
D_TILE:
 ld a,(de)
 inc de
 push bc
 call TILEADDR
 ld b,16
 call VCOPY
 pop bc
 dec c
 jr nz,D_TILE
D_TDONE:
 pop hl
 ; ページごとの値
 ld a,($C910)
 cp 4
 jp nc,D_SKILL
 cp 2
 jr nc,D_GROW
 ; たいせい：表 RESPOS（ページ, バッファの位置(2), 番号）の並び
 ld b,a
 ld hl,RESPOS
D_RES:
 ld a,(hl+)
 cp $FF
 jp z,D_SHOW
 cp b
 jr z,D_RES1
 inc hl
 inc hl
 inc hl
 jr D_RES
D_RES1:
 ld e,(hl)
 inc hl
 ld d,(hl)
 inc hl
 ld a,(hl+)
 push hl
 push bc
 push de
 add a,$68
 ld e,a
 ld d,0
 call REC
 ld a,(hl)
 and 3
 ld hl,SYMTILE
 add a,l
 ld l,a
 ld a,0
 adc a,h
 ld h,a
 ld a,(hl)
 pop de
 ld (de),a
 pop bc
 pop hl
 jr D_RES
D_GROW:
 cp 2
 jr nz,D_GROW2
 ; げんかいLv（+$4C）
 ld de,$004C
 call REC
 ld a,(hl)
 ld c,a
 ld b,0
 ld hl,$C500+3*32+18
 ld a,3
 call NUM
 ; ＋ち（+$62）
 ld de,$0062
 call REC
 ld a,(hl)
 ld c,a
 ld b,0
 ld hl,$C500+5*32+18
 ld a,3
 call NUM
 jp D_SHOW
D_GROW2:
 ; のびやすさ：種類の表から6つ
 ld de,$0009
 call REC
 ld a,(hl)
 ld l,a
 ld h,0
 ld d,h
 ld e,l
 add hl,hl
 add hl,de
 add hl,hl        ; *6
 ld de,GROWTH
 add hl,de
 ld de,$C500+3*32+18
 ld c,6
D_G:
 ld a,(hl+)
 push hl
 push de
 push bc
 ld c,a
 ld b,0
 ld h,d
 ld l,e
 ld a,3
 call NUM
 pop bc
 pop de
 ld hl,64
 add hl,de
 ld d,h
 ld e,l
 pop hl
 dec c
 jr nz,D_G
D_SHOW:
 ld a,($C910)
 set 7,a
 ld ($C910),a
 ld b,$07
 ld hl,$67CA
 jp FARCALL

; ---- 数字（BC、0-65535）を HL の位置（いちばん右の桁）から左へ A 桁ぶん
NUM:
NUM_L:
 push af
 push hl
 ; BC /= 10, あまり A
 ld h,b
 ld l,c
 ld bc,0
 ld e,16
 xor a
NUM_D:
 add hl,hl
 rla
 cp 10
 jr c,NUM_N
 sub 10
 inc l
NUM_N:
 dec e
 jr nz,NUM_D
 ld b,h
 ld c,l
 pop hl
 add a,$F0
 ld (hl-),a
 pop af
 dec a
 ret z
 push af
 ld a,b
 or c
 jr z,NUM_SP
 pop af
 jr NUM_L
NUM_SP:
 pop af
NUM_SPL:
 ld (hl),$E0
 dec hl
 dec a
 jr nz,NUM_SPL
 ret

; ---- タイル番号 A → VRAM アドレス HL（8800 方式）
TILEADDR:
 ld l,a
 ld h,0
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 bit 7,a
 jr nz,TA_HI
 ld a,h
 add a,$90
 ld h,a
 ret
TA_HI:
 ld a,h
 add a,$80
 ld h,a
 ret

; ---- DE から HL（VRAM）へ B バイト（画面の描画中は待つ）
VCOPY:
 di
VC_W:
 ldh a,($41)
 bit 1,a
 jr nz,VC_W
 ld a,(de)
 ld (hl+),a
 ei
 inc de
 dec b
 jr nz,VCOPY
 ret

; ---- とくぎの せつめい（ページ4〜6：枠 0-2 / 3-5 / 6-7）
LCNT = $C73F
D_SKILL:
 xor a
 ld (LCNT),a
 ; ページの数 = (とくぎの数+2)/3 を タイトルの「n/○」に
 ld c,0
DK_L:
 ld a,c
 cp 8
 jr z,DK_E
 add a,$29
 ld e,a
 ld d,0
 call REC
 ld a,(hl)
 cp $98
 jr nc,DK_E
 inc c
 jr DK_L
DK_E:
 ld a,c
 add a,2
 ld b,0
DK_D:
 cp 3
 jr c,DK_D2
 sub 3
 inc b
 jr DK_D
DK_D2:
 ld a,b
 or a
 jr nz,DK_D3
 inc a
DK_D3:
 add a,$F0
 ld ($C500+1*32+7+11),a
 ld a,($C910)
 and 7
 sub 4
 ld b,a
 add a,a
 add a,b          ; A = 最初の枠
 ld c,0           ; j
DS_LOOP:
 push af
 push bc
 add a,c
 cp 8
 jr nc,DS_NEXT
 add a,$29
 ld e,a
 ld d,0
 call REC
 ld a,(hl)
 cp $98
 jr nc,DS_NEXT
 ; A=とくぎ番号, C=j → 行 3+4j
 push af
 ld a,c
 add a,a
 add a,a
 add a,3
 ld l,a
 ld h,0
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 ld de,$C508
 add hl,de        ; HL = バッファの位置
 pop af
 push hl
 push af
 inc hl
 ld de,NAMEPTR
 call PTRA
 call DRAWSTR     ; 名前
 pop af
 pop hl
 ld de,32
 add hl,de
 ld de,DESCPTR
 call PTRA
 call DRAWSTR     ; 説明（FEで次の行）
DS_NEXT:
 pop bc
 pop af
 inc c
 ld e,a
 ld a,c
 cp 3
 ld a,e
 jr nz,DS_LOOP
 ; 担当SK：カーソル ▶・つかんだ特技の印・「セレクト：えらぶ」などの案内（7A:02）
 ld hl,$7A02
 rst $10
 jp D_SHOW

; DE=表, A=番号 → DE = 表[A]（HLは保つ）
PTRA:
 push hl
 ld l,a
 ld h,0
 add hl,hl
 add hl,de
 ld a,(hl+)
 ld d,(hl)
 ld e,a
 pop hl
 ret

; DE の文字列（FF終わり, FE改行, FD空白）を HL へ
DRAWSTR:
 push hl          ; 行の頭
DSR_L:
 ld a,(de)
 inc de
 cp $FF
 jr z,DSR_END
 cp $FE
 jr nz,DSR_C
 pop hl
 push de
 ld de,32
 add hl,de
 pop de
 push hl
 jr DSR_L
DSR_C:
 cp $FD
 jr nz,DSR_G
 ld a,$E0
 ld (hl+),a
 jr DSR_L
DSR_G:
 push hl
 push de
 call ALLOC
 pop de
 pop hl
 ld (hl+),a
 jr DSR_L
DSR_END:
 pop hl
 ret

; A=文字（gid）→ A=タイル番号。新しい文字なら VRAM に描く
ALLOC:
 ld c,a
 ld a,(LCNT)
 ld b,a
 ld e,0
AL_L:
 ld a,e
 cp b
 jr z,AL_NEW
 call LADDR
 ld a,(hl)
 cp c
 jr z,AL_HIT
 inc e
 jr AL_L
AL_HIT:
 ld a,e
 jr AL_TILE
AL_NEW:
 ld a,b
 cp 60
 jr c,AL_N2
 ld a,$E0
 ret
AL_N2:
 ld e,b
 call LADDR
 ld (hl),c
 ld a,b
 inc a
 ld (LCNT),a
 ; 字形 GLYPHS + c*16 → タイル
 ld a,b
 call POOLT
 push af
 ld l,c
 ld h,0
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 ld de,GLYPHS
 add hl,de
 ld d,h
 ld e,l
 pop af
 push af
 call TILEADDR
 ld b,16
 call VCOPY
 pop af
 ret
AL_TILE:
POOLT:
 ld hl,POOLDYN
 add a,l
 ld l,a
 ld a,0
 adc a,h
 ld h,a
 ld a,(hl)
 ret

; E=番号 → HL = C514 + (E/12)*32 + E%12
LADDR:
 push de
 ld a,e
 ld hl,$C514
 ld de,32
LA_L:
 cp 12
 jr c,LA_D
 sub 12
 add hl,de
 jr LA_L
LA_D:
 add a,l
 ld l,a
 ld a,0
 adc a,h
 ld h,a
 pop de
 ret

; ---- とくぎのページ（担当SK：並べ替え。SELECT で えらびはじめ → START で つかむ → もう一度 START で入れかえ。中身は 7A:01）
; 7A:01 の答え E：0 ここでは何もしない（A・B のページの操作へ）、1 描き直す、2 何もしない
H_SORT:
 ld hl,$7A01
 rst $10
 ld a,e
 or a
 jr nz,HS_H
 ld a,($C846)
 ld b,a
 jp H_KB
HS_H:
 dec a
 jr nz,HS_RET
 call DRAW
HS_RET:
 ld e,1
 ret

; ---- 図鑑：系統をえらぶ画面のあいだ（BG 27・28行目）に 集めた数
CNT_DRAW:
 ; この系統：C8E8 / C8E9
 ld a,($C8E8)
 ld c,a
 ld b,0
 ld hl,$9800+27*32+12
 ld a,3
 call BGNUM
 ld a,$DB
 ld hl,$9800+27*32+13
 call BGPUT
 ld a,($C8E9)
 ld c,a
 ld b,0
 ld hl,$9800+27*32+16
 ld a,3
 call BGNUM
 ; ぜんぶ：0〜NSP-1 の登録ビットを数える
 ld bc,0
 ld e,0
CD_L:
 push bc
 push de
 ld hl,$CA94
 ld a,e
 call $2A4D
 pop de
 pop bc
 jr z,CD_N
 inc c
CD_N:
 inc e
 ld a,e
 cp NSP
 jr nz,CD_L
 ld hl,$9800+28*32+12
 ld a,3
 call BGNUM
 ld a,$DB
 ld hl,$9800+28*32+13
 call BGPUT
 ld bc,NSP
 ld hl,$9800+28*32+16
 ld a,3
 call BGNUM
 ; 文字：けいとう（D4-D7）ぜんぶ（D8-DA）／（DB）
 ld de,CNTGLY
 ld hl,$8D40
 ld b,8*16
 call VCOPY
 ld hl,$9800+27*32+2
 ld a,$D4
 call BGPUT
 inc a
 call BGPUT
 inc a
 call BGPUT
 inc a
 call BGPUT
 ld hl,$9800+28*32+2
 inc a
 call BGPUT
 inc a
 call BGPUT
 inc a
 call BGPUT
 ret

; A を BG の HL へ（描画中は待つ）、HL+1
BGPUT:
 push af
 di
BP_W:
 ldh a,($41)
 bit 1,a
 jr nz,BP_W
 pop af
 ld (hl+),a
 ei
 ret

; BC を HL（いちばん右の桁）から左へ A 桁、BG に（タイル F0〜F9、空白 E0）
BGNUM:
 push hl
 push af
 ld hl,$C73C
 call NUM
 pop af
 pop hl
 ld b,a
 ld c,b
 dec c
 ld a,l
 sub c
 ld l,a
 ld a,h
 sbc a,0
 ld h,a
 ld a,$3C
 sub c
 ld e,a
 ld d,$C7
BN_L:
 ld a,(de)
 inc de
 call BGPUT
 dec b
 jr nz,BN_L
 ret

SYMTILE:
 db $E0,$4E,$4D,$4C
'''

def apply(rom):
    base = BANK * 0x4000
    assert all(b == 0xFF for b in rom[base:base + 0x4000]), 'bank 69 is not empty'
    # 共通ルーチン（ホーム）
    fc, _ = asm(FARCALL_SRC, FARCALL)
    assert len(fc) <= 32
    put(rom, 0, FARCALL, fc, expect=[0xFF] * len(fc))
    en, EL = asm(ENTRY_SRC, 0x00A8)
    assert 0x00A8 + len(en) <= 0x00BE   # 担当SN：00:00BE-00CB は担当SN の STAT の入口、00:00D0-00DC は担当B の MsgHook
    put(rom, 0, 0x00A8, en, expect=[0xFF] * len(en))
    # 07:4A52 ld hl,$C90E / inc (hl) → call ENT_A / nop
    put(rom, 0x07, 0x4A52, [0xCD, EL['ENT_A'] & 255, EL['ENT_A'] >> 8, 0x00], expect=[0x21, 0x0E, 0xC9, 0x34])
    # 07:4A5A call $694C → call ENT_B
    put(rom, 0x07, 0x4A5A, [0xCD, EL['ENT_B'] & 255, EL['ENT_B'] >> 8], expect=[0xCD, 0x4C, 0x69])

    # バンク69
    pages = make_pages(rom)
    blobs = [p.blob() for p in pages]
    growth = bytearray()
    for k in range(NSPECIES):
        growth += rom[SPECIES + k * 43 + 9: SPECIES + k * 43 + 15]
    growth += bytes(6 * (256 - NSPECIES))
    symdata = symtile(SYM['sym3']) + symtile(SYM['sym2']) + symtile(SYM['sym1']) + glyph(rom, (0x9B,))
    respos = []
    for (pg, row, scol, ncol, i) in RES_POS:
        a = 0xC500 + row * 32 + 7 + scol
        respos += [pg, a & 255, a >> 8, i]
    respos.append(0xFF)
    # 置き場所を決める：コード → 表
    nm, ds, gl = skill_tables(rom)
    pooldyn = bytes(POOL[4:64])
    EXT0 = {'GROWTH': 0, 'RESLEN': len(respos), 'NAMEPTR': 0, 'DESCPTR': 0, 'GLYPHS': 0, 'POOLDYN': 0}
    EXT0['CNTGLY'] = 0
    EXT0['NSP'] = rom[0x12*0x4000 + 0x22AC + 10]
    code0, L = asm(HANDLER_SRC + '\nPAGETAB:\n dw 0,0,0,0,0,0,0\nRESPOS:\n ds RESLEN\nSYMDATA:\n', 0x4010, extern=EXT0)
    addr = L['SYMDATA'] + len(symdata)
    ptab = []; datas = []
    for mp, tl in blobs:
        ptab.append(addr); datas.append(mp + tl); addr += len(mp) + len(tl)
    growth_addr = addr; addr += len(growth)
    pool_addr = addr; addr += len(pooldyn)
    nptr_addr = addr; addr += 2 * len(nm)
    dptr_addr = addr; addr += 2 * len(ds)
    nptrs = []; dptrs = []; strs = b''
    for x in nm: nptrs.append(addr + len(strs)); strs += x
    for x in ds: dptrs.append(addr + len(strs)); strs += x
    addr += len(strs)
    glyph_addr = addr; addr += len(gl)
    cnt_addr = glyph_addr + len(gl)
    cntgly = b''.join(glyph(rom, c) for c in split_chars(enc('けいとうぜんぶ／')))
    addr += len(cntgly)
    tabs = pooldyn + b''.join(v.to_bytes(2, 'little') for v in nptrs) + b''.join(v.to_bytes(2, 'little') for v in dptrs) + strs + gl + cntgly
    src = HANDLER_SRC + '\nPAGETAB:\n dw %s\nRESPOS:\n db %s\nSYMDATA:\n' % (','.join(str(a) for a in ptab), ','.join(str(x) for x in respos))
    code, L = asm(src, 0x4010, extern={'NSP': rom[0x12*0x4000 + 0x22AC + 10], 'CNTGLY': cnt_addr, 'GROWTH': growth_addr, 'POOLDYN': pool_addr, 'NAMEPTR': nptr_addr, 'DESCPTR': dptr_addr, 'GLYPHS': glyph_addr})
    assert L['SYMDATA'] == 0x4010 + len(code)
    blob = code + symdata + b''.join(datas) + bytes(growth) + tabs
    assert 0x4010 + len(blob) <= 0x8000, hex(0x4010 + len(blob))
    rom[base] = BANK
    rom[base + 1: base + 3] = (L['HANDLER']).to_bytes(2, 'little')   # 69:00 ステータスの追加ページ
    rom[base + 3: base + 5] = (L['HANDLER']).to_bytes(2, 'little')   # 69:01（予備）
    rom[base + 5: base + 7] = (L['CNT_DRAW']).to_bytes(2, 'little')  # 69:02 図鑑の集めた数
    # 12:61CC call $40B4 → 12:7F80（call $40B4 / ld hl,$6902 / rst $10 / ret）
    put(rom, 0x12, 0x7F80, [0xCD, 0xB4, 0x40, 0x21, 0x02, 0x69, 0xD7, 0xC9], expect=[0xFF] * 8)
    put(rom, 0x12, 0x61CC, [0xCD, 0x80, 0x7F], expect=[0xCD, 0xB4, 0x40])
    # 12:61EE / 12:61FB call $40E5（カーソルが動いた後の描き直し）→ 12:7F88（call $40E5 / ld hl,$6902 / rst $10 / ret）
    put(rom, 0x12, 0x7F88, [0xCD, 0xE5, 0x40, 0x21, 0x02, 0x69, 0xD7, 0xC9], expect=[0xFF] * 8)
    put(rom, 0x12, 0x61EE, [0xCD, 0x88, 0x7F], expect=[0xCD, 0xE5, 0x40])
    put(rom, 0x12, 0x61FB, [0xCD, 0x88, 0x7F], expect=[0xCD, 0xE5, 0x40])
    put(rom, 0x12, 0x615E, [0xCD, 0x88, 0x7F], expect=[0xCD, 0xE5, 0x40])   # QA2：系統の画面を開いた直後も 集めた数 を出す（ここの写しで消えていた）
    # 担当J3：集めた数の字（タイル D4-DB）のうち DA・DB は、フィールドの下の段の手持ちのしるし（DA-DC、01:4941 が描く）と同じ所。
    # 図鑑を閉じたあと（12:610B〜 の閉じる処理の ld hl,$0604 / rst $10 のあと）に 01:4941 を呼んで しるしを描き直す
    put(rom, 0x12, 0x7FB0, [0x21, 0x04, 0x06, 0xD7, 0x06, 0x01, 0x21, 0x41, 0x49, 0xCD, 0xE0, 0x00, 0xC9], expect=[0xFF] * 13)
    put(rom, 0x12, 0x611F, [0xCD, 0xB0, 0x7F, 0x00], expect=[0x21, 0x04, 0x06, 0xD7])
    put(rom, BANK, 0x4010, blob)
