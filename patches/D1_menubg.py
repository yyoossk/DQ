# 担当HA：メニューの「あずかり」から開いた窓（はいごう・せいべつ・ふかさせる／牧場・とうみん／どうぐ・おかね）の後ろの地図に
# 字が並ぶ件。窓の字（配合の一覧はタイル 61-70、じいさんの窓 48-4B など）は、ほこら・牧場・預かり所の地図では使われない
# タイルに描かれるが、ほかの地図（お城・草地・扉など）ではそのタイルが地図の絵なので、後ろの地図に字が出ていた。
# 直し方：画面を描き直すとき（地図の写し C300 → C500 のあと）、メニューから開いた（D8D4 bit7＝担当B の台本）ときは
# C500 の地図の16行を空白（E0、窓の中と同じ）にする。C300（地図の写し・当たり判定に使う）は変えない。
# 担当AZ：メニューから開くときは地図の絵を読み直さない（20_azukari.asm QuickClose）ので、ほこら・牧場・預かり所でも空白にする
# （元の場所かどうかで分けるのをやめた）。窓を閉じるとメニューを開き直し、メニューを閉じるときに元のゲームが地図を描き直すので、
# 前の「閉じたあと 06:7FA0 で地図を描き直す」（WRAM DE98）は消した。
# 7C は担当GX が 0A:4028-4454 を写したもの（C9_sexchg.py のあとに当てるため、このファイルは D1）。
def off(bank, addr): return bank*0x4000 + (addr - 0x4000) if bank else addr

def code(at):
    c = [0xFA, 0xD4, 0xD8,        # ld a,(D8D4)
         0xCB, 0x7F,              # bit 7,a
         0x28, 0x00,              # jr z,.o   (後で埋める)
         0xE5,                    # push hl
         0x21, 0x00, 0xC5,        # ld hl,C500
         0x01, 0x00, 0x02,        # ld bc,0200
         # .l
         0x3E, 0xE0,              # ld a,E0
         0x22,                    # ld (hl+),a
         0x0B,                    # dec bc
         0x78, 0xB1,              # ld a,b / or c
         0x20, 0xF8,              # jr nz,.l
         0xE1,                    # pop hl
         # .o
         0x11, 0xC0, 0xC1,        # ld de,C1C0（元の命令）
         0xC9]                    # ret
    c[6] = len(c) - 4 - 7
    return c

# (バンク, 元の ld de,$C1C0 の場所, コードを置く空き)
HOOKS = [(0x0A, 0x4200, 0x7E00), (0x7C, 0x4200, 0x7F00),
         (0x12, 0x4200, 0x7D00), (0x09, 0x4215, 0x7D40)]

# 地図の絵の動き（01:60E6、お城の旗・水など）は、台本の小さな画面（C8EB bit4）の間も動き、タイル 40-4C などを書き直すので、
# お城で開くと じいさんの窓の「せいべつ」「やめる」などが化けた。メニューから開いた（D8D4 bit7）ときは動きを止める。
# 01:610E-6113（ld a,(C8EF) / cp $0F / ret z）→ call AnimChk / ret z / nop×2。AnimChk は 01:7D28-
ANIM_AT = 0x7D28
ANIM = [0xFA, 0xEF, 0xC8,   # ld a,(C8EF)
        0xFE, 0x0F,         # cp $0F
        0xC8,               # ret z（元のとおり 0F なら止める）
        0xFA, 0xD4, 0xD8,   # ld a,(D8D4)
        0xE6, 0x80,         # and $80
        0xEE, 0x80,         # xor $80（bit7 が立っていれば Z）
        0xC9]

def apply(rom):
    h = off(0x01, 0x610E)
    assert bytes(rom[h:h+6]) == bytes([0xFA, 0xEF, 0xC8, 0xFE, 0x0F, 0xC8]), rom[h:h+6].hex()
    o = off(0x01, ANIM_AT)
    assert all(x == 0xFF for x in rom[o:o+len(ANIM)])
    rom[o:o+len(ANIM)] = bytes(ANIM)
    rom[h:h+6] = bytes([0xCD, ANIM_AT & 0xFF, ANIM_AT >> 8, 0xC8, 0x00, 0x00])
    for bank, hook, at in HOOKS:
        h = off(bank, hook)
        assert bytes(rom[h:h+3]) == bytes([0x11, 0xC0, 0xC1]), ('%02X:%04X' % (bank, hook), rom[h:h+3].hex())
        c = code(at)
        o = off(bank, at)
        assert all(x == 0xFF for x in rom[o:o+len(c)]), 'not free %02X:%04X' % (bank, at)
        rom[o:o+len(c)] = bytes(c)
        rom[h:h+3] = bytes([0xCD, at & 0xFF, at >> 8])
