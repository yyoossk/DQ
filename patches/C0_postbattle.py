# 担当N：戦闘のあとの回復(28)・牧場にも同じ経験値(30)・他国マスターに会いやすく(32)・経験値の倍率(34)・敵と出会う頻度(35)
# 中身は C0_postbattle.asm（rgbds で組み立ててバンク6Dに入れる）。設定は SRAM BFF2（LOCKS.md）
import os, subprocess, tempfile
BANK = 0x6D
MSG_AUTOBANK = 0x71   # 文字グループ2 に足す文の番号（C0_postbattle.asm の AddGold が C917/C918 に入れる）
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
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'C0_postbattle.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'C0_postbattle.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    sym = {}
    for l in open(os.path.join(HERE, 'C0_postbattle.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: sym[p[1]] = int(p[0].split(':')[1], 16)
    return b[BANK*0x4000:(BANK+1)*0x4000], sym

def jr(frm_next, to):
    r = to - frm_next
    assert -128 <= r < 128
    return r & 0xFF

def apply(rom):
    base = BANK*0x4000
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 6D is not empty'
    code, sym = assemble()
    rom[base:base+0x4000] = code
    # 他国マスターの出現しきい値の表（16:7886 から64バイト）を写す
    t = sym['MasterTable']
    rom[off(BANK, t):off(BANK, t)+64] = rom[off(0x16, 0x7886):off(0x16, 0x7886)+64]

    # 30 牧場の経験値（50:443C-4455 → 6D:01、4456 へ）
    put(rom, 0x50, 0x443C, [0x21, 0x01, BANK, 0xD7, 0x18, jr(0x4442, 0x4456)] + [0]*20,
        expect=[0xFA, 0x23, 0xDD, 0x6F, 0xFA, 0x24, 0xDD, 0x67, 0xFA, 0x25, 0xDD, 0x5F, 0x3E, 0x10, 0xCD, 0xED, 0x21,
                0x7D, 0xE0, 0xDB, 0x7C, 0xE0, 0xDC, 0x7B, 0xE0, 0xDD])
    # 28 戦闘のあと（50:465D の 01:06 呼び出しを 6D:02 へ）
    put(rom, 0x50, 0x465D, [0x21, 0x02, BANK, 0xD7], expect=[0x21, 0x06, 0x01, 0xD7])
    # 担当MH 他国マスターに負けて全員倒れたとき（50:4769-4782 の「1ぴきめを HP1 で生き返らせる」→ 6D:0A MastLose）
    put(rom, 0x50, 0x4769, [0x21, 0x0A, BANK, 0xD7, 0xC9] + [0]*21,
        expect=[0xFA, 0x8E, 0xCA, 0x21, 0x11, 0xCB, 0xCD, 0x0A, 0x26, 0x36, 0x01, 0x23, 0x36, 0x00,
                0xFA, 0x8E, 0xCA, 0x21, 0x0B, 0xCB, 0xCD, 0x0A, 0x26, 0x36, 0x00, 0xC9])
    # 34 経験値の倍率（50:439E-43A6 → 6D:05、B=1 なら 43E0）
    put(rom, 0x50, 0x439E, [0x21, 0x05, BANK, 0xD7, 0x78, 0xB7, 0x20, jr(0x43A6, 0x43E0), 0x00],
        expect=[0x21, 0x23, 0xDD, 0x2A, 0xB6, 0x23, 0xB6, 0x28, 0x39])
    # 32 他国マスター：条件を満たしたとき（16:627E-6289）
    put(rom, 0x16, 0x627E, [0x21, 0x04, BANK, 0xD7, 0x78, 0xB7, 0x20, jr(0x6286, 0x62CF), 0x18, jr(0x6288, 0x629F), 0, 0],
        expect=[0xCD, 0xA3, 0x16, 0xFA, 0x99, 0xC8, 0xCB, 0x47, 0x28, 0x47, 0x18, 0x15])
    # 32 他国マスター：ふつう（16:628A-629E）
    put(rom, 0x16, 0x628A, [0x21, 0x03, BANK, 0xD7, 0x78, 0xB7, 0x20, jr(0x6292, 0x62B5), 0x18, jr(0x6294, 0x629F)] + [0]*11,
        expect=[0xCD, 0xA3, 0x16, 0xFA, 0x38, 0xC9, 0x21, 0x86, 0x78, 0x85, 0x6F, 0x3E, 0x00, 0x8C, 0x67, 0xFA, 0x99, 0xC8, 0xBE, 0x38, 0x16])
    # 35 出会う頻度：判定（16:6F05-6F10）と減り方（16:6F78-6F7E）
    put(rom, 0x16, 0x6F05, [0x21, 0x06, BANK, 0xD7, 0x78, 0xB7, 0xC0] + [0]*5,
        expect=[0xFA, 0xEB, 0xC8, 0xCB, 0x57, 0xC0, 0xCB, 0x6F, 0xC0, 0xCB, 0x77, 0xC0])
    # rst $10 は BC を壊すので、表の値を E に入れ、元の値(BC)はスタックに積まれたまま 6D で読む
    put(rom, 0x16, 0x6F73, [0x5E, 0x21, 0x07, BANK, 0xD7, 0xC1] + [0]*6,
        expect=[0x7E, 0xC1, 0xCD, 0xB5, 0x21, 0x3E, 0x40, 0xCD, 0xED, 0x21, 0x5D, 0x54])
    # 36 扉の宝箱のお金に倍率（01:5B95）
    put(rom, 0x01, 0x5B95, [0x21, 0x08, BANK, 0xD7, 0x00], expect=[0xFA, 0x91, 0xD7, 0xE0, 0xD5])
    # 60 お金を足す 00:27E9 を 6D:09 へ（push de / ld d,h / ld e,l / rst / pop af / ret）
    put(rom, 0x00, 0x27E9, [0xD5, 0x54, 0x5D, 0x21, 0x09, BANK, 0xD7, 0xF1, 0xC9, 0x00],
        expect=[0x4B, 0x54, 0x5D, 0x21, 0x4B, 0xCA, 0xCD, 0x92, 0x28, 0xC9])

    # 60 扉の宝箱のお金を自動で預けたときの文：文字グループ2（バンク41、00:0D5A で出す）に 0x71 番を足す。
    #   グループ2 の表は A0_finder.py が 41:7A00 へ移して 0x70 番（170）を足している（0x71 番の所はその文で埋まる）ので、
    #   表をもう一度 41:7C00 へ写して 0x71 番を足す。文は元の 0215「テリーは／○Gを てにいれた。▽」に1行足したもの
    gt, g2new = 0x401C, 0x7C00
    g2 = rom[off(0x41, gt + 4)] | rom[off(0x41, gt + 5)] << 8
    assert g2 == 0x7A00, hex(g2)
    msg = bytes.fromhex('f6 3e f1 f9 00 10 54 90 37 3a 25 51 33 8f f7'      # テリーは／{F9 00}Gを てにいれた。▽
                        ' ef ee 24 30 8d 29 4f 2f 8d 4d 3a 90 28 2b 36 33 8f f7 f0')   # あずかりじょに おくった。▽
    q = g2new + (MSG_AUTOBANK + 1) * 2
    assert all(x == 0xFF for x in rom[off(0x41, g2new):off(0x41, q) + len(msg)])
    rom[off(0x41, g2new):off(0x41, g2new) + MSG_AUTOBANK * 2] = rom[off(0x41, g2):off(0x41, g2) + MSG_AUTOBANK * 2]
    put(rom, 0x41, g2new + MSG_AUTOBANK * 2, [q & 0xFF, q >> 8])
    put(rom, 0x41, q, msg)
    put(rom, 0x41, gt + 4, [g2new & 0xFF, g2new >> 8])

    # 142 レベルが上がったときの能力の上がり方を、3ページから1ページ（2行×3つ）にまとめる
    #   元：40:71BF／41:71BF（同じ写し）の文章「なまえ さいだいHP +n／レベルn さいだいMP +n ▽ …」3ページ
    #   新：「HP+n  MP+n  こう+n／しゅ+n すば+n かし+n ▽」1ページ（E8 列 行 で位置を決める。数は元と同じ F9 20〜34）
    old_head = bytes.fromhex('edf900e806002e25338d251119')
    new = bytes.fromhex('ede8000011' '19a2f920e8060016' '19a2f924e80c002d' '26a2f928e800012f' '4ba2f92ce806013' '03e8da2f930e80c' '01292fa2f934faf7f0'.replace(' ', ''))
    for b in (0x40, 0x41):
        o = off(b, 0x71BF)
        assert bytes(rom[o:o+len(old_head)]) == old_head, hex(b)
        rom[o:o+len(new)] = new
