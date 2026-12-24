; 担当SC：戦闘のコマンドの窓に「なかま」（6つ目の項目、行16列13）。
;   なかま で A → 敵をえらぶ（←→↑↓ で次の敵、A で決める、B で取り消し）。えらんだ敵には 6A がハートの印を出す。
;   勝ったときの「仲間になるか」の判定（54:55BB）の頭で、DD61（最後に倒した敵）を えらんだ敵に替える。
;   替えるのは：えらんだ敵が倒された（DD1B の bit0 が 1 で FF でない、かつ HP=0。逃げた敵は DD1B=FF）、
;   その場所の敵の番号（DA03+2*(k-4)）がえらんだときと同じ（呼ばれた別の敵ではない）、通信対戦でない、
;   その敵が仲間にできる（なりにくさ<7。せってい「かならず なかま」なら 7 でも、種類 D7〜DC でなければ）とき。
;   ほかは元のまま（最後に倒した敵）。判定のしかた（確率・肉・かならず なかま）は変えない。
; 呼び出し：50:7E00 CmdCursor（70_fastanim.asm）→ 73:01、54 NkPre（D8_join.asm）→ 73:02。
; WRAM（戦闘の始まりに 68:00 ModeBattle が 0 にする）

DEF SCIDL  EQU $DE85    ; えらんだ敵の番号（下）
DEF SCPICK EQU $DE87    ; 0 以外＝敵をえらんでいる間（いまのカーソルの敵 4〜6）
DEF SCIDH  EQU $DE8E    ; えらんだ敵の番号（上）
DEF SCSEL  EQU $DE92    ; えらんだ敵（戦う番号 4〜6、0＝なし）
DEF SCBLINK EQU $DE9C   ; えらんでいる間の点滅の数え

DEF AUTO   EQU $DE93    ; 担当H のオート
DEF wStat  EQU $DD1B    ; 0=いる
DEF wHP    EQU $DBA3
DEF wRank  EQU $DB85
DEF wSpec  EQU $DC3C
DEF wCand  EQU $DD61
DEF wLink  EQU $C86C
DEF S_WALK EQU $BFF6    ; bit2 かならず なかま（担当NK）

SECTION "SC73", ROMX[$4000], BANK[$73]
    db $73
    dw Nothing          ; 73:00
    dw CmdCore          ; 73:01 コマンドをえらぶ間の毎フレーム（50:7E00 から）
    dw Apply            ; 73:02 勝ったときの判定の前（54 NkPre から）

Nothing:
    ret

; ---------------------------------------------------------------
; 73:01：前の 50:7E00 CmdCursor の中身（担当H）に「なかま」（番号5）を足したもの。カーソルを描くのは 50 側
CmdCore:
    ld a, [$C500 + 13*32 + 19]   ; 窓の右上の角があれば描いてある
    cp $FB
    jr z, .drawn
    ld hl, $6802
    rst $10
.drawn
    ld a, [SCPICK]
    or a
    jp nz, PickInput
    ld hl, $C8DA
    res 7, [hl]
    ld a, [$C847]
    ld c, a
    ld a, [hl]
    and $0F
    ld b, a
    bit 6, c            ; 上
    jr nz, .ud
    bit 7, c            ; 下
    jr z, .lr
.ud
    ld a, b
    xor 1               ; 0↔1 2↔3 4↔5
    jr .store
.lr
    bit 4, c            ; 右
    jr z, .left
    ld de, RightTbl
    jr .tbl
.left
    bit 5, c            ; 左
    jr z, .moved
    ld de, LeftTbl
.tbl
    ld a, b
    cp 6
    jr c, .tok
    xor a
.tok
    add e
    ld e, a
    ld a, 0
    adc d
    ld d, a
    ld a, [de]
.store
    ld [hl], a
    xor a
    ld [$D9FB], a       ; カーソルの点滅を最初から
.moved
    ld a, [$C846]
    bit 0, a
    ret z
    ld a, [hl]
    and $0F
    cp 5
    jr z, .nakama
    cp 4
    jr nz, .notauto
    ld a, 2
    ld [AUTO], a        ; オート（このターンから）
    xor a
    ld [hl], a          ; たたかう として進める
.notauto
    set 7, [hl]
    ld hl, $6803
    rst $10             ; コマンドの窓を離れるので右側を消す
    ret
.nakama
    call PickStart
EatA:
    ld hl, $C846        ; この A・B は 50:5136 に渡さない（コマンドの窓に残る）
    res 0, [hl]
    res 1, [hl]
    ret

;               0  1  2  3  4  5
RightTbl: db    2, 3, 4, 5, 0, 1
LeftTbl:  db    4, 5, 0, 1, 2, 3

; なかま で A：えらべる敵がいれば、えらぶ間に入る（前にえらんだ敵がまだいればそこから）
PickStart:
    ld a, [SCSEL]
    or a
    jr z, .first
    ld b, a
    call EligAlive
    ld a, b
    jr c, .set
.first
    ld a, 6
    ld e, 1
    call FindNext
    ret nc              ; えらべる敵がいない（通信対戦・仲間にできない敵だけ）：何もしない
.set
    ld [SCPICK], a
    xor a
    ld [SCBLINK], a
    ld hl, $C8DA
    set 7, [hl]         ; コマンドのカーソルは止めて出す
    ld a, $59
    jp $1EFF            ; 決めたときの音

; えらぶ間の毎フレーム：A 決める、B 取り消し（えらんでいない状態に）、←→↑↓ 次・前の敵
PickInput:
    ld hl, SCBLINK
    inc [hl]
    ld a, [$C846]
    bit 0, a
    jr nz, .ok
    bit 1, a
    jr nz, .cancel
    ld a, [$C847]
    and $90             ; 右・下
    ld e, 1
    jr nz, .mv
    ld a, [$C847]
    and $60             ; 左・上
    jr z, EatA
    ld e, $FF
.mv
    ld a, [SCPICK]
    call FindNext
    jr nc, EatA
    ld [SCPICK], a
    xor a
    ld [SCBLINK], a
    jr EatA
.ok
    ld a, [SCPICK]
    ld [SCSEL], a
    call IdPtr
    ld a, [hl+]
    ld [SCIDL], a
    ld a, [hl]
    ld [SCIDH], a
    jr .end
.cancel
    xor a
    ld [SCSEL], a
.end
    xor a
    ld [SCPICK], a
    ld hl, $C8DA
    res 7, [hl]
    xor a
    ld [$D9FB], a
    ld a, $59
    call $1EFF
    jp EatA

; A=いまの番号（4〜6）、E=+1/-1 → 次の えらべる敵。見つかれば carry、A=番号
FindNext:
    ld d, 3
.l
    add e
    cp 4
    jr nc, .lo
    ld a, 6
.lo
    cp 7
    jr c, .hi
    ld a, 4
.hi
    ld b, a
    push de
    call EligAlive
    pop de
    ld a, b
    ret c
    dec d
    jr nz, .l
    and a
    ret

; B=番号（4〜6）：いる敵で仲間にできるなら carry。B は壊さない
EligAlive:
    ld a, b
    ld hl, wStat
    call AddHL
    ld a, [hl]
    and a
    ret nz              ; いない（nc）
    ; ↓ そのまま JoinOK

; B=番号（4〜6）：仲間にできる相手なら carry（元の 54:55BB と担当NK の NkRate と同じ決まり）。B は壊さない
JoinOK:
    ld a, [wLink]
    and a
    ret nz
    ld a, b
    and 3
    ld hl, wRank
    call AddHL
    ld a, [hl]
    cp 7
    ret c               ; 7 より小さい：仲間になれる
    ld hl, S_WALK       ; かならず なかま（7 でも）
    call $24BD
    and 4
    ret z               ; しない（nc）
    ld a, b
    ld hl, wSpec
    call AddHL
    ld a, [hl]
    cp $D7
    ret c
    cp $DD
    ccf
    ret                 ; D7〜DC は nc

AddHL:
    add l
    ld l, a
    ret nc
    inc h
    ret

; A=番号（4〜6）→ HL=DA03+2*(番号-4)（その場所の敵の番号）
IdPtr:
    sub 4
    add a, a
    add $03
    ld l, a
    ld h, $DA
    ret

; ---------------------------------------------------------------
; 73:02：勝ったときの「仲間になるか」の判定の前（54:55BB の call $16A3 のあと）
Apply:
    ld a, [SCSEL]
    or a
    ret z
    ld b, a
    xor a
    ld [SCSEL], a       ; 1回かぎり
    ld [SCPICK], a
    ld a, [wCand]
    or a
    ret z               ; 倒した敵がいない
    inc a
    ret z               ; FF＝調べない
    ld a, b
    ld hl, wStat
    call AddHL
    ld a, [hl]
    cp $FF
    ret z               ; FF＝逃げた・いなくなった（倒された敵は bit0。52:6F0E）
    and 1
    ret z               ; 倒されていない
    ld a, b
    add a, a
    ld hl, wHP
    call AddHL
    ld a, [hl+]
    or [hl]
    ret nz              ; HP が残っている＝逃げた・いなくなった
    ld a, b
    call IdPtr
    ld a, [SCIDL]
    cp [hl]
    ret nz              ; ほかの敵に入れ替わった
    inc hl
    ld a, [SCIDH]
    cp [hl]
    ret nz
    call JoinOK
    ret nc
    ld a, b
    ld [wCand], a
    ret
