; 担当TK：ほしふりのほこらの モンスターじいさんの窓に「つくれる まもの」（2つめの項目。C907=$84 で毎フレーム 7B:01 Main）
; ・いまの手持ち・牧場（記録 0〜19）で 配合の決まりに合う 親の組み合わせ（1ぴきめ×あいて）を全部ためし、生まれる子（63:09 ChildOf＝実際の配合と同じ 16:03）の
;   種族を 図鑑の番号順（種族の番号順）に重なりなく並べる。いちども仲間にしていない子は NEW、そのうえ ひみつの まもの（元の 0A:54EF の表が 0）は ？？？？
; ・配合の決まり（元の 0A:507D〜50B9・53B4〜5442 と 担当HA の 63:07 MateList と同じ）：
;   どちらも いる・タマゴでない・ちがう記録。せってい「はいごうで だれとでも」が しない なら どちらも Lv10 以上で せいべつ（+0B bit0）が ちがう
;   手持ちが1ぴき（CA8D=1）なら その子（CA8E）は使えない。手持ちが2ひきなら 2ひきとも手持ち の組み合わせは使えない
; ・種族を選ぶと その子ができる組み合わせ（1ぴきめ・あいて それぞれ L・名前・種族名、子の ＋値・げんかい）の一覧（1組だけでも出す）。
;   選ぶと C8E8＝1ぴきめ・CAC0＝あいて にして 配合の状態 0C（0A:544D、予告）から 元の流れ（C907=$80）へ
; ・B：組み合わせ → 種族の一覧 → じいさんの窓（「ほかに なにか…」）
; ・7B:4028-4454 は 0A:4028-4454（窓・カーソル・文字の共通処理）の写し、7B:7E00-7E1A は 担当HA の D1_menubg の 0A:7E00 の写し（D3_craft.py が写す）
; 状態 C906：0 しらべる → 1 種族の一覧を描く → 2 選ぶ → 3 組み合わせを描く → 4 選ぶ／7 つくれる まものが いない（文のあと じいさんの窓へ）

DEF C905 EQU $C905
DEF C906 EQU $C906
DEF C907 EQU $C907
DEF KEYS EQU $C846
DEF CSP  EQU $C8E2      ; 種族の一覧のカーソル（C8E3 ページ）
DEF CPR  EQU $C8E4      ; 組み合わせのカーソル（C8E5 ページ）
DEF REC  EQU $CAC1

; WRAM（この画面の中だけ。出るとき・配合へ渡すとき 0 に戻す）
;   子の表 20×20（1ぴきめ i・あいて j → 子の種族、$FF＝配合できない）：i=0〜9 は D665-D72C（MSG2＝配合の親の写しの場所。配合の 0A:56D9 で
;   親が写されるまでは空き）、i=10〜19 は DC41-DD08（MSG1＝予告の文の場所。予告の 0A:544D で作り直す）
DEF TAB0  EQU $D665
DEF TAB1  EQU $DC41
DEF WORK  EQU $DD09
DEF SPB   EQU $DD09     ; 種族のビット（32バイト）
DEF SPCNT EQU $DD29
DEF SEL   EQU $DD2A     ; 選んだ種族
DEF PCNT  EQU $DD2B
DEF ANYF  EQU $DD2C
DEF CI    EQU $DD2D
DEF CJ    EQU $DD2E
DEF ROWK  EQU $DD2F
DEF TMPA  EQU $DD30
DEF OLDP  EQU $DD31
DEF FSP1  EQU $DD32
DEF FSP2  EQU $DD33
DEF FFA1  EQU $DD34
DEF FFA2  EQU $DD35
DEF FP    EQU $DD36
DEF FBEST EQU $DD37     ; 2バイト
DEF FCH   EQU $DD39
DEF AFL   EQU $DD3A     ; 記録ごと（20）：bit0 せいべつ、bit1 親に使える、bit2 手持ち
DEF TILE  EQU $DD4E
DEF TMPB  EQU $DD4F
; 担当CP：組み合わせの数は だれとでも する のとき 380（20×19）まで → 2バイトに。ページは自分の処理（MovePg）で動かす
DEF PCNTH EQU $DD50     ; PCNT の上
DEF NTGT  EQU $DD51     ; NthPair：さがす番号（2バイト）
DEF NCNT  EQU $DD53     ; NthPair：それまでに数えた数（2バイト）
DEF MPLP  EQU $DD55     ; MovePg：最後のページ
DEF MPLN  EQU $DD56     ; MovePg：最後のページの数
DEF MPN   EQU $DD57     ; MovePg：1ページの数
DEF WORKEND EQU $DD58   ; （MSG1 の場所 〜DD58 の中。予告で作り直す）
DEF ASP   EQU $D72D     ; 記録ごと（20）：種族（MSG2 の残り。D72D-D77C）
DEF AFA   EQU $D741     ; 系統+F0
DEF APL   EQU $D755     ; ＋値
DEF ALV   EQU $D769     ; レベル

DEF RECIDX EQU $260A
DEF BITPOS EQU $2A52
DEF SFX    EQU $1EFF
DEF MSGSTART EQU $0568
DEF SPNAME EQU $0D67

; 0A:4028-4454 の写し
DEF L_DrawWin  EQU $40B4
DEF L_Flush    EQU $40E5
DEF L_Str      EQU $411A
DEF L_Name     EQU $4153
DEF L_Restore  EQU $41EF
DEF L_PageMove EQU $4241
DEF L_CurReset EQU $4323
DEF L_CurDraw  EQU $43E2
DEF L_Blink    EQU $4328    ; A=カーソル, DE=カーソルの表（はじめの次）：点滅して描く（0A:42FC と同じ）
DEF L_Msg      EQU $441F
DEF L_Buf      EQU $4058

DEF NSP   EQU 5          ; 種族の一覧の1ページの数
DEF NPR   EQU 2          ; 組み合わせの1ページの数（1組3行）
DEF T_NEW EQU $7A      ; タイルはどれも $40 以上（下の字が $40 より小さいと 人の絵が窓の上に出る：00:13B0）
DEF T_SP  EQU $4D        ; 種族名 9まい×5（4D-79）
DEF T_PR  EQU $48        ; 1組ごとに26まい（名前4・種族名9・名前4・種族名9）：48-61・62-7B（48-4B・4C は じいさんの窓を描くとき GxTiles が描き直す）
DEF T_TO  EQU $7C
DEF T_PL  EQU $7D
DEF T_GK  EQU $80        ; げんかい 4まい（80-83）

INCLUDE "D3_str.inc"

SECTION "tk_head", ROMX[$4000], BANK[$7B]
    db $7B
    dw Nop7B            ; 00
    dw Main             ; 01（0A:4CFB の GxDisp から毎フレーム）

SECTION "tk", ROMX[$4460], BANK[$7B]
Nop7B:
    ret

Main:
    ld a, [C906]
    cp 8
    ret nc
    rst $00
    dw St0, St1, St2, St3, St4, Nop7B, Nop7B, St7

; ---- 0：しらべる
St0:
    ld a, [$C825]
    or a
    ret nz
    call ClearWork
    call BuildSp
    ld a, [SPCNT]
    or a
    jr z, .none
    xor a
    ld [CSP], a
    ld [CSP+1], a
    ld a, 1
    ld [C906], a
    ret
.none
    ld a, M_EMPTY
    call ShowMsg
    ld a, 7
    ld [C906], a
    ret

; ---- 7：文のあと じいさんの窓へ
St7:
    ld a, [$C825]
    or a
    ret nz
    jp Back

; ---- 1：種族の一覧を描く
St1:
    ld a, [$C825]
    or a
    ret nz
    call L_Restore
    call TextWin
    call SpPage
    call L_Flush
    ld a, M_SP
    call ShowMsg
    ld a, 2
    ld [C906], a
    ret

; ---- 2：種族を選ぶ
St2:
    ld a, [$C825]
    or a
    ret nz
    ld a, [SPCNT]
    ld c, a
    ld b, 0
    ld de, SpCur
    ld hl, CSP
    ld a, NSP
    call MovePg
    jr z, .keys
    call SpPage
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jp nz, Back
    bit 0, a
    ret z
    ld a, $59
    call SFX
    ld hl, CSP
    ld b, NSP
    call CurIndex
    ld a, l
    call NthSp
    ld [SEL], a
    call BuildPairs
    ; 1組だけでも 組み合わせの画面を出す（だれと だれを 配合するか見せる）
    xor a
    ld [CPR], a
    ld [CPR+1], a
    ld a, 3
    ld [C906], a
    ret

; ---- 3：組み合わせを描く
St3:
    ld a, [$C825]
    or a
    ret nz
    call L_Restore
    call TextWin
    call PrPage
    call L_Flush
    ld a, [SEL]           ; 文の ○○（F9 20 = C1A0）
    ld l, a
    ld h, 5
    ld de, $C1A0
    call SPNAME
    call SecretSel
    jr z, .msg
    ld hl, sQQ            ; ひみつ：？？？？
    ld de, $C1A0
    call CopyStr
.msg
    ld a, M_PR
    call ShowMsg
    ld a, 4
    ld [C906], a
    ret

; ---- 4：組み合わせを選ぶ
St4:
    ld a, [$C825]
    or a
    ret nz
    ld a, [PCNT]
    ld c, a
    ld a, [PCNTH]
    ld b, a
    ld de, PrCur
    ld hl, CPR
    ld a, NPR
    call MovePg
    jr z, .keys
    call PrPage
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jr z, .a
    ld a, 1               ; 種族の一覧へ（カーソルはそのまま）
    ld [C906], a
    ret
.a
    bit 0, a
    ret z
    ld a, $59
    call SFX
    ld hl, CPR
    ld b, NPR
    call CurIndex
    call NthPair
    ld a, [CI]
    ld d, a
    ld a, [CJ]
    ld e, a
    ; ↓ Handoff

; D=1ぴきめ, E=あいて → 元の配合の状態 0C（予告）へ
Handoff:
    ld a, d
    ld [$C8E8], a
    ld a, e
    ld [$CAC0], a
    call ClearWork
    call L_Restore
    call TextWin
    ld de, TopWin         ; 行0〜4 を空の窓に（予告の窓は 行5〜12、「きろく」の窓が あとで 行0〜5 に重なる）
    call L_DrawWin
    call L_Flush
    ld a, $0C
    ld [C906], a
    ld a, $80
    ld [C907], a
    ret

; じいさんの窓へ（配合の一覧で B と同じ）
Back:
    call ClearWork
    ld hl, $0001
    call L_Msg
    xor a
    ld [C906], a
    ld a, 1
    ld [C905], a
    ret

; ---------------------------------------------------------------
; 担当CP：HL=カーソル（次がページ）, DE=カーソルの表（はじめはページの場所で使わない）, BC=数（1〜, 2バイト）, A=1ページの数 → 動かす。
; NZ ならページが変わった（描き直す）。0A:4241（L_PageMove）と同じ動き（←→ ページ・上下 カーソル・A で 決めたしるし・カーソルの点滅 4328）。
; 0A:4241 は 数が1バイト（組み合わせは 380 まで）で、毎フレーム 0A:4387 が ページ番号の1けた（F1＋ページ）を 表のはじめの場所の左に書く
; （ページ10から「1」「└」などに化けた）ので使わない
MovePg:
    ld [MPN], a
    inc hl
    ld a, [hl-]
    ld [OLDP], a
    inc de
    inc de
    push de
    push hl
    dec bc                ; 最後の番号 ÷ 1ページの数 → 最後のページ・その数
    ld a, [MPN]
    ld e, a
    call Div16
    inc a
    ld [MPLN], a
    ld a, d
    ld [MPLP], a
    pop hl
    ld a, [$C847]
    bit 5, a
    jr z, .right
    inc hl                ; ← ：前のページ（はじめなら最後）
    ld a, [hl]
    or a
    ld a, [MPLP]
    jr z, .setp
    ld a, [hl]
    dec a
    jr .setp
.right
    bit 4, a
    jr z, .ud
    inc hl                ; → ：次のページ（最後なら はじめ）
    ld a, [MPLP]
    cp [hl]
    ld a, 0
    jr z, .setp
    jr c, .setp
    ld a, [hl]
    inc a
.setp
    ld [hl-], a
    call PgCount          ; そのページの数より後ろなら 最後へ
    ld b, a
    ld a, [hl]
    and $7F
    cp b
    jr c, .moved
    ld a, b
    dec a
    ld [hl], a
    jr .moved
.ud
    res 7, [hl]
    call PgCount
    ld b, a
    ld a, [$C847]
    bit 6, a
    jr z, .down
    ld a, [hl]            ; 上：はじめなら そのページの最後
    or a
    ld a, b
    jr z, .up0
    ld a, [hl]
.up0
    dec a
    jr .setc
.down
    bit 7, a
    jr z, .keys
    ld a, [hl]            ; 下：最後なら はじめ
    inc a
    cp b
    jr c, .setc
    xor a
.setc
    ld [hl], a
.moved
    xor a
    ld [$C90C], a
.keys
    ld a, [KEYS]
    bit 0, a
    jr z, .draw
    set 7, [hl]
.draw
    pop de
    push hl
    ld a, [hl]
    call L_Blink
    pop hl
    inc hl
    ld a, [OLDP]
    cp [hl]
    ret

; HL=カーソル → A=そのページの数（最後のページなら MPLN）
PgCount:
    inc hl
    ld a, [MPLP]
    cp [hl]
    dec hl
    ld a, [MPLN]
    ret z
    ld a, [MPN]
    ret

; BC ÷ E → D=商（BC < 256×E）, A=あまり
Div16:
    ld d, 0
.l
    ld a, b
    or a
    jr nz, .sub
    ld a, c
    cp e
    ret c
.sub
    ld a, c
    sub e
    ld c, a
    jr nc, .n
    dec b
.n
    inc d
    jr .l

; HL=カーソル（次がページ）, B=1ページの数 → HL=番号（ページ×数＋カーソル、2バイト）
CurIndex:
    ld a, [hl+]
    and $7F
    ld c, a
    ld e, [hl]
    ld d, 0
    ld hl, 0
.m
    ld a, e
    or a
    jr z, .d
    dec e
    ld a, b
    add a, l
    ld l, a
    jr nc, .m
    inc h
    jr .m
.d
    ld a, c
    add a, l
    ld l, a
    ret nc
    inc h
    ret

TextWin:
    ld de, $31D6
    jp L_DrawWin

ShowMsg:                ; A = 文の番号（このバンクの MsgList）
    ld [$C823], a
    xor a
    ld [$C822], a
    ld de, MsgGroups
    jp MSGSTART

ClearWork:               ; 作業場所を 0 に（子の表の2つ・記録ごとの写し・WORK）
    ld hl, TAB0
    ld bc, ALV + 20 - TAB0
    call .z
    ld hl, TAB1
    ld bc, WORKEND - TAB1
.z
    xor a
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .z
    ret

CopyStr:                ; HL → DE（F0 まで）
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, CopyStr
    ret

; HL=文字列, A=はじめのタイル, B=タイルの数：VRAM に描く（0A:411A の写し。C180 を使う）
DrawTiles:
    push bc
    push af
    ld de, $C180
    call CopyStr
    pop af
    ld c, $90             ; タイル <$80：$9000 + タイル*16／$80〜：$8000 + タイル*16
    bit 7, a
    jr z, .lo
    ld c, $80
.lo
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, h
    add a, c
    ld h, a
    pop bc
    ld d, b               ; D=幅 E=行
    ld e, 1
    ld a, 2
    ld [$C822], a
    xor a
    ld [$C823], a
    jp L_Str

; A（0〜99）→ HL に 十の位（0 なら空白）・一の位
Put2:
    cp 100
    jr c, .ok
    ld a, 99
.ok
    ld b, 0
.t
    cp 10
    jr c, .o
    sub 10
    inc b
    jr .t
.o
    ld c, a
    ld a, b
    or a
    ld a, $E0
    jr z, .s
    ld a, b
    add a, $F0
.s
    ld [hl+], a
    ld a, c
    add a, $F0
    ld [hl+], a
    ret

; 担当CP：A（0〜255）→ D=百の位, E=十の位, A=一の位
Digits:
    ld d, 0
.h
    cp 100
    jr c, .t0
    sub 100
    inc d
    jr .h
.t0
    ld e, 0
.t
    cp 10
    ret c
    sub 10
    inc e
    jr .t

; 担当CP：HL=書く所, A=いまのページ（0〜）, B=ページの数：HL-1〜HL+1 に いまのページ（右につめる）・HL+2「／」・HL+3〜 ページの数
; （左につめる、2けたに満たなければ線 EE）。下の線の上に書く。1・2けたなら前と同じ「─N/M─」（HL〜HL+4）。
; 前は 10 からのページは 0A:4387 が毎フレーム書く1けた（F1＋ページ）で化けていた
PutPage:
    dec hl
    push bc
    inc a
    call Digits
    ld c, a
    ld b, $EE             ; 右につめる
    ld a, d
    or a
    jr z, .h0
    add a, $F0
    ld b, a
.h0
    ld a, b
    ld [hl+], a
    ld a, d
    or e
    ld a, $EE
    jr z, .t0
    ld a, e
    add a, $F0
.t0
    ld [hl+], a
    ld a, c
    add a, $F0
    ld [hl+], a
    ld a, $E5
    ld [hl+], a
    pop bc
    ld a, b
    call Digits           ; 左につめる
    ld c, a
    ld a, d
    or a
    jr z, .m2
    add a, $F0
    ld [hl+], a
.m2
    ld a, d
    or e
    jr z, .m1
    ld a, e
    add a, $F0
    ld [hl+], a
.m1
    ld a, c
    add a, $F0
    ld [hl+], a
    ld a, d               ; 1けたなら線
    or e
    ret nz
    ld a, $EE
    ld [hl], a
    ret

; BC=数（2バイト）, E=1ページの数 → A=ページの数（0 なら 0）
Pages:
    ld a, b
    or c
    ret z
    dec bc
    call Div16
    ld a, d
    inc a
    ret

; ---------------------------------------------------------------
; 記録 A の欄 HL（REC+欄）を読む
Field:
    call RECIDX
    ld a, [hl]
    ret

; A=記録の番号 → Z なら 親に使える（いる・タマゴでない・だれとでも でなければ Lv10 以上）
Usable:
    ld c, a
    ld hl, REC
    call Field
    or a
    jr z, .no
    ld a, c
    ld hl, REC + $63
    call Field
    or a
    jr nz, .no
    ld a, [ANYF]
    or a
    jr nz, .yes
    ld a, c
    ld hl, REC + $4B
    call Field
    cp 10
    jr c, .no
.yes
    xor a
    ret
.no
    or 1
    ret

MACRO ARR                 ; \1=表, \2=番号の場所 → A=表[番号]（HL こわす）
    ld a, [\2]
    add a, LOW(\1)
    ld l, a
    ld h, HIGH(\1)
    ld a, [hl]
ENDM

; 記録ごとの写しを作る（AFL・ASP・AFA・APL・ALV）
Prep:
    xor a
    ld [CI], a
.l
    ld a, [CI]
    call Usable
    ld b, 0
    jr nz, .nu
    ld b, 2
.nu
    ld a, [CI]
    ld hl, REC
    call Field
    cp 2
    jr nz, .np
    set 2, b
.np
    ld a, [CI]
    ld hl, REC + $0B
    call Field
    and 1
    or b
    ld b, a
    ARR AFL, CI
    ld [hl], b
    ld a, [CI]
    ld hl, REC + $09
    call Field
    ld b, a
    ARR ASP, CI
    ld [hl], b
    ld a, b
    call FamOf
    ld b, a
    ARR AFA, CI
    ld [hl], b
    ld a, [CI]
    ld hl, REC + $62
    call Field
    ld b, a
    ARR APL, CI
    ld [hl], b
    ld a, [CI]
    ld hl, REC + $4B
    call Field
    ld b, a
    ARR ALV, CI
    ld [hl], b
    ld hl, CI
    inc [hl]
    ld a, [hl]
    cp 20
    jp c, .l
    ret

; CI・CJ → Z なら 配合できる組み合わせ（元の 0A:507D〜50B9・53B4〜5442 と 63:07 MateList の決まり）
Valid:
    ld a, [CI]
    ld b, a
    ld a, [CJ]
    cp b
    jr z, .no
    ARR AFL, CI
    ld c, a
    ARR AFL, CJ
    ld b, a
    and c
    bit 1, a
    jr z, .no              ; どちらかが 使えない
    ld a, [ANYF]
    or a
    jr nz, .party
    ld a, b               ; せいべつが ちがう
    xor c
    and 1
    jr z, .no
.party
    ld a, [$CA8D]
    cp 3
    jr nc, .yes
    cp 2
    jr nz, .one
    ld a, b               ; 手持ちが2ひき：2ひきとも手持ち は だめ
    and c
    bit 2, a
    jr nz, .no
    jr .yes
.one                      ; 手持ちが1ぴき：その子は使えない
    ld a, [$CA8E]
    ld b, a
    ld a, [CI]
    cp b
    jr z, .no
    ld a, [CJ]
    cp b
    jr z, .no
.yes
    xor a
    ret
.no
    or 1
    ret

; CI・CJ → 63:09 で子（DA71・DA77、E=限界、D=しるし）。組み合わせの一覧の ＋値・げんかい に使う
Child:
    ld a, [CI]
    ld d, a
    ld a, [CJ]
    ld e, a
    ld hl, $6309
    rst $10
    ret

; CI・CJ → HL=子の表の場所
TabPtr:
    ld a, [CI]
    ld hl, TAB0
    cp 10
    jr c, .lo
    sub 10
    ld hl, TAB1
.lo
    ld c, a
    add a, a
    add a, a
    ld b, a
    add a, a
    add a, a
    add a, b             ; ×20
    ld b, a
    ld a, [CJ]
    add a, b
    ld c, a
    ld b, 0
    add hl, bc
    ret

ReadAny:
    ld hl, $BFF6
    call $24BD
    and $20
    ld [ANYF], a
    ret

; 全部の組み合わせ → 子の表・SPB・SPCNT。子は FastChild（16:03 と同じ答えを 表を引いて速く出す）
BuildSp:
    call ReadAny
    call Prep
    xor a
    ld [CI], a
.li
    xor a
    ld [CJ], a
.lj
    call Valid
    ld a, $FF
    jr nz, .put
    call FastChild
IF DEF(VERIFY)
    push af
    ld a, [CI]
    ld [$DA75], a
    ld hl, REC + $09
    call Field
    ld [$DA6F], a
    ld a, [CJ]
    ld [$DA76], a
    ld hl, REC + $09
    call Field
    ld [$DA70], a
    ld hl, $1603
    rst $10
    pop af
    push af
    ld hl, $DA71
    cp [hl]
    jr z, .vok
    ld hl, $C0F0          ; テスト用：ちがった数
    inc [hl]
.vok
    ld hl, $C0F1          ; テスト用：くらべた数
    inc [hl]
    pop af
ENDC
    push af
    ld hl, SPB
    call BITPOS
    ld b, a
    and [hl]
    jr nz, .old
    ld a, b
    or [hl]
    ld [hl], a
    ld hl, SPCNT
    inc [hl]
.old
    pop af
.put
    push af
    call TabPtr
    pop af
    ld [hl], a
    ld hl, CJ
    inc [hl]
    ld a, [hl]
    cp 20
    jr c, .lj
    ld hl, CI
    inc [hl]
    ld a, [hl]
    cp 20
    jr c, .li
    ret

; ---- FastChild：CI・CJ → A=生まれる子の種族。16:03（16:45A3）と同じ決め方：
;  1) ＋値 P＝（C86C≠0 なら 1ぴきめの＋値、ちがえば 2ひきの＋値の大きいほう）＋1 ＋（Lv の和 ≥100:4／76:3／60:2／40:1）、99 まで（16:4653）
;  2) 特別な配合の表（16:4B30、5バイト×825）で はじめに合うもの：[0]＝1ぴきめの種族か系統(F0+)、[1]＝あいての種族か系統、P ≥ [2] → 子 [3]
;     表の順の「はじめ」を、[0] ごとに分けた表 SpGrp（もとの順番つき）で 種族・系統の2つを引いて 小さいほう
;  3) 系統の配合の表（16:4974、子 k ごとに (b,c)）：c＝あいての種族 のものから、b＝1ぴきめの種族 のいちばん前の k、なければ b＝1ぴきめの系統 のいちばん後の k。
;     なければ c＝あいての系統(F0+) で同じ（16:45D5・45FF・4615）。それでもなければ 1ぴきめの種族
FastChild:
    ARR ASP, CI
    ld [FSP1], a
    ARR AFA, CI
    ld [FFA1], a
    ARR ASP, CJ
    ld [FSP2], a
    ARR AFA, CJ
    ld [FFA2], a
    ; P
    ARR APL, CI
    ld b, a
    ld a, [$C86C]
    or a
    ld a, b
    jr nz, .p1
    ARR APL, CJ
    cp b
    jr nc, .p1
    ld a, b
.p1
    inc a
    ld [FP], a
    ARR ALV, CI
    ld b, a
    ARR ALV, CJ
    add a, b
    ld c, 4
    cp 100
    jr nc, .lv
    dec c
    cp 76
    jr nc, .lv
    dec c
    cp 60
    jr nc, .lv
    dec c
    cp 40
    jr nc, .lv
    dec c
.lv
    ld a, [FP]
    add a, c
    cp 99
    jr c, .p2
    ld a, 99
.p2
    ld [FP], a
    ; 2) 特別な配合
    ld a, $FF
    ld [FBEST], a
    ld [FBEST+1], a
    ld a, [FSP1]
    call SpScan
    ld a, [FFA1]
    call SpScan
    ld a, [FBEST+1]
    cp $FF
    jr z, .fam
    ld a, [FCH]
    ret
.fam
    ; 3) 系統の配合：あいての種族
    ld a, [FSP2]
    call RcScan
    cp $FF
    ret nz
    ld a, [FFA2]
    call RcScan
    cp $FF
    ret nz
    ld a, [FSP1]
    ret

FamOf:                    ; A=種族 → A=系統+F0
    ld l, a
    ld h, 0
    ld de, FamTab
    add hl, de
    ld a, [hl]
    ret

; A=[0] の値：SpGrp の そのくみ を見て、合うもののうち いちばん前（もとの番号）を FBEST・FCH に（前のより前なら）
SpScan:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, SpGrp
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
.l
    ld a, [hl+]           ; 番号 下
    ld e, a
    ld a, [hl+]           ; 番号 上
    ld d, a
    cp $FF
    ret z
    ld a, [FSP2]
    cp [hl]
    jr z, .m1
    ld a, [FFA2]
    cp [hl]
    jr nz, .n
.m1
    inc hl
    ld a, [FP]
    cp [hl]
    dec hl
    jr c, .n
    ; 合った：これが このくみの いちばん前
    ld a, [FBEST+1]
    cp d
    jr c, .ret
    jr nz, .take
    ld a, [FBEST]
    cp e
    jr c, .ret
.take
    ld a, e
    ld [FBEST], a
    ld a, d
    ld [FBEST+1], a
    inc hl
    inc hl
    ld a, [hl]
    ld [FCH], a
.ret
    ret
.n
    inc hl
    inc hl
    inc hl
    jr .l

; A=c の値：RcGrp の そのくみ（k,b、k=$FF で終わり）→ A=子（$FF なし）
RcScan:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, RcGrp
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld c, $FF             ; 系統で合った いちばん後
.l
    ld a, [hl+]
    cp $FF
    jr z, .e
    ld b, a
    ld a, [FSP1]
    cp [hl]
    jr z, .exact
    ld a, [FFA1]
    cp [hl]
    jr nz, .n
    ld c, b
.n
    inc hl
    jr .l
.exact
    ld a, b
    ret
.e
    ld a, c
    ret

; SEL の子ができる組み合わせの数 → PCNT・PCNTH（だれとでも する なら 380 まで）
BuildPairs:
    ld hl, $FFFF
    call NthPair
    ld a, [NCNT]
    ld [PCNT], a
    ld a, [NCNT+1]
    ld [PCNTH], a
    ret

; HL=n（2バイト）→ SEL の子ができる n 番目（0〜）の組み合わせを CI・CJ に（NZ＝あった）。NCNT=それまでに数えた数
NthPair:
    ld a, l
    ld [NTGT], a
    ld a, h
    ld [NTGT+1], a
    xor a
    ld [NCNT], a
    ld [NCNT+1], a
    ld [CI], a
.li
    xor a
    ld [CJ], a
.lj
    call TabPtr
    ld a, [SEL]
    cp [hl]
    jr nz, .nj
    ld hl, NCNT
    ld a, [NTGT]
    cp [hl]
    jr nz, .inc
    inc hl
    ld a, [NTGT+1]
    cp [hl]
    jr z, .found
.inc
    ld hl, NCNT
    inc [hl]
    jr nz, .nj
    inc hl
    inc [hl]
.nj
    ld hl, CJ
    inc [hl]
    ld a, [hl]
    cp 20
    jr c, .lj
    ld hl, CI
    inc [hl]
    ld a, [hl]
    cp 20
    jr c, .li
    xor a
    ret
.found
    or 1
    ret

; A=n → A=SPB の n 番目（0〜）の種族
NthSp:
    ld c, a
    ld b, 0               ; 種族
.l
    ld a, b
    ld hl, SPB
    call BITPOS
    and [hl]
    jr z, .n
    ld a, c
    or a
    ld a, b
    ret z
    dec c
.n
    inc b
    jr .l

; A=種族 → NZ なら NEW（いちども なかまに していない）。B=そのうえ ひみつ なら 1
SpFlags:
    ld c, a
    ld hl, $CA94
    call $2A4D
    ld b, 0
    jr nz, .old
    ld a, c
    ld l, a
    ld h, 0
    ld de, SecretTab
    add hl, de
    ld a, [hl]
    or a
    jr nz, .new
    inc b
.new
    or 1
    ret
.old
    xor a
    ret

SecretSel:                ; NZ = SEL は ？？？？ で出す
    ld a, [SEL]
    call SpFlags
    ld a, b
    or a
    ret

; ---------------------------------------------------------------
; 種族の一覧（行0〜12・列0〜15）。行1「つくれる　まもの」、行3・5・7・9・11 に 種族名（列2〜10）・NEW（列12〜14）
SpPage:
    ld de, SpWin
    call L_DrawWin
    ld hl, sKu            ; 見出し「つくれる　まもの」の く（4C）・まもの（7D-7F）。つ・れ・る は この画面の字
    ld a, $4C
    ld b, 1
    call DrawTiles
    ld hl, sMamono
    ld a, $7D
    ld b, 3
    call DrawTiles
    ld hl, sNEW
    ld a, T_NEW
    ld b, 3
    call DrawTiles
    xor a
    ld [ROWK], a
.r
    ld hl, CSP + 1
    ld a, [hl]
    ld b, a
    xor a
.m
    dec b
    bit 7, b
    jr nz, .d
    add a, NSP
    jr .m
.d
    ld b, a
    ld a, [ROWK]
    add a, b
    ld b, a
    ld a, [SPCNT]
    dec a
    cp b
    jp c, .next           ; この行は空き
    ld a, b
    call NthSp
    ld [TMPA], a
    call SpFlags
    push af
    ld a, b
    ld [CI], a            ; CI を作業に（1=ひみつ）
    pop af
    ld a, 0
    jr z, .f
    inc a
.f
    ld [CJ], a            ; CJ = NEW
    ld a, [CI]
    or a
    ld hl, sQQ
    jr nz, .nm
    ld a, [TMPA]
    ld l, a
    ld h, 0
    add hl, hl
    ld de, NameTab
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
.nm
    push hl
    ld a, [ROWK]          ; タイル = T_SP + 9*行
    ld b, a
    add a, a
    add a, a
    add a, a
    add a, b
    add a, T_SP
    ld [TMPA], a
    pop hl
    ld b, 9
    call DrawTiles
    ; 画面：行 3+2k、列2〜10
    ld a, [ROWK]
    add a, a
    add a, 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    inc hl
    inc hl
    call L_Buf
    ld a, [TMPA]
    ld b, 9
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
    ld a, [CJ]
    or a
    jr z, .next
    inc hl
    ld a, T_NEW
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl], a
.next
    ld hl, ROWK
    inc [hl]
    ld a, [hl]
    cp NSP
    jp c, .r
    xor a
    ld [CI], a
    ld [CJ], a
    ; ページ
    ld a, [SPCNT]
    ld c, a
    ld b, 0
    ld e, NSP
    call Pages
    cp 2
    jr c, .cur
    ld b, a
    push bc
    ld hl, 12*32 + 10
    call L_Buf
    pop bc
    ld a, [CSP+1]
    call PutPage
.cur
    call L_CurReset
    ld de, SpCur + 2
    ld a, [CSP]
    jp L_CurDraw

; 組み合わせ（行0〜12・列0〜19）。k=0〜1：行 2+5k「L15 なまえ しゅぞくめい」（1ぴきめ）、行 3+5k「とL99 なまえ しゅぞくめい」（あいて）、
; 行 4+5k「＋N　げんかいNN」（生まれる子）
PrPage:
    ld de, PrWin
    call L_DrawWin
    ld hl, sTo
    ld a, T_TO
    ld b, 1
    call DrawTiles
    ld hl, sPlus
    ld a, T_PL
    ld b, 1
    call DrawTiles
    ld hl, sGen
    ld a, T_GK
    ld b, 4
    call DrawTiles
    xor a
    ld [ROWK], a
.r
    ld a, [CPR+1]         ; 番号 = ページ×2＋行（2バイト）。数より後ろなら空き
    ld l, a
    ld h, 0
    add hl, hl
    ld a, [ROWK]
    add a, l
    ld l, a
    ld a, [PCNT]
    sub l
    ld a, [PCNTH]
    sbc a, h
    jp c, .next
    jp z, .chk
    jr .ok
.chk
    ld a, [PCNT]
    cp l
    jp z, .next
.ok
    call NthPair
    ; タイル = T_PR + 26*k
    ld a, [ROWK]
    ld b, a
    add a, a
    add a, a
    add a, a
    ld c, a               ; 8k
    add a, a              ; 16k
    add a, c              ; 24k
    add a, b
    add a, b              ; 26k
    add a, T_PR
    ld [TILE], a
    ; 行 2+5k の列2
    ld a, [ROWK]
    ld b, a
    add a, a
    add a, a
    add a, b
    add a, 2
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    inc hl
    inc hl
    call L_Buf
    push hl
    ld a, [CI]
    call LvName           ; 1ぴきめ：列2〜18
    pop hl
    push hl
    ld de, 32 - 1
    add hl, de            ; 次の行の列1
    ld a, T_TO
    ld [hl+], a
    ld a, [CJ]
    call LvName           ; あいて：列2〜18
    ; 子の ＋値・げんかい
    call Child
    ld a, e
    ld [TMPA], a
    pop hl
    ld de, 64 + 1         ; 2行下の列3
    add hl, de
    ld a, T_PL
    ld [hl+], a
    ld a, [$DA77]
    call Put2
    inc hl
    ld a, T_GK
    ld b, 4
.g
    ld [hl+], a
    inc a
    dec b
    jr nz, .g
    ld a, [TMPA]
    call Put2
.next
    ld hl, ROWK
    inc [hl]
    ld a, [hl]
    cp NPR
    jp c, .r
    xor a
    ld [CI], a
    ld [CJ], a
    ld [TMPA], a
    ld a, [PCNT]
    ld c, a
    ld a, [PCNTH]
    ld b, a
    ld e, NPR
    call Pages
    cp 2
    jr c, .cur
    ld b, a
    push bc
    ld hl, 12*32 + 13      ; 担当CP：100ページから3けた（列12〜18）
    call L_Buf
    pop bc
    ld a, [CPR+1]
    call PutPage
.cur
    call L_CurReset
    ld de, PrCur + 2
    ld a, [CPR]
    jp L_CurDraw

; A=記録の番号, HL=C500 の書く所, TILE=はじめのタイル → 「L」・レベル2けた・名前4まい（TILE〜）・空白・種族名9まい（TILE+4〜）。TILE は 13 進める
LvName:
    ld [TMPB], a
    ld a, $DE
    ld [hl+], a
    push hl
    ld a, [TMPB]
    ld hl, REC + $4B
    call Field
    pop hl
    call Put2
    ld a, [TILE]
    ld b, 4
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
    inc hl                ; 空白
    ld b, 9
.w2
    ld [hl+], a
    inc a
    dec b
    jr nz, .w2
    push hl
    ; 名前（記録 +01、4まい）
    ld a, [TMPB]
    ld hl, REC + $01
    call RECIDX
    ld d, h
    ld e, l
    ld a, [TILE]
    call TileAddr
    call L_Name
    ; 種族名（9まい）
    ld a, [TMPB]
    ld hl, REC + $09
    call Field
    ld l, a
    ld h, 0
    add hl, hl
    ld de, NameTab
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, [TILE]
    add a, 4
    ld b, 9
    call DrawTiles
    ld a, [TILE]
    add a, 13
    ld [TILE], a
    pop hl
    ret

TileAddr:                 ; A=タイル（$40〜$7F） → HL=VRAM
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, h
    add a, $90
    ld h, a
    ret

; ---- 窓
SpWin:                  ; 行0・列0、16列×13行
    dw $0000
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $95, $4C, $93, $8D, $E0, $7D, $7E, $7F, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $EC, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $ED, $D8
    REPT 9
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    ENDR
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
SpCur:                  ; はじめはページの場所（使わない）
    dw $018C, $0061, $00A1, $00E1, $0121, $0161, $FFFF

PrWin:                  ; 行0・列0、20列×13行
    dw $0000
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    REPT 11
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    ENDR
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
PrCur:
    dw $0190, $0041, $00E1, $FFFF

TopWin:                 ; 行0〜4・列0〜19 の空の窓（配合の予告へ渡すとき）
    dw $0000
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    REPT 3
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    ENDR
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9

sNEW:  STR_NEW
sKu:   STR_KU
sMamono: STR_MAMONO
sQQ:   STR_QQ
sTo:   STR_TO
sPlus: STR_PLUS
sGen:  STR_GEN

DEF M_SP EQU 0
DEF M_PR EQU 1
DEF M_EMPTY EQU 2
MsgGroups:
    dw MsgList
MsgList:
    dw MsgSp, MsgPr, MsgEmpty
MsgSp:    MSG_SP
MsgPr:    MSG_PR
MsgEmpty: MSG_EMPTY

INCLUDE "D3_names.inc"
INCLUDE "D3_tabs.inc"
TkEnd::
