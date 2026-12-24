# 担当BT：特技の効きめの印（めいれいさせろ で特技を選ぶ間、◎○△× を出す）。中身は F6_effmark.asm（バンク77 全体）
# つなぐ所：90_battleui.asm の Frame（6A:01、毎フレームのスプライト作り）から EffMark → 77:01。× のタイルは 90_battleui.py（担当J のタイル33）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x77

def eft(rom):
    """特技ごとに：敵に使う特技（54 の特技の表の +2 の bit4）で耐性の番号（+5、1〜27）があれば その値、ほかは 0"""
    b = 0x54*0x4000
    out = []
    for i in range(256):
        v = 0
        if i < 0xB0:
            a = rom[b+0x13+2*i] | rom[b+0x14+2*i] << 8
            e = rom[b+a-0x4000: b+a-0x4000+19]
            if e[2] & 0x10 and 1 <= e[5] <= 27: v = e[5]
        out.append(v)
    return out

def assemble(rom):
    t = eft(rom)
    with open(os.path.join(HERE, 'F6_eft.inc'), 'w') as f:
        for i in range(0, 256, 16):
            f.write('    db ' + ','.join('%d' % x for x in t[i:i+16]) + '\n')
    with tempfile.TemporaryDirectory() as d:
        obj, out = os.path.join(d, 'a.o'), os.path.join(d, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F6_effmark.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'F6_effmark.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    b = assemble(rom)
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク77が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
    # 担当J の 6A に EffMark（77:01 を呼ぶ）があるか
    assert rom[0x6A*0x4000] == 0x6A
