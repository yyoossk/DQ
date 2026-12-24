; 担当NM：モンスターじいさん・牧場の一覧の小窓に、ニックネームとは別に「種族名」（本来の名前）を出す（バンク7D）
; 7D:01 Main：D=0 配合の1ぴきめ（0A:4EFB の窓。担当U の 0A:7EE0 から）
;               D=2 配合のあいて（0A:51E9 の窓。担当U の 0A:7EF0 から）
;               D=1 牧場の一覧（12:472F の窓。担当U の 12:7DE0 から。E=記録の番号）
;               → まず担当U の 72:01（＋値・限界Lv）を呼んでから、種族名を足す
;             D=3 せいべつ の一覧（担当GX の 7C DrawSide の最後から。E=記録の番号、C8DD=2 なら とうみん＝SRAM）
; 種族名＝記録+09 の種類の名前（バンク40 の名前の表 391+種類 番目と同じもの。F9_species.py が NameTab に写す）
; 字は 41:02（C822=2：C180 の文字列）で 9マス（タイル9枚）に描く。文字の描き手の状態 C822-C839 はスタックに取っておく
; タイル：じいさん（0A・7C）＝4C-54（あいての画面の2匹目は 55-5D、生まれる子は 80-88・NEW 48-4A：担当HY／担当PV）、牧場（12）＝6A-72
;   ほこら（地図9）の地図の絵は 00-2B だけ、牧場（地図4）は 00-5A だけ。じいさん・牧場の窓の字（40-4B・60-7F・80-AF・B0-D6）とも重ならない

DEF RECIDX EQU $260A   ; A=番号, HL=欄 → HL
DEF SRAMRD EQU $24BD   ; A=[HL]（SRAM）
DEF BUF    EQU $C500
DEF STR    EQU $C180

DEF T_JI   EQU $4C     ; じいさん：1ぴきめ（とせいべつ）
DEF T_JI2  EQU $55     ; じいさん：あいて
DEF T_FARM EQU $6A     ; 牧場
DEF T_CHILD EQU $80    ; 担当HY：あいての画面の 生まれる子の種族名（80-88）
DEF T_NEW  EQU $48     ; 担当HY：その「NEW」（48-4A。予告の窓の NEW と同じ所。じいさんの窓を描くたびに 担当GX が 48-4B を描き直す。
                        ; $40 より小さいタイルは 人の絵が窓の上に出るので使わない（00:13B0）。9B-9E は「きろく」の窓の「マスター」なので使わない）

SECTION "bank7d", ROMX[$4000], BANK[$7D]
    db $7D
    dw DoNothing, Main, JoinSp

DoNothing:
    ret

Main:
    ld a, d
    cp 3
    jp z, ModeGx
    push de
    ld hl, $7201           ; 担当U の Draw（D・E をそのまま渡す）
    rst $10
    pop de
    ld a, d
    cp 2
    jp z, ModeMate
    or a
    jp nz, ModeFarm
    ; ---- 0：配合の1ぴきめ。窓（行8〜12）の空いている行10 に種族名
    ld a, [$C8E3]
    ld b, a
    ld a, [$C8E2]
    call ListIdx           ; E=番号
    ld hl, BUF + 10*32 + 10
    ld c, T_JI
    jp WramLine

; ---- 2：配合のあいて。担当U が 行6〜12 にした窓を 行4 まで上へのばして 並べ直す（担当HY）：
;   行5 1ぴきめ L・名前（種族名・＋値は前の画面で見たので出さない）
;   行6 あいて L・名前／行7 その種族名／行8 その＋値・限界（担当U のまま）
;   行9 区切りの線（いちども なかまに していない子なら 右に「NEW」）
;   行10 生まれる子の種族名（ひみつの まものは ？？？？）／行11 その＋値・限界（63:09 ChildOf：予告・配合と同じ 16:03）
;   （行0〜4 の右は つよさ／けってい の小窓が出る所。小窓の下の線が この窓の上の線に重なるだけで、行5 から下は隠れない）
ModeMate:
    ld hl, BUF + 7*32 + 9      ; 1ぴきめ L・名前（担当U が行7 に写したもの）→ 行5
    ld de, BUF + 5*32 + 9
    call Copy11
    ld hl, BUF + 10*32 + 9     ; あいて L・名前 → 行6
    ld de, BUF + 6*32 + 9
    call Copy11
    ld hl, BUF + 11*32 + 9     ; あいて ＋値・限界 → 行8
    ld de, BUF + 8*32 + 9
    call Copy11
    ld hl, BUF + 4*32 + 9
    call TopLine
    ld hl, BUF + 7*32 + 9
    call Side11
    ld hl, BUF + 10*32 + 9
    call Side11
    ld hl, BUF + 11*32 + 9
    call Side11
    ld hl, BUF + 9*32 + 9      ; 区切りの線
    ld a, $FE
    ld [hl+], a
    ld b, 9
    ld a, $EF
.sep
    ld [hl+], a
    dec b
    jr nz, .sep
    ld a, $FF
    ld [hl], a
    ld a, [$C8E5]
    ld b, a
    ld a, [$C8E4]
    call ListIdx               ; E=あいて
    push de
    ld hl, BUF + 7*32 + 10
    ld c, T_JI2
    call WramLine
    pop de
    ld a, e
    cp $16
    ret nc
    ld a, [$C8E8]
    ld d, a
    ld hl, $6309               ; 63:09 ChildOf → DA71・DA77, E=限界, D=しるし
    rst $10
    push de
    bit 0, d
    jr z, .nonew
    ld hl, BUF + 9*32 + 16
    ld a, T_NEW
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl], a
    ld hl, sNEW
    ld de, $9000 + T_NEW*16
    ld b, 3
    call DrawTxt
.nonew
    pop de
    push de
    ld hl, BUF + 10*32 + 10
    ld a, T_CHILD
    ld b, 9
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
    bit 1, d
    jr z, .named
    ld hl, sQQ
    ld de, $8000 + T_CHILD*16
    ld b, 9
    call DrawTxt
    pop de
    ret                        ; ひみつ：＋値・限界は出さない
.named
    ld a, [$DA71]
    ld hl, $8000 + T_CHILD*16
    call DrawSp
    pop de
    ; 行11：「＋N　げんかいNN」（担当U の Line と同じ形。字のタイル 7B-7F は担当U がこの画面で描いたもの）
    ld hl, BUF + 11*32 + 10
    ld a, $7B
    ld [hl+], a
    ld a, [$DA77]
    push de
    call Split
    or a
    jr z, .p1
    add $F0
    ld [hl+], a
    ld a, d
    add $F0
    ld [hl+], a
    jr .kana
.p1
    ld a, d
    add $F0
    ld [hl+], a
    inc hl
.kana
    ld a, $7C
    ld b, 4
.k
    ld [hl+], a
    inc a
    dec b
    jr nz, .k
    pop de
    ld a, e
    call Split
    or a
    jr z, .t0
    add $F0
    ld [hl], a
.t0
    inc hl
    ld a, d
    add $F0
    ld [hl], a
    ret

; HL に「縦線・空白9・縦線」（列9〜19）
Side11:
    ld a, $FE
    ld [hl+], a
    ld b, 9
    ld a, $E0
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ld a, $FF
    ld [hl], a
    ret

; A（0〜99）→ A=十の位, D=一の位（HL・BC は こわさない）
Split:
    cp 100
    jr c, .ok
    ld a, 99
.ok
    ld d, 0
.t
    cp 10
    jr c, .d
    sub 10
    inc d
    jr .t
.d
    push de
    ld d, a
    pop af
    ret

sNEW: db $17, $0E, $20, $F0    ; NEW
sQQ:  db $98, $98, $98, $98, $F0 ; ？？？？

; ---- 1：牧場の一覧。担当U の窓（行10〜12、列9〜19）を左の列0 までのばし、
;   行11 の列1〜9 に種族名（右につめる。8字までなら列9 は空ける）
ModeFarm:
    ld a, e
    cp $16
    ret nc
    push de
    ld hl, BUF + 10*32 + 0
    ld a, $FA
    ld [hl+], a
    ld b, 9
    ld a, $EF
.top
    ld [hl+], a
    dec b
    jr nz, .top
    ld hl, BUF + 11*32 + 0
    call Side10
    ld hl, BUF + 12*32 + 0
    call Side10
    pop de
    ld a, e
    ld hl, $CAC1 + $09
    call RECIDX
    ld a, [hl]
    push af
    ld hl, $9000 + T_FARM*16
    call DrawSp
    pop af
    call NameLen           ; A=字の数（1〜9）
    or a
    ret z
    ld b, a
    cp 9
    ld a, 9
    jr z, .s
    dec a
.s
    sub b                  ; A=はじめの列-1（0〜）
    inc a
    ld hl, BUF + 11*32
    add l
    ld l, a
    ld a, T_FARM
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
    ret

; HL に「縦線・空白9」（列0〜9）
Side10:
    ld a, $FE
    ld [hl+], a
    ld b, 9
    ld a, $E0
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ret

; ---- 3：せいべつ の一覧（担当GX の右下の窓：行9 L・名前、行10 空き、行11 に種族名）
ModeGx:
    ld a, e
    cp $16
    ret nc
    ld a, [$C8DD]
    cp 2
    jr nz, .w
    ld a, e
    ld hl, $B124 + $09     ; とうみん：SRAM
    call RECIDX
    call SRAMRD
    ld hl, BUF + 11*32 + 10
    ld c, T_JI
    jr SpLine
.w
    ld hl, BUF + 11*32 + 10
    ld c, T_JI
    ; ↓ WramLine

; E=記録の番号（WRAM）, HL=画面の場所（9マス）, C=はじめのタイル
WramLine:
    ld a, e
    cp $16
    jr nc, Blank9
    push hl
    ld hl, $CAC1 + $09
    call RECIDX
    ld a, [hl]
    pop hl
; A=種類, HL=画面の場所（9マス）, C=はじめのタイル
SpLine:
    push af
    ld a, c
    ld b, 9
.l
    ld [hl+], a
    inc a
    dec b
    jr nz, .l
    ld a, c                ; VRAM = $9000 + C*16（C は 00-7F）
    swap a
    ld l, a
    and $0F
    or $90
    ld h, a
    ld a, l
    and $F0
    ld l, a
    pop af
    jp DrawSp

Blank9:
    ld b, 9
    ld a, $E0
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ret

; HL に上の線（列9〜19：FA EF×9 FB）
TopLine:
    ld a, $FA
    ld [hl+], a
    ld b, 9
    ld a, $EF
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ld a, $FB
    ld [hl], a
    ret

; B=ページ, A=カーソル → E = C0D8[B*4 + (A & 7F)]
ListIdx:
    and $7F
    ld c, a
    ld a, b
    add a
    add a
    add c
    ld hl, $C0D8
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld e, [hl]
    ret

; HL から DE へ 11バイト
Copy11:
    ld b, 11
.l
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .l
    ret

; A=種類 → HL=名前（F0 で終わり）
NamePtr:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, NameTab
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ret

; A=種類 → A=字の数（゛゜は数えない。9 まで）
NameLen:
    call NamePtr
    ld b, 0
.l
    ld a, [hl+]
    cp $F0
    jr z, .e
    cp $8D
    jr z, .l
    cp $8E
    jr z, .l
    inc b
    jr .l
.e
    ld a, b
    cp 10
    ret c
    ld a, 9
    ret

; A=種類, HL=VRAM（タイル9枚）：種族名を描く
DrawSp:
    push hl
    call NamePtr
    pop de
    ld b, 9
    ; ↓ DrawTxt

; HL=文字列（F0 まで）, DE=VRAM, B=タイルの数：41:02 で描く。C822-C839 はもとに戻す
DrawTxt:
    push bc
    push de
    ld de, STR
.c
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .c
    ; 文字の描き手の状態 C822-C839（24バイト）をスタックへ
    ld hl, $C822
    ld b, 12
.sv
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a
    push de
    dec b
    jr nz, .sv
    ld hl, sp+24           ; さきに積んだ VRAM の番地
    ld a, [hl+]
    ld [$C827], a
    ld a, [hl+]
    ld [$C828], a
    inc hl
    ld a, [hl]             ; 積んだ B（タイルの数）
    ld [$C82A], a          ; 幅
    ld a, 1
    ld [$C829], a          ; 行
    ld a, 2
    ld [$C822], a          ; C180 の文字列
    xor a
    ld [$C823], a
    ld hl, $4102
    rst $10
    ld hl, $C839
    ld b, 12
.rs
    pop de
    ld a, d
    ld [hl-], a
    ld a, e
    ld [hl-], a
    dec b
    jr nz, .rs
    pop de
    pop bc
    ret

; ==== 担当NM2：戦闘で仲間になるとき、手持ち・牧場がいっぱいで出る一覧（51:0E の状態 D9F4）に種族名の窓
;   7D:02 JoinSp：51:5C34（状態の振り分けの頭）から毎フレーム（51:7F80 の小さな入口）
;   一覧1「わかれる なかまを」（状態 9〜C、C8E4 bit0=0 の まもの。番号 = C0D8[C8E3*4 + (C8E2&7F)]）
;   一覧2「ぼくじょうに かえす なかまを」（状態 14・16・17。番号 = C0D8[C8DF&7F]。新しく仲間になる子＝DA14 も入る）
;   窓は 行2〜5・列7〜19（上の HP の窓の右側に重ねる。一覧の窓は列0〜6、つよさ／けってい の小窓は行8〜12）
;   行3 の列9〜17 に種族名（右につめる）。字のタイルは 58-60（戦闘の3匹目の敵の絵の所。仲間になる場面では
;   仲間になる子の絵は 00-23 に描き直され、タマゴの一覧は 24-4B を使う）
;   WRAM DECD（JMARK）＝いま描いてある記録の番号（FF＝描いていない）
DEF JMARK  EQU $DECD
DEF T_JOIN EQU $58
DEF J_ROW  EQU 2
DEF J_COL  EQU 7

JoinSp:
    ld a, [$D9F4]
    cp $09
    jr c, .off
    cp $0D
    jr c, .l1
    cp $14
    jr z, .l2
    cp $16
    jr z, .l2
    cp $17
    jr z, .l2
.off
    ld a, $FF
    ld [JMARK], a
    ret
.l1
    ld a, [$C8E4]
    and 1
    jr nz, .off            ; タマゴの一覧は元から種族（タマゴの名前）が出る
    ld a, [$C8E3]
    ld b, a
    ld a, [$C8E2]
    call ListIdx           ; E=番号
    jr .go
.l2
    ld a, [$C8DF]
    and $7F
    ld hl, $C0D8
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld e, [hl]
.go
    ld a, [JMARK]
    cp e
    jr nz, .new
    ld a, [BUF + J_ROW*32 + J_COL]
    cp $FA
    ret z                  ; 描いてある
    jr .map
.new
    ld a, e
    ld [JMARK], a
    cp $16
    jr nc, .map            ; 空き：窓だけ
    ld hl, $CAC1 + $09
    call RECIDX
    ld a, [hl]
    ld hl, $9000 + T_JOIN*16
    call DrawSp
; C500 に窓を作って VRAM へ写す
.map
    ld hl, BUF + J_ROW*32 + J_COL
    ld a, $FA
    ld [hl+], a
    ld b, 11
    ld a, $EF
.t
    ld [hl+], a
    dec b
    jr nz, .t
    ld a, $FB
    ld [hl], a
    ld hl, BUF + (J_ROW+1)*32 + J_COL
    call Side13
    ld hl, BUF + (J_ROW+2)*32 + J_COL
    call Side13
    ld hl, BUF + (J_ROW+3)*32 + J_COL
    ld a, $FC
    ld [hl+], a
    ld b, 11
    ld a, $EE
.b
    ld [hl+], a
    dec b
    jr nz, .b
    ld a, $FD
    ld [hl], a
    ; 種族名（行3、列17 で終わるように右につめる）
    ld a, [JMARK]
    cp $16
    jr nc, .copy
    ld hl, $CAC1 + $09
    call RECIDX
    ld a, [hl]
    call NameLen           ; A=字の数（0〜9）
    or a
    jr z, .copy
    ld b, a
    ld a, J_COL + 11       ; 18 - n
    sub b
    ld hl, BUF + (J_ROW+1)*32
    add l
    ld l, a
    ld a, T_JOIN
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
.copy
    ld de, BUF + J_ROW*32 + J_COL
    ld hl, $9800 + J_ROW*32 + J_COL
    ld c, 4
.r
    push hl
    ld b, 13
.c
    ld a, [de]
    inc de
    call $1E8C             ; [hl+]=a（STAT を待つ）
    dec b
    jr nz, .c
    pop hl
    ld a, l
    add 32
    ld l, a
    ld a, h
    adc 0
    ld h, a
    ld a, e
    add 32 - 13
    ld e, a
    ld a, d
    adc 0
    ld d, a
    dec c
    jr nz, .r
    ret

; HL に「縦線・空白11・縦線」
Side13:
    ld a, $FE
    ld [hl+], a
    ld b, 11
    ld a, $E0
.l
    ld [hl+], a
    dec b
    jr nz, .l
    ld a, $FF
    ld [hl], a
    ret

SECTION "names", ROMX[$5000], BANK[$7D]
NameTab::
    INCLUDE "F9_names.inc"
