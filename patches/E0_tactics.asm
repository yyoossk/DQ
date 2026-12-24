; 担当K：209 とくぎつかうな・210 作戦を変えたターンも道具・213 ダメージ床で HP が 1 残る
; 組み立ては E0_tactics.py（rgbds）。場所は LOCKS.md の「担当K」
; 記録 +0B の bit1 = とくぎつかうな（作戦のビット 4-5 は 0＝ガンガンいこうぜ と同じにしておく）

DEF REC0B   EQU $CACC   ; 記録 +0B（00:25F8 に手持ちの番号を入れて使う）
DEF PARTYN  EQU $CA8D   ; 手持ちの数
DEF C863    EQU $C863   ; bit1 = 通信の対戦で自分が 4〜7 側
DEF C86C    EQU $C86C   ; 0 でない = 通信の対戦
DEF C8DB    EQU $C8DB   ; 戦闘：$80 ぜんいん／$81 ひとりずつ
DEF C8DC    EQU $C8DC   ; 戦闘：作戦のカーソル（bit7 付き）
DEF C8DD    EQU $C8DD   ; 戦闘：いま作戦を決めているモンスター
DEF C8DF    EQU $C8DF   ; フィールド：作戦のカーソル
DEF DB88    EQU $DB88   ; 戦闘：行動を決めているモンスター
DEF TACTURN EQU $DE88   ; 0 でなければ、このターンに作戦を決めた（ターンの始めに 0。担当Q）。2＝めいれい（MeiEnd）から
DEF MEIMODE EQU $DE89   ; 1＝たたかう で めいれいさせろ のモンスターに順に指示を聞いている間（担当Q）
DEF MEIBITS EQU $DE8A   ; 作戦の窓で めいれい の指示を出し終えたモンスター（bit0-3＝番号、$80＝ぜんいん めいれいさせろ）。0 でなければ最後の作戦を決めたらすぐ実行（担当Q3）
DEF PTR25F8 EQU $25F8   ; HL += 手持ち A 番の記録の場所（AF・BC・DE はそのまま）

; ================================================================ バンク71
SECTION "K_71", ROMX[$4000], BANK[$71]
    db $71
    dw FieldInit, FieldSet, BtlCursor, NoSkill, BtlSelect, MeiMark, TacBack, FieldTac, AiSkill

; 05・06：前は格闘場の作戦の窓（4行）に使っていた番号。担当Q3 が MeiMark・TacBack に使う

; 担当Q3：A＝C8DD の下2ビットの番号 → A＝1<<番号（B は壊れる）
MeiMask:
    ld a, [C8DD]
    and 3
    inc a
    ld b, a
    xor a
    scf
.l
    rla
    dec b
    jr nz, .l
    ret

; 05：作戦の窓（ひとりずつ）で めいれい の指示を出し終えた（50:5EB0 から。元：C8DA=$81・D9F5=4）
MeiMark:
    call MeiMask
    ld hl, MEIBITS
    or [hl]
    ld [hl], a
    ld a, $81
    ld [$C8DA], a
    ld a, 4
    ld [$D9F5], a
    ret

; 06：全員の作戦を決めた（50:56C4 の TacDone から）。E=1 なら元のとおりすぐ実行（めいれい の指示を出した）、
; E=0 なら 210：すぐ戦わずにコマンドの窓へ戻る
TacBack:
    ld a, [MEIBITS]
    or a
    jr z, .back
    xor a
    ld [MEIBITS], a
    ld e, 1
    ret
.back
    ld e, a
    ld hl, $DD13
    ld a, [C863]
    bit 1, a
    jr z, .a
    ld hl, $DD17
.a
    xor a
    ld [hl+], a
    ld [hl+], a
    ld [hl+], a
    ld [hl], a
    inc a
    ld [TACTURN], a       ; このターンは作戦を決めた（担当Q）
    ; コマンドの窓は次のフレームに描く（D9F4=1 → 50:50ED）。最後のモンスターが めいれいさせろ のときは
    ; このあと元の処理が小窓（こうげき・とくぎ…）を閉じて下の行を描き直すので、その場で描くと消されていた（担当Q）
    xor a
    ld [$D9F5], a
    inc a
    ld [$D9F4], a
    ret
NoUse:
    ret

; 00：フィールドの作戦の窓を開くとき。E = 手持ちの番号 → C8DF
FieldInit:
    ld a, e
    ld hl, REC0B
    call PTR25F8
    ld a, [hl]
    bit 1, a
    jr nz, .ns
    swap a
    and $03
    jr .st
.ns
    ld a, 4
.st
    ld [C8DF], a
    ret

; 01：フィールドで作戦を決めたとき。E = 手持ちの番号、D = カーソル（0〜4）
FieldSet:
    ld a, e
    ld hl, REC0B
    call PTR25F8
    ld a, d
    and $7F               ; カーソルの bit7 は消す
    cp 4
    jr nz, .n
    ld a, [hl]
    and $CD               ; 作戦ビット 0、bit1 も一度消す
    set 1, a
    ld [hl], a
    ret
.n
    and $03
    swap a
    ld b, a
    ld a, [hl]
    and $CD
    or b
    ld [hl], a
    ret

; 02：戦闘の作戦の窓を開くとき。E = 覚えているカーソル → E（とくぎつかうな なら 4）
BtlCursor:
    ; QA1：5行目「とくぎつかうな」の「か」はタイル 83（元のゲームが戦闘の始めに読み込む字）。
    ; めいれいさせろ の小窓（こうげき・とくぎ・ぼうぎょ）がタイル 82-84 を「き」などで上書きするので、
    ; 次のモンスターの作戦の窓で「とくぎつきうな」に化けていた。窓を開くたびに「か」を描き直す
    push de
    ld hl, $8830
    ld de, KaGlyph
    ld b, 16
.ka
    ld a, [de]
    inc de
    call $1E8C            ; VRAM に1バイト（STAT を待つ）、HL+1
    dec b
    jr nz, .ka
    pop de
    call IsLink
    ret nz
    ld a, [C8DD]
    and $03
    ld hl, REC0B
    call PTR25F8
    bit 1, [hl]
    ret z
    ld e, 4
    ret

; 03：E = 行動を決めるモンスター（DB88）→ D = 1 なら とくぎつかうな
NoSkill:
    ld d, 0
    call IsLink
    ret nz
    ld a, e
    cp 3
    ret nc
    ld hl, PARTYN
    cp [hl]
    ret nc
    ld hl, REC0B
    call PTR25F8
    bit 1, [hl]
    ret z
    ld d, 1
    ret

; 04：戦闘で作戦を決めた（A ボタン）とき。C8DC を見て記録の bit1 を付け外し。4 なら C8DC を $80（ガンガン）に
BtlSelect:
    ld a, [C8DC]
    and $7F
    ld e, a
    ; 担当Q3：作戦を選び直したモンスターの「めいれい の指示を出した」印を消す（ぜんいん で めいれいさせろ なら $80）
    ld a, [C8DB]
    cp $80
    jr nz, .one
    ld a, e
    cp 3
    ld a, $80
    jr z, .st
    xor a
    jr .st
.one
    call MeiMask
    cpl
    ld hl, MEIBITS
    and [hl]
.st
    ld [MEIBITS], a
    call IsLink
    jr nz, .done
    ld a, [C8DB]
    cp $80
    jr z, .all
    ld a, [C8DD]
    and $03
    call SetOne
    jr .done
.all
    ld a, [PARTYN]
    or a
    jr z, .done
    ld d, a
    xor a
.lp
    push af
    call SetOne
    pop af
    inc a
    dec d
    jr nz, .lp
.done
    ld a, e
    cp 4
    ret nz
    ld a, $80
    ld [C8DC], a
    ret

; A = 手持ちの番号、E = カーソル。E が 4 なら bit1 を立て、ほかは消す
SetOne:
    ld hl, REC0B
    call PTR25F8
    ld a, [hl]
    res 1, a
    bit 2, e              ; E=4 のときだけ bit2 が立つ（0〜4）
    jr z, .w
    set 1, a
.w
    ld [hl], a
    ret

; ================================================================ 218・221 とくぎの つかいかた
; SRAM BFF8+枠*2（2バイト）：特技 k の設定 = 2ビット（バイト k/4、ビット (k%4)*2）。0 ふつう／1 よく／2 つかわない
; 記録 +0B の bit2-3 = その記録が設定を持つ手持ちの枠+1（1〜3）。枠のモンスターと合わなければ全部ふつう
DEF SRAMSK  EQU $BFF8
DEF SRD     EQU $24BD   ; SRAM 1バイト読む（HL）
DEF SWR     EQU $24CD   ; SRAM 1バイト書く（HL、A）
DEF KFLAG   EQU $C71C   ; C500 の見えない列（行16 列28〜）：$A5 なら設定の窓を開いている
DEF KCUR    EQU $C71D   ; カーソル
DEF KCOUNT  EQU $C71E   ; 特技の数
DEF KTBL    EQU $C734   ; 行17 列20〜31：開いている間の作戦カーソルの表（画面の外）
DEF C846    EQU $C846
DEF C847    EQU $C847
DEF C8E0    EQU $C8E0
DEF WROW    EQU 8       ; 窓の行 8〜17

; 07：フィールドの作戦の窓の毎フレーム。DE = 作戦カーソルの表を返す
FieldTac:
    ld a, [KFLAG]
    cp $A5
    jr z, .act
    ld a, [C846]
    bit 2, a              ; SELECT
    jr z, .norm
    call SkOpen
    ; 担当SF：特技が0個だと SkOpen は窓を開かずに戻る。そのとき KTBL（画面の外の列）は
    ; 作られていない空白（E0E0…・終わりの FF なし）なので、そのまま返すと元のゲームがカーソルを
    ; でたらめな場所に描こうとして画面が真っ暗になり固まった。開かなかったら元の表を返す
    ld a, [KFLAG]
    cp $A5
    jr z, .eat
    xor a
    ld [C846], a
    ld [C847], a
    jr .norm
.act
    call SkInput
.eat
    xor a
    ld [C846], a
    ld [C847], a
    ld de, KTBL
    ret
.norm
    ld de, CurTbl07
    ret

; 手持ち C8E0 の記録の先頭 → HL
RecPtr:
    ld a, [C8E0]
    ld hl, $CAC1
    jp PTR25F8

; 特技の数 → B（HL = 記録の先頭のまま）
SkCount:
    push hl
    ld de, $29
    add hl, de
    ld b, 0
.l
    ld a, [hl+]
    cp $FF
    jr z, .e
    inc b
    ld a, b
    cp 8
    jr nz, .l
.e
    pop hl
    ret

SkOpen:
    call RecPtr
    call SkCount
    ld a, b
    or a
    ret z                 ; 特技がなければ開かない
    ld a, b
    ld [KCOUNT], a
    ; 持ち主の確認：違えば枠の設定を消して、この記録を持ち主にする
    ld a, [C8E0]
    ld e, a
    call Owner
    ; 窓の下の行 8〜17 を見えない列へ取っておく
    ld hl, $C500 + WROW*32
    ld de, $C514
    ld c, 0               ; 保存先の列の数え（0〜11）
    ld b, 10
.r
    push bc
    ld b, 20
.c
    ld a, [hl+]
    ld [de], a
    inc de
    inc c
    ld a, c
    cp 12
    jr nz, .n
    ld c, 0
    ld a, e
    add 20
    ld e, a
    ld a, d
    adc 0
    ld d, a
.n
    dec b
    jr nz, .c
    ld a, c               ; C を次の行へ持ちこす
    pop bc
    ld c, a
    push de
    ld de, 12
    add hl, de
    pop de
    dec b
    jr nz, .r
    ; 作戦カーソルの表（画面の外）
    ld hl, KTBL
    ld b, 5
.t
    ld a, $1F
    ld [hl+], a
    xor a
    ld [hl+], a
    dec b
    jr nz, .t
    ld a, $FF
    ld [hl+], a
    ld [hl], a
    xor a
    ld [KCUR], a
    ld a, $A5
    ld [KFLAG], a
    call DrawTiles
    call DrawWin
    ld a, $59
    jp $1EFF              ; 決定の音


SkInput:
    ld a, [C846]
    and $07               ; A・B・SELECT で閉じる
    jr nz, SkClose
    ld a, [C847]
    ld b, a
    ld a, [KCOUNT]
    ld c, a
    ld a, [KCUR]
    bit 6, b
    jr z, .nu
    or a
    jr nz, .u1
    ld a, c
.u1
    dec a
    jr .mv
.nu
    bit 7, b
    jr z, .nd
    inc a
    cp c
    jr c, .mv
    xor a
    jr .mv
.nd
    bit 4, b
    jr nz, .rt
    bit 5, b
    ret z
    ; 左：ふつう→よく、×→ふつう、よく→×
    call GetSet
    ld a, d
    cp 0
    ld a, 1
    jr z, .set
    ld a, d
    cp 2
    ld a, 0
    jr z, .set
    ld a, 2
    jr .set
.rt ; 右：よく→ふつう→×→よく
    call GetSet
    ld a, d
    cp 1
    ld a, 0
    jr z, .set
    ld a, d
    or a
    ld a, 2
    jr z, .set
    ld a, 1
.set
    ld d, a
    ld a, [KCUR]
    ld e, a
    ld a, [C8E0]
    call PutSet
    ld a, $59
    call $1EFF
    jp DrawWin
.mv
    ld [KCUR], a
    jp DrawWin

SkClose:
    xor a
    ld [KFLAG], a
    ; 取っておいた行を戻す
    ld hl, $C500 + WROW*32
    ld de, $C514
    ld c, 0
    ld b, 10
.r
    push bc
    ld b, 20
.c
    ld a, [de]
    ld [hl+], a
    inc de
    inc c
    ld a, c
    cp 12
    jr nz, .n
    ld c, 0
    ld a, e
    add 20
    ld e, a
    ld a, d
    adc 0
    ld d, a
.n
    dec b
    jr nz, .c
    ld a, c
    pop bc
    ld c, a
    push de
    ld de, 12
    add hl, de
    pop de
    dec b
    jr nz, .r
    ; 見えない列を空白に戻す（行0〜16、列20〜31）
    ld hl, $C514
    ld b, 17
.z
    ld c, 12
    ld a, $E0
.z2
    ld [hl+], a
    dec c
    jr nz, .z2
    ld de, 20
    add hl, de
    dec b
    jr nz, .z
    call CopyRows
    ld a, $59
    jp $1EFF

; 現在のカーソルの設定 → D
GetSet:
    ld a, [KCUR]
    ld e, a
    ld a, [C8E0]
    ; 下へ続く
; A = 手持ちの枠、E = 特技の番号 → D = 設定（持ち主でなければ 0）
SetOf:
    push af
    push hl
    ld d, a
    call IsOwner
    jr nz, .z
    ld a, d
    add a
    add LOW(SRAMSK)
    ld l, a
    ld h, HIGH(SRAMSK)
    ld a, e
    cp 4
    jr c, .lo
    inc l
.lo
    call SRD
    ld d, a
    ld a, e
    and 3
    jr z, .s
.sh
    srl d
    srl d
    dec a
    jr nz, .sh
.s
    ld a, d
    and 3
    ld d, a
    pop hl
    pop af
    ret
.z
    ld d, 0
    pop hl
    pop af
    ret

; A = 枠、E = 特技、D = 設定 → SRAM に書く
PutSet:
    add a
    add LOW(SRAMSK)
    ld l, a
    ld h, HIGH(SRAMSK)
    ld a, e
    cp 4
    jr c, .lo
    inc l
.lo
    call SRD
    ld b, a               ; 今の値
    ld c, $03             ; マスク
    ld a, e
    and 3
    jr z, .s
.sh
    sla c
    sla c
    sla d
    sla d
    dec a
    jr nz, .sh
.s
    ld a, c
    cpl
    and b
    or d
    jp SWR

; A = 手持ちの枠。その枠の記録が持ち主なら Z
IsOwner:
    push hl
    push de
    ld e, a
    ld hl, REC0B
    call PTR25F8
    ld a, [hl]
    and $0C
    rrca
    rrca
    dec a
    cp e
    pop de
    pop hl
    ret

; E = 手持ちの枠。持ち主でなければ枠の設定を 0 にし、ほかの記録の同じ印を消して、この記録を持ち主にする
Owner:
    ld a, e
    call IsOwner
    ret z
    ld a, e
    add a
    add LOW(SRAMSK)
    ld l, a
    ld h, HIGH(SRAMSK)
    xor a
    call SWR
    inc l
    xor a
    call SWR
    ld a, e
    inc a
    add a
    add a                 ; (枠+1)<<2
    ld d, a
    ld hl, $CACC
    ld b, 20
.l
    ld a, [hl]
    and $0C
    cp d
    jr nz, .n
    ld a, [hl]
    and $F3
    ld [hl], a
.n
    push de
    ld de, $95
    add hl, de
    pop de
    dec b
    jr nz, .l
    ld a, e
    ld hl, REC0B
    call PTR25F8
    ld a, [hl]
    and $F3
    or d
    ld [hl], a
    ret

; 文字をタイルに描く：特技名 8つ（65〜7F、83〜AF）・よく（B0-B1）・ふつう（B2-B4）・×（B5）
DrawTiles:
    ld a, [$C827]
    push af
    ld a, [$C828]
    push af
    ld a, [$C829]
    push af
    ld a, [$C82A]
    push af
    call RecPtr
    ld de, $29
    add hl, de
    ld c, 0
.l
    ld a, [KCOUNT]
    cp c
    jr z, .names_done
    ld a, [hl+]
    push hl
    push bc
    ld [$C823], a
    ld a, 6
    ld [$C822], a
    ld a, c
    call NameVram
    call Render9
    pop bc
    pop hl
    inc c
    jr .l
.names_done
    ; よく・ふつう・×（文字の形は E0_tactics.py が 4F のフォントから MarkGlyphs に入れる）
    ld hl, $8B00
    ld de, MarkGlyphs
    ld b, 16*6
.x
    ld a, [de]
    inc de
    call $1E8C
    dec b
    jr nz, .x
    pop af
    ld [$C82A], a
    pop af
    ld [$C829], a
    pop af
    ld [$C828], a
    pop af
    ld [$C827], a
    ret
KaGlyph:                  ; QA1：「か」（4F のフォントから E0_tactics.py が写す）
    ds 16, $00
MarkGlyphs:               ; よ く ふ つ う ×（16バイトずつ）
    ds 16*5, $00
    db $FF,$00, $FF,$42, $FF,$24, $FF,$18, $FF,$18, $FF,$24, $FF,$42, $FF,$00

; A = 特技の番号（0〜7）→ HL = VRAM、 A = 最初のタイル
NameVram:
    cp 3
    jr nc, .hi
    ld b, a
    ld hl, $9650
    ld a, $65
.l1
    dec b
    bit 7, b
    jr nz, .r1
    ld de, $90
    add hl, de
    add 9
    jr .l1
.r1
    ret
.hi
    sub 3
    ld b, a
    ld hl, $8830
    ld a, $83
.l2
    dec b
    bit 7, b
    jr nz, .r2
    ld de, $90
    add hl, de
    add 9
    jr .l2
.r2
    ret

Render9:
    ld de, $0901
RenderHD:
    ld a, l
    ld [$C827], a
    ld a, h
    ld [$C828], a
    ld a, e
    ld [$C829], a
    ld a, d
    ld [$C82A], a
    ld hl, $4102
    rst $10
    ret

; 窓を C500 の行 8〜17 に作って BG へ写す
DrawWin:
    ; 上の枠（QA2：題「とくぎ」は枠の線に重なって見えたのでやめた。上は作戦の窓の「さくせんへんこう」）
    ld hl, $C500 + WROW*32
    ld a, $FA
    ld [hl+], a
    ld b, 18
    ld a, $EF
.t
    ld [hl+], a
    dec b
    jr nz, .t
    ld a, $FB
    ld [hl], a
    ; 行 9〜16
    ld c, 0
.row
    ld a, c
    add WROW+1
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, $C500
    add hl, de
    ld a, $FE
    ld [hl+], a
    ld a, [KCUR]
    cp c
    ld a, $E8
    jr z, .cur
    ld a, $E0
.cur
    ld [hl+], a
    ld a, [KCOUNT]
    dec a
    cp c
    jr c, .empty
    ; 名前 9
    push hl
    ld a, c
    call NameVram
    pop hl
    ld b, 9
.nm
    ld [hl+], a
    inc a
    dec b
    jr nz, .nm
    ld a, $E0
    ld [hl+], a
    ; 設定
    push hl
    ld a, c
    ld e, a
    ld a, [C8E0]
    call SetOf
    pop hl
    ld a, d
    cp 1
    jr z, .yoku
    cp 2
    jr z, .batsu
    ld a, $B2
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    jr .pad4
.yoku
    ld a, $B0
    ld [hl+], a
    inc a
    ld [hl+], a
    ld a, $E0
    ld [hl+], a
    jr .pad4
.batsu
    ld a, $B5
    ld [hl+], a
    ld a, $E0
    ld [hl+], a
    ld [hl+], a
.pad4
    ld b, 4
    jr .pad
.empty
    ld b, 17
.pad
    ld a, $E0
.p
    ld [hl+], a
    dec b
    jr nz, .p
    ld a, $FF
    ld [hl], a
    inc c
    ld a, c
    cp 8
    jr nz, .row
    ; 下の枠
    ld hl, $C500 + (WROW+9)*32
    ld a, $FC
    ld [hl+], a
    ld b, 18
    ld a, $EE
.bt
    ld [hl+], a
    dec b
    jr nz, .bt
    ld a, $FD
    ld [hl], a
    ; 下へ続く
; C500 の行 8〜17、列 0〜19 を BG（C911/C912 が行0列0）へ写す
CopyRows:
    ld de, $C500 + WROW*32
    ld a, [$C911]
    ld l, a
    ld a, [$C912]
    ld h, a
    ld bc, WROW*32
    add hl, bc
    ld b, 10
.r
    push bc
    push hl
    ld c, 20
.c
    ld a, [de]
    inc de
    push hl
    call $1E80
    pop hl
    ld a, l
    and $E0
    ld b, a
    ld a, l
    inc a
    and $1F
    or b
    ld l, a
    dec c
    jr nz, .c
    pop hl
    ld bc, 32
    add hl, bc
    ld a, h
    and $9B               ; 9800〜9BFF の中で回す
    ld h, a
    ld a, e
    add 12
    ld e, a
    ld a, d
    adc 0
    ld d, a
    pop bc
    dec b
    jr nz, .r
    ret

; 08：戦闘で特技を選ぶ直前（57:47C4 から）。E = DB88 → D = DD0B[E]（元の判定）。
; 手持ちのモンスターなら、設定で点数 DCE4 を変える（つかわない＝0、よく＝2倍＋8）
AiSkill:
    ld hl, $DD0B
    ld a, l
    add e
    ld l, a
    ld a, h
    adc 0
    ld h, a
    ld a, [hl]
    push af
    call IsLink
    jr nz, .done
    ld a, e
    cp 3
    jr nc, .done
    ld hl, PARTYN
    cp [hl]
    jr nc, .done
    ld hl, $DD03
    add l
    ld l, a
    ld a, h
    adc 0
    ld h, a
    ld a, [hl]
    and $03
    cp 3                  ; めいれいさせろ は関係なし
    jr z, .done
    ld a, e
    call IsOwner
    jr nz, .done
    ld c, 0
.l
    push bc
    ld a, c
    ld e, a
    ld a, [DB88]
    call SetOf
    pop bc
    ld hl, $DCE4
    ld a, l
    add c
    ld l, a
    ld a, d
    cp 2
    jr nz, .y
    ld [hl], 0
    jr .n
.y
    cp 1
    jr nz, .n
    ld a, [hl]
    or a
    jr z, .n
    add a
    jr c, .max
    add 8
    jr nc, .st
.max
    ld a, $FF
.st
    ld [hl], a
.n
    inc c
    ld a, c
    cp 8
    jr nz, .l
.done
    pop af
    ld d, a
    ret

; 通信の対戦なら NZ
IsLink:
    ld a, [C86C]
    or a
    ret nz
    ld a, [C863]
    and $02
    ret

; ================================================================ バンク50（戦闘の作戦の窓）
SECTION "K_50", ROMX[$7F80], BANK[$50]
SelHook:                  ; 50:5600 から（元：ld a,(DA01)）
    ld hl, $7104
    rst $10
    ld a, [$DA01]
    ret

    ds $7F90 - @, $FF
CurHook:                  ; 50:5522 から（元：set 7,a / ld (C8DC),a）
    ld e, a
    ld hl, $7102
    rst $10
    ld a, e
    set 7, a
    ld [C8DC], a
    ret

    ds $7FA0 - @, $FF
TacDone:                  ; 50:56C4 から：全員の作戦を決めたら、すぐ戦わずにコマンドの窓へ戻る（210）。
                          ; 作戦の窓で めいれい の指示を出したときは、元のゲームと同じくすぐ実行（担当Q3、71:06）
    ld hl, $7106
    rst $10
    ld a, e
    or a
    ret z
    ld hl, $D9F5          ; 元の 56C4：ld hl,D9F5 / inc (hl) のあと 56C8〜
    inc [hl]
    jp $56C8

    ds $7FC0 - @, $FF
CurTbl50:                 ; カーソルの場所（行11〜15）。格闘場も同じ5行
    dw $0161, $0181, $01A1, $01C1, $01E1
    db $FF, $FF

; 担当Q：作戦を決めて（210 で）コマンドの窓へ戻ったあと たたかう／どうぐ を選んだときも、元のゲームの
; 「作戦を決めたターン」（C8DA=$81）として動かす。めいれいさせろ で選んだ特技などは C8DA=$81 のときだけ使われる
Go4Fight:                 ; 50:5410 から（たたかう → 行動の場面へ。元：ld a,4 / ld (D9F4),a）
    ld a, 4
    ld [$D9F4], a
    jr TacConv
Go4Item:                  ; 50:669D から（どうぐ を決めた → 行動の場面へ。元：ld hl,D9F4 / inc (hl)）
    ld hl, $D9F4
    inc [hl]
TacConv:
    ld a, [TACTURN]
    or a
    ret z
    ld a, $81
    ld [$C8DA], a
    ret

; 担当Q：A＝手持ちの番号 → Z なら作戦が めいれいさせろ（DD03＋番号。HL・A は壊れる）
MeiTac:
    ld h, $DD
    add LOW($DD03)
    ld l, a
    ld a, [hl]
    and 3
    cp 3
    ret

; ================================================================ バンク50（担当Q：たたかう で めいれいさせろ のモンスターに順に指示）
; 作戦が もともと めいれいさせろ（DD03 の下2ビット=3）のモンスターがいるとき、たたかう を選ぶと、元の
; 「ぜんいん めいれいさせろ」（C8DB=$80）の流れで、そのモンスターだけに 1匹ずつ こうげき／とくぎ／ぼうぎょ を聞く。
; 聞き終わったら TACTURN=2 にして たたかう をやり直す（Go4Fight が C8DA=$81 にするので、元の作戦を決めたターン
; と同じく めいれいした行動が使われる）。作戦を決めたターン（TACTURN≠0）・オート中・通信の対戦では聞かない
SECTION "Q_50", ROMX[$7EA1], BANK[$50]   ; 7E9F-7EA0 は担当H のカーソル表の終わり（FF FF）
NewTurn:                  ; 50:50B8 から（ターンの始め。元：ld hl,D9F4 / inc (hl)）
    ld hl, $D9F4
    inc [hl]
    ld a, [TACTURN]
    cp 2
    jr nz, .z
    ld a, $80             ; めいれいだけのターンのあとは、コマンドの窓のカーソルを たたかう に戻す
    ld [$C8DA], a
.z
ClearQ:
    xor a
    ld [TACTURN], a
    ld [MEIMODE], a
    ld [MEIBITS], a
    ret

BtlInit:                  ; 50:4001 の飛び先表 00（戦闘の始まり 50:4017）の代わり。最初のターンは 50:50B8 を通らないので、ここでも消す
    call ClearQ
    jp $4017

FightHook:                ; 50:53CF から（たたかう の初め。元：ld hl,D9F5 / inc (hl)）
    call MeiFirst
    jr c, .normal
    ld [C8DD], a
    ld a, 1
    ld [MEIMODE], a
    ld a, $80
    ld [C8DB], a          ; 元の「ぜんいん」の めいれい の流れ（5EA9 から 5ED5 で次のモンスターへ）
    ld a, 4
    ld [$C8DA], a         ; めいれい の指示の窓（50:5792）
    xor a
    ld [$D9F7], a
    jp $7E49              ; 担当V3：50:7E49（90_battleui.py）で 68:05 コマンドの窓の字を消してから 57BC へ（指示の窓の字と同じタイルなので化けて見えた）
.normal
    ld hl, $D9F5
    inc [hl]
    jp $53D3

; 最初に指示を聞くモンスター → A（いなければ C）
MeiFirst:
    ld a, [TACTURN]
    or a
    jr nz, .no
    ld a, [$DE93]         ; 担当H のオート（0 でなければ オートを選んだ／オート中）
    or a
    jr nz, .no
    ld a, [C86C]
    or a
    jr nz, .no
    ld c, 0
.l
    ld a, c
    call MeiOk
    jr nc, .yes
    inc c
    ld a, c
    cp 3
    jr c, .l
.no
    scf
    ret
.yes
    ld a, c
    and a
    ret

; A＝手持ちの番号：めいれいさせろ で、指示できる（50:6AFA）なら NC
MeiOk:
    push bc
    ld c, a
    call MeiTac
    jr nz, .ng
    ld a, c
    call $6AFA            ; 元の「指示できるか」（BC はそのまま）
    jr c, .ng
    pop bc
    and a
    ret
.ng
    pop bc
    scf
    ret

MeiNext:                  ; 50:5F0E から（次のモンスターの指示の窓を開く所。元：xor a / ld (D9F7),a / jr 5F5F=ret）
    ld a, [MEIMODE]
    or a
    jr z, .ask
    ld a, [C8DD]
    call MeiTac
    jp nz, $5ED5          ; めいれいさせろ でないモンスターは飛ばす（作戦で動く）
.ask
    xor a
    ld [$D9F7], a
    ret

MeiEnd:                   ; 50:5F3E から（全員の指示が終わった。元：call 56C4＝担当Kの TacDone）
    ld a, [MEIMODE]
    or a
    jp z, $56C4
    call MeiOff           ; たたかう をはじめから（D9F4=3・D9F5=0・C8DA=$80）
    ld a, 2
    ld [TACTURN], a
    ret

MeiOff:
    xor a
    ld [MEIMODE], a
    ld [$D9F5], a
    ld a, $80
    ld [$C8DA], a
    ret

MeiBack:                  ; 50:586E から（指示の窓で B。元：ld a,(C8DB)）
    ld a, [MEIMODE]
    or a
    jr nz, .mei
    ld a, [C8DB]
    jp $5871              ; 元の cp $80 / jr nz,58B5 へ
.mei
    ld a, [C8DD]
    and 3
    ld c, a
.l
    ld a, c
    or a
    jr z, .top
    dec c
    ld a, c
    call MeiOk
    jr c, .l
    ld a, c
    ld [C8DD], a
    jp $589B              ; 元の「前のモンスターの指示へ戻る」
.top                      ; 1匹目で B：コマンドの窓へ（次のフレームに 50:50ED が描く）
    call $7E90            ; 担当V3：50:7E90（E0_tactics.py が書く）＝68:06 で指示の窓の字を消してから MeiOff
    xor a
    ld [$D9F7], a
    inc a
    ld [$D9F4], a
    ret

; ================================================================ バンク57（行動を決める）
SECTION "K_57", ROMX[$7FD8], BANK[$57]
AiTac:                    ; 57:4191 から（作戦どおりに行動を決める所の頭）
    ld a, [DB88]
    ld e, a
    ld hl, $7103
    rst $10
    ld a, d
    or a
    jp nz, $41AA          ; 元の「つうじょうこうげき（3A）にする」所
    ld a, [DB88]
    jp $4194

AiWill:                   ; 57:40F3 から（元：call $4C62。C＝作戦を聞かずに動く）
    call $4C62
    ret nc
    ld a, [DB88]
    ld e, a
    ld hl, $7103
    rst $10
    ld a, d
    or a
    scf
    ret z
    ccf                   ; とくぎつかうな は必ず作戦どおり（こうげき）
    ret

; ================================================================ バンク07（フィールドの作戦の窓）
SECTION "K_07", ROMX[$7BF0], BANK[$07]
CurTbl07:
    dw $0161, $0181, $01A1, $01C1, $01E1
    db $FF, $FF

; ================================================================ バンク01（ダメージ床）
SECTION "K_01", ROMX[$7DE0], BANK[$01]
FloorDmg:                 ; 01:5EA3 から（元：call $268D。HP から HL を引く、下限 0）
    push hl
    call $25D7
    pop hl
    push hl
    ld hl, $CB11
    call $260A
    pop de
    ld bc, $0001          ; 下限を 1 に
    jp $2865

; ================================================================ バンク12（とうみん）
SECTION "K_12", ROMX[$7EC0], BANK[$12]
Toumin:                   ; 12:5FE2 から（元：pop de / ld b,$95）。HL = とうみんの記録（SRAM）、スタックに牧場の記録
    pop bc
    pop de
    push bc
    push hl
    ld hl, $000B          ; 牧場の記録 +0B の bit2-3（とくぎ設定の持ち主の印）を消す
    add hl, de
    ld a, [hl]
    and $F3
    ld [hl], a
    pop hl
    push hl
    ld bc, $000B          ; とうみんの記録 +0B も同じく
    add hl, bc
    call SRD
    and $F3
    call SWR
    pop hl
    ld b, $95
    ret
