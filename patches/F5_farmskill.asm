; 担当FS：牧場のモンスターも、レベルが上がったら特技を覚える（バンク74 全体）
; 元のゲーム：戦闘のあと（50 の状態 0B = 50:453E）、手持ちのレベルアップは 状態 0C（50:460F → 51:0C。文を出し、06:05 で特技を覚え、
;   8つをこえたら「わすれる」を選ぶ）、それ以外（牧場）の子は 50:4585 で 13:02（能力の上がり方）→ 51:0D（レベル+1・能力）と
;   静かに上がるだけで、特技は覚えなかった。手持ちが上がれる間は牧場の子は上がらない（453E が手持ちを先に見る）。
; ここ：
;   74:01 FarmLv（50:4585 から。元の 13:02 → 51:0D はここで呼ぶ）：牧場の子（記録+00=1、タマゴ +63=0）なら、手持ちと同じ
;     06:05（覚える特技の判定）を FF が返るまで繰り返し、手持ちと同じく C0D8 の並び（40バイト、元の 8 つ＋FF）に入れる
;     （FFD9=1 は FFDA の特技を置きかえ、0/2 は空きへ）。
;     ・詰めて 8つまでなら 記録+29〜+30 に書き、13:02 → 51:0D（文は出さない。元のゲームも牧場の子のレベルアップは静か）。
;     ・8つをこえたら 13:02 だけ呼び、C180＝名前、C1A0＝新しい特技の名前にして、D9EC を 0C（手持ちのレベルアップの流れ）へ。
;       51:0C の 00（窓の準備）のあと 01 になった所で 74:02 が 0A（数えて「わすれる」）へ飛ばし、0A が出す文 0B04 を
;       このバンクの文 MsgFarm（「ぼくじょうの ○○は △△を おぼえた！」＋0B04 と同じ文）に替える。
;       あとは手持ちと同じ（わすれる特技を選ぶ／新しい特技を選べば あきらめる）。終わりの 10（51:5AE6）が 記録+29 に書き、
;       51:5B32（レベル+1・能力。51:0D と同じ）を呼んで D9EC を 0B に戻す → 次の子を見る。
;   74:02 BtlLv（50:4615 の 51:0C 呼び出しから）：D9F4=1 で CAC0 の記録+00=1（牧場）なら D9F4=0A にしてから 51:0C、文を MsgFarm に。手持ちはそのまま。
DEF CAC0 EQU $CAC0
DEF BUF  EQU $C0D8      ; 40 バイト（手持ちの特技を覚える流れ 51:5734〜5B1D と同じ所）
DEF BUFE EQU $C100
DEF STATE EQU $D9EC
DEF SUBST   EQU $D9F4
DEF NAMEBUF EQU $C180
DEF SKBUF EQU $C1A0

SECTION "FS74", ROMX[$4000], BANK[$74]
    db $74
    dw Nothing          ; 74:00
    dw FarmLv           ; 74:01 50:4585 から
    dw BtlLv            ; 74:02 50:4615 から
Nothing:
    ret

BtlLv:
    ld a, [SUBST]
    cp 1
    jr nz, .orig
    ld a, [CAC0]
    ld hl, $CAC1
    call $260A
    ld a, [hl]
    cp 1                ; 牧場の子（74:01 が送ってきた）
    jr nz, .orig
    ld a, $0A           ; 51:57E5（数えて 9 以上なら 0B へ。窓の用意と文 0B04）
    ld [SUBST], a
    ld hl, $510C
    rst $10
    ld a, [SUBST]
    cp $0B
    ret nz
    xor a               ; 0B04 の代わりに牧場の子の文（このバンクの表から）
    ld [$C822], a
    ld [$C823], a
    ld de, MsgGroups
    jp $0568
.orig
    ld hl, $510C
    rst $10
    ret

MsgGroups:
    dw MsgList
MsgList:
    dw MsgFarm
; 「ぼくじょうの ○○は／△△を おぼえた！」「しかし ○○は これいじょう／とくぎを おぼえられない！」「どの とくぎを わすれますか？」
; （手持ちの 0B02 の後半と 0B04 に合わせた。○○＝C180 名前、△△＝C1A0 特技）
MsgFarm:
    db $ED, $42, $8D, $2B, $2F, $8D, $4D, $26, $3D, $90, $F9, $00, $3E, $F1
    db $F9, $20, $54, $90, $28, $42, $8D, $27, $33, $99, $FA, $F7, $F2
    db $ED, $2F, $29, $2F, $90, $F9, $00, $3E, $90, $2D, $51, $25, $2F, $8D, $4D, $26, $F1
    db $38, $2B, $2A, $8D, $54, $90, $28, $42, $8D, $27, $4E, $51, $39, $25, $99, $FA, $F7, $F2
    db $ED, $38, $8D, $3D, $90, $38, $2B, $2A, $8D, $54, $90, $53, $30, $51, $43, $30, $29, $98, $FA, $F7, $F0

FarmLv:
    call Learn
    jr c, .ask
    ld hl, $1302        ; 能力の上がり方
    rst $10
    ld hl, $510D        ; レベル+1・能力
    rst $10
    ret
.ask
    ld hl, $1302
    rst $10
    ld hl, STATE        ; 0B → 0C（51:0C の「わすれる」へ）
    inc [hl]
    xor a
    ld [SUBST], a
    ret

; 牧場の子なら特技を覚える。8つをこえたら CY=1（記録は書かず、C0D8 に 9つ以上、C180/C1A0 を用意）
Learn:
    ld a, [CAC0]
    ld hl, $CAC1
    call $260A          ; HL = 記録
    ld a, [hl]
    cp 1                ; 牧場
    jr nz, .no
    push hl
    ld de, $63
    add hl, de
    ld a, [hl]
    pop hl
    or a                ; タマゴ
    jr z, .ok
.no
    and a
    ret
.ok
    push hl             ; [sp] = 記録
    ld hl, BUF
    ld b, 40
    ld a, $FF
.fill
    ld [hl+], a
    dec b
    jr nz, .fill
    pop hl
    push hl
    ld de, $29
    add hl, de
    ld de, BUF
    ld b, 8
.copy
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copy
.loop
    ld hl, $0605        ; 覚える特技 → FFD8（FF=なし）・FFD9・FFDA
    rst $10
    ldh a, [$FFD8]
    cp $FF
    jr z, .done
    ld c, $FF
    ldh a, [$FFD9]
    cp 1
    jr nz, .put
    ldh a, [$FFDA]      ; 置きかえる元の特技
    ld c, a
.put
    ld hl, BUF
    ld b, 40
.srch
    ld a, [hl]
    cp c
    jr z, .wr
    inc hl
    dec b
    jr nz, .srch
    jr .loop
.wr
    ldh a, [$FFD8]
    ld [hl], a
    jr .loop
.done
    ; 詰める（51:580B と同じ）。C = 数
    ld hl, BUF
    ld de, BUF
    ld bc, 40 << 8
.pack
    ld a, [hl+]
    cp $FF
    jr z, .pn
    ld [de], a
    inc de
    inc c
.pn
    dec b
    jr nz, .pack
.pf
    ld a, e
    cp LOW(BUFE)
    jr z, .pd
    ld a, $FF
    ld [de], a
    inc de
    jr .pf
.pd
    pop hl              ; 記録
    ld a, c
    cp 9
    jr nc, .full
    ld de, $29
    add hl, de
    ld de, BUF
    ld b, 8
.wb
    ld a, [de]
    ld [hl+], a
    inc de
    dec b
    jr nz, .wb
    and a
    ret
.full
    ; C1A0 = 最後に入った特技（BUF[C-1]）の名前（手持ちの 51:576C と同じ呼び方）
    push hl
    ld a, c
    dec a
    ld e, a
    ld d, 0
    ld hl, BUF
    add hl, de
    ld l, [hl]
    ld h, $06
    ld de, SKBUF
    call $0D67
    pop hl
    ; C180 = 名前（手持ちの 51:5600 と同じ）
    inc hl              ; 記録+01
    ld d, h
    ld e, l
    ld hl, NAMEBUF
    call $106C
    scf
    ret
