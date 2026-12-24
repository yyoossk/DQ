# 担当U：24 限界レベル と ＋値 を ひと目で
#   配合の親を選ぶ画面（1ぴきめ 0A:4EFB・あいて 0A:51E9 の窓）と、牧場の一覧（12:472F の下の窓）に「＋N　げんかいNN」を出す。
#   ＋値＝記録+62（配合の予告 63:01 が子の＋値 DA77 を作るもとと同じ欄）、限界Lv＝記録+4C（ゲームが使う値）
# 中身は F0_limitplus.asm（rgbds で組み立ててバンク72 に入れる）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x72

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None, empty=False):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    if empty:
        assert all(b == 0xFF for b in rom[o:o+len(data)]), ('%02X:%04X not empty' % (bank, addr))
    rom[o:o+len(data)] = bytes(data)

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'F0_limitplus.sym')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'F0_limitplus.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        return open(out, 'rb').read()

def glyphs(rom):
    # フォント 4F:4010（1字16バイト、偶数バイト=FF・奇数バイト=字）。げ＝け＋゛
    def ch(c):
        o = off(0x4F, 0x4010) + c*16
        return bytearray(rom[o:o+16])
    def daku(c):
        g, d = ch(c), ch(0x8D)
        for i in range(1, 16, 2): g[i] |= d[i]
        return g
    out = ch(0xA2) + daku(0x2C) + ch(0x55) + ch(0x29) + ch(0x25)   # ＋ げ ん か い
    assert len(out) == 80
    return bytes(out)

def apply(rom: bytearray):
    b = assemble()
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク72が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
    put(rom, BANK, 0x7000, glyphs(rom), empty=True)

    # 配合の親を選ぶ画面：0A:4EFB（ld a,(C8E3)）→ jp 0A:7EE0
    #   7EE0: ld a,(C8E3) / call 4EFE（元の続き：L・レベル・P）/ ld d,0 / rst 72:01 / ret
    put(rom, 0x0A, 0x7EE0, [0xFA, 0xE3, 0xC8, 0xCD, 0xFE, 0x4E, 0x16, 0x00,
                            0x21, 0x01, BANK, 0xD7, 0xC9], empty=True)
    put(rom, 0x0A, 0x4EFB, [0xC3, 0xE0, 0x7E], expect=[0xFA, 0xE3, 0xC8])
    # あいてを選ぶ画面：0A:51E9（ld de,C8E8）→ jp 0A:7EF0
    #   7EF0: ld de,C8E8 / call 51EC（元の続き：1ぴきめ と あいて の L・レベル・P）/ ld d,2 / rst 72:01 / ret
    put(rom, 0x0A, 0x7EF0, [0x11, 0xE8, 0xC8, 0xCD, 0xEC, 0x51, 0x16, 0x02,
                            0x21, 0x01, BANK, 0xD7, 0xC9], empty=True)
    put(rom, 0x0A, 0x51E9, [0xC3, 0xF0, 0x7E], expect=[0x11, 0xE8, 0xC8])

    # 牧場の一覧：12:472F（push af / ld hl,CB0C）→ jp 12:7DE0
    #   7DE0: push af / call 7DED / pop af / ld e,a / ld d,1 / rst 72:01 / ret
    #   7DED: push af / ld hl,CB0C / jp 4733（元の続き：L・レベル・P）
    put(rom, 0x12, 0x7DE0, [0xF5, 0xCD, 0xED, 0x7D, 0xF1, 0x5F, 0x16, 0x01,
                            0x21, 0x01, BANK, 0xD7, 0xC9], empty=True)
    put(rom, 0x12, 0x7DED, [0xF5, 0x21, 0x0C, 0xCB, 0xC3, 0x33, 0x47], empty=True)
    put(rom, 0x12, 0x472F, [0xC3, 0xE0, 0x7D], expect=[0xF5, 0x21, 0x0C])
