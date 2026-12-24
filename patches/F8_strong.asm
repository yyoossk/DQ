; 担当P：72 クリア後の「つよい扉」（バンク6F）。組み立ては F8_strong.py（rgbds）
; ゲームクリア（エンディングに入るときに立つ旗 0ED：WRAM D99B+$1D=D9B8 の値 $04）のあと、
; せってい「クリアごの つよいとびら」（SRAM BFF6 bit1、1=する）がオンなら、
; クリア前に入れる扉（目安Lv38 未満の扉 00〜13）で出会う敵を、クリア後の扉 14〜1F の出現表から選ぶ。
; 敵は元の敵の表（14:4C1D）のそのままの敵なので、経験値・ゴールド・仲間になる率は元のゲームの値。
; ぬし・宝箱・戦闘の背景（C8A9）は元のまま。
SECTION "strong", ROMX[$4000], BANK[$6F]
    db $6F
    dw EncHook           ; 00 01:7DC0 から：敵を選ぶ前に CA38（出現表の番号）を差し替える
    dw RemapE            ; 01 ほかの担当用：E = 元の出現表 → E = 使う出現表（いまの扉 C935・階 C939 で）
    dw LevelE            ; 02 ほかの担当用：E = 元の目安のレベル → E = 使う目安のレベル（いまの扉）

DEF FLAGBYTE EQU $D9B8   ; 旗 0ED（D99B + $ED/8）
DEF FLAGBIT  EQU $04     ; 00:2AA4 の表の 5番
DEF S_WALK   EQU $BFF6   ; bit0 担当M（歩くと回復）、bit1 担当P（つよい扉）

; A = 0 以外ならつよい扉（Z なら元のまま）。HL・A を壊す
Active:
    ld a, [FLAGBYTE]
    and FLAGBIT
    ret z
    ld a, [$C935]
    cp $20
    jr nc, .no
    ld hl, S_WALK
    call $24BD
    and $02
    ret
.no
    xor a
    ret

; HL = いまの扉の「階 → 表」の並び [階の数, 表…]（階の数 0 なら差し替えなし → Z）
GateRow:
    ld a, [$C935]
    and $1F
    add a, a
    ld l, a
    ld h, 0
    ld bc, MapPtr
    add hl, bc
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, [hl]
    or a
    ret

; A = この階の差し替え先の表（GateRow のあと。NZ のとき）
FloorTbl:
    ld b, a              ; 階の数
    ld a, [$C939]
    cp b
    jr c, .ok
    ld a, b
    dec a
.ok
    inc a
    add a, l
    ld l, a
    ld a, h
    adc a, 0
    ld h, a
    ld a, [hl]
    ret

EncHook:
    call Active
    ret z
    call GateRow
    ret z
    call FloorTbl
    ld [$CA38], a
    ret

RemapE:
    call Active
    ret z
    call GateRow
    ret z
    call FloorTbl
    ld e, a
    ret

LevelE:
    call Active
    ret z
    call GateRow
    ret z
    ld a, [$C935]
    and $1F
    ld l, a
    ld h, 0
    ld bc, NewLv
    add hl, bc
    ld e, [hl]
    ret

; ---- F8_strong.py が書く表
SECTION "strong_tbl", ROMX[$7000], BANK[$6F]
NewLv:  ds 32, 0         ; つよい扉の目安のレベル（扉ごと）
MapPtr: ds 64, 0         ; 扉ごとの並びへの場所（F8_strong.py が埋める）
