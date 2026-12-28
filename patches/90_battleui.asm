; 担当J：戦闘の表示（バンク6A）
;  6A:01 … 戦闘の毎フレーム処理（元の 50:01）を呼んだあと、敵のHPゲージと
;           仲間になりやすさのハートをスプライトで足す（00:04F3 から呼ばれる）
INCLUDE "90_tiles.inc"

DEF rSTAT  EQU $FF41
; 担当V3：画面のゆれ（バンク5F が影の FFBB/FFB7 を書き、次の VBlank で 00:1604 が SCY/SCX へ写す）と
; スプライトを同じフレームで動かすため、レジスタではなく影を読む（前はゆれの最初の1〜2コマ、ゲージが窓の線に重なった）
DEF rSCY   EQU $FFBB
DEF rSCX   EQU $FFB7
DEF rVBK   EQU $FF4F
DEF hOAMN  EQU $FFCB        ; いま積んだスプライトの数

DEF wCGB   EQU $C81D        ; 1=ゲームボーイカラー
DEF wScene EQU $C88E
DEF wLink  EQU $C86C
DEF wBuf   EQU $C500        ; BG の写し（32x18）

DEF wAff   EQU $DB83        ; なつき（16ビット、この戦闘で1つ）
DEF wRank  EQU $DB85        ; 敵ごとの仲間になりにくさ（0-7、7=ならない）
DEF wHP    EQU $DBA3        ; 今のHP（2バイト x 8）
DEF wMaxHP EQU $DBB3        ; 最大HP（2バイト x 8）
DEF wSpec  EQU $DC3C        ; 種類（8）
DEF wStat  EQU $DD1B        ; 0=いる（倒れた・いない は 0 以外）
DEF wDex   EQU $CA94        ; 図鑑のしるし（ビット）
DEF wCand  EQU $DD61        ; 仲間になるかを調べる敵（FF=調べない）

; 作業用（WRAM の使われていない所。担当H は DE90）
DEF tCol   EQU $DEA0
DEF tK     EQU $DEA1
DEF tF     EQU $DEA2
DEF tPal   EQU $DEA3
DEF tLv    EQU $DEA4
DEF tVBK   EQU $DEA5
DEF tBase  EQU $DEA6
DEF tMode  EQU $DEA7        ; 担当BU：並べ方（0=ゲージ2枚、1=敵3体で短いゲージ1枚）
DEF BOOKPAL EQU 7           ; しるしの CGB パレット（茶）
DEF tN     EQU $DEA8
DEF tList  EQU $DEA9        ; 2バイト
DEF tRank  EQU $DEAB
DEF tKnown EQU $DEAC
DEF tSel   EQU $DEAD        ; 弱点を見ている敵（0-2）
DEF tPrev  EQU $DEAE        ; 前のフレームで SELECT を押していたか
DEF tDex   EQU $DEAF        ; この敵が図鑑に載っているか
DEF wHeld  EQU $C842        ; 押しているボタン（bit2 SELECT）

SECTION "J6A", ROMX[$4000], BANK[$6A]
    db $6A
    dw Nothing          ; 6A:00
    dw Frame            ; 6A:01
    dw MPre             ; 6A:02 担当J2：台本 FF52（他国マスターの手持ちを決める）の代わり（04:69A9 から）
    dw MInfo            ; 6A:03 担当J2：メッセージ 0A09 を出す前に、手持ちを先に決めて文を作る（62 の MyMessage から）
    dw NameNiji         ; 6A:04 担当J2：214 で牧場に来た わたぼう（名前が空）に名前を付ける
    dw Orphan           ; 6A:05 担当V3：50:6D56（C500 を画面へ写す）の前。絵が消えた敵のゲージなどを OAM の写しから消す
    dw AnimLoad         ; 6A:06 担当BU：50:40C6（戦闘アニメの絵を OBJ タイルへ読み込む）の代わり

Nothing:
    ret

; ---------------------------------------------------------------
Frame:
    ld hl, $7702
    rst $10             ; 担当BT：前のフレームの効きめの印を OAM の写しから消す（50:01 の中で待つ間に残らないように）
    ld hl, $5001
    rst $10             ; 元の戦闘の1フレーム
    ; ↓ゲージを足す
    ldh a, [hOAMN]
    and a
    ret nz              ; ゲームのスプライトが出ている間は出さない
    ld a, [wScene]
    and a
    ret nz
    ; 敵の数（元の 51:6E42 と同じ決め方）
    ld a, [wLink]
    and a
    jr z, .n75
    ld a, [$C863]
    bit 1, a
    jr z, .n75
    ld a, [$DB74]
    jr .gotn
.n75
    ld a, [$DB75]
.gotn
    ld hl, Cols1
    cp 1
    jr z, .ok
    ld hl, Cols2
    cp 2
    jr z, .ok
    ld hl, Cols3
    cp 3
    ret nz
.ok
    ld [tN], a
    ld a, l
    ld [tList], a
    ld a, h
    ld [tList+1], a
    ; 担当BU：並べ方は敵の枠の数だけで決める（1行のスプライトは10個まで）。
    ;  1〜2体：本・ゲージ2枚・ハート（4×2＝8個）／3体：本・短いゲージ1枚・ハート（3×3＝9個）。
    ;  前は ハート・本の数を数えて 10個をこえると本を枠の左下か右下（敵の絵の下の行）へ移していたので、
    ;  右のハートが出ない（11個目）・左の敵の本が右の角（となりの敵の横）に出る・敵を倒すと数が減って本が下の行へ動く、があった
    ;  担当BI：SELECT の弱点を出すフレームでも決めておく（Orphan・Span が使う）
    ld a, [tN]
    cp 3
    ld a, 0
    jr nz, .md
    inc a
.md
    ld [tMode], a
    call EnsureTiles
    call EffMark        ; 担当BT：めいれいで特技を選ぶ間、効きめの印（77:01）
    and a
    jr nz, .nosel       ; その窓が出ている間は SELECT の弱点を出さない（窓の線・字に重なるため。印を出す）
    ; SELECT を押している間は、えらんだ敵の弱点（68）を出す
    ld a, [wHeld]
    bit 2, a
    jr z, .nosel
    ld a, [tPrev]
    and a
    jr nz, .held
    ld a, 1
    ld [tPrev], a
    call NextSel
.held
    jp DrawWeak
.nosel
    xor a
    ld [tPrev], a
DoAll:
    xor a
    ld [tK], a
.loop
    ld a, [tList]
    ld l, a
    ld a, [tList+1]
    ld h, a
    ld a, [tK]
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc
    ld a, [hl]
    ld [tCol], a
    call DrawOne
    ld a, [tK]
    inc a
    ld [tK], a
    ld hl, tN
    cp [hl]
    jr c, .loop
    ret

Cols1: db 7
Cols2: db 4, 10
Cols3: db 1, 7, 13

; 担当BT：特技の効きめの印（中身はバンク77）。A = 1 なら めいれい の 特技の一覧・相手の窓が出ている
EffMark:
    ld hl, $7701
    rst $10
    ld a, e
    ret

; ---------------------------------------------------------------
; 敵 k（tK）、枠の左端の列 tCol
DrawOne:
    ; 枠の左上のタイルが k*$24 か（窓に隠れていないか）
    ld a, [tCol]
    ld e, a
    ld d, 0
    ld hl, wBuf + 6*32
    add hl, de
    ld a, [tK]
    ld b, a
    add a, a
    add a, a            ; *4
    ld c, a
    add a, a
    add a, a
    add a, a            ; *32
    add c               ; *36 = $24*k
    cp [hl]
    ret nz
    ; 枠の下の行（12行目）の、本・ゲージ・ハートを出す所が空いているか（担当BI：本の列も見る。Span）
    ld hl, wBuf + 12*32
    call Span
.blank
    ld a, [hl+]
    cp $E0
    ret nz
    dec c
    jr nz, .blank
    ; 担当BT：VRAM の地図（9800）でも空いているか。窓を開くとき 元のゲームは VRAM を何フレームかかけて描き、
    ; C500 はあとで書くので、C500 だけ見ていると 描きかけの窓（めいれい の特技の一覧など）の上にゲージが出ていた
    ld hl, $9800 + 12*32
    call Span
.vblank
    call ReadV
    cp $E0
    ret nz
    dec c
    jr nz, .vblank
    ; いる敵か
    ld a, b
    add 4
    ld e, a             ; e = 戦う番号 4+k
    ld hl, wStat
    add hl, de
    ld a, [hl]
    and a
    ret nz
    ; 最大HP・今のHP
    ld a, e
    add a, a
    ld c, a
    ld b, 0
    ld hl, wMaxHP
    add hl, bc
    ld a, [hl+]
    ld h, [hl]
    ld l, a             ; hl = 最大HP
    or h
    ret z
    push hl
    ld hl, wHP
    add hl, bc
    ld a, [hl+]
    ld h, [hl]
    ld l, a             ; hl = 今のHP
    pop bc              ; bc = 最大HP
    ; f = ceil(今 * 14 / 最大)（0-14、今>0 なら 1 以上）
    push hl
    ld d, h
    ld e, l
    add hl, hl          ; *2
    add hl, de          ; *3
    add hl, hl          ; *6
    add hl, de          ; *7
    add hl, hl          ; *14
    pop de              ; de = 今のHP
    xor a
.div
    push af
    ld a, l
    sub c
    ld l, a
    ld a, h
    sbc b
    ld h, a
    jr c, .divend
    pop af
    inc a
    cp 14
    jr c, .div
    push af
.divend
    pop af
    cp 15
    jr c, .lt
    ld a, 14
.lt
    and a
    jr nz, .fok
    ld a, d
    or e
    jr z, .fz
    ld a, 1
    jr .fok
.fz
    xor a
.fok
    ld [tF], a
    ; 色：半分以上=1（緑）、1/4以上=3（黄）、それより下=6（赤）
    ld b, 1
    cp 7
    jr nc, .pal
    ld b, 3
    cp 4
    jr nc, .pal
    ld b, 6
.pal
    ld a, b
    ld [tPal], a
    ; ハートの段階（tLv、FF=出さない）
    call HeartLevel
    ld [tLv], a
    call DexKnown
    ld [tDex], a
    ; 置く場所
    ld hl, wOAMPtr
    call OamPtr          ; hl = 次の OAM、だめなら carry
    ret c
    call SelMark         ; 担当SC：なかまに したい敵の印
    ; y
    ld a, 96 + 16
    ld b, a
    ldh a, [rSCY]
    ld c, a
    ld a, b
    sub c
    ld d, a             ; d = y
    ; x0 = 列*8 + 20 - SCX（3体のときは 列*8 + 29：短いゲージを枠の真ん中に）
    ld a, [tCol]
    add a, a
    add a, a
    add a, a
    add 20
    ld b, a
    ld a, [tMode]
    and a
    jr z, .x2
    ld a, b
    add 9
    ld b, a
.x2
    ldh a, [rSCX]
    ld c, a
    ld a, b
    sub c
    ld e, a             ; e = x
    ; 図鑑に載っていれば本のしるし（90）：いつもゲージの左（同じ段）
    ld a, [tDex]
    and a
    jr z, .nodex
    push de
    ld a, e
    sub 10
    ld e, a
    ld b, 32
    ld a, BOOKPAL
    call PutSprite
    pop de
    ret c
.nodex
    ld a, [tMode]
    and a
    jr z, .long
    ; 3体：短いゲージ（タイル 34〜40、0〜6 マス）。マス＝ceil(f*6/14)＝(f*3+6)/7
    ld a, [tF]
    ld b, a
    add a, a
    add b
    add 6
    ld b, 0
.d7
    sub 7
    jr c, .d7e
    inc b
    jr .d7
.d7e
    ld a, b
    add SHORT0
    ld b, a
    ld a, [tPal]
    call PutSprite
    ret c
    jr .heart            ; ハートは ゲージのすぐ右（e+9）
.long
    ; 左のゲージ
    ld a, [tF]
    cp 8
    jr c, .l1
    ld a, 7
.l1
    ld b, a
    ld a, [tPal]
    call PutSprite
    ret c
    ; 右のゲージ
    ld a, e
    add 8
    ld e, a
    ld a, [tF]
    sub 7
    jr nc, .r1
    xor a
.r1
    add 8
    ld b, a
    ld a, [tPal]
    call PutSprite
    ret c
.heart
    ; ハート
    ld a, [tLv]
    cp $FF
    ret z
    add 16
    ld b, a
    ld a, e
    add 9
    ld e, a
    ld a, 4
    call PutSprite
    ret

; 担当BI：行12 の、敵（列 de）の 本・ゲージ・ハートがかかる列。hl += de + 最初の列、c = 列の数。b・de はそのまま
;  ゲージ2枚（tMode=0）：本 列*8+2 〜 ハート 列*8+36（画面の x）＝ 列+0〜+4 の5マス
;  短いゲージ（tMode=1）：本 列*8+11 〜 ハート 列*8+37 ＝ 列+1〜+4 の4マス
;  前は どちらも 列+1〜+4（ゲージの所）だけ見ていたので、敵2体の右の敵（列10）の本（x 82〜89）が
;  さくせん の窓の右の線（列10）に重なっていた
Span:
    add hl, de
    ld c, 5
    ld a, [tMode]
    and a
    ret z
    inc hl
    dec c
    ret

; 担当SC：戦闘のメニューの「なかま」で えらんだ敵（WRAM DE92、えらんでいる間は DE87＝カーソルの敵で点滅）に、
; 枠の右上へ満タンのハート（タイル19）を出す。レジスタは全部壊す（このあと DrawOne が d・e を計算し直す）
SelMark:
    ld a, [tK]
    add 4
    ld b, a
    ld a, [$DE87]
    and a
    jr z, .sel
    cp b
    ret nz
    ld a, [$DE9C]
    and $08
    ret nz               ; 点滅
    jr .put
.sel
    ld a, [$DE92]
    cp b
    ret nz
.put
    ld a, 48 + 16
    ld b, a
    ldh a, [rSCY]
    ld c, a
    ld a, b
    sub c
    ld d, a
    ld a, [tCol]
    add a, a
    add a, a
    add a, a
    add 48
    ld b, a
    ldh a, [rSCX]
    ld c, a
    ld a, b
    sub c
    ld e, a
    ld b, 19
    ld a, 4
    jp PutSprite

wOAMPtr:
; hl は使わない（目印）
OamPtr:
    ldh a, [hOAMN]
    cp 40 - 4
    jr nc, .full
    and a               ; carry を消す
    ret
.full
    scf
    ret

; d=y e=x b=タイル(0-32) a=CGB のパレット（bit7=BG優先）
PutSprite:
    ld c, a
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
    ld a, c
    jr z, .dmg
    or $08              ; VRAM バンク1
    jr .st
.dmg
    and $80             ; GB はパレット0、BG優先のビットだけ
.st
    ld [hl], a
    and a
    ret
.full
    scf
    ret

; ---------------------------------------------------------------
; 仲間になりやすさの段階：A = 0-3、出さないときは $FF
; 元の 54:55BB と同じ計算：なつき(DB83) をランク(DB85+k)と図鑑の有無で増減し、
; 乱数 10-100 以上なら（さらに 9割で）仲間になる。段階は 0:<10 1:<40 2:<70 3:それ以上
HeartLevel:
    ld a, [tK]
    ld e, a
    ld d, 0
    ld hl, wRank
    add hl, de
    ld a, [hl]
    ld b, a
    ; 担当NK2：せってい「かならず なかま」（SRAM BFF6 bit2）が する なら、D8_join NkRate と同じ決まり
    ; （通信対戦でない・種類 D7〜DC でない）で必ず仲間になるので満タン（ランク7 のぬし・ボスも）
    ld a, [wLink]
    and a
    jr nz, .nkno
    ld hl, $BFF6
    call $24BD
    bit 2, a
    jr z, .nkno
    ld hl, wSpec+4
    add hl, de
    ld a, [hl]
    cp $D7
    jp c, .full
    cp $DD
    jp nc, .full
.nkno
    ld a, b
    cp 7
    jp nc, .none
    and a
    jp z, .full          ; ランク0 は必ず
    ld [tRank], a
    ; 図鑑に載っているか（元と同じ 00:2A4D）
    ld a, e
    add 4
    ld e, a
    ld hl, wSpec
    add hl, de
    ld a, [hl]
    ld hl, wDex
    call $2A4D
    jr z, .dexset
    ; 担当NK2：せってい「にどめも なりやすく」（SRAM BFF5 bit5）が する なら 載っていない扱い（54:55E7 NkDex と同じ。通信対戦は元のまま）
    ld b, a
    ld a, [$C86C]
    and a
    jr nz, .dexb
    ld hl, $BFF5
    call $24BD
    bit 5, a
    jr z, .dexb
    xor a
    jr .dexset
.dexb
    ld a, b
.dexset
    ld [tKnown], a
    ld a, [wAff]
    ld l, a
    ld a, [wAff+1]
    ld h, a
    ld a, [tKnown]
    and a
    ld a, [tRank]
    jr nz, .known
    ; 図鑑になし：1 x5、2 x2、3 そのまま、4 /2、5 /5、6 /16
    cp 1
    jr nz, .n2
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    jr .judge
.n2 cp 2
    jr nz, .n3
    add hl, hl
    jr .judge
.n3 cp 3
    jr z, .judge
    cp 4
    jr nz, .n5
    srl h
    rr l
    jr .judge
.n5 cp 5
    jr nz, .n6
    ld a, 5
    call $21DC
    jr .judge
.n6 ld b, 4
.sh srl h
    rr l
    dec b
    jr nz, .sh
    jr .judge
.known
    ; 図鑑にあり：1-2 /4、3-5 /8、6 /20
    cp 3
    jr c, .k4
    cp 6
    jr c, .k8
    ld a, 20
    call $21DC
    jr .judge
.k4 ld b, 2
    jr .ksh
.k8 ld b, 3
.ksh
    srl h
    rr l
    dec b
    jr nz, .ksh
.judge
    ld a, h
    and a
    jr nz, .full
    ld a, l
    cp 10
    jr c, .z0
    cp 40
    jr c, .z1
    cp 70
    jr c, .z2
.full
    ld a, 3
    ret
.z0 xor a
    ret
.z1 ld a, 1
    ret
.z2 ld a, 2
    ret
.none
    ld a, $FF
    ret

; ---------------------------------------------------------------
; 敵 tK が図鑑に載っているか（A=0 なし）
DexKnown:
    ld a, [tK]
    add 4
    ld e, a
    ld d, 0
    ld hl, wSpec
    add hl, de
    ld a, [hl]
    ld hl, wDex
    jp $2A4D

; 次の、いる敵へ
NextSel:
    ld b, 3
.l
    ld a, [tSel]
    inc a
    ld hl, tN
    cp [hl]
    jr c, .s
    xor a
.s
    ld [tSel], a
    ld e, a
    ld d, 0
    ld hl, wStat + 4
    add hl, de
    ld a, [hl]
    and a
    ret z
    dec b
    jr nz, .l
    ret

; えらんだ敵の弱点：上の段に メギイバデヒほふ、下の段に ー△○◎（耐性なし〜強い）
DrawWeak:
    ld a, [tSel]
    ld hl, tN
    cp [hl]
    ret nc
    ld [tK], a
    ld e, a
    ld d, 0
    ld hl, wStat + 4
    add hl, de
    ld a, [hl]
    and a
    ret nz
    ld a, [tList]
    ld l, a
    ld a, [tList+1]
    ld h, a
    add hl, de
    ld a, [hl]
    ld [tCol], a
    ; 担当BT：出す所（行11〜12、列 tCol-1 から8つ）に窓の線・字（$70 以上で E0 でないタイル）があれば出さない
    ; （作戦・道具・こうげき／とくぎ／ぼうぎょ などの窓に重なっていた）
    dec a
    ld e, a
    ld d, 0
    ld hl, wBuf + 11*32
    add hl, de
    ld c, 2
.wrow
    ld b, 8
    push hl
.wcol
    ld a, [hl+]
    cp $E0
    jr z, .wok
    cp $70
    jr c, .wok
    pop hl
    ret
.wok
    dec b
    jr nz, .wcol
    pop hl
    ld de, 32
    add hl, de
    dec c
    jr nz, .wrow
    ; y（行11）
    ld a, 88 + 16
    ld b, a
    ldh a, [rSCY]
    ld c, a
    ld a, b
    sub c
    ld d, a
    ; x（枠の左より1文字左から8文字）
    ld a, [tCol]
    add a, a
    add a, a
    add a, a
    ld b, a
    ldh a, [rSCX]
    ld c, a
    ld a, b
    sub c
    ld e, a
    ld b, 20
.r1
    ld a, 1
    call PutSprite
    ret c
    ld a, e
    add 8
    ld e, a
    inc b
    ld a, b
    cp 28
    jr c, .r1
    ; 下の段
    ld a, d
    add 8
    ld d, a
    ld a, e
    sub 64
    ld e, a
    ld a, [tK]
    add 4
    ld c, a
    ld b, 0
    ld hl, wSpec
    add hl, bc
    ld l, [hl]
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld bc, ResTab
    add hl, bc
    ld b, 8
.r2
    push bc
    ld a, [hl+]
    push hl
    and 3
    add 28
    ld b, a
    ld a, 1
    call PutSprite
    pop hl
    pop bc
    ret c
    ld a, e
    add 8
    ld e, a
    dec b
    jr nz, .r2
    ret

BitMask: db $80, $40, $20, $10, $08, $04, $02, $01

; ---------------------------------------------------------------
; タイルが VRAM に無ければ書く（CGB はバンク1 のタイル0-、GB はバンク0 のタイル$30-）
EnsureTiles:
    ld a, [wCGB]
    and a
    jr z, .dmg
    xor a
    ld [tBase], a
    ldh a, [rVBK]
    and 1
    ld [tVBK], a
    ld a, 1
    ldh [rVBK], a
    ld hl, $8000
    call CheckSig
    jr z, .cgbok
    ld hl, $8000
    call LoadTiles
.cgbok
    ld a, [tVBK]
    ldh [rVBK], a
    ret
.dmg
    ld a, $30
    ld [tBase], a
    ld hl, $8300
    call CheckSig
    ret z
    ld hl, $8300
    jp LoadTiles

; hl = タイル0 の場所。しるしが合えば Z
CheckSig:
    push hl
    ld de, 6
    add hl, de
    call ReadV
    cp SIG0
    jr nz, .bad
    call ReadV
    cp SIG1
    jr nz, .bad
    pop hl
    ld de, LASTTILE*16 + 6
    add hl, de
    call ReadV
    cp SIG2
    ret nz
    call ReadV
    cp SIG3
    ret
.bad
    pop hl
    ret

ReadV:
    di
.w
    ldh a, [rSTAT]
    bit 1, a
    jr nz, .w
    ld a, [hl+]
    ei
    ret

LoadTiles:
    ld de, TileData
    ld bc, NTILEBYTES
.l
    ld a, [de]
    inc de
    push af
    di
.w
    ldh a, [rSTAT]
    bit 1, a
    jr nz, .w
    pop af
    ld [hl+], a
    ei
    dec bc
    ld a, b
    or c
    jr nz, .l
    ret

TileData:
INCLUDE "90_tiles_data.inc"

ResTab:                     ; 種類ごとに8つ（メラ ギラ イオ バギ デイン ヒャド ほのお ふぶき の耐性 0-3）
INCLUDE "90_res.inc"

; ---------------------------------------------------------------
; 担当J2（59）：他国マスターと戦う前に、相手のモンスターの名前とレベルを見せる
;  台本で あいさつのあと メッセージ 0A09 を出す → MInfo が手持ちを決めて DA03-DA08 に書き、文を DC41 に作る。
;  そのあとの FF52 → MPre：決めてあれば（DA02=$A5・DA09=$5A）そのまま、なければ元と同じに決める。
;  どちらのあとも元の 04:6A28（DA02=2・C8EB bit6 など）へ戻る。
DEF MTAB   EQU $7000        ; 93_masterinfo.py が書く：敵 160〜1DF の 16バイトずつ [レベル, 名前…, F0]
DEF MBUF   EQU $DC41        ; 文の置き場（担当M・C と同じ。戦闘で上書きされる）

MPre:
    ld a, [$DA02]
    cp $A5
    jr nz, Roll
    ld a, [$DA09]
    cp $5A
    jr nz, Roll
    xor a
    ld [$DA02], a           ; しるしを消す（このあと 6A28 で 2 になる）
    ld [$DA09], a
    ld hl, MBUF             ; 文の置き場を 0 に戻す（担当M と同じ）
    ld b, 80
.c  ld [hl+], a
    dec b
    jr nz, .c
    ret

Roll:                       ; 元の 04:69A9-6A27 と同じ（手持ち3匹のレベルの和で表を選び、乱数で3体）
    ld bc, 0
    ld a, [$CA8E]
    call .lv
    ld a, [$CA8F]
    call .lv
    ld a, [$CA90]
    call .lv
    ld l, c
    ld h, b
    inc hl
    ld a, $14
    call $21DC
    ld a, l
    cp 7
    jr c, .t
    ld a, 7
.t  add a, a
    ld hl, .base
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, $DA03
    ld b, 3
.e  push bc
    push hl
    push de
    call $16A3
    pop de
    pop hl
    ld a, [$C899]
    and $0F
    add a, l
    ld [de], a
    inc de
    ld a, 0
    adc a, h
    ld [de], a
    inc de
    pop bc
    dec b
    jr nz, .e
    ret
.lv cp $FF
    ret z
    push bc
    ld hl, $CB0C
    call $260A
    pop bc
    ld a, [hl]
    add a, c
    ld c, a
    ld a, 0
    adc a, b
    ld b, a
    ret
.base dw $0160, $0170, $0180, $0190, $01A0, $01B0, $01C0, $01D0

MInfo:
    ld a, [$DA02]           ; 担当MS：「たたかわない」を選んで また話しかけたときは、前に決めた手持ちのまま（しるしが残っていれば決め直さない）
    cp $A5
    jr nz, .roll
    ld a, [$DA09]
    cp $5A
    jr z, .have
.roll
    call Roll
.have
    ld a, $A5
    ld [$DA02], a
    ld a, $5A
    ld [$DA09], a
    ld hl, MBUF
    ld de, sAite            ; あいての モンスター
    call MCopy
    ld de, $DA03
    ld b, 0                 ; 何体目か
.n  ld a, b
    cp 1
    jr nz, .nl
    ld a, $FA               ; 1体目のあと ▽ で次のページ（1ページ2行）
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
.nl ld a, $EF               ; 改行
    ld [hl+], a
    ld a, $EE
    ld [hl+], a
    push bc
    ld a, [de]
    inc de
    ld c, a
    ld a, [de]
    inc de
    push de
    ld b, a                 ; BC = 敵の番号
    ld a, c
    sub $60
    ld c, a
    ld a, b
    sbc a, $01
    jr nz, .unk             ; 160〜1DF 以外は ？？？？
    ld a, c
    cp $80
    jr nc, .unk
    push hl
    ld l, c
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, MTAB
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ld a, [de]              ; レベル
    inc de
    ld c, a
    call MCopy              ; 名前
    ld a, $90
    ld [hl+], a
    ld de, sLv
    call MCopy
    ld a, c
    call MNum
    jr .nx
.unk
    ld de, sUnk
    call MCopy
.nx pop de
    pop bc
    inc b
    ld a, b
    cp 3
    jr nz, .n
    ld a, $F7
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    ret

MCopy:                      ; DE の文字列（F0 まで）を HL へ
    ld a, [de]
    cp $F0
    ret z
    ld [hl+], a
    inc de
    jr MCopy

MNum:                       ; A（0〜99）を 1〜2けたで HL へ
    ld b, 0
.t  cp 10
    jr c, .o
    sub 10
    inc b
    jr .t
.o  ld c, a
    ld a, b
    or a
    jr z, .u
    ld [hl+], a
.u  ld a, c
    ld [hl+], a
    ret

sAite: db $24,$25,$37,$3D,$90,$7E,$8C,$67,$6A,$9C,$F0   ; あいての モンスター
sLv:   db $88,$78,$8D,$87,$F0                         ; レベル
sUnk:  db $98,$98,$98,$98,$F0                         ; ？？？？

; 214：FF29 で作った記録は名前が 00（「0000」と出る）なので、名前が空の わたぼう（種類 6D）に「わたぼう」と付ける
NameNiji:
    ld hl, $CAC1
    ld b, 20
.l  ld a, [hl]
    or a
    jr z, .nx
    push hl
    ld de, 9
    add hl, de
    ld a, [hl]
    pop hl
    cp $6D
    jr nz, .nx
    push hl
    inc hl
    ld a, [hl+]
    or [hl]
    pop hl
    jr nz, .nx
    inc hl
    ld de, sNiji
    ld c, 8
.c  ld a, [de]
    ld [hl+], a
    inc de
    dec c
    jr nz, .c
    ret
.nx ld de, $95
    add hl, de
    dec b
    jr nz, .l
    ret
sNiji: db $53, $33, $42, $8D, $26, $F0, $F0, $F0   ; わたぼう

; ---------------------------------------------------------------
; 担当V3：50:6D56（C500 を VRAM の地図へ写す。行ごとに待つので そのあいだ 6A:01 は動かない）の前に呼ばれる。
; 元のゲームは 全滅・にげる などで 50:6E16（C500 を空白に）のあと 敵の絵（50:7014）を描かずに写すので、
; 前のフレームのゲージ・ハート・本・印が 絵の消えた所に4〜6コマ残っていた。
; 敵 k の枠の左上（C500 の行6・列 tList[k]）が k*$24 でないか、ゲージの所（行12）が空白でなければ（窓がかかる）、x の中心が その敵にいちばん近い 自分のスプライトを OAM の写しから消す。
; 50:6D56 の間は OAM の転送が止まるので 本物の OAM（FE00〜）も VBlank の間に写しに合わせる。WRAM は使わない。A・HL・BC・DE は壊す（50 側で戻す）
Orphan:
    ld a, [$C88A]
    cp 2
    ret nz
    ld a, [tN]
    and a
    ret z
    cp 4
    ret nc
    ld c, 0             ; 絵の消えた敵のビット
    ld b, 0             ; k
.ek
    ld a, [tList]
    add b
    ld l, a
    ld a, [tList+1]
    adc 0
    ld h, a
    ld e, [hl]          ; 列
    ld d, 0
    ld hl, wBuf + 6*32
    add hl, de
    ld a, b
    add a, a
    add a, a
    ld d, a
    add a, a
    add a, a
    add a, a
    add d               ; $24*k
    cp [hl]
    jr nz, .gone
    ; 本・ゲージ・ハートの所（行12、Span と同じ列）が空白でなければ（窓がかかる）、6A:01 の DrawOne と同じく出さない
    ld de, 6*32
    add hl, de
    ld d, 5
    ld a, [tMode]
    and a
    jr z, .blank
    inc hl
    dec d
.blank
    ld a, [hl+]
    cp $E0
    jr nz, .gone
    dec d
    jr nz, .blank
    jr .next
.gone
    push bc
    ld a, 1
    inc b
.s
    dec b
    jr z, .sd
    add a, a
    jr .s
.sd
    pop bc
    or c
    ld c, a
.next
    inc b
    ld a, [tN]
    cp b
    jr nz, .ek
    ld a, c
    and a
    ret z
    ld hl, $C000
    ld b, 40
.sp
    ld a, [hl]
    and a
    jr z, .spn
    push hl
    inc hl
    inc hl
    ld a, [wCGB]
    and a
    jr z, .dmg
    inc hl
    bit 3, [hl]         ; CGB：VRAM バンク1 のタイル＝自分のもの
    jr z, .no
    jr .mine
.dmg
    ld a, [tBase]
    ld d, a
    ld a, [hl]
    sub d
    cp LASTTILE + 1     ; GB：タイル tBase〜tBase+LASTTILE
    jr nc, .no
.mine
    pop hl
    push hl
    inc hl
    ld d, [hl]          ; x
    ldh a, [rSCX]
    add d
    add 4
    ld d, a             ; 中心
    call Owner          ; a = 敵の番号
    ld e, a
    inc e
    ld a, c
.t
    dec e
    jr z, .td
    srl a
    jr .t
.td
    bit 0, a
    jr z, .no
    pop hl
    push hl
    ld [hl], 0          ; 写しの y=0
.no
    pop hl
.spn
    inc hl
    inc hl
    inc hl
    inc hl
    dec b
    jr nz, .sp
    ; このあと 50:6D56 は行ごとに待ち、その間 VBlank の OAM の転送が止まるので、本物の OAM も写しに合わせる。
    ; 描いている途中に消すと1コマだけ一部が残って見えるので、VBlank（LY 144〜150）に入ってからまとめて消す
    di
.vw
    ldh a, [$FF44]
    cp 144
    jr c, .vw
    cp 151
    jr nc, .vw
    ld hl, $C000
    ld de, $FE00
    ld b, 40
.vs
    ld a, [hl]
    and a
    jr nz, .vn
    ld [de], a          ; 写しで消えている所は 本物も y=0
.vn
    ld a, l
    add 4
    ld l, a
    ld e, a
    dec b
    jr nz, .vs
    ei
    ret

; d = 中心の x → a = いちばん近い敵の番号（列はふえる順なので、距離がふえ始めた所の1つ前）。b・c・hl はそのまま
Owner:
    push bc
    push hl
    ld a, [tList]
    ld l, a
    ld a, [tList+1]
    ld h, a
    ld a, [tN]
    ld b, a
    ld c, 0
    ld e, $FF
.o
    ld a, [hl+]
    add a, a
    add a, a
    add a, a
    add 32
    sub d
    jr nc, .p
    cpl
    inc a
.p
    cp e
    jr nc, .r
    ld e, a
    inc c
    dec b
    jr nz, .o
.r
    ld a, c
    dec a
    pop hl
    pop bc
    ret

; ---------------------------------------------------------------
; 担当BU：戦闘アニメの絵を読み込む所（50:40B8〜 の DA80=1 の状態：ld hl,$8000 / call $194A / DA80=2）の代わり。DE＝絵の場所（そのまま渡す）。
; 白黒GB は 自分のスプライトのタイル（バンク0 の $30〜）と アニメの絵（$8300〜）が同じ所なので、読み込みの間（何フレームか、6A:01 は動かない）
; 前のフレームの ゲージ・ハート・本・弱点・効きめの印 が 書きかわっていく絵で表示され、ハートから順に欠けたり 別の絵になったりしていた。
; 読み込む前に 自分のスプライトを OAM の写しと本物の OAM（VBlank の間）から消す。カラーは バンク1 なので何もしない（前と同じ）
AnimLoad:
    ld a, [wCGB]
    and a
    jr nz, .load
    push de
    ld hl, $C000
    ld b, 40
    ld a, [tBase]
    ld d, a
.sp
    inc hl
    inc hl
    ld a, [hl]          ; タイル
    dec hl
    dec hl
    sub d
    cp LASTTILE + 1
    jr nc, .nx
    ld [hl], 0          ; 写しの y=0
.nx
    ld a, l
    add 4
    ld l, a
    dec b
    jr nz, .sp
    ; 本物の OAM：読み込みの間は VBlank の転送が止まるので、いま出ている自分のスプライト（タイルで見る）を消す。
    ; 写しの同じ所に ゲームが次のスプライトを入れていることがあるので、写しではなく 本物の中身で見る
    ld a, [tBase]
    ld d, a
    di
    ldh a, [$FF40]
    bit 7, a
    jr z, .off          ; 画面が消えていれば いつでも書ける（LY が動かないので待たない）
.vw0
    ldh a, [$FF44]      ; VBlank の頭（LY=144）から始める（40個を消すのに 5行ほどかかる）
    cp 144
    jr nc, .vw0
.vw
    ldh a, [$FF44]
    cp 144
    jr nz, .vw
.off
    ld hl, $FE02
    ld b, 40
.vs
    ld a, [hl]
    sub d
    cp LASTTILE + 1
    jr nc, .vn
    dec hl
    dec hl
    ld [hl], 0          ; y=0
    inc hl
    inc hl
.vn
    ld a, l
    add 4
    ld l, a
    dec b
    jr nz, .vs
    ei
    pop de
.load
    ld hl, $8000
    call $194A          ; 元の読み込み（バンク5A。もどり先は $4000 のバンク番号＝6A）
    ld a, 2
    ld [$DA80], a
    ret

