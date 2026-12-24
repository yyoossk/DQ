# 担当SX：ふかさせる・配合のあとの すぐ ふか で、生まれる子の オス／メス を選ぶ。中身は C8_sexsel.asm（0A:7C00-7DFF）
# 0A:592F-5931（ld a,(C906) → jp FukaDisp）、0A:5C15-5C17（ld a,(C8E3) → jp FukaPick）、
# 09:4025-4026（サブプログラム表の 0E：4033 何もしない → 4029＝0A:00 へ）、0A:4023-4024（0A の表の 0E：4027 ret → Sub0E）
# 台本：0D:7F00 Ev0New の .born に FF04 000E 0000 を足した（30_haigou.asm）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
def off(bank, addr): return bank*0x4000 + (addr - 0x4000)
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)
def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'C8_sexsel.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'C8_sexsel.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    sym = {}
    for l in open(os.path.join(HERE, 'C8_sexsel.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: sym[p[1]] = int(p[0].split(':')[1], 16)
    return b, sym
def apply(rom):
    b, sym = assemble()
    lo, hi = 0x7C00, 0x7E00
    o = off(0x0A, lo)
    assert all(x == 0xFF for x in rom[o:o+(hi-lo)]), 'bank 0A 7C00- is not empty'
    rom[o:o+(hi-lo)] = b[o:o+(hi-lo)]
    d, p, s = sym['FukaDisp'], sym['FukaPick'], sym['Sub0E']
    put(rom, 0x0A, 0x592F, [0xC3, d & 0xFF, d >> 8], expect=[0xFA, 0x06, 0xC9])
    put(rom, 0x0A, 0x5C15, [0xC3, p & 0xFF, p >> 8], expect=[0xFA, 0xE3, 0xC8])
    put(rom, 0x09, 0x4025, [0x29, 0x40], expect=[0x33, 0x40])
    put(rom, 0x0A, 0x4023, [s & 0xFF, s >> 8], expect=[0x27, 0x40])
