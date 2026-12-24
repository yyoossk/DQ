# 担当MA：まんたん（メニュー）・せってい「ぜんめつしたときの おかね」「てきの つよさ」の中身。F6_mantan.asm（バンク75 全体）
# つなぐ所：
#   50:47D7-47F3（全滅してお城へ戻るとき 手持ちのお金を半分にする所）→ ld hl,$7503 / rst $10 / jr 47F4
#   51:4646（敵1体の能力を作る call $47DE）→ call 51:7FE0（47DE のあと 75:04 で せってい「てきの つよさ」）
#   メニューの「まんたん」（75:02 で治して PEND=10〜13、閉じたあと文）は 20_azukari.asm
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x75

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect):
    o = off(bank, addr)
    assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'F6_mantan.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'F6_mantan.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()

def apply(rom):
    b = bytearray(assemble())
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク75が空いていない'
    sym = {}
    for l in open(os.path.join(HERE, 'F6_mantan.sym')):
        p = l.split()
        if len(p) == 2 and ':' in p[0]:
            sym[p[1]] = int(p[0].split(':')[1], 16)
    # 特技 2B〜33 の消費MP（54:41D3 から1つ19バイト、[0]＝MP）。ホイミ2 ベホイミ5 ベホマ7 ベホマラー18 ベホマズン36 ザオラル10 ザオリク20 キアリー2
    cost = [rom[off(0x54, 0x41D3) + 19*k] for k in range(0x2B, 0x34)]
    assert [cost[i] for i in (0, 1, 2, 3, 4, 5, 6, 8)] == [2, 5, 7, 18, 36, 10, 20, 2], cost
    c = sym['Cost'] - 0x4000
    b[o+c:o+c+9] = bytes(cost)
    rom[o:o+0x4000] = b[o:o+0x4000]
    # 全滅してお城へ戻るときの お金の半分（50:47D7〜47F3 の 29 バイト）→ 75:03
    orig = [0xFA, 0x4B, 0xCA, 0x6F, 0xFA, 0x4C, 0xCA, 0x67, 0xFA, 0x4D, 0xCA, 0x5F, 0x3E, 0x02, 0xCD, 0xED, 0x21,
            0x7D, 0xEA, 0x4B, 0xCA, 0x7C, 0xEA, 0x4C, 0xCA, 0x7B, 0xEA, 0x4D, 0xCA]
    new = [0x21, 0x03, BANK, 0xD7, 0x18, 0x47F4 - 0x47DD] + [0x00] * (29 - 6)
    put(rom, 0x50, 0x47D7, new, orig)
    # 敵の能力を作り終えた所（51:4646 call $47DE）→ 51:7FE0
    put(rom, 0x51, 0x4646, [0xCD, 0xE0, 0x7F], [0xCD, 0xDE, 0x47])
    hook = [0xCD, 0xDE, 0x47,         # call $47DE（元）
            0xC5,                     # push bc
            0x59,                     # ld e,c（敵の場所 0〜3）
            0x21, 0x04, BANK, 0xD7,   # ld hl,$7504 / rst $10
            0xC1,                     # pop bc
            0xC9]                     # ret
    put(rom, 0x51, 0x7FE0, hook, [0xFF] * len(hook))
