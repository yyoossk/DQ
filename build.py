# 全パッチを後期版(Rev A)に当てて out/dqm_kai.gbc を作る
import importlib.util, glob, os, sys, zlib
ROOT=os.path.dirname(os.path.abspath(__file__))
BASE=os.path.join(ROOT,'b.gbc')
def load(p):
    s=importlib.util.spec_from_file_location(os.path.basename(p)[:-3],p); m=importlib.util.module_from_spec(s); s.loader.exec_module(m); return m
def build(only=None, debug=False, out=os.path.join(ROOT,'out','dqm_kai.gbc')):
    rom=bytearray(open(BASE,'rb').read())
    for p in sorted(glob.glob(os.path.join(ROOT,'patches','[0-9A-F][0-9]_*.py'))):
        name=os.path.basename(p)
        if only and not any(name.startswith(o) for o in only): continue
        load(p).apply(rom)
    # 担当Q3：使っていないバンクの $4000 にもバンク番号を書く。rst $10（00:0010）はバンクを $2100（下5ビット）→ $4100（上2ビット）の
    # 順に切り替えるので、その間に割り込み（音の処理など）が入ると「上2ビットが前のまま」のバンクの $4000 を読んで戻り先にする。
    # そこが FF（空きバンク 70・73〜7F など）だと、割り込みのあと 7F→5F などの違うバンクへ戻って固まっていた（例：50→71→50 の戻りで 70）
    for bk in range(1, len(rom)//0x4000):
        if rom[bk*0x4000]==0xFF: rom[bk*0x4000]=bk
    # 担当SN：音の処理（00:3706-3FF3）と その表は元のままでなければならない。00:3F52-3FD1 のビブラートの表には $FF の並ぶ所があり、
    # 空きと間違えて 00:3F90 にコードを置いたため、曲の途中から音が揺れていた（「広野を行く」の50秒あたり）
    base=open(BASE,'rb').read()
    assert rom[0x3700:0x3FF4]==base[0x3700:0x3FF4], '音の処理 00:3700-3FF3 が書き換えられている'
    if debug: rom[0x3E4]=0x20   # テスト用：A+B+SELECT でデバッグモード（リリースには入れない）
    # ヘッダーのチェックサム
    c=0
    for i in range(0x134,0x14D): c=(c-rom[i]-1)&0xFF
    rom[0x14D]=c
    g=0
    for i,b in enumerate(rom):
        if i not in (0x14E,0x14F): g+=b
    rom[0x14E]=(g>>8)&0xFF; rom[0x14F]=g&0xFF
    os.makedirs(os.path.dirname(out),exist_ok=True); open(out,'wb').write(rom)
    return out
if __name__=='__main__':
    a=sys.argv[1:]; dbg='--debug' in a; a=[x for x in a if x!='--debug']
    print(build(only=a or None, debug=dbg))
