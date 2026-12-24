# 担当P：72 クリア後の「つよい扉」（中身は F8_strong.asm。rgbds で組み立ててバンク6Fに入れる）
#  ゲームクリア（旗 0ED：エンディングに入るときに立つ）のあと、せってい「クリアごの つよいとびら」（SRAM BFF6 bit1）が
#  する なら、クリア前の扉（目安Lv38 未満）で出会う敵を、クリア後の扉（目安Lv38 以上）の出現表から選ぶ。
#  扉 g の階 f → つよい扉 S[g*len(S)//len(N)] の、同じ割合の深さの階の出現表（ぬしの階は除く）。
#  ・01:4017（バンク01 の飛び先表 0B 番＝敵を選ぶ 01:683D）→ 01:7DC0 の小さな処理：
#    call 69E0（元のとおり CA38・C8A9 を決める）→ CA38 を退避 → 6F:00 で CA38 を差し替え → 元の 01:6840〜（敵を選ぶ）→ CA38 を戻す
#  ・せっていの項目は 20_azukari.asm（担当B）の Items に1つ足した（10項目、3ページ目の2つ目）
import os, subprocess, tempfile, importlib.util
BANK = 0x6F
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
STRONG_LV = 38

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def rd(rom, bank, addr, n=1):
    o = off(bank, addr); return rom[o:o+n]

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'F8_strong.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'F8_strong.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    return b[BANK*0x4000:(BANK+1)*0x4000]

def gate_mod():
    s = importlib.util.spec_from_file_location('B0_gate_p', os.path.join(HERE, 'B0_gate.py'))
    m = importlib.util.module_from_spec(s); s.loader.exec_module(m); return m

def floors_of(rom, g): return rd(rom, 0x16, 0x70A6 + g*8 + 3)[0]

def table_of(rom, g, f):
    first = rd(rom, 0x01, 0x6A21 + g)[0]
    p = rd(rom, 0x01, 0x6A41 + g*2, 2); sp = p[0] | p[1] << 8
    c = -1; i = 0
    while True:                      # 01:69FE と同じ数え方
        c += 1
        v = rd(rom, 0x01, sp + i)[0]; i += 1
        if not (f + 1 >= v): break
    return (first + c) & 0xFF

def table_maxlv(rom, t):
    rec = rd(rom, 0x01, 0x6AAD + t*26, 26); best = 0
    for k in range(5):
        e = rec[10+2*k] | rec[11+2*k] << 8
        if rec[5+k] and e: best = max(best, rom[0x14*0x4000 + 0x0C1D + e*25 + 4])
    return best

def plan(rom):
    """扉ごとの [階ごとの差し替え先の表]（差し替えない扉は []）と、つよい扉の目安レベル"""
    lv = gate_mod().gate_levels(rom)
    S = [g for g in range(32) if lv[g] >= STRONG_LV]
    N = [g for g in range(32) if lv[g] < STRONG_LV]
    rows = {g: [] for g in range(32)}; newlv = list(lv)
    # QA3：クリア後の扉 14〜1F の ふつうの階の表（担当D の 80〜 は使わない）を最大レベルで並べ、
    #  元の扉の深さの割合 p（0〜1）で 目標 = 35 + 20p（浅い階 Lv35前後 → 深い階 Lv55）、かつ 元の表の最大レベル + 10 以上 を満たす
    #  いちばん弱い表を使う（なければ いちばん強い表）。同じレベルの表が いくつかあれば 扉・階で順に変える
    pool = {}
    for s2 in S:
        for k in range(max(floors_of(rom, s2) - 2, 1)):
            t = table_of(rom, s2, k)
            if t < 0x80: pool[t] = table_maxlv(rom, t)
    levels = sorted(set(pool.values()))
    for i, g in enumerate(N):
        Fg = max(floors_of(rom, g) - 2, 1)          # ぬしの階より手前の階の数
        row = []
        for f in range(floors_of(rom, g)):
            ff = min(f, Fg - 1)
            p = ff / (Fg - 1) if Fg > 1 else 0
            need = max(35 + round(20 * p), table_maxlv(rom, table_of(rom, g, ff)) + 10)
            ok = [l for l in levels if l >= need]
            tl = ok[0] if ok else levels[-1]
            cand = sorted(t for t, l in pool.items() if l == tl)
            row.append(cand[(g + ff) % len(cand)])
        rows[g] = row
        newlv[g] = min(99, max(table_maxlv(rom, t) for t in row[:Fg]))
    return rows, newlv, S, N

def sym(name):
    for l in open(os.path.join(HERE, 'F8_strong.sym')):
        p = l.split()
        if len(p) == 2 and p[1] == name:
            b, a = p[0].split(':'); return int(a, 16)
    raise KeyError(name)

def apply(rom):
    base = BANK*0x4000
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 6F is not empty'
    rom[base:base+0x4000] = assemble()
    rows, newlv, S, N = plan(rom)
    nl, mp = sym('NewLv'), sym('MapPtr')
    put(rom, BANK, nl, newlv)
    a = mp + 64; ptrs = []; blob = b''
    for g in range(32):
        ptrs += [(a + len(blob)) & 0xFF, (a + len(blob)) >> 8]
        blob += bytes([len(rows[g])] + rows[g])
    assert a + len(blob) <= 0x8000
    put(rom, BANK, mp, ptrs)
    put(rom, BANK, a, blob, expect=[0xFF]*len(blob))
    # 01:7DC0 小さな処理（19バイト）
    stub = [0xCD, 0xE0, 0x69,        # call $69E0
            0xFA, 0x38, 0xCA,        # ld a,($CA38)
            0xF5,                    # push af
            0x21, 0x00, BANK, 0xD7,  # ld hl,$6F00 / rst $10
            0xCD, 0x40, 0x68,        # call $6840（元の 683D の続き）
            0xF1,                    # pop af
            0xEA, 0x38, 0xCA,        # ld ($CA38),a
            0xC9]
    put(rom, 0x01, 0x7DC0, stub, expect=[0xFF]*len(stub))
    put(rom, 0x01, 0x4017, [0xC0, 0x7D], expect=[0x3D, 0x68])

if __name__ == '__main__':
    rom = bytearray(open(__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','out','dqm_kai.gbc'), 'rb').read())
    rows, newlv, S, N = plan(rom)
    print('S', [hex(x) for x in S]); print('lv', newlv)
    for g in N: print('%02X' % g, rows[g])
