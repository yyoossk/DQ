# 担当FS：牧場のモンスターも、レベルが上がったら特技を覚える。中身は F5_farmskill.asm（バンク74 全体）
# つなぐ所：50:4585-458D（牧場の子の静かなレベルアップ → 74:01）、50:4615-4617（51:0C の呼び出し → 74:02）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x74
def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'F5_farmskill.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'F5_farmskill.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()
def apply(rom):
    b = assemble()
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク74が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
    # 牧場の子の静かなレベルアップ（50:4585-458D：13:02 → 51:0D → ret）→ 74:01（13:02・51:0D もそこで呼ぶ）
    h = 0x50*0x4000 + 0x4585 - 0x4000
    assert bytes(rom[h:h+9]) == bytes([0x21, 0x02, 0x13, 0xD7, 0x21, 0x0D, 0x51, 0xD7, 0xC9]), rom[h:h+9].hex()
    rom[h:h+9] = bytes([0x21, 0x01, BANK, 0xD7, 0xC9, 0, 0, 0, 0])
    # 戦闘のあとの手持ちのレベルアップ（50:4615 の 51:0C 呼び出し）→ 74:02（牧場の子なら「わすれる」へ飛ばす）
    h = 0x50*0x4000 + 0x4615 - 0x4000
    assert bytes(rom[h:h+3]) == bytes([0x21, 0x0C, 0x51]), rom[h:h+3].hex()
    rom[h:h+3] = bytes([0x21, 0x02, BANK])
