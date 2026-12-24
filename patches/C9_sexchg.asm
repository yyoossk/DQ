; 担当GX：ほしふりのほこらの モンスターじいさん に「せいべつ」を足す（手持ち・牧場・とうみん の性別を変える）
; 記録 +0B の bit0 が性別（0=オス 1=メス）。bit0 だけを書きかえる（bit1-3 担当K、bit4-7 作戦などはそのまま）。
; ・じいさんの窓（0A:4BEB サブプログラム 6）を4項目に：はいごうする／ふかさせる／せいべつ／やめる
;   担当TK：5項目に（はいごうする／つくれる／ふかさせる／せいべつ／やめる）。窓は 7C の GxMenu6（担当SK：いくせい を足して6項目）、つくれる まもの は C907=$84 で 7B:01
;   「せいべつ」は 90 D5 AF 95（担当V2：く AE・べ AF だけを窓を描く 0A:4C72 のたびに GxTiles が写す）
;   選んだ番号 2（せいべつ）は C907=$83、3（やめる）は C907=$82（元の やめる と同じ）にする（0A:4CD6）
;   C907=$83 のときは毎フレーム 7C:01（Main）を動かす（0A:4CFB）
; ・バンク7C：7C:4028-4454 は 0A:4028-4454（窓・カーソル・文字の共通処理）の写し（C9_sexchg.py が写す）。同じ番地で動く
;   状態 C906：0 どこの（てもち／ぼくじょう／とうみん）→ 1 選ぶ → 2 一覧を描く → 3 一覧で選ぶ → 4 オス／メスの窓 → 5 選ぶ
;   B：1 → じいさんの窓（「ほかに…」C905=1）、3 → 0、5 → 2
; ・とうみん（SRAM B124+番号×$95、CA41 bit7 で使いはじめ）は SRAM を直接書き、チェックサム（00:24DD）を A000 に書き直す

DEF C905 EQU $C905
DEF C906 EQU $C906
DEF CSRC EQU $C8DC      ; どこの のカーソル
DEF SRC  EQU $C8DD      ; 0 てもち 1 ぼくじょう 2 とうみん
DEF CSEX EQU $C8DE      ; オス／メス のカーソル
DEF MSGK EQU $C8DF      ; 一覧を描いたあとの文（0 どの… 1 かわった）
DEF CLST EQU $C8E2      ; 一覧のカーソル（C8E3 はページ）
DEF PAGE EQU $C8E3
DEF PICK EQU $C8E8
DEF CNT  EQU $C8E9
DEF LIST EQU $C0D8      ; 記録の番号（$FF で終わり、20こ。配合の一覧と同じ所）
DEF GXBUF EQU $C190     ; 名前8・性別・レベル（その場かぎり）
DEF KEYS EQU $C846

DEF RECIDX EQU $260A
DEF SRAMRD EQU $24BD
DEF SRAMCP EQU $2553
DEF CKSUM  EQU $24DD
DEF FARCALL EQU $00E0
DEF SFX    EQU $1EFF
DEF MSGSTART EQU $0568
DEF MEMSET EQU $169A

; 0A:4028-4454 の写し（7C の同じ番地）
DEF L_DrawWin  EQU $40B4
DEF L_Flush    EQU $40E5
DEF L_Str      EQU $411A
DEF L_Name     EQU $4153
DEF L_Char     EQU $41A1
DEF L_Restore  EQU $41EF
DEF L_PageMove EQU $4241
DEF L_CurMove  EQU $42CA
DEF L_CurReset EQU $4323
DEF L_PageDraw EQU $43C0
DEF L_CurDraw  EQU $43E2
DEF L_Msg      EQU $441F
DEF L_Buf      EQU $4058

DEF M_SRC EQU 0
DEF M_LIST EQU 1
DEF M_EMPTY EQU 2
DEF M_SEX EQU 3
DEF M_DONE EQU 4

INCLUDE "C9_str.inc"

; ======== バンク0A（空き 7B30-7BFF）
SECTION "gx0a", ROMX[$7B30], BANK[$0A]
GxDisp::                ; 0A:4CFB から（元は ld a,(C907) / rst $00）
    ld a, [$C907]
    cp $83
    jr z, .sei
    cp $85              ; 担当SK：いくせい（とくぎを えらぶ）
    jr z, .iku
    cp $84              ; 担当TK：つくれる まもの
    jp nz, $4CFE
    ld hl, $7B01
    rst $10
    ret
.iku
    ld hl, $7901
    rst $10
    ret
.sei
    ld hl, $7C01
    rst $10
    ret

GxRemap::               ; 0A:4CD6 から（元は ld a,(hl) / ld (C907),a）
                        ; 担当TK：5項目 0 はいごうする $80／1 つくれる $84／2 ふかさせる $81／3 せいべつ $83／4 やめる $82
                        ; 担当SK：6項目（4 いくせい $85、5 やめる $82）
    ld a, [hl]
    and $7F
    add a, LOW(RemapTab)
    ld l, a
    ld a, HIGH(RemapTab)
    adc a, 0
    ld h, a
    ld a, [hl]
    ld [$C907], a
    ret
RemapTab:
    db $80, $84, $81, $83, $85, $82

GxTiles::               ; 0A:4C72（じいさんの窓を描く）の頭から（元は ld de,$6F36）
                        ; 担当V2：「く」「べ」だけを タイル AE・AF に、描いておいた絵（KuBe）をそのまま写す（文字の描き手を使わない）。
                        ; せいべつ＝90 D5 AF 95、いくせい＝D5 AE 90 D5、つくれる＝95 AE 93 8D（せ 90・い D5・つ 95 は この画面で読み込み済みの字）。
                        ; 前は 48-4B・4C に文字の描き手で描いていたので、①窓を描き直すたびに字が一瞬消え、②次の画面（一覧の種族名 4C-54・
                        ; NEW 48-4A など）が同じタイルに字を描くので、窓が消えるまでの数コマ「いスせい」「つスれる」などに化けていた
    ld hl, $8AE0
    ld de, KuBe
    ld c, 32
.c  ld a, [de]
    inc de
    call $1E8C          ; STAT を見て [HL+] に書く（A 以外は壊さない）
    dec c
    jr nz, .c
    ld de, $6F36
    ret
KuBe:                   ; く・べ（41:02 で描いたものと同じ。カラー・白黒とも同じ）
    db $FF, $00, $FF, $08, $FF, $30, $FF, $60, $FF, $C0, $FF, $20, $FF, $10, $FF, $08
    db $FF, $05, $FF, $35, $FF, $50, $FF, $48, $FF, $88, $FF, $04, $FF, $04, $FF, $02

GxMenu::                ; 担当TK：元の 0A:4C90（ld de,752C / call 40B4）から。5項目の窓は 7C に置き、7C の 40B4 の写しで描く（担当SK：6項目 GxMenu6）
    ld de, GxMenu6
    ld b, $7C
    ld hl, $40B4
    jp FARCALL
GxMenuCur::
    dw $0021, $0061, $00A1, $00E1, $0121, $0161, $FFFF
GxEnd0A::

; ======== バンク7C
SECTION "gx7c_head", ROMX[$4000], BANK[$7C]
    db $7C
    dw Nop7C            ; 00
    dw Main             ; 01（0A:4CFB から毎フレーム）

SECTION "gx7c", ROMX[$4460], BANK[$7C]
Nop7C:
    ret

Main:
    ld a, [C906]
    rst $00
    dw St0, St1, St2, St3, St4, St5

; ---- 0：どこの まもの
St0:
    call L_Restore
    call MenuBack
    ld hl, SrcStr
    call ToC180
    ld hl, $9610         ; タイル 61-6C（配合の一覧の名前と同じ所）
    ld de, $0C01
    call DrawC180
    ld de, SrcWin
    call L_DrawWin
    call L_CurReset
    ld hl, CSRC
    res 7, [hl]
    ld de, SrcCur
    ld a, [hl]
    call L_CurDraw
    call L_Flush
    ld a, M_SRC
    call ShowMsg
    ld a, 1
    ld [C906], a
    ret

; ---- 1：どこの を選ぶ
St1:
    ld a, [$C825]
    or a
    ret nz
    ld de, SrcCur
    ld hl, CSRC
    ld b, 3
    call L_CurMove
    ld a, [KEYS]
    bit 1, a
    jr nz, .back
    bit 0, a
    ret z
    ld a, $59
    call SFX
    ld a, [CSRC]
    and $7F
    ld [SRC], a
    call BuildList
    ld a, [CNT]
    or a
    jr z, .empty
    xor a
    ld [CLST], a
    ld [PAGE], a
    ld [MSGK], a
    ld a, 2
    ld [C906], a
    ret
.empty
    ld a, M_EMPTY
    jp ShowMsg
.back                   ; じいさんの窓へ（配合の一覧で B と同じ）
    ld hl, $0001
    call L_Msg
    xor a
    ld [C906], a
    ld a, 1
    ld [C905], a
    ret

; ---- 2：一覧を描く
St2:
    call L_Restore
    call MenuBack
    ld de, ListWin
    call L_DrawWin
    call DrawPage
    call DrawSide
    call L_CurReset
    ld de, ListCur
    ld b, 4
    ld a, [CNT]
    ld c, a
    ld hl, CLST
    res 7, [hl]
    call L_PageDraw
    call L_Flush
    ld a, [MSGK]
    or a
    ld a, M_LIST
    jr z, .m
    ld a, M_DONE
.m
    call ShowMsg
    ld a, 3
    ld [C906], a
    ret

; ---- 3：一覧で選ぶ（0A:4F3C と同じ）
St3:
    ld a, [$C825]
    or a
    ret nz
    ld de, ListCur
    ld hl, CLST
    ld a, [CNT]
    ld c, a
    ld b, 4
    inc hl
    ld a, [hl-]
    push af
    ld a, [hl]
    push af
    call L_PageMove
    pop af
    ld hl, CLST
    and $7F
    ld b, a
    ld a, [hl]
    and $7F
    cp b
    jr z, .same
    call DrawSide
    call L_Flush
.same
    pop af
    ld hl, PAGE
    cp [hl]
    jr z, .keys
    call DrawPage
    call DrawSide
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jr z, .a
    xor a
    ld [C906], a        ; どこの へ戻る
    ret
.a
    bit 0, a
    ret z
    ld a, $59
    call SFX
    call CurIdx
    ld [PICK], a
    ld a, 4
    ld [C906], a
    ret

; ---- 4：オス／メス の窓
St4:
    ld hl, SexStr
    call ToC180
    ld hl, $97B0         ; タイル 7B-7E
    ld de, $0401
    call DrawC180
    ld de, SexWin
    call L_DrawWin
    call L_CurReset
    ld a, [PICK]
    call GetInfo
    ld a, [GXBUF+8]
    and 1
    ld [CSEX], a
    ld de, SexCur
    call L_CurDraw
    call L_Flush
    ld a, M_SEX
    call ShowMsg
    ld a, 5
    ld [C906], a
    ret

; ---- 5：オス／メス を選ぶ
St5:
    ld a, [$C825]
    or a
    ret nz
    ld de, SexCur
    ld hl, CSEX
    ld b, 2
    call L_CurMove
    ld a, [KEYS]
    bit 1, a
    jr nz, .back
    bit 0, a
    ret z
    ld a, $59
    call SFX
    ld a, [CSEX]
    and 1
    ld b, a
    ld a, [PICK]
    call SetSex
    ld a, 1
    jr .go
.back
    xor a
.go
    ld [MSGK], a
    ld a, 2
    ld [C906], a
    ret

; ---------------------------------------------------------------
MenuBack:               ; じいさんの窓・おかね・文の窓（0A:4C72）
    ld b, $0A
    ld hl, $4C72
    jp FARCALL

ShowMsg:                ; A = 文の番号（このバンクの MsgList）
    ld [$C823], a
    xor a
    ld [$C822], a
    ld de, MsgGroups
    jp MSGSTART

ToC180:                 ; HL の文字列（F0 まで）を C180 へ
    ld de, $C180
.c
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .c
    ret

DrawC180:               ; HL=VRAM、DE=幅・行
    ld a, 2
    ld [$C822], a
    xor a
    ld [$C823], a
    jp L_Str

CurIdx:                 ; A = 一覧のカーソルの記録の番号
    ld a, [PAGE]
    add a, a
    add a, a
    ld b, a
    ld a, [CLST]
    and $7F
    add a, b
    ld hl, LIST
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    ret

; 一覧を作る（LIST、数は CNT）
BuildList:
    ld hl, LIST
    ld bc, 20
    ld a, $FF
    call MEMSET
    ld de, LIST
    ld a, [SRC]
    or a
    jr nz, .scan
    ld hl, $CA8D        ; てもち：CA8D＝数、そのあとに記録の番号（ならびの順）
    ld a, [hl+]
    or a
    jr z, .done
    cp 4
    jr c, .pn
    ld a, 3
.pn
    ld b, a
.pl
    ld a, [hl+]
    cp 20
    jr nc, .pnext
    push hl
    push bc
    push de
    ld c, a
    call IsEggW
    ld a, c
    pop de
    pop bc
    pop hl
    jr nz, .pnext
    ld [de], a
    inc de
.pnext
    dec b
    jr nz, .pl
    jr .done
.scan
    ld c, 0
.sl
    push bc
    push de
    call Ok
    pop de
    pop bc
    jr nz, .snext
    ld a, c
    ld [de], a
    inc de
.snext
    inc c
    ld a, c
    cp 20
    jr c, .sl
.done
    ld a, e
    sub LOW(LIST)
    ld [CNT], a
    ret

IsEggW:                 ; C=番号（WRAM）→ Z ならタマゴでない
    ld a, c
    ld hl, $CAC1 + $63
    call RECIDX
    ld a, [hl]
    or a
    ret

Ok:                     ; C=番号 → Z なら一覧に入れる
    ld a, [SRC]
    cp 2
    jr z, .sleep
    ld a, c             ; ぼくじょう：+00=1 かつ タマゴでない
    ld hl, $CAC1
    call RECIDX
    ld a, [hl]
    cp 1
    ret nz
    jr IsEggW
.sleep                  ; とうみん：使いはじめていて +00≠0 かつ +63=0（12:55A8 と同じ）
    ld a, [$CA41]
    bit 7, a
    jr z, .no
    ld a, c
    ld hl, $B124
    call RECIDX
    call SRAMRD
    or a
    jr z, .no
    ld de, $63
    add hl, de
    call SRAMRD
    or a
    ret
.no
    or 1
    ret

; A=記録の番号 → GXBUF：名前8・性別(+0B)・レベル(+4B)
GetInfo:
    ld c, a
    ld a, [SRC]
    cp 2
    jr z, .s
    ld a, c
    ld hl, $CAC1 + $01
    call RECIDX
    ld de, GXBUF
    ld b, 8
.cp
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .cp
    ld a, c
    ld hl, $CAC1 + $0B
    call RECIDX
    ld a, [hl]
    ld [GXBUF+8], a
    ld a, c
    ld hl, $CAC1 + $4B
    call RECIDX
    ld a, [hl]
    ld [GXBUF+9], a
    ret
.s
    push bc
    ld a, c
    ld hl, $B124 + $01
    call RECIDX
    ld de, GXBUF
    ld bc, 8
    di
    call SRAMCP
    ei
    pop bc
    ld a, c
    ld hl, $B124 + $0B
    call RECIDX
    call SRAMRD
    ld [GXBUF+8], a
    ld a, c
    ld hl, $B124 + $4B
    call RECIDX
    call SRAMRD
    ld [GXBUF+9], a
    ret

; A=記録の番号、B=0 オス／1 メス → +0B の bit0
SetSex:
    ld c, a
    ld a, [SRC]
    cp 2
    jr z, .s
    ld a, c
    ld hl, $CAC1 + $0B
    call RECIDX
    ld a, [hl]
    and $FE
    or b
    ld [hl], a
    ret
.s
    ld a, c
    ld hl, $B124 + $0B
    call RECIDX
    di
    ld a, $0A
    ld [$0100], a
    ld a, [hl]
    and $FE
    or b
    ld [hl], a
    xor a
    ld [$0100], a
    ei
    call CKSUM          ; DE = チェックサム（67:03。A002〜BFC7）
    di
    ld a, $0A
    ld [$0100], a
    ld hl, $A000
    ld a, e
    ld [hl+], a
    ld [hl], d
    xor a
    ld [$0100], a
    ei
    ret

; 一覧の4行（名前はタイル 61-70）
DrawPage:
    ld a, [PAGE]
    add a, a
    add a, a
    ld e, a
    ld d, 0
    ld hl, LIST
    add hl, de
    ld de, $9610
    ld b, 4
.r
    push bc
    push hl
    push de
    ld a, [hl]
    cp $FF
    jr z, .blank
    call GetInfo
    pop hl
    push hl
    ld de, GXBUF
    call L_Name
    jr .n
.blank
    pop hl
    push hl
    ld b, $20
.bl
    ld a, $FF
    call $1E8C
    xor a
    call $1E8C
    dec b
    jr nz, .bl
.n
    pop hl
    ld de, $0040
    add hl, de
    ld d, h
    ld e, l
    pop hl
    inc hl
    pop bc
    dec b
    jr nz, .r
    ret

; 右下の窓：L レベル・名前（タイル 71-74）・♂♀（75）
DrawSide:
    ld de, SideWin
    call L_DrawWin
    call CurIdx
    call GetInfo
    ld hl, $9710
    ld de, GXBUF
    call L_Name
    ld a, [GXBUF+8]
    and 1
    add a, $A7
    ld hl, $9750
    call L_Char
    ld hl, $012A
    call L_Buf
    ld a, $DE
    ld [hl+], a
    ld a, [GXBUF+9]
    ld b, 0
.t
    cp 10
    jr c, .o
    sub 10
    inc b
    jr .t
.o
    ld c, a
    ld a, b
    or a
    jr z, .one
    add a, $F0
    ld [hl+], a
.one
    ld a, c
    add a, $F0
    ld [hl], a
    ret

; ---- 窓
GxMenu6:                ; 担当SK：6項目（はいごうする／つくれる／ふかさせる／せいべつ／いくせい／やめる、13行・9列）
                        ; 「いくせい」は い(D5)・く(AE)・せ(90)・い(D5)（担当V2：く・べ は GxTiles が AE・AF に写す）
    dw $0000
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $D4, $D5, $8A, $8B, $8C, $8D, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $95, $AE, $93, $8D, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $8E, $8F, $97, $90, $8D, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $90, $D5, $AF, $95, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $D5, $AE, $90, $D5, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $40, $41, $42, $E0, $E0, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9

SrcWin:                 ; 行6・列9、「せいべつ」の右に出す（担当TK：窓が5項目・11行になったので 行4・列6 から移した）
    dw $00C9
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $61, $62, $63, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $64, $65, $66, $67, $68, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $69, $6A, $6B, $6C, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
SrcCur:
    dw $00EA, $012A, $016A, $FFFF

ListWin:                ; 0A:7574 と同じ（だれを）
    dw $0040
    db $FA, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $92, $93, $94, $E0, $FF, $D8
    db $EC, $EB, $EB, $EB, $EB, $EB, $ED, $D8
    db $FE, $E0, $61, $62, $63, $64, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $65, $66, $67, $68, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $69, $6A, $6B, $6C, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $6D, $6E, $6F, $70, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $FD, $D9
ListCur:                ; 0A:4FD0 と同じ（はじめはページの数字の場所）
    dw $0185, $00A1, $00E1, $0121, $0161, $FFFF

SideWin:                ; 0A:7628 と同じ形（名前を1つ右へ。3行目は空ける）
    dw $0109
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $E0, $E0, $E0, $71, $72, $73, $74, $75, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9

SexWin:                 ; 行3・列9
    dw $0069
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $7B, $7C, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $7D, $7E, $E0, $E0, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
SexCur:
    dw $008A, $00CA, $FFFF

SrcStr:  STR_SRC
SexStr:  STR_OSUMESU

MsgGroups:
    dw MsgList
MsgList:
    dw MsgSrc, MsgList2, MsgEmpty, MsgSex, MsgDone
MsgSrc:   MSG_SRC
MsgList2: MSG_LIST
MsgEmpty: MSG_EMPTY
MsgSex:   MSG_SEX
MsgDone:  MSG_DONE
GxEnd7C::
