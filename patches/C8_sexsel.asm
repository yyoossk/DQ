; 担当SX：モンスターじいさんの「ふかさせる」と、配合のあとの すぐ ふか で、生まれる子を オス／メス から選ぶ
; 記録 +0B の bit0 が性別（0=オス 1=メス）。タマゴの記録の bit0 だけを書きかえる（ほかのビットは担当K などが使う）。
; ・ふかさせる（0A のサブプログラム 6・ふか＝C907=1、状態 C906）：「けってい」の A（0A:5C15）で状態 $10 へ。
;   $10 問いの文 → $11 オス／メスの窓（りょうしん／けってい と同じ場所・大きさ。字はタイル 43-46）→ $12 選ぶ
;   A：タマゴの性別を決めて 元の 0A:5C15 の続き（C906=5 にして 5C18 へ。代金・ふかの場面は元のまま）
;   B：タイル 40-47 を元の字に描き直し、状態3（「この タマゴを ふかさせても いいんじゃな？」と りょうしん／けってい）へ戻る
; ・配合のあと（0D:7F00 Ev0New の .born）：台本 FF04 000E 0000 で サブプログラム 0E（元は何もしない番号）を動かす。
;   09:4025（09 の表の 0E）→ 09:4029（0A:00 へ）、0A:4023（0A の表の 0E）→ Sub0E。状態 C905。B は効かない（親はもう使ったので選ぶまで）。
;   終わり方は 0A:6961（サブプログラム 0B「つれていくかの？」）と同じ（C8EB bit4 を消し bit0 を立て 01:03）。

DEF CUR6 EQU $C8DE       ; ふかさせる のときのカーソル（元の りょうしん／けってい と同じ所）
DEF CURE EQU $C8DA       ; サブプログラム 0E のカーソル（0B と同じ所。696F が 0 にする）
DEF REC  EQU $CAC1
DEF RECIDX EQU $260A

SECTION "sx0a", ROMX[$7C00], BANK[$0A]
; ---- 0A:592F から（ld a,(C906) の代わり。5932 の rst $00 と表はそのまま）
FukaDisp::
    ld a, [$C906]
    cp $10
    jp c, $5932
    sub $10
    rst $00
    dw FS0, FS1, FS2

; ---- 0A:5C15 から（「けってい」を選んだ。元は ld a,(C8E3)）
FukaPick::
    ld a, $10
    ld [$C906], a
    ret

FS0:                    ; 問いの文
    call ShowQ
    ld a, $11
    ld [$C906], a
    ret

FS1:                    ; 文が出終わったら窓
    ld a, [$C825]
    or a
    ret nz
    call SexTiles
    ld de, SexWin
    call $40B4
    call $4323
    ld de, SexCur
    xor a
    ld [CUR6], a
    call $43E2
    call $40E5
    ld a, $12
    ld [$C906], a
    ret

FS2:                    ; 選ぶ
    ld de, SexCur
    ld hl, CUR6
    ld b, 2
    call $42CA
    ld a, [$C846]
    bit 1, a
    jr nz, .back
    bit 0, a
    ret z
    ld a, $59
    call $1EFF
    ld a, [$C8E3]       ; タマゴの番号（0A:5C15 と同じ求め方）
    add a, a
    add a, a
    ld b, a
    ld a, [$C8E2]
    and $7F
    add a, b
    ld hl, $C0D8
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    call SetSex
    ld a, 5
    ld [$C906], a
    ld a, $81
    ld [CUR6], a
    ld a, [$C8E3]
    jp $5C18            ; 元の「けってい」の続き（代金 → 状態9 ふか）
.back
    call RestTiles
    ld a, 1             ; もどったら カーソルは けってい
    ld [CUR6], a
    ld a, 3
    ld [$C906], a
    ret

; A=記録の番号、CUR の下1ビット（0 オス／1 メス）を +0B bit0 へ
SetSex:
    ld hl, REC + $0B
    call RECIDX
    ld a, [CUR6]
    ld b, a
    ld a, [$C8EF]
    cp $0E
    jr nz, .s
    ld a, [CURE]
    ld b, a
.s
    ld a, b
    and 1
    ld b, a
    ld a, [hl]
    and $FE
    or b
    ld [hl], a
    ret

; 問いの文（バンク0A の文字列。00:0568 が C824＝いまのバンクで読む）
ShowQ:
    xor a
    ld [$C822], a
    ld [$C823], a
    ld de, QGroups
    call $0568
    ret
QGroups:
    dw QList
QList:
    dw QText
QText:  ; ＊「オスと メスの どちらに／　　するんじゃ？
    db $EA, $9F, $96, $5E, $67, $38, $90, $7D, $67, $3D, $90, $38, $8D, $34, $4E, $3A, $EF, $EE, $90, $90, $30, $50, $55, $2F, $8D, $49, $98, $F0

; 「オス」「メス」をタイル 43-46 に描く（元の りょうしん の字の所。窓が同じ場所なので色も同じ）
SexTiles:
    ld hl, SexStr
    ld de, $C180
.c
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .c
    ld a, 2
    ld [$C822], a
    xor a
    ld [$C823], a
    ld hl, $9430
    ld de, $0401
    call $411A           ; C827-C82A は 411A が戻す
    ret
SexStr:
    db $5E, $67, $7D, $67, $F0   ; オスメス

RestTiles:              ; 0A:4C45-4C55 と同じ（タイル 40-47 を元の字に）
    ld a, 2
    ld [$C822], a
    ld a, $10
    ld [$C823], a
    ld hl, $9400
    ld de, $0801
    call $411A
    ret

SexWin:     ; 0A:793F（りょうしん／けってい）と同じ場所・大きさ
    dw $000C
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $43, $44, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $45, $46, $E0, $E0, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
SexCur:
    dw $002D, $006D, $FFFF

; ---- サブプログラム 0E（配合のあとの すぐ ふか。台本 FF04 000E 0000）
Sub0E::
    ld a, [$C905]
    rst $00
    dw E0, E1, E2

E0:
    call $696F          ; 0B の始め（窓の場所・文の窓・C8DA=0・C905++）
    ld a, [$C8F1]       ; 担当FK：FF04 000E 0001 なら 画面を整えるだけ（メニューの「あずかり→はいごう」で
    or a                ;   台本の「ふか させるかの？」06FF を出す前。終わり方は E2 と同じ）
    jr nz, .ask
    ld a, [$C8F0]
    cp 1
    jr z, EFin
.ask
    call ShowQ
    ret

E1:
    ld a, [$C825]
    or a
    ret nz
    call $41EF
    call SexTiles
    ld de, SexWin
    call $40B4
    ld de, $31D6
    call $40B4
    call $4323
    ld de, SexCur
    ld a, [CURE]
    call $43E2
    call $40E5
    ld hl, $C905
    inc [hl]
    ret

E2:
    ld de, SexCur
    ld hl, CURE
    ld b, 2
    call $42CA
    ld a, [$C846]
    bit 0, a
    ret z               ; B は効かない
    ld a, $59
    call $1EFF
    ld a, [$CA40]       ; ふかする タマゴ（台本 FF3A・FF60 と同じ）
    call SetSex
EFin:
    call $41EF          ; 0A:6A55- と同じ終わり方
    ld de, $31D6
    call $40B4
    call $40E5
    xor a
    ld [$C8EC], a
    ld a, $80
    ldh [$FFD3], a
    ld hl, $C8EB
    res 4, [hl]
    set 0, [hl]
    xor a
    ld [$C905], a
    ld hl, $0103
    rst $10
    ret
