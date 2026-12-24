# 担当F：チェックサム（設定の置き場を数えない）・旅の扉の中断（14）・セーブを短く（53）
# 中身は 60_save.asm（rgbds で組み立ててバンク67に入れる）。セーブ領域の配置は notes/save.md
import os, subprocess, tempfile

BANK = 0x67
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')

def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out, sym = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb'), os.path.join(HERE, '60_save.sym')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, '60_save.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
    return b[BANK*0x4000:(BANK+1)*0x4000]

def apply(rom):
    base = BANK*0x4000
    assert all(x == 0xFF for x in rom[base:base+0x4000]), 'bank 67 is not empty'
    rom[base:base+0x4000] = assemble()
    # チェックサム計算を 67:03 に（設定の置き場 BFC8-BFFF を数えない）
    put(rom, 0x00, 0x24DD, [0x21, 0x03, BANK, 0xD7, 0xC9], expect=[0x3E, 0x0A, 0xEA, 0x00, 0x01])
    # つづき：使われていなかった「旅の扉の中から1回だけ続ける」処理（15:4442〜）を使う
    put(rom, 0x15, 0x4440, [0x00, 0x00], expect=[0x18, 0x7A])
    # 53 セーブを短く：たびのしおり（道具 2B）の「ぼうけんのしょに きろくしますか？」（はい・いいえ）を出さない
    #   道具のデータ 03:71DA+2B*12 の [8]（2つ目の文 0D:2E）を 0 に
    put(rom, 0x03, 0x73E6, [0x00], expect=[0x2E])
    #   記録の効き目 03:70F5：はい・いいえの答え（C83C）を見ずに記録する（C83C は 0 に戻しておく）
    put(rom, 0x03, 0x70F5, [0xAF, 0xEA, 0x3C, 0xC8, 0x00, 0x00], expect=[0xFA, 0x3C, 0xC8, 0xB7, 0x20, 0x14])

    # ---- 担当F3：牧場の一覧（バンク12）からバンク67 を呼ぶ入口（12:7E00-7E21）
    #   7E00: ようすをみる の一覧で毎フレーム：67:07（SELECT=並べ替え START=おきにいり）のあと 元の ld a,(C846)
    put(rom, 0x12, 0x7E00, [0x21, 0x07, BANK, 0xD7, 0xFA, 0x46, 0xC8, 0xC9], expect=[0xFF]*8)
    #   7E08: 一覧の下の窓（A=記録の番号）：元の call 472F のあと E=番号で 67:09（おきにいりなら★。rst $10 は BC を壊すので E で渡す）
    put(rom, 0x12, 0x7E08, [0xF5, 0xCD, 0x2F, 0x47, 0xF1, 0x5F, 0x21, 0x09, BANK, 0xD7, 0xC9], expect=[0xFF]*11)
    #   7E13: わかれにきた で A：67:08 が C=1（おきにいり）なら断って一覧に戻る。そうでなければ元の音
    put(rom, 0x12, 0x7E13, [0x21, 0x08, BANK, 0xD7, 0x79, 0xB7, 0x20, 0x05, 0x3E, 0x59, 0xC3, 0xFF, 0x1E, 0xE1, 0xC9], expect=[0xFF]*15)
    put(rom, 0x12, 0x58EE, [0xCD, 0x00, 0x7E], expect=[0xFA, 0x46, 0xC8])
    put(rom, 0x12, 0x4A36, [0xCD, 0x08, 0x7E], expect=[0xCD, 0x2F, 0x47])
    put(rom, 0x12, 0x5C3B, [0xCD, 0x13, 0x7E, 0x00, 0x00], expect=[0x3E, 0x59, 0xCD, 0xFF, 0x1E])

    # ---- 担当F3：ようすをみる の一覧の文（6D8）に操作の案内を足す（4A:7FC8〜。元の文は残す）
    #   ＊プリオ「だれの　ようすを　みるだ？／セレクト：ならべかえ　スタート：★
    B = 0x4A
    tbl = rom[off(B, 0x401E)] | rom[off(B, 0x401F)] << 8      # 0x600-0x6FF の表
    pl = tbl + 2 * (0x6D8 - 0x600)
    old = rom[off(B, pl)] | rom[off(B, pl + 1)] << 8
    o = off(B, old); body = bytes(rom[o:rom.index(0xF0, o)])
    assert body.endswith(bytes([0xEF, 0xEE])), body.hex()
    hint = bytes([0x68, 0x88, 0x62, 0x6F, 0xA3, 0x39, 0x4E, 0x41, 0x8D, 0x29, 0x27, 0x90,
                  0x67, 0x6A, 0x9C, 0x6F, 0xA3, 0xAC])
    new = body + hint + b'\xf0'
    at = 0x7FC8
    assert at + len(new) <= 0x8000 and all(x == 0xFF for x in rom[off(B, at):off(B, at) + len(new)])
    rom[off(B, at):off(B, at) + len(new)] = new
    put(rom, B, pl, [at & 0xFF, at >> 8])
