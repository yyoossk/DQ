# 担当J：戦闘の表示（21 仲間になりやすさのハート・22 敵のHPゲージ）ほか
# 中身は 90_battleui.asm（rgbds で組み立ててバンク6Aに入れる）。タイルの絵はここで作って asm に渡す
import os, sys, subprocess, tempfile
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tools'))
from tx import enc

BANK = 0x6A
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def tile(px):
    """px: 8 行 x 8 文字（'.'=0 透明, 'w'=1 地, 'g'=2 色, 'k'=3 黒）-> 16 バイト"""
    m = {'.': 0, 'w': 1, 'g': 2, 'k': 3}
    out = []
    for row in px:
        lo = hi = 0
        for x, ch in enumerate(row):
            v = m[ch]
            lo |= (v & 1) << (7 - x); hi |= (v >> 1) << (7 - x)
        out += [lo, hi]
    return out

FONT = 0x4F * 0x4000 + 0x10
RES_IDX = [0, 1, 2, 3, 4, 5, 16, 17]          # メラ ギラ イオ バギ デイン ヒャド ほのお ふぶき（耐性の番号）
RES_INIT = ['メ', 'ギ', 'イ', 'バ', 'デ', 'ヒ', 'ほ', 'ふ']
SYMROWS = {0: [0, 0, 0, 0x7E, 0, 0, 0, 0],                       # ー（耐性なし＝よくきく）
           1: [0x00, 0x18, 0x24, 0x24, 0x42, 0x42, 0xFF, 0x00],  # △
           2: [0x3C, 0x42, 0x81, 0x81, 0x81, 0x81, 0x42, 0x3C],  # ○
           3: [0x3C, 0x42, 0x99, 0xA5, 0xA5, 0x99, 0x42, 0x3C]}  # ◎

XROWS = [0x00, 0x42, 0x24, 0x18, 0x18, 0x24, 0x42, 0x00]   # ×（担当BT）

def outline(fg):
    """fg: 8x8 の真偽 -> 文字列の行（k=字, w=ふち, .=透明）"""
    rows = []
    for y in range(8):
        r = ''
        for x in range(8):
            if fg[y][x]: r += 'k'; continue
            near = any(0 <= y+dy < 8 and 0 <= x+dx < 8 and fg[y+dy][x+dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1))
            r += 'w' if near else '.'
        rows.append(r)
    return rows

def font_fg(rom, codes):
    g = bytearray(rom[FONT + codes[0]*16: FONT + codes[0]*16 + 16])
    for c in codes[1:]:
        h = rom[FONT + c*16: FONT + c*16 + 16]
        for i in range(1, 16, 2): g[i] |= h[i]
    return [[bool((g[2*y+1] >> (7-x)) & 1) for x in range(8)] for y in range(8)]

ROM = None

def make_tiles():
    tiles = []
    # HP ゲージ左（0-7）：左端の黒い縁 + 中の7マス（左から k マスが色）
    for k in range(8):
        rows = []
        for y in range(8):
            if y in (0, 1, 7): rows.append('........'); continue
            if y in (2, 6): rows.append('kkkkkkkk'); continue
            rows.append('k' + ''.join('g' if x < k else 'w' for x in range(7)))
        tiles.append(rows)
    # HP ゲージ右（8-15）：中の7マス（左から k マスが色）+ 右端の黒い縁
    for k in range(8):
        rows = []
        for y in range(8):
            if y in (0, 1, 7): rows.append('........'); continue
            if y in (2, 6): rows.append('kkkkkkkk'); continue
            rows.append(''.join('g' if x < k else 'w' for x in range(7)) + 'k')
        tiles.append(rows)
    # ハート（16-19）：段階 0-3（下から色がたまる）
    shape = ['.##.##..', '#######.', '#######.', '#######.', '.#####..', '..###...', '...#....', '........']
    ins = lambda x, y: 0 <= y < 8 and 0 <= x < 8 and shape[y][x] == '#'
    fill_from = {0: 99, 1: 4, 2: 2, 3: 0}   # この行より下を色にする
    for lv in range(4):
        rows = []
        for y in range(8):
            r = ''
            for x in range(8):
                if not ins(x, y): r += '.'; continue
                edge = not (ins(x-1, y) and ins(x+1, y) and ins(x, y-1) and ins(x, y+1))
                if edge: r += 'k'
                else: r += 'g' if y >= fill_from[lv] else 'w'
            rows.append(r)
        tiles.append(rows)
    # 弱点の表示（20-27 頭文字、28-31 ー△○◎）と図鑑のしるし（32）
    for ch in RES_INIT:
        tiles.append(outline(font_fg(ROM, list(enc(ch)))))
    for v in range(4):
        tiles.append(outline([[bool((SYMROWS[v][y] >> (7-x)) & 1) for x in range(8)] for y in range(8)]))
    # 本（表紙・背・題の札・下に紙）。表紙は g（CGB はパレット7の茶、GB は薄い灰）
    tiles.append(['.kkkkkk.', 'kgkggggk', 'kgkgkkgk', 'kgkggggk', 'kgkggggk', 'kgkkkkkk', 'kkwwwwwk', '.kkkkkk.'])
    # 担当BT：特技の効きめの印「×」（33。◎○△ は 31・30・29 を使う。バンク77 が置く）
    tiles.append(outline([[bool((XROWS[y] >> (7-x)) & 1) for x in range(8)] for y in range(8)]))
    # 担当BU：敵3体のときの短いゲージ（34-40）：両端の黒い縁 + 中の6マス（左から k マスが色）。
    # 敵3体でゲージ2枚・ハート・本だと ゲージの段に12個並び、1行10個の制限で右の敵のハートなどが消えていた
    global SHORT0
    SHORT0 = len(tiles)
    for k in range(7):
        rows = []
        for y in range(8):
            if y in (0, 1, 7): rows.append('........'); continue
            if y in (2, 6): rows.append('kkkkkkkk'); continue
            rows.append('k' + ''.join('g' if x < k else 'w' for x in range(6)) + 'k')
        tiles.append(rows)
    return b''.join(bytes(tile(t)) for t in tiles)

SHORT0 = None

def make_restab():
    b = 0x03*0x4000 + (0x4461 - 0x4000)
    out = []
    for sp in range(256):
        d = ROM[b + sp*43: b + sp*43 + 43]
        out += [d[15 + i] & 3 for i in RES_IDX]
    return bytes(out)

def assemble():
    data = make_tiles()
    rt = make_restab()
    with open(os.path.join(HERE, '90_res.inc'), 'w') as f:
        for i in range(0, len(rt), 16):
            f.write('    db ' + ','.join('$%02X' % b for b in rt[i:i+16]) + '\n')
    with open(os.path.join(HERE, '90_tiles_data.inc'), 'w') as f:
        for i in range(0, len(data), 16):
            f.write('    db ' + ','.join('$%02X' % b for b in data[i:i+16]) + '\n')
    with open(os.path.join(HERE, '90_tiles.inc'), 'w') as f:
        # しるし：タイル0の3行目と、最後のタイルの3行目
        last = len(data)//16 - 1
        f.write('DEF SIG0 EQU $%02X\nDEF SIG1 EQU $%02X\nDEF SIG2 EQU $%02X\nDEF SIG3 EQU $%02X\n' %
                (data[6], data[7], data[last*16+6], data[last*16+7]))
        f.write('DEF NTILEBYTES EQU %d\nDEF LASTTILE EQU %d\n' % (len(data), last))
        f.write('DEF SHORT0 EQU %d\n' % SHORT0)
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, '90_battleui.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, '90_battleui.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    return b[BANK*0x4000:(BANK+1)*0x4000]

def apply(rom):
    base = BANK*0x4000
    global ROM
    ROM = bytes(rom)
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 6A is not empty'
    rom[base:base+0x4000] = assemble()
    # 戦闘中の毎フレーム処理（mode 2 = 50:01）を 6A:01 経由に（6A:01 が 50:01 を呼んでからゲージを足す）
    put(rom, 0x00, 0x04F3, [0x21, 0x01, BANK], expect=[0x21, 0x01, 0x50])
    # 担当V3：50:6D56（C500 を画面へ写す）の頭 ld a,[$D9F8] → call 50:7E3B（6A:05 Orphan で 絵の消えた敵のゲージを消してから元の命令）
    put(rom, 0x50, 0x6D56, [0xCD, 0x3B, 0x7E], expect=[0xFA, 0xF8, 0xD9])
    put(rom, 0x50, 0x7E3B, [0xE5, 0xC5, 0xD5,             # push hl / bc / de
                            0x21, 0x05, BANK, 0xD7,       # ld hl,$6A05 / rst $10
                            0xD1, 0xC1, 0xE1,             # pop de / bc / hl
                            0xFA, 0xF8, 0xD9,             # ld a,[$D9F8]（元）
                            0xC9], expect=[0xFF]*14)      # ret（50:7E3B-7E48）
    # 担当V3：50:7E49-7E4F（担当Q の FightHook の jp $7E49 から）：68:05 でコマンドの窓の字を消してから 元の 50:57BC へ
    put(rom, 0x50, 0x7E49, [0x21, 0x05, 0x68, 0xD7, 0xC3, 0xBC, 0x57], expect=[0xFF]*7)
    # 担当BU：50:40C6-40D1（ld hl,$8000 / call $194A / ld a,2 / ld [$DA80],a / ret）→ ld hl,$6A06 / rst $10 / ret（6A:06 AnimLoad が同じことをする）
    put(rom, 0x50, 0x40C6, [0x21, 0x06, BANK, 0xD7, 0xC9] + [0x00]*7,
        expect=[0x21, 0x00, 0x80, 0xCD, 0x4A, 0x19, 0x3E, 0x02, 0xEA, 0x80, 0xDA, 0xC9])
