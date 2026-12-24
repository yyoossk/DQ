# 担当SK：モンスターじいさんの「いくせい」→ とくぎを えらぶ（○おぼえる／×おぼえない・忘れた特技を おもいだす）。中身は F6_ikusei.asm（バンク79）
# C9_sexchg.py（じいさんの窓）・D1_menubg.py（0A:7E00 の地図を空白にする処理）のあとに当てる
# つなぐ所：06:400B（06:05 の飛び先）・06:4FAE、01:4685（01:06）、51:5AA4、16:4009（16:04 の飛び先）、0A:4C64、0D:5DE0。
#   置き場：06:7E00-、51:7E00-、16:7F00-、0A:7E90-7EDF、0D:7E00-、バンク79 全体（79:4028-4454 は 0A:4028-4454 の写し、79:7E00-7E1A は 0A:7E00 の写し）
import os, subprocess, tempfile, sys
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','tools'))
from txt import enc
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BK = 0x79
def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr
EA, LINE, IND, END = b'\xea', b'\xef\xee', b'\x90\x90', b'\xf0'
S = enc
STAR = S('＊「')
def db(b): return 'db ' + ', '.join('$%02X' % x for x in b)
STRS = {
    'STR_LEGEND': S('おぼえるない') + END,     # ○おぼえる ×おぼえない の字（お ぼ え る な い）
    'STR_WASU': S('わすれた') + END,
    'STR_SLASH': S('／') + END,
    'MSG_WHO': EA + STAR + S('だれの　とくぎを　みる？') + END,
    'MSG_HELP': EA + S('A：かえる・おもいだす') + END,
    'MSG_NONE': EA + S('えらべる　とくぎは　ない') + END,
    'MSG_REP': EA + S('どれと　いれかえる？') + END,
}

def tabs(rom):
    # 06:50E0 の特技の表（1つ18バイト：[0] 覚えるレベル、[13..17] 鎖＝育つ前の特技・組み合わせの元、FF で終わり）
    T = off(0x06, 0x50E0)
    L = ['; F6_ikusei.py が作る（手で書きかえない）', 'ChainTab:']
    for c in range(0xDA):
        L.append('    ' + db(rom[T + c*18 + 13: T + c*18 + 18]))
    L.append('LvTab:')
    lv = [rom[T + c*18] for c in range(0xDA)] + [0] * (256 - 0xDA)
    for j in range(0, 256, 16):
        L.append('    ' + db(lv[j:j+16]))
    return '\n'.join(L) + '\n'

def assemble(rom):
    with open(os.path.join(HERE, 'F6_str.inc'), 'w') as f:
        f.write('; F6_ikusei.py が作る（手で書きかえない）\n')
        for k, v in STRS.items():
            f.write('MACRO %s\n    %s\nENDM\n' % (k, db(v)))
    with open(os.path.join(HERE, 'F6_tabs.inc'), 'w') as f:
        f.write(tabs(rom))
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'F6_ikusei.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F6_ikusei.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    syms = {}
    for l in open(sym):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: syms[p[1]] = int(p[0].split(':')[1], 16)
    return b, syms

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def place(rom, b, bank, lo, hi):
    o = off(bank, lo)
    assert all(x == 0xFF for x in rom[o:o+(hi-lo)]), '%02X:%04X- is not empty' % (bank, lo)
    rom[o:o+(hi-lo)] = b[o:o+(hi-lo)]

def apply(rom):
    b, sy = assemble(rom)
    assert sy['SkEnd'] <= 0x7E00, hex(sy['SkEnd'])
    o = off(BK, 0x4000)
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'bank 79 is not empty'
    rom[o:o+0x4000] = b[o:o+0x4000]
    # 0A:4028-4454（窓・カーソル・文字の共通処理）を同じ番地へ写す（担当GX の 7C・担当TK の 7B と同じ）
    lib = off(0x0A, 0x4028)
    rom[off(BK, 0x4028):off(BK, 0x4455)] = rom[lib:lib + (0x4455-0x4028)]
    h = off(0x0A, 0x4200)
    assert bytes(rom[h:h+3]) == bytes([0xCD, 0x00, 0x7E]), rom[h:h+3].hex()   # 担当HA の D1_menubg
    src = off(0x0A, 0x7E00); n = 0x1B
    assert rom[src+n-1] == 0xC9 and bytes(rom[src+n-4:src+n-1]) == bytes([0x11, 0xC0, 0xC1])
    rom[off(BK, 0x7E00):off(BK, 0x7E00)+n] = rom[src:src+n]
    assert sy['Nop79'] >= 0x4455
    # 06：覚える特技の判定
    place(rom, b, 0x06, 0x7E00, sy['End06'])
    e, c = sy['Ent05'], sy['Chk05']
    put(rom, 0x06, 0x400B, [e & 0xFF, e >> 8], expect=[0x9A, 0x4F])
    put(rom, 0x06, 0x4FAE, [0xCD, c & 0xFF, c >> 8], expect=[0xCD, 0xD2, 0x50])
    # 01:06（覚えた特技を並びから消して詰める）→ 79:02
    put(rom, 0x01, 0x4685, [0x21, 0x02, BK, 0xD7, 0xC9], expect=[0x21, 0xC1, 0xCA, 0x06, 0x00])
    # 51：レベルアップで忘れた特技
    place(rom, b, 0x51, 0x7E00, sy['End51'])
    h = sy['Hook51']
    put(rom, 0x51, 0x5AA4, [0xCD, h & 0xFF, h >> 8], expect=[0x7E, 0x36, 0xFF])
    # 16：ふか
    place(rom, b, 0x16, 0x7F00, sy['End16'])
    h = sy['Hatch16']
    put(rom, 0x16, 0x4009, [h & 0xFF, h >> 8], expect=[0x4A, 0x47])
    # 0A：じいさんの窓の状態1
    assert sy['End0A'] <= 0x7EE0
    place(rom, b, 0x0A, 0x7E90, sy['End0A'])
    h = sy['AutoChk']
    put(rom, 0x0A, 0x4C64, [0xCD, h & 0xFF, h >> 8], expect=[0x21, 0x05, 0xC9])
    # 0A:6521〜（みやぶりや の「とくぎを うけついでいる」の数え）：FB/FC から後ろは数えない
    h = sy['Cnt0A']
    put(rom, 0x0A, 0x6526, [0xCD, h & 0xFF, h >> 8, 0x00, 0x00], expect=[0xFE, 0xFF, 0x28, 0x01, 0x0C])
    # 0D：ほこらで ふか したあとの台本の終わり（…06F2 FF06 FF12 D951 0000 FF16 FFFF）
    place(rom, b, 0x0D, 0x7E00, sy['End0D'])
    t = sy['Tail0D']
    put(rom, 0x0D, 0x5DD6, [0xF2, 0x06, 0x14, 0xFF, t & 0xFF, t >> 8, 0xFF, 0xFF],
        expect=[0xF2, 0x06, 0x06, 0xFF, 0x12, 0xFF, 0x51, 0xD9])
