; 担当O：76 お城の中ですぐ移動（いどう）・66 SELECT で登録した道具をすぐ使う
; （担当MV：教会（地図51）は扉の中の特別な階（16:5CEC で入る）で、お城・町から歩いて行ける教会は無いので、いどう の行き先から外した）
; 組み立ては D0_quick.py（rgbds）。場所は LOCKS.md の「担当O」

DEF C846   EQU $C846   ; 押された瞬間のボタン（bit0 A,1 B,2 SELECT）
DEF C8DA   EQU $C8DA   ; メニューのカーソル（1 = どうぐ）
DEF C8DB   EQU $C8DB   ; どうぐの一覧のカーソル
DEF C8EB   EQU $C8EB
DEF C90D   EQU $C90D
DEF C90E   EQU $C90E
DEF C90F   EQU $C90F
DEF C914   EQU $C914
DEF C968   EQU $C968   ; 地図の番号
DEF C969   EQU $C969   ; 旅の扉の中なら 0 以外
DEF ITEMS  EQU $CA51   ; 持っている道具（20個、FF で終わり）

DEF IDST   EQU $DED0   ; いどう：えらんだ行き先
DEF QST    EQU $DED1   ; SELECT の道具：段階（1 メニューで「どうぐ」 2 一覧で選ぶ 3 「つかう」）
DEF QSK    EQU $DED2   ; QST xor $A5（電源を入れた直後のゴミで動かないように）
DEF QSLOT  EQU $DED3   ; 登録した道具が一覧の何番目か
DEF Tmp    EQU $DED4   ; 4バイト（作業用。+3 はいどうの名前の幅）
DEF S_REG  EQU $BFEF   ; SRAM：SELECT に登録した道具の番号（0 = なし）

DEF NDEST  EQU 8       ; いどうの行き先の数（担当MV：バザーを足し、扉の中の階だった きょうかい を外して8）
DEF VLIST  EQU $DED8   ; 担当MV：窓に出す行き先の番号（2行目から。8バイト、$FF で終わり。1行目はいつも おしろ）

; ---------------------------------------------------------------- バンク06：お城のフィールドの SELECT（元は何もしない。扉の中の地図などはそのまま）
SECTION "O_sel", ROMX[$7FE0], BANK[$06]
SelHook:                  ; 06:60DF から。A = 地図の番号（C968）
    cp $50
    jr c, .castle
    cp $5D
    jp c, $60E7           ; 元の SELECT の処理（50〜5C の地図）
.castle
    ld hl, $6E04          ; 登録した道具があれば、メニューを開いて「どうぐ」へ
    rst $10
    jp $611D              ; 元の続き（A ボタンの判定。メニューを開いたら C8EB で飛ばされる）

; ---------------------------------------------------------------- バンク07：メニューの毎フレーム（SELECT の道具を自動で選ぶ）
SECTION "O_menu", ROMX[$7FF0], BANK[$07]
MenuHook:
    ld hl, $6E02
    rst $10
    ld a, [C90D]
    ret

; ---------------------------------------------------------------- バンク6E
SECTION "O_6E", ROMX[$4000], BANK[$6E]
    db $6E
    dw Dummy           ; 00
    dw Warp            ; 01 E=行き先の番号
    dw QuickStep       ; 02 メニューの毎フレーム
    dw IdouRun         ; 03 いどうの窓（答えは C：0 なにもなし 1 やめる 2 決めた 3 画面を写してほしい）
    dw SelStart        ; 04 フィールドの SELECT → C=1 なら始めた
Dummy:
    ret

; ---- 行き先の表：地図、扉の表の4バイト目（下4ビット＝画面の区切り、bit7＝半マスずらす）、X、Y、名前
MACRO DEST
    db \1, \2, \3, \4
    dw \5
ENDM
Dests:
    DEST $00, $05, $04, $07, NmShiro    ; おしろ（王さま）
    DEST $09, $04, $04, $06, NmHoko     ; ほしふりの ほこら
    DEST $04, $04, $06, $04, NmBoku     ; ぼくじょう
    DEST $0F, $00, $05, $07, NmAzu      ; あずかりじょ
    DEST $03, $01, $02, $05, NmTobira   ; たびのとびら（担当MV：お城から歩いて入ったときの1かい＝地図3 の区切り1 (2,5)。前は扉の間＝区切り4 に着いていた）
    DEST $06, $01, $04, $07, NmKaku     ; かくとうじょう
    DEST $02, $00, $00, $03, NmBazar    ; バザー（担当MV：地図1 から歩いて入ったときと同じ 地図2 (0,3)＝x8,y56。左へ出ると地図1）
    DEST $12, $04, $05, $07, NmTosho    ; としょかん

; 着いたときの向き（FF8E：0 下 1 左 2 上 3 右、$FF＝そのまま）。歩いて入ったときと同じ向き（担当MV）
DestDir:
    db $FF, $FF, $FF, $FF, $01, $FF, $03, $FF

; 行ける条件（担当MV。元のゲームで歩いて行けるようになる時と同じ。攻略：じっぺ テリワンレトロ チャート01・02）
; 0 いつでも 1 旅の扉の間が開いた（旗 D99C bit7：王様にスラぼうをもらったあと）
; 2 たびだちのとびら クリア（旗 D99D bit7：城の外へ出られる）3 格闘場 Gクラス（CAB4≧1）4 Fクラス（CAB4≧2）
DestReq:
    db 0, 4, 0, 3, 1, 2, 3, 3

; A=行き先 → Z なら行ける
CanGo:
    ld e, a
    ld d, 0
    ld hl, DestReq
    add hl, de
    ld a, [hl]
    or a
    ret z
    dec a
    jr nz, .r2
    ld a, [$D99C]
    cpl
    and $80
    ret
.r2
    dec a
    jr nz, .r3
    ld a, [$D99D]
    cpl
    and $80
    ret
.r3
    ld b, 1
    dec a
    jr z, .cls
    ld b, 2
.cls
    ld a, [$CAB4]
    cp b
    jr c, .no
    xor a
    ret
.no
    or 1
    ret

; 窓に出す行き先の一覧 VLIST を作る → A=行の数
MakeList:
    ld hl, VLIST
    ld b, 8
    ld a, $FF
.clr
    ld [hl+], a
    dec b
    jr nz, .clr
    ld c, 1               ; 行き先の番号
    ld hl, VLIST
.lp
    ld a, c
    cp NDEST
    jr nc, .done
    push hl
    push bc
    call CanGo
    pop bc
    pop hl
    jr nz, .skip
    ld a, c
    ld [hl+], a
.skip
    inc c
    jr .lp
.done
    ; 行の数 = 1 + 入れた数
    ld a, l
    sub LOW(VLIST)
    inc a
    ret

; A=行 → A=行き先の番号
RowDest:
    or a
    ret z
    dec a
    ld e, a
    ld d, 0
    ld hl, VLIST
    add hl, de
    ld a, [hl]
    ret

; 行の数（VLIST から数える）→ A
RowCount:
    ld hl, VLIST
    ld b, 1
.lp
    ld a, [hl+]
    cp $FF
    jr z, .e
    inc b
    ld a, b
    cp NDEST
    jr c, .lp
.e
    ld a, b
    ret

; ---- 01 いどう：E=行き先
Warp:
    ld a, e
    cp NDEST
    ret nc
    push de
    ld d, 0
    ld hl, DestDir
    add hl, de
    ld a, [hl]
    pop de
    cp $FF
    jr z, .keepDir
    ldh [$FF8E], a
.keepDir
    ld a, e
    ld l, a
    ld h, 0
    add hl, hl
    ld d, h
    ld e, l
    add hl, hl
    add hl, de            ; *6
    ld de, Dests
    add hl, de
    ld a, [hl+]
    ld [$C96D], a         ; 行き先の地図
    xor a
    ld [$C96E], a
    ld a, [hl+]
    ld [Tmp], a           ; 区切りの番号（下4ビット）と半マス（bit7）
    ld a, [hl+]
    ld [Tmp+1], a         ; X
    ld a, [hl]
    ld [Tmp+2], a         ; Y
    ld a, [Tmp]
    and $0F
    add a, a
    ld e, a
    ld d, 0
    ld hl, $31B6          ; 区切りの左上（バンク0の表）
    add hl, de
    ld a, [Tmp+1]
    add a, [hl]
    call Mul16
    ld a, c
    ld [$C96F], a
    ld a, b
    ld [$C970], a
    inc hl
    ld a, [Tmp+2]
    add a, [hl]
    call Mul16
    ld a, [Tmp]
    bit 7, a
    jr z, .noHalf
    ld a, c
    add a, 8
    ld c, a
    ld a, b
    adc a, 0
    ld b, a
.noHalf
    ld a, c
    ld [$C971], a
    ld a, b
    ld [$C972], a
    ld a, 1
    ld [$C96C], a
    ; ここから元の 0B:4627〜 と同じ（BGM が変わるか見て、切り替えを始める）
    call $2A21
    jr z, .fade
    ld a, [C968]
    ld l, a
    ld a, [C969]
    ld h, a
    push hl
    ld a, [$C96D]
    ld [C968], a
    ld a, [$C96E]
    ld [C969], a
    call $2A21
    pop hl
    push af
    ld a, l
    ld [C968], a
    ld a, h
    ld [C969], a
    pop af
    jr nz, .fade
    ld hl, $0109
    rst $10
    ld hl, C8EB
    set 5, [hl]
    xor a
    ld [$C905], a
    ret
.fade
    ld a, $03
    call $1A5B
    ld hl, $C88F
    inc [hl]
    ld a, $51
    call $1EFF
    ret

; A → BC = A*16+8
Mul16:
    ld c, a
    ld b, 0
    sla c
    rl b
    sla c
    rl b
    sla c
    rl b
    sla c
    rl b
    ld a, c
    add a, 8
    ld c, a
    ld a, b
    adc a, 0
    ld b, a
    ret


; ---- 03 いどうの窓
IdouRun:
    ld a, [C90E]
    or a
    jp nz, IdouInput
    ; はじめ：画面を消して、窓の枠と行き先の名前を C500 に描く
    call MakeList
    ld [Tmp], a           ; 行の数（担当MV：まだ行けない所は出さない）
    ld hl, $C500
    ld bc, $0240
.clr
    ld a, $E0
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .clr
    ; 枠：行0〜NDEST+1、列0〜11
    ld hl, $C500
    ld a, $FA
    ld [hl+], a
    ld b, 10
    ld a, $EF
.top
    ld [hl+], a
    dec b
    jr nz, .top
    ld a, $FB
    ld [hl], a
    ld hl, $C500 + 32
    ld a, [Tmp]
    ld c, a
.side
    ld a, $FE
    ld [hl], a
    ld de, 11
    add hl, de
    ld a, $FF
    ld [hl], a
    ld de, 21
    add hl, de
    dec c
    jr nz, .side
    ld a, $FC
    ld [hl+], a
    ld b, 10
    ld a, $EE
.bot
    ld [hl+], a
    dec b
    jr nz, .bot
    ld a, $FD
    ld [hl], a
    ; 名前
    xor a
    ld [C90F], a
    ld [Tmp+1], a         ; k
.loop
    ld a, [Tmp]
    ld b, a
    ld a, [Tmp+1]
    cp b
    jr nc, .drawn
    call RowDest          ; 行 → 行き先の番号
    ld b, a
    ld e, a
    ld d, 0
    ld hl, DestTile
    add hl, de
    ld a, [hl]
    ld [Tmp+2], a         ; 先頭のタイル（DestTile）
    ld hl, DestWid
    add hl, de
    ld a, [hl]
    ld [Tmp+3], a         ; 幅
    ld a, [Tmp+2]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, $8000          ; タイル 81-AD（$8000 + 番号*16）
    add hl, de
    ld a, [Tmp+3]
    ld d, a
    call DrawStr          ; B=k
    ld a, [Tmp+1]
    inc a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl            ; *32
    ld de, $C500 + 2
    add hl, de
    ld a, [Tmp+3]
    ld b, a
    ld a, [Tmp+2]
.put
    ld [hl+], a
    inc a
    dec b
    jr nz, .put
    ld hl, Tmp+1
    inc [hl]
    jr .loop
.drawn
    ld hl, C90E
    inc [hl]
    ld c, 3
    ret

; カーソル（▶ = E8）を VRAM に直接描く：行 1+k、列1
DrawCur:
    ld c, 0
.lp
    ld a, [$C911]
    ld l, a
    ld a, [$C912]
    ld h, a
    ld a, c
    inc a
    swap a
    add a, a              ; *32（行は 8 まで）
    ld e, a
    ld d, 0
    jr nc, .nc
    inc d
.nc
    add hl, de
    inc hl
    ld a, [C90F]
    cp c
    ld a, $E0
    jr nz, .w
    ld a, $E8
.w
    call $1E80
    push bc
    call RowCount
    pop bc
    inc c
    cp c
    jr z, .end
    jr nc, .lp
.end
    ret

; 文字を VRAM のタイルに描く：HL=VRAM D=幅 B=行き先の番号
DrawStr:
    ; 元の文字描きの状態 C822-C839（表の番号・バンク C824・描く位置など24バイト）を
    ; スタックに保存して、描いたあと元に戻す（担当B2：これを戻さないと、あとで元のゲームが
    ; つよさ・どうぐの小窓などの文字を、ちがう表・ちがうバンクから読んで文字が化ける）
    push hl
    push de
    push bc
    add sp, -24
    ld hl, sp + 0
    ld d, h
    ld e, l
    ld hl, $C822
    ld c, 24
.save
    ld a, [hl+]
    ld [de], a
    inc de
    dec c
    jr nz, .save
    ld hl, sp + 24
    ld c, [hl]
    inc hl
    ld b, [hl]
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, l
    ld [$C827], a
    ld a, h
    ld [$C828], a
    ld a, 1
    ld [$C829], a
    ld a, d
    ld [$C82A], a
    xor a
    ld [$C822], a
    ld a, b
    ld [$C823], a
    ld de, StrGroups
    call $0568
    call $05BA
    ld hl, sp + 0
    ld d, h
    ld e, l
    ld hl, $C822
    ld c, 24
.rest
    ld a, [de]
    ld [hl+], a
    inc de
    dec c
    jr nz, .rest
    add sp, 24
    pop bc
    pop de
    pop hl
    ret


; いどうの入力 → A=0 なにもなし 1 やめる 2 決めた
IdouInput:
    call DrawCur
    ld a, [C846]
    bit 1, a
    jr z, .noB
    ld c, 1
    ret
.noB
    bit 0, a
    jr z, .noA
    ld a, $59
    call $1EFF
    ld a, [C90F]
    call RowDest
    ld [IDST], a
    ld c, 2
    ret
.noA
    ld b, a
    ld a, [C90F]
    bit 6, b
    jr z, .noU
    dec a
    jr .mv
.noU
    bit 7, b
    jr z, .none
    inc a
.mv
    ld [Tmp+2], a
    call RowCount
    ld b, a
    ld a, [Tmp+2]
    cp $FF
    jr nz, .a1
    ld a, b
    dec a
.a1
    cp b
    jr c, .a2
    xor a
.a2
    ld [C90F], a
    xor a
    ld [C914], a
.none
    ld c, 0
    ret

; ---- SRAM
SramRead:
    ld a, $0A
    ld [$0000], a
    ld a, [hl]
    push af
    xor a
    ld [$0000], a
    pop af
    ret

SramWrite:
    push af
    ld a, $0A
    ld [$0000], a
    pop af
    ld [hl], a
    xor a
    ld [$0000], a
    ret

; 登録した道具が一覧の何番目か → A（見つからなければ $FF）
FindReg:
    ld hl, S_REG
    call SramRead
    or a
    jr z, .none
    ld c, a
    ld hl, ITEMS
    ld b, 0
.lp
    ld a, [hl+]
    cp $FF
    jr z, .none
    cp c
    jr z, .found
    inc b
    ld a, b
    cp 20
    jr c, .lp
.none
    ld a, $FF
    ret
.found
    ld a, b
    ret

SetQ:
    ld [QST], a
    xor $A5
    ld [QSK], a
    ret

; ---- 04 お城のフィールドの SELECT：登録した道具があれば、メニューを開いて「どうぐ」から選ぶ
SelStart:
    ld a, [$D8D7]
    or a
    jr nz, .no
    ld a, [C8EB]
    or a
    jr nz, .no
    ld a, [$C850]
    or a
    jr nz, .no
    ld a, [$CA8D]
    or a
    jr z, .no
    call FindReg
    cp $FF
    jr z, .no
    ld [QSLOT], a
    ; 元の 06:6269 と同じやり方でメニューを開く
    ld hl, C8EB
    set 1, [hl]
    xor a
    ld [C90D], a
    ld [C90E], a
    ld [C90F], a
    ld [$C910], a
    ld a, $59
    call $1EFF
    ld a, 1
    call SetQ
    ld c, 1
    ret
.no
    ld c, 0
    ret

; ---- 02 メニューの毎フレーム：A ボタンを代わりに押して「どうぐ」→ 登録した道具 → 「つかう」まで進める
QuickStep:
    ; どうぐの一覧で START → 登録・解除（SELECT は元の「並べかえ」）
    ld a, [C90D]
    cp 3
    jr nz, .q
    ld a, [C8DA]
    and $7F
    cp 1
    jr nz, .q
    ld a, [C90E]
    cp 2
    jr nz, .q
    ld a, [C846]
    bit 3, a
    jr z, .q
    call Register
.q
    ld a, [QST]
    or a
    ret z
    ld a, [QSK]
    ld b, a
    ld a, [QST]
    xor b
    cp $A5
    jr nz, .stop
    ld a, [QST]
    cp 1
    jr z, .s1
    cp 2
    jr z, .s2
    cp 3
    jr z, .s3
.stop
    xor a
    jp SetQ
.s1                       ; メニューの入力を待って「どうぐ」で A
    ld a, [C90D]
    cp 2
    ret nz
    ld a, 1
    ld [C8DA], a
    ld a, $01
    ld [C846], a
    ld a, 2
    jp SetQ
.s2                       ; どうぐの一覧の入力を待って、登録した道具で A
    ld a, [C90D]
    cp 3
    jr nz, .stop
    ld a, [C90E]
    cp 2
    ret nz
    ld a, [QSLOT]
    ld [C8DB], a
    ld a, $01
    ld [C846], a
    ld a, 3
    jp SetQ
.s3                       ; 「どうする」で「つかう」を A
    ld a, [C90D]
    cp 3
    jr nz, .stop
    ld a, [C90E]
    cp 4
    ret nz
    ld a, $01
    ld [C846], a
    jr .stop

; ---- どうぐの一覧で START：カーソルの道具を登録（同じ道具ならやめる）
Register:
    ld a, [C8DB]
    and $1F
    ld e, a
    ld d, 0
    ld hl, ITEMS
    add hl, de
    ld a, [hl]
    cp $FF
    ret z
    ld c, a
    ld hl, S_REG
    call SramRead
    cp c
    jr nz, .set
    xor a                 ; 解除
    ld hl, S_REG
    call SramWrite
    ld a, $5C
    jp $1EFF
.set
    ld a, c
    ld hl, S_REG
    call SramWrite
    ld a, $59
    jp $1EFF

; ---- 文字列
; いどうの名前を描くタイル：メニューの元の文字（00-39。つよさ・どうぐの小窓などが使う）と重ならない
; 81-AD（メニュー中は使われず、メニューを閉じると地図の絵に戻る所）に、名前の長さだけ並べる（担当B2）
DestTile:                 ; 担当MV：バザーを足して 81-AB に（いどうの窓が出ている間だけ。メニューの窓は見えていない）
    db $81, $84, $8C, $91, $97, $9D, $A4, $A7
DestWid:
    db 3, 8, 5, 6, 6, 7, 3, 5
StrGroups:
    dw StrList
StrList:
    dw NmShiro, NmHoko, NmBoku, NmAzu, NmTobira, NmKaku, NmBazar, NmTosho
NmShiro:  db $28, $2F, $52, $F0                                         ; おしろ
NmHoko:   db $42, $2F, $40, $4F, $3D, $42, $2D, $4E, $F0                     ; ほしふりのほこら
NmBoku:   db $42, $8D, $2B, $2F, $8D, $4D, $26, $F0                          ; ぼくじょう
NmAzu:    db $24, $30, $8D, $29, $4F, $2F, $8D, $4D, $F0                     ; あずかりじょ
NmTobira: db $33, $3F, $8D, $3D, $38, $3F, $8D, $4E, $F0                     ; たびのとびら
NmKaku:   db $29, $2B, $38, $26, $2F, $8D, $4D, $26, $F0                     ; かくとうじょう
NmBazar:  db $75, $8D, $65, $8D, $9C, $F0                                  ; バザー（担当MV）
NmTosho:  db $38, $2F, $4D, $29, $55, $F0                                    ; としょかん
