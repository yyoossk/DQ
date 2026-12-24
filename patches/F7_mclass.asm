; 担当BT：格闘場の Mクラス（Sクラスを かちぬいたあと、受付のクラスの窓に3ページ目「Mクラス」）
;  クラスの番号 D9CE = $0A（元のゲームは 0〜7 が G〜S、8・9 は物語の大会で使う）。
;  ・クラスの窓（バンク09、受付のサブプログラム C905=3）：左右でページ（0 G〜D／1 C〜S は CAB4≧4／2 M は CAB4≧8）。
;    M のページは1行だけ（ほかの行は空白）。文字の表・代金の表を 12 こに広げた（MyLetters・MyFees）。
;  ・相手：敵 206〜20E（14:7EB3〜 の敵の表の続き、F7_mclass.py が書く）。04:5D5B と 50:4927（相手を決める所）で D9CE=$0A なら 78:03。
;  ・台本（F7_mclass.py）：0F:61FC（試合の場面）・0F:636C（3試合めの前）・0D:4284（かちぬいたあとの受付）で D9CE=$0A を分ける。
;  ・ごほうび：かちぬいたあとの文 0A23（62 の MyMessage が 78:02 を呼んで DC41 に作る）。道具を1つ（16 の表から）、
;    持ち物がいっぱいなら あずかりじょへ。SRAM BFEE bit0 = Mクラスで優勝した（前の版のセーブは 0）。

INCLUDE "F7_data.inc"           ; F7_mclass.py が作る：PrizeTab（16）、PrizeNames（道具の名前、F0 で終わる）

DEF SRAMFLAG EQU $BFEE
DEF MCLASS   EQU $0A
DEF MBUF     EQU $DC41
DEF hROM     EQU $4000

; ============================================================ バンク78
SECTION "BT78", ROMX[$4000], BANK[$78]
    db $78
    dw Nothing          ; 78:00
    dw Nothing          ; 78:01
    dw Prize            ; 78:02 メッセージ 0A23 を出す前（62 の MyMessage から）：ごほうびを渡して DC41 に文を作る
    dw SetFoes          ; 78:03 Mクラスの相手（DA02-DA08）と 相手のマスターの絵（D7CA/D7CB）

Nothing:
    ret

; ---- 相手：g = D9CD（0〜2）→ 敵 206+3g〜208+3g
SetFoes:
    ld a, [$D9CD]
    cp 3
    jr c, .ok
    ld a, 2
.ok
    ld c, a
    add a, a
    add c               ; 3g
    add LOW(FOE0)
    ld l, a
    ld h, HIGH(FOE0)    ; FOE0 = $206（下位 $06 + 3g は 1バイトに収まる）
    ld de, $DA03
    ld b, 3
.l
    ld a, l
    ld [de], a
    inc de
    ld a, h
    ld [de], a
    inc de
    inc hl
    dec b
    jr nz, .l
    ld a, 2
    ld [$DA02], a
    ; 相手のマスターの絵：Sクラス（7*3+g）と同じ
    ld a, c
    add a, a
    ld e, a
    ld d, 0
    ld hl, SMaster
    add hl, de
    ld a, [hl+]
    ld [$D7CA], a
    ld a, [hl]
    ld [$D7CB], a
    ret

; ---- ごほうび
Prize:
    ; 道具を選ぶ（乱数 00:16A3 → C899）
    call $16A3
    ld a, [$C899]
    and 15
    ld e, a
    ld d, 0
    ld hl, PrizeTab
    add hl, de
    ld a, [hl]
    push af             ; 選んだ道具
    ; 持ち物へ（6B:02 AddOne：E=道具 → D=0 できた／FF いっぱい）
    ld e, a
    ld hl, $6B02
    rst $10
    pop af
    push af
    ld e, a
    ld a, d
    and a
    ld c, 0             ; c = 0 持ち物／1 あずかりじょ／2 どちらも いっぱい
    jr z, .got
    ; あずかりじょ CA65-CA8C の空き（00 か FF。01:7E00 と同じ見方）
    ld hl, $CA65
    ld b, $28
.az
    ld a, [hl]
    and a
    jr z, .azput
    cp $FF
    jr z, .azput
    inc hl
    dec b
    jr nz, .az
    ld c, 2
    jr .got
.azput
    ld [hl], e
    ld c, 1
.got
    push bc
    ; 優勝の記録（SRAM BFEE bit0）。はじめての優勝かを b に
    ld hl, SRAMFLAG
    call $24BD
    ld b, a
    or 1
    ld hl, SRAMFLAG
    call $24CD
    ld a, b
    pop bc
    ld b, a             ; b bit0 = 前から優勝していた
    ; 文を作る
    ld de, MBUF
    ld hl, sWin
    call Copy
    bit 0, b
    jr nz, .notfirst
    ld hl, sFirst
    call Copy
.notfirst
    ld hl, sPrize1
    call Copy
    ; 道具の名前
    pop af
    push af
    call ItemName       ; hl = 名前
    call Copy
    ld hl, sPrize2
    call Copy
    ld a, c
    and a
    jr z, .end
    ld hl, sToAz
    dec a
    jr z, .c2
    ld hl, sNoRoom
.c2
    call Copy
.end
    pop af
    ld a, $F7
    ld [de], a
    inc de
    ld a, $F0
    ld [de], a
    ret

; hl の文字列（F0 まで）を de へ（F0 は写さない）
Copy:
.l
    ld a, [hl+]
    cp $F0
    ret z
    ld [de], a
    inc de
    jr .l

; a = 道具 → hl = PrizeNames の中のその名前（表は PrizeTab の道具だけ：[道具, 名前…, F0] の並び、FF で終わり）
ItemName:
    push bc
    ld b, a
    ld hl, PrizeNames
.l
    ld a, [hl+]
    cp $FF
    jr z, .none
    cp b
    jr z, .found
.skip
    ld a, [hl+]
    cp $F0
    jr nz, .skip
    jr .l
.none
    ld hl, sNone
.found
    pop bc
    ret

SMaster:                ; 04:5E22 の Sクラス（7*3+g）の3つ
    dw $000B, $000A, $0014

; ============================================================ バンク09（受付のクラスの窓）
SECTION "BT09", ROMX[$7E40], BANK[$09]
; 5C23 の call 5C2B → しるしを 12 こに（8 = M：優勝していれば ★、9〜11 は空白）
MkMark::
    call $5C2B
    ld hl, SRAMFLAG
    call $24BD
    and 1
    ld a, $90
    jr z, .n
    ld a, $AC
.n
    ld [$C0D8+8], a
    ld a, $90
    ld [$C0D8+9], a
    ld [$C0D8+10], a
    ld [$C0D8+11], a
    ret

; 5D41 の call 42DF（上下）→ 左右でページを変えてから
MyNav::
    push bc
    push de
    push hl
    ld a, [$C847]
    and $30             ; bit4 右・bit5 左
    jr z, .nolr
    ld c, a
    ; 行けるページの数：1（CAB4<4）、2（CAB4<8）、3
    ld a, [$CAB4]
    ld b, 1
    cp 4
    jr c, .gotn
    inc b
    cp 8
    jr c, .gotn
    inc b
.gotn
    ld a, b
    cp 2
    jr c, .nolr         ; 1ページだけなら そのまま
    ld a, [$C8E3]
    bit 4, c
    jr z, .left
    inc a
    cp b
    jr c, .set
    xor a
    jr .set
.left
    and a
    jr nz, .dec
    ld a, b
.dec
    dec a
.set
    ld [$C8E3], a
    xor a
    ld [$C8E2], a
.nolr
    pop hl
    pop de
    pop bc
    ld a, [$C8E3]
    cp 2
    jr nz, .go
    ld b, 1             ; M のページは1行
.go
    jp $42DF

; 5C6B・5D4E の call 5CE3（代金を描く）→ M のページの空き行を空白に／ほかのページでは元の行に戻す
MyFee::
    ; 行 5・7・9・11 を元の形に（しるし 84+r・文字 80+r・クラス・G）
    ld hl, $C500 + 5*32 + 1
    ld b, 0
.r
    push hl
    ld a, $84
    add b
    ld [hl+], a         ; 列1 しるし
    ld a, $E0
    ld [hl+], a         ; 列2
    ld a, $80
    add b
    ld [hl+], a         ; 列3 文字
    ld a, $90
    ld [hl+], a
    ld a, $91
    ld [hl+], a
    ld a, $9C
    ld [hl+], a         ; 列4〜6 クラス
    ld a, $E0
    ld c, 6
.e
    ld [hl+], a         ; 列7〜12
    dec c
    jr nz, .e
    ld a, $DD
    ld [hl], a          ; 列13 G
    pop hl
    ld de, 64
    add hl, de
    inc b
    ld a, b
    cp 4
    jr c, .r
    call $5CE3          ; 代金
    ld a, [$C8E3]
    cp 2
    jr nz, PageNo
    ; M のページ：行 7・9・11 は空白
    ld hl, $C500 + 7*32 + 1
    ld b, 3
.r2
    push hl
    ld a, $E0
    ld c, 13
.e2
    ld [hl+], a
    dec c
    jr nz, .e2
    pop hl
    ld de, 64
    add hl, de
    dec b
    jr nz, .r2
    ; fallthrough

; 下の線（行12）の列9〜11 に「ページ／ページの数」（2ページ以上のとき。元の線 EE を書きかえる。列12 は元のゲームが 44ED で書く所なので使わない）
PageNo:
    ld a, [$CAB4]
    ld b, 1
    cp 4
    jr c, .n
    inc b
    cp 8
    jr c, .n
    inc b
.n
    ld hl, $C500 + 12*32 + 9
    ld a, b
    cp 2
    jr c, .line
    ld a, [$C8E3]
    add $F1             ; 数字のタイル F0〜F9
    ld [hl+], a
    ld a, $E5           ; ／
    ld [hl+], a
    ld a, b
    add $F0
    ld [hl], a
    ret
.line
    ld a, $EE
    ld [hl+], a
    ld [hl+], a
    ld [hl], a
    ret

; 5D4B〜5D53（ページが変わったとき：call 5C9A / call 5CE3 / call 40FA）→ 窓の中を いったん空白にしてから描き直す
; （元の順だと 文字のタイルが先に変わり、40FA が地図を1バイトずつ書く間、前のページの行と新しい文字がまざって見えた）
MyRedraw::
    ld hl, $C500 + 5*32 + 1
    ld b, 7
.r
    push hl
    ld a, $E0
    ld c, 13
.e
    ld [hl+], a
    dec c
    jr nz, .e
    pop hl
    ld de, 32
    add hl, de
    dec b
    jr nz, .r
    ld b, 5
    ld c, 7
    call Xfer           ; 行5〜11 を空白に（見える所）
    call $5C9A          ; 文字・しるしのタイル（空白の間に）
    call MyFee          ; C500 に新しいページ
    ld b, 5
    ld c, 8
    jp Xfer             ; 行5〜12

; C500 の 行 b から c 行ぶん（列1〜13）を BG の地図へ（40FA と同じ場所の決め方）
Xfer:
    push bc
    ; de = C500 + b*32 + 1
    ld l, b
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    push hl
    ld de, $C501
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ; hl = (C909/C90A) + b*32、h は 98〜9B に回す
    ld a, [$C909]
    add l
    ld l, a
    ld a, [$C90A]
    adc h
    and $03
    or $98
    ld h, a
    pop bc
.row
    push hl
    push de
    ld b, 13
.col
    ; 列を1つ進める（40FA と同じく 行の中で回る）
    ld a, l
    and $E0
    push af
    ld a, l
    inc a
    and $1F
    ld l, a
    pop af
    or l
    ld l, a
    ld a, [de]
    call $1E80
    inc de
    dec b
    jr nz, .col
    pop de
    pop hl
    push bc
    ld bc, 32
    add hl, bc
    ld a, h
    and $03
    or $98
    ld h, a
    ld a, e
    add 32
    ld e, a
    jr nc, .nc
    inc d
.nc
    pop bc
    dec c
    jr nz, .row
    ret

; 5E9C の ld (D9CE),a → 8（Mのページの1行め）は $0A に
MySetCls::
    cp 8
    jr nz, .n
    ld a, MCLASS
.n
    ld [$D9CE], a
    ret

MyLetters::             ; G F E D C B A S M（9〜11 は空白）
    db $10, $0F, $0E, $0D, $0C, $0B, $0A, $1C, $16, $90, $90, $90
MyFees::                ; 代金（G〜S は元のまま、M、空き行は 0）
    dw 0, 10, 50, 100, 500, 1000, 5000, 10000, MFEE, 0, 0, 0

; ============================================================ バンク04（台本の 格闘場の相手）
SECTION "BT04", ROMX[$7E00], BANK[$04]
Foes04::                ; 04:5D5B から（ld a,(D9CE) の代わり）
    ld a, [$D9CE]
    cp MCLASS
    jp nz, $5D5E
    ld hl, $7803
    rst $10
    jp $5DD6

; ============================================================ バンク50（戦闘の中の 次の相手）
SECTION "BT50", ROMX[$7E50], BANK[$50]
Foes50::                ; 50:4927 から
    ld a, [$D9CE]
    cp MCLASS
    jp nz, $492A
    ld hl, $7803
    rst $10
    jp $497A
