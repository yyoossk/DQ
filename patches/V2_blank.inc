; 担当V2：画面（VRAM の BG）に出ている窓の中で、字のタイル（40-89）を指しているマスを すぐ空白 E0 にする（C500 は見るだけ）。
; C500 がいま画面に出ているものと同じであること（画面を描き直す前に呼ぶ）。窓の中かどうかは、その行を左から見て
; 左の線（FA FC FE EC EE EF）で中、右の線（FB FD FF ED）で外。F0-F9 は数字（窓の中の字）。A・BC・DE・HL は壊れる。相対ジャンプだけ
MACRO BLANK_OLD
    ld a, [$C909]
    ld l, a
    ld a, [$C90A]
    ld h, a
    ld de, $C500
    ld c, 18
.bo_row\@
    push hl
    ld b, 32
    res 7, c
.bo_col\@
    ld a, [de]
    inc de
    cp $EC
    jr c, .bo_in\@
    cp $F0
    jr c, .bo_line\@         ; EC-EF
    cp $FA
    jr c, .bo_in\@      ; F0-F9 は数字（窓の中の字）
.bo_line\@
    cp $EF
    jr z, .bo_set\@
    bit 0, a
    jr z, .bo_set\@
    res 7, c
    jr .bo_next\@
.bo_set\@
    set 7, c
    jr .bo_next\@
.bo_in\@
    bit 7, c
    jr z, .bo_next\@
    cp $40
    jr c, .bo_next\@
    cp $8A
    jr nc, .bo_next\@
    ld a, $E0
    call $1E80          ; STAT を見て [HL] に書く
.bo_next\@
    push de
    ld a, l
    inc a
    and $1F
    ld d, a
    ld a, l
    and $E0
    or d
    ld l, a
    pop de
    dec b
    jr nz, .bo_col\@
    pop hl
    ld a, l
    add a, $20
    ld l, a
    ld a, h
    adc a, 0
    and 3
    or $98
    ld h, a
    ld a, c
    and $7F
    dec a
    ld c, a
    jr nz, .bo_row\@
ENDM
