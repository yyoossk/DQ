# 担当GX：ほしふりのほこらの モンスターじいさん に「せいべつ」（手持ち・牧場・とうみん の性別を変える）。中身は C9_sexchg.asm
# 0A:4C72-4C74（窓を描く頭の ld de,$6F36 → call GxTiles：担当V2 で「く」「べ」の絵をタイル AE・AF に写すだけに）、
# 0A:4C90-4C95（窓 752C → call GxMenu：担当SK が 7C の GxMenu6＝6項目 はいごうする／つくれる／ふかさせる／せいべつ／いくせい／やめる に）、
# 0A:4C9F-4CA1・0A:4CA9-4CAB（カーソルの表 4CF3 → GxMenuCur）、0A:4CAF-4CB0（項目の数 3→5、担当TK）、
# 0A:4CD6-4CD9（ld a,(hl)/ld (C907),a → call GxRemap/nop）、0A:4CFB-4CFD（ld a,(C907) → jp GxDisp）、0A:7B30-7BFF、
# バンク7C 全体（7C:4028-4454 は 0A:4028-4454 の写し）
import os, subprocess, tempfile, sys
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','tools'))
from txt import enc
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BK = 0x7C
def off(bank, addr): return bank*0x4000 + (addr - 0x4000)
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)
EA, LINE, IND, END = b'\xea', b'\xef\xee', b'\x90\x90', b'\xf0'
S = enc
def msg(a, b): return EA + S(a) + LINE + IND + S(b) + END
STRS = {
    'STR_SRC': S('てもちぼくじょうとうみん') + END,
    'STR_OSUMESU': S('オスメス') + END,
    'MSG_SRC': msg('＊「どこの　まものの　せいべつを', 'かえるんじゃ？'),
    'MSG_LIST': msg('＊「どの　まものの　せいべつを', 'かえるんじゃ？'),
    'MSG_EMPTY': msg('＊「そこには　まものが', 'おらんようじゃ。'),
    'MSG_SEX': msg('＊「オスと　メスの　どちらに', 'するんじゃ？'),
    'MSG_DONE': msg('＊「ほれ！　せいべつが', 'かわったぞい！'),
}
def assemble():
    with open(os.path.join(HERE, 'C9_str.inc'), 'w') as f:
        f.write('; C9_sexchg.py が作る（手で書きかえない）\n')
        for k, v in STRS.items():
            f.write('MACRO %s\n    db %s\nENDM\n' % (k, ', '.join('$%02X' % x for x in v)))
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'C9_sexchg.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'C9_sexchg.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    syms = {}
    for l in open(sym):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: syms[p[1]] = int(p[0].split(':')[1], 16)
    return b, syms
def apply(rom):
    b, sy = assemble()
    # バンク0A 7B30-7BFF
    lo, hi = 0x7B30, 0x7C00
    assert sy['GxEnd0A'] <= hi
    o = off(0x0A, lo)
    assert all(x == 0xFF for x in rom[o:o+(hi-lo)]), 'bank 0A 7B30- is not empty'
    rom[o:o+(hi-lo)] = b[o:o+(hi-lo)]
    # バンク7C
    o = off(BK, 0x4000)
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'bank 7C is not empty'
    rom[o:o+0x4000] = b[o:o+0x4000]
    lib = off(0x0A, 0x4028)
    rom[off(BK, 0x4028):off(BK, 0x4455)] = rom[lib:lib + (0x4455-0x4028)]
    assert sy['Nop7C'] >= 0x4455
    d, r, t = sy['GxDisp'], sy['GxRemap'], sy['GxTiles']
    m, c = sy['GxMenu'], sy['GxMenuCur']
    put(rom, 0x0A, 0x4C72, [0xCD, t & 0xFF, t >> 8], expect=[0x11, 0x36, 0x6F])
    put(rom, 0x0A, 0x4C90, [0xCD, m & 0xFF, m >> 8, 0x00, 0x00, 0x00], expect=[0x11, 0x2C, 0x75, 0xCD, 0xB4, 0x40])   # 担当TK：call GxMenu（7C の5項目の窓）
    put(rom, 0x0A, 0x4C9F, [0x11, c & 0xFF, c >> 8], expect=[0x11, 0xF3, 0x4C])
    put(rom, 0x0A, 0x4CA9, [0x11, c & 0xFF, c >> 8], expect=[0x11, 0xF3, 0x4C])
    put(rom, 0x0A, 0x4CAF, [0x06, 0x06], expect=[0x06, 0x03])   # 担当TK：5項目 → 担当SK：6項目（いくせい）
    put(rom, 0x0A, 0x4CD6, [0xCD, r & 0xFF, r >> 8, 0x00], expect=[0x7E, 0xEA, 0x07, 0xC9])
    put(rom, 0x0A, 0x4CFB, [0xC3, d & 0xFF, d >> 8], expect=[0xFA, 0x07, 0xC9])
