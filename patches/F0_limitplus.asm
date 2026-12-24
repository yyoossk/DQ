; 担当U：24 限界レベル と ＋値 を ひと目で（バンク72）
; 72:01 Draw：D=0 配合の1ぴきめを選ぶ画面（0A:4EFB の窓。空いている2行目 行11 に。字のタイル 7B-7F）
;              D=2 あいてを選ぶ画面（0A:51E9 の窓。窓を行6 まで上へのばす。字のタイル 7B-7F）
;              D=1 牧場の一覧（12:472F の窓。窓を下へ1行のばして 行12 に。字のタイル 7A-7E、7F は担当F3の★）。E=記録の番号
; 1行（9マス）：「＋N　げんかいNN」（＋値が2けたなら空白なし）。＋値＝記録+62、限界Lv＝記録+4C（ゲームが使う値そのもの）
; 字のタイル（＋・げ・ん・か・い）は 72:7000 の 80バイト（F0_limitplus.py がフォント 4F:4010 から作る）

DEF GLYPH  EQU $7000
DEF RECIDX EQU $260A   ; A=番号, HL=欄 → HL
DEF VPUT   EQU $1E8C   ; [hl+]=a（STAT を見て書く）
DEF BUF    EQU $C500

SECTION "bank72", ROMX[$4000], BANK[$72]
    db $72
    dw DoNothing, Draw

DoNothing:
    ret

Draw:
    ld a, d
    cp 2
    jr z, .m2
    or a
    jr nz, .farm
    ; --- 0：配合の親（1ぴきめ）を選ぶ画面。番号 = C0D8[C8E3*4 + (C8E2 & 7F)]（0A:4EFB と同じ）
    ld a, [$C8E3]
    ld b, a
    ld a, [$C8E2]
    call ListIdx
    ld hl, BUF + 11*32 + 10
    ld b, $7B
    call Line
    ld e, $7B
    jp Glyph
.farm
    ; --- 1：牧場の一覧。窓を行12 まで のばす（行13 は下の文章の窓の上の線）
    ld hl, BUF + 12*32 + 9
    ld a, $FE
    ld [hl], a
    ld hl, BUF + 12*32 + 19
    ld a, $FF
    ld [hl], a
    ld hl, BUF + 12*32 + 10
    ld b, $7A
    call Line
    ld e, $7A
    jp Glyph
.m2
    ; --- 2：あいて を選ぶ画面（0A:51E9 の窓：行9＝1ぴきめ、行11＝あいて）。窓を行6 まで上へのばして
    ;     行7 1ぴきめ／行8 その＋値・限界／行10 あいて／行11 その＋値・限界
    ;     （配合の前の「きろく」で上に出る窓は行0〜5 なので、行6 から下は隠れない）
    ld hl, BUF + 9*32 + 9
    ld de, BUF + 7*32 + 9
    call Copy11
    ld hl, BUF + 11*32 + 9
    ld de, BUF + 10*32 + 9
    call Copy11
    ld hl, BUF + 6*32 + 9
    ld a, $FA
    ld [hl+], a
    ld b, 9
    ld a, $EF
.top
    ld [hl+], a
    dec b
    jr nz, .top
    ld a, $FB
    ld [hl], a
    ld hl, BUF + 8*32 + 9
    call Blank11
    ld hl, BUF + 9*32 + 9
    call Blank11
    ld hl, BUF + 11*32 + 9
    call Blank11
    ld a, [$C8E8]
    ld e, a
    ld hl, BUF + 8*32 + 10
    ld b, $7B
    call Line
    ld a, [$C8E5]
    ld b, a
    ld a, [$C8E4]
    call ListIdx
    ld hl, BUF + 11*32 + 10
    ld b, $7B
    call Line
    ld e, $7B
    jp Glyph

; B=ページ, A=カーソル → E = C0D8[B*4 + (A & 7F)]
ListIdx:
    and $7F
    ld c, a
    ld a, b
    add a
    add a
    add c
    ld hl, $C0D8
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld e, [hl]
    ret

; HL から DE へ 11バイト
Copy11:
    ld b, 11
.l
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .l
    ret

; HL に「縦線・空白9・縦線」
Blank11:
    ld a, $FE
    ld [hl+], a
    ld b, 9
    ld a, $E0
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ld a, $FF
    ld [hl], a
    ret

; E=記録の番号, HL=書く所（9マス）, B=字のタイルのはじめ（＋・げ・ん・か・い）
; 「＋N　げんかいNN」（＋値が2けたなら空白なし）
Line:
    ld a, e
    cp $16
    ret nc                 ; 空き（FF）などは何も書かない
    push hl
    ld hl, $CAC1 + $62     ; ＋値
    call RECIDX
    ld c, [hl]
    ld a, e
    ld hl, $CAC1 + $4C     ; 限界Lv
    call RECIDX
    ld e, [hl]
    pop hl
    ld a, b
    ld [hl+], a            ; ＋
    ld a, c
    call Split             ; A=十の位, D=一の位
    or a
    jr z, .p1
    add $F0
    ld [hl+], a
    ld a, d
    add $F0
    ld [hl+], a
    jr .kana
.p1
    ld a, d
    add $F0
    ld [hl+], a
    ld a, $E0
    ld [hl+], a
.kana
    ld a, b
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    ld a, e
    call Split
    or a
    jr nz, .l2
    ld a, $E0
    ld [hl+], a
    jr .l1
.l2
    add $F0
    ld [hl+], a
.l1
    ld a, d
    add $F0
    ld [hl], a
    ret

; E=はじめのタイル：字のタイル5つを VRAM（バンク0）の $9000 + E*16 へ
Glyph:
    ld a, e
    swap a
    ld l, a
    and $0F
    or $90
    ld h, a
    ld a, l
    and $F0
    ld l, a
    ld a, [$C81D]
    or a
    jr z, Copy
    ldh a, [$FF4F]
    push af
    xor a
    ldh [$FF4F], a
    call Copy
    pop af
    ldh [$FF4F], a
    ret
Copy:
    ld de, GLYPH
    ld c, 5*16
.c
    ld a, [de]
    inc de
    call VPUT
    dec c
    jr nz, .c
    ret

; A（0〜99）→ A=十の位, D=一の位（BC は こわさない）
Split:
    cp 100
    jr c, .ok
    ld a, 99
.ok
    ld d, 0
.t
    cp 10
    jr c, .d
    sub 10
    inc d
    jr .t
.d
    push de
    ld d, a                ; D = 一の位
    pop af                 ; A = 十の位（push de の D）
    ret
