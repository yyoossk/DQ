; 担当AZ：メニューの「あずかり→はいごう」で、配合の部屋（地図08）・ほこら（地図09）へ移らずに、窓と文だけで 配合〜ふか〜名前 まで行う。
; どちらも D8D4 bit7（担当B の自作の台本＝メニューから開いた）のときだけ。ほこらの じいさんに話したときは元のまま。
; 台本は 20_azukari.asm の ScHai（.born）

; ---------------- バンク0A：親を決めたあと（0A:5766 の状態。0A:5776 から 地図08 へ移る用意と暗転）
SECTION "az0a", ROMX[$7E40], BANK[$0A]
HaiWarp::            ; 0A:5776（ld a,$08 / ld (C96D),a）から
    ld a, [$D8D4]
    bit 7, a
    jr nz, .menu
    ld a, $08
    ld [$C96D], a
    jp $577B
.menu
    ld a, $F0             ; 台本 ScHai が .born へ進む印（元はほこらの Ev0New の印と同じ値）
    ld [$D951], a
    jp $57A4              ; 地図08 へ移る用意（C96C〜）と D8D7=0（台本を止める）を飛ばし、名前の用意（C1A0・C1B0）だけして HaiFade へ

; 担当AZ2：じいさんの「ふかさせる」の状態 0A（0A:5CBA。ふか 16:04 と名前の用意 C190・C8F2〜C8F6 は済んでいる）の
; 0A:5D41（ld a,$08 / ld (C96D),a：配合の部屋 地図08 へ移る用意・D951=02・D8D7=0・暗転・C88F++）から。
; メニューから（D8D4 bit7）のときは 移らずに D951=$F3 にして戻る（台本 ScHai が .hatched で「うまれた」・名前・つれていくか を行う）
FukaWarp::
    ld a, [$D8D4]
    bit 7, a
    jr nz, .menu
    ld a, $08
    ld [$C96D], a
    jp $5D46
.menu
    ld a, $F3             ; ScHai が .hatched へ進む印（$F0＝配合のあと・$F1/$F2＝ほこらの Ev0New と別の値）
    ld [$D951], a
    ret                   ; C8EB bit4・bit0 は 0A:5CC2 で消してある＝サブプログラム6 が終わり、台本の次の語へ

HaiFade::            ; 0A:57CE（ld a,$03 / call $1A5B：暗転して C88F++ で地図を読み直す）から
    ld a, [$D8D4]
    bit 7, a
    ret nz                ; メニューから：暗転しない（台本が続きを行う）
    ld a, $03
    call $1A5B
    jp $57D3

; ---------------- バンク04：台本 FF3A（ふか）の 地図08 へ移る所（04:654B）
SECTION "az04", ROMX[$77C0], BANK[$04]
HatchWarp::
    ld a, [$D8D4]
    bit 7, a
    jr nz, .menu
    ld a, $08
    ld [$C96D], a
    jp $6550
.menu
    ld hl, $C8EB          ; 担当FK：文の窓を「開いている」に戻す（上で bit0 を消すと 次の FF07 が 新しい窓を画面の上に開き、
    set 0, [hl]           ;   下に残っている窓にも同じ字が出て 2つになるため。今ある下の窓をそのまま使う）
    jp $55F5              ; ふか（16:04）はもう済んでいる。地図を移さず 台本の次の語へ（FF4E と同じ終わり方）

; ---------------- バンク12：「とうみん」の窓で B（やめる）。メニューの「あずかり→とうみん」から開いたときは、
; 牧場の窓（「ほかに なにか あるだか？」）へ戻らず、牧場の窓で B を押したときと同じ状態（C905=4：閉じる）へ
SECTION "az12", ROMX[$7E40], BANK[$12]
TouBack::            ; 12:5EBE（ld hl,$0001 / call $441F / ld a,$01 / ld (C905),a）から
    ld a, [$D8D4]
    bit 7, a
    jr z, .orig
    ld a, [$DEBC]         ; AZRET（20_azukari.asm）＝$A2：あずかりの3つ目（とうみん）から
    cp $A2
    jr nz, .orig
    ld a, $04
    ld [$C905], a
    jp $5EE3
.orig
    ld hl, $0001
    call $441F
    ld a, $01
    ld [$C905], a
    jp $5EE3

; ---------------- バンク09：名前の画面（サブプログラム 0F、09:60E2）の終わり 09:66E6 から。担当FK
; メニューから（D8D4 bit7）のときは 地図の絵と地図を描き直さない（0B:01・0B:02・28E7・29C0 を飛ばす）。
; 描き直すと「このまま ○を つれていくかいの？」の前に 地図が一瞬見えた。地図はメニューを閉じるとき元のゲームが描き直す
SECTION "az09", ROMX[$7DA0], BANK[$09]
NameEnd::
    ld a, [$D8D4]
    bit 7, a
    jp nz, $66F4
    ld hl, $0B01
    rst $10
    ld hl, $0B02
    rst $10
    call $28E7
    call $29C0
    jp $66F4
