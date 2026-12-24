; 担当BT：特技の効きめの印（バンク77 全体）
;  「めいれいさせろ」で特技を選ぶ間、その特技が敵それぞれに効くかを ◎ よく効く／○ すこし弱まる／△ あまり効かない／× 効かない で出す。
;  6A:01（担当J の毎フレームのスプライト作り、90_battleui.asm の EffMark）から rst $10 で呼ばれる。
;  出す所：特技の一覧（状態 D9F7=4）＝一覧の窓の右の空いている所（行14）に、敵の並びの順に左から。
;          相手を選ぶ所（状態 D9F7=8、敵1体を選ぶ特技）＝その敵の名前の行（12+2k）の右（窓の右の線のすぐ外、列13）。
;  決め方：特技の表 EFT（F6_effmark.py が 54 の特技の表から作る：敵に使う特技で耐性の番号があれば 番号+1、なければ 0）と、
;          戦闘中の耐性 DD28+戦う番号*7（51:4402 が詰めた 2ビット×27。モシャス・よびだし などで変わった分も入る）。
;          0 → ◎、1 → ○、2 → △、3 → ×。

DEF hOAMN  EQU $FFCB
; 担当V3：画面のゆれ（バンク5F が影の FFBB/FFB7 を書き、次の VBlank で 00:1604 が SCY/SCX へ写す）と
; スプライトを同じフレームで動かすため、レジスタではなく影を読む（前はゆれの最初の1〜2コマ、ゲージが窓の線に重なった）
DEF rSCY   EQU $FFBB
DEF rSCX   EQU $FFB7
DEF wCGB   EQU $C81D
DEF wLink  EQU $C86C
DEF tBase  EQU $DEA6        ; 担当J：スプライトのタイルの始め（CGB 0、GB $30）
DEF wStat  EQU $DD1B        ; 0=いる
DEF wRes   EQU $DD28        ; 戦う番号ごとに7バイト（耐性 27 を 2ビットずつ）
DEF MPAL   EQU 1            ; CGB のパレット（担当J の弱点の表示と同じ）
DEF T_X    EQU 33           ; ×（担当J のタイル。◎31 ○30 △29）

SECTION "BT77", ROMX[$4000], BANK[$77]
    db $77
    dw Nothing          ; 77:00
    dw Main             ; 77:01
    dw Hide             ; 77:02

; 6A:01 の頭（元の戦闘の1フレーム 50:01 の前）：OAM の写しから 前のフレームの印を消す（ボタンを押したフレームは本物の OAM も）。
; 50:01 は窓を閉じる・文を出すときに 中で何フレームも待つことがあり、その間も OAM の写しは前のフレームのまま
; 転送されるので、消しておかないと 窓が閉じた後や 文の窓の上に印が残って見える（同じ形の 担当J の弱点の字も消える）
Hide:
    ; c = 消す決まり：bit0 = 印、bit1 = 窓を描く所（行11〜12・列0〜12）の 担当J のゲージなど
    ; bit7 = 本物の OAM も消す
    ld c, 1             ; 写しの印はいつも消す
    ld a, [$C88A]
    cp 2
    jr nz, .go
    ld a, [$D9F4]
    cp 3
    jr nz, .go
    ld a, [$C8DA]
    cp 4
    jr nz, .go          ; めいれい の流れ（50:5792）
    ; 1) A・B・左右を押したフレーム：このあと 50:01 が窓を閉じる・一覧を描き直すために 中で何フレームも待ち、
    ;    その間は VBlank の OAM の転送が止まるので、本物の OAM に印が残って 窓や文の上に見えていた
    ld a, [$C846]
    and $33
    jr z, .nopress
    set 7, c
.nopress
    ; 2) 窓を描く状態（D9F7 = 0・1 名前と こうげき／とくぎ／ぼうぎょ、3 特技の一覧、5・7 相手の一覧）：描く間 中で待ち、
    ;    その間に 50:01 が自分で OAM を転送することもあるので、窓の所の ゲージ・ハート・本（担当J）も写しと本物から消す
    ;    （窓が描けたあとは 担当J が窓を見て出さない。窓の外のゲージはそのまま）
    ld a, [$D9F7]
    cp 8
    jr nc, .go
    ld e, a
    ld d, 0
    push hl
    ld hl, WinRight
    add hl, de
    ld a, [hl]
    pop hl
    and a
    jr z, .go
    or c                ; c の bit2-6 = 窓の右の端/8（OAM の x がこれより小さいスプライトが窓にかかる）
    or $82
    ld c, a
.go
    ld hl, $C000
    ld b, 40
.l
    push bc
    ; 印か（タイル 29〜31・33、CGB は属性 MPAL|8、GB は 0）
    inc hl
    inc hl
    ld a, [wCGB]
    and a
    ld a, [hl+]         ; タイル
    ld e, [hl]          ; 属性
    dec hl
    dec hl
    dec hl              ; hl = y
    jr z, .dmg
    sub 29
    ld d, MPAL | $08
    jr .chk
.dmg
    sub 29 + $30
    ld d, 0
.chk
    cp 5
    jr nc, .notmark
    cp 3
    jr z, .notmark      ; 32（本のしるし）は 担当J のもの
    ld a, e
    cp d
    jr z, .kill
.notmark
    bit 1, c
    jr z, .next
    ld a, [hl+]         ; y：行11〜12（OAM の y 104〜127）
    ld d, a
    ld a, c
    and $7C
    add a, a            ; 窓の右の端（OAM の x）
    ld e, a
    ld a, [hl-]         ; x：窓にかかるか
    cp e
    jr nc, .next
    ld a, d
    sub 104
    cp 24
    jr nc, .next
.kill
    xor a
    ld [hl], a          ; 写しの y=0（見えない）
    bit 7, c
    jr z, .next
    ; 本物の OAM の同じ所も
    push hl
    ld h, $FE
    ld c, 0             ; 書けたか読んで確かめる（256回まで）
.w
    di
.w2
    ldh a, [$FF41]
    bit 1, a            ; モード0・1 の間だけ OAM に書ける
    jr nz, .w2
    xor a
    ld [hl], a
    ld a, [hl]
    ei
    and a
    jr z, .wok
    dec c
    jr nz, .w
.wok
    pop hl
.next
    pop bc
    ld a, l
    add 4
    ld l, a
    dec b
    jr nz, .l
    ret

; D9F7 ごとの 描く窓の右の端（OAM の x。0＝窓を描かない状態）：0・1 名前と こうげき／とくぎ／ぼうぎょ（列0〜6）、
; 3 特技の一覧（列0〜11）、5 みかたの相手（列0〜6）、7 敵の相手（列0〜12）
WinRight: db 64/2, 64/2, 0, 104/2, 0, 64/2, 0, 112/2   ; /8 を c の bit2- に入れるので /2

Nothing:
    ret

; 返す値 E：1＝めいれい の 一覧・相手の窓が出ている（担当J は SELECT の弱点を出さない。窓に重なるため）、0＝ほか
Main:
    call Where          ; a = 0 ない／4 一覧／8 相手
    ld e, 0
    and a
    ret z
    push af
    call Marks
    pop af
    ld e, 1
    ret

Where:
    ld a, [wLink]
    and a
    jr nz, .no          ; 通信の対戦では出さない
    ld a, [$C88A]
    cp 2
    jr nz, .no
    ld a, [$D9F4]
    cp 3
    jr nz, .no
    ld a, [$C8DA]
    cp 4
    jr nz, .no          ; 「めいれい」の流れ（50:5792）の間だけ
    ld a, [$C8DD]
    cp 3
    jr nc, .no          ; 指示を聞いているのは手持ち 0〜2
    ld a, [$D9F7]
    cp 4
    jr z, .list
    cp 8
    jr nz, .no
    ld hl, $C500 + 11*32
    ld de, $C500 + 17*32 + 12
    call WinThere       ; 相手の窓（行11〜17・列0〜12）が描いてあるか
    jr nz, .no
    ld a, 8
    ret
.list
    ld hl, $C500 + 9*32
    ld de, $C500 + 17*32 + 11
    call WinThere       ; 一覧の窓（行9〜17・列0〜11）が描いてあるか
    jr nz, .no
    ld a, 4
    ret
.no
    xor a
    ret

; a = 4 一覧／8 相手
Marks:
    cp 4
    jr z, .list
    ; 相手を選ぶ所：選んだ特技は DB8A
    ld a, [$DB8A]
    call SkillRes
    ret z
    or $80              ; bit7 = 相手を選ぶ所
    jr Draw
.list
    ; 一覧のカーソルの特技：DC65 + C8DD*16 + (C8E0*4 + C8DF)*2
    ld a, [$C8DD]
    swap a
    ld c, a
    ld a, [$C8E0]
    add a, a
    add a, a
    ld b, a
    ld a, [$C8DF]
    and 3
    add b
    add a, a
    add c
    ld e, a
    ld d, 0
    ld hl, $DC65
    add hl, de
    ld a, [hl]
    cp $FF
    ret z
    call SkillRes
    ret z
    ; fallthrough

; 敵ごとに印を置く。a = bit7 相手を選ぶ所／bit0-6 耐性の番号+1
;  一覧：行14 に 列13 から k ごとに 16 ドットおき。相手：敵 k の名前の行 12+2k の 列13
;  レジスタ：d = a、e = 敵の数、b = k（WRAM は使わない）
Draw:
    ld d, a
    ld a, [$DB75]       ; 敵の数（担当J と同じ）
    cp 4
    ret nc
    and a
    ret z
    ld e, a
    ld b, 0
.loop
    push bc
    push de
    ld a, b
    add 4
    ld l, a
    ld h, 0
    push hl
    ld a, l
    add LOW(wStat)
    ld l, a
    ld a, HIGH(wStat)
    adc 0
    ld h, a
    ld a, [hl]
    pop hl
    and a
    jr nz, .skip        ; 倒れた・いない敵には出さない
    ld a, d
    and $7F
    ld h, a             ; h = 耐性の番号+1
    ld a, l             ; 戦う番号
    call GetRes         ; a = 0〜3（b・c・d・e は壊さない）
    ld l, a
    ld h, 0
    push de
    ld de, MarkT
    add hl, de
    pop de
    ld a, [hl]
    ld h, a             ; h = タイル
    bit 7, d
    jr nz, .tgt
    ld a, b
    swap a              ; *16
    add 104 + 8         ; 列13 から 16 ドットおき
    ld e, a
    ld d, 112 + 16      ; 行14
    jr .put
.tgt
    ld a, b             ; 相手の一覧は 敵の番号 k の行（倒れた敵の行は空く）
    swap a              ; *16
    add 96 + 16         ; 行12
    ld d, a
    ld e, 104 + 8       ; 列13（窓の右の線のすぐ外）
.put
    ld b, h
    call CellBlank      ; 印の下の BG（C500）が空白 E0 でなければ置かない（窓の線・字・絵に重ねない）
    jr nz, .skip
    ldh a, [rSCY]
    ld c, a
    ld a, d
    sub c
    ld d, a
    ldh a, [rSCX]
    ld c, a
    ld a, e
    sub c
    ld e, a
    call Put
    pop de
    pop bc
    ret c
    jr .next
.skip
    pop de
    pop bc
.next
    inc b
    ld a, b
    cp e
    jr c, .loop
    ret

; hl = 窓の左上、de = 右下 の C500 の場所 → 左上が FA・右下が FD なら Z
WinThere:
    ld a, [hl]
    cp $FA
    ret nz
    ld a, [de]
    cp $FD
    ret

; d=y+16 e=x+8（スクロール前）の 8x8 の所の C500 が E0 か（Z）。a・hl を壊す
CellBlank:
    push de
    ld a, d
    sub 16
    and $F8
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl          ; 行*32 = (y/8)*32 = y*4
    ld a, e
    sub 8
    rrca
    rrca
    rrca
    and $1F
    add l
    ld l, a
    ld a, h
    adc HIGH($C500)
    ld h, a
    ld a, [hl]
    cp $E0
    pop de
    ret

MarkT: db 31, 30, 29, T_X   ; 0 ◎ よく効く、1 ○ すこし弱まる、2 △ あまり効かない、3 × 効かない

; d=y e=x b=タイル。OAM の写し C000 の次の所へ
Put:
    ldh a, [hOAMN]
    cp 40
    jr nc, .full
    ld l, a
    inc a
    ldh [hOAMN], a
    ld a, l
    add a, a
    add a, a
    ld l, a
    ld h, $C0
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, [tBase]
    add b
    ld [hl+], a
    ld a, [wCGB]
    and a
    ld a, MPAL | $08    ; VRAM バンク1
    jr nz, .st
    xor a               ; GB はパレット0
.st
    ld [hl], a
    and a
    ret
.full
    scf
    ret

; a = 特技 → a = 耐性の番号+1（0＝印を出さない特技、Z）
SkillRes:
    ld e, a
    ld d, 0
    ld hl, EFT
    add hl, de
    ld a, [hl]
    and a
    ret

; a = 戦う番号（4〜6）、h = 耐性の番号+1 → a = 耐性 0〜3（51:4402 の詰め方）
;  バイト0：bit6-7 耐性26、bit4-5 耐性0、bit2-3 耐性1、bit0-1 耐性2
;  バイト1〜6：耐性3〜 を4つずつ上のビットから（バイト6 は 23・24・25 と 0）
GetRes:
    push bc
    push de
    ld c, a
    add a, a
    add a, a
    add a, a
    sub c               ; *7
    ld e, a
    ld a, h
    ld d, 0
    ld hl, wRes
    add hl, de
    dec a               ; 0〜26
    cp 26
    jr nz, .n26
    ld a, [hl]
    rlca
    rlca
    jr .done
.n26
    cp 3
    jr nc, .hi
    ld c, a             ; 0→4 1→2 2→0 のずらし
    ld a, 2
    sub c
    add a, a
    ld c, a
    ld a, [hl]
    jr .sh
.hi
    sub 3
    ld c, a
    srl a
    srl a
    inc a
    ld e, a
    ld d, 0
    add hl, de          ; バイト 1+j/4
    ld a, c
    and 3
    ld c, a
    ld a, 3
    sub c
    add a, a
    ld c, a             ; ずらし 6-2*(j%4)
    ld a, [hl]
.sh
    inc c
.shl
    dec c
    jr z, .done
    srl a
    jr .shl
.done
    and 3
    pop de
    pop bc
    ret

EFT:
INCLUDE "F6_eft.inc"
