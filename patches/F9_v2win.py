# 担当V2：じいさんの画面などで「前の画面に次の画面の字が混ざって見える」のを直す。中身は F9_v2win.asm（どの番地にも置ける形）
# ほかの担当がバンクを埋め、0A:4028-4454 を 7C・7B・79 に写し終えたあとに当てる（ファイル名で最後のほう）。
#   7C:7F80・7B:7F80・79:7F80 に BlankOld。7C:41EF・7B:41EF・79:41EF（0A:41EF の写し。ld hl,$C500）→ call $7F80
#   （せいべつ・つくれる・いくせい の画面の中だけ。じいさんの窓の字は C9_sexchg.asm の GxTiles で AE・AF に）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
def off(bank, addr): return bank*0x4000 + (addr - 0x4000)
def put(rom, bank, addr, data, expect=None, empty=False):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    if empty:
        assert all(x == 0xFF for x in rom[o:o+len(data)]), ('%02X:%04X not empty' % (bank, addr))
    rom[o:o+len(data)] = bytes(data)
def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out, sym = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb'), os.path.join(t, 'a.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F9_v2win.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
        n = [int(l.split()[0].split(':')[1], 16) for l in open(sym) if l.split()[-1] == 'BlankEnd'][0]
    return b[:n]
def apply(rom):
    code = assemble()
    for bk in (0x7C, 0x7B, 0x79):
        put(rom, bk, 0x7F80, code, empty=True)
        put(rom, bk, 0x41EF, [0xCD, 0x80, 0x7F], expect=[0x21, 0x00, 0xC5])
    # 0A（元のゲームの配合の画面）には入れない：一覧から つよさ／けってい を出すときなども 41EF を通るので、同じ字が一度消えて また出て見えた

