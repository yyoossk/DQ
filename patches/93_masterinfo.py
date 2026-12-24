# 担当J2：59 他国マスターと戦う前に、相手のモンスターの名前とレベルを見せる
#  ・台本（扉の中の他国マスター＝地図 70 の できごと 1〜6、バンク0F）の FF52（手持ちを決めて戦う）の前に、
#    メッセージ 0A09 を足す（あいさつの窓が閉じたあとなので FF07 で窓を開き直し、FF06 で閉じる。元の FF07・FF06 と同じ使い方）。0A09 は 62 の MyMessage → 6A:03（MInfo）で手持ちを先に決め、文を DC41 に作る。
#  ・04:69A9（台本 FF52 の処理の頭）→ 6A:02（MPre）。先に決めてあればそのまま、なければ元と同じに決める。
#    そのあと元の 04:6A28（DA02=2・C8EB bit6 など）へ。
#  ・6A:7000〜：敵 160〜1DF（他国マスターの手持ちの表）の [レベル, 名前（F0 まで）] を16バイトずつ
BANK = 0x6A
MTAB = 0x7000
NEWSCR = 0x7800        # バンク0F の空き（6F72 は空の台本 FFFF なので残す）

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
def rw(rom, bank, addr): o = off(bank, addr); return rom[o] | rom[o+1] << 8

def name(rom, sp):
    p = rw(rom, 0x41, 0x434C + 2*sp)
    o = off(0x41, p); out = []
    while rom[o] != 0xF0 and len(out) < 14:
        out.append(rom[o]); o += 1
    return out

NIJI = 0x1DA          # 214：他国マスターのいちばん強い表（1D0〜1DF）の ひとくいそう を わたぼう に（ユーザーの指示で にじくじゃく から変えた）
WATA = 0x6D           # わたぼう の種類（しょくぶつけい。種類のデータ・名前・絵・図鑑の枠は元のゲームにある）
WATA_SRC = 0x0DF      # 元からある わたぼう Lv20 の敵データ（特技 39 7E 7F はここから）
# Lv50 の能力（元のゲームに Lv50 の わたぼう はいないので、Lv20 の 0DF の MP・すばやさ・かしこさはそのまま、
# HP・こうげき・しゅび は 1D0〜1DF の仲間に合わせて上げた）：HP MP こうげき しゅび すばやさ かしこさ
WATA_ST = [300, 460, 220, 260, 370, 255]
def ewhere(e): return 0x14*0x4000 + 0x0C1D + e*25

def apply(rom):
    # 0) 214：敵 1DA を わたぼう Lv50 に（経験値・ゴールド [1-3] と [17-20] は 1DA のまま、特技は 0DF から）
    d, src = ewhere(NIJI), ewhere(WATA_SRC)
    assert rom[d] == 0x6B and rom[src] == WATA and rom[d+4] == 50, (rom[d:d+5].hex(), rom[src:src+5].hex())
    st = []
    for v in WATA_ST: st += [v & 0xFF, v >> 8]
    rom[d:d+25] = bytes([WATA]) + rom[d+1:d+4] + bytes([50] + st) + rom[d+17:d+21] + rom[src+21:src+25]
    # 1) 名前とレベルの表
    tab = []
    for e in range(0x160, 0x1E0):
        o = 0x14*0x4000 + 0x0C1D + e*25
        sp, lv = rom[o], rom[o+4]
        n = name(rom, sp)
        rec = [min(lv, 99)] + n + [0xF0]
        assert len(rec) <= 16, (hex(e), rec)
        tab += rec + [0xFF]*(16 - len(rec))
    put(rom, BANK, MTAB, tab, expect=[0xFF]*len(tab))
    # 2) FF52 の処理：ld hl,$6A02 / rst $10 / jp $6A28
    put(rom, 0x04, 0x69A9, [0x21, 0x02, BANK, 0xD7, 0xC3, 0x28, 0x6A],
        expect=[0x01, 0x00, 0x00, 0xFA, 0x8E, 0xCA, 0xCD])
    # 3) 台本：FF52 FF15 DB55 0001 X → FF14 NEW ／ NEW: FF07 0A09 FF06 FF52 FF15 DB55 0001 X FF14 (元+10)
    sites = [0x6C92, 0x6DC8, 0x6E56, 0x6ED4, 0x6EFA, 0x6F46]
    a = NEWSCR
    for s in sites:
        w = [rw(rom, 0x0F, s + 2*i) for i in range(5)]
        assert w[0:4] == [0xFF52, 0xFF15, 0xDB55, 0x0001], ('site', hex(s), [hex(x) for x in w])
        assert rw(rom, 0x0F, s + 10) == 0xFF07, hex(s)
        # 勝ったら（DB55!=1）：手持ちに わたぼう（敵 1DA）がいれば 仲間にするか聞く（元の 0D:7444 の受け取りと同じ命令）
        #   FF28＝牧場（記録20）がいっぱいなら飛ぶ、FF29＝敵の番号から牧場に作る。元の勝ちの文の FF07 はとばす（窓は開いたまま）
        # 担当MS：手持ちを教えたあと「この あいてと たたかいますか？」（0A0E、はい・いいえ）。
        #   はい（C83C=0）→ 前と同じに戦う。いいえ → 窓を閉じて終わる（FF1C の消える動きを通らないので、マスターはその場に残り、また話しかけられる）
        Q = 5                      # 足した語の数（0A0E FF15 C83C 0001 NF）。0A0E は E6 で終わるので、窓が開いたままでも はい・いいえ が出る
        W = a + (10 + Q)*2
        G = W + 18*2
        NO = G + 17*2
        FULL = NO + 6*2
        NF = FULL + 6*2
        code = words(0xFF07, 0x0A09, 0x0A0E, 0xFF15, 0xC83C, 0x0001, NF,
                     0xFF06, 0xFF52, 0xFF15, 0xDB55, 0x0001, w[4], 0xFF14, W,
                     0xFF15, 0xDE8F, 0x0001, s + 10,   # 担当NK：かならず なかま で戦闘のあとに わたぼう を聞いた（WRAM DE8F=1）なら聞かない
                     0xFF15, 0xDA03, NIJI & 0xFF, G, 0xFF15, 0xDA05, NIJI & 0xFF, G, 0xFF15, 0xDA07, NIJI & 0xFF, G,
                     0xFF14, s + 10,
                     0xFF07, 0xFF3C, 0x0A0A, 0xFF15, 0xC83C, 0x0001, NO, 0xFF28, FULL, 0xFF29, NIJI, 0xFF09, 8, 0xFF07, 0x0A0B, 0xFF14, s + 12,
                     0xFF09, 8, 0xFF07, 0x0A0C, 0xFF14, s + 12,
                     0xFF09, 8, 0xFF07, 0x0A0D, 0xFF14, s + 12,
                     0xFF06, 0xFFFF)       # NF：たたかわない（担当MS）
        # FF09 8 ＝ 8フレーム待つ：はい・いいえの窓が閉じきる前に FF07 を通すと次の文が出ずに止まるため
        assert len(code) == (NF - a) + 4
        put(rom, 0x0F, a, code, expect=[0xFF]*len(code))
        put(rom, 0x0F, s, words(0xFF14, a))
        a += len(code)
    assert a <= 0x7C00
    # 担当MS：他国マスターに負けても お金・道具を取られない。負けたときの台本は6か所とも 0F:6D3A に来る
    #   （FF55 道具を1つ取る ×2・FF56 お金の1/10を取る）。その頭を FF14 6D5E にして、取る所を飛ばす。
    #   6D5E からあと（キメラのつばさを ほどこす・マスターが去る）は元のまま。ほかの戦闘の負けはこの台本を通らない
    assert [rw(rom, 0x0F, 0x6D3A + 2*i) for i in range(2)] == [0xFF55, 0xFF15]
    assert rw(rom, 0x0F, 0x6D5E) == 0xFF2C and rw(rom, 0x0F, 0x6D52) == 0xFF56
    put(rom, 0x0F, 0x6D3A, words(0xFF14, 0x6D5E))
