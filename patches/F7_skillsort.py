# 担当SK：つよさ の「とくぎ」のページで 特技を並べ替える（SELECT：えらぶ → START：つかむ → START：入れかえ）。中身は F7_skillsort.asm（バンク7A 全体）
# 80_info.py（担当I、バンク69）の H_SORT が 7A:01、D_SKILL の終わりが 7A:02 を呼ぶ（80_info.py の中で書いてある）
import os, subprocess, tempfile, sys
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','tools'))
from txt import enc
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BK = 0x7A
T_H = 0x93
FONT = 0x4F * 0x4000 + 0x10
HINTS = ['セレクト：えらぶ', 'スタート：いれかえ', 'スタート：ここと']
GRAB = [0x00, 0x60, 0x50, 0x48, 0x44, 0x48, 0x50, 0x60]   # つかんだ印（▷）

def split_chars(b):
    out = []
    for x in b:
        if x in (0x8D, 0x8E) and out: out[-1] = out[-1] + (x,)
        else: out.append((x,))
    return out

def glyph(rom, codes):
    t = bytearray(rom[FONT + codes[0]*16: FONT + codes[0]*16 + 16])
    for c in codes[1:]:
        g = rom[FONT + c*16: FONT + c*16 + 16]
        for i in range(1, 16, 2): t[i] |= g[i]
    return bytes(t)

def assemble(rom):
    chars = []; tile = {}; hints = []
    for h in HINTS:
        row = []
        for ch in split_chars(enc(h)):
            if ch not in tile:
                tile[ch] = T_H + len(chars); chars.append(ch)
            row.append(tile[ch])
        hints.append(row)
    assert len(chars) <= 16, len(chars)
    gl = b''.join(glyph(rom, c) for c in chars) + b''.join(glyph(rom, (0x90,)) for _ in range(16 - len(chars)))
    gl += bytes(x for r in GRAB for x in (0xFF, r))
    assert len(gl) == 272
    with open(os.path.join(HERE, 'F7_glyph.inc'), 'w') as f:
        f.write('; F7_skillsort.py が作る（手で書きかえない）\n')
        for i, r in enumerate(hints):
            f.write('MACRO HINT%d\n    db %s\nENDM\n' % (i, ', '.join('$%02X' % x for x in r + [0xFF])))
        f.write('MACRO GLYPHS\n')
        for j in range(0, 272, 16):
            f.write('    db %s\n' % ', '.join('$%02X' % x for x in gl[j:j+16]))
        f.write('ENDM\n')
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'F7_skillsort.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F7_skillsort.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    b = assemble(rom)
    o = BK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'bank 7A is not empty'
    rom[o:o+0x4000] = b[o:o+0x4000]
