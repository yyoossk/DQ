# 担当A：Bダッシュと文章の一括表示
BANK = 0x61
def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o+len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o+len(expect)].hex())
    rom[o:o+len(data)] = bytes(data)

# 61:4010  Bダッシュ判定。C=0 ふつう／1 画面端の自動歩き（元から2倍速、元の処理のまま）／2 Bダッシュ（3倍速）
DASH = bytes([
    0x0E, 0x00,             # ld c,0
    0xFA, 0xEB, 0xC8,       # ld a,(C8EB)       フィールドの状態
    0xCB, 0x57,             # bit 2,a           画面端の自動歩き（元から2倍速）
    0x20, 0x12,             # jr nz,.auto
    0xE6, 0x9B,             # and 9B            イベントで動かされている等は対象外
    0xC0,                   # ret nz
    0xFA, 0xD7, 0xD8,       # ld a,(D8D7)       イベント中の移動
    0xB7,                   # or a
    0xC0,                   # ret nz
    0xFA, 0x42, 0xC8,       # ld a,(C842)       押されているボタン
    0xCB, 0x4F,             # bit 1,a           B
    0xC8,                   # ret z
    0xE6, 0xF0,             # and F0            十字キー
    0xC8,                   # ret z
    0x0C,                   # inc c             .dash: C=2
    0x0C,                   # .auto: inc c      C=1
    0xC9,                   # ret
])

# 01:7D40-7DBF  移動の入口（01:5276 から jp）。rgbds で組み立てる（下の DASH01_ASM）。
# 1回の移動（01:5286）は1ドット未満（0.75ドット）なので、3回動かしても マスの中心（x,y の下4ビット=8）を
# 飛び越さない。中心に着いた回で 5286 が速さを0にし、着いたときの処理（歩数・出会い・階段や扉などの
# できごと）を1回だけ行う。残りの回は何もしない（FF90 bit0 が消えているので 5286 はすぐ戻る）。
# ついてくるモンスターは「主人公の位置の履歴」（01:5628 で C973〜 に記録。1ドット動くたびに1つ）を
# 16・32・48 個前から読む。前の作りは1フレームに 5628 を2回余分に呼んでいた（止まっていても）ので
# 履歴が詰まり、ついてくるモンスターが主人公に重なっていた。いまは1回動かすたびに、位置が変わって
# いれば1つだけ記録する（最後の記録と比べる Rec。元のフレームの終わりの記録 01:53E8 も Rec に）ので、歩きと同じ1マス間隔。
DASH01_ASM = r"""
SECTION "dash01", ROMX[$7D40], BANK[$01]
Move:
    ld hl, $6100
    rst $10              ; C = 0 ふつう／1 画面端の自動歩き／2 Bダッシュ
    ld a, c
    or a
    jp z, $5286          ; ふつう：1回
    dec a
    jr nz, .dash
    call $5628           ; 画面端の自動歩き：元の 01:527D〜 と同じ（2倍速）
    call $5628
    call $5286
    jp $5286
.dash                    ; Bダッシュ：3回
    call $5286
    call Rec
    call $5286
    call Rec
    jp $5286
Rec:                     ; 位置が履歴の最後の記録と違うときだけ 5628 で記録する（FF99-FF9C は触らない：
    ld a, [$CA37]        ;  06:02 の「人や物に重なったら FF99-FF9C（フレームの始めの位置）へ戻す」に使われるため）
    or a
    jr nz, .n
    ld a, $31
.n
    dec a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    ld de, $C973
    add hl, de           ; HL = 最後の記録（x下位, y下位, x上位<<4|y上位, 向き）
    ldh a, [$FF92]
    cp [hl]
    jr nz, .r
    inc hl
    ldh a, [$FF95]
    cp [hl]
    jr nz, .r
    inc hl
    ldh a, [$FF93]
    swap a
    ld c, a
    ldh a, [$FF96]
    or c
    cp [hl]
    ret z
.r
    jp $5628
"""
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
def asm01():
    import os, subprocess, tempfile
    with tempfile.TemporaryDirectory() as t:
        src, obj, out = (os.path.join(t, x) for x in ('a.asm', 'a.o', 'a.gb'))
        open(src, 'w').write(DASH01_ASM)
        subprocess.run([RGB+'/rgbasm', '-o', obj, src], check=True)
        sym = os.path.join(t, 'a.sym')
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', sym, '-o', out, obj], check=True)
        b = open(out, 'rb').read()
        rec = [int(l.split()[0].split(':')[1], 16) for l in open(sym) if l.strip().endswith(' Rec')][0]
    code = b[0x4000+0x3D40:0x4000+0x3DC0].rstrip(b'\xff')
    assert len(code) <= 0x80 and all(x == 0xFF for x in b[0x4000+0x3D40+len(code):0x4000+0x3DC0])
    return code, rec

def apply(rom):
    base = BANK*0x4000
    assert all(b == 0xFF for b in rom[base:base+0x4000]), 'bank 61 is not empty'
    rom[base] = BANK
    # 飛び先表（番号0 = Bダッシュ判定）
    rom[base+1:base+3] = (0x4010).to_bytes(2, 'little')
    put(rom, BANK, 0x4010, DASH)
    # 01:5276  ld a,(C8EB); bit 2,a; jr z,+9  →  jp $7D40 / nop×4（移動は 01:7D40 で 1〜3回）
    put(rom, 0x01, 0x5276, [0xC3, 0x40, 0x7D, 0x00, 0x00, 0x00, 0x00],
        expect=[0xFA, 0xEB, 0xC8, 0xCB, 0x57, 0x28, 0x09])
    code, REC = asm01()
    put(rom, 0x01, 0x7D40, code, expect=[0xFF]*len(code))
    # 01:53E8  フレームの終わりの記録 call $5628 → call Rec（最後の記録と同じ位置なら記録しない。
    #          ダッシュの途中で記録した位置を、もう一度記録して履歴が詰まらないように）
    put(rom, 0x01, 0x53E8, [0xCD, REC & 0xFF, REC >> 8], expect=[0xCD, 0x28, 0x56])
    # 00:077C  jr z,$0783 → nop nop（文字を出すたびに早送りフラグを立て、ページの終わりまで一気に出す）
    put(rom, 0x00, 0x077C, [0x00, 0x00], expect=[0x28, 0x05])
