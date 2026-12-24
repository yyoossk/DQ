; 担当L：119 同じ道具をまとめて持つ（バンク6B）
;  持ち物 CA51-CA64（20枠、FF=空き）はそのまま。枠ごとの「個数-1」を WRAM DEED-DF00 に置く（セーブされない所）。
;  セーブのときに SRAM の C200（当たり判定の地図）の写し BEC8- の各行の使われていない 10〜15 バイトめ（行0〜3）へ書き、
;  ロードのときに そこから戻して 0 に戻す（元のゲームの C200 は 1行16バイトのうち 10バイトしか使わず、残りはいつも 0。
;  なので元のセーブを読むと 個数-1=0＝1こ）。
;  ※ WRAM D8A0 は町の人の表 D7D2-D8D2（0B:471B で地図ごとに消して作り直す）の中だったので使えない
;  1枠 99こ まで。あずかりじょ（CA65-）は元のまま 1枠1こ。
;  rst $10 の決まり：A・HL・BC は壊れる。渡せるのは DE だけ。
INCLUDE "A1_tiles.inc"

DEF ITEMS  EQU $CA51
DEF CNT    EQU $DEED       ; 20バイト（DEED-DF00）
DEF STASH  EQU $BEC8       ; SRAM の C200 の写し（16バイト×16行）
DEF NSLOT  EQU 20
DEF MAXC   EQU 98          ; 個数-1 の上限（99こ）
DEF D665   EQU $D665       ; お店・あずかりじょの「種類ごとの数」の表
DEF rSTAT  EQU $FF41
DEF rVBK   EQU $FF4F

SECTION "tbl", ROMX[$4003], BANK[$6B]
    dw Compact          ; 01 詰める（E=使っている枠の数）
    dw AddOne            ; 02 E=道具 を1こ足す → D=0 できた / FF いっぱい（E はそのまま）
    dw RemoveItem       ; 03 E=道具 を1こ減らす → D=0 できた / FF なかった（E はそのまま）
    dw RemoveSlot       ; 04 E=枠 の道具を1こ減らす → E=その道具（空きなら FF）
    dw Normalize        ; 05 同じ道具の枠をまとめて詰める → E=枠の数
    dw Sort             ; 06 ならべかえ（番号順、まとめる）
    dw Room             ; 07 D=道具 E=数 → E=0 持てる / 1 持てない
    dw AddN             ; 08 D=道具 E=数 だけ足す
    dw TakeAll          ; 09 E=道具 を全部とる → E=とった数（255まで）
    dw BuildCounts      ; 0A E=1 うれる物だけ / 0 全部：D665[道具] に個数を足す
    dw DrawRowMenu      ; 0B フィールドのどうぐの一覧の1行（DE=枠の場所）
    dw DrawRowBattle    ; 0C 戦闘のどうぐの一覧の1行（DE=枠の場所）
    dw NewGame          ; 0D はじめから：持ち物を空に、個数を0に
    dw CanAdd1          ; 0E E=道具 を1こ持てるか → D=0 持てる / FF 持てない
    dw SaveCounts       ; 0F セーブ（00:24F7）で C200 を写したあと：個数を SRAM へ
    dw LoadCounts       ; 10 ロード（00:2581）で C200 を戻したあと：個数を WRAM へ
    dw CanTakeAny       ; 11 QA3：あずかりじょの ひきだす→もちもの：1つでも持てる物があるか → E=0 ある / 1 ない
    dw ScriptRoom       ; 12 QA3：台本 FF2C（持ち物がいっぱいなら飛ぶ）→ E=0 もらえる / 1 いっぱい

SECTION "code", ROMX[$4200], BANK[$6B]

; A=枠 → HL=ITEMS+枠
IPtr:
    add LOW(ITEMS)
    ld l, a
    ld h, HIGH(ITEMS)
    ret
; A=枠 → HL=CNT+枠
CPtr:
    add LOW(CNT)
    ld l, a
    ld a, HIGH(CNT)
    adc 0
    ld h, a
    ret

; A が空き（00 か FF）なら Z
IsEmpty:
    or a
    ret z
    cp $FF
    ret

; ---- 01 詰める
Compact:
    ld bc, 0                ; B=読む枠 C=書く枠
.lp
    ld a, b
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .skip
    ld e, a
    ld a, b
    call CPtr
    ld d, [hl]
    ld a, c
    call IPtr
    ld [hl], e
    ld a, c
    call CPtr
    ld [hl], d
    inc c
.skip
    inc b
    ld a, b
    cp NSLOT
    jr c, .lp
    ld e, c
.fill
    ld a, c
    cp NSLOT
    ret nc
    call IPtr
    ld [hl], $FF
    ld a, c
    call CPtr
    ld [hl], 0
    inc c
    jr .fill

; ---- 0D はじめから
NewGame:
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld [hl], $FF
    ld a, c
    call CPtr
    ld [hl], 0
    inc c
    ld a, c
    cp NSLOT
    jr c, .lp
    ; 担当V1：その冒険だけの記録（SRAM、チェックサムの外）を消す。せっていの値（BFF0・BFF2-BFF6 の せってい のビット）は残す。
    ; 前は残ったままで、はじめから（記録が消えたあとも）たびだちのとびら に入ると 前の冒険の「NNかいから すすみますか？」が出た
    ld hl, $BFDC          ; BFDC-BFEC 扉ごとの いちばん深い階（担当GT2）・BFEE bit0 Mクラス優勝（担当BT）・BFEF SELECT の道具（担当O）
.sr
    xor a
    ld a, l
    cp $ED
    ld a, 0
    jr nz, .w
    ld a, $C6             ; BFED＝今の形のしるし（B0_gate.asm FPMAGICV）
.w  call $24CD
    inc l
    ld a, l
    cp $F0
    jr c, .sr
    xor a
    ld l, $F1             ; BFF1 生まれた子のしるし（担当SK）
    call $24CD
    ld l, $F8             ; BFF8-BFFD とくぎの つかいかた（担当K 218/221。手持ちの枠×特技ごとの値＝その冒険のデータ）を 0＝ふつう に
.sk
    call $24CD
    inc l
    ld a, l
    cp $FE
    ld a, 0
    jr c, .sk
    ld l, $F6             ; BFF6 bit6 うつしみの説明を聞いた（担当OM）
    call $24BD
    and $BF
    jp $24CD

; A=枠 → HL=SRAM/WRAM の C200 の写しの置き場（行 枠/6、列 10+枠%6）
StashOfs:
    ld c, 0
.d
    cp 6
    jr c, .e
    sub 6
    inc c
    jr .d
.e
    add 10
    ld l, a
    ld a, c
    swap a
    add l
    ld l, a
    ld h, 0                 ; HL = 行*16 + 列
    ret

; ---- 0F セーブ：個数を SRAM の C200 の写しの空き（BEC8+行*16+10〜15）へ
SaveCounts:
    ld a, $0A
    ld [$0100], a
    ld b, 0
.lp
    ld a, b
    call StashOfs
    ld de, STASH
    add hl, de
    push hl
    ld a, b
    call CPtr
    ld a, [hl]
    pop hl
    ld [hl], a
    inc b
    ld a, b
    cp NSLOT
    jr c, .lp
    xor a
    ld [$0100], a
    ret

; ---- 10 ロード：C200 の空きから個数を戻して、C200 の空きは 0 に戻す
LoadCounts:
    ; QA3（55）：扉の中のセーブから「つづき」で戻ったとき、1かい の目安Lv の文をもう一度出さない。
    ;  担当M（B0_gate.asm）の GSTATE=DEE0 を 2（すんだ）、GKEY=DEE1 を 2 xor $5A にする。扉の外では GateTick が 0 に戻す
    ld a, 2
    ld [$DEE0], a
    xor $5A
    ld [$DEE1], a
    xor a
    ld [$DEE4], a           ; GTGT（状態2 の間は $A5 が「SELECT を押した」しるし。ゴミで一覧が出ないように）
    ld b, 0
.lp
    ld a, b
    call StashOfs
    ld de, $C200
    add hl, de
    ld e, [hl]
    ld [hl], 0
    ld a, b
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr nz, .item
    ld e, 0                 ; 空きの枠は 0
.item
    ld a, e
    cp MAXC+1
    jr c, .ok
    ld e, MAXC
.ok
    ld a, b
    call CPtr
    ld [hl], e
    inc b
    ld a, b
    cp NSLOT
    jr c, .lp
    ret

; ---- 0E 1こ持てるか（E=道具）→ D=0/FF
CanAdd1:
    ld a, e
    call IsEmpty
    jr z, .ok
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .ok               ; 空きの枠がある
    cp e
    jr nz, .nx
    ld a, c
    call CPtr
    ld a, [hl]
    cp MAXC
    jr c, .ok               ; 同じ道具の枠に まだ入る
.nx
    inc c
    ld a, c
    cp NSLOT
    jr c, .lp
    ld d, $FF
    ret
.ok
    ld d, 0
    ret

; ---- 11 QA3：ひきだす→もちもの の入口（元 09:5541 は「持ち物の枠が20」だけで いっぱい と断っていた）
;  あずかりじょ CA65-CA8C の どれか1つでも 1こ持てれば E=0、なければ E=1
CanTakeAny:
    ld b, 0
.lp
    ld a, b
    add LOW($CA65)
    ld l, a
    ld h, HIGH($CA65)
    ld e, [hl]
    push bc
    call CanAdd1
    pop bc
    ld a, d
    or a
    jr nz, .nx
    ld a, e
    call IsEmpty
    jr nz, .ok              ; 空きの枠ではない道具が持てる
.nx
    inc b
    ld a, b
    cp 40
    jr c, .lp
    ld e, 1
    ret
.ok
    ld e, 0
    ret

; ---- 12 QA3：台本の命令 FF2C（04:6064、持ち物の枠が20なら ラベルへ飛ぶ）の判定
;  枠が20未満なら E=0。20なら、このあとの台本（最大12語）から「FF2A 道具」を探し、その道具が重ねて持てれば E=0。
;  見つからない・ほかの命令（飛ぶ・別のもらい方）に当たったら 元のとおり E=1。台本の読む位置 D8D5/D8D6 は元に戻す
ScriptRoom:
    ld b, 0
    ld c, 0
.cnt
    ld a, c
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .cn
    inc b
.cn
    inc c
    ld a, c
    cp NSLOT
    jr c, .cnt
    ld a, b
    cp NSLOT
    jr c, .room
    ld a, [$D8D5]
    ld l, a
    ld a, [$D8D6]
    ld h, a
    push hl                 ; 元の位置（ラベルの語）
    ld e, 12
.scan
    call NextWord           ; BC = 次の語
    ld a, b
    cp $FF
    jr nz, .next            ; 文（メッセージ）
    ld a, c
    cp $2A
    jr z, .give
    cp $FF                  ; FFFF（文の終わり）
    jr z, .next
    cp $07                  ; 窓を開く（後ろに文）
    jr z, .next
    cp $06                  ; 窓を閉じる
    jr z, .next
    jr .full                ; ほかの命令
.next
    dec e
    jr nz, .scan
.full
    pop hl
    call SetPos
    ld e, 1
    ret
.give
    call NextWord           ; C = 道具
    ld e, c
    call CanAdd1
    pop hl
    call SetPos
    ld a, d
    or a
    ld e, 1
    ret nz
.room
    ld e, 0
    ret

SetPos:
    ld a, l
    ld [$D8D5], a
    ld a, h
    ld [$D8D6], a
    ret

; 台本の位置を1語進めて、その語を BC に（04:71EF と同じ読み方）。E は残す
NextWord:
    push de
    ld a, [$D8D5]
    add 1
    ld [$D8D5], a
    ld a, [$D8D6]
    adc 0
    ld [$D8D6], a
    ld a, [$D8D4]           ; 担当B の自作台本（04:7F00 と同じ）
    bit 7, a
    ld hl, $6205
    jr nz, .rd
    ld a, [$D8D3]
    ld hl, $0C00
    cp $06
    jr c, .rd
    ld hl, $0D00
    cp $20
    jr c, .rd
    ld hl, $0E00
    cp $40
    jr c, .rd
    ld hl, $0F00
.rd
    rst $10
    pop de
    ret

; ---- 02 1こ足す（E=道具）→ D=0/FF
AddOne:
    ld a, e
    call IsEmpty
    jr z, .ok
    ld c, 0                 ; まず同じ道具で まだ入る枠
.f
    ld a, c
    call IPtr
    ld a, [hl]
    cp e
    jr nz, .fn
    ld a, c
    call CPtr
    ld a, [hl]
    cp MAXC
    jr nc, .fn
    inc [hl]
    jr .ok
.fn
    inc c
    ld a, c
    cp NSLOT
    jr c, .f
    ld c, 0                 ; なければ空きの枠
.g
    ld a, c
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .put
    inc c
    ld a, c
    cp NSLOT
    jr c, .g
    ld d, $FF
    ret
.put
    ld [hl], e
    ld a, c
    call CPtr
    ld [hl], 0
.ok
    ld d, 0
    ret

; ---- 03 道具を1こ減らす（E=道具）→ D=0/FF
RemoveItem:
    ld a, e
    call IsEmpty
    jr z, .no
    ld c, NSLOT             ; 後ろの枠から減らす（いっぱいの枠を残す）
.lp
    dec c
    ld a, c
    call IPtr
    ld a, [hl]
    cp e
    jr z, .found
    ld a, c
    or a
    jr nz, .lp
.no
    ld d, $FF
    ret
.found
    push de
    ld a, c
    call DecSlot
    pop de
    ld d, 0
    ret

; A=枠（道具が入っている）：個数を1減らす。0こになったら空きにして詰める
DecSlot:
    ld c, a
    call CPtr
    ld a, [hl]
    or a
    jr z, .last
    dec [hl]
    ret
.last
    ld a, c
    call IPtr
    ld [hl], $FF
    jp Compact

; ---- 04 枠の道具を1こ減らす（E=枠）→ E=道具（空きなら FF）
RemoveSlot:
    ld a, e
    cp NSLOT
    jr nc, .no
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .no
    push af
    ld a, e
    call DecSlot
    pop af
    ld e, a
    ret
.no
    ld e, $FF
    ret

; ---- 05 同じ道具の枠をまとめる（古いセーブの「やくそう」3枠なども1枠に）→ E=枠の数
Normalize:
    ld b, 0                 ; B=前の枠
.i
    ld a, b
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .inext
    ld e, a                 ; E=道具
    ld c, b                 ; C=後ろの枠
.j
    inc c
    ld a, c
    cp NSLOT
    jr nc, .inext
    call IPtr
    ld a, [hl]
    cp e
    jr nz, .j
    ; 前の枠の空き room = MAXC - CNT[b]
    ld a, b
    call CPtr
    ld a, MAXC
    sub [hl]
    jr z, .inext            ; 前の枠はいっぱい
    ld d, a                 ; D=room（1〜）
    ld a, c
    call CPtr
    ld a, [hl]
    inc a                   ; A=後ろの枠のこ数
    cp d
    jr z, .all
    jr c, .all
    ; 一部だけ移す：後ろ = こ数 - room（個数-1 にするので さらに -1）
    sub d
    dec a
    ld [hl], a
    ld a, b
    call CPtr
    ld [hl], MAXC
    jr .inext
.all
    ; 全部移す：前 += こ数、後ろは空きに
    push af
    ld [hl], 0
    ld a, c
    call IPtr
    ld [hl], $FF
    ld a, b
    call CPtr
    pop af
    add [hl]
    ld [hl], a
    jr .j
.inext
    inc b
    ld a, b
    cp NSLOT
    jr c, .i
    jp Compact

; ---- 06 ならべかえ（番号の小さい順、空きは後ろ）
Sort:
    call Normalize
    ld d, NSLOT
.pass
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld a, [hl+]
    cp [hl]
    jr c, .nx
    jr z, .nx
    ; 入れかえ
    ld b, [hl]
    ld [hl-], a
    ld [hl], b
    ld a, c
    call CPtr
    ld a, [hl+]
    ld b, [hl]
    ld [hl-], a
    ld [hl], b
.nx
    inc c
    ld a, c
    cp NSLOT-1
    jr c, .lp
    dec d
    jr nz, .pass
    ret

; ---- 07 D=道具 E=数 を持てるか → E=0 持てる / 1 持てない
Room:
    ld a, d
    call IsEmpty
    jr z, .ok
    ld b, 0                 ; B=入る数（255で止める）
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr nz, .notempty
    ld a, MAXC+1
    jr .addcap
.notempty
    cp d
    jr nz, .nx
    ld a, c
    call CPtr
    ld a, MAXC
    sub [hl]
    jr c, .nx
.addcap
    add b
    jr nc, .st
    ld a, $FF
.st
    ld b, a
.nx
    inc c
    ld a, c
    cp NSLOT
    jr c, .lp
    ld a, b
    cp e
    jr c, .no
.ok
    ld e, 0
    ret
.no
    ld e, 1
    ret

; ---- 08 D=道具 E=数 だけ足す
AddN:
    ld a, e
    or a
    ret z
.lp
    push de
    ld e, d
    call AddOne
    pop de
    dec e
    jr nz, .lp
    ret

; ---- 09 E=道具 を全部とる → E=とった数
TakeAll:
    ld b, 0
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld a, [hl]
    cp e
    jr nz, .nx
    ld [hl], $FF
    ld a, c
    call CPtr
    ld a, [hl]
    ld [hl], 0
    inc a
    add b
    jr nc, .st
    ld a, $FF
.st
    ld b, a
.nx
    inc c
    ld a, c
    cp NSLOT
    jr c, .lp
    push bc
    call Compact
    pop bc
    ld e, b
    ret

; ---- 0A お店（うる）・あずかりじょ（あずける）の一覧：D665[道具] に その道具の個数を足す
;  E=1：道具のデータ DA6D の bit0 が立っている物（うれない物）は数えない（元の 09:4C3F と同じ）
BuildCounts:
    ld c, 0
.lp
    ld a, c
    call IPtr
    ld a, [hl]
    call IsEmpty
    jr z, .nx
    ld b, a
    ld a, e
    or a
    jr z, .count
    ld a, b
    ld [$DA5E], a
    push bc
    push de
    ld hl, $0302            ; 道具のデータを DA62〜 に
    rst $10
    pop de
    pop bc
    ld a, [$DA6D]
    bit 0, a
    jr nz, .nx
.count
    ld a, c
    call CPtr
    ld a, [hl]
    inc a                   ; この枠のこ数
    push af
    ld a, b
    add LOW(D665)
    ld l, a
    ld a, 0
    adc HIGH(D665)
    ld h, a
    pop af
    add [hl]
    cp 100
    jr c, .st
    ld a, 99
.st
    ld [hl], a
.nx
    inc c
    ld a, c
    cp NSLOT
    jr c, .lp
    ret

; ---- 0B/0C 一覧の1行：名前を描いて、2こ以上なら右はしに「×N」を重ねる
DrawRowMenu:
    ld hl, VramMenu
    ld b, 5
    jr DrawRow
DrawRowBattle:
    ld hl, VramBattle
    ld b, 4
DrawRow:
    push de
    ; ページの中の何行目か k = 枠 - C8DC*B
    ld a, e
    sub LOW(ITEMS)
    ld c, a
    ld a, [$C8DC]
    ld e, a
    xor a
.mul
    dec b
    jr z, .mulend
    add e
    jr .mul
.mulend
    add e                   ; A = C8DC * (行の数)
    ld b, a
    ld a, c
    sub b                   ; A = k
    cp 5
    jr c, .kok
    xor a
.kok
    add a
    add l
    ld l, a
    ld a, 0
    adc h
    ld h, a
    ld a, [hl+]
    ld h, [hl]
    ld l, a                 ; HL = VRAM
    pop de
    push de
    push hl
    ; 名前を描く（元の 07:6873 / 50:6D8F と同じ）
    ld a, [de]
    cp $FF
    jr nz, .nm
    xor a
.nm
    ld [$C823], a
    ld a, 8
    ld [$C822], a
    ld a, [$C827]
    ld c, a
    ld a, [$C828]
    ld b, a
    push bc
    ld a, [$C829]
    ld c, a
    ld a, [$C82A]
    ld b, a
    push bc
    ld a, l
    ld [$C827], a
    ld a, h
    ld [$C828], a
    ld a, 1
    ld [$C829], a
    ld a, 9
    ld [$C82A], a
    ld hl, $4102
    rst $10
    pop bc
    ld a, c
    ld [$C829], a
    ld a, b
    ld [$C82A], a
    pop bc
    ld a, c
    ld [$C827], a
    ld a, b
    ld [$C828], a
    pop hl                  ; HL = VRAM
    pop de
    push de
    ; 個数
    ld a, [de]
    call IsEmpty
    jr z, .done
    push hl
    ld a, e
    sub LOW(ITEMS)
    call CPtr
    ld a, [hl]
    pop hl
    or a
    jr z, .done
    inc a                   ; A = こ数（2〜99）
    call Overlay
.done
    pop de
    ret

; ---- HL=名前のタイルの先頭（VRAM）, A=こ数（2〜99）
Overlay:
    ld c, a
    cp 10
    jr nc, .two
    ; 1けた：9まいめのタイル（+$80）に 8行
    ld de, $0080
    add hl, de
    ld b, 0
    sla c
    sla c
    sla c                   ; C = こ数*8
    push hl
    ld hl, CntTile1
    add hl, bc
    ld d, h
    ld e, l
    pop hl
    ld b, 1
    jr .put
.two
    ld de, $0070            ; 8・9まいめ
    add hl, de
    ; BC = こ数*16
    ld a, c
    swap a
    and $F0
    ld e, a
    ld a, c
    swap a
    and $0F
    ld d, a                 ; DE = こ数*16
    push hl
    ld hl, CntTile2
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ld b, 2
.put
    ; HL=VRAM, DE=形（1行1バイト）, B=タイルの数
    ldh a, [rVBK]
    push af
    xor a
    ldh [rVBK], a
.tile
    push bc
    ; そのタイルの いちばん上の行を地の色として読む
    ; 地の色：その行で「下位=1・上位=0」の点があれば 色1（FF,00）、なければ 色0（00,00）
    ; （いちばん上の行に濁点などがあっても、地の色だけを取り出す）
    call ReadV
    ld b, a
    call ReadV
    cpl
    and b
    jr z, .bg0
    ld a, $FF
.bg0
    ld b, a
    ld c, 0
    dec hl
    dec hl
    ld a, 8
.row
    push af
    ld a, [de]
    inc de
    push de
    ld d, a
    or b
    call WriteV
    ld a, d
    or c
    call WriteV
    pop de
    pop af
    dec a
    jr nz, .row
    pop bc
    dec b
    jr nz, .tile
    pop af
    ldh [rVBK], a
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

WriteV:
    push af
    di
.w
    ldh a, [rSTAT]
    bit 1, a
    jr nz, .w
    pop af
    ld [hl+], a
    ei
    ret

VramMenu:
    dw $9650, $96E0, $9770, $8830, $88C0
VramBattle:
    dw $88C0, $8950, $89E0, $8A70, $8B00
