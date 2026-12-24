; 担当C：配合の予告（担当HY が作り直し：生まれる子だけを 1つの窓に出す）／62 組み合わせ探し
; 予告：相手を決めたあと（0A:544D の状態 0C）、行5〜12 の 横いっぱいの窓（PvDraw）に 生まれる子の
;   種族名（いちども なかまに していなければ「NEW」）・＋値・限界レベル・受け継ぐ特技（全部。4行に入らなければ ←→ でページ）を出す。
;   ひみつの まもの（元のゲームが予告で名前を隠すもの）は「？？？？」と NEW だけ。
;   文章：予告（6F9 / 70C）→ MSG1「こんな まものが うまれるぞい！」、「きろく」の問い（6FB）→ MSG2（おきにいりの知らせ＋問い）。
;   「きろく」の はい／いいえ の窓は 文章の窓の右（行13〜17・列14〜19、30_haigou.py）に移したので、問いの文は 1行13字まで。
;   窓は「きろく」の はい／いいえ まで残る（行0〜5 は「きろく」の窓が上に重なる）。ページの切り替えは 63:0A PvTick（0A:4D2C から毎フレーム）
; 文章の表のポインタを WRAM に向けてある（30_haigou.py）。
; MSG1 は戦闘だけで使う場所（フィールドでは いつも 0）。使い終わったら MaybeSave で 0 に戻す。
; MSG2 は配合の親の写し（0A:56D9 で親が写される場所）。予告のときはまだ空いている。

INCLUDE "30_data_def.inc"
DEF MSG1    EQU $DC41      ; 〜$DD58
DEF MSG1END EQU $DD50
DEF INH     EQU $DD59      ; 受け継ぐ特技の一覧（25こ、FF=なし）〜$DD71
DEF PA      EQU $DD72      ; 受け継ぎの順：1ぴきめ
DEF PB      EQU $DD73      ; あいて
DEF PVFLAG  EQU $DD75      ; 予告の窓が出ている（$A5）
DEF PVPAGE  EQU $DD76      ; 特技のページ（0〜）
DEF NPAGE   EQU $DD77      ; ページの数
DEF PVLIM   EQU $DD78      ; 子の限界レベル
DEF PVNEW   EQU $DD79      ; bit0=いちども なかまに していない bit1=ひみつの まもの
DEF LCNT    EQU $DD7A      ; 行の数
DEF COL     EQU $DD7B      ; いまの行の文字数
DEF FIRST   EQU $DD7C      ; （62 の NCNT と同じ場所）
DEF FAVF    EQU $DD7D      ; bit0=1ぴきめ bit1=2ひきめ が おきにいり
DEF LIMH    EQU $DD7E      ; 書ける終わり（2バイト）
DEF MSG2    EQU $D665      ; 〜$D78E
DEF MSG2END EQU $D770
DEF WORKSZ  EQU $DD80 - MSG1
; PvDraw の作業（文を作る前・作ったあとにだけ使うので LCNT などと同じ場所）
DEF PLINE   EQU LCNT
DEF PCOL    EQU COL
DEF PRNG    EQU FIRST
DEF PTILE   EQU LIMH
DEF PCUR    EQU LIMH + 1
DEF PIDX    EQU $DD74      ; 62 の ANYF と同じ場所（この間は使わない）

DEF P1 EQU $C8E8           ; 1ぴきめの親の記録の番号
DEF P2 EQU $CAC0           ; 2ひきめ（あいて）
DEF FAVCALL EQU $0068      ; 00:0068 バンク67 の おきにいり判定を呼ぶ（C=番号 → A=1/0）
DEF FARCALL EQU $00E0      ; B=バンク, HL=番地
DEF BUF     EQU $C500

; 窓のタイル（配合の画面の中だけ。どれも その画面で毎回描き直す所）：
;   名前 80-88／NEW 48-4A（48-4B は じいさんの窓を描くたびに 担当GX が描き直す）／＋げんかい 76-7A／「うけつぐ とくぎ」4B-52
;   特技は 53-75・7B-7F・89 から順に（POOL）。窓のタイルは $40 以上だけ（00:13B0：$40 より小さいタイルの所は 人の絵が窓の上に出る）。行0〜5 に残る 1ぴきめ・あいての一覧の字（8A-9A）、「きろく」の窓（9B-AF・DA-DC）、
;   文章（B0-D3）、はい／いいえ（D4-D6）、ほこらの地図の絵（00-2B）とは重ならない
DEF T_NAME EQU $80
DEF T_NEW  EQU $48
DEF T_GLY  EQU $76
DEF T_LAB  EQU $4B
DEF ROW0   EQU 5               ; 窓の上の線の行

; ---------------- 63:09 子を出す（担当HY：あいてを選ぶ画面・お見合いの一覧から）
; D=1ぴきめ（配合の C8E8／お見合いの 自分の まもの）, E=あいて の記録の番号
; → DA71=子の種族, DA77=＋値（元の 0A:546F〜5499 と同じく 16:03）, E=限界レベル, D=しるし（bit0 NEW, bit1 ひみつ）
ChildOf:
    push de
    ld a, d
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
    ld [$DA6F], a
    pop de
    push de
    ld a, e
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
    ld [$DA70], a
    pop de
    ld a, d
    and $7F
    ld [$DA75], a
    ld a, e
    and $7F
    ld [$DA76], a
    ld hl, $1603
    rst $10
    call CalcLimit
    push af
    call ChildFlags
    ld d, a
    pop af
    ld e, a
    ret

; DA71・DA77 → A=限界レベル（生まれるとき 16:40B4〜 と同じ式：＋値×2＋種族の値、2〜99）
CalcLimit:
    ld a, [$DA71]
    ld [$DA31], a
    ld hl, $0301
    rst $10
    ld a, [$DA77]
    ld l, a
    ld h, 0
    add hl, hl
    ld a, [$DA34]
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    or a
    jr nz, .max
    ld a, l
    cp 2
    jr nc, .ge2
    ld a, 2
.ge2
    cp 99
    ret c
.max
    ld a, 99
    ret

; DA71 → A=しるし（bit0 いちども なかまに していない、bit1 そのうえ ひみつの まもの＝元の 0A:54EF の表が 0）
ChildFlags:
    ld a, [$DA71]
    ld hl, $CA94
    call $2A4D
    ld a, 0
    ret nz
    ld a, [$DA71]
    ld l, a
    ld h, 0
    ld de, SecretTab
    add hl, de
    ld a, [hl]
    or a
    ld a, 1
    ret nz
    ld a, 3
    ret

; ---------------- 予告（63:01 Limit の最後から。A=限界レベル）
GenAll:
    push af
    call ClearWork
    pop af
    ld [PVLIM], a
    call CheckFav
    ld a, [P1]
    ld [PA], a
    ld a, [P2]
    ld [PB], a
    call MakeInherit
    call ChildFlags
    ld [PVNEW], a
    call PvOpen
    ; ---- MSG1「こんな まものが うまれるぞい！」（特技が2ページ以上なら ←→ の案内）
    ld hl, MSG1END
    call SetLimit
    ld de, MSG1
    ld a, $EA
    call PutA
    ld hl, sPv1
    call PutStr
    ld a, [NPAGE]
    cp 2
    jr c, .one
    call NL
    ld hl, sPv2
    call PutStr
.one
    call Finish
    ; ---- MSG2「きろく」の問い
    ld hl, MSG2END
    call SetLimit
    ld de, MSG2
    jp Question

; ---------------- ひみつの まもの（63:06）：窓は「？？？？」と NEW、MSG2 は問いだけ（文は元の 0A）
GenSecret:
    call ClearWork
    call CheckFav
    ld a, 3
    ld [PVNEW], a
    call PvOpen
    ld hl, MSG2END
    call SetLimit
    ld de, MSG2
    jp Question

PvOpen:
    xor a
    ld [PVPAGE], a
    ld a, 1
    call PvDraw
    ld a, $A5
    ld [PVFLAG], a
    ret

; ---------------- 63:0A 毎フレーム（状態の振り分けの前。E=0 配合 0A:4D2C／E=1 お見合い 0A:4560）：←→ で特技のページ
;   窓が出ているのは 配合の状態 0C〜11（予告〜「きろく」の はい／いいえ）、お見合いの状態 09〜0B（同じ）
PvTick:
    ld a, [PVFLAG]
    sub $A5                ; 0=配合 1=お見合い（それ以外は 出ていない）
    cp 2
    ret nc
    cp e
    jr nz, .off
    ld a, e
    or a
    ld bc, $0C12
    jr z, .rng
    ld a, [$C905]          ; お見合い：一覧〜「きろく」の間（C905=3）だけ。B でやめたときも ここで閉じる
    cp 3
    jr nz, .off
    ld bc, $090C
.rng
    ld a, [$C906]
    cp b
    jr c, .off
    cp c
    jr nc, .off
    ld a, [$C825]          ; 文を書いている間はしない
    or a
    ret nz
    ld a, [NPAGE]
    cp 2
    ret c
    ld b, a
    ld a, [$C846]
    bit 4, a
    jr nz, .right
    bit 5, a
    ret z
    ld a, [PVPAGE]
    or a
    jr nz, .l1
    ld a, b
.l1
    dec a
    jr .set
.right
    ld a, [PVPAGE]
    inc a
    cp b
    jr c, .set
    xor a
.set
    ld [PVPAGE], a
    xor a
    jp PvDraw
.off
    ld a, [PVFLAG]
    cp $A6
    jr nz, .off0
    ld hl, $C8A1           ; お見合い：隠した人の絵を戻し、文（MSG1）も 0 に戻す（配合は MaybeSave で戻す）
    set 1, [hl]
    ld a, [hl]
    ldh [$FF40], a
    jp ClearWork
.off0
    xor a
    ld [PVFLAG], a
    ret

; ---------------- 63:0B お見合い（うつしみ）の一覧：選んでいる自分の まもの と うつしみ（CA8E）から 生まれる子を 行4〜7・列9〜19 の窓に
;   （0A:4773 の 選んでいる まものの窓 のあと。行0〜4 の右は つよさ／けってい の小窓、行8〜12 の右は はい／いいえ の窓）
;   行5 種族名（ひみつは ？？？？）／行6「＋N　げんかいNN」／行7 下の線（NEW なら右に）。タイル 50-58 名前・59-5D ＋げんかい・5E-60 NEW
DEF T_ONM EQU $50
DEF T_OGL EQU $59
DEF T_ONW EQU $5E
OmiList:
    call IsCloneG
    ret nz
    ld a, [$C8E3]
    add a
    add a
    ld b, a
    ld a, [$C8E2]
    and $7F
    add b
    ld hl, $C0D8
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl]
    cp $16
    ret nc
    ld d, a
    ld a, [$CA8E]
    ld e, a
    call ChildOf           ; E=限界, D=しるし
    push de
    ld hl, BUF + 4*32 + 9
    ld bc, $FAEF
    ld e, $FB
    call HLine11
    ld bc, $FEE0
    ld e, $FF
    call HLine11
    ld bc, $FEE0
    ld e, $FF
    call HLine11
    ld bc, $FCEE
    ld e, $FD
    call HLine11
    pop de
    push de
    bit 0, d
    jr z, .nonew
    ld hl, sNEW
    ld de, BUF + 7*32 + 16
    ld a, T_ONW
    ld b, 3
    call PutRun
.nonew
    pop de
    push de
    bit 1, d
    ld hl, sQQ
    jr nz, .nm
    ld a, [$DA71]
    call PvName
.nm
    ld de, BUF + 5*32 + 10
    ld a, T_ONM
    ld b, 9
    call PutRun
    pop de
    bit 1, d
    ret nz
    ld a, e
    push af
    ld hl, sGly
    ld a, T_OGL
    ld b, 5
    call DrawRun
    pop af
    ld [PVLIM], a
    ld hl, BUF + 6*32 + 10
    ld b, T_OGL
    jp PlusLine

; HL から 11マス（列9〜19）の1行：B=左の端, C=中9, E=右の端。HL は次の行の頭へ
HLine11:
    ld a, b
    ld [hl+], a
    ld a, c
    ld d, 9
.l
    ld [hl+], a
    dec d
    jr nz, .l
    ld a, e
    ld [hl+], a
    ld de, 21
    add hl, de
    ret

; HL=書く所, B=字のタイル（＋・げ・ん・か・い）：「＋N　げんかいNN」（DA77・PVLIM。担当U と同じ形）
PlusLine:
    ld a, b
    ld [hl+], a
    ld a, [$DA77]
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
    inc hl                 ; 1けたなら 空白1つ
.kana
    ld a, b
    inc a
    ld b, 4
.k
    ld [hl+], a
    inc a
    dec b
    jr nz, .k
    ld a, [PVLIM]
    call Split
    or a
    jr z, .l1
    add $F0
    ld [hl], a
.l1
    inc hl
    ld a, d
    add $F0
    ld [hl], a
    ret

IsCloneG:                  ; Z = うつしみ（C8F7/C8F8 が FFFF）
    ld a, [$C8F7]
    ld b, a
    ld a, [$C8F8]
    and b
    cp $FF
    ret

; ---------------- 63:0C お見合いの「きろく」の前（0A:49C2、状態 09。「きろく」の窓・文章の窓を描いたあと）：
;   配合と同じ予告の窓（行5〜12）と、文（メッセージ 677 → MSG1：「こんな まものが うまれますよ！」と「きろく」の問い）
;   うつしみ でなければ 元の文（0607 と同じもの）を MSG1 に写す
OmiPv:
    call ClearWork
    call IsCloneG
    jr z, .clone
    ld hl, OmiOrig
    ld de, MSG1
.cp
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .cp
    ret
.clone
    ld a, [$CAC0]          ; 自分の まもの
    ld [PA], a
    ld d, a
    ld a, [$CA8E]          ; うつしみ（あとで D6FA に写される）
    ld [PB], a
    ld e, a
    call ChildOf
    ld a, e
    ld [PVLIM], a
    ld a, d
    ld [PVNEW], a
    bit 1, a
    jr nz, .sec
    call MakeInherit
.sec
    xor a
    ld [PVPAGE], a
    ld a, 1
    call PvDraw
    ld a, $A6
    ld [PVFLAG], a
    ld hl, $C8A1           ; ほこらの人の絵（スプライト）が窓に重なるので、窓の間は隠す（C8A1＝LCDC の写し、00:1619 が FF40 へ）
    res 1, [hl]
    ld a, [hl]
    ldh [$FF40], a
    ld hl, MSG1END
    call SetLimit
    ld de, MSG1
    ld a, $EA
    call PutA
    ld hl, sOm1
    call PutStr
    ld a, [NPAGE]
    cp 2
    jr c, .one
    call NL
    ld hl, sOm2
    call PutStr
.one
    ld a, $FA
    call PutA
    ld a, $F7
    call PutA
    call NL
    ld hl, sOm3
    call PutStr
    call NL
    ld hl, sOm4
    call PutStr
    ld a, $F0
    jp PutA

; ---------------- 窓を描く（A=1 なら 枠と 名前・＋値・限界も。0 なら 特技の行と下の線だけ）
PvDraw:
    or a
    jp z, .skills
    BLANK_OLD               ; 担当V2：前の画面（あいての一覧・つくれる・お見合いの一覧）の窓の字を先に画面から消す。予告の特技の字を
                            ; 描いてから窓を写し終えるまでの数コマ、前の画面の字が「ぜギラマ」「ほーぼう」などに化けて見えた
    ; 枠：行5 上の線、行6〜11 中、行12 下の線（列0〜19）
    ld hl, BUF + ROW0*32
    ld bc, $FAEF
    ld e, $FB
    call HLine
    ld d, 6
.mid
    push de
    ld bc, $FEE0
    ld e, $FF
    call HLine
    pop de
    dec d
    jr nz, .mid
    ; 名前（行6、列1〜9）
    ld a, [PVNEW]
    bit 1, a
    ld hl, sQQ
    jr nz, .nm
    ld a, [$DA71]
    call PvName
.nm
    ld de, BUF + (ROW0+1)*32 + 1
    ld a, T_NAME
    ld b, 9
    call PutRun
    ld a, [PVNEW]
    bit 0, a
    jr z, .nonew
    ld hl, sNEW
    ld de, BUF + (ROW0+1)*32 + 16
    ld a, T_NEW
    ld b, 3
    call PutRun
.nonew
    ld a, [PVNEW]
    bit 1, a
    jp nz, .bottom         ; ひみつ：名前だけ
    ; 行7：「＋N　げんかいNN」（担当U と同じ形）と「うけつぐ　とくぎ」
    ld hl, sGly
    ld a, T_GLY
    ld b, 5
    call DrawRun
    ld hl, BUF + (ROW0+2)*32 + 1
    ld b, T_GLY
    call PlusLine
    ld hl, sLab
    ld de, BUF + (ROW0+2)*32 + 11
    ld a, T_LAB
    ld b, 8
    call PutRun
.skills
    ld a, [PVNEW]
    bit 1, a
    jp nz, .bottom
    ; 行8〜11 の中を空ける
    ld hl, BUF + (ROW0+3)*32
    ld d, 4
.clr
    push de
    ld bc, $FEE0
    ld e, $FF
    call HLine
    pop de
    dec d
    jr nz, .clr
    call Layout
.bottom
    ld hl, BUF + 12*32
    ld bc, $FCEE
    ld e, $FD
    call HLine
    ld a, [NPAGE]
    cp 2
    jr c, .xfer
    ld hl, BUF + 12*32 + 15
    ld a, [PVPAGE]
    add $F1
    ld [hl+], a
    ld a, $E5
    ld [hl+], a
    ld a, [NPAGE]
    add $F0
    ld [hl], a
.xfer
    ld b, $0A              ; 0A:40E5（C500 を画面へ）
    ld hl, $40E5
    jp FARCALL

; HL から 列0〜19 の1行：B=左の端, C=中18, E=右の端。HL は次の行の頭へ
HLine:
    ld a, b
    ld [hl+], a
    ld a, c
    ld d, 18
.l
    ld [hl+], a
    dec d
    jr nz, .l
    ld a, e
    ld [hl+], a
    ld de, 12
    add hl, de
    ret

; 受け継ぐ特技を ページに並べる（行8〜11、1行18字まで、あいだは空白1つ）。PVPAGE のページだけ描き、NPAGE を数える。
; タイルは Pool の区切りごとに続けて使い、足りなくなったら次のページ。特技がなければ「なし」
Layout:
    xor a
    ld [PCUR], a
    ld [PLINE], a
    ld [PCOL], a
    ld [PRNG], a
    ld [PIDX], a
    ld a, [Pool]
    ld [PTILE], a
.loop
    ld a, [PIDX]
    cp 25
    jp nc, .end
    inc a
    ld [PIDX], a
    dec a
    ld hl, INH
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl]
    cp NSK
    jr nc, .loop
    ld e, a                ; E=特技
    ld hl, SkWidth
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld d, [hl]             ; D=字の数（＝タイルの数）
    ld a, [PCOL]
    ld c, d                ; C=この行で使う字の数（前に空白1つ）
    or a
    jr z, .n0
    inc c
.n0
    ld a, [PCOL]
    add c
    cp 19
    jr c, .alloc
    ld hl, PLINE
    inc [hl]
    xor a
    ld [PCOL], a
    ld c, d
    ld a, [hl]
    cp 4
    jr c, .alloc
    call NewPage
.alloc
    ld a, [PRNG]
    add a
    ld hl, Pool + 1
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl]             ; 区切りの終わり
    ld hl, PTILE
    sub [hl]
    cp d
    jr nc, .have
    ld hl, PRNG
    inc [hl]
    ld a, [hl]
    add a
    ld hl, Pool
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl]
    or a
    jr z, .np
    ld [PTILE], a
    jr .alloc
.np
    call NewPage
    jr .alloc
.have
    ld a, [PVPAGE]
    ld hl, PCUR
    cp [hl]
    jr nz, .nodraw
    push de
    push bc
    ; 書く所 = BUF + (行8+PLINE)*32 + 1 + PCOL + (C-D)
    ld a, c
    sub d
    ld b, a
    ld a, [PCOL]
    add b
    inc a
    ld b, a                ; B=列
    ld a, [PLINE]
    add ROW0 + 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, l
    add b
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld bc, BUF
    add hl, bc
    push hl                ; 書く所
    ld l, e
    ld h, 0
    add hl, hl
    ld bc, SkPtr
    add hl, bc
    ld a, [hl+]
    ld h, [hl]
    ld l, a                ; HL=特技の名前
    pop bc
    push de
    ld e, c
    ld d, b                ; DE=書く所
    pop bc                 ; B=字の数
    ld a, [PTILE]
    call PutRun
    pop bc
    pop de
.nodraw
    ld a, [PTILE]
    add d
    ld [PTILE], a
    ld a, [PCOL]
    add c
    ld [PCOL], a
    jp .loop
.end
    ld a, [PCUR]
    inc a
    ld [NPAGE], a
    ld a, [INH]
    cp $FF
    ret nz
    ld hl, sNone
    ld de, BUF + (ROW0+3)*32 + 1
    ld a, [Pool]
    ld b, 2
    jp PutRun

NewPage:                   ; 次のページ（C=D にする）
    ld hl, PCUR
    inc [hl]
    xor a
    ld [PLINE], a
    ld [PCOL], a
    ld [PRNG], a
    ld a, [Pool]
    ld [PTILE], a
    ld c, d
    ret

Pool:                      ; 特技に使うタイル：はじめ・終わり（終わりは含まない）、0 で終わり
    db $53, $76, $7B, $80, $89, $8A, 0

; HL=文字列（F0 まで）, DE=C500 の書く所, A=はじめのタイル, B=タイルの数：C500 にタイルを並べて字を描く
PutRun:
    push af
    push bc
.w
    ld [de], a
    inc de
    inc a
    dec b
    jr nz, .w
    pop bc
    pop af
    ; ↓ DrawRun

; HL=文字列（F0 まで）, A=はじめのタイル, B=タイルの数：41:02 で VRAM に描く。文字の描き手の状態 C822-C839 はもとに戻す
DrawRun:
    push bc
    ; VRAM = $9000 + A*16（A<80）／ $8000 + A*16（A>=80）
    ld c, a
    swap a
    ld e, a
    and $0F
    bit 7, c
    jr nz, .hi
    or $90
    jr .h
.hi
    or $80
.h
    ld d, a
    ld a, e
    and $F0
    ld e, a                ; DE=VRAM
    push de
    ld de, $C180
.c
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .c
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
    ld hl, sp+24           ; VRAM
    ld a, [hl+]
    ld [$C827], a
    ld a, [hl+]
    ld [$C828], a
    ld a, [hl]             ; ld hl,sp+26 = 積んだ BC の C、+27 = B（タイルの数）
    inc hl
    ld a, [hl]
    ld [$C82A], a
    ld a, 1
    ld [$C829], a
    ld a, 2
    ld [$C822], a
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

; A=種類 → HL=種族名（F0 で終わり）
PvName:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, PvNames
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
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

; おきにいりの親がいれば その名前と、問いの文（はい／いいえ が 文章の窓の右に出るので 1行13字まで）
Question:
    ld a, $EA
    call PutA
    ld a, [FAVF]
    or a
    jr z, .normal
    bit 0, a
    jr z, .p2
    ld a, [P1]
    call FavLine
.p2
    ld a, [FAVF]
    bit 1, a
    jr z, .q
    ld a, [P2]
    call FavLine
.q
    ld hl, sFavQ1
    call PutStr
    call NL
    ld hl, sFavQ2
    jr .out
.normal
    ld hl, sQ1
    call PutStr
    call NL
    ld hl, sQ2
.out
    call PutStr
    ld a, $F0
    jp PutA

FavLine:                   ; 「＊「〇〇は　おきにいりじゃぞ！」▽
    push af
    ld hl, sStar
    call PutStr
    pop af
    call PutName
    ld hl, sFav
    call PutStr
    ld a, $FA
    call PutA
    ld a, $F7
    call PutA
    jp NL

; ---------------- おきにいりの判定（牧場の記録 0〜19 だけ）
CheckFav:
    xor a
    ld [FAVF], a
    ld a, [P1]
    call .one
    jr z, .b
    ld hl, FAVF
    set 0, [hl]
.b
    ld a, [P2]
    call .one
    ret z
    ld hl, FAVF
    set 1, [hl]
    ret
.one
    cp 20
    jr nc, .no
    ld c, a
    call FAVCALL
    or a
    ret
.no
    xor a
    ret

; ---------------- 受け継ぐ特技（16:4174 と同じ順・同じ決まり）
; 子の種族の3つ → ♂の親の種族の3つ → ♀の親の種族の3つ → 1ぴきめの特技8つ → あいての特技8つ。
; （配合のときは 1ぴきめ（C8E8）が D665、あいて（CAC0）が D6FA に写されてから 16:4174 で作られる）
; 16:4874 の表で もとの特技に直し、同じものは1つ、FF はとばす。25こまで。
MakeInherit:
    ld hl, INH
    ld b, 25
    ld a, $FF
.clr
    ld [hl+], a
    dec b
    jr nz, .clr
    ; PA＝1ぴきめ（C8E8 → D665）、PB＝あいて（CAC0 → D6FA）は 呼ぶ前に入れておく（0A:56D9〜5707。せいべつでは入れ替えない）
    ld a, [$DA71]          ; 子
    call SpeciesSk
    ; 種族の特技は ♂ の親が先（生まれた子の記録 +31〜 と照らして確かめた）
    ld a, [PA]
    ld hl, REC + $0B
    call RECIDX
    bit 0, [hl]
    jr nz, .fem
    ld a, [PA]
    call ParSp
    ld a, [PB]
    call ParSp
    jr .lrn
.fem
    ld a, [PB]
    call ParSp
    ld a, [PA]
    call ParSp
.lrn
    ld a, [PA]             ; おぼえた特技は 1ぴきめ → あいて の順
    call LearnedSk
    ld a, [PB]
    call LearnedSk
    ; 元のとおり 子の種族のデータに戻す
    ld a, [$DA71]
    ld [$DA31], a
    ld hl, $0301
    rst $10
    ret

ParSp:                     ; A=記録の番号 → その種族の特技3つ
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
SpeciesSk:                 ; A=種族：03:01 で DA39〜DA3B に特技3つ
    ld [$DA31], a
    ld hl, $0301
    rst $10
    ld hl, $DA39
    ld b, 3
    jr AddN
LearnedSk:                 ; A=記録の番号：+29〜+30 の8つ
    ld hl, REC + $29
    call RECIDX
    ld b, 8
AddN:
    ld a, [hl+]
    push hl
    push bc
    call AddInh
    pop bc
    pop hl
    dec b
    jr nz, AddN
    ret
AddInh:
    cp NSK
    ret nc
    ld c, a
    ld b, 0
    ld hl, SkMap
    add hl, bc
    ld a, [hl]
    cp $FF
    ret z
    ld c, a
    ld hl, INH
    ld b, 25
.l
    ld a, [hl]
    cp c
    ret z
    cp $FF
    jr z, .put
    inc hl
    dec b
    jr nz, .l
    ret
.put
    ld [hl], c
    ret

; ---------------- 小さな道具
ClearWork:
    ld hl, MSG1
    ld bc, WORKSZ
.l
    xor a
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .l
    ret

SetLimit:                  ; HL=書ける終わり
    ld a, l
    ld [LIMH], a
    ld a, h
    ld [LIMH + 1], a
    xor a
    ld [LCNT], a
    ret

PutA:
    ld [de], a
    inc de
    ret

PutStr:                    ; HL の文字列（F0 まで、F0 は書かない）。COL に文字数を足す
    ld a, [hl+]
    cp $F0
    ret z
    ld [de], a
    inc de
    cp $8D
    jr z, PutStr
    cp $8E
    jr z, PutStr
    cp $EA
    jr nc, PutStr          ; 制御コードは数えない
    ld a, [COL]
    inc a
    ld [COL], a
    jr PutStr

PutInd:                    ; 行のはじめの「　　」
    push hl
    ld hl, sInd
    call PutStr
    pop hl
    ret

PutName:                   ; A=記録の番号 → 名前（+01〜、F0 まで、8バイトまで）
    ld hl, REC + $01
    call RECIDX
    ld b, 8
.l
    ld a, [hl+]
    cp $F0
    ret z
    call PutA
    cp $8D
    jr z, .n
    cp $8E
    jr z, .n
    push hl
    ld hl, COL
    inc [hl]
    pop hl
.n
    dec b
    jr nz, .l
    ret

NL:                        ; 改行だけ
    ld a, $EF
    call PutA
    ld a, $EE
    call PutA
    xor a
    ld [COL], a
    ret

EndLine:                   ; 2行ごとに ▽ を入れて改行
    ld hl, LCNT
    inc [hl]
    bit 0, [hl]
    jr nz, NL
    ld a, $FA
    call PutA
    ld a, $F7
    call PutA
    jr NL

Finish:                    ; ▽ で終わり
    ld a, $FA
    call PutA
    ld a, $F7
    call PutA
    ld a, $F0
    jp PutA

; ---------------- 62) 作れる組み合わせ（63:08）：E = 作りたい種族
; 記録 0〜19 のうち、いる（+00≠0）・タマゴでない（+63=0）・Lv10 以上のものから、
; （担当HA：せってい「はいごうで だれとでも」が する なら レベル・せいべつ を見ない）
; せいべつの ちがう 2ひき（1ぴきめ・あいての順も両方）について 16:03 で子を出し、E と同じなら「Aと B」を書く。8組まで。
DEF NCNT EQU $DD7C          ; FIRST と同じ場所（この間は使わない）
DEF TGT  EQU $DD7D          ; FAVF と同じ場所（この間は使わない）
DEF CI   EQU $DD72          ; PA と同じ場所
DEF CJ   EQU $DD73          ; PB と同じ場所
DEF ANYF EQU $DD74          ; 担当HA：せってい「はいごうで だれとでも」（0 以外＝する：せいべつ・レベルを見ない）
GenCombos:
    ld a, e
    ld [TGT], a
    call ClearWork
    ld a, e
    ld [TGT], a
    call AnyMate
    ld [ANYF], a
    ld hl, MSG1END
    call SetLimit
    xor a
    ld [NCNT], a
    ld de, MSG1
    ld a, $EA
    call PutA
    ld hl, sCombo
    call PutStr
    call EndLine
    xor a
    ld [CI], a
.li
    ld a, [CI]
    call .usable
    jp nz, .ni
    xor a
    ld [CJ], a
.lj
    ld a, [CJ]
    ld b, a
    ld a, [CI]
    cp b
    jp z, .nj
    ld a, [CJ]
    call .usable
    jp nz, .nj
    ld a, [ANYF]
    or a
    jr nz, .sexok
    ld a, [CI]
    ld hl, REC + $0B
    call RECIDX
    ld c, [hl]
    ld a, [CJ]
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    xor c
    and 1
    jp z, .nj
.sexok
    ld a, [NCNT]
    cp 8
    jp nc, .done
    push de
    ld a, [CI]
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
    ld [$DA6F], a
    ld a, [CJ]
    ld hl, REC + $09
    call RECIDX
    ld a, [hl]
    ld [$DA70], a
    ld a, [CI]
    ld [$DA75], a
    ld a, [CJ]
    ld [$DA76], a
    ld hl, $1603
    rst $10
    pop de
    ld a, [TGT]
    ld b, a
    ld a, [$DA71]
    cp b
    jp nz, .nj
    ld hl, NCNT
    inc [hl]
    call PutInd
    ld a, [CI]
    call PutName
    ld hl, sTo
    call PutStr
    ld a, [CJ]
    call PutName
    call EndLine
.nj
    ld hl, CJ
    inc [hl]
    ld a, [hl]
    cp 20
    jp c, .lj
.ni
    ld hl, CI
    inc [hl]
    ld a, [hl]
    cp 20
    jp c, .li
.done
    ld a, [NCNT]
    or a
    jp nz, .end
    ld hl, sNoCombo
    call PutStr
    call EndLine
.end
    dec de                 ; 最後の EndLine の改行（EF EE）を消す
    dec de
    ld a, [LCNT]
    bit 0, a
    jp nz, .e2
    dec de                 ; 2行目のあとなら ▽（FA F7）も消す
    dec de
.e2
    jp Finish
.usable                     ; A=記録の番号 → Z = 親に使える（DE は こわさない）
    push de
    call .us
    pop de
    ret
.us
    ld hl, REC
    call RECIDX
    ld a, [hl]
    or a
    jr z, .no
    push hl
    ld de, $63
    add hl, de
    ld a, [hl]
    pop hl
    or a
    jr nz, .no
    ld a, [ANYF]
    or a
    jr nz, .yes            ; だれとでも：レベルを見ない
    ld de, $4B
    add hl, de
    ld a, [hl]
    cp 10
    jr c, .no
.yes
    xor a
    ret
.no
    or 1
    ret


INCLUDE "30_data.inc"
