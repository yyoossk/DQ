# 担当TK：ほしふりのほこらの モンスターじいさんの窓（5項目にしたのは C9_sexchg.py）の「つくれる まもの」。中身は D3_craft.asm（バンク7B）
# いまの手持ち・牧場で作れる子の種族を一覧にし、選ぶと その子ができる親の組み合わせを選んで 元の配合の流れ（予告・きろく・配合…）へ
# C9_sexchg.py（窓）・D1_menubg.py（0A:7E00 の地図を空白にする処理）のあとに当てる
import os, subprocess, tempfile, sys
sys.path.insert(0, __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','tools'))
from txt import enc
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BK = 0x7B
def off(bank, addr): return bank*0x4000 + (addr - 0x4000)
EA, LINE, IND, WAIT, END = b'\xea', b'\xef\xee', b'\x90\x90', b'\xfa\xf7', b'\xf0'
S = enc
STAR = S('＊「')
def db(b): return 'db ' + ', '.join('$%02X' % x for x in b)
STRS = {
    'STR_NEW': S('NEW') + END,
    'STR_KU': S('く') + END,
    'STR_MAMONO': S('まもの') + END,
    'STR_QQ': S('？？？？') + END,
    'STR_TO': S('と') + END,
    'STR_PLUS': S('＋') + END,
    'STR_GEN': S('げんかい') + END,
    'MSG_SP': EA + STAR + S('いまの　なかまで　つくれる') + LINE + IND + S('まものじゃ。どれに　するかの？') + END,
    'MSG_PR': EA + STAR + b'\xf9\x20' + S('を　つくる') + LINE + IND + S('くみあわせを　えらぶんじゃ。') + END,
    'MSG_EMPTY': EA + STAR + S('いまの　なかまでは　つくれる') + LINE + IND + S('まものが　おらんようじゃ。') + WAIT + END,
}

def names(rom):
    # 種族名（バンク40 の名前の表 391+種類 番目。F9_species.py・30_haigou.py と同じ）と ひみつの まものの表（元の 0A:54EF、0 ならひみつ）
    b40 = rom[0x40*0x4000:0x41*0x4000]
    parts, st = [], 0
    for i, x in enumerate(b40):
        if x == 0xF0:
            parts.append(bytes(b40[st:i])); st = i + 1
    L = ['; D3_craft.py が作る（手で書きかえない）', 'NameTab:']
    L += ['    dw ' + ', '.join('Tn%02X' % k for k in range(j, j+16)) for j in range(0, 256, 16)]
    for k in range(256):
        p = parts[391+k] if k <= 0xDB else b''
        assert len(p) <= 12 and 0xF0 not in p
        L.append('Tn%02X: %s' % (k, db(p + END)))
    o = off(0x0A, 0x54EF)
    L.append('SecretTab:'); L += ['    ' + db(rom[o+i:o+i+16]) for i in range(0, 256, 16)]
    return '\n'.join(L) + '\n'

def tabs(rom):
    # FastChild の表（16:03 の表を引きやすく並べ直したもの）
    L = ['; D3_craft.py が作る（手で書きかえない）']
    o = off(0x03, 0x4461)
    L.append('FamTab:')       # 種族 → 系統+F0（03:01 の DA33）
    fam = [(rom[o + s*0x2B] + 0xF0) if s <= 0xDB else 0xF0 for s in range(256)]
    L += ['    ' + db(fam[i:i+16]) for i in range(0, 256, 16)]
    # 特別な配合 16:4B30（5バイト、FF で終わり）を [0] ごとに：番号(2)・[1]・[2]・[3]、番号 FFFF で終わり
    o = off(0x16, 0x4B30); ent = []
    while rom[o] != 0xFF:
        ent.append(bytes(rom[o:o+5])); o += 5
    assert len(ent) < 0xFF00
    L.append('SpGrp:'); L += ['    dw ' + ', '.join('Sg%02X' % k for k in range(j, j+16)) for j in range(0, 256, 16)]
    for k in range(256):
        b = []
        for i, e in enumerate(ent):
            if e[0] == k: b += [i & 0xFF, i >> 8, e[1], e[2], e[3]]
        L.append('Sg%02X: %s' % (k, db(b + [0xFF, 0xFF])))
    # 系統の配合 16:4974（子 k ごとに b,c。FFFF は なし、0000 で終わり）を c ごとに：k・b、k=FF で終わり
    o = off(0x16, 0x4974); rc = []
    k = 0
    while True:
        bb, cc = rom[o + 2*k], rom[o + 2*k + 1]
        if bb | cc == 0: break
        if bb & cc != 0xFF: rc.append((k, bb, cc))
        k += 1
    assert k < 0xFF and all(c != 0xFA for _, _, c in rc)   # c=FA（系統なら何でも）は無い
    L.append('RcGrp:'); L += ['    dw ' + ', '.join('Rg%02X' % k for k in range(j, j+16)) for j in range(0, 256, 16)]
    for c in range(256):
        b = []
        for kk, bb, cc in rc:
            if cc == c: b += [kk, bb]
        L.append('Rg%02X: %s' % (c, db(b + [0xFF])))
    return '\n'.join(L) + '\n'

def assemble(rom, verify=False):
    with open(os.path.join(HERE, 'D3_str.inc'), 'w') as f:
        f.write('; D3_craft.py が作る（手で書きかえない）\n')
        for k, v in STRS.items():
            f.write('MACRO %s\n    %s\nENDM\n' % (k, db(v)))
    with open(os.path.join(HERE, 'D3_names.inc'), 'w') as f:
        f.write(names(rom))
    with open(os.path.join(HERE, 'D3_tabs.inc'), 'w') as f:
        f.write(tabs(rom))
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        sym = os.path.join(HERE, 'D3_craft.sym')
        subprocess.run([RGB+'/rgbasm', '-I', HERE] + (['-DVERIFY'] if verify else []) + ['-o', obj, os.path.join(HERE, 'D3_craft.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    syms = {}
    for l in open(sym):
        p = l.split()
        if len(p) == 2 and ':' in p[0]: syms[p[1]] = int(p[0].split(':')[1], 16)
    return b, syms

def apply(rom):
    b, sy = assemble(rom, verify=bool(os.environ.get('TKVERIFY')))   # TKVERIFY=1：テスト用（16:03 とくらべて C0F0 に ちがった数）
    assert sy['TkEnd'] <= 0x7E00, hex(sy['TkEnd'])
    o = off(BK, 0x4000)
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'bank 7B is not empty'
    rom[o:o+0x4000] = b[o:o+0x4000]
    # 0A:4028-4454（窓・カーソル・文字の共通処理）を同じ番地へ写す（担当GX の 7C と同じ）
    lib = off(0x0A, 0x4028)
    rom[off(BK, 0x4028):off(BK, 0x4455)] = rom[lib:lib + (0x4455-0x4028)]
    # 0A:4200 は担当HA の D1_menubg が call $7E00（メニューから開いたとき地図を空白に）にしている。その中身も同じ番地へ
    h = off(0x0A, 0x4200)
    assert bytes(rom[h:h+3]) == bytes([0xCD, 0x00, 0x7E]), rom[h:h+3].hex()
    src = off(0x0A, 0x7E00)
    n = 0x1B
    assert rom[src+n-1] == 0xC9 and bytes(rom[src+n-4:src+n-1]) == bytes([0x11, 0xC0, 0xC1])
    rom[off(BK, 0x7E00):off(BK, 0x7E00)+n] = rom[src:src+n]
    assert sy['Nop7B'] >= 0x4455
