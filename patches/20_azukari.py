# 担当B：フィールドのメニューに「あずかり」（どうぐ・おかね／モンスター／とうみん／はいごう）、
#        「せってい」、旅の扉の中だけ「ちゅうだん」を足す。中身は 20_azukari.asm（rgbds）
import os, subprocess, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def lo0(a): return a & 0xFF
def hi0(a): return a >> 8

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect):
    o = off(bank, addr)
    assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

# 自作コードを置く場所（組み立てた ROM からここだけ写す）
REGIONS = [(0x00, 0x00D0, 0x00E0),   # 担当SN：前は 00:3F90。そこは音の処理のビブラートの表（00:3F52-3FD1）の中だった
           (0x04, 0x7F00, 0x7F40), (0x06, 0x7F00, 0x7FE0),
           (0x12, 0x7F00, 0x7F20), (0x07, 0x7C00, 0x8000), (0x62, 0x4000, 0x8000)]

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, '20_azukari.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, '20_azukari.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    b = assemble()
    for bank, s, e in REGIONS:
        o1, o2 = off(bank, s), off(bank, e)
        new = b[o1:o2]
        used = len(new.rstrip(b'\xff'))
        assert all(x == 0xFF for x in rom[o1:o1+used]), ('not free', hex(bank), hex(s))
        rom[o1:o1+used] = new[:used]
    # メッセージ番号 0Axx を自作へ
    put(rom, 0x00, 0x0EC5, [0xC3, lo0(0x00D0), hi0(0x00D0)], [0x5D, 0x54, 0x7C])
    # 台本の読み出し（D8D4 bit7 なら自作の台本）
    put(rom, 0x04, 0x71EF, [0xC3, 0x00, 0x7F], [0xFA, 0xD3, 0xD8])
    # フィールドの毎フレーム：メニューを閉じたあとに台本を始める
    put(rom, 0x06, 0x400D, [0x00, 0x7F], [0x34, 0x60])   # 飛び先表 06:06 の 6034 を 7F00 に
    # 牧場の窓：「とうみん」から始める
    put(rom, 0x12, 0x4507, [0xC3, 0x00, 0x7F], [0x11, 0x55, 0x45])
    sym = {}
    for l in open(os.path.join(HERE, '20_azukari.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]:
            sym[p[1]] = int(p[0].split(':')[1], 16)
    lo, hi = lambda a: a & 0xFF, lambda a: a >> 8
    # メニュー：窓を描く・十字キー・選んだ項目・カーソルの表
    put(rom, 0x07, 0x402B, [0xCD, lo(sym['MenuBox']), hi(sym['MenuBox']), 0x00, 0x00, 0x00],
        [0x11, 0xFA, 0x6E, 0xCD, 0x99, 0x67])
    put(rom, 0x07, 0x43D0, [0xC3, lo(sym['NewDir']), hi(sym['NewDir'])], [0xFA, 0x46, 0xC8])
    put(rom, 0x07, 0x44A8, [0xC3, lo(sym['NewSel']), hi(sym['NewSel'])], [0xFA, 0xDA, 0xC8])
    # 担当SW：カーソルの表は PickCur が選ぶ（START の窓が出ている間は行5・小窓のカーソルを画面の外へ）
    for a in (0x4052, 0x445C):
        put(rom, 0x07, a, [0xCD, lo(sym['PickCur']), hi(sym['PickCur'])], [0x11, 0xB4, 0x44])
    # 担当SW：メニューの START の窓を開け閉めしたあと、メニューの窓を元に戻す
    put(rom, 0x07, 0x4024, [0xCD, lo(sym['InfoOpen']), hi(sym['InfoOpen'])], [0xCD, 0x5C, 0x40])
    put(rom, 0x07, 0x4413, [0xCD, lo(sym['InfoTog']), hi(sym['InfoTog'])], [0xCD, 0x5C, 0x40])
