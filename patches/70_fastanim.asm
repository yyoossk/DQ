; 担当H：15 戦闘の演出を短く（FLAG_FASTANIM = SRAM BFF0 bit0）
;          41 B を押している間は戦闘を早送り（いつでも）
;          42 戦闘のコマンドに「オート」（5つ目の項目）。選ぶと戦闘が終わるまで毎ターン コマンドの窓を出さずに
;             たたかう で進む（50:50ED → AutoTurn）。START を押すとやめて、次のターンからコマンドの窓に戻る（B は早送りだけ）
; バンク68 と、バンク50 の末尾の空き（50:7E00-7EFF）を使う。

DEF CACHE    EQU $DE90   ; 戦闘中の設定の写し（0 / EXTRA）
DEF FLAG2    EQU $DE91   ; 足した回の印（HP・MP 表示の書き直しを省く）
DEF AUTO     EQU $DE93   ; 0=なし 2=オート中（オートを選んだターンから、勝つ・負ける・逃げる・START を押すまで）
DEF EXTRA    EQU 2       ; 設定オンで 1フレームに足す回数（3倍）
DEF EXTRA_B  EQU 3       ; B を押している間に足す回数（4倍）
DEF LYLIMIT  EQU 120

; ---------------------------------------------------------------- バンク68
SECTION "H_68", ROMX[$4000], BANK[$68]
    db $68
    dw ModeBattle   ; 00 00:032F から（モード2の毎回の処理）
    dw Step         ; 01 VBlank の中（00:3FF4 から）
    dw DrawExt      ; 02 オートの窓の右側を描く
    dw ClearExt     ; 03 消す
    dw AutoPick     ; 04 オート中のターンの始め（50:AutoTurn から）：たたかう を A で選んだのと同じにする
    dw BlankCmd     ; 05 担当V3：コマンドの窓の字（行14・16 の列1〜11）を空白に（担当Q の たたかう→めいれい の指示の窓の前）
    dw BlankSub     ; 06 担当V3：めいれい の指示の窓（こうげき／とくぎ／ぼうぎょ、行12・14・16 の列1〜5）の字を空白に（1匹目で B → コマンドの窓へ戻る前）

; 00:032F：設定を読んでから元の 50:00 へ
ModeBattle:
    xor a
    ld [AUTO], a        ; 戦闘の始まりでオートを消す（格闘場の次の試合なども ふつうに始まる）
    xor a               ; QA3：FLAG2 は電源を入れた直後はゴミ（0 以外だと上の HP・MP 表示がずっと書き直されない）
    ld [FLAG2], a
    ld [$DE92], a       ; 担当SC：えらんだ敵（SCSEL）・えらんでいる間（SCPICK）を消す
    ld [$DE87], a
    ld hl, $BFF0
    call $24BD          ; SRAM 1バイト読む
    and $01
    jr z, .w
    ld a, EXTRA
.w  ld [CACHE], a
    ld hl, $5000
    rst $10
    ret

; VBlank の中、元の 04BB のあと
Step:
    ld a, [$C88A]
    cp 2
    jr z, .inbattle
    xor a
    ld [AUTO], a        ; 戦闘の外ではオートを消す
    ret
.inbattle
    ; オート中（AUTO≠0）に START を押したら やめる（次のターンからコマンドの窓に戻る）。A・B（早送り）では やめない
    ; START は元のゲームでは コマンドの窓（50:5114・51EE）で上の表示を切り替えるだけ。オート中は窓を出さないので空いている
    ld a, [AUTO]
    or a
    jr z, .speed
    ld a, [$C842]
    bit 3, a
    jr z, .speed
    xor a
    ld [AUTO], a
.speed
    ld a, [$C842]
    bit 1, a            ; B を押している
    ld a, EXTRA_B
    jr nz, .cnt
    ld a, [CACHE]
.cnt
    or a
    ret z
    ld b, a
    ; 文章の「止まる」待ち（FB xx → C835、FC xx → C836）も同じ割合で縮める（1 より小さくしない）
    ld hl, $C835
    call Shrink
    ld hl, $C836
    call Shrink
.loop
    ld a, [$D9EC]       ; 行動の場面だけ
    cp 7
    ret nz
    ld a, [$C825]       ; 文章を出している間は足さない
    or a
    ret nz
    ld a, [$C88E]       ; 場面の切り替え待ち
    or a
    ret nz
    ldh a, [$FF44]
    cp LYLIMIT
    ret nc
    xor a               ; 「押した」を二重に読ませない
    ld [$C846], a
    ld [$C847], a
    ld [$C84A], a
    ld [$C84B], a
    ldh [$FFCB], a
    push bc
    ld a, 1
    ld [FLAG2], a
    di
    call $04BB          ; 戦闘の1フレーム分
    ei
    xor a
    ld [FLAG2], a
    pop bc
    dec b
    jr nz, .loop
    ret

; HL=画面の位置（行*32+列）、A=タイル：画面バッファ C500 と VRAM の両方に書く
PutCell:
    push hl
    push af
    push hl
    ld a, l             ; 50:6C5F と同じ計算：HL → VRAM の場所
    and $1F
    ld c, a
    ld a, l
    and $E0
    ld l, a
    ld a, [$D9F8]
    add l
    ld l, a
    ld a, [$D9F9]
    adc h
    and $03
    ld h, a
    ld a, [$D9F9]
    and $FC
    or h
    ld h, a
    ld a, l
    and $E0
    ld b, a
    ld a, l
    add c
    and $1F
    or b
    ld l, a
    pop de              ; DE = 画面の位置
    pop af
    push af
    call $1E80
    ld a, d
    add $C5
    ld h, a
    ld l, e
    pop af
    ld [hl], a
    pop hl
    ret

; DE=表（位置2バイト・タイル1バイト、位置 FFFF で終わり）
PutList:
    ld a, [de]
    ld l, a
    inc de
    ld a, [de]
    ld h, a
    inc de
    and l
    cp $FF
    ret z
    ld a, [de]
    inc de
    push de
    call PutCell
    pop de
    jr PutList

DrawExt:
    ; 「オート」の文字をタイル D1-D3 に描く（担当R が D4-D6 から移した：D4-D6 は元のゲームが
    ; 戦闘の始めに「は・い・え」を読み込んでおく所で、格闘場の「にげる」の はい／いいえ が化けた。
    ; B0-D3 は下の窓の文章用で、コマンドの窓が出ている間は表示されず、次の文章の始めに 00:08DE で
    ; 全部消してから描き直される）
    ld hl, $C827
    ld a, [hl+]
    ld [SaveW], a
    ld a, [hl+]
    ld [SaveW+1], a
    ld a, [hl+]
    ld [SaveW+2], a
    ld a, [hl]
    ld [SaveW+3], a
    ld a, $E0           ; 担当SC：「なかま」（CE-D0）と「オート」（D1-D3）を続けて 8CE0 から
    ld [$C827], a
    ld a, $8C
    ld [$C828], a
    ld a, 1
    ld [$C829], a
    ld a, 6
    ld [$C82A], a
    xor a
    ld [$C822], a
    ld [$C823], a
    ld de, StrGroups
    call $0568
    call $05BA
    ld hl, $C827
    ld a, [SaveW]
    ld [hl+], a
    ld a, [SaveW+1]
    ld [hl+], a
    ld a, [SaveW+2]
    ld [hl+], a
    ld a, [SaveW+3]
    ld [hl], a
    ld de, ExtOn
    jp PutList

; 担当V3：たたかう で めいれい の指示を聞くとき（担当Q の FightHook）、元のゲームは名前・こうげき／とくぎ／ぼうぎょ の窓の字を
; コマンドの窓の字と同じタイルに描くので、窓が出るまでの約10コマ「たたかう」が「たたきう」、「さくせん」が「さくせと」に化けて見えた。
; 先にコマンドの窓の字を消しておく（VRAM だけ。枠はそのまま。元のゲームが このあと窓を描き直す）
BlankCmd:
    ld de, CmdBlank
    jr PutListV

; 担当V3：めいれい の指示の窓から B でコマンドの窓へ戻るとき、元のゲームは コマンドの窓の字を 指示の窓の字と同じタイルに描くので、
; コマンドの窓が出るまで「こうげき」「とくぎ」が「こうげか」「んくず」に化けて見えた。先に指示の窓の字を消す
BlankSub:
    ld de, SubBlank
    ; VRAM だけに書く（C500 は字のまま：担当J のゲージは C500 の行12 が空白かを見るので、空いた窓の中にゲージが出ないように。
    ; このあと元のゲームが C500 を作り直して写す）
PutListV:
    ld a, [de]
    ld l, a
    inc de
    ld a, [de]
    ld h, a
    inc de
    and l
    cp $FF
    ret z
    ld a, [de]
    inc de
    push de
    call PutCellV
    pop de
    jr PutListV

; PutCell の VRAM だけ書く形
PutCellV:
    push hl
    push af
    ld a, l
    and $1F
    ld c, a
    ld a, l
    and $E0
    ld l, a
    ld a, [$D9F8]
    add l
    ld l, a
    ld a, [$D9F9]
    adc h
    and $03
    ld h, a
    ld a, [$D9F9]
    and $FC
    or h
    ld h, a
    ld a, l
    and $E0
    ld b, a
    ld a, l
    add c
    and $1F
    or b
    ld l, a
    pop af
    call $1E80
    pop hl
    ret

ClearExt:
    ld a, [$C500 + 13*32 + 19]
    cp $FB
    ret nz
    ld de, ExtOff
    jp PutList

DEF SaveW EQU $DE94     ; 4バイト

AutoPick:
    ld hl, $C8DA
    ld a, $80           ; たたかう（決めた印 bit7）
    ld [hl+], a
    xor a
    ld b, 7             ; C8DB-C8E1 を 0（50:514F と同じ）
.c  ld [hl+], a
    dec b
    jr nz, .c
    ld [$D9F5], a
    ld a, 3
    ld [$D9F4], a       ; 状態3（50:51EE、C8DA で分かれる）へ。D9F4：1=窓を描く 50:50ED 2=カーソル 50:5114
    ret

StrGroups: dw StrList
StrList:   dw StrAuto
StrAuto:   db $39, $29, $43, $5E, $9C, $6F, $F0      ; なかま（担当SC）オート

MACRO CELL      ; 行, 列, タイル
    dw (\1) * 32 + (\2)
    db \3
ENDM

ExtOn:
    CELL 13, 12, $EF
    FOR XX, 13, 19
    CELL 13, XX, $EF
    ENDR
    CELL 13, 19, $FB
    FOR YY, 14, 17
    CELL YY, 12, $E0
    CELL YY, 19, $FF
    ENDR
    CELL 14, 14, $D1
    CELL 14, 15, $D2
    CELL 14, 16, $D3
    CELL 16, 14, $CE    ; 担当SC：なかま
    CELL 16, 15, $CF
    CELL 16, 16, $D0
    CELL 17, 12, $EE
    FOR XX, 13, 19
    CELL 17, XX, $EE
    ENDR
    CELL 17, 19, $FD
    dw $FFFF

CmdBlank:
    FOR XX, 1, 12
    CELL 14, XX, $E0
    CELL 16, XX, $E0
    ENDR
    dw $FFFF

SubBlank:
    FOR XX, 1, 6
    CELL 12, XX, $E0
    CELL 14, XX, $E0
    CELL 16, XX, $E0
    ENDR
    dw $FFFF

ExtOff:
    CELL 13, 12, $FB
    CELL 17, 12, $FD
    FOR YY, 14, 17
    CELL YY, 12, $FF
    ENDR
    FOR YY, 13, 18
    FOR XX, 13, 20
    CELL YY, XX, $E0
    ENDR
    ENDR
    dw $FFFF

; [HL] が 1 より大きければ B だけ減らす（1 より小さくしない）。B は壊さない
Shrink:
    ld a, [hl]
    cp 2
    ret c
    sub b
    jr c, .one
    jr nz, .st
.one
    ld a, 1
.st
    ld [hl], a
    ret

; ---------------------------------------------------------------- バンク50 の末尾
SECTION "H_50", ROMX[$7E00], BANK[$50]
; 50:5130 の ld hl,$C8DA / call $6EF6 の代わり（毎フレーム、コマンドをえらぶ間）
; 担当SC：中身（窓の右側を描く・カーソルを動かす・A の処理）は 73:01 CmdCore へ移した（バンク50 に空きがないため）。
;   6つ目の項目「なかま」（番号5、行16列13）を足した。ここではカーソルを描くだけ
CmdCursor:
    ld hl, $7301
    rst $10
    ld hl, $C8DA
    ld a, [hl]
    ld de, Pos5
    jp $6F15

Pos5:     dw $01C1, $0201, $01C7, $0207, $01CD, $020D, $FFFF

; 50:50ED（ターンの始め：コマンドの窓を描く D9F4=1）の ld hl,$5505 / rst $10 の代わり
; オート中は窓を描かず、たたかう を A で選んだのと同じにして D9F4=3（50:51EE、C8DA で分かれる）へ
AutoTurn:
    ld a, [AUTO]
    or a
    ld hl, $5505
    jr nz, .auto
    rst $10
    ret
.auto
    pop af              ; 50:50F1（窓を描く続き）へは戻らない
    rst $10
    call $6E16
    call $7014
    call $707C
    call $6D56
    ld hl, $6804        ; 68:04 AutoPick（たたかう を選んだことにする）
    jp $0010

