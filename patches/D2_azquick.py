# 担当AZ：メニューの「あずかり→はいごう」を 地図を移さずに（配合の部屋・ほこらへ行かない）。中身は D2_azquick.asm（rgbds）
# 0A:5776-577A・0A:57CE-57D2・04:654B-654F・12:5EBE-5EC0・0A:5D41-5D45（担当AZ2 FukaWarp：じいさんの「ふかさせる」も移さない）を jp に。コードは 0A:7E40-・04:77C0-・12:7E40-
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr
REGIONS = [(0x0A, 0x7E40, 0x7EE0), (0x04, 0x77C0, 0x7800), (0x12, 0x7E40, 0x7EC0), (0x09, 0x7DA0, 0x7DE0)]  # 09 は担当FK

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'D2_azquick.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'D2_azquick.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    b = assemble()
    for bank, s, e in REGIONS:
        o1, o2 = off(bank, s), off(bank, e)
        used = len(b[o1:o2].rstrip(b'\xff'))
        assert all(x == 0xFF for x in rom[o1:o1+used]), ('not free', hex(bank), hex(s))
        rom[o1:o1+used] = b[o1:o1+used]
    sym = {}
    for l in open(os.path.join(HERE, 'D2_azquick.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: sym[p[1]] = int(p[0].split(':')[1], 16)
    for bank, at, name, expect in ((0x0A, 0x5776, 'HaiWarp', [0x3E, 0x08, 0xEA, 0x6D, 0xC9]),
                                   (0x0A, 0x57CE, 'HaiFade', [0x3E, 0x03, 0xCD, 0x5B, 0x1A]),
                                   (0x04, 0x654B, 'HatchWarp', [0x3E, 0x08, 0xEA, 0x6D, 0xC9]),
                                   (0x0A, 0x5D41, 'FukaWarp', [0x3E, 0x08, 0xEA, 0x6D, 0xC9])):   # 担当AZ2：ふかさせる
        o = off(bank, at)
        assert bytes(rom[o:o+5]) == bytes(expect), ('%02X:%04X' % (bank, at), rom[o:o+5].hex())
        a = sym[name]
        rom[o:o+5] = bytes([0xC3, a & 0xFF, a >> 8, 0x00, 0x00])
    # 担当FK：09:66E6-66E8（名前の画面の終わり ld hl,$0B01 → jp NameEnd）
    o = off(0x09, 0x66E6)
    assert bytes(rom[o:o+14]) == bytes([0x21, 0x01, 0x0B, 0xD7, 0x21, 0x02, 0x0B, 0xD7, 0xCD, 0xE7, 0x28, 0xCD, 0xC0, 0x29]), rom[o:o+14].hex()
    a = sym['NameEnd']
    rom[o:o+3] = bytes([0xC3, a & 0xFF, a >> 8])
    o = off(0x12, 0x5EBE)
    assert bytes(rom[o:o+11]) == bytes([0x21, 0x01, 0x00, 0xCD, 0x1F, 0x44, 0x3E, 0x01, 0xEA, 0x05, 0xC9]), rom[o:o+11].hex()
    a = sym['TouBack']
    rom[o:o+3] = bytes([0xC3, a & 0xFF, a >> 8])
