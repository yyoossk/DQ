; 担当M：旅の扉（バンク6C）
SECTION "gate", ROMX[$4000], BANK[$6C]
    db $6C
    dw WalkStep          ; 00
    dw VBlankHook        ; 01
    dw SpriteHook        ; 02
    dw DexWhere          ; 03 担当M：20 図鑑に出る扉（E=種類 → MSGBUF に文。85_dex62.py の START から）
    dw StatBox           ; 04 担当SN：STAT 割り込み（00:00BE から）。ウィンドウの「N/M」・矢印を 8〜24 行目で切る
    dw LagHook           ; 05 担当FL：処理落ちのフレームの VBlank（00:041C から）。元の 00:1613 と BoxApply
    dw SwDone            ; 06 担当FL：画面の切り替えの始め（06:66E5 が下の帯を書いたあと、06:7FF0 から）
    dw SwPre             ; 07 担当FL：画面の切り替えの始め（06:66E5 が下の帯を書く前。DE＝書く所）

; 01:5A51 から呼ばれる（扉の中で1歩ごと）。元の「C92E を1つ増やす」も行う
WalkStep:
    ld a, [$C92E]
    inc a
    ld [$C92E], a
    and 3
    ret nz               ; 4歩ごと
    ld hl, $BFF6         ; FLAG_WALKHEAL
    call $24BD
    bit 0, a
    ret z
    ld a, [$CA8D]        ; 手持ちの数
    or a
    ret z
    cp 4
    ret nc
    ld b, a
    ld de, $CA8E
.loop
    ld a, [de]
    cp $FF
    jr z, .next
    cp 20
    jr nc, .next
    push bc
    push de
    ld bc, $0095
    call $21B5           ; HL = 番号 × $95
    ld bc, $CAC1 + $50
    add hl, bc           ; HL = いまのHP（+50）、+52 = さいだいHP
    ld a, [hl+]
    ld c, a
    ld a, [hl+]
    ld b, a              ; BC = いまのHP
    or c
    jr z, .skip          ; たおれている
    ld a, [hl+]
    ld e, a
    ld a, [hl-]
    ld d, a              ; DE = さいだいHP、HL = +52
    ld a, c
    cp e
    jr nz, .inc
    ld a, b
    cp d
    jr z, .skip
.inc
    inc bc
    dec hl
    dec hl               ; HL = +50
    ld a, c
    ld [hl+], a
    ld [hl], b
.skip
    pop de
    pop bc
.next
    inc de
    dec b
    jr nz, .loop
    ret

; ---- 48 扉の中では、画面の右上に「N/M」（いまの階／全部の階）をいつも出す
; 担当SN：前はスプライト（36〜39 番と 34 番）で出していたが、テリーが画面のいちばん上にいると、テリーとついてくるモンスター
;   （1人 8x8 を横に2つ×4人＝8個）と同じ行に並び、1本の走査線にスプライト10個までの決まりで「N/M」の字が欠けていた。
;   そこで「N/M」と矢印（かいだん・たから）は ウィンドウ（窓のレイヤー）に出す。スプライトは1つも使わない。
;   ・ウィンドウの地図 9C00 の 行0 列0〜k-1 に字（k＝3〜5）、行1・行2 の列0 に矢印。
;     字は元のゲームの下の帯（LV: 9 など）と同じフォントのタイル（バンク0 の F0-F9 数字・E5 ／。扉の中ではいつも読み込まれている）、
;     カラーの属性は元のゲームが 9C00 に置いた値（パレット0 か 7。どちらも 1＝白・3＝黒）のまま、バンク0 にだけする。矢印は カラー・白黒GB・SGB とも バンク0 の BG タイル 7F・7D（9400-97FF は
;     扉の中では使われていない所）
;   ・VBlank（BoxApply）で WY=0・WX＝右につめた位置、LYC=6 にする。STAT 割り込み（C892=1 の 00:32C9 の前の 00:00BE → 6C:04 StatBox）
;     で 7 行目の HBlank に WX を矢印の列（x=152）へ（矢印がなければ画面の外）、矢印の最後の行で画面の外へ、LYC を元の 127 に戻す。
;     127 行目からは元の処理（スプライトを消す）のまま
;   ・元のゲームがウィンドウを使っているとき（画面の切り替え中は FFB6=$80 で下の帯をウィンドウに出す）は出さない
;   ・9C00 に字を書くのは、出し始める最初のフレーム（FLSTEADY=4）だけ（SpriteHook。STAT を見て1バイトずつ）
DEF BOXK   EQU $DE9A     ; 出している字の数（0＝出さない）。SpriteHook が決め、VBlank の BoxApply が見る
DEF BOXR   EQU $DE9B     ; 矢印の行の数（0〜2）
DEF BOXSTG EQU $DE9F     ; STAT 割り込みの段（0＝字の行の終わりを待つ 1＝矢印の行の終わりを待つ）
DEF BOXON  EQU $DEEB     ; 1＝LYC を書きかえている（出さなくなったら 127 に戻す）
DEF SWOK   EQU $DEEC     ; 担当FL：画面の切り替え（06:66E5、FFB6=$80）の間も出す用意。bit0＝帯を 行1+R・2+R に書かせた bit1＝書き終えた
                         ;   bit4-5＝そのときの矢印の行の数 R（切り替えの間は BOXR をこれに止める）。0＝用意なし（切り替えの間は前と同じく出さない）
DEF FLSTEADY EQU $DE9E   ; 「N/M」を出してよい状態が続いたフレームの数（0〜4、5＝出している。その場かぎり）
DEF FONT0  EQU $F0       ; 数字 0 のタイル（バンク0、8F00）
DEF FONTSL EQU $E5       ; ／ のタイル（バンク0、8E50）

; VBlank の中（00:0098 から。00:1602 が WY・WX を書いたあと）
; 担当FL：00:0370 と 00:0373 を入れかえて、パレットを送る 00:161F より前に呼ぶ（カラーで パレットが変わるフレーム（動く床の階など）は
;   161F が 20 行目ごろまでかかり、そのあとの BoxApply では「遅れた」として出さず、8フレームに1回 消えていた）
VBlankHook:
    call BusyHide        ; 階の切り替え（暗転・明転・落ちる動き）が始まったら、その VBlank で丸ごと消す
    call BoxApply
    jp ArrowTile         ; 担当AR：階段の方向の矢印のタイルを、向きが変わったときだけ書き直す

; 担当FL：処理落ちのフレーム（前のフレームの処理が VBlank までに終わらず、元のゲームは 00:041C で LCDC と音だけ行う）。
;   前は ここで BoxApply が動かず、StatBox の最後の WX=WY=$FF のままで「N/M」と矢印が消えていた（歩き出す・階段を下りる・
;   Bダッシュなど、マップを読む重いフレームで 1〜3 コマずつ＝激しい点滅）。00:041C の call $1613 → ld hl,$6C05 / rst $10
;   ここでは元の 00:1613 と、BusyHide と同じ決まりを読むだけ（フィールドの処理の途中なので 書きかえない）で BoxApply。
;   そのあと元と同じく音（00:3842、C8B9≠0＝ふつうのフレームが音の途中なら しない）。元はこの音を di のまま行っていて 18 行目ごろまで
;   かかり、7 行目で窓を切る STAT 割り込みが来ず 窓が下まで出たので、ふつうのフレーム（00:0396-039E）と同じく C8B9 を立てて ei で行う
;   （音の途中に また処理落ちの VBlank が来ても、C8B9 を見て音はしない）
LagHook:
.w  ldh a, [$FF41]       ; 元の 00:1613：モード2・3 の間は待って LCDC = C8A1
    bit 1, a
    jr nz, .w
    ld a, [$C8A1]
    ldh [$FF40], a
    call .box
    ld a, [$C8B9]
    or a
    ret nz
    ld hl, $C8B9
    inc [hl]
    ei
    call $3842
    di
    xor a
    ld [$C8B9], a
    ret
.box
    ld a, [$C850]        ; 暗転・明転の途中
    or a
    jr nz, BoxApply.off
    ld a, [$C8EB]        ; 動けない場面
    and $FB
    jr nz, BoxApply.off
BoxApply:                ; 担当SN：ウィンドウの「N/M」と矢印
    ld a, [$C892]
    cp 1                 ; ふだんのフィールド（127 行目でスプライトを消す）でなければ触らない
    ret nz
    ld c, 1              ; BOXON＝1 ふだん
    ldh a, [$FFB6]
    inc a                ; 元のゲームがウィンドウを使っている（画面の切り替え中など）
    jr z, .go
    cp $81               ; 担当FL：画面の切り替え（FFB6=$80、下の帯をウィンドウの 128 行目から）で、SwPre が帯を 行1+R に書かせたなら
    jr nz, .off          ;   BOXON＝2：上の「N/M」・矢印を出し、127 行目で WX を戻して 下の帯（行1+R・2+R に書かせたもの）も出す
    ld a, [SWOK]
    and 1
    jr z, .off
    inc c
.go
    ld a, [BOXK]
    or a
    jr z, .off
    ld b, a
    ld a, 7 + 160
.x  sub 8
    dec b
    jr nz, .x
    ld b, a              ; B = WX：右につめる
    ldh a, [$FF41]       ; 担当SN：VBlank の処理が遅れて 次の画面を描き始めていたら この画面は出さない
    and 3                ;   （LYC=6 を書いても もう過ぎていて STAT が来ず、ウィンドウが右の列の下まで出たままになった）
    dec a                ; 担当FL：前は LY が 144〜152 かで見ていたが、画面の切り替えで BG を送る間は 00:1602 が 152 行目、
    jr nz, .off          ;   ここが 153 行目（LY は 0 と読める）になり 毎フレーム出せなかった → STAT のモードが 1（VBlank）かで見る
    ld a, b
    ldh [$FF4B], a
    xor a
    ldh [$FF4A], a       ; WY = 0
    ld [BOXSTG], a
    ld a, 5
    ldh [$FF45], a       ; LYC = 5（7 行目の HBlank を待つ。担当FL：前は 6。ほかの処理の di で割り込みが 1 行ほど遅れても間に合うよう 2 行前から）
    ld a, c
    ld [BOXON], a
    ret
.off
    ldh a, [$FFB6]       ; 担当FL：画面の切り替えで 帯を 行1+R に書かせたのに出せないフレーム：行0 は「N/M」の字なので
    cp $80               ;   元のゲームの WY=128（行0 から）のままだと 帯の左に字が出る → このフレームは帯のウィンドウも出さない
    jr nz, .off2
    ld a, [SWOK]
    or a
    jr z, .off2
    ld a, $FF
    ldh [$FF4A], a
.off2
    ld a, [BOXON]
    or a
    ret z
    xor a
    ld [BOXON], a
    ld a, $7F
    ldh [$FF45], a       ; 元の LYC
    ldh a, [$FFB6]       ; 担当FL：元のゲームの WY・WX に戻す（処理落ちのフレームは 00:1602 が動かないので、StatBox の $FF のままだった）
    cp $80
    jr nz, .wy
    ld a, [SWOK]
    or a
    ret nz               ; （上と同じ：帯を 行1+R に書かせているときは戻さない）
    ldh a, [$FFB6]
.wy ldh [$FF4A], a
    ldh a, [$FFB5]
    ldh [$FF4B], a
    ret

; 担当SN：STAT 割り込み（C892=1 で LY<127 のとき、00:00BE から）。A・HL・BC は壊してよい（00:32B9 が積んでいる）
StatBox:
    ld a, [BOXSTG]
    or a
    jr nz, .s1x
    ld b, 7              ; 字の行（0〜7 行目）の終わり
    call .wait
    ld a, [BOXR]
    or a
    jr z, .end
    ld a, 7 + 152
    ldh [$FF4B], a       ; 矢印の列（x=152〜159）
    ld a, [BOXR]
    add a
    add a
    add a
    add 5                ; 矢印1つ＝13、2つ＝21（担当FL：前は 14・22。最後の行の 2 行前から待つ）
    ldh [$FF45], a
    ld a, 1
    ld [BOXSTG], a
    ret
.s1x
    cp 3
    jr z, .s3
.s1
    ld a, [BOXR]
    add a
    add a
    add a
    add 7                ; 矢印の最後の行（15 か 23）
    ld b, a
    call .wait
.end
    ld a, $FF
    ldh [$FF4B], a       ; ウィンドウを画面の外へ
    ldh [$FF4A], a       ; WY も（次の VBlank の処理が遅れたとき、00:1602 が WX=7 を書いたところから ウィンドウが出ないように）
    ld a, [BOXON]
    cp 2
    jr z, .sw
    ld a, $7F
    ldh [$FF45], a       ; 元の LYC（127 行目でスプライトを消す）
    ld a, 2
    ld [BOXSTG], a
    ret
.sw                      ; 担当FL：画面の切り替えの間は 125 行目でもう一度来て、127 行目の HBlank で 下の帯を出し、スプライトを消す
    ld a, 125
    ldh [$FF45], a
    ld a, 3
    ld [BOXSTG], a
    ret
.s3                      ; 担当FL：ウィンドウの行の数え（窓を描いた行の数）は 8+8R なので、128 行目からは 9C00 の 行1+R・2+R（SwPre で書かせた帯）が出る
    ld b, 127
    call .wait
    ld a, [SWOK]
    and 2
    jr z, .s3x           ; 帯をまだ書き終えていない：このフレームは帯を出さない（BG の帯のまま）
    ldh a, [$FFB5]
    ldh [$FF4B], a       ; WX（元のゲームの 7）
.s3x
    ldh a, [$FF40]       ; 元の 00:32C9（LYC=127 で スプライトを消す）の代わり
    res 1, a
    ldh [$FF40], a
    ld a, 2
    ld [BOXSTG], a
    ret
.wait                    ; LY が B 以上になり、HBlank（モード0）になるまで待つ（遅れて来たときも固まらない）
    ldh a, [$FF40]       ; 画面が止まっている（LCDC bit7=0：戦闘の前などで元のゲームが止める。LY は 0 のまま）なら待たない
    rlca
    ret nc
    ldh a, [$FF44]
    cp b
    jr c, .wait
.w2 ldh a, [$FF41]
    and 3
    jr nz, .w2
    ret

; 毎フレームのフィールドの処理（00:043A call $17F7 → 00:00A0）のあとに呼ばれる
SpriteHook:
    ld a, [$C88A]
    cp 1
    jp nz, .hide         ; フィールド以外（メニューなど）では消す
    call RemTick         ; 37 ぬしと再戦
    call GateTick        ; 26・55
    ld a, [$C969]
    cp 1
    jp nz, .hide         ; 扉の外
    ld a, [$C8EB]
    and $FB              ; bit2（画面の端で自動で歩く）以外が立っていたら消す：bit0・1＝窓・会話、bit6＝戦闘への切り替わり、ほか＝動けない場面
    jp nz, .hide
    ld a, [$C850]        ; 暗転・明転の途中（C850≠0）は出さない。明るくなりきってから丸ごと出す
    or a
    jp nz, .hide
    ldh a, [$FFB6]       ; 担当SN：元のゲームがウィンドウを使っている間（画面の切り替え）は出さない
    inc a
    jr z, .nosw
    cp $81               ; 担当FL：画面の切り替え（FFB6=$80）でも、始めに SwPre が帯を 行1+R に書かせたなら出しつづける
    jp nz, .hide
    ld a, [SWOK]
    and 1
    jp z, .hide
    ld a, [FLSTEADY]
    cp 5
    jp nz, .hide
    jr .sw2
.nosw
    ld a, [SWOK]         ; 担当FL：切り替えが終わった：帯を書かせた 行1・2 の列0 に矢印を書き直す（字もいっしょに）
    or a
    jr z, .sw2
    xor a
    ld [SWOK], a
    ld a, [FLSTEADY]
    cp 5
    call z, BoxCells
.sw2
    call ArrowPrep       ; 担当AR：階段の方向（せってい オンなら ARWANT・ARSTATE を決める）
    ld hl, FLSTEADY      ; 出してよい状態が 4 フレーム続いてから出す（階に着いた直後に窓が開くときなど、
    ld a, [hl]           ; 1 フレームだけ出てすぐ消える ちらつきを防ぐ）
    cp 4
    jr nc, .steady
    inc [hl]
    jp .hide2
.steady
    jr nz, .disp
    inc [hl]             ; 5＝出している
    call BoxCells        ; 出し始め：9C00 に字と矢印を書く
.disp
    call FloorNM         ; B,C = いまの階 N の十・一の位、D,E = 全部の階 M の十・一の位
    ld a, 3
    inc b
    dec b
    jr z, .k1
    inc a
.k1 inc d
    dec d
    jr z, .k2
    inc a
.k2 ld [BOXK], a
    jp ArrowRows         ; BOXR を決める
.hide                    ; 消す
    xor a
    ld [FLSTEADY], a
    ld [SWOK], a         ; 担当FL
    ld [ARSTATE], a      ; 担当AR：矢印も消し、次に出すときはタイルを書き直す
    dec a
    ld [ARHAVE], a
    ld [ARWANT], a       ; 担当MA：向きも計算し直す・宝の矢印も
    ld [TRHAVE], a
    ld [TRWANT], a
.hide2
    xor a
    ld [BOXK], a
    ld [BOXR], a
    ret

; 担当SN：9C00（ウィンドウの地図）の 行0 に「N/M」、行1・2 の列0 に矢印のタイルを書く（カラーは属性のバンクの印も消す）。
; フィールドの処理の中なので、1バイトずつ STAT を見て書く
BoxCells:
    call FloorNM
    ld hl, $9C00
    ld a, b
    or a
    jr z, .n1
    add FONT0
    call .put
.n1 ld a, c
    add FONT0
    call .put
    ld a, FONTSL
    call .put
    ld a, d
    or a
    jr z, .m1
    add FONT0
    call .put
.m1 ld a, e
    add FONT0
    call .put
    ld a, [ARMODE]       ; 行1：かいだん（たから だけのときは たから）、行2：たから
    ld b, ART_G
    bit 0, a
    jr nz, .a1
    ld b, TRT_G
.a1 ld hl, $9C20
    ld a, b
    call .put
    ld hl, $9C40
    ld a, TRT_G
.put                     ; HL に タイル A、HL を1つ進める。カラーの属性は元のゲームの値（0 か 7）のままにし、バンク1 の印（bit3）だけ消す
                         ; （v1.10.2 は矢印の所に バンク1 の属性 $0F を書いていて、SELECT の地図・画面の切り替えで下の帯の左下が化けた）。
    di                   ; 担当SN：1マスずつ di の間に「STAT を見る→書く」をする（その間に割り込みが入って画面を描く最中に戻ると、
    ld b, a              ;   書いたつもりのタイルが書かれず、前の字・下の帯の字が残るため）。属性を書く間は VBK=1
    ld a, [$C81D]
    or a
    jr z, .pg
    xor a
    ldh [$FF4F], a       ; VBK=0（念のため）
.pg ld a, b
    call .v
    ld a, [$C81D]
    or a
    jr z, .pe
    dec hl
    ld a, 1
    ldh [$FF4F], a
.ar ldh a, [$FF41]
    and 2
    jr nz, .ar           ; モード2・3 の間は待つ
    ld a, [hl]
    and $F7              ; バンク1 → バンク0（パレットなどはそのまま）
    call .v
    xor a
    ldh [$FF4F], a
.pe ei
    ret
.v  push af
.vw ldh a, [$FF41]
    and 2
    jr nz, .vw           ; モード2・3 の間は待つ
    pop af
    ld [hl+], a
    ret

; 担当SN：BOXR（矢印の行の数）を決める。矢印のタイルが書けていないものは出さない
ArrowRows:
    ld a, [SWOK]         ; 担当FL：画面の切り替えの間は 帯を書かせた行とぶつからないよう、始めの行の数のまま
    or a
    jr z, .ns
    swap a
    and 3
    ld [BOXR], a
    ret
.ns
    ld b, 0
    ld a, [ARSTATE]
    cp 1
    jr nz, .set
    ld a, [ARMODE]
    ld c, a
    bit 0, c
    jr z, .tonly
    ld a, [ARHAVE]       ; 行1＝かいだん
    cp 9
    jr nc, .set
    inc b
    bit 1, c
    jr z, .set
    ld a, [TRHAVE]       ; どちらも：行2＝たから
    cp 9
    jr nc, .set
    inc b
    jr .set
.tonly
    bit 1, c
    jr z, .set
    ld a, [TRHAVE]       ; たから だけ：行1＝たから
    cp 9
    jr nc, .set
    inc b
.set
    ld a, b
    ld [BOXR], a
    ret

;------------------------------------------------------------------------------------------------
; 担当FL：画面の切り替え（06:66E5：FFB6=$80 にして 下の帯（C1C0・C1E0 の 20字×2行）を 06:671F で 9C00 の 行0・1 に書き、
;   ウィンドウの 128 行目から出す。帯の下の BG がずれていく間）も「N/M」と矢印を出す。前は切り替えの間（約22フレーム＋
;   出し直しの4フレーム）消えていた。
;   ウィンドウは1フレームに1回しか始まらないので、上の「N/M」（行0）と矢印（行1〜R の列0）を描いたあと、窓の行の数え（描いた行の数）は
;   8+8R になる。そこで 出しているときは 帯を 9C00 の 行0 ではなく 行1+R に書かせ（SwPre）、StatBox が 127 行目で WX を戻すと
;   128 行目から 帯が出る（元のゲームの WY=128 と同じ所・同じ絵）。行0 の字・行1〜R の矢印は書きかえられない。
;   06:66E9 ld hl,$9C00 / call $671F → jp 06:7FF0：rst 6C:07 SwPre（DE＝書く所）/ ld h,d / ld l,e / call $671F / rst 6C:06 SwDone / ret
SwPre:                   ; DE＝帯を書く所。出していなければ 元の 9C00（SWOK=0＝切り替えの間は前と同じく出さない）
    xor a
    ld [SWOK], a
    ld de, $9C00
    ld a, [$C969]
    cp 1
    ret nz               ; 扉の外
    ld a, [FLSTEADY]
    cp 5
    ret nz               ; いま出していない
    ld a, [BOXK]
    or a
    ret z
    ld a, [$C892]
    cp 1
    ret nz
    ld a, [BOXR]
    and 3
    ld b, a
    swap a
    or 1
    ld [SWOK], a
    ld a, b
    inc a
    swap a
    add a                ; (1+R)×32
    ld e, a
    ld d, $9C
    ret
SwDone:                  ; 帯を書き終えた
    ld a, [SWOK]
    or a
    ret z
    or 2
    ld [SWOK], a
    ret

; VBlank ごと：暗転・明転の途中（C850≠0）か、動けない場面（C8EB の bit2 以外）なら、自分の「N/M」を消す。
; 階の切り替えでは毎フレームのフィールドの処理（SpriteHook）が止まるので、ここで消さないと落ちる動きの間に残っていた
BusyHide:
    ld a, [$C850]
    or a
    jp nz, SpriteHook.hide
    ld a, [$C8EB]
    and $FB
    ret z
    jp SpriteHook.hide

; 担当GT：B,C = いまの階（C939+1）の十・一の位、D,E = 全部の階（C93A-1。元の SELECT の「FIELD n/m」の m と同じ）の十・一の位
FloorNM:
    ld a, [$C93A]
    dec a
    jr nz, .m
    inc a
.m  cp 100
    jr c, .m2
    ld a, 99
.m2 call .div
    ld d, b
    ld e, c
    ld a, [$C939]
    inc a
    cp 100
    jr c, .div
    ld a, 99
.div
    ld b, 0
.t  cp 10
    jr c, .o
    sub 10
    inc b
    jr .t
.o  ld c, a
    ret
; ======================================================================
; 担当AR：扉の中で、次の階段（おとしあな）の方向を「N/M」の下に矢印1つで出す
; （せってい「かいだんの ほうこう」＝ SRAM BFF6 bit3、1=する。はじめは しない）。
; 向きは元のゲームの ももんじゃのしっぽ（03:6CCF）と同じ計算（0＝階段の上 1← 2→ 3↑ 4↖ 5↗ 6↓ 7↙ 8↘）。
; 担当SN：矢印も「N/M」と同じウィンドウ（9C00 の 行1 の列0、x=152〜159・y=8〜15）に出す（前はスプライト 35 番で、1行10個の決まりで消えることがあった）。
; タイル：カラー・白黒GB・SGB とも バンク0 の BG タイル 7F（97F0。9400-97FF は扉の中のフィールドでは
;   地図にも窓にも使われていない所）。窓・戦闘のあとは ARHAVE=FF にして書き直す。
DEF ARWANT  EQU $DE8B    ; 出したい矢印（0〜8、FF＝まだ。担当MA：ArrowPrep がマスの中心で計算する）
DEF ARHAVE  EQU $DE8C    ; タイルに書いてある矢印（FF＝まだ）
DEF ARSTATE EQU $DE8D    ; 1＝出す（せってい オン・扉の中で動ける場面）。その場かぎり
DEF ART_G   EQU $7F      ; タイル（カラー・白黒GB・SGB とも バンク0 の BG タイル 7F＝97F0）
; 担当MA：せってい「かいだん・たからの ほうこう」（しない／かいだん／たから／どちらも。BFF6 bit3＝かいだん、BFF5 bit4＝たから）。
;   たから＝その階に残っている宝箱（D793 の表、[0] bit7＝開けた）のうち いちばん近いものの方向（たからのちず 6B:4040 と同じ決め方）。
;   絵は階段と同じ矢印の 白黒を逆にしたもの（黒地に白い矢印）。宝箱が残っていなければ出さない。
;   1つ目の場所（ウィンドウの行1・y=8〜15）：かいだん（たから だけのときは たから）。どちらも のときは たから を 行2（y=16〜23）に。
DEF ARMODE  EQU $DECF    ; bit0 かいだん・bit1 たから（ArrowPrep が せってい から作る。その場かぎり）
DEF TRHAVE  EQU $DECE    ; たからの矢印のタイルに書いてある向き（0〜8。$80＝宝箱がない、FF＝まだ）
DEF TRWANT  EQU $DE99    ; 出したい たからの向き（0〜8、$80 なし、FF まだ）。ArrowPrep（毎フレームのフィールドの処理）がマスの中心で計算し、
                         ; VBlank の ArrowTile はタイルを書くだけ（VBlank の中で計算すると時間が足りず、右上の「N/M」の上の行が欠けた）。
                         ; まんたん の FL と同じ所（まんたんはメニューの中だけで、ここは扉の中のフィールドだけ）
DEF TRT_G   EQU $7D      ; タイル（同じく バンク0 の BG タイル 7D＝97D0）

; SpriteHook から（扉の中のフィールドで動ける場面のとき毎フレーム）：出すかどうか（ARSTATE）を決める
ArrowPrep:
    ld hl, $BFF6
    call $24BD
    and $08              ; bit3 かいだん → ARMODE bit0
    rrca
    rrca
    rrca
    ld c, a
    push bc
    ld hl, $BFF5         ; 担当MA：bit4 たから → ARMODE bit1
    call $24BD
    pop bc
    bit 4, a
    jr z, .t0
    set 1, c
.t0
    ld a, c
    ld [ARMODE], a
    or a
    jr z, .no
    ld a, 1
    ld [ARSTATE], a
    ; 担当MA：向き（かいだん ARWANT・たから TRWANT）は マスの中心に立ったとき（と まだ計算していないとき）だけ計算する。
    ; 歩く途中（マスの中心でない）は計算しない（ももんじゃのしっぽ は立ち止まって使うもので、途中の位置では ↖↑↖↑ のように
    ; 細かく変わってちらつくため）。前は VBlank（ArrowTile）で計算していた
    ld e, 0              ; E = 1 ならマスの中心
    ldh a, [$FF92]
    and 15
    cp 8
    jr nz, .nc
    ldh a, [$FF95]
    and 15
    cp 8
    jr nz, .nc
    inc e
.nc
    ld a, [ARMODE]
    bit 0, a
    jr z, .tr
    ld a, [ARWANT]
    cp $FF
    jr z, .sc
    ld a, e
    or a
    jr z, .tr
.sc
    push de
    call StairDir
    pop de
    ld [ARWANT], a
.tr
    ld a, [ARMODE]
    bit 1, a
    ret z
    ld a, [TRWANT]
    cp $FF
    jr z, .tc
    ld a, e
    or a
    ret z
.tc
    call TreasureDir
    ld [TRWANT], a
    ret
.no
    xor a
    ld [ARSTATE], a
    dec a
    ld [ARHAVE], a
    ld [ARWANT], a
    ld [TRHAVE], a
    ld [TRWANT], a
    ret

; VBlank ごと：扉の中のフィールドで動ける場面のとき、ARWANT（かいだん）・TRWANT（たから）が ARHAVE・TRHAVE と違えば
; タイルを書き直す（16バイト。1バイトずつ STAT を見て、画面を描いている最中（モード2・3）には書かない）。
; 担当MA：向きの計算は ArrowPrep（毎フレームのフィールドの処理）に移した（VBlank の中で計算すると時間が足りなかった）
ArrowTile:
    ld a, [$C88A]
    cp 1
    jp nz, .inval
    ld a, [$C969]
    cp 1
    jp nz, .inval
    ld a, [$C850]
    or a
    ret nz
    ld a, [$C8EB]
    and $FB
    ret nz
    ld a, [ARSTATE]
    cp 1
    ret nz
    ldh a, [$FF41]       ; 担当FL：VBlank の処理が遅れて 次の画面の始め（LY=153・0〜）になっていたら このフレームは書かない（次の VBlank で書く）。
    and 3                ;   画面の切り替えで BG を送るフレームは ここが 153 行目になり、タイルを HBlank ごとに書くうち 6 行目を過ぎて
    dec a                ;   （VBlank の中は di）、7 行目で窓を切る STAT 割り込みが遅れ、「N/M」の下に窓が 2〜3 行はみ出した
    ret nz
    ldh a, [$FF44]
    cp 152
    ret nc
    ld a, [ARMODE]       ; 担当SN：前は 担当M・FL が「N/M」のタイルを書かないフレームだけ書いていたが、「N/M」はタイルを書かなくなったので毎フレーム
    bit 0, a
    jr z, .tr
    ld a, [ARWANT]       ; かいだん
    cp 9
    jr nc, .tr
    ld b, a
    ld a, [ARHAVE]
    cp b
    jr z, .tr
    ld a, b
    ld [ARHAVE], a
    call .pic
    ld b, 0
    ld hl, $9000 + ART_G * 16   ; 担当SN：カラーも白黒も バンク0 の BG タイル（9000 からの番号）
    jr .bank0
.tr
    ld a, [ARMODE]       ; 担当MA：たから
    bit 1, a
    ret z
    ld a, [TRWANT]
    cp $FF
    ret z
    ld b, a
    ld a, [TRHAVE]
    cp b
    ret z
    ld a, b
    ld [TRHAVE], a
    cp 9
    ret nc               ; 宝箱がない（$80）：書かない（ArrowRows が出さない）
    call .pic
    ld b, $FF            ; 白黒を逆に（黒地に白い矢印）
    ld hl, $9000 + TRT_G * 16
.bank0                   ; カラーでは VBK を 0 にして書き、元に戻す
    ld a, [$C81D]
    or a
    jr z, .copy
    ldh a, [$FF4F]
    push af
    xor a
    ldh [$FF4F], a
    call .copy
    pop af
    ldh [$FF4F], a
    ret
.copy                    ; DE の絵（16バイト）を HL へ。奇数のバイト（上の位）は B と xor
    ld c, 16
.g  ldh a, [$FF41]
    and 2
    jr nz, .g            ; モード2・3 の間は待つ
    ld a, [de]
    bit 0, c             ; C が奇数＝2バイト目
    jr z, .w
    xor b
.w  ld [hl+], a
    inc de
    dec c
    jr nz, .g
    ret
.pic                     ; A = 向き → DE = 絵
    swap a               ; ×16（0〜8 なので収まる）
    ld l, a
    ld h, 0
    ld de, ArPics
    add hl, de
    ld d, h
    ld e, l
    ret
.inval
    ld a, $FF
    ld [ARHAVE], a
    ld [ARWANT], a
    ld [TRHAVE], a
    ld [TRWANT], a
    ret

; 担当MA：A = いちばん近い 残っている宝箱の方向（0〜8、たからのちず 6B:4040 と同じ決め方）。なければ $80。B・C・D・E・H・L は壊れる（ArrowPrep から。VBlank では呼ばない）
TreasureDir:
    ldh a, [$FF92]       ; D = 主人公のマスの x、E = y
    ld b, a
    ldh a, [$FF93]
    swap a
    and $F0
    ld c, a
    ld a, b
    swap a
    and $0F
    or c
    ld d, a
    ldh a, [$FF95]
    ld b, a
    ldh a, [$FF96]
    swap a
    and $F0
    ld c, a
    ld a, b
    swap a
    and $0F
    or c
    ld e, a
    ld hl, $D793         ; 扉の宝箱の表（4バイトずつ、FF で終わり。[0] bit7＝開けた、[2] x、[3] y）
    ld b, $FF            ; いちばん近い距離
    ld c, 0              ; その場所の下の位（L）
.l
    ld a, [hl]
    cp $FF
    jr z, .end
    bit 7, a
    jr nz, .nx
    push hl
    inc hl
    inc hl
    ld a, [hl+]
    sub d
    call .abs
    push af
    ld a, [hl]
    sub e
    call .abs
    ld h, a
    pop af
    cp h
    jr nc, .mx
    ld a, h
.mx
    pop hl
    cp b
    jr nc, .nx
    ld b, a
    ld c, l
.nx
    inc hl
    inc hl
    inc hl
    inc hl
    jr .l
.end
    ld a, b
    cp $FF
    ld a, $80
    ret z
    ld l, c
    ld h, $D7
    ld a, c
    cp $93
    jr nc, .hh
    inc h                ; 表が D800 をこえた所
.hh
    inc hl
    inc hl
    ld a, [hl+]
    sub d
    ld b, a              ; dx（符号つき）
    ld a, [hl]
    sub e
    ld c, a              ; dy
    ld a, b
    call .abs
    ld h, a              ; |dx|
    ld a, c
    call .abs
    ld l, a              ; |dy|
    ld e, 0
    ld a, b              ; よこ：dx≠0 かつ |dx|×2 ≧ |dy|
    or a
    jr z, .noh
    ld a, h
    add a, a
    cp l
    jr c, .noh
    ld e, 1
    bit 7, b
    jr nz, .noh
    ld e, 2
.noh
    ld a, c              ; たて：dy≠0 かつ |dy|×2 ≧ |dx|
    or a
    jr z, .nov
    ld a, l
    add a, a
    cp h
    jr c, .nov
    ld a, 3
    bit 7, c
    jr nz, .up
    ld a, 6
.up
    add a, e
    ld e, a
.nov
    ld a, e
    ret
.abs
    bit 7, a
    ret z
    cpl
    inc a
    ret

; A = 階段の方向（元の 03:6CCF〜6DA9 と同じ計算。0〜8）。B・C・D・E・H・L は壊れる
StairDir:
    ldh a, [$FF95]       ; HL = |主人公の y（マス）- 階段の y（マス）|
    and $F0
    ld l, a
    ldh a, [$FF96]
    ld h, a
    ld a, [$C966]
    and $F0
    ld e, a
    ld a, [$C967]
    ld d, a
    ld a, l
    sub e
    ld l, a
    ld a, h
    sbc d
    ld h, a
    jr nc, .y1
    ld a, l
    cpl
    add 1
    ld l, a
    ld a, h
    cpl
    adc 0
    ld h, a
.y1
    ldh a, [$FF92]       ; DE = |主人公の x（マス）- 階段の x（マス）|
    and $F0
    ld e, a
    ldh a, [$FF93]
    ld d, a
    ld a, [$C964]
    and $F0
    ld c, a
    ld a, [$C965]
    ld b, a
    ld a, e
    sub c
    ld e, a
    ld a, d
    sbc b
    ld d, a
    jr nc, .x1
    ld a, e
    cpl
    add 1
    ld e, a
    ld a, d
    cpl
    adc 0
    ld d, a
.x1
    ; たての向き B（0 なし／3 上／6 下）。y が 2マス差で x が 5マス以上、1マス差で 3マス以上なら たては見ない
    ld a, h
    or d
    jr nz, .vcalc
    ld a, l
    cp $20
    jr nz, .v10
    ld a, e
    cp $50
    jr c, .vcalc
    ld b, 0
    jr .vdone
.v10
    cp $10
    jr nz, .vcalc
    ld a, e
    cp $30
    jr c, .vcalc
    ld b, 0
    jr .vdone
.vcalc
    push hl
    push de
    ldh a, [$FF95]
    ld l, a
    ldh a, [$FF96]
    ld h, a
    ld a, [$C966]
    ld e, a
    ld a, [$C967]
    ld d, a
    ld a, l
    sub e
    ld l, a
    ld a, h
    sbc d
    ld h, a
    ld b, 6
    jr c, .vv
    or l
    ld b, 3
    jr nz, .vv
    ld b, 0
.vv
    pop de
    pop hl
.vdone
    ; よこの向き C（0 なし／1 左／2 右）
    ld a, h
    or d
    jr nz, .hcalc
    ld a, e
    cp $20
    jr nz, .h10
    ld a, l
    cp $50
    jr c, .hcalc
    ld c, 0
    jr .hdone
.h10
    cp $10
    jr nz, .hcalc
    ld a, l
    cp $30
    jr c, .hcalc
    ld c, 0
    jr .hdone
.hcalc
    ldh a, [$FF92]
    ld l, a
    ldh a, [$FF93]
    ld h, a
    ld a, [$C964]
    ld e, a
    ld a, [$C965]
    ld d, a
    ld a, l
    sub e
    ld l, a
    ld a, h
    sbc d
    ld h, a
    ld c, 2
    jr c, .hdone
    or l
    ld c, 1
    jr nz, .hdone
    ld c, 0
.hdone
    ld a, b
    add c
    ret

ArPics:                ; 0 階段の上（◎）、1〜8 は ももんじゃのしっぽ・たからのちず と同じ矢印（フォント 4F の字）
    db $ff,$00,$ff,$3c,$ff,$42,$ff,$5a,$ff,$5a,$ff,$42,$ff,$3c,$ff,$00   ; ◎
    db $ff,$00,$ff,$10,$ff,$30,$ff,$7e,$ff,$fe,$ff,$7e,$ff,$30,$ff,$10   ; ←（AE）
    db $ff,$00,$ff,$10,$ff,$18,$ff,$fc,$ff,$fe,$ff,$fc,$ff,$18,$ff,$10   ; →（AF）
    db $ff,$00,$ff,$10,$ff,$38,$ff,$7c,$ff,$fe,$ff,$38,$ff,$38,$ff,$38   ; ↑（A9）
    db $ff,$00,$ff,$7c,$ff,$70,$ff,$78,$ff,$5c,$ff,$0e,$ff,$06,$ff,$00   ; ↖（B0）
    db $ff,$00,$ff,$3e,$ff,$0e,$ff,$1e,$ff,$3a,$ff,$70,$ff,$60,$ff,$00   ; ↗（B1）
    db $ff,$38,$ff,$38,$ff,$38,$ff,$fe,$ff,$7c,$ff,$38,$ff,$10,$ff,$00   ; ↓（AD）
    db $ff,$00,$ff,$06,$ff,$0e,$ff,$5c,$ff,$78,$ff,$70,$ff,$7c,$ff,$00   ; ↙（B2）
    db $ff,$00,$ff,$60,$ff,$70,$ff,$3a,$ff,$1e,$ff,$0e,$ff,$3e,$ff,$00   ; ↘（B3）

; 担当SN：「N/M」の字の絵（Glyphs）は使わなくなった（元のゲームのフォントのタイル F0-F9・E5 をウィンドウに置く）

; ======================================================================
; 26 途中の階から入り直す ／ 55 扉の目安のレベル（担当M・引き継ぎ）
; 扉に入って1かいに着いたら、せってい「とびらの めやす」が する なら「このとびらの めやすは レベルNNくらい。」を出す（担当GT）。
;「前回」その扉で 2かい より深い階に たどり着いていれば（出方は問わない：キメラのつばさ・ぬしを倒す・全滅・ちゅうだん など）
;「NNかいから すすみますか？」と聞き（NN＝前回 行った いちばん深い階。ぬしの階も含む。担当GT→GT2）、
; 「はい」なら そのかいへ進む（04:6BA0 の台本の命令 FF58 と同じやり方で階を移る）。
; 記録：SRAM BFDC-BFEC（扉ごとの幅で詰める。下の Record・FPTAB）、BFED＝形のしるし。
; 文章は担当Bの仕組み（PEND=8/9 → 台本 8/9、メッセージ 0A07 = WRAM の MSGBUF）で出す。
DEF PEND    EQU $DEB8
DEF PENDK   EQU $DEBB
DEF GSTATE  EQU $DEE0    ; 0 まだ聞いていない 1 聞いている途中 2 すんだ
DEF GKEY    EQU $DEE1    ; GSTATE xor $5A（電源を入れた直後のゴミで動かないため）
DEF GLAST   EQU $DEE2    ; 最後に記録を見た階（FF＝なし）
DEF GQ      EQU $DEE3    ; 1 なら はい・いいえ つき
DEF GTGT    EQU $DEE4    ; 進む先の階（0始まり）
DEF MSGBUF  EQU $DC41    ; 戦闘だけで使う場所（フィールドでは 0）。使い終わったら 0 に戻す
DEF MSGLEN  EQU 128   ; 31 の一覧は長いので 128 バイト（DC41-DCC0）
DEF NAMEOFF EQU $6000   ; 31：モンスターの名前（B0_gate.py が書く。種類×2 の場所 → F0 終わりの名前）
DEF GATEFL  EQU $7000   ; 31：扉ごとの「階 → 出現表の番号」（[0]=階の数、[1..]=表の番号）への場所×32
DEF SPTAB   EQU $7800   ; 31：出現表ごとの種類5つ（FF＝なし）
DEF CPBASE  EQU $BFDC

SetState:                ; A = 新しい状態
    ld [GSTATE], a
    xor $5A
    ld [GKEY], a
    ret

GetState:                ; A = 状態（ゴミなら 0）
    ld a, [GKEY]
    xor $5A
    ld b, a
    ld a, [GSTATE]
    cp b
    jr nz, .bad
    cp 4
    ret c
.bad
    xor a
    ret

GateTick:
    ld a, [$C969]
    cp 1
    jr z, .in
    or a
    jr nz, .out
    ld a, [$C968]        ; 担当GT2：扉の中の特別な階（地図 50〜5C、C969=0。教会・店・まよいのもり など）も
    sub $50              ; 1つの階なので記録する。状態は戻さない（戻すと 31 の SELECT の一覧が出なくなっていた）
    cp $0D
    jp c, RecTick
.out
    ld a, $FF            ; 扉の外：次に入ったとき また聞く
    ld [GLAST], a
    xor a
    jp SetState
.in
    call RecTick
.st
    call GetState
    or a
    jp z, .ask
    cp 1
    jp z, .wait1
    cp 2
    jp z, .list          ; 2：すんだ（31 SELECT で この階の一覧）
    cp 3
    ret nz
    ; ---- 3：文章の窓が閉じるのを待つ
    ld a, [PEND]
    or a
    ret nz
    ld a, [$C8EB]
    and $13
    ret nz
    ld a, [$D8D7]
    or a
    ret nz
    ld a, 2
    call SetState
    call ClearBuf        ; 窓が閉じてから 0 に戻す
    ld a, [GQ]
    or a
    ret z
    ld a, [$C83C]
    or a
    ret nz               ; いいえ
    ld a, [GTGT]         ; 進む：C939 = 先の階 - 1（地図が変わるときに +1 される）
    dec a
    ld [$C939], a
    ld a, $01            ; 04:6BB9 と同じ
    ld [$C96C], a
    xor a
    ld [$C96D], a
    ld a, $80
    ld [$C96E], a
    ld hl, $C8EB
    set 5, [hl]
    xor a
    ld [$C905], a
    ret
.list                    ; ---- 31：SELECT の地図（元の「FIELD n/m」の画面）で A を押して閉じたら、この階で出会うモンスターの一覧
    ; 担当SL：前は「SELECT を押した」フレームならいつでも しるしを付けていたので、メニュー（つよさ・どうぐ など）や
    ; 会話の窓の中で押した SELECT も残り、窓を閉じたあとに一覧が勝手に出ていた。地図を閉じても いつも出ていた。
    ; いまは 地図（C8EB bit3、19:00）が キーを待つ状態 2 から A で閉じ始めた そのフレーム（C905=3）だけ しるしを付ける
    ; （地図は 19:4213 で START 以外のキーで閉じる。B・SELECT・十字キーで閉じたときは 元のとおり何も出さない）
    ld a, [$C8EB]
    bit 3, a
    jr z, .l2
    ld a, [$C905]
    cp 3
    jr nz, .l2
    ld a, [$C846]
    bit 0, a
    jr z, .l2
    ld a, $A5            ; 状態2 の間は GTGT を「地図で A を押した」しるしに使う
    ld [GTGT], a
.l2
    ld a, [GTGT]
    cp $A5
    ret nz
    ld a, [$C8EB]
    and $FB
    ret nz
    ld a, [PEND]
    or a
    ret nz
    ld a, [$D8D7]
    or a
    ret nz
    xor a
    ld [GTGT], a
    call BuildList
    ret z                ; この階には出ない（ぬしの階など）
    xor a
    ld [GQ], a
    ld a, 9              ; 文だけの台本
    ld [PEND], a
    xor $C3
    ld [PENDK], a
    ld a, 1
    jp SetState
.wait1                   ; ---- 1：文章の窓が開くのを待つ（開く前に文を消さないため）
    ld a, [$C8EB]
    and $03
    ret z
    ld a, 3
    jp SetState
.ask
    ld a, [$C939]
    or a
    jr z, .ask1          ; 1かいに着いたときだけ
    ; 担当SL：2かい以上で状態0（「ちゅうだん」から続けた直後など。WRAM は電源を入れると消える）のときは
    ; 聞かずに「すんだ」にする（前は 0 のままで、その扉では 地図の 31 の一覧が出せなかった）
    ld a, [$C850]
    or a
    ret nz
    ld a, [$C8EB]
    bit 5, a
    ret nz
    xor a
    ld [GTGT], a
    ld a, 2
    jp SetState
.ask1
    ld a, [$C8EB]
    and $FB
    ret nz
    ld a, [PEND]
    or a
    ret nz
    ld a, [$D8D7]
    or a
    ret nz
    call BuildMsg        ; GQ・GTGT と文章を作る
    push af              ; 担当GT2：聞く数字を作ったら、この扉の記録を 0 に戻して「今回 行った いちばん深い階」を数え直す
    ld a, [$C935]        ; （次に入ったときは「前回」の いちばん深い階を聞く。前は いままでで いちばん深い階のままだった）
    and $1F
    ld b, a
    ld c, 0
    call PutFP
    pop af
    jr nz, .show
    ld a, 2              ; 担当GT：出すものがない（めやす しない・行ったことのある階が1かいだけ）
    jp SetState
.show
    ld a, $FF
    ld [$C83C], a
    ld a, [GQ]
    or a
    ld a, 9
    jr z, .p
    ld a, 8
.p
    ld [PEND], a
    xor $C3
    ld [PENDK], a
    ld a, 1
    jp SetState

;  ---- 担当GT：26 一度行った階の記録（扉ごとに「前回 たどり着いた いちばん深い階」0始まり。0＝なし。担当GT2）
; SRAM BFDC-BFEC（17バイト）に扉ごとのビットの幅で詰めて置く（幅は扉の階の数から B0_gate.py が決め、
; 6C:7F40 の表 FPTAB に 扉×4バイト：[0]BFDC からのバイト [1]ずらし [2]マスク [3]いちばん深い値＝ぬしの階 C93A-2）。
; BFED = FPMAGICV（$C6）なら この形。$C5（担当GT の形：ぬしの階の1つ手前まで、表は 6C:5F00 FPTABO）や
; その前の形（4ビット×32、値 k ＝ k*5 の階）なら、はじめに写しかえる（FpFmt）
DEF FPTAB    EQU $7F40
DEF FPTABO   EQU $5F00
DEF FPMAGIC  EQU $BFED
DEF FPMAGICV EQU $C6
DEF FPMAGICO EQU $C5

; 担当GT2：いまの階 C939 が変わっていたら記録する。暗転・明転の途中（C850≠0）や地図の切り替えを待つ間（C8EB bit5）は
; 階の数が書きかえの途中のことがある（16:5B4E の途中・はいで進む前）ので、落ち着いてから記録する（GLAST もそれまで変えない）
RecTick:
    ld a, [$C850]
    or a
    ret nz
    ld a, [$C8EB]
    bit 5, a
    ret nz
    ld a, [$C939]
    ld b, a
    ld a, [GLAST]
    cp b
    ret z
    ld a, b
    ld [GLAST], a
    ; fallthrough
; B = 着いた階（0始まり）
Record:
    push bc
    call FpFmt
    pop bc
    ld a, [$C93A]
    cp 2
    ret c
    dec a
    ld c, a              ; C = ぬしの階 + 1
    ld a, b
    cp c
    ret nc               ; ぬしの部屋・扉の外へ出るときは記録しない（ぬしの階 C93A-2 までは記録する。担当GT2）
    or a
    ret z                ; 1かい は記録しない
    ld c, a
    ld a, [$C935]
    and $1F
    ld b, a
    push bc
    call GetFP
    pop bc
    cp c
    ret nc               ; 今回 もっと深い階まで行っている
    jp PutFP

; B = 扉 → HL = FPTAB + 扉×4（A・DE は壊れる）
FpEnt:
    ld de, FPTAB
; B = 扉、DE = 表 → HL = DE + 扉×4（A は壊れる）
FpEntD:
    ld a, b
    and $1F
    add a, a
    add a, a
    ld l, a
    ld h, 0
    add hl, de
    ret

; B = 扉 → A = 記録（B は壊さない。C・DE・HL は壊れる）
GetFP:
    ld de, FPTAB
; DE = 表（FPTAB か FPTABO）
GetFPD:
    call FpEntD
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld c, a              ; ずらし
    ld a, [hl]
    push af              ; マスク
    ld d, 0
    ld hl, CPBASE
    add hl, de
    ld a, $0A
    ld [$0000], a
    ld a, [hl+]
    ld e, a
    ld a, [hl]
    ld d, a
    xor a
    ld [$0000], a
    inc c
.s  dec c
    jr z, .d
    srl d
    rr e
    jr .s
.d  pop af
    and e
    ret

; B = 扉、C = 新しい記録（BC は壊さない。DE・HL は壊れる）
PutFP:
    push bc
    call FpEnt
    ld a, [hl+]
    ld e, a              ; E = バイトの位置
    ld a, [hl+]
    ld b, a              ; B = ずらし
    ld a, [hl]
    ld l, a
    ld h, 0              ; HL = マスク
    and c
    push de
    ld e, a
    ld d, 0              ; DE = 値
    inc b
.s  dec b
    jr z, .d
    sla e
    rl d
    add hl, hl
    jr .s
.d  ld b, d
    ld c, e              ; BC = 値 << ずらし
    pop de
    push hl              ; マスク << ずらし
    ld d, 0
    ld hl, CPBASE
    add hl, de
    pop de
    ld a, $0A
    ld [$0000], a
    ld a, e
    cpl
    and [hl]
    or c
    ld [hl+], a
    ld a, d
    cpl
    and [hl]
    or b
    ld [hl], a
    xor a
    ld [$0000], a
    pop bc
    ret

; 前の形なら 今の形へ写しかえる。レジスタはすべて壊れる。
; 扉32個の値を いったんスタックの32バイトに読み出し（$C5：FPTABO の詰め方 ／ それより前：4ビット×32 の k → k*5）、
; BFDC-BFEC を 0 にしてから FPTAB の詰め方で書き直す（ぬしの階より深い値は ぬしの階に）
FpFmt:
    ld hl, FPMAGIC
    call $24BD
    cp FPMAGICV
    ret z
    add sp, -32
    ld b, 0
    cp FPMAGICO
    jr nz, .nib
.d5 push bc
    ld de, FPTABO
    call GetFPD          ; A = 値（B は残る）
    ld c, a
    ld hl, sp + 2
    call .at
    ld [hl], c
    pop bc
    inc b
    ld a, b
    cp 32
    jr c, .d5
    jr .wr
.nib
    push bc
    ld a, b
    srl a
    ld e, a
    ld d, 0
    ld hl, CPBASE
    add hl, de
    ld a, $0A
    ld [$0000], a
    ld c, [hl]
    xor a
    ld [$0000], a
    ld a, c
    bit 0, b
    jr z, .lo
    swap a
.lo and $0F
    ld c, a
    add a, a
    add a, a
    add a, c             ; k*5
    ld c, a
    ld hl, sp + 2
    call .at
    ld [hl], c
    pop bc
    inc b
    ld a, b
    cp 32
    jr c, .nib
.wr
    ld hl, CPBASE
    ld c, 17
    ld a, $0A
    ld [$0000], a
    xor a
.cl ld [hl+], a
    dec c
    jr nz, .cl
    ld [$0000], a
    ld b, 0
.w  ld hl, sp + 0
    call .at
    ld c, [hl]
    push bc
    call FpEnt
    inc hl
    inc hl
    inc hl
    ld a, [hl]           ; いちばん深い値
    pop bc
    cp c
    jr nc, .ok
    ld c, a
.ok call PutFP
    inc b
    ld a, b
    cp 32
    jr c, .w
    add sp, 32
    ld a, $0A
    ld [$0000], a
    ld a, FPMAGICV
    ld [FPMAGIC], a
    xor a
    ld [$0000], a
    ret
.at                      ; HL += B（A は壊れる）
    ld a, l
    add a, b
    ld l, a
    ret nc
    inc h
    ret

; ---- 文章を作る（55 めやすのレベル＝せってい「とびらの めやす」SRAM BFF6 bit4 が する のときだけ、
; 26 途中の階から＝一度行った階が 2かい以上なら）。出すものがなければ Z
BuildMsg:
    call FpFmt
    xor a
    ld [GQ], a
    ld hl, $BFF6
    call $24BD
    ld hl, MSGBUF
    bit 4, a
    jr z, .nolv
    ld de, sMeyasu
    call Copy
    ld a, [$C935]
    and $1F
    ld e, a
    ld d, 0
    push hl
    ld hl, GateLv
    add hl, de
    ld e, [hl]
    ld hl, $6F02         ; 担当P：つよい扉なら そのめやすのレベルへ（E だけ渡る）
    rst $10
    ld a, e
    pop hl
    call Num
    ld de, sKurai
    call Copy
.nolv
    push hl
    ld a, [$C935]
    and $1F
    ld b, a
    call GetFP           ; A = 一度行った いちばん深い階
    pop hl
    or a
    jr z, .end
    ld c, a
    ld a, [$C93A]
    cp 2
    jr c, .end
    dec a
    ld b, a              ; ぬしの階 + 1
    ld a, c
    cp b
    jr nc, .end          ; 念のため（ぬしの階まで。担当GT2）
    ld [GTGT], a
    ld a, 1
    ld [GQ], a
    ld a, l
    cp LOW(MSGBUF)
    jr z, .nosep
    ld a, $FA            ; めやすの文のあと ▽ 改行
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
    ld a, $EF
    ld [hl+], a
    ld a, $EE
    ld [hl+], a
.nosep
    ld a, [GTGT]
    inc a
    call Num
    ld de, sSusumu
    call Copy
    ld a, $FF            ; 元の「…ですか？」と同じ FF F0 で はい・いいえ
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    or a                 ; NZ
    ret
.end
    ld a, l
    cp LOW(MSGBUF)
    ret z                ; なにも出さない
    ld a, $FA
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    or a                 ; NZ
    ret

Copy:                    ; DE の文字列（F0 まで）を HL へ
    ld a, [de]
    cp $F0
    ret z
    ld [hl+], a
    inc de
    jr Copy

Num:                     ; A を 1〜2けたで HL へ（0〜99）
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
    ld [hl+], a          ; 数字 0-9 は文字コード 00-09
.u  ld a, c
    ld [hl+], a
    ret

; ---- 31：一覧の文を MSGBUF に作る。出すものがなければ Z
BuildList:
    ld a, [$C935]
    and $1F
    add a, a
    ld e, a
    ld d, 0
    ld hl, GATEFL
    add hl, de
    ld a, [hl+]
    ld h, [hl]
    ld l, a              ; HL = [階の数, 表の番号…]
    ld a, [$C939]
    cp [hl]
    jr nc, .none
    inc a
    ld e, a
    ld d, 0
    add hl, de
    ld e, [hl]           ; E = 元の表の番号
    ld hl, $6F01         ; 担当P：つよい扉なら実際に使う表へ（E だけ渡る）
    rst $10
    ld l, e
    ld h, 0              ; HL = 表の番号
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de           ; ×5
    ld de, SPTAB
    add hl, de
    ld a, [hl]
    cp $FF
    jr z, .none
    push hl
    ld hl, MSGBUF
    ld de, sList
    call Copy
    pop de               ; DE = 種類の並び
    ld b, 1              ; 何行目か
    ld c, 5
.lp
    ld a, [de]
    cp $FF
    jr z, .fin
    push bc
    push de
    bit 0, b
    jr nz, .nl
    ld a, $FA            ; 2行ごとに ▽
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
.nl
    ld a, $EF
    ld [hl+], a
    ld a, $EE
    ld [hl+], a
    ld a, [de]
    push hl
    ld hl, $CA94         ; 図鑑に載っているか（00:2A4D、0 以外なら載っている）
    call $2A4D
    pop hl
    or a
    jr nz, .known
    ld de, sNazo
    jr .cp
.known
    pop de
    push de
    ld a, [de]
    push hl
    ld l, a
    ld h, 0
    add hl, hl
    ld de, NAMEOFF
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    pop hl
.cp
    call Copy
    pop de
    pop bc
    inc de
    inc b
    dec c
    jr nz, .lp
.fin
    ld a, $FA
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    or a                 ; NZ
    ret
.none
    xor a                ; Z
    ret

ClearBuf:
    ld hl, MSGBUF
    ld b, MSGLEN
    xor a
.c  ld [hl+], a
    dec b
    jr nz, .c
    ret

; このとびらの めやすは／レベル
sMeyasu: db $2D,$3D,$38,$3F,$8D,$4E,$3D,$90,$46,$48,$30,$3E,$EF,$EE,$88,$78,$8D,$87,$F0
; くらい。
sKurai:  db $90,$2B,$4E,$25,$8F,$F0
; このかいで であう まもの
sList:   db $2D,$3D,$29,$25,$37,$8D,$90,$37,$8D,$24,$26,$90,$43,$47,$3D,$F0
; ？？？？（図鑑にない）
sNazo:   db $98,$98,$98,$98,$F0
; かいから すすみますか？
sSusumu: db $29,$25,$29,$4E,$90,$30,$30,$44,$43,$30,$29,$98,$F0

; ======================================================================
; 37 ぬしと再戦（担当M）
; ぬしを倒したことのある扉で、いちばん下の階から ぬしの部屋（30〜4F）に着いたとき
; 「ぬしと もういちど たたかいますか？」と聞き、はい なら その部屋の ぬしと同じ戦闘を
; （台本を通さずに）始める。物語の旗・部屋の状態・ごほうびの台本は動かさない。
; 表 REMTAB（B0_gate.py が部屋の台本から作る）：扉ごと16バイト
;   +0/+1 部屋の状態の変数（0 = 再戦なし） +2 たおしたあとの値1 +3 その戦闘の数
;   +4 値2（FF なし） +5 その数 +6 部屋の地図 +8〜 戦闘3つ（番号の下位, 上位｜bit7=FF5A のぬし戦）
DEF REMTAB  EQU $7D00
DEF RSTATE  EQU $DEE5    ; 0 なし 1 聞く前 2 窓が開くのを待つ 3 閉じるのを待つ 4 戦う 5 戦闘のあと
DEF RKEY    EQU $DEE6    ; RSTATE xor $A6
DEF RPREV   EQU $DEE7    ; 前のフレームの C969
DEF RIDX    EQU $DEE8    ; いま何番目の戦闘か
DEF RN      EQU $DEE9    ; 戦う数
DEF RGATE   EQU $DEEA    ; 扉の番号

RSet:
    ld [RSTATE], a
    xor $A6
    ld [RKEY], a
    ret

RGet:
    ld a, [RKEY]
    xor $A6
    ld b, a
    ld a, [RSTATE]
    cp b
    jr nz, .bad
    cp 6
    ret c
.bad
    xor a
    ret

; HL = REMTAB + 扉×16
RemEnt:
    ld a, [RGATE]
    and $1F
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, REMTAB
    add hl, de
    ret

; 再戦できるか（NZ = できる。RN に戦闘の数）
RemCheck:
    ld a, [$C935]
    and $1F
    ld [RGATE], a
    call RemEnt
    ld a, [hl+]
    ld e, a
    ld a, [hl+]
    ld d, a
    or e
    ret z                ; この扉は再戦なし
    ld a, [de]           ; 部屋の状態
    ld b, a
    ld a, [hl+]          ; 値1
    cp b
    ld a, [hl+]          ; 数1
    jr z, .ok
    ld a, [hl+]          ; 値2
    cp b
    ld a, [hl+]          ; 数2
    jr z, .ok
    xor a
    ret
.ok
    ld [RN], a
    call RemEnt
    ld de, 6
    add hl, de
    ld a, [hl]           ; 部屋の地図
    ld b, a
    ld a, [$C968]
    cp b
    jr nz, .no
    ld a, [RN]
    or a
    ret
.no
    xor a
    ret

RemTick:
    ld a, [$C969]
    ld b, a
    ld a, [RPREV]
    ld c, a
    ld a, b
    ld [RPREV], a
    ld a, c
    cp 1
    jr nz, .st           ; 前のフレームは扉の中ではない
    ld a, b
    or a
    jr nz, .st           ; まだ扉の中
    call RemCheck        ; いま扉を出て ぬしの部屋に着いた
    jr z, .st
    ld a, 1
    call RSet
.st
    call RGet
    or a
    ret z
    cp 1
    jr z, .ask
    cp 2
    jr z, .open
    cp 3
    jr z, .close
    cp 4
    jp z, .fight
    ; ---- 5：戦闘が終わって フィールドに戻るのを待つ
    call Idle
    ret nz
    ld a, [RGATE]        ; 負けて お城へ戻されたら やめる
    call RemEnt
    ld de, 6
    add hl, de
    ld a, [$C968]
    cp [hl]
    jr nz, .stop
    ld a, [$C969]
    or a
    jr nz, .stop
    ld a, [RIDX]
    inc a
    ld [RIDX], a
    ld b, a
    ld a, [RN]
    cp b
    jr z, .stop
    jr c, .stop
    ld a, 4
    jp RSet
.stop
    xor a
    jp RSet
.ask                     ; ---- 1：部屋の台本などが終わってから聞く
    call Idle
    ret nz
    ld a, [$C969]
    or a
    jr nz, .stop
    ld hl, MSGBUF
    ld de, sRemQ
    call Copy
    ld a, $FF
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    ld a, $FF
    ld [$C83C], a
    ld a, 8              ; はい・いいえ つきの台本（担当B の ScGateQ：文 0A07 = MSGBUF）
    ld [PEND], a
    xor $C3
    ld [PENDK], a
    ld a, 2
    jp RSet
.open                    ; ---- 2：窓が開くのを待つ
    ld a, [$C8EB]
    and $03
    ret z
    ld a, 3
    jp RSet
.close                   ; ---- 3：窓が閉じるのを待つ
    call Idle
    ret nz
    call ClearBuf
    ld a, [$C83C]
    or a
    jr nz, .stop         ; いいえ
    xor a
    ld [RIDX], a
    ld a, 4
    jp RSet
.fight                   ; ---- 4：RIDX 番目の戦闘を始める（04:6D56 の台本の命令 FF5A と同じ）
    call Idle
    ret nz
    ld a, [RGATE]
    call RemEnt
    ld de, 8
    add hl, de
    ld a, [RIDX]
    add a, a
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hl+]
    ld [$DA03], a
    ld a, [hl]
    and $7F
    ld [$DA04], a
    ld a, [hl]
    rlca
    and 1
    add a, a
    inc a                ; FF5A のぬし戦なら 3、FF05 なら 1
    ld [$DA09], a
    xor a
    ld [$DA02], a
    ld [$C905], a
    ld hl, $C8EB
    set 6, [hl]
    ld a, 5
    jp RSet

; NZ = まだ動けない（窓・会話・台本・場面の切り替わりなど）
Idle:
    ld a, [$C88A]
    cp 1
    ret nz
    ld a, [$C8EB]
    and $FB
    ret nz
    ld a, [PEND]
    or a
    ret nz
    ld a, [$D8D7]
    or a
    ret

; ======================================================================
; 20 図鑑に出る扉（担当M）：E = 種類。MSGBUF（DC41＝MSG1。文章 6F4 がここを指す）に
; 「このまものが でる とびら」と扉の名前（1行に2つ、2行ごとに ▽）を作る。
; 表 DEXGATES（種類×4バイト、扉0〜31 のビット）と GNAMES（扉の名前の場所×32）は B0_gate.py が書く。
DEF DEXGATES EQU $7300
DEF GNAMES   EQU $7680
DexWhere:
    ld l, e
    ld h, 0
    add hl, hl
    add hl, hl
    ld bc, DEXGATES
    add hl, bc
    ld d, h
    ld e, l              ; DE = その種類の4バイト
    ld hl, MSGBUF
    push de
    ld de, sDexH
    call Copy
    pop de
    ld c, 0              ; C = 扉の番号
    ld b, 0              ; B = 出した数
.lp
    push de
    ld a, c
    srl a
    srl a
    srl a
    add a, e
    ld e, a
    ld a, d
    adc a, 0
    ld d, a
    ld a, [de]           ; その扉のバイト
    pop de
    push bc
    ld b, a
    ld a, c
    and 7
    inc a
.sh rrc b                ; bit (c&7) を C へ
    dec a
    jr nz, .sh
    pop bc
    jr nc, .nx
    ; 出す：数が偶数なら改行（4つごとに ▽）、奇数なら空白
    ld a, b
    and 1
    jr nz, .sp
    ld a, b
    and 3
    cp 2
    jr nz, .nl
    ld a, $FA
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
.nl
    ld a, $EF
    ld [hl+], a
    ld a, $EE
    ld [hl+], a
    jr .nm
.sp
    ld a, $90
    ld [hl+], a
.nm
    push de
    push bc
    ld a, c
    add a, a
    ld e, a
    ld d, 0
    push hl
    ld hl, GNAMES
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    pop hl
    call Copy
    pop bc
    pop de
    inc b
.nx
    inc c
    ld a, c
    cp 32
    jr c, .lp
    ld a, b
    or a
    jr nz, .end
    ld de, sDexNone
    call Copy
.end
    ; 担当P の つよい扉（クリアの旗 0ED＝D9B8 bit2 かつ SRAM BFF6 bit1）がオンなら一言たす
    ld a, [$D9B8]
    and $04
    jr z, .fin
    push hl
    ld hl, $BFF6
    call $24BD
    pop hl
    bit 1, a
    jr z, .fin
    ld de, sDexStrong
    call Copy
.fin
    ld a, $FA
    ld [hl+], a
    ld a, $F7
    ld [hl+], a
    ld a, $F0
    ld [hl], a
    ret

; ▽ つよい とびらでは ▽ ちがう まものも でる。
sDexStrong: db $FA,$F7,$EF,$EE,$35,$4C,$25,$90,$38,$3F,$8D,$4E,$37,$8D,$3E,$FA,$F7,$EF,$EE,$34,$29,$8D,$26,$90,$43,$47,$3D,$47,$90,$37,$8D,$50,$8F,$F0
; ぬしと もういちど／たたかいますか？
sRemQ:   db $3B,$2F,$38,$90,$47,$26,$25,$34,$38,$8D,$EF,$EE,$33,$33,$29,$25,$43,$30,$29,$98,$F0
; このまものが でる とびら
sDexH:   db $2D,$3D,$43,$47,$3D,$29,$8D,$90,$37,$8D,$50,$90,$38,$3F,$8D,$4E,$F0
; （改行）とびらには でない。（改行）はいごう などで てにいれよう。
sDexNone: db $EF,$EE,$38,$3F,$8D,$4E,$3A,$3E,$90,$37,$8D,$39,$25,$8F,$FA,$F7,$EF,$EE,$3E,$25,$2D,$8D,$26,$90,$39,$38,$8D,$37,$8D,$90,$37,$3A,$25,$51,$4C,$26,$8F,$F0

SECTION "gatelv", ROMX[$7F00], BANK[$6C]
GateLv:                  ; 扉ごとの目安のレベル（B0_gate.py が出現表から作って書く）
    ds 32, 0
