# 担当NM：モンスターじいさん（ほしふりのほこら）・牧場の一覧で、選んでいるモンスターの小窓に ニックネームとは別に 種族名 を出す
#   ・配合の1ぴきめ／あいて（0A:4EFB・0A:51E9 の窓）、ふかさせる・メニューの「あずかり→はいごう」も同じ窓
#   ・牧場の一覧（12:472F の窓：あずけにきた・むかえにきた・ようすをみる・わかれにきた）
#   ・せいべつ の一覧（担当GX の 7C：てもち・ぼくじょう・とうみん）
# 担当U の F0_limitplus.py が作った入口（0A:7EE0・0A:7EF0・12:7DE0 の ld hl,$7201）を ld hl,$7D01 に変える（7D:01 が 72:01 を呼んでから足す）。
# 担当GX の DrawSide（7C）の終わりを 7C の空きの小さな入口へ（7D:01 D=3 を呼ぶ）。中身は F9_species.asm（バンク7D）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x7D
GXHOOK = 0x7E80          # 7C の空き（担当GX の GxEnd7C より後、担当HA の 7C:7F00 より前）

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None, empty=False):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    if empty:
        assert all(b == 0xFF for b in rom[o:o+len(data)]), ('%02X:%04X not empty' % (bank, addr))
    rom[o:o+len(data)] = bytes(data)

def names(rom):
    # バンク40 の名前の表（F0 区切り）の 391+種類 番目（S/strong.py と同じ）。D7〜DB はそのまま、DC 以降は空
    b40 = rom[0x40*0x4000:0x41*0x4000]
    parts, st = [], 0
    for i, x in enumerate(b40):
        if x == 0xF0:
            parts.append(bytes(b40[st:i])); st = i + 1
    out = ['    dw ' + ', '.join('Nm%02X' % s for s in range(k, k+16)) for k in range(0, 256, 16)]
    for s in range(256):
        p = parts[391+s] if s <= 0xDB else b''
        assert len(p) <= 12 and 0xF0 not in p
        out.append('Nm%02X: db %s' % (s, ', '.join('$%02X' % x for x in p + b'\xf0')))
    return '\n'.join(out) + '\n'

def assemble(rom):
    with open(os.path.join(HERE, 'F9_names.inc'), 'w') as f:
        f.write('; F9_species.py が作る（手で書きかえない）\n' + names(rom))
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'F9_species.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F9_species.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        return open(out, 'rb').read()

def gxsym():
    sy = {}
    for l in open(os.path.join(HERE, 'C9_sexchg.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: sy[p[1]] = int(p[0].split(':')[1], 16)
    return sy

def apply(rom: bytearray):
    b = assemble(rom)
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク7Dが空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]

    # 担当U の入口：72:01 → 7D:01（D・E はそのまま）
    for bank, at in ((0x0A, 0x7EE8), (0x0A, 0x7EF8), (0x12, 0x7DE8)):
        put(rom, bank, at, [0x21, 0x01, BANK, 0xD7, 0xC9], expect=[0x21, 0x01, 0x72, 0xD7, 0xC9])

    # 担当GX の DrawSide の終わり（.one：ld a,c / add a,$F0 / ld [hl],a / ret）→ jp GXHOOK
    #   GXHOOK: ld a,c / add a,$F0 / ld [hl],a / call CurIdx / ld e,a / ld d,3 / ld hl,$7D01 / rst $10 / ret
    sy = gxsym()
    one, cur = sy['DrawSide.one'], sy['CurIdx']
    assert sy['GxEnd7C'] <= GXHOOK
    put(rom, 0x7C, one, [0xC3, GXHOOK & 0xFF, GXHOOK >> 8, 0x00, 0x00], expect=[0x79, 0xC6, 0xF0, 0x77, 0xC9])
    put(rom, 0x7C, GXHOOK, [0x79, 0xC6, 0xF0, 0x77, 0xCD, cur & 0xFF, cur >> 8, 0x5F, 0x16, 0x03,
                            0x21, 0x01, BANK, 0xD7, 0xC9], empty=True)

    # 牧場の一覧で出る小窓（つよさ／けってい 12:7C3F・12:7C69、はい／いいえ 12:6F19。元は 行8〜12・列0〜）を 行5〜9 へ上げる。
    #   行10〜12 の左は 種族名の窓（ModeFarm）なので、小窓が開いても種族名が隠れないように。カーソルの表（行9・11 の列1）も3行上へ
    for t in (0x7C3F, 0x7C69, 0x6F19):
        put(rom, 0x12, t, [0xA0, 0x00], expect=[0x00, 0x01])
    for t in (0x485D, 0x49AE, 0x4B37, 0x4ED3, 0x5075, 0x51C1, 0x5442, 0x5CF2):
        put(rom, 0x12, t, [0xC1, 0x00, 0x01, 0x01], expect=[0x21, 0x01, 0x61, 0x01, 0xFF, 0xFF])

    # 担当NM2：戦闘で仲間になるとき（手持ち・牧場がいっぱい）の一覧に種族名の窓。51:0E の状態の振り分け 51:5C34 の
    #   ld a,(D9F4) → call 51:7F80（push de / ld hl,$7D02 / rst $10 / pop de / ld a,(D9F4) / ret）
    put(rom, 0x51, 0x5C34, [0xCD, 0x80, 0x7F], expect=[0xFA, 0xF4, 0xD9])
    put(rom, 0x51, 0x7F80, [0xD5, 0x21, 0x02, BANK, 0xD7, 0xD1, 0xFA, 0xF4, 0xD9, 0xC9], empty=True)
