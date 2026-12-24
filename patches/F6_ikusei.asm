; 担当SK：ほしふりのほこらの モンスターじいさんの窓に「いくせい」（中は「とくぎを えらぶ」だけなので、選ぶとすぐ その画面）
;   手持ち・牧場のモンスターを選び、これから覚える特技（○おぼえる／×おぼえない）と 忘れた特技（わすれた）を並べる。
;   A：○⇔× を切り替える／わすれた特技を おもいだす（特技が8つなら「どれと いれかえる？」）
; 記録の形（記録 +31〜+49 の25バイト＝元のゲームの「これから覚える特技」の並び。FF＝空き）：
;   [ふつうの並び（○）…] [FB ×の特技…] [FC 忘れた特技（古い順）…] [FF…]
;   FB・FC は特技の番号（00〜D9）に無い値。×・忘れた特技が無いときは FB・FC も書かない（元のセーブ・元のゲームの並びと同じ形）。
;   ×は 22 まで、忘れた特技は 6 まで（古いものから消す）。全部で25バイトに入らないときは ×にできない（忘れた特技は古いものから消す）。
; つなぐ所（どれも F6_ikusei.py が書く）：
;   06:05（覚える特技の判定）の入口 06:400B → Ent05（FB/FC の場所を WRAM D78C-D78E に）、06:4FAE call $50D2 → Chk05（×・忘れた特技は覚えない）
;   01:06（覚えた特技を並びから消して詰める）01:4685 → 79:02 Norm（FB/FC の形を保ったまま同じことをする）
;   51:5AA4（レベルアップで忘れる特技を決めた所）→ 51:7E00 → 79:03 AddForget（忘れた特技に足す。あきらめた新しい特技も）
;   16:04（ふか）の飛び先 16:4009 → 16:7F00（生まれた子の記録の番号を SRAM BFF1 に）
;   0A:4C64（じいさんの窓の状態1）→ 0A:7E90 AutoChk（FF04 0006 FFFE で呼ばれたら じいさんの窓を出さず、生まれた子の とくぎを えらぶ へ）
;   0D:5DE0（ほこらで ふか したあとの台本の終わり）→ 0D:7E00、20_azukari.asm ScHai（メニューの あずかり→はいごう）の ふか のあと：FF04 0006 FFFE
;   C9_sexchg.asm：じいさんの窓を6項目（はいごうする／つくれる／ふかさせる／せいべつ／いくせい／やめる）、いくせい＝C907=$85 → 79:01

DEF C905 EQU $C905
DEF C906 EQU $C906
DEF C907 EQU $C907
DEF KEYS EQU $C846
DEF SRC  EQU $C8DD      ; 7D:01（担当NM）が見る（2 なら とうみん）。ここでは いつも 0
DEF SKC  EQU $C8E2      ; 特技の一覧のカーソル（C8E3 ページ）
DEF CLST EQU $C8E4      ; まものの一覧のカーソル（C8E5 ページ）
DEF RPC  EQU $C8E6      ; いれかえる特技のカーソル（C8E7 ページ）
DEF PICK EQU $C8E8
DEF CNT  EQU $C8E9
DEF LIST EQU $C0D8      ; 記録の番号（$FF で終わり、20こ。配合の一覧と同じ所）
DEF GXBUF EQU $C190     ; 名前8・性別・レベル（その場かぎり）
DEF REC  EQU $CAC1

DEF SKCHILD EQU $BFF1   ; SRAM：生まれた子（$C0＋記録の番号。16:04 のあとに書き、生まれた子の画面を開くときに 0 に）。チェックサムの外
DEF SK05N   EQU $D78C   ; 06:05 の間だけ：FB/FC から並びの終わりまでの数（0＝なし）。D665- は配合の親の写しの場所で、06:05（レベルアップ）の間は使われない
DEF SK05P   EQU $D78D   ; その場所（2バイト）
DEF SRD     EQU $24BD   ; A=[HL]（SRAM）
DEF SWR     EQU $24CD   ; [HL]=A（SRAM）

DEF RECIDX EQU $260A
DEF SFX    EQU $1EFF
DEF MSGSTART EQU $0568
DEF SKNAME EQU $0D67
DEF FARCALL EQU $00E0
DEF VPUT   EQU $1E8C    ; A を VRAM の HL へ（STAT を待つ）、HL+1

; 0A:4028-4454 の写し（このバンクの同じ番地）
DEF L_DrawWin  EQU $40B4
DEF L_Flush    EQU $40E5
DEF L_Str      EQU $411A
DEF L_Name     EQU $4153
DEF L_Restore  EQU $41EF
DEF L_PageMove EQU $4241
DEF L_CurReset EQU $4323
DEF L_CurDraw  EQU $43E2
DEF L_Msg      EQU $441F
DEF L_Buf      EQU $4058

DEF MARKX EQU $FB
DEF MARKF EQU $FC
DEF MAXX  EQU 22
DEF MAXF  EQU 6
DEF MAXENT EQU 80
DEF NROW  EQU 4         ; 1ページの特技の数

; ---- WRAM（この画面の中だけ。D665- は配合の親の写しの場所で、配合の 0A:56D9 で写されるまでは空き。担当TK と同じ）
DEF WK   EQU $D665
DEF KN   EQU WK          ; 覚えている特技 8
DEF PL   EQU WK+8        ; ○（ふつうの並び）25
DEF NP   EQU WK+33
DEF XL   EQU WK+34       ; × 25
DEF NX   EQU WK+59
DEF FL   EQU WK+60       ; 忘れた特技（古い順）25
DEF NF   EQU WK+85
DEF ENT  EQU WK+86       ; 一覧（特技・種類）×MAXENT
DEF NENT EQU ENT+2*MAXENT
DEF AV   EQU NENT+1      ; これから覚えられる特技のビット 28
DEF RPTR EQU AV+28       ; 記録の先頭 2
DEF TMPS EQU RPTR+2      ; 作業 1
DEF TMPK EQU TMPS+1      ; 作業 1
DEF ROWK EQU TMPK+1
DEF IDXK EQU ROWK+1
DEF SPRS EQU IDXK+1       ; 描き直すフレームだけ人の絵を消した印（$80+元の C8A1 bit1）
DEF SKAUTO EQU SPRS+1     ; 1＝生まれた子の画面（B で じいさんの話を終える）
DEF RCACHE EQU SKAUTO+1     ; 担当V2：特技の行0〜3 のタイルに いま描いてある特技（4。FF＝わからない）。同じなら描き直さない
DEF WKEND EQU RCACHE+4
ASSERT WKEND <= SK05N
ASSERT WKEND <= $D78F

; 種類：0 ○（並びにある）1 ○（覚えている特技から育つ・組み合わせ）2 × 3 わすれた
DEF K_PL EQU 0
DEF K_DV EQU 1
DEF K_X  EQU 2
DEF K_F  EQU 3

; タイル（どれも $40 以上：00:13B0 で $40 より小さいと 人の絵が窓の上に出る）
DEF T_NM EQU $4D         ; 名前 4（4D-50）
DEF T_MO EQU $51         ; ○
DEF T_MX EQU $52         ; ×
DEF T_LG EQU $53         ; お ぼ え る な い（53-58）
DEF T_WS EQU $59         ; わすれた（59-5C）
DEF T_SL EQU $78         ; ページの「／」
DEF T_SK EQU $5D         ; 特技の名前 9×3（5D-77）と 4行目 80-88（字は続けて描くので 7F→80 をまたがない。78-7F は使わない）

INCLUDE "F6_str.inc"

; ======== バンク06：覚える特技の判定（06:05）
SECTION "sk06", ROMX[$7E00], BANK[$06]
Ent05::                 ; 06:05 の入口（飛び先表 06:400B から）。記録の並びに FB/FC があれば その場所と残りの数を
    ld a, [$CAC0]
    ld hl, REC + $31
    call RECIDX
    ld b, 25
.l
    ld a, [hl]
    cp MARKX
    jr z, .f
    cp MARKF
    jr z, .f
    inc hl
    dec b
    jr nz, .l
    xor a
    ld [SK05N], a
    jp $4F9A
.f
    ld a, b
    ld [SK05N], a
    ld a, l
    ld [SK05P], a
    ld a, h
    ld [SK05P+1], a
    jp $4F9A
Chk05::                 ; 06:4FAE（call $50D2）から。Z なら その特技（C）は覚えない
    call $50D2          ; 元：もう C0D8 にあれば Z
    ret z
    ld a, [SK05N]
    or a
    jr z, .ok
    push hl
    ld b, a
    ld a, [SK05P]
    ld l, a
    ld a, [SK05P+1]
    ld h, a
.l
    ld a, [hl+]
    cp c
    jr z, .hit
    dec b
    jr nz, .l
    pop hl
.ok
    ld a, 1
    or a
    ret
.hit
    pop hl
    xor a
    ret
End06::

; ======== バンク51：レベルアップで忘れる特技を決めた所（51:5AA4 ld a,(hl) / ld (hl),$FF）
SECTION "sk51", ROMX[$7E00], BANK[$51]
Hook51::
    ld a, [hl]
    ld [hl], $FF
    push af
    ld e, a
    ld hl, $7903
    rst $10
    pop af
    ret
End51::

; ======== バンク16：ふか（16:04）
SECTION "sk16", ROMX[$7F00], BANK[$16]
Hatch16::
    call $474A
    ld a, [$CAC0]
    and $7F
    or $C0
    ld hl, SKCHILD
    jp SWR
End16::

; ======== バンク0A：じいさんの窓（サブプログラム6）の状態1
SECTION "sk0a", ROMX[$7E90], BANK[$0A]
AutoChk::               ; 0A:4C64（ld hl,$C905）から。FF04 0006 FFFE で呼ばれたら じいさんの窓を出さず 79:01 の状態9へ
    ld a, [$C8F0]
    cp $FE
    jr nz, .no
    ld a, [$C8F1]
    cp $FF
    jr nz, .no
    pop hl              ; 状態1の残り（窓を描く）を飛ばす
    ld a, $85
    ld [C907], a
    ld a, 9
    ld [C906], a
    ld a, 3
    ld [C905], a
    ret
.no
    ld hl, C905
    ret
Cnt0A::                 ; 0A:6526（「とくぎを うけついでいる」の数え：cp $FF / jr z / inc c）から。FB/FC から後ろ（×・忘れた特技）は数えない
    cp MARKX
    jr nc, .m
    inc c
    ret
.m
    cp $FF
    ret z
    ld b, 1             ; FB/FC：ここで終わり（このあと dec b）
    ret
End0A::

; ======== バンク0D：ほこらで ふか したあとの台本の終わり（0D:5DE0 FF16 FFFF → FF14 7E00）
SECTION "sk0d", ROMX[$7E00], BANK[$0D]   ; 0D:5DD8（FF06 …）→ FF14 7E00
Tail0D::                ; 元の「06F2 FF06 FF12 D951 0000 FF16 FFFF」の 06F2 のあと（文の窓が開いているうちに開く。じいさんの窓と同じ）
    dw $FF04, $0006, $FFFE   ; 生まれた子の とくぎを えらぶ
    dw $FF06
    dw $FF12, $D951, $0000
    dw $FF16
    dw $FFFF
End0D::

; ======== バンク79
SECTION "sk79_head", ROMX[$4000], BANK[$79]
    db $79
    dw Nop79            ; 00
    dw Main             ; 01（0A:4CFB の GxDisp から毎フレーム、C907=$85）
    dw Norm             ; 02（01:06 の代わり）
    dw AddForget        ; 03（51:5AA4 から。E=忘れた特技）
    dw RecallPref       ; 04（予備）

SECTION "sk79", ROMX[$4460], BANK[$79]
Nop79:
RecallPref:
    ret

Main:
    ld a, [C906]
    cp 10
    ret nc
    rst $00
    dw St0, St1, St2, St3, St4, St5, St6, St7, Nop79, St9

; ---- 0：まものの一覧を作る
St0:
    xor a
    ld [SKAUTO], a
    ld [SRC], a
    call BuildList
    ld a, 1
    ld [C906], a
    ret

; ---- 1：まものの一覧を描く
St1:
    ld a, [$C825]
    or a
    ret nz
    xor a
    ld [SRC], a
    call L_Restore
    call MenuBack
    ld de, ListWin
    call L_DrawWin
    call DrawPage
    call DrawSide
    call L_CurReset
    ld de, ListCur
    ld b, 4
    ld a, [CNT]
    ld c, a
    ld hl, CLST
    res 7, [hl]
    call $43C0          ; L_PageDraw
    call L_Flush
    ld a, M_WHO
    call ShowMsg
    ld a, 2
    ld [C906], a
    ret

; ---- 2：まものを選ぶ（担当GX の St3 と同じ）
St2:
    ld a, [$C825]
    or a
    ret nz
    ld de, ListCur
    ld hl, CLST
    ld a, [CNT]
    ld c, a
    ld b, 4
    inc hl
    ld a, [hl-]
    push af
    ld a, [hl]
    push af
    call L_PageMove
    pop af
    ld hl, CLST
    and $7F
    ld b, a
    ld a, [hl]
    and $7F
    cp b
    jr z, .same
    call DrawSide
    call L_Flush
.same
    pop af
    ld hl, CLST+1
    cp [hl]
    jr z, .keys
    call DrawPage
    call DrawSide
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jp nz, Back
    bit 0, a
    ret z
    ld a, $59
    call SFX
    call CurIdx
    ld [PICK], a
    xor a
    ld [SKC], a
    ld [SKC+1], a
    ld a, 3
    ld [C906], a
    ret

; ---- 9：生まれた子（FF04 0006 FFFE）
St9:
    ld hl, SKCHILD
    call SRD
    push af
    xor a               ; 1回かぎり
    ld hl, SKCHILD
    call SWR
    pop af
    sub $C0
    jr c, .bad
    ld b, a
    cp 20
    jr nc, .bad
    call Usable
    jr nz, .bad
    ld a, b
    ld [PICK], a
    ld a, 1
    ld [SKAUTO], a
    xor a
    ld [SRC], a
    ld [SKC], a
    ld [SKC+1], a
    ld a, 3
    ld [C906], a
    ret
.bad
    jp ExitAuto

; A=記録の番号 → Z なら いる・タマゴでない（B は こわさない）
Usable:
    ld c, a
    ld hl, REC
    call RECIDX
    ld a, [hl]
    or a
    jr z, .no
    ld a, c
    ld hl, REC + $63
    call RECIDX
    ld a, [hl]
    or a
    ret
.no
    or 1
    ret

; ---- 3：特技の一覧を描く（文も）
St3:
    ld a, [$C825]
    or a
    ret nz
    call HideSpr
    ld a, [PICK]
    call LoadRec
    call BuildEnt
    call ClampSk
    call InvCache
    call L_Restore
    call TextWin
    call DrawSkAll
    ld a, [NENT]
    or a
    ld a, M_HELP
    jr nz, .m
    ld a, M_NONE
.m
    call ShowMsg
    ld a, 4
    ld [C906], a
    ret

; ---- 5：特技の一覧だけ描き直す（文はそのまま）
; 担当V2：名前・L・○おぼえる×おぼえない の行と窓は変わらないので描き直さない（字が一度消えて また出るのが見えた）。
; 下の線のページの数字だけ消してから 特技の行を描く
St5:
    ld a, [$C825]
    or a
    ret nz
    ld hl, 12*32 + 13
    call L_Buf
    ld a, $EE
    ld b, 6
.ln
    ld [hl+], a
    dec b
    jr nz, .ln
    xor a
    call DrawSkPage
    call L_Flush
    ld a, 4
    ld [C906], a
    ret

InvCache:               ; 担当V2：特技の行のタイルは ほかの画面（まものの一覧など）が使うので、入るときは わからない にする
    ld hl, RCACHE
    ld a, $FF
    ld [hl+], a
    ld [hl+], a
    ld [hl+], a
    ld [hl], a
    ret

DrawSkAll:              ; 文の窓（行13〜17）は そのまま
    ld de, SkWin
    call L_DrawWin
    call DrawHead
    call DrawLegend
    xor a
    call DrawSkPage
    jp L_Flush

; 大きな窓を描くフレームだけ 人の絵（スプライト）を消す（次のフレームには 元のゲームが窓の上の人の絵を隠す。00:13B0）
; C8A1 は LCDC の写し（bit1＝スプライト）。メニューの「あずかり」から開いたときは もとから 0（担当AZ）なので 元の値に戻す
HideSpr:
    ld hl, $C8A1
    ld a, [hl]
    and 2
    or $80
    ld [SPRS], a
    res 1, [hl]
    ret
ShowSpr:
    ld a, [SPRS]
    bit 7, a
    ret z
    and 2
    ld hl, $C8A1
    or [hl]
    ld [hl], a
    xor a
    ld [SPRS], a
    ret

; ---- 4：特技を選ぶ
St4:
    call ShowSpr
    ld a, [$C825]
    or a
    ret nz
    ld a, [NENT]
    or a
    jr z, .keys
    ld c, a
    ld de, SkCur
    ld hl, SKC
    ld b, NROW
    call MovePage
    jr z, .keys
    xor a
    call DrawSkPage
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jr z, .a
    ld a, [SKAUTO]
    or a
    jp nz, ExitAuto
    call ClearWork
    ld a, 1             ; まものの一覧へ（カーソルはそのまま）
    ld [C906], a
    ret
.a
    bit 0, a
    ret z
    ld a, [NENT]
    or a
    ret z
    ld hl, SKC
    ld b, NROW
    call CurIndex
    call EntAt          ; D=特技, E=種類
    ld a, e
    cp K_F
    jr z, .recall
    call Toggle
    ret nz              ; できなかった
.done
    ld a, $59
    call SFX
    call SaveRec
    call BuildEnt
    call ClampSk
    ld a, 5
    ld [C906], a
    ret
.recall
    ld a, d
    ld [TMPS], a
    ld hl, KN           ; 空きがあれば そこへ
    ld b, 8
.f
    ld a, [hl]
    cp $FF
    jr z, .put
    inc hl
    dec b
    jr nz, .f
    ld a, $59           ; 8つ：どれと いれかえる？
    call SFX
    xor a
    ld [RPC], a
    ld [RPC+1], a
    ld a, 6
    ld [C906], a
    ret
.put
    ld a, [TMPS]
    ld [hl], a
    ld c, a
    ld hl, FL
    ld de, NF
    call ArrDel
    jr .done

; ---- 6：どれと いれかえる？
St6:
    ld a, [$C825]
    or a
    ret nz
    call HideSpr
    call L_Restore
    call TextWin
    ld de, SkWin
    call L_DrawWin
    call DrawHead
    ld a, 1
    call DrawSkPage
    call L_Flush
    ld a, M_REP
    call ShowMsg
    ld a, 7
    ld [C906], a
    ret

; ---- 7：いれかえる特技を選ぶ
St7:
    call ShowSpr
    ld a, [$C825]
    or a
    ret nz
    call KnCount
    ld c, a
    ld de, SkCur
    ld hl, RPC
    ld b, NROW
    call MovePage
    jr z, .keys
    ld a, 1
    call DrawSkPage
    call L_Flush
.keys
    ld a, [KEYS]
    bit 1, a
    jr nz, .back
    bit 0, a
    ret z
    ld hl, RPC
    ld b, NROW
    call CurIndex       ; A = 枠
    ld [TMPK], a
    ld e, a
    ld d, 0
    ld hl, KN
    add hl, de
    ld b, [hl]          ; いままでの特技
    ld a, [TMPS]
    ld [hl], a
    ld c, a
    push bc
    ld hl, FL
    ld de, NF
    call ArrDel
    pop bc
    ld a, b
    call PushF
    call SaveRec
    ld a, [TMPK]
    call ClearPref
    ld a, $59
    call SFX
.back
    ld a, 3
    ld [C906], a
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

; 生まれた子の画面から：じいさんの話を終える（状態4＝0A:4D05 で窓を閉じる）
ExitAuto:
    call ClearWork
    xor a
    ld [SKAUTO], a
    ld [C906], a
    ld a, 4
    ld [C905], a
    ret

ClearWork:
    ld hl, WK
    ld bc, WKEND - WK
.z
    xor a
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .z
    ret

; ---------------------------------------------------------------- 記録の読み書き（画面用）
; A=記録の番号 → RPTR・KN・PL/NP・XL/NX・FL/NF
LoadRec:
    ld hl, REC
    call RECIDX
    ld a, l
    ld [RPTR], a
    ld a, h
    ld [RPTR+1], a
    ld de, $29
    add hl, de
    ld de, KN
    ld b, 8
.k
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .k
    xor a
    ld [NP], a
    ld [NX], a
    ld [NF], a
    ld [TMPK], a        ; 0 ○ 1 × 2 わすれた
    ld b, 25
.l
    ld a, [hl+]
    push hl
    push bc
    cp MARKX
    jr nz, .n1
    ld a, 1
    ld [TMPK], a
    jr .nx
.n1
    cp MARKF
    jr nz, .n2
    ld a, 2
    ld [TMPK], a
    jr .nx
.n2
    cp $DA
    jr nc, .nx
    ld c, a
    call InKN
    jr z, .nx
    ld a, [TMPK]
    ld hl, PL
    ld de, NP
    or a
    jr z, .add
    ld hl, XL
    ld de, NX
    dec a
    jr z, .add
    ld hl, FL
    ld de, NF
.add
    call ArrAddU
.nx
    pop bc
    pop hl
    dec b
    jr nz, .l
    ; 重なりを消す：忘れた特技 > × > ○
    ld hl, FL
    ld a, [NF]
    ld b, a
.d1
    ld a, b
    or a
    jr z, .d2
    ld c, [hl]
    inc hl
    push hl
    push bc
    ld hl, XL
    ld de, NX
    call ArrDel
    pop bc
    push bc
    ld hl, PL
    ld de, NP
    call ArrDel
    pop bc
    pop hl
    dec b
    jr .d1
.d2
    ld hl, XL
    ld a, [NX]
    ld b, a
.d3
    ld a, b
    or a
    ret z
    ld c, [hl]
    inc hl
    push hl
    push bc
    ld hl, PL
    ld de, NP
    call ArrDel
    pop bc
    pop hl
    dec b
    jr .d3

; KN・並びを記録へ
SaveRec:
    ld a, [RPTR]
    ld l, a
    ld a, [RPTR+1]
    ld h, a
    ld de, $29
    add hl, de
    ld de, KN
    ld b, 8
.k
    ld a, [de]
    inc de
    ld [hl+], a
    dec b
    jr nz, .k
    ld c, 25            ; C = 残り
    ld de, PL
    ld a, [NP]
    call .copy
    ld a, [NX]
    or a
    jr z, .nf
    ld [hl], MARKX
    inc hl
    dec c
    ld de, XL
    call .copy
.nf
    ld a, [NF]
    or a
    jr z, .pad
    ld [hl], MARKF
    inc hl
    dec c
    ld de, FL
    call .copy
.pad
    ld a, c
    or a
    ret z
    bit 7, a
    ret nz
.p
    ld [hl], $FF
    inc hl
    dec c
    jr nz, .p
    ret
.copy                   ; DE から A こ
    or a
    ret z
    ld b, a
.c
    ld a, c
    or a
    ret z
    ld a, [de]
    inc de
    ld [hl+], a
    dec c
    dec b
    jr nz, .c
    ret

; 25バイトに入る大きさ → A
Size:
    ld a, [NX]
    or a
    jr z, .a
    inc a
.a
    ld b, a
    ld a, [NF]
    or a
    jr z, .b
    inc a
.b
    add a, b
    ld b, a
    ld a, [NP]
    add a, b
    ret

; C=特技 → Z なら覚えている
InKN:
    ld hl, KN
    ld b, 8
.l
    ld a, [hl+]
    cp c
    ret z
    dec b
    jr nz, .l
    or 1
    ret

; HL=並び, DE=数の場所, C=値 → Z なら ある（HL=その場所）
ArrFind:
    ld a, [de]
    or a
    jr z, .no
    ld b, a
.l
    ld a, [hl]
    cp c
    ret z
    inc hl
    dec b
    jr nz, .l
.no
    or 1
    ret
; なければ足す（数は 25 まで）
ArrAddU:
    push hl
    call ArrFind
    pop hl
    ret z
    ld a, [de]
    cp 25
    ret nc
    push af
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld [hl], c
    pop af
    inc a
    ld [de], a
    ret
; あれば消して詰める
ArrDel:
    push de
    call ArrFind
    pop de
    ret nz
    dec b               ; B = あとの数
.s
    ld a, b
    or a
    jr z, .e
    inc hl
    ld a, [hl-]
    ld [hl+], a
    dec b
    jr .s
.e
    ld a, [de]
    dec a
    ld [de], a
    ret

; A=特技 を忘れた特技のいちばん新しいものに（6 をこえる・25バイトに入らないときは 古いものから消す）
PushF:
    ld c, a
    push bc
    ld hl, PL
    ld de, NP
    call ArrDel
    pop bc
    push bc
    ld hl, XL
    ld de, NX
    call ArrDel
    pop bc
    push bc
    ld hl, FL
    ld de, NF
    call ArrDel
    pop bc
    ld hl, FL
    ld de, NF
    call ArrAddU
.trim
    ld a, [NF]
    cp MAXF+1
    jr nc, .drop
    call Size
    cp 26
    ret c
    ld a, [NF]
    cp 1
    jr z, .giveup
.drop
    ld a, [FL]
    ld c, a
    ld hl, FL
    ld de, NF
    call ArrDel
    jr .trim
.giveup                 ; 1つも入らない：あきらめる
    xor a
    ld [NF], a
    ret

; 一覧の k 番目 → D=特技, E=種類
EntAt:
    add a, a
    add a, LOW(ENT)
    ld l, a
    ld a, HIGH(ENT)
    adc a, 0
    ld h, a
    ld d, [hl]
    inc hl
    ld e, [hl]
    ret

; D=特技, E=種類（0〜2）→ ○⇔×。Z なら できた
Toggle:
    ld a, e
    cp K_X
    jr z, .on
    ld a, [NX]          ; ○→×
    cp MAXX
    jr nc, .no
    ld c, d
    push bc
    ld hl, PL
    ld de, NP
    call ArrDel
    pop bc
    ld hl, XL
    ld de, NX
    call ArrAddU
    call Size
    cp 26
    jr c, .ok
    jp LoadAgain        ; 入らない：記録から読み直す
.on                     ; ×→○：覚えている特技から育つなら並びには入れない
    ld c, d
    push bc
    ld hl, XL
    ld de, NX
    call ArrDel
    pop bc
    push bc
    ld a, c
    call Derivable
    pop bc
    jr z, .ok
    ld hl, PL
    ld de, NP
    call ArrAddU
.ok
    xor a
    ret
.no
    or 1
    ret

; 記録から読み直す（できなかったとき）。NZ を返す
LoadAgain:
    ld a, [PICK]
    call LoadRec
    or 1
    ret

; ---------------------------------------------------------------- 一覧を作る
; AV：覚えている特技・並び（○）と、そこから育つ・組み合わせで覚える特技（×・忘れた特技は入れない）
MakeAV:
    ld hl, AV
    ld b, 28
    xor a
.z
    ld [hl+], a
    dec b
    jr nz, .z
    ld hl, KN
    ld b, 8
    call .set
    ld a, [NP]
    ld b, a
    ld hl, PL
    call .set
.loop
    xor a
    ld [TMPK], a
    ld c, 0
.s
    ld a, c
    call LvOf
    or a
    jr z, .n
    ld a, c
    call ChainOf        ; HL=鎖
    ld a, [hl]
    cp $FF
    jr z, .n
    ld a, c
    call TestAV
    jr nz, .n
    push bc
    ld hl, XL
    ld de, NX
    call ArrFind
    pop bc
    jr z, .n
    push bc
    ld hl, FL
    ld de, NF
    call ArrFind
    pop bc
    jr z, .n
    ld a, c
    call ChainOK
    jr nz, .n
    ld a, c
    call SetAV
    ld a, 1
    ld [TMPK], a
.n
    inc c
    ld a, c
    cp $DA
    jr c, .s
    ld a, [TMPK]
    or a
    jr nz, .loop
    ret
.set
    ld a, b
    or a
    ret z
.sl
    ld a, [hl+]
    cp $DA
    jr nc, .sn
    push hl
    push bc
    call SetAV
    pop bc
    pop hl
.sn
    dec b
    jr nz, .sl
    ret

; A=特技 → Z なら 鎖（育つ前・組み合わせの元）が全部 AV にある
ChainOK:
    call ChainOf
    ld b, 5
.l
    ld a, [hl+]
    cp $FF
    ret z
    push hl
    push bc
    call TestAV
    pop bc
    pop hl
    jr z, .no           ; ない
    dec b
    jr nz, .l
    xor a
    ret
.no
    or 1
    ret

; A=特技 → Z なら 覚えている特技・○から育つ（鎖がある）
Derivable:
    push af
    call MakeAV
    pop af
    push af
    call ChainOf
    ld a, [hl]
    cp $FF
    jr z, .no
    pop af
    jp ChainOK
.no
    pop af
    or 1
    ret

; A=特技 → HL = ChainTab + A*5
ChainOf:
    ld l, a
    ld h, 0
    ld e, l
    ld d, h
    add hl, hl
    add hl, hl
    add hl, de
    ld de, ChainTab
    add hl, de
    ret
; A=特技 → A = 覚えるレベル（0＝覚えない特技）
LvOf:
    ld e, a
    ld d, 0
    ld hl, LvTab
    add hl, de
    ld a, [hl]
    ret

; A=特技 → HL=AV のバイト, B=ビット
AVBit:
    ld e, a
    srl a
    srl a
    srl a
    add a, LOW(AV)
    ld l, a
    ld a, HIGH(AV)
    adc a, 0
    ld h, a
    ld a, e
    and 7
    ld b, 1
    ret z
.s
    sla b
    dec a
    jr nz, .s
    ret
SetAV:
    call AVBit
    ld a, [hl]
    or b
    ld [hl], a
    ret
TestAV:                 ; Z なら ない
    call AVBit
    ld a, [hl]
    and b
    ret

; ENT を作る：特技の番号の順に ○（並び）・○（育つ）・×、そのあと 忘れた特技を新しい順に
BuildEnt:
    call MakeAV
    xor a
    ld [NENT], a
    ld c, 0
.s
    ld a, c
    call LvOf
    or a
    jr z, .n
    push bc
    call InKN
    pop bc
    jr z, .n
    push bc
    ld hl, FL
    ld de, NF
    call ArrFind
    pop bc
    jr z, .n
    push bc
    ld hl, XL
    ld de, NX
    call ArrFind
    pop bc
    ld e, K_X
    jr z, .add
    push bc
    ld hl, PL
    ld de, NP
    call ArrFind
    pop bc
    ld e, K_PL
    jr z, .add
    ld a, c
    push bc
    call TestAV
    pop bc
    jr z, .n
    ld e, K_DV
.add
    call AddEnt
.n
    inc c
    ld a, c
    cp $DA
    jr c, .s
    ld a, [NF]          ; 忘れた特技（新しい順）
    or a
    ret z
    ld b, a
.f
    dec b
    ld a, b
    add a, LOW(FL)
    ld l, a
    ld a, HIGH(FL)
    adc a, 0
    ld h, a
    ld c, [hl]
    ld e, K_F
    push bc
    call AddEnt
    pop bc
    ld a, b
    or a
    jr nz, .f
    ret
AddEnt:                 ; C=特技, E=種類（B・C は こわさない）
    ld a, [NENT]
    cp MAXENT
    ret nc
    add a, a
    add a, LOW(ENT)
    ld l, a
    ld a, HIGH(ENT)
    adc a, 0
    ld h, a
    ld [hl], c
    inc hl
    ld [hl], e
    ld hl, NENT
    inc [hl]
    ret

; カーソルが一覧の外なら いちばん下へ
ClampSk:
    ld a, [NENT]
    or a
    jr z, .zero
    ld b, a
    ld hl, SKC
    push bc
    ld b, NROW
    call CurIndex
    pop bc
    cp b
    ret c
    ld a, b
    dec a
    ld c, 0
.d
    cp NROW
    jr c, .e
    sub NROW
    inc c
    jr .d
.e
    ld [SKC], a
    ld a, c
    ld [SKC+1], a
    ret
.zero
    xor a
    ld [SKC], a
    ld [SKC+1], a
    ret

KnCount:                ; 覚えている特技の数 → A
    ld hl, KN
    ld b, 8
    ld c, 0
.l
    ld a, [hl+]
    cp $FF
    jr z, .n
    inc c
.n
    dec b
    jr nz, .l
    ld a, c
    ret

; ---------------------------------------------------------------- 画面
DrawHead:               ; 行1：名前・L レベル（ページの「／」の字も）
    ld hl, sSlash
    ld a, T_SL
    ld b, 1
    call DrawTiles
    ld a, [PICK]
    call GetInfo
    ld hl, $9000 + T_NM*16
    ld de, GXBUF
    call L_Name
    ld hl, 1*32 + 2
    call L_Buf
    ld a, T_NM
    ld b, 4
.n
    ld [hl+], a
    inc a
    dec b
    jr nz, .n
    inc hl
    ld a, $DE
    ld [hl+], a
    ld a, [GXBUF+9]
    cp 10
    jp nc, Put2
    add a, $F0
    ld [hl], a
    ret

DrawLegend:             ; 行2：○おぼえる ×おぼえない（字は 51-58）
    ld hl, $9000 + T_MO*16
    ld de, GlyO
    ld b, 32
.g
    ld a, [de]
    inc de
    call VPUT
    dec b
    jr nz, .g
    ld hl, sLegend
    ld a, T_LG
    ld b, 6
    call DrawTiles
    ld hl, sWasu
    ld a, T_WS
    ld b, 4
    call DrawTiles
    ld hl, 2*32 + 2
    call L_Buf
    ld de, LegendMap
    ld b, 12
.m
    ld a, [de]
    inc de
    ld [hl+], a
    dec b
    jr nz, .m
    ret

; A=0：特技の一覧（ENT・SKC）、1：いれかえる 覚えている特技（KN・RPC）
DrawSkPage:
    ld [TMPK], a
    ld hl, 4*32 + 1     ; 行4〜11 を空白に（窓の中）
    call L_Buf
    ld c, 8
.cl
    ld b, 18
.cb
    ld a, $E0
    ld [hl+], a
    dec b
    jr nz, .cb
    ld de, 14
    add hl, de
    dec c
    jr nz, .cl
    xor a
    ld [ROWK], a
.r
    ld a, [TMPK]
    or a
    ld hl, SKC + 1
    jr z, .p
    ld hl, RPC + 1
.p
    ld a, [hl]          ; ページ*NROW + 行
    add a, a
    add a, a
    ld b, a
    ld a, [ROWK]
    add a, b
    ld [IDXK], a        ; 番号
    ld b, a
    ld a, [TMPK]
    or a
    jr nz, .kn
    ld a, [NENT]
    ld c, a
    ld a, b
    cp c
    jp nc, .next        ; この行は空き
    call EntAt          ; D=特技, E=種類
    jr .draw
.kn
    call KnCount
    ld c, a
    ld a, [IDXK]
    cp c
    jp nc, .next
    ld hl, IDXK
    ld a, [hl]
    ld e, a
    ld d, 0
    ld hl, KN
    add hl, de
    ld d, [hl]
    ld e, $FF           ; しるしなし
.draw
    push de
    ; 名前 → タイル T_SK + 9*行
    ld a, [ROWK]
    ld b, a
    cp 3
    ld a, $80
    jr z, .t3
    ld a, b
    add a, a
    add a, a
    add a, a
    add a, b
    add a, T_SK
.t3
    push af
    ; 担当V2：その行のタイルに同じ特技がもう描いてあれば描き直さない（描き直すと字が一度消えて また出るのが見えた）
    ld a, [ROWK]
    add a, LOW(RCACHE)
    ld l, a
    ld a, HIGH(RCACHE)
    adc a, 0
    ld h, a
    ld a, [hl]
    cp d
    jr z, .drawn
    ld [hl], d
    ld a, d
    ld l, a
    ld h, 6
    ld de, $C1A0
    call SKNAME
    ld hl, $C1A0
    call Pad9
    pop af
    push af
    ld hl, $C1A0
    ld b, 9
    call DrawTiles
.drawn
    ; 画面：行 4+2k、列2 しるし・列3〜11 名前・列13〜16 わすれた
    ld a, [ROWK]
    add a, a
    add a, 4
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
    pop af
    pop de
    push de
    push af
    ld a, e
    ld b, T_MO
    cp K_X
    jr c, .mk
    ld b, T_MX
    jr z, .mk
    ld b, $E0
.mk
    ld [hl], b
    inc hl
    pop af
    ld b, 9
.w
    ld [hl+], a
    inc a
    dec b
    jr nz, .w
    pop de
    ld a, e
    cp K_F
    jr nz, .next0
    inc hl
    ld a, T_WS
    ld b, 4
.ws
    ld [hl+], a
    inc a
    dec b
    jr nz, .ws
.next0
.next
    ld hl, ROWK
    inc [hl]
    ld a, [hl]
    cp NROW
    jp c, .r
    ; ページの数字と カーソル
    ld a, [TMPK]
    or a
    jr nz, .pk
    ld a, [NENT]
    ld hl, SKC
    jr .pg
.pk
    call KnCount
    ld hl, RPC
.pg
    push hl
    ld b, NROW
    call Pages
    pop hl
    cp 2
    jr c, .cur
    ld b, a
    push hl
    push bc
    ld hl, 12*32 + 13
    call L_Buf
    pop bc
    pop de
    push de
    inc de
    ld a, [de]
    call PutPage
    pop hl
.cur
    push hl
    call L_CurReset
    pop hl
    ld a, [TMPK]
    or a
    jr nz, .ck
    ld a, [NENT]
    or a
    ret z
.ck
    ld a, [hl]
    ld de, SkCur + 2
    jp L_CurDraw

; HL の文字列（F0 まで）を 9マスになるように 空白で埋める（濁点 8D・8E はマスに数えない）
Pad9:
    ld c, 0
.l
    ld a, [hl]
    cp $F0
    jr z, .e
    inc hl
    cp $8D
    jr z, .l
    cp $8E
    jr z, .l
    inc c
    jr .l
.e
    ld a, c
    cp 9
    jr nc, .t
    ld [hl], $90
    inc hl
    inc c
    jr .e
.t
    ld [hl], $F0
    ret

; ---------------------------------------------------------------- まものの一覧（担当GX の作りと同じ）
MenuBack:               ; じいさんの窓・おかね・文の窓（0A:4C72）
    ld b, $0A
    ld hl, $4C72
    jp FARCALL

TextWin:
    ld de, $31D6
    jp L_DrawWin

ShowMsg:                ; A = 文の番号（このバンクの MsgList）
    ld [$C823], a
    xor a
    ld [$C822], a
    ld de, MsgGroups
    jp MSGSTART

CurIdx:                 ; A = まものの一覧のカーソルの記録の番号
    ld hl, CLST
    ld b, 4
    call CurIndex
    ld hl, LIST
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    ret

; HL=カーソル（次がページ）, DE=カーソルの表, C=数, B=1ページの数 → 動かす。NZ ならページが変わった
MovePage:
    inc hl
    ld a, [hl-]
    ld [ROWK], a
    push hl
    call L_PageMove
    pop hl
    inc hl
    ld a, [ROWK]
    cp [hl]
    ret

; HL=カーソル（次がページ）, B=1ページの数 → A=番号
CurIndex:
    ld a, [hl+]
    and $7F
    ld c, a
    ld a, [hl]
    ld e, a
    xor a
.m
    dec e
    bit 7, e
    jr nz, .d
    add a, b
    jr .m
.d
    add a, c
    ret

; A=数, B=1ページの数 → A=ページの数
Pages:
    ld c, 0
.l
    or a
    jr z, .e
    inc c
    sub b
    jr nc, .l
.e
    ld a, c
    ret

; A=いまのページ(0〜), B=ページの数 → HL に「 N/M 」（担当TK と同じ）
PutPage:
    inc a
    push bc
    cp 10
    jr c, .a1
    call Put2
    inc hl
    inc hl
    jr .sl
.a1
    ld c, a
    ld a, $EE
    ld [hl+], a
    ld a, c
    add a, $F0
    ld [hl+], a
.sl
    ld a, T_SL
    ld [hl+], a
    pop bc
    ld a, b
    cp 10
    jr c, .b1
    jp Put2
.b1
    add a, $F0
    ld [hl+], a
    ld a, $EE
    ld [hl], a
    ret

; A（0〜99）→ HL に 十の位（0 なら空白）・一の位（HL は十の位のまま）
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
    ld [hl-], a
    ret

; HL の文字列（F0 まで）を タイル A から B まいに描く（C180 に写して 41:02 の形で）
DrawTiles:
    push bc
    push af
    ld de, $C180
.c
    ld a, [hl+]
    ld [de], a
    inc de
    cp $F0
    jr nz, .c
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

; まものの一覧を作る（LIST、数は CNT）：手持ち（ならびの順）→ 牧場。タマゴは入れない
BuildList:
    ld hl, LIST
    ld b, 20
    ld a, $FF
.f
    ld [hl+], a
    dec b
    jr nz, .f
    ld de, LIST
    ld hl, $CA8D
    ld a, [hl+]
    or a
    jr z, .farm
    cp 4
    jr c, .pn
    ld a, 3
.pn
    ld b, a
.pl
    ld a, [hl+]
    cp 20
    jr nc, .pnext
    push hl
    push bc
    push de
    push af
    call Usable
    pop bc
    pop de
    ld a, b
    pop bc
    pop hl
    jr nz, .pnext
    ld [de], a
    inc de
.pnext
    dec b
    jr nz, .pl
.farm
    ld c, 0
.sl
    push bc
    push de
    ld a, c
    ld hl, REC
    call RECIDX
    ld a, [hl]
    cp 1
    jr nz, .sn
    ld a, c
    call Usable
.sn
    pop de
    pop bc
    jr nz, .snext
    ld a, c
    ld [de], a
    inc de
.snext
    inc c
    ld a, c
    cp 20
    jr c, .sl
    ld a, e
    sub LOW(LIST)
    ld [CNT], a
    ret

; A=記録の番号 → GXBUF：名前8・性別(+0B)・レベル(+4B)
GetInfo:
    ld c, a
    ld hl, REC + $01
    call RECIDX
    ld de, GXBUF
    ld b, 8
.cp
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .cp
    ld a, c
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    ld [GXBUF+8], a
    ld a, c
    ld hl, REC + $4B
    call RECIDX
    ld a, [hl]
    ld [GXBUF+9], a
    ret

; 一覧の4行（名前はタイル 61-70）
DrawPage:
    ld a, [CLST+1]
    add a, a
    add a, a
    ld e, a
    ld d, 0
    ld hl, LIST
    add hl, de
    ld de, $9610
    ld b, 4
.r
    push bc
    push hl
    push de
    ld a, [hl]
    cp $FF
    jr z, .blank
    call GetInfo
    pop hl
    push hl
    ld de, GXBUF
    call L_Name
    jr .n
.blank
    pop hl
    push hl
    ld b, $20
.bl
    ld a, $FF
    call VPUT
    xor a
    call VPUT
    dec b
    jr nz, .bl
.n
    pop hl
    ld de, $0040
    add hl, de
    ld d, h
    ld e, l
    pop hl
    inc hl
    pop bc
    dec b
    jr nz, .r
    ret

; 右下の窓：L レベル・名前（タイル 71-74）・♂♀（75）・種族名（担当NM の 7D:01、D=3）
DrawSide:
    ld de, SideWin
    call L_DrawWin
    call CurIdx
    push af
    call GetInfo
    ld hl, $9710
    ld de, GXBUF
    call L_Name
    ld a, [GXBUF+8]
    and 1
    add a, $A7
    ld hl, $9750
    call $41A1          ; L_Char
    ld hl, $012A
    call L_Buf
    ld a, $DE
    ld [hl+], a
    ld a, [GXBUF+9]
    call Put2
    pop af
    ld e, a
    ld d, 3
    ld hl, $7D01
    rst $10
    ret

; ---------------------------------------------------------------- 01:06 の代わり（全部の記録：覚えている特技を並びから消して詰める）
; 元の 01:4685 と同じく 記録+00≠0 の全部。FB/FC の形を保ち、空になった × ・忘れた特技 の FB/FC は消す。重なりも消す。
; 作業に C0A0-C0B8（元の 01:46D6 と同じ所）を使う
DEF NTMP EQU $C0A0
Norm:
    ld hl, REC
    ld c, 0
.r
    ld a, [hl]
    or a
    jr z, .n
    push hl
    push bc
    call NormOne
    pop bc
    pop hl
.n
    ld de, $95
    add hl, de
    inc c
    ld a, c
    cp 20
    jr nz, .r
    ret

; HL=記録の先頭、E=さらに消す特技（FF＝なし）
NormOneE:
    ld a, e
    jr NormOne.go
NormOne:
    ld a, $FF
.go
    ld [NTMP+25], a     ; 消す特技
    push hl
    ld de, $31
    add hl, de
    push hl
    ld de, NTMP
    ld b, 25
.c
    ld a, [hl]
    ld [de], a
    ld [hl], $FF
    inc hl
    inc de
    dec b
    jr nz, .c
    pop hl              ; HL = 書く所（記録+31）
    pop de              ; DE = 記録の先頭
    push de
    ld a, e             ; 覚えている特技 = 記録+29
    add a, $29
    ld [NTMP+26], a
    ld a, d
    adc a, 0
    ld [NTMP+27], a
    xor a
    ld [NTMP+28], a     ; いまの部分 0 ○ 1 × 2 忘れた
    ld [NTMP+29], a     ; FB/FC を書いたか（bit1 ×・bit2 忘れた）
    ld [NTMP+30], a     ; 元の並びに FB/FC があるか（なければ NMarked を飛ばす。元のゲームの並びは いつも こちら）
    push hl
    ld hl, NTMP
    ld b, 25
.fm
    ld a, [hl+]
    cp MARKX
    jr z, .fm1
    cp MARKF
    jr nz, .fm2
.fm1
    ld [NTMP+30], a
.fm2
    dec b
    jr nz, .fm
    pop hl
    ld de, NTMP
    ld b, 25
.l
    ld a, [de]
    inc de
    push bc
    cp MARKX
    jr nz, .m1
    ld a, 1
    ld [NTMP+28], a
    jr .nx
.m1
    cp MARKF
    jr nz, .m2
    ld a, 2
    ld [NTMP+28], a
    jr .nx
.m2
    cp $DA
    jr nc, .nx
    ld c, a
    ld a, [NTMP+25]
    cp c
    jr z, .nx
    call NKnown         ; 覚えていれば消す
    jr z, .nx
    ld a, [NTMP+28]
    or a
    jr nz, .xf
    call NMarked        ; ○ は元のとおり（重なりも そのまま）。ただし ×・忘れた特技にもあれば消す
    jr z, .nx
    jr .put
.xf
    call NWritten       ; ×・忘れた特技は 重なりを消す
    jr z, .nx
    ld a, [NTMP+28]
    ld b, MARKX
    ld c, 2
    dec a
    jr z, .mk
    ld b, MARKF
    ld c, 4
.mk
    ld a, [NTMP+29]
    and c
    jr nz, .put0
    ld a, [NTMP+29]
    or c
    ld [NTMP+29], a
    ld [hl], b
    inc hl
.put0
    dec de
    ld a, [de]
    inc de
    ld c, a
.put
    ld [hl], c
    inc hl
.nx
    pop bc
    dec b
    jr nz, .l
    pop hl
    ret

; C=特技 → Z なら 元の並び（NTMP）の FB/FC より後ろにある。HL・DE・C は こわさない
NMarked:
    ld a, [NTMP+30]
    or a
    jr nz, .go
    inc a               ; NZ
    ret
.go
    push hl
    ld hl, NTMP
    ld b, 25
.s
    ld a, [hl+]
    cp MARKX
    jr z, .f
    cp MARKF
    jr z, .f
    dec b
    jr nz, .s
    jr .no
.f
    dec b
    jr z, .no
.l
    ld a, [hl+]
    cp c
    jr z, .y
    dec b
    jr nz, .l
.no
    or 1
.y
    pop hl
    ret

; C=特技 → Z なら 覚えている（[NTMP+26] の8つ）。HL・DE・C は こわさない
NKnown:
    push hl
    ld a, [NTMP+26]
    ld l, a
    ld a, [NTMP+27]
    ld h, a
    ld b, 8
.l
    ld a, [hl+]
    cp c
    jr z, .y
    dec b
    jr nz, .l
    or 1
.y
    pop hl
    ret
; C=特技 → Z なら もう書いた（記録+31 から HL の前まで）。HL・DE・C は こわさない
NWritten:
    push hl
    push de
    ld a, [NTMP+26]
    add a, 8
    ld e, a
    ld a, [NTMP+27]
    adc a, 0
    ld d, a             ; DE = 記録+31
.l
    ld a, e
    cp l
    jr nz, .c
    ld a, d
    cp h
    jr z, .no
.c
    ld a, [de]
    inc de
    cp c
    jr nz, .l
    pop de
    pop hl
    xor a
    ret
.no
    pop de
    pop hl
    or 1
    ret

; ---------------------------------------------------------------- 51:5AA4 から：E = 忘れた特技（CAC0 の子）
; 並びを整えたうえで、忘れた特技の終わり（いちばん新しい）に足す。6 をこえたら いちばん古いものを消す。
; 25バイトに入らなければ 古いものを消し、それでも入らなければ あきらめる
AddForget:
    ld a, e
    cp $DA
    ret nc
    push de
    ld a, [$CAC0]
    ld hl, REC
    call RECIDX
    pop de
    push hl
    call NormOneE       ; E を どこからも消して詰める
    pop hl
    ld de, $31
    add hl, de          ; HL = 並び
    ld a, [NTMP+25]
    ld c, a
.retry
    ; 忘れた特技の数・使っている長さ
    push hl
    ld b, 0             ; 使っている長さ
    ld e, $FF           ; FC の場所（なければ FF）
    ld d, 0             ; 忘れた特技の数
.l
    ld a, [hl+]
    cp $FF
    jr z, .e
    cp MARKF
    jr nz, .l2
    ld e, b
    jr .l3
.l2
    ld a, e
    cp $FF
    jr z, .l3
    inc d
.l3
    inc b
    ld a, b
    cp 25
    jr nz, .l
.e
    pop hl
    ; 足したあとの長さ = B + 1（FC がなければ +2）
    ld a, e
    cp $FF
    ld a, b
    jr nz, .h
    inc a
.h
    inc a
    cp 26
    jr nc, .drop
    ld a, d
    cp MAXF
    jr nc, .drop
    ; 足す
    push hl
    ld a, b
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, e
    cp $FF
    jr nz, .w
    ld [hl], MARKF
    inc hl
.w
    ld [hl], c
    pop hl
    ret
.drop                   ; いちばん古い忘れた特技（FC のすぐあと）を消す
    ld a, d
    or a
    ret z               ; 消せるものがない：あきらめる
    push hl
    ld a, e
    inc a
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a             ; HL = 消す所
    ld a, 24
    sub e               ; うしろの数（消す所から 並びの終わりまで -1）
    dec a
    ld b, a
.s
    ld a, b
    or a
    jr z, .s2
    inc hl
    ld a, [hl-]
    ld [hl+], a
    dec b
    jr .s
.s2
    ld [hl], $FF
    pop hl
    ld a, d
    cp 1
    jr nz, .retry
    ; 忘れた特技が無くなった：FC も消す
    push hl
    ld a, e
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld [hl], $FF
    pop hl
    jp .retry

; ---------------------------------------------------------------- 手持ちの「とくぎの つかいかた」（担当K、SRAM BFF8-）
; A=枠（0〜7）：PICK の子が 設定の持ち主なら その枠を ふつう（0）に
ClearPref:
    ld [TMPK], a
    ld a, [PICK]
    call PrefSlot       ; Z でなければ 持ち主でない。A=手持ちの枠
    ret nz
    add a, a
    add a, LOW($BFF8)
    ld l, a
    ld h, HIGH($BFF8)
    ld a, [TMPK]
    cp 4
    jr c, .lo
    inc l
    sub 4
.lo
    add a, a
    ld b, a             ; ずらす数
    ld c, $FC
    or a
    jr z, .m
.s
    rlc c
    dec b
    jr nz, .s
.m
    push bc
    push hl
    call $24BD          ; A=[HL]（SRAM）
    pop hl
    pop bc
    and c
    jp $24CD            ; [HL]=A

; A=記録の番号 → Z なら 設定の持ち主（記録+0B bit2-3 = 手持ちの枠+1 で、その枠の記録がこの子）。A=枠
PrefSlot:
    ld c, a
    ld hl, REC + $0B
    call RECIDX
    ld a, [hl]
    and $0C
    jr z, .no
    rrca
    rrca
    dec a
    ld b, a             ; 枠
    ld hl, $CA8D
    cp [hl]
    jr nc, .no
    inc hl
    add a, l
    ld l, a
    ld a, 0
    adc a, h
    ld h, a
    ld a, [hl]
    cp c
    jr nz, .no
    ld a, b
    cp a                ; Z
    ret
.no
    or 1
    ret

; ---------------------------------------------------------------- 窓と字
ListWin:                ; 0A:7574 と同じ（だれを）
    dw $0040
    db $FA, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $92, $93, $94, $E0, $FF, $D8
    db $EC, $EB, $EB, $EB, $EB, $EB, $ED, $D8
    db $FE, $E0, $61, $62, $63, $64, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $65, $66, $67, $68, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $69, $6A, $6B, $6C, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $6D, $6E, $6F, $70, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $FD, $D9
ListCur:
    dw $0185, $00A1, $00E1, $0121, $0161, $FFFF

SideWin:                ; 担当GX の SideWin と同じ
    dw $0109
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $E0, $E0, $E0, $71, $72, $73, $74, $75, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9

SkWin:                  ; 行0・列0、20列×13行：行1 名前 L、行2 ○おぼえる ×おぼえない、行3 線、行4〜11 特技
    dw $0000
    db $FA, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $EF, $FB, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    db $EC, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $EB, $ED, $D8
    REPT 8
    db $FE, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $FF, $D8
    ENDR
    db $FC, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $EE, $FD, $D9
SkCur:                  ; はじめはページの場所（使わない）
    dw $019C, $0081, $00C1, $0101, $0141, $FFFF   ; 1つ目（ページの数字）は 画面の外の列 28（0A のページの処理が書く。ページは PutPage で描く）

LegendMap:              ; ○おぼえる ×おぼえない
    db T_MO, T_LG, T_LG+1, T_LG+2, T_LG+3, $E0, T_MX, T_LG, T_LG+1, T_LG+2, T_LG+4, T_LG+5

GlyO:                   ; ○・×（16バイトずつ。地の色 1、字の色 3）
    db $FF,$00, $FF,$3C, $FF,$42, $FF,$42, $FF,$42, $FF,$42, $FF,$3C, $FF,$00
    db $FF,$00, $FF,$42, $FF,$24, $FF,$18, $FF,$18, $FF,$24, $FF,$42, $FF,$00

sLegend: STR_LEGEND
sWasu:   STR_WASU
sSlash:  STR_SLASH

DEF M_WHO  EQU 0
DEF M_HELP EQU 1
DEF M_NONE EQU 2
DEF M_REP  EQU 3
MsgGroups:
    dw MsgList
MsgList:
    dw MsgWho, MsgHelp, MsgNone, MsgRep
MsgWho:  MSG_WHO
MsgHelp: MSG_HELP
MsgNone: MSG_NONE
MsgRep:  MSG_REP

INCLUDE "F6_tabs.inc"
SkEnd::
