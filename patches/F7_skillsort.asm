; 担当SK：つよさ の「とくぎ」のページ（担当I の 80_info、バンク69）で 特技を並べ替える（バンク7A）
;   SELECT：えらびはじめる（▶ が出る。上下で選ぶ。ページをまたいで動く）→ START：つかむ → 上下で場所を選んで もう一度 START：入れかえ
;   つかんでいる間の B・SELECT：はなす。えらんでいる間の B・SELECT：やめる。A は何もしない
;   案内（行15）：ふだん「セレクト：えらぶ」、えらんでいる間「スタート：いれかえ」、つかんでいる間「スタート：ここと」
;   入れかえると「とくぎの つかいかた」（担当K、SRAM BFF8-BFFD の2ビットずつ）も いっしょに入れかえる（設定の持ち主のときだけ）
; 7A:01 SortKey（69 の H_SORT から。E=0 何もしない／1 描き直す／2 何もしない）、7A:02 SortDraw（69 の D_SKILL の終わりから）
; WRAM（C500 の見えない列。ステータス画面の中だけ）：C737 記録の番号・C738 つかんだ枠・C739 確かめ（C73A xor $5A）・C73A 0 ふだん／1 えらぶ／2 つかむ・C73B カーソルの枠

DEF EREC  EQU $C737
DEF GRAB  EQU $C738
DEF ECHK  EQU $C739
DEF MODE  EQU $C73A
DEF ECUR  EQU $C73B
DEF KEYS  EQU $C846
DEF PAGE  EQU $C910
DEF VPUT  EQU $1E8C
DEF SRD   EQU $24BD
DEF SWR   EQU $24CD
DEF T_H   EQU $93       ; 案内の字 93-A2、つかんだ印 A3（80_info の字は 50-92 まで）
DEF T_GRAB EQU $A3
DEF ARR   EQU $C714     ; 作業（C500 の 行16 の見えない列 20〜28。ステータス画面の中だけ）9バイト

INCLUDE "F7_glyph.inc"

SECTION "sort7a_head", ROMX[$4000], BANK[$7A]
    db $7A
    dw Nop7A            ; 00
    dw SortKey          ; 01
    dw SortDraw         ; 02

SECTION "sort7a", ROMX[$4010], BANK[$7A]
Nop7A:
    ret

; いまのモンスターの記録の番号 → A（80_info の REC と同じ：メニューの つよさ なら手持ちの枠 CAC0）
RecIdx:
    ld a, [$C8EB]
    and 2
    ld a, [$CAC0]
    jr nz, .party
    and $7F
    ret
.party
    and $7F
    ld hl, $CA8E
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    ret
; 記録の特技の先頭 → HL
SkPtr:
    call RecIdx
    ld hl, $CAC1 + $29
    jp $260A
; 特技の数（80_info と同じく $98 以上・FF で終わり）→ A
SkCount:
    call SkPtr
    ld c, 0
.l
    ld a, [hl+]
    cp $98
    jr nc, .e
    inc c
    ld a, c
    cp 8
    jr nz, .l
.e
    ld a, c
    ret

; いまの状態（合わなければ 0 にする）→ A
GetMode:
    ld a, [MODE]
    ld b, a
    xor $5A
    ld c, a
    ld a, [ECHK]
    cp c
    jr nz, .z
    ld a, b
    cp 3
    jr nc, .z
    or a
    ret z
    push bc
    call RecIdx
    pop bc
    ld c, a
    ld a, [EREC]
    cp c
    jr nz, .z
    push bc
    call SkCount
    pop bc
    cp 2
    jr c, .z
    ld c, a
    ld a, [ECUR]
    cp c
    jr nc, .z
    ld a, b
    cp 2
    ret nz
    ld a, [GRAB]
    cp c
    jr nc, .z
    ld a, 2
    ret
.z
    xor a
SetMode:
    ld [MODE], a
    xor $5A
    ld [ECHK], a
    ld a, [MODE]
    ret

; ---- 7A:01
SortKey:
    call GetMode
    or a
    jr nz, .ed
    ld a, [KEYS]
    bit 2, a            ; SELECT
    jr nz, .start
    and $C8             ; 上下・START：ふだんは 何もしない
    ld e, 2
    ret nz
    ld e, 0             ; A・B：ページの操作
    ret
.start
    call SkCount
    cp 2
    ld e, 2
    ret c               ; 特技が 0・1 なら 何もしない
    ld b, a
    ld a, [PAGE]        ; いまのページの最初の枠から
    and 7
    sub 4
    ld c, a
    add a, a
    add a, c
    cp b
    jr c, .s1
    xor a
.s1
    ld [ECUR], a
    call RecIdx
    ld [EREC], a
    ld a, 1
    call SetMode
    jr .beep
.ed
    ld [$C73C], a       ; （作業）いまの状態
    ld a, [KEYS]
    bit 6, a
    jr nz, .up
    bit 7, a
    jr nz, .dn
    bit 3, a
    jr nz, .st
    and $06             ; B・SELECT
    ld e, 2
    ret z
    ld a, [$C73C]
    dec a               ; 2→1（はなす）、1→0（やめる）
    call SetMode
    ld a, $59
    call $1EFF
    jr .redraw
.up
    call SkCount
    ld b, a
    ld a, [ECUR]
    or a
    jr nz, .u1
    ld a, b
.u1
    dec a
    jr .mv
.dn
    call SkCount
    ld b, a
    ld a, [ECUR]
    inc a
    cp b
    jr c, .mv
    xor a
.mv
    ld [ECUR], a
    jr .redraw
.st
    ld a, [$C73C]
    cp 2
    jr z, .sw
    ld a, [ECUR]        ; つかむ
    ld [GRAB], a
    ld a, 2
    call SetMode
    jr .beep
.sw
    call DoSwap
    ld a, 1
    call SetMode
.beep
    ld a, $59
    call $1EFF
.redraw
    ld a, [MODE]        ; カーソルのページを出す
    or a
    jr z, .r
    ld a, [ECUR]
    ld c, 0
.d3
    cp 3
    jr c, .d
    sub 3
    inc c
    jr .d3
.d
    ld a, c
    add a, 4
    ld [PAGE], a
.r
    ld e, 1
    ret

; GRAB と ECUR の枠の特技・とくぎの つかいかた を入れかえる
DoSwap:
    ld a, [GRAB]
    ld b, a
    ld a, [ECUR]
    cp b
    ret z
    ld c, a
    push bc
    call SkPtr
    pop bc
    push hl
    ld a, l
    add a, b
    ld e, a
    ld a, h
    adc a, 0
    ld d, a             ; DE = 枠 B
    pop hl
    ld a, l
    add a, c
    ld l, a
    ld a, h
    adc a, 0
    ld h, a             ; HL = 枠 C
    ld a, [de]
    push af
    ld a, [hl]
    ld [de], a
    pop af
    ld [hl], a
    ; とくぎの つかいかた（設定の持ち主のときだけ）：16ビット（枠 k は ビット 2k）を 8つに分けて 入れかえ、まとめ直す
    push bc
    call RecIdx
    call PrefSlot
    pop bc
    ret nz
    add a, a
    add a, LOW($BFF8)
    ld l, a
    ld h, HIGH($BFF8)
    push hl
    push bc
    call SRD
    ld [ARR+8], a
    pop bc
    pop hl
    push hl
    push bc
    inc hl
    call SRD
    pop bc
    ld d, a
    ld a, [ARR+8]
    ld e, a             ; DE
    ld hl, ARR
    ld a, 8
.sp
    push af
    ld a, e
    and 3
    ld [hl+], a
    srl d
    rr e
    srl d
    rr e
    pop af
    dec a
    jr nz, .sp
    ld a, b             ; ARR[B] ⇔ ARR[C]
    add a, LOW(ARR)
    ld l, a
    ld h, HIGH(ARR)
    ld a, c
    add a, LOW(ARR)
    ld e, a
    ld d, HIGH(ARR)
    ld a, [de]
    ld b, [hl]
    ld [hl], a
    ld a, b
    ld [de], a
    ld de, 0            ; まとめ直す（枠7 から）
    ld hl, ARR+7
    ld b, 8
.mg
    sla e
    rl d
    sla e
    rl d
    ld a, [hl-]
    or e
    ld e, a
    dec b
    jr nz, .mg
    pop hl              ; BFF8+枠*2
    ld a, e
    push de
    push hl
    call SWR
    pop hl
    pop de
    inc hl
    ld a, d
    jp SWR

; A=記録の番号 → Z なら 設定の持ち主（記録+0B bit2-3 = 手持ちの枠+1 で、その枠の記録がこの子）。A=枠
PrefSlot:
    ld c, a
    ld hl, $CAC1 + $0B
    call $260A
    ld a, [hl]
    and $0C
    jr z, .no
    rrca
    rrca
    dec a
    ld b, a
    ld hl, $CA8D
    cp [hl]
    jr nc, .no
    inc hl
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    cp c
    jr nz, .no
    ld a, b
    cp a
    ret
.no
    or 1
    ret

; ---- 7A:02：とくぎのページを描いたあと（C500 の 行15 に案内、▶・つかんだ印）
SortDraw:
    ; 字のタイル（93-A3）
    ld hl, $8000 + T_H*16
    ld de, HintGlyphs
    ld bc, 17*16
.g
    ld a, [de]
    inc de
    call VPUT
    dec bc
    ld a, b
    or c
    jr nz, .g
    call GetMode
    ld [$C73C], a
    call SkCount
    cp 2
    ret c               ; 特技が 0・1 なら 案内も出さない
    ld a, [$C73C]
    ld e, a
    ld d, 0
    ld hl, HintTab
    add hl, de
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, $C500 + 15*32 + 8
.h
    ld a, [hl+]
    cp $FF
    jr z, .hd
    ld [de], a
    inc de
    jr .h
.hd
    ld a, [$C73C]
    or a
    ret z
    cp 2
    jr nz, .cur
    ld a, [GRAB]        ; つかんだ特技の印（このページなら）
    call RowOf
    jr nz, .cur
    ld [hl], T_GRAB
.cur
    ld a, [ECUR]
    call RowOf
    ret nz
    ld [hl], $E8
    ret

; A=枠 → いまのページなら Z、HL = C500 の 行 3+4j・列8
RowOf:
    ld c, 0
.d
    cp 3
    jr c, .e
    sub 3
    inc c
    jr .d
.e
    ld b, a             ; j
    ld a, [PAGE]
    and 7
    sub 4
    cp c
    ret nz
    ld a, b
    add a, a
    add a, a
    add a, 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, $C508
    add hl, de
    xor a
    ret

HintTab:
    dw Hint0, Hint1, Hint2
Hint0: HINT0
Hint1: HINT1
Hint2: HINT2
HintGlyphs: GLYPHS
SortEnd::
