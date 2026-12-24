; 担当F：セーブまわり（バンク $67）
;  - チェックサム：管理ブロック BFC8-BFFF（ほかの担当の設定など）を数えない
;  - 14 旅の扉の中断
; rst $10（H=$67, L=番号）で呼ぶ。A と HL は壊れる。
; ※ SRAM B124-BCC7 は「とうみん」の20匹の置き場（12:5FFE などが使う）。空きではない

DEF RAMG     EQU $0100
DEF SaveAll  EQU $24F7
DEF PlaySfx  EQU $1EFF
DEF ShowMsg  EQU $0D5A

SECTION "bank67", ROMX[$4000], BANK[$67]
    db $67
    dw Nop0         ; 0
    dw Suspend      ; 1 中断（扉の中のメニューから）
    dw Nop0         ; 2
    dw Checksum     ; 3 チェックサム（00:24DD の代わり）
    dw IsFavorite   ; 4 おきにいりか：C = 記録の番号(0-19) → A=1/0（Z=おきにいりでない）
    dw ToggleFav    ; 5 おきにいりを付け外し：C = 記録の番号 → A=新しい値
    dw SetFav       ; 6 おきにいりを決める：C = 番号, B = 1/0
    dw FarmKeys     ; 7 担当F3：ようすをみる の一覧で SELECT=並べ替え START=おきにいり（12:7E00 から）
    dw FarmRelease  ; 8 担当F3：わかれにきた で A：おきにいりなら断る → C=1（12:7E13 から）
    dw FarmMark     ; 9 担当F3：一覧の下の窓：E=記録の番号。おきにいりなら P の場所に★（12:7E08 から）

Nop0:
    ret

; ---------------------------------------------------------------
; チェックサム：DE = $4638 + A002〜BFC7 の和
; 元は A002〜BFFF。BFC8-BFFF（元のゲームは使わず、いつも 0）は設定の置き場にするので数えない。
; 元のセーブではここが 0 なので、値は元と同じ（元のセーブもそのまま読める）
Checksum:
    ld a, $0A
    ld [RAMG], a
    ld de, $4638
    ld hl, $A002
    ld bc, $BFC8-$A002
.sum
    ld a, [hl+]
    add e
    ld e, a
    jr nc, .nc
    inc d
.nc
    dec bc
    ld a, b
    or c
    jr nz, .sum
    xor a
    ld [RAMG], a
    ret

; ---------------------------------------------------------------
; 中断：旅の扉の中なら、その場でセーブする。次に「つづき」を選ぶと、この階から1回だけ続けられる
; （元のゲームに入っていたが使われていなかった 15:4442 の仕組みを使う。2回目はお城に戻される）
Suspend:
    ld a, [$C969]           ; 旅の扉の中か
    or a
    ret z
    xor a
    ld [$D9E7], a           ; 「つづきから再開したことがある」を消す
    di
    call SaveAll
    ei
    ld a, $59               ; セーブの音
    jp PlaySfx

; ---------------------------------------------------------------
; 69 おきにいり（FAVORITE）
; モンスターの記録（CAC1+番号×$95）には空いているビットがないので、SRAM BFC8+番号（20バイト）に
; その記録の「しるし」（Sig）を置く。いまの記録の Sig と同じならおきにいり。0 = おきにいりでない。
; 記録が入れ替わったり消えたりすると Sig が合わなくなるので、自然に外れる（預ける・引き取る・配合・別れるでフックはいらない）。
; 並べ替え（19）では記録と一緒に動かす。
DEF FAV      EQU $BFC8

; HL = 記録の先頭（C = 番号）。A/DE が壊れる
RecAddr:
    push bc
    ld hl, $CAC1
    ld de, $95
    ld a, c
    or a
    jr z, .e
.l
    add hl, de
    dec a
    jr nz, .l
.e
    pop bc
    ret

; A = 記録 C の Sig（+09 種類、+14〜+28 親の情報、+64〜+67）。0 にはならない
Sig:
    call RecAddr
    push bc
    ld b, 0
    ld de, $09
    add hl, de
    ld a, [hl]
    add b
    ld b, a
    ld de, $14-$09
    add hl, de
    ld c, $28-$14+1
.l1
    ld a, [hl+]
    add b
    rlca
    ld b, a
    dec c
    jr nz, .l1
    ld de, $64-$29
    add hl, de
    ld c, 4
.l2
    ld a, [hl+]
    add b
    rlca
    ld b, a
    dec c
    jr nz, .l2
    ld a, b
    pop bc
    or a
    ret nz
    inc a
    ret

IsFavorite:
    ld a, c
    cp 20
    jr nc, .no
    call Sig
    ld b, a
    ld a, $0A
    ld [RAMG], a
    ld hl, FAV
    ld a, l
    add c
    ld l, a
    ld a, [hl]
    ld e, a
    xor a
    ld [RAMG], a
    ld a, e
    cp b
    jr nz, .no
    ld a, 1
    or a
    ret
.no
    xor a
    ret

ToggleFav:
    call IsFavorite
    ld b, 1
    jr z, SetFav
    ld b, 0
    ; そのまま SetFav へ
SetFav:
    ld a, c
    cp 20
    jr nc, .r
    ld a, b
    or a
    jr z, .clr
    call Sig
.clr
    ld e, a
    ld a, $0A
    ld [RAMG], a
    ld hl, FAV
    ld a, l
    add c
    ld l, a
    ld [hl], e
    xor a
    ld [RAMG], a
    ld a, e
    or a
    ret z
    ld a, 1
    ret
.r
    xor a
    ret


; ===============================================================
; 担当F3：牧場の並べ替え（19）・おきにいりの付け外しと★（69）
; 牧場（バンク12）の一覧から rst $10 で呼ばれる。バンク12 の処理は FARCALL（00:00E0、B=バンク HL=番地、A が壊れる）で呼ぶ
DEF FARCALL  EQU $00E0
DEF SortMode EQU $DECC      ; 次に使う並べ方 0=けいとう 1=レベル 2=なまえ（セーブしない）
DEF REC      EQU $CAC1
DEF RECLEN   EQU $95
DEF PARTY_N  EQU $CA8D
DEF PARTY    EQU $CA8E
DEF CURSOR   EQU $C8E2
DEF PAGE     EQU $C8E3
DEF CATEG    EQU $C8DB
DEF LIST     EQU $C0D8
DEF SaveMon  EQU $2566
DEF Message  EQU $0EC5

; A = 一覧のカーソルの記録の番号（FF = なし）。HL・B が壊れる
CursorSlot:
    ld a, [PAGE]
    add a
    add a
    ld b, a
    ld a, [CURSOR]
    and $7F
    add b
    ld hl, LIST
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl]
    ret

; 一覧と下の窓を描き直す（ようすをみる の 58DB〜 と同じ）
Redraw:
    ld b, $12
    ld hl, $56C0            ; LIST を作り直す
    call FARCALL
    ld b, $12
    ld hl, $568A            ; 数 C8E9
    call FARCALL
    ld b, $12
    ld hl, $576B            ; 名前の列
    call FARCALL
RedrawInfo:
    ld a, [CATEG]
    and 1
    ret nz                  ; タマゴの一覧は下の窓なし
    ld b, $12
    ld hl, $4A06
    call FARCALL
    ld b, $12
    ld hl, $4A20
    call FARCALL
    ld b, $12
    ld hl, $40E5
    jp FARCALL

FarmKeys:
    ld a, [$C846]
    bit 2, a
    jr nz, .sort
    bit 3, a
    ret z
    ; --- START：おきにいりの付け外し
    call CursorSlot
    cp $FF
    ret z
    ld c, a
    call ToggleFav
    push af
    ld a, $59
    call PlaySfx
    call RedrawInfo
    pop af
    or a
    ld hl, $0A04            ; おきにいりに したぞ
    jr nz, .msg
    ld hl, $0A05            ; はずしたぞ
.msg
    jp Message
.sort
    ld a, $59
    call PlaySfx
    ld a, [SortMode]
    cp 3
    jr c, .m
    xor a
    ld [SortMode], a
.m
    call SortFarm
    di
    call SaveMon            ; 並べた順をセーブにも書く（おきにいりの印と合わせる）
    ei
    call Redraw
    ld a, [SortMode]
    ld l, a
    inc a
    cp 3
    jr c, .n
    xor a
.n
    ld [SortMode], a
    ld h, $0A
    inc l                   ; 0A01-0A03
    jp Message

; わかれにきた：カーソルの子が おきにいりなら 断る（C=1）
FarmRelease:
    call CursorSlot
    ld c, 0
    cp $FF
    ret z
    ld c, a
    call IsFavorite
    ld c, 0
    ret z
    ld hl, $0A06
    call Message
    ld c, 1
    ret

; 一覧の下の窓：E = 記録の番号。てもちでなく おきにいりなら、P の場所（C500+$172）に★（タイル 7F に描く）
FarmMark:
    ld c, e                 ; 番号は E で受け取る（rst $10 は BC を壊す）
    ld a, c
    cp 20
    ret nc
    call RecAddr
    ld a, [hl]
    cp 2
    ret z                   ; てもちは P のまま
    or a
    ret z
    call IsFavorite
    ret z
    ld hl, $C827            ; 文字を描く場所を退避
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a
    push de
    ld a, [hl+]
    ld e, a
    ld a, [hl]
    ld d, a
    push de
    ld a, $AC               ; ★
    ld [$C180], a
    ld a, $F0
    ld [$C181], a
    ld a, $F0
    ld [$C827], a
    ld a, $97
    ld [$C828], a
    ld a, 1
    ld [$C829], a
    ld [$C82A], a
    ld a, 2
    ld [$C822], a
    xor a
    ld [$C823], a
    ld hl, $4102
    rst $10
    pop de
    ld a, e
    ld [$C829], a
    ld a, d
    ld [$C82A], a
    pop de
    ld a, e
    ld [$C827], a
    ld a, d
    ld [$C828], a
    ld a, $7F               ; タイル 7F（97F0。牧場の画面では使われていない。6A は牧場の絵が使う）
    ld [$C500+$172], a
    ret

; ---------------------------------------------------------------
; 並べ替え：てもちの子は前（てもちの順）に寄せ、残りを SortMode の順に並べる。空きは後ろ
; 記録を入れ替えるときは おきにいりの印（BFC8+番号）も一緒に入れ替える
SortFarm:
    ; 1) てもちを前へ
    ld c, 0
.party
    ld a, [PARTY_N]
    cp c
    jr z, .sel
    jr c, .sel
    ld hl, PARTY
    ld a, l
    add c
    ld l, a
    ld a, [hl]              ; p = PARTY[c]
    cp c
    jr z, .pnext
    cp 20
    jr nc, .pnext
    ld b, a
    push bc
    call SwapRec            ; 記録 c と p を入れ替え
    pop bc
    ; PARTY の中で c を指すものを p に
    ld hl, PARTY
    ld a, [PARTY_N]
    ld e, a
.fix
    ld a, [hl]
    cp c
    jr nz, .fx
    ld [hl], b
.fx
    inc hl
    dec e
    jr nz, .fix
    ld hl, PARTY
    ld a, l
    add c
    ld l, a
    ld [hl], c
.pnext
    inc c
    jr .party
    ; 2) 選んで並べる（c = 始め）
.sel
    ld a, c
    cp 19
    ret nc
    ld b, c                 ; b = いちばん小さい番号
    ld e, c
.inner
    inc e
    ld a, e
    cp 20
    jr nc, .put
    push bc
    push de
    ld c, b
    ld b, e
    call Less               ; 記録 b < 記録 c なら CY
    pop de
    pop bc
    jr nc, .inner
    ld b, e
    jr .inner
.put
    ld a, b
    cp c
    jr z, .nx
    push bc
    call SwapRec
    pop bc
.nx
    inc c
    jr .sel

; 記録 B と C を入れ替える（おきにいりの印も）
SwapRec:
    push bc
    ld a, b
    call RecA
    push hl
    ld a, c
    call RecA
    pop de                  ; DE = 記録 B、HL = 記録 C
    ld b, RECLEN
.l
    ld a, [de]
    ld c, [hl]
    ld [hl+], a
    ld a, c
    ld [de], a
    inc de
    dec b
    jr nz, .l
    pop bc
    ld a, $0A
    ld [RAMG], a
    ld hl, FAV
    ld a, l
    add b
    ld l, a
    ld d, h
    ld e, l                 ; DE = FAV+B
    ld hl, FAV
    ld a, l
    add c
    ld l, a                 ; HL = FAV+C
    ld a, [de]
    ld b, [hl]
    ld [hl], a
    ld a, b
    ld [de], a
    xor a
    ld [RAMG], a
    ret

; HL = 記録 A の先頭（DE が壊れる）
RecA:
    ld hl, REC
    ld de, RECLEN
    or a
    ret z
.l
    add hl, de
    dec a
    jr nz, .l
    ret

; 記録 B が 記録 C より前に来るなら CY。空き（+00=0）はいちばん後ろ
Less:
    ld a, b
    call RecA
    push hl
    ld a, c
    call RecA
    pop de                  ; DE = B、HL = C
    ld a, [de]
    or a
    ret z                   ; B が空き → NC
    ld a, [hl]
    or a
    scf
    ret z                   ; C が空き → CY
    ld a, [SortMode]
    or a
    jr z, .kind
    dec a
    jr z, .level
    ; なまえ（+01〜+08 を前から比べる）
    inc de
    inc hl
    ld b, 8
.nm
    ld a, [de]
    cp [hl]
    ret c
    jr nz, .ncy
    inc de
    inc hl
    dec b
    jr nz, .nm
.ncy
    and a
    ret
.kind                       ; 種類（+09）の小さい順、同じならレベルの高い順
    push de
    push hl
    ld bc, $09
    add hl, bc
    ld a, [hl]
    ld h, d
    ld l, e
    add hl, bc
    cp [hl]                 ; C の種類 と B の種類
    pop hl
    pop de
    jr z, .lvl2
    ccf                     ; B < C なら CY
    ret c
    and a
    ret
.lvl2
.level                      ; レベル（+4B）の高い順、同じなら種類の小さい順
    push de
    push hl
    ld bc, $4B
    add hl, bc
    ld a, [hl]              ; C のレベル
    ld h, d
    ld l, e
    add hl, bc
    cp [hl]                 ; C のレベル - B のレベル
    pop hl
    pop de
    ret c                   ; B のレベルが高い → CY
    jr nz, .ncy2
    ld a, [SortMode]
    or a
    jr z, .ncy2             ; けいとう順で種類もレベルも同じ
    ld bc, $09
    add hl, bc
    ld a, [hl]
    ld h, d
    ld l, e
    add hl, bc
    cp [hl]
    jr z, .ncy2
    ccf
    ret c
.ncy2
    and a
    ret
