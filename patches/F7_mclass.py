# 担当BT：格闘場の Mクラス。中身は F7_mclass.asm（バンク78 全体と、09:7E40-7FDF・04:7E00-7E3F・50:7E50-7E8F）
#  ・敵の表 14:4C1D の続き（14:7EB3〜、元は空き）に Mクラスの相手 206〜20E を足す
#  ・台本：0F:61FC（試合の場面の頭）→ 0F:7400、0F:636C（3試合めの前の相手の言葉）→ 0F:7440、0D:4284（かちぬいたあとの受付。担当J の 7C40）→ 0D:7D00
#  ・文 0A20〜0A23 は 20_azukari.asm の MsgList（0A23 は MyMessage が 78:02 を呼んで DC41 に作る）
import os, sys, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'tools'))
from tx import enc
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x78
MFEE = 20000           # 参加費（Sクラス 10000G の2倍）
FOE0 = 0x206           # 新しい敵の番号（14:4C1D + 0x206*25 = 14:7EB3）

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

# 相手（3試合 × 3体）：種類・レベル・HP MP こうげき しゅび すばやさ かしこさ・特技4（FF＝なし）・+17〜20 を写す元の敵
SK = {'ベギラゴン': 0x05, 'めいそう': 0x93, 'はげしいほのお': 0x5E, 'イオナズン': 0x08, 'メダパニ': 0x19, 'がんせきおとし': 0x5B,
      'ジゴスパーク': 0x64, 'しゃくねつ': 0x5F, 'かがやくいき': 0x63, 'ビッグバン': 0x65, 'いてつくはどう': 0x80,
      'もうどくのいき': 0x6D, 'メラゾーマ': 0x02, 'ギガデイン': 0x11, 'れんぞくこうげき': 0x50}
FOES = [
    # 1試合め Lv70
    (0xC8, 70, (1400, 800, 480, 420, 300, 255), ('ベギラゴン', 'はげしいほのお', 'めいそう'), 0x0CA),   # りゅうおう
    (0xCA, 70, (1300, 999, 420, 430, 320, 255), ('イオナズン', 'ベギラゴン', 'メダパニ'), 0x0CC),       # ハーゴン
    (0xCC, 70, (1500, 900, 500, 450, 280, 255), ('イオナズン', 'がんせきおとし', 'ジゴスパーク'), 0x0D0), # バラモス
    # 2試合め Lv85
    (0xCB, 85, (2000, 999, 600, 480, 350, 255), ('しゃくねつ', 'かがやくいき', 'ジゴスパーク'), 0x0CE),   # シドー
    (0xCD, 85, (2200, 999, 580, 520, 360, 255), ('かがやくいき', 'ビッグバン', 'いてつくはどう'), 0x0D2), # ゾーマ
    (0xD2, 85, (1900, 999, 620, 470, 380, 255), ('しゃくねつ', 'かがやくいき', 'もうどくのいき'), 0x0DA), # ムドー
    # 3試合め Lv99
    (0xD0, 99, (2800, 999, 700, 560, 420, 255), ('メラゾーマ', 'イオナズン', 'ギガデイン'), 0x0D8),       # ミルドラース
    (0xD3, 99, (3200, 999, 720, 600, 400, 255), ('ジゴスパーク', 'ビッグバン', 'いてつくはどう'), 0x0DC), # デスタムーア
    (0xD6, 99, (3000, 999, 850, 620, 500, 255), ('れんぞくこうげき', 'しゃくねつ', 'かがやくいき'), 0x0DE), # ダークドレアム
]
# ごほうび（16 から1つ。2つあるものは2倍でやすい）：道具の番号（台本 FF2A・6B:02 と同じ。やくそう=1、キメラのつばさ=1E）
# いのちのきのみ×2・ふしぎなきのみ×2・ちからのたね・まもりのたね・すばやさのたね・かしこさのたね・せかいじゅのは・しもふりにく・
# ふぶきのつえ・ほのおのつえ・いかずちのつえ・けんじゃのいし・せかいじゅのしずく・エルフののみぐすり
PRIZE = [0x0D, 0x0D, 0x0E, 0x0E, 0x0F, 0x10, 0x11, 0x12, 0x0C, 0x17, 0x1C, 0x1D, 0x18, 0x03, 0x04, 0x06]

def T(s):
    """文：/ で改行（EF EE と 字下げ 90 90）、▼ でボタン待ち（FA F7）、行頭の ＊「 は 9F 96"""
    out = []
    for i, line in enumerate(s.split('\n')):
        if i: out += [0xEF, 0xEE]
        k = 0
        while k < len(line):
            if line[k] == '▼': out += [0xFA, 0xF7]; k += 1; continue
            if line[k] == '＊': out += [0x9F]; k += 1; continue
            if line[k] == '「': out += [0x96]; k += 1; continue
            if line[k] == '　': out += [0x90, 0x90]; k += 1; continue   # 2行めの字下げ
            out += list(enc(line[k])); k += 1
    return out

TEXTS = {
    'sWin':    [0xEA] + T('＊「よくやったのー！\n　Mクラスも かちぬきじゃ！▼'),
    'sFirst':  [0xEF, 0xEE] + T('＊「そなたこそ さいきょうの\n　マスターじゃ！▼'),
    'sPrize1': [0xEF, 0xEE] + T('＊「ごほうびに '),
    'sPrize2': T('を\n　さずけよう！'),
    'sToAz':   T('▼\n＊「あずかりじょに おくったぞ。'),
    'sNoRoom': T('▼\n＊「…じゃが おく ところが ない！'),
    'sNone':   list(enc('？？？？')),
}
# メッセージ（20_azukari.asm の MsgList に入れるもの。ここで作って確かめる）
MSG = {
    0x0A20: [0xEB] + T('＊「これから Mクラスの しあいが\n　はじまろうと しています！！▼'),
    0x0A21: [0xEB] + T('＊「さいごの あいては\n　まおうたちの とうじょうです！'),
    0x0A22: [0xEA] + T('＊「よくぞ ここまで きたな。\n　われらの ちからを みせてやろう！'),
}
MSG[0x0A21] += [0xF7]
MSG[0x0A22] += [0xF7]

def item_names(rom):
    """names[道具の番号]（0 は使わない。やくそう=1）"""
    p = rom.find(enc('やくそう') + b'\xF0', 0x40*0x4000)
    assert p > 0
    names = [b'']
    o = p
    for i in range(0x24):
        e = rom.index(b'\xF0', o); names.append(bytes(rom[o:e])); o = e + 1
    return names

def gen(rom):
    names = item_names(rom)
    assert names[0x1E] == enc('キメラのつばさ') and names[0x01] == enc('やくそう'), names[0x1E]
    L = []
    L.append('DEF FOE0 EQU $%04X' % FOE0)
    L.append('DEF MFEE EQU %d' % MFEE)
    L.append('SECTION "BT78DATA", ROMX[$7000], BANK[$78]')
    L.append('PrizeTab:: db ' + ','.join('$%02X' % x for x in PRIZE))
    pn = []
    for it in sorted(set(PRIZE)): pn += [it] + list(names[it]) + [0xF0]
    pn.append(0xFF)
    L.append('PrizeNames:: db ' + ','.join('$%02X' % x for x in pn))
    for k, v in TEXTS.items():
        L.append('%s:: db %s' % (k, ','.join('$%02X' % x for x in v + [0xF0])))
    # 文の長さ（DC41〜DCC0 の 128 バイト）
    worst = len(TEXTS['sWin']) + len(TEXTS['sFirst']) + len(TEXTS['sPrize1']) + max(len(names[i]) for i in PRIZE) + len(TEXTS['sPrize2']) + max(len(TEXTS['sToAz']), len(TEXTS['sNoRoom'])) + 2
    assert worst <= 128, worst
    open(os.path.join(HERE, 'F7_data.inc'), 'w').write('\n'.join(L) + '\n')
    return names

def assemble(rom):
    gen(rom)
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-I', HERE, '-o', obj, os.path.join(HERE, 'F7_mclass.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'F7_mclass.sym'), '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    sym = {}
    for line in open(os.path.join(HERE, 'F7_mclass.sym')):
        if line.startswith(';') or ':' not in line: continue
        a, n = line.split()
        bk, ad = a.split(':'); sym[n] = (int(bk, 16), int(ad, 16))
    return b, sym

def enemy(rom, sp, lv, st, sk, src):
    s = off(0x14, 0x4C1D + src*25)
    rec = [sp, 0, 0, 7, lv]
    for v in st: rec += [v & 0xFF, v >> 8]
    rec += list(rom[s+17:s+21])
    ks = [SK[k] for k in sk] + [0xFF]*(4 - len(sk))
    rec += ks
    assert len(rec) == 25
    return rec

def apply(rom):
    b, S = assemble(rom)
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク78が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
    for bank, lo, hi in ((0x09, 0x7E40, 0x7FE0), (0x04, 0x7E00, 0x7E40), (0x50, 0x7E50, 0x7E90)):
        so, eo = off(bank, lo), off(bank, hi)
        used = [i for i in range(so, eo) if b[i] != 0xFF]
        if not used: continue
        assert all(x == 0xFF for x in rom[so:eo]), ('%02X:%04X が空いていない' % (bank, lo))
        rom[so:eo] = b[so:eo]
    A = lambda n: S[n][1]
    for n, (bk, ad) in S.items():   # 自分の場所からはみ出していないか
        if bk == 0x09: assert 0x7E40 <= ad < 0x7FE0, (n, hex(ad))
        if bk == 0x04: assert 0x7E00 <= ad < 0x7E40, (n, hex(ad))
        if bk == 0x50: assert 0x7E50 <= ad < 0x7E90, (n, hex(ad))
    lo, hi = lambda a: a & 0xFF, lambda a: a >> 8
    call = lambda a: [0xCD, lo(a), hi(a)]
    # ---- 受付のクラスの窓（バンク09）
    put(rom, 0x09, 0x5C23, call(A('MkMark')), expect=[0xCD, 0x2B, 0x5C])
    put(rom, 0x09, 0x5C9A, [0x11, lo(A('MyLetters')), hi(A('MyLetters'))], expect=[0x11, 0x1E, 0x5D])
    put(rom, 0x09, 0x5DE4, [0x11, lo(A('MyLetters')), hi(A('MyLetters'))], expect=[0x11, 0x1E, 0x5D])
    put(rom, 0x09, 0x5CE3, [0x11, lo(A('MyFees')), hi(A('MyFees'))], expect=[0x11, 0x26, 0x5D])
    put(rom, 0x09, 0x5DB1, [0x21, lo(A('MyFees')), hi(A('MyFees'))], expect=[0x21, 0x26, 0x5D])
    put(rom, 0x09, 0x5E72, [0x21, lo(A('MyFees')), hi(A('MyFees'))], expect=[0x21, 0x26, 0x5D])
    put(rom, 0x09, 0x5C6B, call(A('MyFee')), expect=[0xCD, 0xE3, 0x5C])
    put(rom, 0x09, 0x5D4B, call(A('MyRedraw')) + [0]*6, expect=[0xCD, 0x9A, 0x5C, 0xCD, 0xE3, 0x5C, 0xCD, 0xFA, 0x40])
    put(rom, 0x09, 0x5D41, call(A('MyNav')), expect=[0xCD, 0xDF, 0x42])
    put(rom, 0x09, 0x5E9C, call(A('MySetCls')), expect=[0xEA, 0xCE, 0xD9])
    # ---- 相手を決める所
    put(rom, 0x04, 0x5D5B, [0xC3, lo(A('Foes04')), hi(A('Foes04'))], expect=[0xFA, 0xCE, 0xD9])
    put(rom, 0x50, 0x4927, [0xC3, lo(A('Foes50')), hi(A('Foes50'))], expect=[0xFA, 0xCE, 0xD9])
    # ---- 敵の表の続き
    tab = []
    for f in FOES: tab += enemy(rom, *f)
    put(rom, 0x14, 0x4C1D + FOE0*25, tab, expect=[0xFF]*len(tab))
    assert 0x4C1D + FOE0*25 == 0x7EB3 and 0x7EB3 + len(tab) <= 0x7F94
    # ---- 台本：試合の場面（0F）
    put(rom, 0x0F, 0x61FC, words(0xFF14, 0x7400, 0xFFFF), expect=words(0xFF12, 0xC8ED, 0x0000))
    s = words(0xFF12, 0xC8ED, 0x0000, 0xFF15, 0xD9CE, 0x000A, 0x7412, 0xFF14, 0x6202)          # 7400〜7411
    s += words(0xFF15, 0xD9CD, 0x0000, 0x7426, 0xFF15, 0xD9CD, 0x0002, 0x7438, 0xFF14, 0x6202)  # 7412〜7425
    s += words(0xFF07, 0x0A20, 0x0120, 0xFF06, 0xFF12, 0xD9CD, 0x0001, 0xFF14, 0x62EC)          # 7426〜7437 M0
    s += words(0xFF41, 0x003A, 0xFF07, 0x0124, 0x0A21, 0xFF14, 0x62B4)                          # 7438〜7445 M2
    assert len(s) == 0x7446 - 0x7400
    put(rom, 0x0F, 0x7400, s, expect=[0xFF]*len(s))
    # 3試合めの前（6366：FF15 D9CD 0003 6378 の飛び先）
    put(rom, 0x0F, 0x636C, words(0x7450), expect=words(0x6378))
    s = words(0xFF15, 0xD9CE, 0x000A, 0x745C, 0xFF14, 0x6378, 0x0A22, 0xFF14, 0x649C)           # 7450〜7461
    put(rom, 0x0F, 0x7450, s, expect=[0xFF]*len(s))
    # ---- かちぬいたあとの受付（0D）：担当J の分かれ道 7C40 の前に
    put(rom, 0x0D, 0x4284, words(0xFF14, 0x7D00), expect=words(0xFF14, 0x7C40))
    s = words(0xFF15, 0xD9CE, 0x000A, 0x7D0C, 0xFF14, 0x7C40,
              0xFF07, 0x0A23, 0xFF03, 0x00FD, 0xFF12, 0xD9CD, 0x0000, 0xFFFF)
    put(rom, 0x0D, 0x7D00, s, expect=[0xFF]*len(s))
    # ---- 文（20_azukari.asm の MsgList にあるか）
    for mid, body in MSG.items():
        assert bytes(body + [0xF0]) in bytes(rom[0x62*0x4000:0x63*0x4000]), ('メッセージ %04X が 20_azukari.asm にない' % mid)
