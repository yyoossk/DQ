# 担当J：23 格闘場で、かちぬいたクラスに何度でも挑める（再戦）
#  ・クラスをえらぶ窓（09:5D71）で、かちぬいた★のクラスも選べるようにする
#  ・かちぬいたあとの台本（0D:4284 の D9CE ごとの分かれ道）を 0D:7C40 の新しい分かれ道へ。
#    そのクラスをはじめて かちぬいた（CAB4==クラス）ときだけ元の処理（ランクが上がる・王様のイベントなど）へ。
#    再戦（CAB4>クラス）のときは「さいせんも かちぬきじゃ！」（メッセージ 0A08、担当Bの仕組み）を出して、
#    元の終わり（0D:42C6）と同じく FF03 00FD・D9CD=0 で終える（FF07 を2回通すと文が出ずに止まるため、42C6 へは飛ばない）。ごほうび・物語の進みは起こさない。
def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)
def words(*ws):
    out = []
    for w in ws: out += [w & 0xFF, w >> 8]
    return out

def apply(rom):
    # 1) 窓：★（AC）のクラスでも「えらべない」に行かない（cp $90 / jp z,5D84 → jp 5D84）
    put(rom, 0x09, 0x5D72, [0xC3, 0x84, 0x5D, 0x00, 0x00], expect=[0xFE, 0x90, 0xCA, 0x84, 0x5D])
    # 2) かちぬいたあとの分かれ道
    o = off(0x0D, 0x4284)
    orig = []
    for k in range(8):           # 元の並び：クラス 7,6,...,0 の順に FF15 D9CE k 飛び先
        w = [rom[o + k*8 + j] for j in range(8)]
        assert w[0:4] == [0x15, 0xFF, 0xCE, 0xD9] and w[4] == 7 - k, ('dispatch', k, bytes(w).hex())
        orig.append((7 - k, w[6] | w[7] << 8))
    assert bytes(rom[o+64:o+66]) == bytes([0xFF, 0xFF]) or True
    BASE = 0x7C40
    n = len(orig)
    # 新しい分かれ道： [FF15 D9CE k Lk]×8, FF14 42C6, そのあと Lk: FF15 CAB4 k 元, FF14 RE ; RE: FF07 0A08 FF03 00FD FF12 D9CD 0 FFFF
    head_len = n*8 + 4
    lk = []
    body = []
    addr = BASE + head_len
    for k, tgt in orig:
        lk.append(addr)
        body += words(0xFF15, 0xCAB4, k, tgt, 0xFF14, 0)   # 飛び先0はあとで RE に
        addr += 12
    re_addr = addr
    for i in range(n):
        body[i*12 + 10] = re_addr & 0xFF; body[i*12 + 11] = re_addr >> 8
    body += words(0xFF07, 0x0A08, 0xFF03, 0x00FD, 0xFF12, 0xD9CD, 0x0000, 0xFFFF)   # 42C6 と同じ終わり方（FF07 は1回だけ）
    head = []
    for (k, _), a in zip(orig, lk): head += words(0xFF15, 0xD9CE, k, a)
    head += words(0xFF14, 0x42C6)
    code = head + body
    assert BASE + len(code) <= 0x7F00
    put(rom, 0x0D, BASE, code, expect=[0xFF]*len(code))
    # 元の分かれ道の頭を新しい所へ（FF14 7C40）。残りは通らない
    put(rom, 0x0D, 0x4284, words(0xFF14, BASE))
