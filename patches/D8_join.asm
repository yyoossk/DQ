; 担当NK：せってい「かならず なかま」（SRAM BFF6 bit2、1=する）
; 戦闘のあとの「仲間になるか」の判定（54:55BB、54:07）で、する のときは なりにくさ（DB85+k）を 0（かならず）にする。
; 通信対戦（C86C≠0）は元のまま。種類 D7〜DC（テリー？など）は元のまま（下の NOJOIN_LO/HI）。
DEF S_WALK  EQU $BFF6
DEF NKWATA  EQU $DE8F   ; 1＝この戦闘で わたぼう（敵 1DA）を かならず なかま の対象にした（214 の台本が二重に聞かないように）
DEF NOJOIN_LO EQU $D7
DEF NOJOIN_HI EQU $DD   ; この範囲（D7〜DC）は除く

SECTION "NK54", ROMX[$7C00], BANK[$54]
NkPre:                  ; 54:55BB の call $16A3 から
    call $16A3
    ld hl, $7302        ; 担当SC：戦闘のメニューで えらんだ敵がいれば DD61 をその敵に替える（73:02 Apply）
    rst $10
    xor a
    ld [NKWATA], a
    ret

NkRate:                 ; 54:55CF：HL=DB85+k。A=なりにくさ を DB4D に入れて cp 7 で戻る
    ld a, [hl]
    push af
    ld a, [$C86C]
    or a
    jr nz, .orig
    ld hl, S_WALK
    call $24BD
    bit 2, a
    jr z, .orig
    ld a, [$DD61]        ; 4〜6
    ld c, a
    add a, $3C
    ld l, a
    ld h, $DC
    ld a, [hl]           ; 種類
    cp NOJOIN_LO
    jr c, .force
    cp NOJOIN_HI
    jr c, .orig
.force
    ld a, c              ; 敵の番号 DA03+2*(k-4)
    add a, a
    add a, $FB
    ld l, a
    ld a, $D9
    adc a, 0
    ld h, a
    ld a, [hl+]
    cp $DA
    jr nz, .nw
    ld a, [hl]
    cp $01
    jr nz, .nw
    ld a, 1
    ld [NKWATA], a
.nw
    pop af
    xor a
    jr .st
.orig
    pop af
.st
    ld [$DB4D], a
    cp 7
    ret
