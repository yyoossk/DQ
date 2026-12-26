# 担当NK：せってい「かならず なかま」。中身は D8_join.asm（バンク54 の空き 7C00- に入れる）
# 54:55BB（call $16A3 → call NkPre）、54:55E7（call $2A4D → call NkDex：担当NK2 にどめも なりやすく）、54:55CF-55D4（ld a,(hl) / ld (DB4D),a / cp 7 → call NkRate / nop×3）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x54
def off(bank, addr): return bank*0x4000 + (addr - 0x4000)
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)
def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'D8_join.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'D8_join.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    sym = {}
    for l in open(os.path.join(HERE, 'D8_join.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: sym[p[1]] = int(p[0].split(':')[1], 16)
    return b, sym
def apply(rom):
    b, sym = assemble()
    lo, hi = 0x7C00, 0x7D00
    o = off(BANK, lo)
    assert all(x == 0xFF for x in rom[o:o+(hi-lo)]), 'bank 54 7C00- is not empty'
    code = b[o:o+(hi-lo)]
    rom[o:o+(hi-lo)] = code
    p, r = sym['NkPre'], sym['NkRate']
    put(rom, BANK, 0x55BB, [0xCD, p & 0xFF, p >> 8], expect=[0xCD, 0xA3, 0x16])
    put(rom, BANK, 0x55CF, [0xCD, r & 0xFF, r >> 8, 0, 0, 0], expect=[0x7E, 0xEA, 0x4D, 0xDB, 0xFE, 0x07])
    # 担当NK2：にどめも なりやすく（54:55E7 call $2A4D → call NkDex）
    d = sym['NkDex']
    put(rom, BANK, 0x55E7, [0xCD, d & 0xFF, d >> 8], expect=[0xCD, 0x4D, 0x2A])
