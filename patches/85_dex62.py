# 担当I2：62 図鑑の項目で SELECT（担当M が START＝20 出る扉 を同じ流れに足した） → 「いまの なかまで つくれる」組み合わせ（63:08 で作った文 = 文章 6F4）を出す
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'tools'))
from asm import asm

BANK = 0x69
ADDR = 0x7F00          # バンク69 の後ろの空き
FLAG = 0xC73D          # 0 ふだん / 1 文を出している途中（C500 画面バッファの見えない列。図鑑の画面の中だけ。WRAM の D000- はバンクが切り替わるので使わない）

def off(bank, addr): return bank * 0x4000 + (addr - 0x4000) if bank else addr
def put(rom, bank, addr, data, expect=None):
    o = off(bank, addr)
    if expect is not None:
        assert bytes(rom[o:o + len(expect)]) == bytes(expect), ('%02X:%04X' % (bank, addr), rom[o:o + len(expect)].hex())
    rom[o:o + len(data)] = bytes(data)

SRC = '''
DEX62:                  ; 図鑑の項目の画面（状態7）の頭で呼ばれる。E=0 ならそのまま、E=1 ならこのフレームの元の処理を飛ばす
 ld a,(FLAG)
 or a
 jr z,CHK
 ld b,$12                ; 画面の写しを VRAM へ（12:40E5）
 ld hl,$40E5
 call $00E0
 ld a,($C825)           ; 文を出している途中なら待つ
 or a
 jr nz,SKIP
 ld a,(FLAG)            ; QA2：1 なら、下の窓に元の「どの まものについて しらべるんだい？」（12 の文 3）を出し直してから戻る
 dec a                  ;（出し直さないと、項目から一覧へ戻ったとき 出る扉／組み合わせ の文が残っていた）
 jr nz,BACK
 ld a,($C8F0)
 add a,3
 ld l,a
 ld a,($C8F1)
 adc a,0
 ld h,a
 call $0EC5
 ld a,2
 ld (FLAG),a
 jr SKIP
BACK:
 xor a
 ld (FLAG),a
 ld a,$0A               ; 項目の画面を描き直す状態へ
 ld ($C906),a
 jr SKIP
CHK:
 ld a,($C846)
 and $0C                ; SELECT（担当I2：62）か START（担当M：20 出る扉）
 jr z,NORM
 ld a,($C8DC)           ; 見ている種族 = C0D8[C8DC]
 ld hl,$C0D8
 add a,l
 ld l,a
 ld a,0
 adc a,h
 ld h,a
 ld e,(hl)
 ld a,($C846)
 bit 2,a
 jr z,WHERE
 ld hl,$6308            ; 63:08 組み合わせ探し → MSG1
 rst $10
 jr SHOW
WHERE:
 ld hl,$6C03            ; 担当M 6C:03：出る扉の一覧 → MSG1（DC41）
 rst $10
SHOW:
 ld b,$12                ; 図鑑の一覧の画面（下に文の窓がある）を描く（12:6563。状態を5にするので7に戻す）
 ld hl,$6563
 call $00E0
 ld a,7
 ld ($C906),a
 ld hl,$06F4            ; 文章 6F4（MSG1 を指す）を出す
 call $0EC5
 ld a,1
 ld (FLAG),a
SKIP:
 ld e,1
 ret
NORM:
 ld e,0
 ret
'''

HOOK = '''
H12:
 push hl
 push bc
 ld hl,$6903
 rst $10
 pop bc
 pop hl
 ld a,e
 or a
 jr nz,H12SKIP
 ld a,($C8E9)           ; 元の 12:64D8 の命令
 ret
H12SKIP:
 pop hl                 ; 状態7の残りを飛ばす
 ret
'''

def apply(rom):
    code, L = asm(SRC, ADDR, extern={'FLAG': FLAG})
    base = BANK * 0x4000
    assert rom[base] == BANK and rom[base + 7:base + 9] == b'\xff\xff', 'bank69 table'
    put(rom, BANK, ADDR, code, expect=[0xFF] * len(code))
    rom[base + 7:base + 9] = ADDR.to_bytes(2, 'little')      # 69:03
    hk, _ = asm(HOOK, 0x7F90)
    assert 0x7F90 + len(hk) <= 0x7FE0
    put(rom, 0x12, 0x7F90, hk, expect=[0xFF] * len(hk))
    put(rom, 0x12, 0x64D8, [0xCD, 0x90, 0x7F], expect=[0xFA, 0xE9, 0xC8])
