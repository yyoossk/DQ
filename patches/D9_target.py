# 担当SC：戦闘のメニューで「なかまに したい あいて」を選ぶ。中身は D9_target.asm（バンク73 全体）
# つなぐ所はほかのファイル：70_fastanim.asm（50:7E00 CmdCursor → 73:01、6つ目の項目「なかま」）、
#   D8_join.asm（54 NkPre → 73:02）、90_battleui.asm（DrawOne → SelMark：えらんだ敵にハートの印）
import os, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
RGB = __import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','sameboy-harness','deps','rgbds')
BANK = 0x73
def assemble():
    with tempfile.TemporaryDirectory() as t:
        obj, out = os.path.join(t, 'a.o'), os.path.join(t, 'a.gb')
        subprocess.run([RGB+'/rgbasm', '-o', obj, os.path.join(HERE, 'D9_target.asm')], check=True)
        subprocess.run([RGB+'/rgblink', '-p', '0xFF', '-n', os.path.join(HERE, 'D9_target.sym'), '-o', out, obj], check=True)
        return open(out, 'rb').read()
def apply(rom):
    b = assemble()
    o = BANK*0x4000
    assert all(x == 0xFF for x in rom[o:o+0x4000]), 'バンク73が空いていない'
    rom[o:o+0x4000] = b[o:o+0x4000]
