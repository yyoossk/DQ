; 担当C：配合・お見合いまわり（バンク63 と、バンク0A・0D の空きの小さな飛び先）
; 63:01 配合の予告（担当HY：生まれる子だけを 1つの窓に。30_gen.inc）
; 63:02 お見合いの相手の名前（うつしみ のときは せんとうの まものの種族）
; 63:03 お見合いの相手づくり（うつしみ のときは せんとうの まものを写す）
; 63:04 お見合いで選んだ まものの チェック（E: 0=よい 1=レベル 2=せいべつ）
; 63:05 配合の前の「きろく」: いいえ のときはセーブしない（予告の文の作業場所も 0 に戻す）
; 63:06 ひみつの まものの予告のとき：親の特技と「きろく」の問いの文だけ作る
; 63:08 62) E=作りたい種族 → いまの手持ち・牧場で作れる親の組み合わせの文を MSG1 に作る（図鑑から呼ぶ用。F0 で終わる）
; 63:07 担当HA) 1ぴきめを選んだあと：あいての候補（C0D8〜、FF まで）と数（C8E9）を作る（元の 0A:50D9・510C の代わり）。
;       せってい「はいごうで だれとでも」が しない なら 1ぴきめと異性で Lv10 以上だけ、する なら全員
; 63:09 担当HY) D=1ぴきめ, E=あいて → 生まれる子（DA71・DA77）、E=限界レベル、D=しるし（bit0 NEW bit1 ひみつ）
; 63:0A 担当HY) 予告の窓の ←→（E=0 配合 0A:4D2C／E=1 お見合い 0A:4455 から毎フレーム）
; 63:0B 担当HY) お見合いの一覧で 生まれる子の窓（0A:4773 のあと）／63:0C お見合いの「きろく」の前に 予告の窓と文（0A:49C2）
; 63:0D 担当OM) うつしみの子どもの文 0A14〜0A16（20_azukari.asm の MyMessage から。E=番号の下2けた）
; 69：予告（6F9/70C）の文を WRAM MSG1 に、「きろく」（6FB）の文を MSG2 に その場で作る

DEF REC   EQU $CAC1   ; 1体目の先頭（1体 $95 バイト）
DEF RECIDX EQU $260A  ; A=番号, HL=欄 → HL=その番号の欄
DEF CLONE EQU $FF     ; C8F7/C8F8 が FFFF なら うつしみ

SECTION "bank63", ROMX[$4000], BANK[$63]
    db $63
    dw DoNothing, Limit, PartnerName, PartnerMake, PickCheck, MaybeSave, GenSecret, MateList, GenCombos, ChildOf, PvTick, OmiList, OmiPv, OmMsg

DoNothing:
    ret

; --- 63:01（0A:54CD から）：子の限界レベルを出して予告の窓と文を作る
Limit:
    call CalcLimit
    jp GenAll

IsClone:            ; Z = うつしみ
    ld a, [$C8F7]
    ld b, a
    ld a, [$C8F8]
    and b
    cp CLONE
    ret

; --- 63:02
PartnerName:
    call IsClone
    jr z, .c
    ld hl, $1400
    rst $10
    ret
.c
    ld a, [$CA8E]
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
    ld [$DA18], a
    ret

; --- 63:03
PartnerMake:
    call IsClone
    jr z, .c
    ld hl, $1402
    rst $10
    ret
.c
    ld a, [$CA8E]
    ld hl, REC
    call RECIDX
    ld de, REC + $15 * $95
    ld b, $95
.l
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .l
    ret

; --- 63:04
PickCheck:
    call AnyMate           ; 担当HA：だれとでも なら レベル・せいべつ を見ない
    jr nz, .good
    ld a, [$CAC0]
    ld hl, REC + $4B
    call RECIDX
    ld a, [hl]
    cp 10
    jr c, .low
    call IsClone
    jr nz, .good
    ld a, [$CA8E]
    ld hl, REC + $4B
    call RECIDX
    ld a, [hl]
    cp 10
    jr c, .low
    ld a, [$CA8E]
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    ld c, a
    ld a, [$CAC0]
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    xor c
    and 1
    jr z, .bad
.good
    ld e, 0
    ret
.low
    ld e, 1
    ret
.bad
    ld e, 2
    ret

; --- 63:05
MaybeSave:
    call ClearWork
    ld a, [$C8DF]
    cp $81
    ret z
    di
    call $24F7
    ei
    ret

; --- 担当HA：A = $20（NZ）なら せってい「はいごうで だれとでも」が する（SRAM BFF6 bit5）。HL・BC・DE は そのまま
AnyMate:
    push hl
    ld hl, $BFF6
    call $24BD
    pop hl
    and $20
    ret

; --- 63:07 担当HA：あいての候補。元の決まり（いる・タマゴでない・1ぴきめでない）に加えて、
; だれとでも しない なら 1ぴきめと せいべつが ちがい Lv10 以上（元の 0A:53B4〜5442 の断りと同じ決まり）
MateList:
    ld hl, $C0D8
    ld b, 20
    ld a, $FF
.f
    ld [hl+], a
    dec b
    jr nz, .f
    call AnyMate
    ld b, a                ; B = だれとでも
    ld de, $C0D8
    ld c, 0                ; C = 記録の番号
.l
    ld a, c
    ld hl, REC
    call RECIDX
    ld a, [hl]
    or a
    jr z, .n
    ld a, c
    ld hl, REC + $63
    call RECIDX
    ld a, [hl]
    or a
    jr nz, .n
    ld a, [$C8E8]
    cp c
    jr z, .n
    ld a, b
    or a
    jr nz, .y
    ld a, c
    ld hl, REC + $4B
    call RECIDX
    ld a, [hl]
    cp 10
    jr c, .n
    ld a, [$C8E8]
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    push af
    ld a, c
    ld hl, REC + $0B
    call RECIDX
    pop af
    xor [hl]
    and 1
    jr z, .n
.y
    ld a, c
    ld [de], a
    inc de
.n
    inc c
    ld a, c
    cp 20
    jr c, .l
    ld a, e
    sub LOW($C0D8)
    ld [$C8E9], a
    ret

; --- 63:0D 担当OM：うつしみの子ども（ほこらの右）。説明を最後まで聞いたかの印＝SRAM BFF6 bit6（1=聞いた。前の版のセーブは 0）
; 62 の MyMessage が 0A14〜0A16 を出す前に呼ぶ。文は MSG1（DC41）に作る（MsgList の 0A14〜0A16 は $DC41）
;   0A14：C83C ← 印（0/1）。文は空（台本の FF15 C83C 0001 で 2回目からの問いへ）
;   0A15：「また うつしみと／おみあい させてみる？」（2回目から。台本の FF3C で はい・いいえ）
;   0A16：説明の最後のページ（問い）「せんとうの まものの うつしみと／おみあい させてみる？」。
;         説明（067B の1・2ページ）を最後まで送ってここへ来たので、印を立ててから出す
DEF OMSEEN EQU $BFF6
DEF OMBIT  EQU 6
OmMsg:
    ld a, e
    cp $15
    ld hl, OmQ
    jr z, .copy
    ld b, a
    ld hl, OMSEEN
    call $24BD            ; A=[HL]（SRAM。HL・B はそのまま）
    ld c, a
    ld a, b
    cp $16
    jr z, .set
    xor a
    bit OMBIT, c
    jr z, .w
    inc a
.w
    ld [$C83C], a
    ld a, $F0
    ld [$DC41], a
    ret
.set
    ld a, c
    set OMBIT, a
    call $24CD            ; [HL]=A（SRAM）
    ld hl, OmQ3
.copy
    ld de, $DC41
.cp
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .cp
    ret
OmQ:    ; ＊「また うつしみと／　おみあい させてみる？（ほこらの子どもの声 EB）
    db $EB, $9F, $96, $43, $33, $90, $26, $35, $2F, $44, $38, $EF, $EE, $90, $90, $28, $44, $24, $25, $90, $2E, $31, $37, $44, $50, $98, $F0
OmQ3:   ; ＊「せんとうの まものの うつしみと／　おみあい させてみる？（元の 067B の最後のページ）
    db $EB, $9F, $96, $31, $55, $38, $26, $3D, $90, $43, $47, $3D, $3D, $90, $26, $35, $2F, $44, $38, $EF, $EE, $90, $90, $28, $44, $24, $25, $90, $2E, $31, $37, $44, $50, $98, $F0

INCLUDE "V2_blank.inc"
INCLUDE "30_gen.inc"

; ---------------- バンク0A の空き（飛び先）
SECTION "bank0a", ROMX[$7F00], BANK[$0A]
PickTramp::          ; 0A:48F7 から
    ld hl, $6304
    rst $10
    ld a, e
    or a
    jp z, $4912
    dec a
    jp z, $4905
    ld hl, $000A
    call $441F
    ld a, $10
    ld [$C906], a
    jp $493B

SecretTramp::        ; 0A:54DD から（ひみつの まものの予告）
    ld hl, $6306
    rst $10
    ld hl, $000A
    jp $54E7

FavAnswer::          ; 0A:5675 から：「きろく」の答え。おきにいりが いて いいえ なら やめる
    ld a, [$C8DF]
    cp $81
    jp nz, $567C
    ld a, [FAVF]
    or a
    jp nz, $565B
    jp $567C

MateTramp::          ; 担当HA：0A:50C8 から（call 50D9 / call 510C の代わり）。あいてが いなければ 断って 1ぴきめを選び直す
    ld hl, $6307
    rst $10
    ld a, [$C8E9]
    or a
    ret nz                 ; 元の 50CE「あいては どのこに」へ
    pop hl
    ld hl, $0A0F           ; 「はいごう できる あいてが ひとりも おらんようじゃ。」（20_azukari.asm の MsgList）
    call $0EC5
    ld a, $16              ; 元の レベルの断り（0A:508B）と同じく、文のあと 1ぴきめの一覧へ
    ld [$C906], a
    ret

AnyLv::              ; 担当HA：0A:5086 / 0A:53BD の ld a,(hl) / cp $0A の代わり。だれとでも なら NC（よい）
    ld a, [hl]
    cp 10
    ret nc
    call IsAny
    scf
    ret z
    and a
    ret

AnySex::             ; 担当HA：0A:5430 の and 1 / cp b の代わり（あとの jr nz がよい）。だれとでも なら NZ
    and 1
    cp b
    ret nz
IsAny:               ; NZ = だれとでも（A は壊れる。ほかは そのまま）
    push hl
    ld hl, $BFF6
    call $24BD
    pop hl
    bit 5, a
    ret

PvTick0A::           ; 担当HY：0A:4D2C（配合の状態の振り分け ld a,(C906)）から
    ld e, 0
PvTickGo:
    ld hl, $630A
    rst $10
    ld a, [$C906]
    ret
PvTickOm::           ; 担当HY：0A:4455（お見合いのサブプログラム5 の頭 ld a,(C905)）から毎フレーム
    ld e, 1
    ld hl, $630A
    rst $10
    ld a, [$C905]
    ret

OmiInfo::            ; 担当HY：0A:4773（お見合いの一覧の 選んでいる まものの窓）の頭から
    call .o
    ld hl, $630B
    rst $10
    ret
.o
    ld a, [$C8E3]
    jp $4776

OmiPvHook::          ; 担当HY：0A:49C2（お見合いの「きろく」の窓を描くところ call 4BC6）から
    call $4BC6
    ld hl, $630C
    rst $10
    ret

OmiYN::              ; 担当HY：お見合いの「きろく」の はい／いいえ（元 0A:6F11 と同じ形。ほかでも使う 6F11 は そのまま）を 行13 列14 に
    dw $01AE
    db $FA, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $D4, $E0, $D5, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $D5, $D5, $D6, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $FD, $D9

LimitTramp::         ; 0A:54CD から
    ld hl, $6301
    rst $10
    ld a, [$DA71]
    ld hl, $CA94
    call $2A4D
    jp $54D6

; ---------------- バンク0D の空き（スクリプト：1語=2バイト）
SECTION "bank0d", ROMX[$7F00], BANK[$0D]
Ev0New::             ; ほしふりのほこら ev0：お見合いから戻ったとき（D951=F2）／配合のあと（D951=F0）
    dw $FF15, $D951, $00F2, .ret
    dw $FF15, $D951, $00F0, .born
    dw $FF15, $D951, $00F1, .hatched
    dw $FF14, $5D2A
.hatched             ; ふかのあと（元の流れ。メニューの「あずかり→はいごう」は 担当AZ がほこらへ移さずに行うので、ここへは来ない）
    dw $FF14, $5DA2
.born                ; 54) 配合のあと：「ひとばん」を省いて すぐ ふか（担当FK：「ふか させるかの？」は元のとおり聞く）
    dw $FF50
    dw $FF0D, $0000, $FF90, $0000, $FF08
    dw $FF07
    dw $FF15, $D9E6, $0000, .nm
    dw $06FE         ; とつぜんへんい（元と同じ）
.nm
    dw $06FF         ; 担当FK：元と同じ「うまれたのは なんと ○のタマゴじゃ！／このまま ふか させるかの？」（はい・いいえ）
    dw $FF15, $C83C, $0000, .yes
    dw $FF14, $5D74  ; いいえ：元の 0D:5D74 へ（0701「ならば タマゴは ぼくじょうに…」→ 06F1「ほかに なにか…」→ じいさんの窓）
.yes
    dw $FF60, .nomoney  ; ふかの代金（12 で 0 にしてある）
    dw $FF04, $000E, $0000   ; 担当SX：オスか メスか を選ぶ（C8_sexsel.asm の Sub0E）
    dw $0705         ; 「さあ うまれるぞい！」
    dw $FF3A         ; ふか
    dw $FFFF
.nomoney
    dw $070E
    dw $FF12, $D951, $0000
    dw $FFFF
.ret
    dw $FF0D, $0000, $FF90, $0000
    dw $FF44
    dw $FF12, $D951, $0000
    dw $FF12, $C8F7, $0000   ; うつしみの印（C8F7/C8F8）を消す
    dw $FF12, $C8F8, $0000
    dw $FFFF

Ev6New::             ; ほこらの 子ども（もとの ひとことの あとに うつしみ お見合い）
    dw $0A14             ; 担当OM：C83C ← 説明を聞いた印（SRAM BFF6 bit6。63:0D）。文は空
    dw $FF15, $C83C, $0001, .again
    dw $FF01, $00F1, .a1
    dw $FF01, $0025, .a2
    dw $FF01, $0035, .a3
    dw $01C0
    dw $FF14, .offer
.a1
    dw $07F3
    dw $FF14, .offer
.a2
    dw $04BF
    dw $FF14, .offer
.a3
    dw $03B2
.offer
    dw $067B             ; 説明（1・2ページ。担当OM：最後のページの問いは 0A16 に分けた）
    dw $FF3C, $0A16      ; 担当OM：問い（説明を最後まで送ったので 63:0D が印を立ててから出す）
    dw $FF14, .go
.again                   ; 担当OM：2回目からは ひとこと・説明を省いて 問いだけ
    dw $FF3C, $0A15      ; 「また うつしみと おみあい させてみる？」はい・いいえ（答えは 説明の問いと同じく サブプログラム5 が C83C で見る）
.go
    dw $FF42, $FFFF, $0005
    dw $FF04, $0005, $0670
    dw $FF3C, $0670
    dw $FFFF

