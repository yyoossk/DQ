; 担当MA：バンク75 全体
;   75:01 （空き）
;   75:02 ManMenu  … メニューの「まんたん」（20_azukari.asm Mantan）から。手持ちを治して E=10〜13（PEND＝台本の番号。文 0A17〜0A1A）
;   75:03 GoldLoss … 50:47D7 から（全滅してお城へ戻るとき）。せってい「ぜんめつしたときの おかね」が はんぶん なら
;                    元と同じく手持ちのお金（CA4B-CA4D）を半分に。へらない なら そのまま。預かり所のお金は元から変わらない
;   75:04 EnemyPow … 51:7FE0 から（51:4646 で敵1体の能力を作り終えた所）。E=敵の場所（0〜3、戦う番号は +4）
;                    せってい「てきの つよさ」が つよい／とてもつよい なら その敵の HP・さいだいHP を 1.5／2 倍、
;                    こうげき・しゅび・すばやさ を 1.25／1.5 倍（999 で止める。すばやさ は 511 まで。元がそれより大きければ元のまま）。通信対戦（C86C≠0）では何もしない
;
; まんたん（DQM2 の改良パッチ 96_mantan と同じ決まり）：手持ちの仲間が覚えている回復の特技だけで治す。道具は使わない。
;   1 倒れた子：ザオリク。なければ ザオラル（失敗したら くり返す。MP が続くかぎり）
;   2 どく：キアリー
;   3 HP：いちばん減っている子から。減りが60以上の子が2ひき以上で ベホマラー があれば それ。
;          1ぴきなら減りに合わせて（40以下 ホイミ→ベホイミ→ベホマ／41〜90 ベホイミ→ベホマ→ホイミ／91以上 ベホマ→ベホイミ→ホイミ、
;          どれもなければ ベホマラー→ベホマズン）
;   使う子は その特技を覚えていて MP が足りる 生きている子のうち MP がいちばん多い子。MP は特技の表（54:41D3 の [0]）と同じだけ減る。
;   効き目は元のゲームの フィールドの とくぎ（14:7D12、DA5E=特技・DA60=手持ちの枠）をそのまま呼ぶ（回復量も同じ）。
;   ザオラル だけは 14:7E1E が失敗の文を出すので ここで同じことをする（16A3 の乱数 C899 bit0=0 で成功、HP=さいだいHP/2、状態 0）

DEF CA8D EQU $CA8D      ; 手持ちの数
DEF CA8E EQU $CA8E      ; 手持ちの記録の番号（3つ）
DEF REC  EQU $CAC1      ; 記録 0 の場所（1つ $95 バイト）
DEF O_SK EQU $29        ; 特技 8つ（FF＝なし）
DEF O_ST EQU $4A        ; 状態（bit7 倒れた・bit2 どく・bit0 のろい）
DEF O_HP EQU $50
DEF O_MH EQU $52
DEF O_MP EQU $54

DEF T    EQU $DEB0      ; 治す子（手持ちの枠）
DEF S    EQU $DEB1      ; 使う子（FF＝いない）
DEF K    EQU $DEB2      ; 特技
DEF CO   EQU $DEB3      ; その MP
DEF BM   EQU $DEB4      ; いちばん多い MP（2）
DEF MS   EQU $DEB6      ; いちばん大きい減り（2）
DEF NB   EQU $DE98      ; 減りが60以上の子の数
DEF FL   EQU $DE99      ; bit0 何か使った・bit1 治せないものが残った

DEF HOIMI   EQU $2B
DEF BEHOIMI EQU $2C
DEF BEHOMA  EQU $2D
DEF BEHOMARA EQU $2E
DEF BEHOMAZUN EQU $2F
DEF ZAORARU EQU $30
DEF ZAORIKU EQU $31
DEF KIARI   EQU $33

DEF FARCALL EQU $00E0   ; B=バンク HL=番地
DEF Random  EQU $16A3

SECTION "MA75", ROMX[$4000], BANK[$75]
    db $75
    dw Nothing          ; 75:00
    dw Nothing          ; 75:01
    dw ManMenu          ; 75:02
    dw GoldLoss         ; 75:03
    dw EnemyPow         ; 75:04
Nothing:
    ret

; ---------------------------------------------------------------- 75:02（20_azukari.asm のメニューの「まんたん」から）
; E = 台本の番号 10〜13（＝PEND。メニューを閉じたあと FieldHook が文 0A17〜0A1A を出す）
ManMenu:
    call Mantan           ; A = 0〜3
    add 10
    ld e, a
    ret

; A = 0 げんき／1 つかえない／2 かいふくした／3 できるだけ
Mantan:
    xor a
    ld [FL], a
; 1 倒れた子
    ld [T], a
.d
    call InParty
    jr nc, .dend
    call StPtr
    bit 7, [hl]
    jr z, .dn
.dr
    ld a, ZAORIKU
    call Find
    jr nc, .dz
    call Pay
    call Cast             ; 14 のフィールドの効き目（状態 0・HP 最大）
    jr .dn
.dz
    ld a, ZAORARU
    call Find
    jr nc, .dl
    call Pay
    call Random
    ld a, [$C899]
    bit 0, a
    jr nz, .dr            ; 失敗：もう一度（ザオリク から）
    call StPtr
    ld [hl], 0            ; 状態 0（生き返ると どく なども消える。元の 14:7E1E と同じ）
    ld a, [T]
    call RecPtr
    ld de, O_MH
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    srl h
    rr l
    ld a, h
    or l
    jr nz, .half
    inc l                 ; さいだいHP が 1 のときも 1 で生き返る
.half
    ld b, h
    ld c, l
    ld a, [T]
    call RecPtr
    ld de, O_HP
    add hl, de
    ld [hl], c
    inc hl
    ld [hl], b
    jr .dn
.dl
    call Left
.dn
    ld hl, T
    inc [hl]
    jr .d
.dend
; 2 どく
    xor a
    ld [T], a
.p
    call InParty
    jr nc, .pend
    call StPtr
    ld a, [hl]
    bit 7, a
    jr nz, .pn
    bit 2, a
    jr z, .pn
    ld a, KIARI
    call Find
    jr nc, .pl
    call Pay
    call Cast
    jr .pn
.pl
    call Left
.pn
    ld hl, T
    inc [hl]
    jr .p
.pend
; 3 HP
.h
    call Worst            ; MS＝いちばん大きい減り、T＝その子、NB
    ld hl, MS
    ld a, [hl+]
    or [hl]
    jr z, .end
    ld a, [NB]
    cp 2
    jr c, .one
    ld a, BEHOMARA
    call Find
    jr nc, .one
.all
    call Pay
    call CastAll          ; ベホマラー・ベホマズン：生きている子みんな
    jr .h
.one
    ld hl, MS
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, -41
    add hl, de
    ld hl, O1
    jr nc, .o
    ld hl, MS
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, -91
    add hl, de
    ld hl, O2
    jr nc, .o
    ld hl, O3
.o
    ld a, [hl+]
    or a
    jr z, .no
    push hl
    call Find
    pop hl
    jr nc, .o
    ld a, [K]
    cp BEHOMARA
    jr nc, .all
    call Pay
    call Cast
    jr .h
.no
    call Left
.end
    ld a, [FL]
    and 3
    ld b, a               ; bit0 使った bit1 残った → 0 げんき 1 つかえない 2 かいふくした 3 できるだけ
    xor a
    bit 0, b
    jr z, .e1
    add 2
.e1
    bit 1, b
    ret z
    inc a
    ret

O1: db HOIMI, BEHOIMI, BEHOMA, BEHOMARA, BEHOMAZUN, 0
O2: db BEHOIMI, BEHOMA, HOIMI, BEHOMARA, BEHOMAZUN, 0
O3: db BEHOMA, BEHOIMI, HOIMI, BEHOMARA, BEHOMAZUN, 0

Left:
    ld hl, FL
    set 1, [hl]
    ret

; T が手持ちの中なら C
InParty:
    ld a, [CA8D]
    ld b, a
    ld a, [T]
    cp b
    ret

; A = 手持ちの枠 → HL = 記録の頭（A・HL のほかは壊さない）
RecPtr:
    push de
    ld e, a
    ld d, 0
    ld hl, CA8E
    add hl, de
    ld a, [hl]
    ld hl, REC
    ld de, $95
    or a
    jr z, .z
.l
    add hl, de
    dec a
    jr nz, .l
.z
    pop de
    ret

; HL = T の状態の所
StPtr:
    ld a, [T]
StPtrA:
    call RecPtr
    ld de, O_ST
    add hl, de
    ret

; 14 のフィールドの効き目を T に（DA5E=特技 DA60=枠）
Cast:
    ld a, [K]
    ld [$DA5E], a
    ld a, [T]
    ld [$DA60], a
    ld b, $14
    ld hl, $7D12
    jp FARCALL

; ベホマラー（90〜120）・ベホマズン（さいだいまで）を手持ちの生きている子みんなに。
; 元の 14:7D98・7DD8 は枠 0〜2 を いつも3つ見るので（手持ちが1・2ひきだと記録でない所を読む）、手持ちの数だけ見る形でここに書いた。
; 回復量の決め方は元と同じ（ベホマラー＝16A3 の乱数 C899 を 31 で割った余り + 90、ベホマズン＝14 の ベホマ と同じ）
CastAll:
    ld c, 0
.l
    ld a, [CA8D]
    cp c
    ret z
    ret c
    push bc
    ld a, c
    ld [T], a
    call StPtr
    bit 7, [hl]
    jr nz, .n
    ld a, [K]
    cp BEHOMAZUN
    jr nz, .ra
    ld a, BEHOMA
    ld [$DA5E], a
    ld a, [T]
    ld [$DA60], a
    ld b, $14
    ld hl, $7D12
    call FARCALL
    jr .n
.ra
    call Random
    ld a, [$C899]
    ld b, a
    ld a, $1F
    call $21CA            ; A = B mod 31
    add $5A
    ld l, a
    ld h, 0
    ld a, [T]
    call $266F            ; HP に HL を足す（さいだいまで）
.n
    pop bc
    inc c
    jr .l

; A = 特技 → C なら使える子がいる（S＝MP がいちばん多い子。同じなら後ろの子）
Find:
    ld [K], a
    sub HOIMI
    ld e, a
    ld d, 0
    ld hl, Cost
    add hl, de
    ld a, [hl]
    ld [CO], a
    xor a
    ld [BM], a
    ld [BM+1], a
    dec a
    ld [S], a
    ld c, 0               ; C = 見ている枠
.l
    ld a, [CA8D]
    cp c
    jr z, .done
    jr c, .done
    ld a, c
    call RecPtr
    push hl
    ld de, O_ST
    add hl, de
    bit 7, [hl]
    pop hl
    jr nz, .n
    push hl
    ld de, O_SK
    add hl, de
    ld a, [K]
    ld b, 8
.k
    cp [hl]
    jr z, .y
    inc hl
    dec b
    jr nz, .k
    pop hl
    jr .n
.y
    pop hl
    ld de, O_MP
    add hl, de
    ld a, [hl+]
    ld e, a
    ld d, [hl]            ; DE = MP
    ld a, d
    or a
    jr nz, .ok
    ld a, [CO]
    ld b, a
    ld a, e
    cp b
    jr c, .n
.ok
    ld hl, BM             ; いままでより多いか同じなら この子
    ld a, e
    sub [hl]
    inc hl
    ld a, d
    sbc [hl]
    jr c, .n
    ld [hl], d
    dec hl
    ld [hl], e
    ld a, c
    ld [S], a
.n
    inc c
    jr .l
.done
    ld a, [S]
    cp $FF                ; FF なら NC（いない）、ほかは C
    ret

; S の MP から CO を引き、使った印
Pay:
    ld hl, FL
    set 0, [hl]
    ld a, [S]
    call RecPtr
    ld de, O_MP
    add hl, de
    ld a, [CO]
    ld b, a
    ld a, [hl]
    sub b
    ld [hl+], a
    ld a, [hl]
    sbc 0
    ld [hl], a
    ret

; 生きている子の いちばん大きい減り → MS・T、減りが60以上の子の数 → NB
Worst:
    xor a
    ld [NB], a
    ld [MS], a
    ld [MS+1], a
    ld c, a
.l
    ld a, [CA8D]
    cp c
    ret z
    ret c
    ld a, c
    call RecPtr
    push hl
    ld de, O_ST
    add hl, de
    bit 7, [hl]
    pop hl
    jr nz, .n
    ld de, O_HP
    add hl, de
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a               ; DE = HP
    ld a, [hl+]
    ld h, [hl]
    ld l, a               ; HL = さいだいHP
    ld a, l
    sub e
    ld e, a
    ld a, h
    sbc d
    ld d, a               ; DE = 減り
    jr c, .n
    jr nz, .big
    ld a, e
    cp 60
    jr c, .s
.big
    ld hl, NB
    inc [hl]
.s
    ld hl, MS             ; MS より大きければ
    ld a, [hl+]
    sub e
    ld a, [hl]
    sbc d
    jr nc, .n
    ld [hl], d
    dec hl
    ld [hl], e
    ld a, c
    ld [T], a
.n
    inc c
    jr .l

; ---------------------------------------------------------------- 75:03 全滅のお金
GoldLoss:
    ld hl, $BFF5
    call ReadS
    bit 1, a              ; 1 = へらない
    ret nz
    ld a, [$CA4B]         ; 元の 50:47D7〜47F3 と同じ：E:HL / 2
    ld l, a
    ld a, [$CA4C]
    ld h, a
    ld a, [$CA4D]
    ld e, a
    ld a, $02
    call $21ED
    ld a, l
    ld [$CA4B], a
    ld a, h
    ld [$CA4C], a
    ld a, e
    ld [$CA4D], a
    ret

; HL の SRAM を読む（割り込みの許可は変えない）
ReadS:
    ld a, $0A
    ld [$0000], a
    ld a, [hl]
    push af
    xor a
    ld [$0000], a
    pop af
    ret

; ---------------------------------------------------------------- 75:04 敵の つよさ
EnemyPow:
    ld a, [$C86C]         ; 通信対戦では何もしない
    or a
    ret nz
    push de
    ld hl, $BFF5
    call ReadS
    pop de
    rrca
    rrca
    and 3                 ; 0 ふつう 1 つよい 2 とてもつよい（3 は ふつう）
    ret z
    cp 3
    ret z
    ld b, a
    ld a, e
    and 3
    add 4                 ; 戦う番号
    add a, a
    ld e, a
    ld d, 0               ; DE = 2*番号
    ld a, b
    ld [K], a             ; 作業（まんたんの K・BM を借りる。戦闘のはじめだけ）
    ld a, LOW(999)        ; 上限 999
    ld [BM], a
    ld a, HIGH(999)
    ld [BM+1], a
    ld hl, $DBA3          ; HP
    call MulHP
    ld hl, $DBB3          ; さいだいHP
    call MulHP
    ld hl, $DBE3          ; こうげき
    call MulSt
    ld hl, $DBF3          ; しゅび
    call MulSt
    ld a, LOW(511)        ; すばやさは 511 まで（元のゲームの敵・仲間の すばやさ は 511 が いちばん上）
    ld [BM], a
    ld a, HIGH(511)
    ld [BM+1], a
    ld hl, $DC03          ; すばやさ
    call MulSt
    ret

; HL+DE の2バイトを：K=1 なら ×1.5、2 なら ×2（HP）
MulHP:
    push de
    add hl, de
    push hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a               ; HL = 元
    ld b, h
    ld c, l
    ld a, [K]
    cp 2
    jr z, .x2
    srl b
    rr c                  ; 元/2
    jr Store
.x2
    jr Store              ; BC = 元 → 元 + 元

; HL+DE の2バイトを：K=1 なら ×1.25、2 なら ×1.5（こうげき・しゅび・すばやさ）
MulSt:
    push de
    add hl, de
    push hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld b, h
    ld c, l
    srl b
    rr c                  ; 元/2
    ld a, [K]
    cp 2
    jr z, Store
    srl b
    rr c                  ; 元/4
; HL = 元、BC = 足す数 → 元+足す数（BM（999 か 511）で止める。元がそれより大きければ元のまま）。スタック：場所・DE
Store:
    push hl               ; 元
    add hl, bc
    jr c, .cap
    ld a, [BM]
    sub l
    ld a, [BM+1]
    sbc h
    jr nc, .ok            ; 上限 ≧ 新しい値
.cap
    ld a, [BM]
    ld l, a
    ld a, [BM+1]
    ld h, a
.ok
    pop bc                ; BC = 元
    ld a, l
    sub c
    ld a, h
    sbc b
    jr nc, .w             ; 新しい値 ≧ 元
    ld h, b
    ld l, c
.w
    ld b, h
    ld c, l
    pop hl
    ld [hl], c
    inc hl
    ld [hl], b
    pop de
    ret

; 特技 2B〜33 の消費MP（F6_mantan.py が 54:41D3 の表から書く）
Cost:
    ds 9, 0
