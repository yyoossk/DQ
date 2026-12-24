# 担当E：後期版(Rev A)に残っているデータのバグ修正
# 1) 経験値表 6番（キメラ・ガンコどり・ヘルコンドル・サボテンボール・エビルシード・
#    おおみみず・よろいムカデ・ぐんたいガニ・アニマルゾンビ）の Lv84 の必要経験値が
#    Lv80 の値（1,207,500）の写し間違いになっていて、Lv83 になった瞬間に Lv84 まで上がる。
#    前後の並び（25,000 ずつ増える）に合わせて 1,307,500 に直す。
#    （後期版で公式に直された経験値表 30番 Lv99 の打ち間違いと同じ種類のバグ）
EXP6_LV84 = 0x4C9D5   # バンク13:$49D5

def apply(rom):
    old = rom[EXP6_LV84] | rom[EXP6_LV84+1] << 8 | rom[EXP6_LV84+2] << 16
    assert old in (1207500, 1307500), hex(old)
    v = 1307500
    rom[EXP6_LV84:EXP6_LV84+3] = bytes([v & 255, (v >> 8) & 255, v >> 16])

# 2) メタル系の経験値（Delocalized と同じ考え方）：
#    はぐれメタル（敵ID 0B5, Lv38）65000 と メタルキング（敵ID 1D7, Lv50）30376 を入れ替える。
#    （Delocalized は「はぐれメタルの方がメタルキングより経験値が多いのは間違い」として2体の値を入れ替えた）
#    もう1体のはぐれメタル（敵ID 1C6, 30376）とメタルスライムは元のまま。
ENEMY = 0x50C1D   # バンク14 $4C1D、1体25バイト、[1-2]=経験値
def _exp(rom, eid):
    o = ENEMY + eid*25 + 1
    return o, rom[o] | rom[o+1] << 8

# 3) モシャスで、はぐれメタル・メタルスライムの「にげる」（敵専用の特技 DB）を写すと、
#    使った仲間が戦闘から消え（52:61D9 で DD1B=FF）、1匹だけなら「ぜんめつ」になる。
#    モシャスの写す処理（52:73C3〜）で、特技 DB だけ写さずに飛ばす。
MOSHAS = 0x52*0x4000 + (0x73C3 - 0x4000)
FREE52 = 0x52*0x4000 + (0x7FE0 - 0x4000)
MOSHAS_OLD = bytes.fromhex('7eea4cdbfeff282c')
MOSHAS_NEW = bytes.fromhex('c3e07f0000000000')
SKIP_DB = bytes.fromhex(
    '7e'        # 7FE0 ld a,(hl)
    'fedb'      #      cp $DB
    '2007'      #      jr nz,.ok
    '23'        #      inc hl
    '05'        #      dec b
    '20f7'      #      jr nz,$7FE0
    'c3f273'    #      jp $73F2   （残りを空きで埋める）
    'ea4cdb'    # .ok  ld ($DB4C),a
    'feff'      #      cp $FF
    'caf773'    #      jp z,$73F7
    'c3cb73')   #      jp $73CB

_apply1 = apply
def apply(rom):
    _apply1(rom)
    oa, a = _exp(rom, 0x0B5); ob, b = _exp(rom, 0x1D7)
    assert (a, b) in ((65000, 30376), (30376, 65000)), (a, b)
    rom[oa:oa+2] = (30376).to_bytes(2, 'little')
    rom[ob:ob+2] = (65000).to_bytes(2, 'little')
    cur = bytes(rom[MOSHAS:MOSHAS+8])
    assert cur in (MOSHAS_OLD, MOSHAS_NEW), cur.hex()
    rom[MOSHAS:MOSHAS+8] = MOSHAS_NEW
    assert all(x == 0xFF for x in rom[FREE52:FREE52+len(SKIP_DB)]) or bytes(rom[FREE52:FREE52+len(SKIP_DB)]) == SKIP_DB
    rom[FREE52:FREE52+len(SKIP_DB)] = SKIP_DB

# 4) 戦闘で つえが こわれたときの「〜は くだけちった！」の道具名を、そのとき動いている行動の番号
#    （DB8A - $AF）から取っていた（54:53F6）。DB8A がほかの行動の番号に変わっていると、道具名の表の
#    違う所を読み、別の文字列や長い文字の並び（アストロンと重なったときに画面が「た」で埋まると
#    言われるもの）が出る。使った道具の番号を DE86 に覚えておき、そこから取るようにする。
B54 = 0x54*0x4000 - 0x4000
USE_OLD = bytes.fromhex('ea5eda')          # 54:53CA ld ($DA5E),a
USE_NEW = bytes.fromhex('cd007f')          #         call $7F00
SAVE_ID = bytes.fromhex('ea5eda' 'ea86de' 'c9')   # 54:7F00 ld ($DA5E),a / ld ($DE86),a / ret
NAME_OLD = bytes.fromhex('fa8adbd6af')     # 54:53F6 ld a,($DB8A) / sub $AF
NAME_NEW = bytes.fromhex('fa86de0000')     #         ld a,($DE86) / nop / nop

_apply2 = apply
def apply(rom):
    _apply2(rom)
    def put(addr, new, old):
        o = B54 + addr
        cur = bytes(rom[o:o+len(new)])
        assert cur in (old, new), (hex(addr), cur.hex())
        rom[o:o+len(new)] = new
    put(0x53CA, USE_NEW, USE_OLD)
    put(0x7F00, SAVE_ID, b'\xff'*len(SAVE_ID))
    put(0x53F6, NAME_NEW, NAME_OLD)

# 5) QA4：さみだれぎり（特技 57）の「次の相手」へ移る処理（52:4398〜）は、相手の番号を1つ進めて
#    下2ビットが 3 になったら終わる作り。最初の相手が4つ目の枠（番号 3。しょうかん で出た仲間の枠）だと、
#    次の番号が 4（相手側の1番目＝使った本人の側）になり、自分の味方や自分自身を切っていた
#    （5ch の報告：バズウを しょうかん した状態で テリーの さみだれぎり の4回目が テリー自身に当たる）。
#    下2ビットが 0 になった（側をまたいだ）ときも終わるようにする。ほかの場合の動きは元のまま。
SAMI = 0x52*0x4000 + (0x43AC - 0x4000)
SAMI_OLD = bytes.fromhex('e603' 'fe03' '287e')          # and 3 / cp 3 / jr z,$4430
SAMI_NEW = bytes.fromhex('cdf77f' '287f' '00')         # call $7FF7 / jr z,$4430 / nop
SAMI_SUB = 0x52*0x4000 + (0x7FF7 - 0x4000)
SAMI_CODE = bytes.fromhex('e603' 'fe03' 'c8' 'b7' 'c9')  # and 3 / cp 3 / ret z / or a / ret（Z=終わる）

_apply3 = apply
def apply(rom):
    _apply3(rom)
    cur = bytes(rom[SAMI:SAMI+6])
    assert cur in (SAMI_OLD, SAMI_NEW), cur.hex()
    rom[SAMI:SAMI+6] = SAMI_NEW
    cur = bytes(rom[SAMI_SUB:SAMI_SUB+len(SAMI_CODE)])
    assert cur in (b'\xff'*len(SAMI_CODE), SAMI_CODE), cur.hex()
    rom[SAMI_SUB:SAMI_SUB+len(SAMI_CODE)] = SAMI_CODE
