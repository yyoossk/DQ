; 担当B：フィールドのメニューに「あずかり」「せってい」「ちゅうだん（扉の中だけ）」を足す
; 組み立ては 20_azukari.py（rgbds）。場所は LOCKS.md の「担当B」

DEF C846   EQU $C846   ; 押された瞬間のボタン（bit0 A,1 B,2 SELECT,3 START,4 右,5 左,6 上,7 下）
DEF C8DA   EQU $C8DA   ; メニューのカーソル
DEF C8EB   EQU $C8EB
DEF C88F   EQU $C88F
DEF C90D   EQU $C90D   ; メニューの段階（1 描く 2 入力 3 選んだ 4 閉じる）
DEF C90E   EQU $C90E   ; 選んだ項目の中の段階
DEF C90F   EQU $C90F   ; 小さなカーソル（自分の項目の中だけで使う）
DEF C914   EQU $C914   ; カーソルの点滅
DEF C969   EQU $C969   ; 旅の扉の中なら 0 以外
DEF C968   EQU $C968   ; 地図の番号（担当O）

DEF PEND   EQU $DEB8   ; メニューを閉じたあとに動かす台本（1 どうぐ 2 モンスター 3 とうみん 4 はいごう 5 ちゅうだん）
DEF TOUMIN EQU $DEB9   ; 1 なら牧場の窓を開いた直後に「とうみん」を選んだことにする
DEF SPAGE  EQU $DEBA   ; せってい：いま描いているページ
DEF PENDK  EQU $DEBB   ; PEND の確かめ（PEND xor $C3。電源を入れた直後のゴミを動かさないため）
DEF AZRET  EQU $DEBC   ; 担当AZ：あずかりの項目を閉じたらメニューへ戻す（$A0+項目＝台本の終わりを待つ、$B0+項目＝メニューを開き直した、$B8+項目＝あずかりの窓を開く。ほかの値＝なし）
DEF AZRETK EQU $DEBD   ; 担当AZ：AZRET の確かめ（AZRET xor $5A。電源を入れた直後のゴミでメニューが開かないように）
; A = AZRET（確かめが合わなければ 0）。HL は そのまま
MACRO GETAZ
    ld a, [AZRETK]
    xor $5A
    ld c, a
    ld a, [AZRET]
    cp c
    jr z, .az\@
    xor a
.az\@
ENDM
; AZRET = A（確かめも書く）
MACRO SETAZ
    ld [AZRET], a
    xor $5A
    ld [AZRETK], a
ENDM

; 設定の値（SRAM）
DEF S_ANIM EQU $BFF0   ; bit0 せんとうアニメ（担当H）
DEF S_FLG  EQU $BFF2   ; bit0 回復 bit1 牧場経験値 bit2 マスター bit3-4 経験値倍率 bit5-6 出会う頻度（担当N）
DEF S_GOLD EQU $BFF4   ; bit0-1 お金の倍率（0=1倍 1=2倍 2=3倍）
DEF S_BANK EQU $BFF5   ; bit0 お金を自動で預ける、bit1 ぜんめつしたときの おかね（1=へらない）・bit2-3 てきの つよさ（0 ふつう 1 つよい 2 とてもつよい）・bit4 たからの ほうこう（担当MA）・bit5 にどめも なりやすく（担当NK2）
DEF S_MAST EQU $BFF3   ; 担当MS：たこくマスター の値（BFF2 bit2=でやすい以上、BFF3 bit0=かならず。せっていの画面ではこの番地を 0〜2 の値として読み書きする）
DEF S_EXPM EQU $BFF1   ; 担当XP：けいけんち の値の目印（BFF1 は読み書きしない。SramRead/SramWriteSet が BFF2 bit3-4 + bit7 を 0〜4 の値として読み書きする。担当XH：5＝はんぶん も同じ形で 0〜5）
DEF S_ARW  EQU $BF01   ; 担当MA：かいだん・たからの ほうこう の値の目印（BF01 は読み書きしない。SramRead/SramWriteSet が BFF6 bit3（かいだん）+ BFF5 bit4×2（たから）を 0〜3 として読み書きする）
DEF S_WALK EQU $BFF6   ; bit0 扉で歩くと回復（担当M）、bit1 クリア後のつよい扉（担当P）、bit2 かならず なかま（担当NK）、bit3 かいだんの ほうこう（担当AR）、bit4 とびらの めやす（担当GT）、bit5 はいごうで だれとでも（担当HA）、bit6 うつしみの説明を聞いた（担当OM。せっていの項目ではない）
DEF FARMMAX EQU 20     ; 牧場（20の枠。連れ歩き・とうみんも含む）

; ---------------------------------------------------------------- バンク0：メッセージ番号 0Axx を 62:06 へ
; 担当SN：前は ROM0[$3F90] に置いていたが、00:3F52-3FD1 は音の処理のビブラートの表（00:3CF2 が読む。$FF が並ぶ所も表の値＝-1）で、
; 曲の途中から音が「ポワンポワン」と揺れていた。00:00D0 へ移した（担当I の入口は 00:00A8-00BD、担当SN の STAT の入口は 00:00BE-00CB）
SECTION "B_msg", ROM0[$00D0]
MsgHook:
    ld e, l
    ld d, h
    ld a, h
    cp $0A
    jp nz, $0EC8          ; 元の rst $00（表は 0EC9）
    ld hl, $6206
    rst $10
    ret

; ---------------------------------------------------------------- バンク04：台本の読み出し（D8D4 bit7 なら自作の台本）
SECTION "B_scr", ROMX[$7F00], BANK[$04]
ScrHook:
    ld a, [$D8D4]
    bit 7, a
    jr nz, .mine
    ld a, [$D8D3]
    jp $71F2
.mine
    ld hl, $6205
    rst $10
    ret

; ---------------------------------------------------------------- バンク06：メニューを閉じたあと、台本を始める
SECTION "B_fld", ROMX[$7F00], BANK[$06]
FieldHook:
    ld a, [C88F]
    or a
    ret nz
    ld a, [PEND]
    or a
    jp z, .ret
    ld b, a
    ld a, [PENDK]
    xor b
    cp $C3
    jr z, .valid
    xor a
    ld [PEND], a
    jp .cont
.valid
    ld a, [C8EB]
    and $13               ; メニュー・台本・窓がまだ動いている
    jp nz, .cont
    xor a
    ld [PEND], a
    ld a, b
    cp 3
    jr nz, .notou
    ld a, $5A
    ld [TOUMIN], a
.notou
    ld a, b
    cp 7                  ; 担当O：いどう
    jr nz, .notidou
    ld a, [$DED0]
    ld e, a
    ld hl, $6E01
    rst $10
    ret
.notidou
    ld a, b
    cp 5
    jr nz, .start
    ld hl, $6701          ; 担当F：中断（扉の中でだけセーブ）
    rst $10
    ld b, 6               ; 「ちゅうだん しました」の台本
.start
    ld hl, $D8D8
    res 0, [hl]
    res 1, [hl]
    ld a, b                ; QA2：1〜4（預かり所・牧場・とうみん・配合）は窓をいつも下に
    dec a                  ;（その場所の会話と同じ。人の位置で上に決まると、閉じるとき上を消して下の窓が残った）
    cp 4
    jr nc, .nobot
    set 0, [hl]
.nobot
    ld a, b
    or $80
    ld [$D8D4], a
    xor a
    ld [$D8D7], a
    ld hl, $0405
    rst $10
    ld a, [$D8D7]
    or a
    ret z
    bit 1, a
    ret z
    ld a, $FF
    ld [$C917], a
    ld [$C918], a
    ld hl, C8EB
    set 0, [hl]
    xor a
    ld [$C915], a
    ld [$C916], a
    ret
.ret                      ; 担当AZ：あずかりの台本が終わったら（地図は描き直さずに）メニューを開き直す
    ld a, [C8EB]
    and $13
    jr nz, .cont
    ld a, [$D8D7]          ; 台本が まだ動いている
    or a
    jr nz, .cont
    ld hl, $D8D4
    res 7, [hl]            ; 自作の台本の印を消す（D1_menubg の地図の絵の動きを止める印でもある。担当MA：ちゅうだん・まんたん の文のあとも消す）
    GETAZ
    and $F8
    cp $A0
    jr nz, .cont
    ld a, [AZRET]
    xor $10                ; $A0+項目 → $B0+項目（MenuBox で あずかりの窓へ）
    SETAZ
    ld hl, C8EB            ; 06:6269 と同じ：メニューを開く
    set 1, [hl]
    xor a
    ld [C90D], a
    ld [C90E], a
    ld [C90F], a
    ld [$C910], a
.cont
    jp $6039

; ---------------------------------------------------------------- バンク12：牧場の窓で「とうみん」を最初から選ぶ
SECTION "B_farm", ROMX[$7F00], BANK[$12]
FarmHook:
    ld a, [TOUMIN]
    cp $5A
    jr nz, .orig
    xor a
    ld [TOUMIN], a
    ld a, 4
    ld [C8DA], a
    jp $452A
.orig
    ld de, $4555
    jp $450A

; ---------------------------------------------------------------- バンク07：フィールドのメニュー
SECTION "B_menu", ROMX[$7C00], BANK[$07]

; 07:402B から（元の「ld de,$6EFA / call $6799」の代わり）
MenuBox:
    GETAZ                 ; 担当AZ：あずかりの項目から戻ったら、カーソルを あずかり にして あずかりの窓を開く
    and $F8
    cp $B0
    jr nz, .draw
    ld a, 4               ; カーソルを あずかり に
    ld [C8DA], a
    ld hl, $C8A1
    set 1, [hl]           ; QuickClose で隠した人の絵（スプライト）を戻す（メニューの間は元のゲームが出さない。閉じると出る）
    ld a, [AZRET]
    or $08                ; $B8+項目：Azukari が項目を読む
    SETAZ
    pop hl                ; 07:402B からの戻り先（402E）と 07:4017 の中の戻り先（4021）を捨てて、
    pop hl                ; 手持ちの絵（07:405C）を描かずに「あずかり で A を押した」所（07:4438：音なし）へ。そこで窓を描き直して C90D=3
    jp $4438
.draw
    ld hl, $6200          ; 右の小窓（担当MA：ちゅうだん／いどう と まんたん。62:00 が C500 に直接描く）
    rst $10
    ld de, BoxMain
    call $6799
    ld hl, sp + 2         ; 担当MA：07:4442（項目を選んだとき 07:443F の描き直し）から呼ばれたら E=1（字のタイルは描き直さない。
    ld a, [hl+]           ;   描き直すと 画面に出ている字が1字ずつ消えて また出るのが見えた）
    cp $42
    jr nz, .e
    ld a, [hl]
    cp $44
.e
    ld e, 0
    jr nz, .e0
    inc e
.e0
    ld hl, $6208          ; 担当MA：字（タイル C8-D3・3A-3E）を描いて C500 に置く。つよさ から戻ったときだけは いったん空白にして、
    rst $10               ; 窓を画面に写した（07:4021）あとの InfoOpen（62:0B）で描く（つよさ の画面は モンスターの絵に タイル B0-D3 を
    ret                   ; 使うので、つよさ が出ている間に字を描くと 絵の下に「あずかり せってい まんたん」が出ていた）

; 担当O：6番目の項目を出すか（NZ＝出す）。扉の中、または町（地図 $30 未満、テリーの家 $2F を除く）
Slot6:
    ld a, [C969]
    or a
    ret nz
    ld a, [C968]
    cp $2F
    jr z, .no
    cp $30
    jr nc, .no
    or 1
    ret
.no
    xor a
    ret

; 07:43D0 から：十字キー（メニューの入力の毎フレーム）
NewDir:
    ld hl, $620B          ; 担当MA：あとで描くことにした字（START の窓を閉じたとき など）をここで描く
    rst $10
    ld a, [C846]
    and $F0
    jp z, $43F6
    ld c, 0
    bit 4, a
    jr nz, .got
    inc c
    bit 5, a
    jr nz, .got
    inc c
    bit 6, a
    jr nz, .got
    inc c
.got
    ld hl, NbField
    call Slot6
    jr z, .t
    ld hl, NbGate
.t
    ld a, [C8DA]
    and $7F
    add a, a
    add a, a
    add a, c
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hl]
    ld [C8DA], a
    xor a
    ld [C914], a
    jp $445C

; 右 左 上 下（担当MA：7＝まんたん。右の小窓の 行5。6＝ちゅうだん／いどう は 行4）
NbField:
    db 1,1,4,2, 0,0,5,3, 3,3,0,4, 2,2,1,5, 5,7,2,0, 7,4,3,1, 7,7,7,7, 4,5,7,7
NbGate:
    db 1,6,4,2, 6,0,5,3, 3,6,0,4, 6,2,1,5, 5,7,2,0, 7,4,3,1, 0,1,7,7, 4,5,6,6

; カーソルの位置（C500 の画面の中）
CurMain:
    dw $0021, $0026, $0061, $0066, $00A1, $00A6, $008D, $00AD, $FFFF

; 07:44A8 から：選んだ項目
NewSel:
    ld a, [C8DA]
    and $7F
    cp 4
    jr nc, .mine
    or a                  ; 担当MA：つよさ は すぐに絵をタイル B0-D3 に描くので、その前に画面の字（C8-D3・3A-3E）を消す
    jr nz, .orig          ;（メニューが見えている数フレーム、字の所に絵のかけらが出ていた）
    ld hl, $620A
    rst $10
.orig
    ld a, [C8DA]
    jp $44AB
.mine
    sub 4
    rst $00
    dw Azukari, Settei, Chuudan, Mantan

Mantan:                   ; 担当MA：メニューの中で 75:02 が治し（閉じるときに下の段の状態のしるしが描き直される）、
    ld hl, $7502          ; 閉じたあと FieldHook が 台本 10〜13（E）で文を出す
    rst $10
    ld a, e
    jr Chuudan.go
Chuudan:
    ld a, [C969]          ; 担当O：扉の外なら「いどう」
    or a
    jp z, Idou
    ld a, 5
.go
    call SetPend
    ld a, 4
    ld [C90D], a
    ret

; ---- あずかり
Azukari:
    ld a, [C90E]
    or a
    jr nz, .input
    GETAZ                 ; 担当AZ：項目から戻ったとき（$B8+項目）は その項目にカーソル
    ld b, a
    and $F8
    cp $B8
    ld a, 0
    jr nz, .first
    ld a, b
    and 3
.first
    ld [C90F], a
    xor a
    SETAZ
    ld hl, $6201          ; 選択肢の文字と「ぼくじょう あと Nひき」を描く
    rst $10
    ld de, BoxAz
    call $6799
    ld de, BoxFarm
    call $6799
    call $67CA
    ld hl, C90E
    inc [hl]
    jr .cur
.input
    ld a, [C846]
    bit 1, a
    jp nz, CloseBack      ; 担当AR：同じ3か所をまとめた（バンク07 の空きを作るため）
    bit 0, a
    jr z, .noA
    ld a, $59
    call $1EFF
    ld a, [C90F]
    or $A0                ; 担当AZ：終わったらメニューのこの項目へ戻す
    ld b, a
    SETAZ
    ld a, b
    and 3
    inc a
    call SetPend
    jp QuickClose
.noA
    ld b, a
    ld a, [C90F]
    bit 6, b
    jr z, .noU
    dec a
    jr .mv
.noU
    bit 7, b
    jr z, .cur
    inc a
.mv
    and 3
    ld [C90F], a
    xor a
    ld [C914], a
.cur
    ld de, CurAz
    ld a, [C90F]
    call $6B51
    ret

; ---- 担当O：いどう（窓・行き先・カーソル・入力はすべて 6E:03。C=3 なら画面を写す）
Idou:
    ld hl, $6E03
    rst $10
    ld a, c               ; 答えは C（rst $10 は A を戻す）
    cp 3
    jp z, $67CA
    dec a
    jp z, CloseBack
    dec a
    ret nz
    ld a, 7
    call SetPend
    ld a, 4
    ld [C90D], a
    ret

; 担当AZ：あずかりの項目を選んだとき。メニューを閉じるが、地図の絵・地図は読み直さない（07:69C1 の描き直しを省く）。
; 画面は空白のまま、台本の窓（預かり所・牧場・配合）をその上に出し、終わったら FieldHook がメニューを開き直す
QuickClose:
    call $694C            ; C500 を空白に
    call $67CA            ; BG へ
    ld hl, $170A          ; BG の色（属性）を窓の色に（07:69C7 と同じ）
    rst $10
    ld hl, $C8A1
    res 1, [hl]           ; 人の絵（スプライト）を隠す（LCDC の写し。00:1619 が FF40 へ）
    ld hl, C8EB
    res 1, [hl]
    xor a
    ld [C90D], a
    ret

CloseBack:                ; B：窓を閉じてメニューへ戻る
    call $694C
    ld a, 1
    ld [C90D], a
    ret

SetPend:
    ld [PEND], a
    xor $C3
    ld [PENDK], a
    ret

CurAz:
    dw $010A, $012A, $014A, $016A, $FFFF

; ---- せってい（担当ST2：14項目を 1ページ7項目・2ページ（7・7）に詰めた。項目の並び・ページ・窓は 62 の表と 62:02/04/07）
Settei:
    ld a, [C90E]
    or a
    jr nz, .input
    ld hl, $620A          ; 担当MA：せっていの値・矢印（タイル 3A-3F）を描く前に 画面の字を消す（右の小窓の字が化けて見えた）。戻るときは あとで描く
    rst $10
    xor a
    ld [C90F], a
    call SetDraw
    ld hl, C90E
    inc [hl]
    jr .cur
.input
    ld a, [C846]
    bit 1, a
    jp nz, CloseBack      ; 担当AR：同じ3か所をまとめた（バンク07 の空きを作るため）
    ld b, a
    and $30
    jr z, .noLR
    ld c, 1
    bit 4, b
    jr nz, .lr
    ld c, $FF
.lr
    ld a, [C90F]
    ld d, a
    ld e, c
    ld hl, $6203          ; 値を変えて描き直す（D=項目 E=向き。rst $10 は BC を壊す）
    rst $10
    ld a, $59
    call $1EFF
    jr .cur
.noLR
    ld a, b
    and $C0
    jr z, .cur
    ld e, a
    ld hl, $6204          ; 上下：C90F を動かす（E=1 ならページが変わった）
    rst $10
    xor a
    ld [C914], a
    ld a, e
    or a
    call nz, SetDrawP
.cur
    ld hl, $6207          ; E = ページの中の行
    rst $10
    ld a, e
    ld de, CurSet
    call $6B51
    ret

SetDrawP:                 ; 担当V2：ページが変わったとき。前のページの字を画面から先に消す（新しいページの字をタイルに描いてから
    ld hl, $620D          ;   窓を写し終えるまでの十数コマ、前のページの行に新しいページの字が混ざって「おかねおかね…」と見えた）
    rst $10
SetDraw:
    call $694C
    ld hl, $6202          ; C90F のページの窓と文字を C500 の画面に描く（rst $10 は BC を壊す）
    rst $10
    call $67CA
    ret

CurSet:
    dw $0021, $0061, $00A1, $00E1, $0121, $0161, $01A1, $FFFF
; ---- 窓の形（6799 の形式：位置、D8=次の行、D9=終わり）
BoxMain:
    dw $0000
    db $FA
    ds 10, $EF
    db $FB, $D8
    db $FE, $E0, $00, $01, $02, $E0, $E0, $03, $04, $05, $E0, $FF, $D8
    db $FE
    ds 10, $E0
    db $FF, $D8
    db $FE, $E0, $06, $07, $08, $E0, $E0, $02, $07, $09, $0A, $FF, $D8
    db $FE
    ds 10, $E0
    db $FF, $D8
    db $FE, $E0, $C8, $C9, $CA, $CB, $E0, $CC, $CD, $CE, $CF, $FF, $D8
    db $FC
    ds 10, $EE
    db $FD, $D9

BoxAz:
    dw $00E9
    db $FA
    ds 8, $EF
    db $FB, $D8
    db $FE, $E0, $8E, $8F, $90, $91, $92, $93, $94, $FF, $D8
    db $FE, $E0, $95, $96, $97, $98, $99, $E0, $E0, $FF, $D8
    db $FE, $E0, $9A, $9B, $9C, $9D, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $9E, $9F, $A0, $A1, $E0, $E0, $E0, $FF, $D8
    db $FC
    ds 8, $EE
    db $FD, $D9

BoxFarm:
    dw 13*32+9
    db $FA
    ds 8, $EF
    db $FB, $D8
    db $FE, $E0, $A2, $A3, $A4, $A5, $A6, $E0, $E0, $FF, $D8
    db $FE, $E0, $A7, $A8, $A9, $AA, $AB, $AC, $AD, $FF, $D8
    db $FC
    ds 8, $EE
    db $FD, $D9

; ---- 担当SW：メニューで START の窓（マスター・まものずかん・ぼくじょう、C92F=1）を開け閉めしたとき。
; 元のゲームは START で C500 の行5〜12 を空白にして 405C（手持ちの絵か START の窓）を描くだけで、メニューの窓は描き直さない。
; 足した3行目（あずかり せってい：行5）・下の枠（行6）・右の小窓（ちゅうだん／いどう：行3〜5）が消え、
; START の窓が名前「テリー」をタイル 3C-3F に描くので、小窓の字（3A-3E）が「いどテリー」に化けたまま残っていた。
; 07:4413（START で切り替え）の call $405C → InfoTog：閉じたらメニューの窓と字（62:00）を描き直す。
; 07:4024（メニューを開く。C92F はメニューを閉じても残る）の call $405C → InfoOpen。
; START の窓が出ている間は、元のゲームと同じ見た目（2行の窓、下の枠は行4、右の小窓なし）にする。
InfoTog:
    ld a, [$C92F]         ; 担当MA：START の窓を開くとき：窓が名前「テリー」をタイル 3C-3F に描く前に 画面の字を消す（「いどテリー」と見えた）。
    or a                  ;   閉じるとき（62:0C）：START の窓が出ている間に字を描くと「テリー」が化けるので、MenuBox が字の所を空白にし、
    ld hl, $620A          ;   次のフレームの NewDir（62:0B）で描く
    jr nz, .n
    ld hl, $620C
.n
    rst $10
    call $405C
    ld a, [$C92F]
    or a
    jr nz, InfoFix
    jp MenuBox.draw
InfoOpen:
    ld hl, $620B          ; 担当MA：つよさ から戻ったときは ここで字を描く（62:0B）
    rst $10
    call $405C
    ld a, [$C92F]
    or a
    ret z
InfoFix:
    ld de, BoxInfo
    call $6799
    ld de, BoxInfo2
    jp $6799

; カーソルの表（07:4052・07:445C の ld de,CurMain → call PickCur）。START の窓が出ている間は
; 行5（あずかり・せってい）と右の小窓のカーソルを画面の外の列（C514-C516）に置き、窓の枠を消さない
PickCur:
    ld de, CurInfo
    ld a, [$C92F]
    or a
    ret nz
    ld de, CurMain
    call Slot6            ; 担当MA：右の小窓が まんたん だけ（行4 が上の枠）のときは 6 のカーソルを画面の外へ
    ret nz                ;（カーソルの処理は選んでいない所を空白で消すので、行4 列13 の枠が欠けていた）
    ld de, CurNo6
    ret
CurNo6:
    dw $0021, $0026, $0061, $0066, $00A1, $00A6, $0016, $00AD, $FFFF
CurInfo:
    dw $0021, $0026, $0061, $0066, $0014, $0015, $0016, $0017, $FFFF

BoxInfo:                  ; 行3〜4 の右（小窓）を空白に
    dw $006C
    ds 8, $E0
    db $D8
    ds 8, $E0
    db $D9
BoxInfo2:                 ; 行4 の左を下の枠に（行5 からは START の窓）
    dw $0080
    db $FC
    ds 10, $EE
    db $FD, $D9

; ---------------------------------------------------------------- バンク62
SECTION "B_62", ROMX[$4000], BANK[$62]
    db $62
    dw DrawMainWords   ; 00
    dw DrawAzWords     ; 01
    dw DrawSetPage     ; 02 C90F のページを描く
    dw ChangeSet       ; 03 D=項目 E=+1/-1
    dw SetMove         ; 04 E=上下のボタン → E=1 ならページが変わった
    dw ScriptFetch     ; 05
    dw MyMessage       ; 06 E=番号
    dw SetRow          ; 07 → E=ページの中の行
    dw MenuWords       ; 08 担当MA：MenuBox から。字を描いて C500 に置く（つよさ から戻ったときは空白にして 0B へ回す）
    dw Words           ; 09 担当MA：字のタイルを描き、C500（E≠0 なら画面にも）に置く
    dw HideWords       ; 0A 担当MA：つよさ に入る前。画面（BG）の字の所を空白に
    dw LateWords       ; 0B 担当MA：InfoOpen・NewDir から。あとで描くことにした字
    dw DeferWords      ; 0C 担当MA：START の窓を閉じるとき。字を あとで描く印だけ
    dw BlankSet        ; 0D 担当V2：せっていの窓の中（行1〜15・列1〜18）を画面（BG）だけ空白 E0 に
; 文字を VRAM のタイルに描く：HL=VRAM D=幅 B=文字列の番号（行は1）
DrawStr:
    ; 元の文字描きの状態 C822-C839（表の番号・バンク C824・描く位置など24バイト）を
    ; スタックに保存して、描いたあと元に戻す（担当B2：これを戻さないと、あとで元のゲームが
    ; つよさ・どうぐの小窓などの文字を、ちがう表・ちがうバンクから読んで文字が化ける）
    push hl
    push de
    push bc
    add sp, -24
    ld hl, sp + 0
    ld d, h
    ld e, l
    ld hl, $C822
    ld c, 24
.save
    ld a, [hl+]
    ld [de], a
    inc de
    dec c
    jr nz, .save
    ld hl, sp + 24
    ld c, [hl]
    inc hl
    ld b, [hl]
    inc hl
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, l
    ld [$C827], a
    ld a, h
    ld [$C828], a
    ld a, 1
    ld [$C829], a
    ld a, d
    ld [$C82A], a
    xor a
    ld [$C822], a
    ld a, b
    ld [$C823], a
    ld de, StrGroups
    call $0568
    call $05BA
    ld hl, sp + 0
    ld d, h
    ld e, l
    ld hl, $C822
    ld c, 24
.rest
    ld a, [de]
    ld [hl+], a
    inc de
    dec c
    jr nz, .rest
    add sp, 24
    pop bc
    pop de
    pop hl
    ret


; タイル番号 → VRAM（00-7F は $9000 + 番号*16、80-FF は $8000 + 番号*16）
MACRO TILE
    ld hl, $9000 + (\1) * 16 - ((\1) >= $80) * $1000
ENDM

; メニューの「あずかり」「せってい」と右の小窓は、元のゲームが続けて描く手持ちの絵
; （5C-7F・80-A3・A4-C7、07:405C）と重ならないタイルに描く（担当VT）：
; C8-CF（メニューでは使われない。会話の窓の文字が使う所で、フィールドの絵ではない）と
; 3A-3E（フィールドの地図の絵。メニューでは使われず、閉じると元のゲームが描き直す）
; 担当MA：62:00 は右の小窓を C500 に描くだけ。字のタイル（あずかり せってい C8-CF、ちゅうだん／いどう 3A-3E、まんたん D0-D3）は
; 62:09 Words が 窓を画面に写したあとに描く
DrawWords:
    TILE $C8
    ld d, 4
    ld b, STR_AZ
    call DrawWord
    TILE $CC
    ld d, 4
    ld b, STR_SET
    call DrawWord
    TILE $3A
    ld d, 5
    ld b, STR_CHU
    ld a, [C969]
    or a
    jr nz, .chu
    ld b, STR_IDOU        ; 担当O
.chu
    call DrawWord
    TILE $D0              ; 担当MA：まんたん（D0-D3。C8-D3 はメニュー・フィールドの絵では使われない所。担当VT）
    ld d, 4
    ld b, STR_MAN
    jp DrawWord

; HL=VRAM D=幅 B=文字列：いったん WRAM DC41（戦闘の文の置き場。フィールドでは 0。使ったら 0 に戻す）に描いてから VRAM へ写す。
; DrawStr（00:0568）は 先にそのタイルを空白にしてから1字ずつ描くので、画面に出ている字が消えて また出るのが見えた
DrawWord:
    push hl
    push de
    ld hl, $DC41
    call DrawStr
    pop de
    pop hl
    ld a, d
    swap a                ; 幅×16
    ld c, a
    ld de, $DC41
.c  ld a, [de]
    call $1E8C            ; STAT を見て [HL+] に書く
    xor a
    ld [de], a
    inc de
    dec c
    jr nz, .c
    ret

; 字の所（C500 の場所・タイル）。$FF で終わり。3つ目の組（ちゅうだん／いどう）は 右の小窓が2行のときだけ
WordPos:
    dw $C500 + 5*32 + 2
    db $C8, 4
    dw $C500 + 5*32 + 7
    db $CC, 4
    dw $C500 + 5*32 + 14
    db $D0, 4
    dw $C500 + 4*32 + 14
    db $3A, 5
    db $FF

; 担当MA：字を あとで描く印（WRAM DE98。$A7＝画面の字を消した（つよさ・せってい・START の窓に入った）、$A8＝字を あとで描く。まんたん の NB と同じ所で、
; まんたん はメニューで「まんたん」を選んだときだけ使い、ここは つよさ に入ってから戻るまでだけ）
DEF TSFLAG EQU $DE98
; 62:08（E=1：項目を選んだときの描き直し。字のタイルはもう出ているので C500 に置くだけ。ただし あずかり の項目から戻ったとき
; （AZRET $B8+：台本の窓が タイル B0-D3 に字を書いている）は描き直す）
MenuWords:
    ld a, [TSFLAG]
    cp $A7
    jr z, .defer
    ld a, e
    or a
    jr z, .fresh
    GETAZ
    and $F8
    cp $B8
    jr z, .draw
    ld e, 1
    jr PutWords
.fresh                    ; 担当MT：メニューを描き直す前の画面（BG）がまだ出ているとき（とくぎ・どうぐ を使った文「キズが かいふくした！」の窓など）は
    call WordCellBlank    ;   あとで描く。会話の窓の字は タイル B0-D3（2行目は C2-D3）なので、いま描くと 窓を写し終えるまでの数コマ
    jr nz, .defer         ;   「キズが かいあずかりせっていまんたん」と出ていた。メニューを開いた直後（07:696C が画面を全部 E0 にした）だけ すぐ描く
.draw
    ld e, 1
    jr Words.e            ; ふだん：描いて C500 に置く
.defer                    ; 画面の字を消したあと（つよさ・せってい・START の窓）：空白にして あとで描く（62:0B）
    ld a, $A8
    ld [TSFLAG], a
    ld e, 0
    jr PutWords
; 62:0B
LateWords:
    ld a, [TSFLAG]
    cp $A8
    ret nz
    xor a
    ld [TSFLAG], a
    ld a, [$C92F]         ; START の窓が出ていなければ 画面（BG）にも直接置く（このあと 07:4027 でも写す）
    xor 1
    ld e, a
; 62:09 字のタイルを描き、C500 に置く（E≠0 なら画面にも直接置く）
Words:
    ld a, e
    or a
    ld e, 1
    jr z, .e
    ld e, 3
.e
    push de
    call DrawWords
    pop de
    jr PutWords
; 62:0C
DeferWords:
    ld a, $A7
    ld [TSFLAG], a
    ret
; 62:0A 画面（BG）の字の所を空白に（C500 はそのまま）。NewSel は選んだ項目の処理を毎フレーム呼ぶので、つよさ に入った最初の1回だけ
HideWords:
    ld a, [TSFLAG]
    cp $A7
    ret z
    ld a, $A7
    ld [TSFLAG], a
    ld e, 4
; E bit0＝タイル（0 なら空白 E0）、bit1＝C500 に加えて画面にも、bit2＝画面だけ。作業に DEC0-DEC2（せっていの作業と同じ所。同時には使わない）
DEF WTile EQU $DEC0
DEF WCnt  EQU $DEC1
DEF WMode EQU $DEC2
PutWords:
    ld a, e
    ld [WMode], a
    ld hl, WordPos
.l
    ld a, [hl+]
    cp $FF
    ret z
    ld c, a
    ld a, [hl+]
    ld b, a               ; BC = C500 の場所
    ld a, [hl+]
    ld [WTile], a
    ld a, [hl+]
    ld [WCnt], a
    push hl
    ld a, [WTile]
    cp $3A
    jr nz, .go
    call SmallTwo         ; ちゅうだん／いどう は 右の小窓が2行のときだけ
    jr z, .skip
.go
    ld a, [WMode]
    bit 2, a
    jr nz, .bg
    ld h, b
    ld l, c
    call .fill
    ld a, [WMode]
    bit 1, a
    jr z, .skip
.bg
    ld h, b
    ld l, c
    call BgAddr
    call .fillv
.skip
    pop hl
    jr .l
.fill                     ; C500 の HL から
    call .first
.f1 ld [hl+], a
    bit 0, e
    jr z, .f2
    inc a
.f2 dec d
    jr nz, .f1
    ret
.fillv                    ; 画面の HL から（よこは 32 で回る）
    call .first
.v1 call $1E80            ; STAT を見て書く
    bit 0, e
    jr z, .v2
    inc a
.v2 ld b, a
    ld a, l
    inc a
    and $1F
    ld c, a
    ld a, l
    and $E0
    or c
    ld l, a
    ld a, b
    dec d
    jr nz, .v1
    ret
.first                    ; D = 数、E = 方法、A = 最初のタイル（空白なら E0）
    ld a, [WCnt]
    ld d, a
    ld a, [WMode]
    ld e, a
    ld a, [WTile]
    bit 0, e
    ret nz
    ld a, $E0
    ret

; HL（C500 の場所）→ HL（画面 BG の場所。C911/C912 から 07:67CA と同じ回り方）。A・C は壊れる
BgAddr:
    push de
    ld a, l
    sub LOW($C500)
    ld e, a
    ld a, h
    sbc HIGH($C500)
    ld d, a               ; DE = 行×32 + 列
    ld a, e
    and $1F
    ld c, a               ; 列
    ld a, e
    and $E0
    ld e, a               ; DE = 行×32
    ld a, [$C911]
    ld l, a
    ld a, [$C912]
    ld h, a
    add hl, de
    ld a, h
    and $03
    or $98
    ld h, a
    ld a, l
    add a, c
    and $1F
    ld c, a
    ld a, l
    and $E0
    or c
    ld l, a
    pop de
    ret

; 担当MT：Z なら 画面（BG）の 行0列0（メニューの窓の左上）と 行5列2（あずかり の字）が どちらも空白 E0
;（メニューを開いた直後：07:696C が BG を全部 E0 にしている）。NZ なら 前の画面（メニュー・文の窓など）がまだ出ている。A・C・HL は壊れる
WordCellBlank:
    ld hl, $C500
    call .one
    ret nz
    ld hl, $C500 + 5*32 + 2
.one
    call BgAddr
.w  ldh a, [$FF41]        ; STAT のモード 0・1 で読む（そのあとのモード 2 も読める）
    and 2
    jr nz, .w
    ld a, [hl]
    cp $E0
    ret

; NZ なら 右の小窓は2行（ちゅうだん／いどう もある：扉の中・町。07 の Slot6 と同じ決まり）。A は壊れる
SmallTwo:
    ld a, [C969]
    or a
    ret nz
    ld a, [C968]
    cp $2F
    jr z, .one
    cp $30
    jr nc, .one
    or 1
    ret
.one
    xor a
    ret

DrawMainWords:
; 担当MA：右の小窓（列12〜19）を C500 に描く。扉の中・町（07 の Slot6）は 行3〜6：ちゅうだん／いどう（行4）・まんたん（行5）、
; ほかは 行4〜6：まんたん（行5）だけ（行3 は空白）。メインの窓（列0〜11・行0〜6）と START の窓（行5〜）とは重ならない
    ld hl, $C500 + 3*32 + 12
    ld a, [C969]
    or a
    jr nz, .two
    ld a, [C968]
    cp $2F
    jr z, .one
    cp $30
    jr c, .two
.one
    ld b, $E0             ; 行3：空白
    ld c, $E0
    ld d, $E0
    call SmallRow
    jr .top
.two
    call SmallTop         ; 行3：上の枠
    ld de, SmallChu       ; 行4：ちゅうだん／いどう
    call SmallCopy
    jr .man
.top
    call SmallTop         ; 行4：上の枠
.man
    ld de, SmallMan       ; 行5：まんたん
    call SmallCopy
    ld b, $FC             ; 行6：下の枠
    ld c, $EE
    ld d, $FD
SmallRow:                 ; HL の行（列12〜19）に B・C×6・D。HL は次の行の列12 へ
    ld [hl], b
    inc hl
    ld a, c
    ld e, 6
.r  ld [hl+], a
    dec e
    jr nz, .r
    ld [hl], d
    ld de, 32 - 7
    add hl, de
    ret
SmallTop:
    ld b, $FA
    ld c, $EF
    ld d, $FB
    jr SmallRow
SmallCopy:                ; DE の8バイトを HL の行へ。HL は次の行の列12 へ
    ld c, 8
.c  ld a, [de]
    inc de
    ld [hl+], a
    dec c
    jr nz, .c
    ld de, 32 - 8
    add hl, de
    ret
SmallChu: db $FE, $E0, $3A, $3B, $3C, $3D, $3E, $FF
SmallMan: db $FE, $E0, $D0, $D1, $D2, $D3, $E0, $FF

DrawAzWords:
    TILE $8E
    ld d, 7
    ld b, STR_DOU
    call DrawStr
    TILE $95
    ld d, 5
    ld b, STR_MON
    call DrawStr
    TILE $9A
    ld d, 4
    ld b, STR_TOU
    call DrawStr
    TILE $9E
    ld d, 4
    ld b, STR_HAI
    call DrawStr
    TILE $A2
    ld d, 5
    ld b, STR_FARM1
    call DrawStr
    ; 空いている枠を数える（各モンスターの先頭が 0 なら空き）
    ld hl, $CAC1
    ld bc, $95
    ld d, FARMMAX
    ld e, 0
.cnt
    ld a, [hl]
    or a
    jr nz, .used
    inc e
.used
    add hl, bc
    dec d
    jr nz, .cnt
    ; 「あと NNひき」
    ld hl, FarmBuf
    ld a, $24             ; あ
    ld [hl+], a
    ld a, $38             ; と
    ld [hl+], a
    ld a, $90
    ld [hl+], a
    ld a, e
    ld d, 0
.ten
    cp 10
    jr c, .one
    sub 10
    inc d
    jr .ten
.one
    ld e, a
    ld a, d
    or a
    ld a, $90             ; 十の位が 0 なら空白
    jr z, .sp
    ld a, d
.sp
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, $3F             ; ひ
    ld [hl+], a
    ld a, $2A             ; き
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    TILE $A7
    ld d, 7
    ld b, STR_FARM2
    call DrawStr
    ret

; ---- せってい（担当GT：3ページ。項目は画面の並びの順。値の SRAM のビットは前と同じ）
; 1項目：ラベルの文字列番号, SRAM, ずらし, 選べる数, 値の文字列番号（最大4つ。担当EH：9バイトに。担当XH：値6つ・11バイト）
MACRO ITEM
    db \1
    dw \2
    db \3, \4, \5, \6, \7
    IF _NARG >= 8
    db \8
    ELSE
    db 0
    ENDC
    IF _NARG >= 9
    db \9
    ELSE
    db 0
    ENDC
    IF _NARG >= 10
    db \<10>
    ELSE
    db 0
    ENDC
ENDM
DEF ITEMSIZE EQU 11   ; 担当XP：値を5つまで → 担当XH：6つまで（けいけんち の はんぶん）

Items:
    ; 1ページ（担当ST2：1ページ7項目。最後のページ以外に空きを作らない。担当MA：16項目・3ページ（7・7・2）。担当NK2：17項目（7・7・3））
    ITEM STR_L0,  S_ANIM, 0, 2, STR_FUTSUU, STR_MIJIKAI, 0
    ITEM STR_L1,  S_FLG,  0, 2, STR_SHINAI, STR_SURU, 0
    ITEM STR_L2,  S_FLG,  1, 2, STR_SHINAI, STR_SURU, 0
    ITEM STR_L3,  S_MAST, 0, 3, STR_FUTSUU, STR_DEYASUI, STR_KANARAZU   ; 担当MS：0 ふつう 1 でやすい 2 かならず（S_MAST は SramRead/SramWrite が BFF2 bit2・BFF3 bit0 から作る）
    ITEM STR_L4,  S_EXPM, 0, 6, STR_1BAI, STR_2BAI, STR_3BAI, STR_5BAI, STR_10BAI, STR_HANBUN   ; 担当XP：0〜4＝1・2・3・5・10ばい（0〜2 は前と同じ BFF2 bit3-4）。担当XH：5＝はんぶん（0.5ばい。値 0〜5 を +1 で回ると 画面では はんぶん→1→2→3→5→10ばい の輪）
    ITEM STR_L5,  S_FLG,  5, 4, STR_FUTSUU, STR_SUKUNAME, STR_DENAI, STR_OOME   ; 担当EH：3=おおめ（左右で回ると でない→おおめ→ふつう、ふつうの左が おおめ）
    ITEM STR_TSUYOSA, S_BANK, 2, 3, STR_FUTSUU6, STR_TSUYOI6, STR_TOTEMO   ; 担当MA：てきの つよさ（BFF5 bit2-3。値は6マス＝WIDE）
    ; 2ページ
    ITEM STR_L6,  S_GOLD, 0, 3, STR_1BAI, STR_2BAI, STR_3BAI
    ITEM STR_ZENMETSU, S_BANK, 1, 2, STR_HANBUN, STR_HERANAI, 0   ; 担当MA：ぜんめつしたときの おかね（BFF5 bit1）
    ITEM STR_L7,  S_BANK, 0, 2, STR_SHINAI, STR_SURU, 0
    ITEM STR_L10, S_WALK, 2, 2, STR_SHINAI, STR_SURU, 0   ; 担当NK：かならず なかま
    ITEM STR_NIDOME, S_BANK, 5, 2, STR_SHINAI, STR_SURU, 0   ; 担当NK2：にどめも なりやすく（BFF5 bit5。D8_join.asm NkDex・90_battleui.asm HeartLevel）
    ITEM STR_L13, S_WALK, 5, 2, STR_SHINAI, STR_SURU, 0   ; 担当HA：はいごうで だれとでも
    ITEM STR_L8,  S_WALK, 0, 2, STR_SHINAI, STR_SURU, 0
    ; 3ページ（担当NK2：17項目・7・7・3）
    ITEM STR_L9,  S_WALK, 1, 2, STR_SHINAI, STR_SURU, 0   ; 担当P：クリアごの つよいとびら
    ITEM STR_L12, S_WALK, 4, 2, STR_SHINAI, STR_SURU, 0   ; 担当GT：とびらの めやす（55）
    ITEM STR_L11, S_ARW,  0, 4, STR_SHINAI, STR_KAIDAN, STR_TAKARA, STR_DOCHIRA   ; 担当AR→担当MA：かいだん・たからの ほうこう（S_ARW＝BFF6 bit3 + BFF5 bit4×2）
DEF NITEMS EQU 17
DEF WIDEITEM EQU 6     ; 担当MA：値を6マスで描く項目（てきの つよさ。とてもつよい が6字）。値のタイルは B0-B5（WIDETILE）
DEF WIDETILE EQU $B0
; ページごとの最初の項目（と、終わり）。1ページの項目は7つまで（窓の行・値のタイル ValBase・カーソル CurSet が7つ分。
; 窓は画面の高さいっぱい：項目は行1〜14、ページの数字は行15、下の枠は行16）
PageStart:
    db 0, 7, 14, NITEMS
DEF PAGEROW EQU 15     ; ページの数字の行

; B=項目番号 → HL=その項目の表
ItemPtr:
    ld a, b
    add a, a
    add a, a
    add a, a              ; *8
    add a, b
    add a, b
    add a, b              ; *11（担当XH）
    ld e, a
    ld d, 0
    ld hl, Items
    add hl, de
    ret

; A=項目番号 → B=ページ C=ページの中の行（HL は壊れる）
PagePos:
    ld c, a
    ld b, 0
    ld hl, PageStart+1
.l  ld a, c
    cp [hl]
    jr c, .got
    inc hl
    inc b
    jr .l
.got
    dec hl
    ld a, c
    sub [hl]
    ld c, a
    ret

; 62:04 上下（E の bit6 上・bit7 下）：C90F を動かす（端で反対へ回る）。E=1 ならページが変わった
SetMove:
    ld a, [C90F]
    bit 6, e
    jr z, .dn
    dec a
    cp $FF
    jr nz, .ok
    ld a, NITEMS-1
    jr .ok
.dn
    inc a
    cp NITEMS
    jr c, .ok
    xor a
.ok
    ld [C90F], a
    call PagePos
    ld a, [SPAGE]
    cp b
    ld e, 0
    ret z
    inc e
    ret

; 62:07 E = C90F のページの中の行（カーソルの位置）
SetRow:
    ld a, [C90F]
    call PagePos
    ld e, c
    ret

; SRAM を読む（HL=番地 → A）
SramRead:
    ld a, $0A
    ld [$0000], a
    ld a, h               ; 担当MS：S_MAST は BFF2 bit2 + BFF3 bit0（0〜2）として読む
    cp HIGH(S_MAST)
    jr nz, .plain
    ld a, l
    cp LOW(S_ARW)         ; 担当MA：S_ARW は BFF6 bit3 + BFF5 bit4×2（0〜3）
    jr z, .arw
    cp LOW(S_EXPM)        ; 担当XP：S_EXPM は BFF2 bit3-4 + bit7×4（0〜4。担当XH：5＝はんぶん＝bit3 と bit7）
    jr z, .expm
    cp LOW(S_MAST)
    jr nz, .plain
    ld a, [S_FLG]
    rrca
    rrca
    and 1
    ld l, a
    ld a, [S_MAST]
    and 1
    add a, l
    ld l, LOW(S_MAST)
    jr .got
.expm
    ld a, [S_FLG]
    rlca                  ; bit7 → bit0
    ld l, a
    and 1
    add a, a
    add a, a              ; bit7×4
    ld h, a
    ld a, l
    rrca
    rrca
    rrca
    rrca
    and 3                 ; bit3-4
    add a, h
    ld hl, S_EXPM
    jr .got
.arw
    ld a, [S_BANK]
    rrca
    rrca
    rrca
    and 2                 ; BFF5 bit4 → bit1
    ld l, a
    ld a, [S_WALK]
    rrca
    rrca
    rrca
    and 1                 ; BFF6 bit3 → bit0
    or l
    ld hl, S_ARW
    jr .got
.plain
    ld a, [hl]
.got
    push af
    xor a
    ld [$0000], a
    pop af
    ret

; 担当MS：せっていの値を書く（SRAM は開いてある）。S_MAST だけ A=0〜2 を BFF2 bit2（1以上）と BFF3 bit0（2）に分けて書く
SramWriteSet:
    ld b, a
    ld a, h
    cp HIGH(S_MAST)
    jr nz, .plain
    ld a, l
    cp LOW(S_ARW)         ; 担当MA
    jr z, .arw
    cp LOW(S_EXPM)        ; 担当XP
    jr z, .expm
    cp LOW(S_MAST)
    jr nz, .plain
    ld a, b
    and 3
    ld b, a
    ld a, [S_MAST]
    and $FE
    bit 1, b
    jr z, .k
    inc a                 ; 2=かならず
.k  ld [S_MAST], a
    ld a, [S_FLG]
    and $FB
    bit 0, b
    jr nz, .on
    bit 1, b
    jr z, .w
.on or $04                ; 1・2 は でやすい のビットも立てる（前の版のセーブとも合う）
.w  ld [S_FLG], a
    ret
.expm                     ; 担当XP：B=0〜4 → BFF2 bit3-4 = B&3、bit7 = B≥4（担当XH：B=5 → bit3-4=1・bit7=1）
    ld a, b
    and 3
    add a, a
    add a, a
    add a, a
    ld c, a               ; bit3-4
    bit 2, b
    jr z, .e
    set 7, c
.e  ld a, [S_FLG]
    and $67               ; bit3-4・bit7 を消す
    or c
    ld [S_FLG], a
    ret
.arw                      ; 担当MA：B=0〜3 → BFF6 bit3 = B&1（かいだん）、BFF5 bit4 = B&2（たから）
    ld a, [S_WALK]
    res 3, a
    bit 0, b
    jr z, .a1
    set 3, a
.a1 ld [S_WALK], a
    ld a, [S_BANK]
    res 4, a
    bit 1, b
    jr z, .a2
    set 4, a
.a2 ld [S_BANK], a
    ret
.plain
    ld [hl], b
    ret

; B=項目 → A=いまの値（0..選べる数-1）、HL=項目の表
GetVal:
    call ItemPtr
    push hl
    inc hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    call SramRead
    pop hl
    push hl
    ld de, 3
    add hl, de            ; ずらし
    ld c, [hl]
    inc c
.sh
    dec c
    jr z, .done
    srl a
    jr .sh
.done
    inc hl
    ld c, a               ; 担当P：2択の項目は1ビットだけ見る（隣のビットの項目と混ざらないように）
    ld a, [hl]
    cp 3
    ld a, c
    jr nc, .m3
    and 1
    jr .m
.m3
    ld a, [hl]            ; 担当XP：5択以上は3ビット
    cp 5
    ld a, c
    jr c, .m2
    and 7
    jr .m
.m2
    and 3
.m
    cp [hl]               ; 選べる数より大きければ 0
    jr c, .ok
    xor a
.ok
    pop hl
    ret

; せっていの値を描く4つ続きのタイル（ページの中の行ごと）。メニューの元の文字 00-39 と重ならない所：
; 3A-3D・4F-52・53-56 は、つよさの画面が開くたびに描き直す所、AC-AF はメニュー中は使われない所（担当B2・担当GT）、
; 40-4B は せってい を B で閉じてメニューに戻るときに元のゲームが読み込み直す所（担当ST2 が確かめた）
ValBase:
    db $3A, $4F, $53, $AC, $40, $44, $48
DEF T_LARROW EQU $3E
DEF T_RARROW EQU $3F
DEF T_PAGE   EQU $A8   ; 3つ（A8-AA）
DEF T_LABEL  EQU $5C   ; ラベル（担当ST2：5C-7F の36枚 → 81-A7 の39枚。ことばの間の空白はタイルを使わない。
                       ; 5C-7F は 手持ちの1匹目の絵の所（07:405C）。せってい の窓が画面いっぱいで絵が見えない間だけ使い、
                       ; B でメニューに戻ると元のゲームが描き直す。手持ちがいないときは見えず、閉じるとフィールドが描き直す。
                       ; 1ページで最大68枚＋またがせない分 → 2ページ目は 5C-7E・81-A1）
DEF T_LABEL2 EQU $81   ; 7F の次（80 は使わない。9000 側と 8800 側はつながっていないので、ことばはまたがせない）
DEF WBUF     EQU $C500 + 17*32 + 20   ; ラベルのことば1つを写す所（C500 の画面の見えない列。せっていの画面の中だけ、12バイト）

; A=タイル番号 → HL=VRAM の場所
TileAddr:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    cp $80
    ld de, $9000
    jr c, .lo
    ld de, $8000
.lo
    add hl, de
    ret

; B=項目：値の文字を描く（ValBase のタイルから4つ）
DrawVal:
    push bc
    ld a, b
    call PagePos
    ld a, c
    ld [RowTmp], a
    pop bc
    push bc
    call GetVal           ; A=値 HL=表
    ld de, 5
    add hl, de
    add a, l
    ld l, a
    ld a, h
    adc a, 0
    ld h, a
    ld a, [hl]
    ld c, a               ; 値の文字列
    pop af                ; 担当MA：A = 項目
    push af
    cp WIDEITEM
    jr nz, .n4
    ld a, WIDETILE        ; 6マスの値（B0-B5）
    call TileAddr
    ld d, 6
    jr .draw
.n4
    ld a, [RowTmp]
    ld e, a
    ld d, 0
    ld hl, ValBase
    add hl, de
    ld a, [hl]
    call TileAddr
    ld d, 4
.draw
    ld b, c
    call DrawStr
    pop bc
    ret

; A=ラベルの文字列、HL=C500 の画面の場所：ことばごとに NextTile から続けてタイルに描き、画面に並べる。
; 空白（90）はタイルを使わず、画面の1マスあけるだけ（C500 はもう E0 で消してある）
DrawLabel:
    push hl
    add a, a
    ld e, a
    ld d, 0
    ld hl, StrList
    add hl, de
    ld a, [hl+]
    ld d, [hl]
    ld e, a               ; DE = 文字列
    pop hl
.word
    push hl
    ld hl, WBUF
    ld c, 0               ; C = タイルの数
.cp
    ld a, [de]
    cp $F0
    jr z, .end
    cp $90
    jr z, .end
    ld [hl+], a
    inc de
    cp $8D                ; ゛゜ は前の字と同じタイル
    jr z, .cp
    cp $8E
    jr z, .cp
    inc c
    jr .cp
.end
    ld b, a               ; B = 区切り（90 か F0）
    ld [hl], $F0
    pop hl
    ld a, c
    or a
    jr z, .next
    push bc
    push de
    push hl
    ld a, [NextTile]      ; 担当ST2：ことばが 7F をこえるなら 81 から
    cp $80
    jr nc, .hi
    add a, c
    cp $81
    jr c, .fit
.to2
    ld a, T_LABEL2
    ld [NextTile], a
    jr .fit
.hi
    jr z, .to2
.fit
    ld a, [NextTile]
    call TileAddr
    ld d, c
    ld b, STR_WBUF
    call DrawStr
    pop hl
    pop de
    pop bc
    ld a, [NextTile]
.lay
    ld [hl+], a
    inc a
    dec c
    jr nz, .lay
    ld [NextTile], a
.next
    ld a, b
    cp $F0
    ret z
    inc hl                ; 空白のマス
    inc de
    jr .word

; 窓（17行×20列：上の枠・中 15 行・下の枠）を C500 の画面に描く
DrawBox:
    ld hl, $C500
    ld a, $FA
    ld b, $EF
    ld c, $FB
    call .row
    ld e, PAGEROW
.m
    push de
    ld a, $FE
    ld b, $E0
    ld c, $FF
    call .row
    pop de
    dec e
    jr nz, .m
    ld a, $FC
    ld b, $EE
    ld c, $FD
.row                      ; A・B×18・C、HL は次の行へ
    push hl
    ld [hl+], a
    ld d, 18
.r
    ld a, b
    ld [hl+], a
    dec d
    jr nz, .r
    ld [hl], c
    pop hl
    ld de, 32
    add hl, de
    ret

; HL = C500 + A行×32 + E列（A は 0〜17）
RowCol:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld d, $C5
    add hl, de
    ret

; 62:0D 担当V2：せっていの窓の中を 画面（BG）だけ空白にする（C500 はそのまま。このあと 62:02 と 07:67CA で描き直す）
BlankSet:
    ld hl, $C500 + 1*32 + 1
    ld b, PAGEROW
.r
    push hl
    push bc
    call BgAddr
    ld d, 18
.c
    ld a, $E0
    call $1E80            ; STAT を見て [HL] に書く
    ld a, l
    inc a
    and $1F
    ld c, a
    ld a, l
    and $E0
    or c
    ld l, a
    dec d
    jr nz, .c
    pop bc
    pop hl
    ld de, 32
    add hl, de
    dec b
    jr nz, .r
    ret

; 62:02 C90F のページ（SPAGE に書く）の窓と文字を C500 の画面に描く
DrawSetPage:
    ld a, [C90F]
    call PagePos
    ld a, b
    ld [SPAGE], a
    ld [PageTmp], a
    call DrawBox
    ; 矢印とページ
    TILE T_LARROW
    ld d, 1
    ld b, STR_LARROW
    call DrawStr
    TILE T_RARROW
    ld d, 1
    ld b, STR_RARROW
    call DrawStr
    TILE T_PAGE
    ld d, 3
    ld a, [PageTmp]
    add a, STR_PAGE1
    cp STR_PAGE1 + 2      ; 担当MA：3ページ目の「3/3」は別の番号
    jr c, .pg
    ld a, STR_PAGE3
.pg
    ld b, a
    call DrawStr
    ld hl, $C500 + PAGEROW*32 + 15   ; ページの数字（1/2 など）
    ld a, T_PAGE
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl], a
    ; 項目
    ld a, T_LABEL
    ld [NextTile], a
    xor a
    ld [ItemTmp], a
.loop
    ld a, [PageTmp]
    ld e, a
    ld d, 0
    ld hl, PageStart
    add hl, de
    ld a, [hl+]
    ld c, [hl]            ; C = 次のページの最初
    ld b, a
    ld a, [ItemTmp]
    add a, b
    cp c
    jr nc, .done
    ld b, a               ; B = 項目番号
    push bc
    call ItemPtr
    ld a, [ItemTmp]       ; ラベル：行 1+2k 列2
    add a, a
    inc a
    ld e, 2
    push hl
    call RowCol
    ld b, h
    ld c, l
    pop hl
    ld a, [hl]
    ld h, b
    ld l, c
    call DrawLabel
    ld a, [ItemTmp]       ; 値の行：行 2+2k、列4 に「← 値4つ →」
    add a, a
    add a, 2
    ld e, 4
    call RowCol
    ld a, T_LARROW
    ld [hl+], a
    pop bc                ; 担当MA：B = 項目
    push bc
    ld a, b
    cp WIDEITEM
    jr nz, .v4
    ld a, WIDETILE        ; 6マス（B0-B5）
    ld c, 6
    jr .vl
.v4
    push hl
    ld a, [ItemTmp]
    ld e, a
    ld d, 0
    ld hl, ValBase
    add hl, de
    ld a, [hl]
    pop hl
    ld c, 4
.vl
    ld [hl+], a
    inc a
    dec c
    jr nz, .vl
    ld a, T_RARROW
    ld [hl], a
    pop bc
    call DrawVal
    ld hl, ItemTmp
    inc [hl]
    jr .loop
.done
    ld hl, WBUF           ; 見えない列を元の空白に戻す
    ld b, 12
    ld a, $E0
.c  ld [hl+], a
    dec b
    jr nz, .c
    ret

DEF PageTmp  EQU $DEC0
DEF NextTile EQU $DEC1
DEF ItemTmp  EQU $DEC2
DEF RowTmp   EQU $DEC3

; B=項目 C=+1/-1：値を変えて SRAM に書き、描き直す
ChangeSet:
    ld b, d
    ld c, e
    push bc
    call GetVal           ; A=値 HL=表
    pop bc
    push bc
    push hl
    ld de, 4
    add hl, de
    ld e, [hl]            ; 選べる数
    add a, c
    bit 7, a
    jr z, .nneg
    ld a, e
    dec a
.nneg
    cp e
    jr c, .ok
    xor a
.ok
    ld d, a               ; 新しい値
    pop hl
    push hl
    ld bc, 3
    add hl, bc
    ld c, [hl]            ; ずらし
    inc hl
    ld a, [hl]            ; 選べる数（担当P：2択なら消すのは1ビットだけ）
    ld e, 3
    cp 3
    jr nc, .e3
    ld e, 1
.e3
    cp 5                  ; 担当XP：5択以上は3ビット
    jr c, .e5
    ld e, 7
.e5
    ld a, c
    or a
    jr z, .shd
.sh
    sla e
    sla d
    dec a
    jr nz, .sh
.shd
    ld a, e
    cpl
    ld c, a               ; 消すマスク
    pop hl
    inc hl
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    call SramRead
    and c
    or d
    ; SRAM に書く
    push af
    ld a, $0A
    ld [$0000], a
    pop af
    call SramWriteSet     ; 担当MS
    xor a
    ld [$0000], a
    pop bc
    call DrawVal
    ret

; ---- 台本
ScriptFetch:
    ld a, [$D8D4]
    and $7F
    add a, a
    ld l, a
    ld h, 0
    ld de, Scripts
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, [$D8D5]
    ld e, a
    ld a, [$D8D6]
    ld d, a
    sla e
    rl d
    add hl, de
    ld c, [hl]
    inc hl
    ld b, [hl]
    dec hl                ; 担当AZ：元の 0D:402D と同じく HL＝語の場所（FF14・FF15 の飛び先は 04:7212 が HL との差で決める）
    ret

Scripts:
    dw ScEnd, ScDou, ScMon, ScMon, ScHai, ScEnd, ScChu
    dw ScEnd, ScGateQ, ScGateM   ; 7 担当O（使わない）、8・9 担当M（扉の1かい：めやすのレベル・途中の階から）
    dw ScMan0, ScMan1, ScMan2, ScMan3   ; 10〜13 担当MA：まんたん（メニューの Mantan が 75:02 の答え 10＋結果 を PEND にする）
ScEnd:
    dw $FFFF
; 担当AZ：メニューの「あずかり」から開く台本。場所は移さない（FF4E/FF4F をやめた）。終わりの文（06A2・06C2・06F2）も出さず、
; 窓を閉じたら そのまま FieldHook がメニューを開き直す
ScDou:                  ; 預かり所（2回目からの会話）
    dw $06A0, $FF04, $0002, $06A0, $FFFF
ScMon:                  ; 牧場
    dw $06C0, $FF04, $0003, $06C0, $FFFF
ScHai:                  ; 配合。親を決めると D2_azquick が 配合の部屋（地図08）へ移らずに D951=F0 にして ここへ戻す
    dw $06F0, $FF04, $0006, $06F0
    dw $FF15, $D951, $00F0, .born
    dw $FF15, $D951, $00F3, .hatched   ; 担当AZ2：じいさんの「ふかさせる」（D2_azquick FukaWarp：配合の部屋・ほこらへ移らない）
    dw $FFFF
.hatched                ; 担当AZ2：ふか（16:04）と オス／メス は じいさんの窓（0A の状態 9・$10〜$12）で済んでいる。元は配合の部屋（地図08）→ ほこら（地図09）の
                        ;   0D:5DA2 で 名前・0708・つれていくか。ここでは .born の FF3A のあとと同じ流れ
    dw $FF12, $D8D8, $0001   ; 窓を画面の下に
    dw $FF04, $000E, $0001   ; 画面を整えて下の窓を出す（C8_sexsel の Sub0E。じいさんの窓・字を消す）
    dw $FF14, .bornmsg
.born                   ; ほこらの Ev0New .born（0D:7F00）・配合の部屋（0D:5818）・.menu と同じ順で、場面の移動と人の動きだけ省く
    dw $FF12, $D8D8, $0001   ; 担当FK：窓を画面の下に
    dw $FF07
    dw $FF15, $D9E6, $0000, .nm
    dw $06FE            ; とつぜんへんい
.nm
    dw $FF12, $D8D8, $0001   ; 担当FK：Sub0E の終わりで開く文の窓を 画面の下に（06:6865。人の位置で上に開かないように）
    dw $FF04, $000E, $0001   ; 担当FK：画面を整えるだけ（配合の画面のままだと 文が上と下に2つ出るため。C8_sexsel の Sub0E）
    dw $0A10            ; 担当FK：「○のタマゴじゃ！／このまま ふか させるかの？」（はい・いいえ）。元の 06FF は2ページで、
                        ;   ここ（配合の画面のあと）では 文の送り・▼ が画面の上にも出るので 1ページにまとめた
    dw $FF15, $C83C, $0000, .yes
    dw $0A11            ; いいえ：「ならば タマゴは ぼくじょうに おくっておくぞい！」（元の 0701 と同じ文。▼ が上に出るので ▼ なし）
    dw $FF14, .back
.yes
    dw $FF12, $D8D8, $0001   ; 担当FK：同じく 窓を下に
    dw $FF04, $000E, $0000   ; 担当SX：オスか メスか
    dw $0705            ; 「さあ うまれるぞい！」
    dw $FF3A            ; ふか（D2_azquick：D8D4 bit7 なら 配合の部屋へ移らない）
.bornmsg
    dw $0A12            ; 担当FK：「○が／うまれた。」（元の 0706 の前半。▼ と文の送りが上にも出るので 2つに分けた）
    dw $0A13            ;   「なまえを つけてあげて ください。」（0706 の後半）
    dw $FF06
    dw $FF04, $000F, $0000   ; 名前
    dw $FF12, $D8D8, $0001   ; 担当FK：Sub0E の終わりで開く文の窓を 画面の下に（06:6865。人の位置で上に開かないように）
    dw $FF04, $000E, $0001   ; 担当FK：名前の画面のあと 画面を空にして下の窓を出す（FF07 だと 地図の上の窓に出ていた）
    dw $0708
    dw $FF04, $000B, $06F0   ; つれていくか
    dw $FF15, $C83C, $0001, .send
    dw $FF14, .sk
.send
    dw $0707
.sk                      ; 担当SK：生まれた子の「とくぎを えらぶ」を開く（話が終わってから、文の窓を閉じる前。F6_ikusei の AutoChk）
    dw $FF04, $0006, $FFFE
    dw $FF06
    dw $FF12, $D951, $0000
    dw $FFFF
.back
    dw $FF06
    dw $FF12, $D951, $0000
    dw $FFFF
ScChu:
    dw $0A00, $FFFF
ScMan0: dw $0A17, $FFFF   ; 担当MA：みんな げんきだ！
ScMan1: dw $0A18, $FFFF   ;   かいふくの とくぎが つかえない！
ScMan2: dw $0A19, $FFFF   ;   みんなの キズが かいふくした！
ScMan3: dw $0A1A, $FFFF   ;   できるだけ かいふくした！ とくぎか MPが たりない！
ScGateQ:                ; 担当M：はい・いいえ つき
    dw $FF3C, $0A07, $FFFF
ScGateM:                ; 担当M：文だけ
    dw $0A07, $FFFF

; ---- メッセージ 0Axx
MyMessage:
    ld a, e
    cp 9                  ; 担当J2：0A09（他国マスターの手持ち）は 6A:03 で文を作ってから
    jr nz, .j2b
    push de
    ld hl, $6A03
    rst $10
    pop de
    jr .go
.j2b
    cp $14                ; 担当OM：0A14〜0A16（うつしみの子ども）は 63:0D で文を作ってから
    jr c, .j2c
    cp $17
    jr nc, .j2c
    push de
    ld hl, $630D
    rst $10
    pop de
    jr .go
.j2c
    cp $23                ; 担当BT：0A23（格闘場の Mクラスを かちぬいた）は 78:02 で ごほうびを渡して 文を DC41 に作ってから
    jr nz, .j2d
    push de
    ld hl, $7802
    rst $10
    pop de
    jr .go
.j2d
    cp $0B                ; 担当J2：0A0B（わたぼうが仲間に）は 6A:04 で名前を付けてから
    jr nz, .go
    push de
    ld hl, $6A04
    rst $10
    pop de
.go
    xor a
    ld [$C822], a
    ld a, e
    ld [$C823], a
    ld de, MsgGroups
    call $0568
    ret

MsgGroups:
    dw MsgList
MsgList:
    dw MsgChu
    dw MsgSort0, MsgSort1, MsgSort2, MsgFavOn, MsgFavOff, MsgFavNo   ; 0A01-0A06 担当F3（牧場）
    dw $DC41                                                          ; 0A07 担当M（扉の文。WRAM に作る）
    dw MsgRematch                                                     ; 0A08 担当J（格闘場の再戦に勝った）
    dw $DC41                                                          ; 0A09 担当J2（他国マスターの手持ち。6A:03 が WRAM に作る）
    dw MsgNijiQ, MsgNijiOk, MsgNijiNo, MsgNijiFull                    ; 0A0A-0A0D 担当J2（214 他国マスターの わたぼう）
    dw MsgFightQ                                                      ; 0A0E 担当MS（他国マスターと たたかうか聞く。はい・いいえ）
    dw MsgNoMate                                                      ; 0A0F 担当HA（配合：あいてに できる まものが いない）
    dw MsgHatch, MsgEgg                                               ; 0A10-0A11 担当FK（メニューからの配合：ふか させるかの？／いいえ）
    dw MsgBorn, MsgName                                               ; 0A12-0A13 担当FK（メニューからの配合：うまれた／なまえを）
    dw $DC41, $DC41, $DC41                                            ; 0A14-0A16 担当OM（うつしみの子ども：印を見る／2回目からの問い／印を立てる。63:0D が WRAM に作る）
    dw MsgMan0, MsgMan1, MsgMan2, MsgMan3                             ; 0A17-0A1A 担当MA（まんたん）
    dw $DC41, $DC41, $DC41, $DC41, $DC41                              ; 0A1B-0A1F 空き（使うときは ここを置きかえる。担当BT が 0A20 から使うため 詰めて置いた）
    dw MsgMIntro, MsgMLast, MsgMFoe, $DC41                            ; 0A20-0A23 担当BT（格闘場の Mクラス：はじまり／3試合めの相手／相手の言葉／かちぬいた＝78:02 が DC41 に作る）
; ---- 担当F3：牧場の並べ替え・おきにいり（プリオの言葉。ボタン待ちなし）
MsgSort0:  ; けいとうの じゅんに／ならべかえたぞ！
    db $EB, $77, $8E, $86, $5E, $96, $2C, $25, $38, $26, $3D, $90, $2F, $8D, $4B, $55, $3A, $EF, $EE, $90, $90, $39, $4E, $41, $8D, $29, $27, $33, $32, $8D, $99, $F0
MsgSort1:  ; レベルの たかい じゅんに／ならべかえたぞ！
    db $EB, $77, $8E, $86, $5E, $96, $88, $78, $8D, $87, $3D, $90, $33, $29, $25, $90, $2F, $8D, $4B, $55, $3A, $EF, $EE, $90, $90, $39, $4E, $41, $8D, $29, $27, $33, $32, $8D, $99, $F0
MsgSort2:  ; なまえの じゅんに／ならべかえたぞ！
    db $EB, $77, $8E, $86, $5E, $96, $39, $43, $27, $3D, $90, $2F, $8D, $4B, $55, $3A, $EF, $EE, $90, $90, $39, $4E, $41, $8D, $29, $27, $33, $32, $8D, $99, $F0
MsgFavOn:  ; こいつを おきにいりに／したぞ！ ★
    db $EB, $77, $8E, $86, $5E, $96, $2D, $25, $35, $54, $90, $28, $2A, $3A, $25, $4F, $3A, $EF, $EE, $90, $90, $2F, $33, $32, $8D, $99, $90, $AC, $F0
MsgFavOff: ; おきにいりから／はずしたぞ。
    db $EB, $77, $8E, $86, $5E, $96, $28, $2A, $3A, $25, $4F, $29, $4E, $EF, $EE, $90, $90, $3E, $30, $8D, $2F, $33, $32, $8D, $8F, $F0
MsgFavNo:  ; こいつは おきにいりだぞ！／わかれるのは やめておくだ。
    db $EB, $77, $8E, $86, $5E, $96, $2D, $25, $35, $3E, $90, $28, $2A, $3A, $25, $4F, $33, $8D, $32, $8D, $99, $EF, $EE, $90, $90, $53, $29, $51, $50, $3D, $3E, $90, $48, $46, $37, $28, $2B, $33, $8D, $8F, $F0
MsgMIntro: ; ＊「これから Mクラスの しあいが／  はじまろうと しています！！▼（担当BT。0120 の前に出す）
    db $EB, $9F, $96, $2D, $51, $29, $4E, $90, $16, $62, $85, $67, $3D, $90, $2F, $24, $25, $29, $8D, $EF, $EE, $90, $90, $3E, $2F, $8D, $43, $52, $26, $38, $90, $2F, $37, $25, $43, $30, $99, $99, $FA, $F7, $F0
MsgMLast:  ; ＊「さいごの あいては／  まおうたちの とうじょうです！（担当BT。0124 のあと）
    db $EB, $9F, $96, $2E, $25, $2D, $8D, $3D, $90, $24, $25, $37, $3E, $EF, $EE, $90, $90, $43, $28, $26, $33, $34, $3D, $90, $38, $26, $2F, $8D, $4D, $26, $37, $8D, $30, $99, $F7, $F0
MsgMFoe:   ; ＊「よくぞ ここまで きたな。／  われらの ちからを みせてやろう！（担当BT。3試合めの前）
    db $EA, $9F, $96, $4C, $2B, $32, $8D, $90, $2D, $2D, $43, $37, $8D, $90, $2A, $33, $39, $8F, $EF, $EE, $90, $90, $53, $51, $4E, $3D, $90, $34, $29, $4E, $54, $90, $44, $31, $37, $48, $52, $26, $99, $F7, $F0
MsgRematch: ; ＊「よくやったのー！／さいせんも かちぬきじゃ！
    db $EA, $9F, $96, $4C, $2B, $48, $36, $33, $3D, $9C, $99, $EF, $EE, $90, $90, $2E, $25, $31, $55, $47, $90, $29, $34, $3B, $2A, $2F, $8D, $49, $99, $F7, $F0
MsgNijiQ:
    db $53, $33, $42, $8D, $26, $29, $8D, $90, $39, $29, $43, $3A, $EF, $EE, $39, $4F, $33, $32, $26, $3A, $90, $44, $37, $25, $50, $99, $FA, $F7, $EF, $EE, $39, $29, $43, $3A, $90, $2F, $43, $30, $29, $98, $FF, $F0
MsgNijiOk:
    db $53, $33, $42, $8D, $26, $29, $8D, $90, $39, $29, $43, $3A, $EF, $EE, $2B, $53, $53, $36, $33, $99, $FA, $F7, $EF, $EE, $53, $33, $42, $8D, $26, $3E, $EF, $EE, $42, $8D, $2B, $2F, $8D, $4D, $26, $3A, $90, $28, $2B, $4E, $51, $33, $8F, $F7, $F0
MsgNijiNo:
    db $53, $33, $42, $8D, $26, $3E, $90, $2E, $44, $2F, $32, $26, $3A, $EF, $EE, $2E, $36, $37, $25, $36, $33, $8F, $F7, $F0
MsgNijiFull:
    db $2F, $29, $2F, $90, $39, $29, $43, $29, $8D, $90, $25, $36, $3E, $8E, $25, $37, $8D, $EF, $EE, $35, $51, $37, $25, $2C, $39, $25, $8F, $F7, $F0
MsgFightQ: ; この あいてと たたかいますか？（担当MS。E6 で終わると はい・いいえ が出る：00:061F）
    db $2D, $3D, $90, $24, $25, $37, $38, $90, $33, $33, $29, $25, $43, $30, $29, $98, $E6, $F0
MsgNoMate: ; ＊「はいごう できる あいてが／ひとりも おらんようじゃ。（担当HA。0A:7Fxx MateTramp が 00:0EC5 で出す）
    db $EA, $9F, $96, $3E, $25, $2D, $8D, $26, $90, $37, $8D, $2A, $50, $90, $24, $25, $37, $29, $8D, $EF, $EE, $90, $90, $3F, $38, $4F, $47, $90, $28, $4E, $55, $4C, $26, $2F, $8D, $49, $8F, $FA, $F7, $F0
MsgHatch:  ; ＊「○のタマゴじゃ！／　　このまま ふか させるかの？（はい・いいえ。担当FK）
    db $EA, $9F, $96, $F9, $20, $3D, $6A, $7A, $64, $8D, $2F, $8D, $49, $99, $EF, $EE, $90, $90, $2D, $3D, $43, $43, $90, $40, $29, $90, $2E, $31, $50, $29, $3D, $98, $FF, $F0
MsgEgg:    ; ＊「ならば タマゴは／　　ぼくじょうに おくっておくぞい！（担当FK。0701 から ▼ を除いた）
    db $EA, $9F, $96, $39, $4E, $3E, $8D, $90, $6A, $7A, $64, $8D, $3E, $EF, $EE, $90, $90, $42, $8D, $2B, $2F, $8D, $4D, $26, $3A, $90, $28, $2B, $36, $37, $28, $2B, $32, $8D, $25, $99, $F7, $F0
MsgBorn:   ; ○が／うまれた。（担当FK。0706 の前半、▼ なし）
    db $F9, $10, $29, $8D, $EF, $EE, $26, $43, $51, $33, $8F, $F7, $F0
MsgName:   ; なまえを つけてあげて ください。（0706 の後半）
    db $39, $43, $27, $54, $90, $35, $2C, $37, $24, $2C, $8D, $37, $90, $2B, $33, $8D, $2E, $25, $8F, $EF, $EE, $F7, $F0
MsgMan0:  ; みんな げんきだ！（担当MA）
    db $44, $55, $39, $90, $2C, $8D, $55, $2A, $33, $8D, $99, $EF, $EE, $F7, $F0
MsgMan1:  ; かいふくの とくぎが／つかえない！
    db $29, $25, $40, $2B, $3D, $90, $38, $2B, $2A, $8D, $29, $8D, $EF, $EE, $35, $29, $27, $39, $25, $99, $F7, $F0
MsgMan2:  ; みんなの キズが／かいふくした！
    db $44, $55, $39, $3D, $90, $61, $67, $8D, $29, $8D, $EF, $EE, $29, $25, $40, $2B, $2F, $33, $99, $F7, $F0
MsgMan3:  ; できるだけ かいふくした！／とくぎか MPが たりない！
    db $37, $8D, $2A, $50, $33, $8D, $2C, $90, $29, $25, $40, $2B, $2F, $33, $99, $EF, $EE, $38, $2B, $2A, $8D, $29, $90, $16, $19, $29, $8D, $90, $33, $4F, $39, $25, $99, $F7, $F0
MsgChu:   ; ぼうけんを ちゅうだん しました。
    db $42, $8D, $26, $2C, $55, $54, $90, $34, $4B, $26, $33, $8D, $55, $90, $2F, $43, $2F, $33, $8F, $EF, $EE, $F7, $F0

; ---- 文字列
StrGroups:
    dw StrList
StrList:
    dw SAz, SSet, SChu, SDou, SMon, STou, SHai
    dw SL0, SL1, SL2, SL3, SL4, SL5, SL6, SL7
    dw SFutsuu, SMijikai, SShinai, SSuru, SDeyasui, S1b, S2b, S3b, SSukuname, SDenai
    dw SLArrow, SRArrow, SPage1, SPage2, SL8, SFarm1, FarmBuf
    dw SIdou              ; 32 担当O
    dw SL9                ; 33 担当P
    dw SL10               ; 34 担当NK
    dw SL12               ; 35 担当GT
    dw SL11               ; 36 担当AR
    dw WBUF               ; 37 担当GT（ラベルのことば1つ）
    dw SOome              ; 38 担当EH
    dw SKanarazu          ; 39 担当MS
    dw SL13               ; 40 担当HA
    dw S5b                ; 41 担当XP
    dw S10b               ; 42 担当XP
    dw SMan               ; 43 担当MA
    dw SLTsuyosa          ; 44
    dw SLZenmetsu         ; 45
    dw SFutsuu6           ; 46
    dw STsuyoi6           ; 47
    dw STotemo            ; 48
    dw SHanbun            ; 49
    dw SHeranai           ; 50
    dw SKaidan            ; 51
    dw STakara            ; 52
    dw SDochira           ; 53
    dw SPage3             ; 54
    dw SLNidome           ; 55 担当NK2
DEF STR_AZ EQU 0
DEF STR_SET EQU 1
DEF STR_CHU EQU 2
DEF STR_DOU EQU 3
DEF STR_MON EQU 4
DEF STR_TOU EQU 5
DEF STR_HAI EQU 6
DEF STR_L0 EQU 7
DEF STR_L1 EQU 8
DEF STR_L2 EQU 9
DEF STR_L3 EQU 10
DEF STR_L4 EQU 11
DEF STR_L5 EQU 12
DEF STR_L6 EQU 13
DEF STR_L7 EQU 14
DEF STR_FUTSUU EQU 15
DEF STR_MIJIKAI EQU 16
DEF STR_SHINAI EQU 17
DEF STR_SURU EQU 18
DEF STR_DEYASUI EQU 19
DEF STR_1BAI EQU 20
DEF STR_2BAI EQU 21
DEF STR_3BAI EQU 22
DEF STR_SUKUNAME EQU 23
DEF STR_DENAI EQU 24
DEF STR_LARROW EQU 25
DEF STR_RARROW EQU 26
DEF STR_PAGE1 EQU 27   ; 1/2・2/2（担当ST2：2ページに）
DEF STR_L8 EQU 29
DEF STR_FARM1 EQU 30
DEF STR_FARM2 EQU 31
DEF STR_IDOU EQU 32     ; 担当O
DEF STR_L9 EQU 33       ; 担当P
DEF STR_L10 EQU 34      ; 担当NK
DEF STR_L12 EQU 35      ; 担当GT
DEF STR_L11 EQU 36      ; 担当AR
DEF STR_WBUF EQU 37     ; 担当GT
DEF STR_OOME EQU 38     ; 担当EH
DEF STR_KANARAZU EQU 39 ; 担当MS
DEF STR_L13 EQU 40      ; 担当HA
DEF STR_5BAI EQU 41     ; 担当XP
DEF STR_10BAI EQU 42    ; 担当XP
DEF STR_MAN EQU 43      ; 担当MA：まんたん
DEF STR_TSUYOSA EQU 44  ; てきの つよさ
DEF STR_ZENMETSU EQU 45 ; ぜんめつしたときの おかね
DEF STR_FUTSUU6 EQU 46  ; ふつう（6マス）
DEF STR_TSUYOI6 EQU 47  ; つよい（6マス）
DEF STR_TOTEMO EQU 48   ; とてもつよい
DEF STR_HANBUN EQU 49   ; はんぶん
DEF STR_HERANAI EQU 50  ; へらない
DEF STR_KAIDAN EQU 51   ; かいだん
DEF STR_TAKARA EQU 52   ; たから
DEF STR_DOCHIRA EQU 53  ; どちらも
DEF STR_PAGE3 EQU 54    ; 3/3
DEF STR_NIDOME EQU 55   ; にどめも なりやすく（担当NK2）
DEF FarmBuf EQU $DEC4   ; 「あと NNひき」を作る所（8バイト）

SAz:  db $24, $30, $8D, $29, $4F, $F0                 ; あずかり
SSet: db $31, $36, $37, $25, $F0                      ; せってい
SChu: db $34, $4B, $26, $33, $8D, $55, $F0            ; ちゅうだん
SDou: db $38, $8D, $26, $2B, $8D, $9B, $28, $29, $3C, $F0  ; どうぐ・おかね
SMon: db $7E, $8C, $67, $6A, $9C, $F0                 ; モンスター
STou: db $38, $26, $44, $55, $F0                      ; とうみん
SHai: db $3E, $25, $2D, $8D, $26, $F0                 ; はいごう
SL0:  db $31, $55, $38, $26, $56, $71, $7D, $F0       ; せんとうアニメ
SL1:  db $31, $55, $38, $26, $3D, $24, $38, $90, $29, $25, $40, $2B, $F0  ; せんとうのあと かいふく
SL2:  db $42, $8D, $2B, $2F, $8D, $4D, $26, $3A, $47, $90, $2C, $25, $2C, $55, $34, $F0 ; ぼくじょうにも けいけんち
SL3:  db $33, $2D, $2B, $7A, $67, $6A, $9C, $F0       ; たこくマスター
SL4:  db $2C, $25, $2C, $55, $34, $F0                 ; けいけんち
SL5:  db $37, $2A, $38, $3D, $90, $37, $8D, $24, $25, $F0  ; てきとの であい
SL6:  db $28, $29, $3C, $F0                           ; おかね
SL7:  db $28, $29, $3C, $54, $90, $2F, $8D, $38, $8D, $26, $37, $8D, $90, $24, $30, $8D, $2C, $50, $F0 ; おかねを じどうで あずける
SFutsuu:   db $40, $35, $26, $90, $F0                 ; ふつう
SMijikai:  db $44, $2F, $8D, $29, $25, $F0            ; みじかい
SShinai:   db $2F, $39, $25, $90, $F0                 ; しない
SSuru:     db $30, $50, $90, $90, $F0                 ; する
SDeyasui:  db $37, $8D, $48, $30, $25, $F0            ; でやすい
S1b:       db $01, $3E, $8D, $25, $90, $F0            ; 1ばい
S2b:       db $02, $3E, $8D, $25, $90, $F0
S3b:       db $03, $3E, $8D, $25, $90, $F0
S5b:       db $05, $3E, $8D, $25, $90, $F0            ; 5ばい（担当XP）
S10b:      db $01, $00, $3E, $8D, $25, $F0            ; 10ばい（担当XP。4マスちょうど）
SSukuname: db $30, $2B, $39, $46, $F0                 ; すくなめ
SDenai:    db $37, $8D, $39, $25, $90, $F0            ; でない
SOome:     db $28, $28, $46, $90, $F0                 ; おおめ（担当EH）
SKanarazu: db $29, $39, $4E, $30, $8D, $F0            ; かならず（担当MS）
SLArrow:   db $AE, $F0
SRArrow:   db $AF, $F0
SPage1:    db $01, $9E, $03, $F0                      ; 1/3（担当ST2：2ページに。担当MA：3ページに）
SPage2:    db $02, $9E, $03, $F0                      ; 2/3
SPage3:    db $03, $9E, $03, $F0                      ; 3/3（担当MA）
SMan:      db $43, $55, $33, $55, $F0                ; まんたん（担当MA）
SLTsuyosa: db $37, $2A, $3D, $90, $35, $4C, $2E, $F0                ; てきの つよさ
SLZenmetsu: db $31, $8D, $55, $46, $35, $2F, $33, $38, $2A, $3D, $90, $28, $29, $3C, $F0               ; ぜんめつしたときの おかね
SFutsuu6:  db $40, $35, $26, $90, $90, $90, $F0                ; ふつう＋空白3（6マス）
STsuyoi6:  db $35, $4C, $25, $90, $90, $90, $F0                ; つよい＋空白3
STotemo:   db $38, $37, $47, $35, $4C, $25, $F0                ; とてもつよい
SHanbun:   db $3E, $55, $40, $8D, $55, $F0                ; はんぶん
SHeranai:  db $41, $4E, $39, $25, $F0                ; へらない
SKaidan:   db $29, $25, $33, $8D, $55, $F0                ; かいだん
STakara:   db $33, $29, $4E, $90, $F0                ; たから＋空白
SDochira:  db $38, $8D, $34, $4E, $47, $F0                ; どちらも
SLNidome:  db $3A, $38, $8D, $46, $47, $90, $39, $4F, $48, $30, $2B, $F0   ; にどめも なりやすく（担当NK2）
SL8:  db $38, $3F, $8D, $4E, $37, $8D, $90, $24, $50, $2B, $38, $90, $29, $25, $40, $2B, $F0 ; とびらで あるくと かいふく
SIdou:     db $25, $38, $8D, $26, $90, $90, $F0      ; いどう（担当O）
SL9:  db $62, $86, $56, $2D, $8D, $3D, $90, $35, $4C, $25, $38, $3F, $8D, $4E, $F0 ; クリアごの つよいとびら（担当P）
SL10: db $29, $39, $4E, $30, $8D, $90, $39, $29, $43, $F0 ; かならず なかま（担当NK）
SL11: db $29, $25, $33, $8D, $55, $9B, $33, $29, $4E, $3D, $90, $42, $26, $2D, $26, $F0 ; かいだん・たからの ほうこう（担当AR・担当MA）
SL12: db $38, $3F, $8D, $4E, $3D, $90, $46, $48, $30, $F0 ; とびらの めやす（担当GT）
SL13: db $3E, $25, $2D, $8D, $26, $37, $8D, $90, $33, $8D, $51, $38, $37, $8D, $47, $F0 ; はいごうで だれとでも（担当HA）
SFarm1:    db $42, $8D, $2B, $2F, $8D, $4D, $26, $F0  ; ぼくじょう
