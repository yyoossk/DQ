# 担当O：63 場面の切り替えを速く、66 SELECT に道具、76 お城の中ですぐ移動（いどう）
# 中身は D0_quick.asm（rgbds）。場所は LOCKS.md の「担当O」
import os, subprocess, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect):
    o = off(bank, addr)
    assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

REGIONS = [(0x06, 0x7FE0, 0x7FF0), (0x07, 0x7FF0, 0x8000), (0x6E, 0x4000, 0x8000)]

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'D0_quick.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'D0_quick.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    # 63：フェード（暗転・明転）の1段の幅を 5→10 にして段の数を 7→4 に（待ち時間だけ。読み込みの順番は同じ）
    put(rom, 0x17, 0x448E, [0x0A], [0x05])   # CGB 明るさを上げる側 add a,$05
    put(rom, 0x17, 0x44B9, [0x0A], [0x05])   # CGB 下げる側 sub $05
    put(rom, 0x00, 0x1BED, [0x0A], [0x05])   # GB
    put(rom, 0x00, 0x1C18, [0x0A], [0x05])
    b = assemble()
    for bank, s, e in REGIONS:
        o1, o2 = off(bank, s), off(bank, e)
        new = b[o1:o2]
        used = len(new.rstrip(b'\xff'))
        assert all(x == 0xFF for x in rom[o1:o1+used]), ('not free', hex(bank), hex(s))
        rom[o1:o1+used] = new[:used]
    # 66：お城のフィールドの SELECT（地図の番号を比べる所）→ 06:7FE0
    put(rom, 0x06, 0x60DF, [0xC3, 0xE0, 0x7F, 0x00, 0x00, 0x00, 0x00, 0x00], [0xFE, 0x50, 0x38, 0x3A, 0xFE, 0x5D, 0x30, 0x36])
    # 66：メニューの毎フレーム（07:01 の入口 ld a,(C90D)）→ 07:7FF0
    put(rom, 0x07, 0x4009, [0xCD, 0xF0, 0x7F], [0xFA, 0x0D, 0xC9])
