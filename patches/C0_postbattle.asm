; 担当N：戦闘のあとの回復(28)・牧場にも同じ経験値(30)・他国マスターに会いやすく(32)
;        経験値の倍率(34)・扉の中の敵と出会う頻度(35)
; 設定 SRAM BFF2: bit0=回復 bit1=牧場経験値 bit2=マスター bit3-4=経験値倍率(0=1倍 1=2倍 2=3倍。担当XP：bit7 と合わせて 3=5倍 4=10倍) bit5-6=出会う頻度(0=ふつう 1=少なめ 2=出ない 3=多め：担当EH)
DEF FLAGS EQU $BFF2
DEF Random EQU $16A3
DEF Div24 EQU $21ED          ; E:HL / A -> E:HL
DEF hRand EQU $C899

SECTION "N", ROMX[$4000], BANK[$6D]
    db $6D
    dw Dummy        ; 00
    dw FarmExp      ; 01 50:443C から
    dw PostBattle   ; 02 50:465D から
    dw MasterRandom ; 03 16:628A から
    dw MasterCond   ; 04 16:627E から
    dw ExpMul       ; 05 50:439E から
    dw EncCheck     ; 06 16:6F05 から
    dw EncDiv       ; 07 16:6F73 から
    dw GoldMul      ; 08 01:5B95 から（扉の宝箱のお金）
    dw AddGold      ; 09 00:27E9（所持金に足す）から
    dw MastLose     ; 0A 50:4769（他国マスターに負けて全員倒れたとき）から（担当MH）
Dummy:
    ret

; 設定を読む（割り込みの許可は変えない）
ReadFlags:
    ld a, $0A
    ld [$0000], a
    ld a, [FLAGS]
    push af
    xor a
    ld [$0000], a
    pop af
    ret

DEF Mul24 EQU $21B5          ; BC*A -> E:HL
ReadFlags2:                  ; BFF4（FLAG_GOLDMUL bit0-1）
    ld a, $0A
    ld [$0000], a
    ld a, [$BFF4]
    push af
    xor a
    ld [$0000], a
    pop af
    ret
ReadFlags3:                  ; BFF5（FLAG_AUTOBANK bit0）
    ld a, $0A
    ld [$0000], a
    ld a, [$BFF5]
    push af
    xor a
    ld [$0000], a
    pop af
    ret

; ---- 30 牧場にも経験値 ----------------------------------
; 元: FFDB-DD = DD23-25 / 16 。オンなら FFDB-DD = FFD8-DA（手持ち1匹ぶんと同じ）
FarmExp:
    call ReadFlags
    bit 1, a
    jr z, .orig
    ldh a, [$FFD8]
    ldh [$FFDB], a
    ldh a, [$FFD9]
    ldh [$FFDC], a
    ldh a, [$FFDA]
    ldh [$FFDD], a
    ret
.orig
    ld a, [$DD23]
    ld l, a
    ld a, [$DD24]
    ld h, a
    ld a, [$DD25]
    ld e, a
    ld a, $10
    call Div24
    ld a, l
    ldh [$FFDB], a
    ld a, h
    ldh [$FFDC], a
    ld a, e
    ldh [$FFDD], a
    ret

; ---- 28 戦闘のあとに回復 -----------------------------------
; 50:465D（戦闘を終える状態 0E。経験値・レベルアップの処理はこれより前に終わっている）から。
; 設定がオンで、勝ったとき（DB55=0。逃げたときは DB55≠0）、手持ちの HP・MP を最大まで回復する
; （レベルアップで上がった新しい最大まで）。担当EH：倒れた子（+4A bit7、HP 0）も生き返らせて全回復する。
; 状態（+4A：毒 bit2・呪い bit0・倒れた bit7）は 0 に（担当IN）。
; 手持ちが1匹も生きていなければ（全滅）何もしない（勝ったときは必ず1匹は生きている。全滅の分かれ道 52:4A8E が先）
PostBattle:
    ld hl, $0106          ; 元の処理
    rst $10
    ld a, [$DB55]
    or a
    ret nz                ; 逃げた・負けた
    call ReadFlags
    bit 0, a
    ret z
    ; 生きている手持ちがいるか（担当EH）
    ld hl, $CAC1
    ld b, 20
.alive
    ld a, [hl]
    cp 2                  ; 手持ち
    jr nz, .anext
    push hl
    ld de, $4A
    add hl, de
    bit 7, [hl]
    jr nz, .adead
    ld de, $50-$4A
    add hl, de
    ld a, [hl+]
    or [hl]
    jr nz, .found         ; HP≠0 の子がいる
.adead
    pop hl
.anext
    ld de, $95
    add hl, de
    dec b
    jr nz, .alive
    ret                   ; 全滅
.found
    pop hl
; 手持ち（記録+00=2）全員の 状態(+4A)=0・HP←最大・MP←最大（倒れた子も）
HealParty:
    ld hl, $CAC1
    ld b, 20
.loop
    push bc
    push hl
    ld a, [hl]
    cp 2                  ; 手持ち
    jr nz, .next
    ld de, $4A
    add hl, de
    xor a
    ld [hl], a            ; 状態異常（毒 bit2・呪い bit0）も倒れた bit7 も消す
    ld de, $50-$4A
    add hl, de            ; HL = +50 HP
    call HealOne          ; HP（+50 今 / +52 最大）
    inc hl
    inc hl
    inc hl
    inc hl                ; +54 MP
    call HealOne
.next
    pop hl
    pop bc
    ld de, $95
    add hl, de
    dec b
    jr nz, .loop
    ret

; ---- 担当MH：他国マスターに負けたとき ----------------------------
; 50:4769 から（元の 50:4743〜：他国マスターの戦闘 DA09=2 で負け DB55=1、手持ちが全員倒れているとき、
; 元は 1ぴきめ（CA8E）だけ HP=1・状態=0 にして生き返らせる）。このあと 0F:6D3A の負けの台本（担当MS）へ進む。
; せってい「せんとうのあと かいふく」（BFF2 bit0）が する なら、手持ち全員を勝ったときと同じに全回復する。
; しない なら元のまま。ほかの戦闘の負け（全滅）は 50:4794 の元の処理で、ここは通らない
MastLose:
    call ReadFlags
    bit 0, a
    jr nz, HealParty
    ld a, [$CA8E]
    ld hl, $CB11          ; +50 HP
    call $260A
    ld [hl], $01
    inc hl
    ld [hl], $00
    ld a, [$CA8E]
    ld hl, $CB0B          ; +4A 状態
    call $260A
    ld [hl], $00
    ret

; HL=今の値(2バイト), HL+2=最大。今の値を最大にする。HL は変えない
HealOne:
    push hl
    inc hl
    inc hl
    ld a, [hl+]
    ld d, [hl]            ; D:A = 最大
    pop hl
    ld [hl+], a
    ld [hl], d
    dec hl
    ret

; ---- 32 他国マスター --------------------------------------
; ふつうのフロア：表の値(C938)より乱数が小さければ出る。オンなら表の値を3倍
MasterRandom:
    call Random
    ld a, [$C938]
    ld hl, MasterTable
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld c, [hl]            ; C = しきい値
    ld a, c               ; 担当MS：「かならず」なら、しきい値が 0（元から出ない扉：たびだち など）でなければ必ず出る
    and a
    jr z, .nf
    call MastAlways
    ret nz
.nf
    call ReadFlags
    bit 2, a
    jr z, .cmp
    ld a, c
    add c
    jr c, .max
    add c
    jr nc, .set
.max
    ld a, $FF
.set
    ld c, a
.cmp
    ld b, 0
    ld a, [hRand]
    cp c
    ret nc
    inc b                 ; B=1 で出る
    ret

; 条件を満たしたとき：元は 1/2、オンなら必ず
MasterCond:
    call Random
    call MastAlways       ; 担当MS
    ret nz
    ld b, 1
    call ReadFlags
    bit 2, a
    ret nz
    ld a, [hRand]
    bit 0, a
    ret z                 ; bit0=0 で出る（元と同じ）
    ld b, 0
    ret

; 担当MS：せってい「たこくマスター」が かならず（SRAM BFF3 bit0）なら NZ・B=1。でなければ Z（B は そのまま）
MastAlways:
    ld a, $0A
    ld [$0000], a
    ld a, [$BFF3]
    push af
    xor a
    ld [$0000], a
    pop af
    and 1
    ret z
    ld b, 1
    ret

; ---- 34 経験値の倍率 ---------------------------------------
; DD23-25（この戦闘の経験値の合計、3バイト）を 倍率 倍にする（上限 9,999,999）。戻り B=1 なら経験値 0
; 担当XP：倍率の値 = BFF2 bit3-4 + bit7×4（0=1 1=2 2=3 3=5 4=10ばい。5〜7 は 1ばい）。担当XH：5＝はんぶん（0.5ばい）、6・7 は 1ばい。
;   4バイト目まで数えて足すので、24ビットを超えても小さくならずに上限で止まる
ExpMul:
    call ReadFlags
    ld b, a
    rrca
    rrca
    rrca
    and 3
    bit 7, b
    jr z, .lo
    or 4
.lo
    cp 5                  ; 担当XH：5＝はんぶん（0.5ばい）
    jr z, .half
    ld e, a
    ld d, 0
    ld hl, ExpMulTab
    add hl, de
    ld a, [hl]            ; 足す回数（倍率-1）
    or a
    jr z, .check
    ld b, a
    ld a, [$DD23]
    ld l, a
    ld a, [$DD24]
    ld h, a
    ld a, [$DD25]
    ld c, a
    ld d, 0               ; D:C:HL = 元（4バイト）
.add
    ld a, [$DD23]
    add l
    ld l, a
    ld a, [$DD24]
    adc h
    ld h, a
    ld a, [$DD25]
    adc c
    ld c, a
    jr nc, .nc
    inc d
.nc
    dec b
    jr nz, .add
    ld a, d
    or a
    jr nz, .cap
    ; 上限 9,999,999
    ld a, l
    sub $7F
    ld a, h
    sbc $96
    ld a, c
    sbc $98
    jr c, .store
.cap
    ld hl, $967F
    ld c, $98
.store
    ld a, l
    ld [$DD23], a
    ld a, h
    ld [$DD24], a
    ld a, c
    ld [$DD25], a
.check
    ld b, 0
    ld hl, $DD23
    ld a, [hl+]
    or [hl]
    inc hl
    or [hl]
    ret nz
    inc b
    ret
.half                     ; 担当XH：DD23-25 を半分に（切り捨て。元が1なら1のまま＝元が1以上なら最低1）
    ld hl, $DD23
    ld a, [hl+]
    dec a
    or [hl]
    inc hl
    or [hl]
    jr z, .check          ; 元がちょうど1
    srl [hl]              ; HL = DD25
    dec hl
    rr [hl]
    dec hl
    rr [hl]
    jr .check
ExpMulTab:                ; 担当XP：値 0〜7 → 足す回数（5 は担当XH の .half が先に見る）
    db 0, 1, 2, 4, 9, 0, 0, 0

; ---- 35 扉の中で敵と出会う頻度 ------------------------------
; 元の 16:6F05-6F10 の判定（C8EB の bit2/5/6）＋「出ない」。B=1 なら何もしない
EncCheck:
    ld b, 1
    ld a, [$C8EB]
    and $64
    ret nz
    call ReadFlags
    swap a
    rrca
    and 3
    cp 2
    ret z
    ld b, 0
    ret

; 16:6F73 から。E = 表の値（掛ける数）、BC = 元の値（呼んだ側がスタックに積んだまま：SP+6）
; 元：E:HL = BC*A → /64 → DE。少なめなら /128。戻り DE（呼んだ側が CA39-CA3A から引き、借りが出たら敵と出会う）
; おおめ（担当EH2）：1歩の減りを ふつう の3.5倍にする（測ると 戦闘から次の戦闘までの歩数が ふつう の約3分の1）。ただし戦闘のあと ENC_GRACE 歩までは出会わない。
;   その歩数は CA3A の bit5-7 に数える（CA39-CA3A の残りは 16:6E14 が 1100〜5000＝$1388 以下で入れ直すので
;   bit5-7 は使っていない。入れ直すと 0 に戻る）。おおめ のときは CA39-CA3A を ここで書き、DE=0（出会わない）か
;   DE=$FFFF（出会う。残りは $F388 以下なので必ず借りが出る）を返す。
;   ふつう・すくなめ のときは、残っている bit5-7 を DE に足して消す（おおめ から切り替えても前と同じ数え方になる）
DEF ENC_GRACE EQU 4
EncDiv:
    ld hl, sp+6
    ld c, [hl]
    inc hl
    ld b, [hl]
    ld a, e
    call Mul24            ; E:HL = BC*A
    push hl
    push de
    call ReadFlags
    swap a
    rrca
    and 3
    pop de
    pop hl
    cp 1
    ld a, $80             ; すくなめ：/128
    jr z, .div
    ld a, $40             ; ふつう・おおめ：/64（元のまま）
.div
    call Div24            ; HL = 1歩の減り d
    call ReadFlags
    swap a
    rrca
    and 3
    cp 3
    jr z, .oome
    ld a, [$CA3A]         ; ふつう・すくなめ：DE = d + おおめ の歩数のビット
    and $E0
    add h
    ld d, a
    ld e, l
    ret
.oome
    ld d, h
    ld e, l
    add hl, hl
    add hl, de            ; HL = 3d
    srl d
    rr e
    add hl, de            ; HL = 3.5d（ふつう の 3.5倍の速さで減る）
    ld a, [$CA39]
    ld e, a
    ld a, [$CA3A]
    ld d, a               ; DE = いまの値（bit13-15 = 戦闘のあとの歩数）
    and $E0
    cp $E0
    jr z, .sat
    add $20
.sat
    ld b, a               ; B = 歩数+1（7 で止める）<<5
    ld a, d
    and $1F
    ld c, a               ; C:E = 残り
    ld a, e
    sub l
    ld l, a
    ld a, c
    sbc h
    jr c, .under
    or b
    ld h, a               ; HL = 歩数 | 残り-減り
    jr .store
.under
    ld a, b
    cp ENC_GRACE << 5
    jr nc, .enc           ; 戦闘のあと ENC_GRACE 歩 歩いた：出会う
    ld h, b               ; まだ：残り 0 のまま歩数だけ進める
    ld l, 0
.store
    ld a, l
    ld [$CA39], a
    ld a, h
    ld [$CA3A], a
    ld de, 0
    ret
.enc
    ld de, $FFFF
    ret

; ---- 36 お金の倍率（元のゲームは戦闘ではお金が入らないので、扉の宝箱のお金に掛ける）----
; 01:5B95 から。D791-D792 を 2/3倍（上限 65535）して、元の ld a,(D791) / ldh (FFD5),a をする
GoldMul:
    call ReadFlags2
    and 3
    jr z, .done
    cp 3
    jr z, .done
    ld b, a
    ld a, [$D791]
    ld e, a
    ld a, [$D792]
    ld d, a               ; DE = 元
    ld h, d
    ld l, e
.add
    add hl, de
    jr c, .max
    dec b
    jr nz, .add
    jr .st
.max
    ld hl, $FFFF
.st
    ld a, l
    ld [$D791], a
    ld a, h
    ld [$D792], a
.done
    ld a, [$D791]
    ldh [$FFD5], a
    ret

; ---- 60 お金を自動で預ける ----------------------------------
; 00:27E9（お金を足す共通の処理）の代わり。入口：DE = 足す額の下16ビット、上の1バイトはスタック SP+6（push de の E）
; 呼ぶ所：01:5BBE 扉の宝箱・04:6349 台本（人からもらう・ごほうび）・09:4EA4 うる・09:58E4 預かり所から引き出す
; オンなら、手に入れた額をそのまま預かり所 CA4E（上限 999999）へ入れ、手持ち CA4B は増やさない。
; 上限をこえた分だけ手持ちへ（上限 99999、元の 00:2892）。うる・引き出すは元のとおり手持ちへ。
; 扉の宝箱で預けたときは、文 0215「○Gを てにいれた。」を 0271（＋「あずかりじょに おくった。」、C0_postbattle.py が足す）にする
AddGold:
    ld hl, sp+6
    ld c, [hl]            ; C:D:E = 足す額
    ld hl, sp+8           ; 27E9 を呼んだ所への戻り先
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    push hl
    ld hl, sp+5           ; rst $10 が積んだ af の A（呼んだ側のバンク）。push hl で2ずれている
    ld b, [hl]
    pop hl
    ld a, b
    cp $09
    jr nz, .chk
    ld a, l
    cp $E7
    jr nz, .sell
    ld a, h
    cp $58
    jr z, .orig           ; 09:58E7 引き出し
.sell
    ld a, l
    cp $A7
    jr nz, .chk
    ld a, h
    cp $4E
    jr z, .orig           ; 09:4EA7 うる
.chk
    push bc
    push de
    push hl
    call ReadFlags3
    pop hl
    pop de
    pop bc
    bit 0, a
    jr z, .orig
    ld a, [$CA4E]         ; 預かり金がもう上限なら手持ちへ
    cp $3F
    jr nz, .bank
    ld a, [$CA4F]
    cp $42
    jr nz, .bank
    ld a, [$CA50]
    cp $0F
    jr z, .orig
.bank
    push hl               ; 戻り先
    push bc               ; B = 呼んだ側のバンク
    ld hl, $CA4E          ; C:D:E += 預かり金
    ld a, [hl+]
    add e
    ld e, a
    ld a, [hl+]
    adc d
    ld d, a
    ld a, [hl]
    adc c
    ld c, a
    ld a, e               ; A:H:L = C:D:E - 999999
    sub $3F
    ld l, a
    ld a, d
    sbc $42
    ld h, a
    ld a, c
    sbc $0F
    jr c, .fit
    ld c, a               ; こえた分を手持ちへ
    ld d, h
    ld e, l
    ld hl, $CA4E
    ld a, $3F
    ld [hl+], a
    ld a, $42
    ld [hl+], a
    ld [hl], $0F
    ld hl, $CA4B
    call $2892
    jr .msg
.fit
    ld hl, $CA4E
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld [hl], c
.msg
    pop bc
    pop hl
    ld a, b
    cp $01
    ret nz
    ld a, h
    cp $5B
    ret nz
    ld a, l
    cp $C1
    ret nz                ; 01:5BC1 扉の宝箱
    ld a, $71
    ld [$C917], a
    ld a, $02
    ld [$C918], a
    ret
.orig
    ld hl, $CA4B
    jp $2892

MasterTable:
    ; ここに 16:7886 の表（64バイト）を apply で写す
    ds 64, 0
