# 担当H：15 戦闘の演出を短く（FLAG_FASTANIM = SRAM BFF0 bit0）、41 B で早送り、42 オート
# 中身は 70_fastanim.asm（rgbds で組み立て、バンク68 と 50:7E00-7EFF に入れる）
# しくみ（15・41）：戦闘の1フレーム分（VBlank の中の 00:04BB）を、行動の場面（D9EC=7）で
#   文章を出していない間だけ、1フレームに何回か多くまわす。計算と順番はそのまま。
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None, empty=False):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    if empty:
        assert all(b == 0xFF for b in rom[o:o+len(data)]), ('%02X:%04X not empty' % (bank, addr))
    rom[o:o+len(data)] = bytes(data)

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, '70_fastanim.sym')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, '70_fastanim.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom: bytearray):
    b = assemble()
    # バンク68 全体
    o = 0x68*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク68が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
    # バンク50 の 7E00-7EFF
    o = off(0x50, 0x7E00)
    code = b[o:o+0x100]
    put(rom, 0x50, 0x7E00, code, empty=True)

    # 00:042E call $04BB → call $3FF4（毎フレームの戦闘処理のあとに 68:01）
    put(rom, 0, 0x042E, [0xCD, 0xF4, 0x3F], expect=[0xCD, 0xBB, 0x04])
    put(rom, 0, 0x3FF4, [0xCD, 0xBB, 0x04, 0x21, 0x01, 0x68, 0xD7, 0xC9], empty=True)
    # 00:032F ld hl,$5000 → ld hl,$6800（モード2の処理で設定を読む）
    put(rom, 0, 0x032F, [0x21, 0x00, 0x68], expect=[0x21, 0x00, 0x50])
    # 50:4308 上の HP・MP 表示の書き直しを、足した回では省く
    put(rom, 0x50, 0x4308, [0xCD, 0xF0, 0x7F, 0, 0, 0], expect=[0xCD, 0x7C, 0x70, 0xCD, 0xEF, 0x6C])
    put(rom, 0x50, 0x7FF0, [0xFA, 0x91, 0xDE, 0xB7, 0xC0, 0xCD, 0x7C, 0x70, 0xC3, 0xEF, 0x6C], empty=True)
    # 50:5130 ld hl,$C8DA / call $6EF6 → call $7E00（5つ目の項目「オート」つきのカーソル）
    put(rom, 0x50, 0x5130, [0xCD, 0x00, 0x7E, 0, 0, 0], expect=[0x21, 0xDA, 0xC8, 0xCD, 0xF6, 0x6E])
    # 50:50ED ld hl,$5505 / rst $10 → call AutoTurn / nop（オート中はコマンドの窓を出さずに たたかう）
    sym = {l.split()[1]: int(l.split()[0].split(':')[1], 16) for l in open(os.path.join(HERE, '70_fastanim.sym')) if l[:1] != ';'}
    at = sym['AutoTurn']
    assert sym['AutoTurn.auto'] + 21 <= 0x7EA1, hex(sym['AutoTurn.auto'])
    put(rom, 0x50, 0x50ED, [0xCD, at & 0xFF, at >> 8, 0x00], expect=[0x21, 0x05, 0x55, 0xD7])
