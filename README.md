# ドラゴンクエストモンスターズ テリーのワンダーランド 改良パッチ

GB『ドラゴンクエストモンスターズ テリーのワンダーランド』の改良パッチの作業環境（ソース一式）です。
ゲーム本体（ROM）と、ROM から作られるデータは入っていません。

## 中身

| フォルダ・ファイル | 中身 |
|---|---|
| patches/ | パッチ本体（番号の順に当てる .py と .asm）。LOCKS.md は、各パッチが使っている番地・メモリ・決まりの記録 |
| build.py | 全パッチを後期版の ROM に当てて out/dqm_kai.gbc を作る |
| mkips.py | 初期版・後期版のどちらに当てても同じ ROM になる IPS パッチ（out/patch.ips）を作る |
| tools/ | パッチが読み込む小さな道具（文字コード・アセンブラの呼び出しなど） |
| sameboy-harness/ | 動作確認用のハーネス（SameBoy を画面なしで動かす）。setup.sh で SameBoy と rgbds を取ってきて作る |
| blog/ | ブログ用 HTML を作る gen.py と画像 |

## 組み立て方

1. 元の ROM を2つ、このフォルダの一番上に置く。
   - a.gbc：初期版（CRC32 4702C4F1）
   - b.gbc：後期版（CRC32 D263D88D）
2. `./sameboy-harness/setup.sh build` を1回実行する（rgbds v0.9.4 と SameBoy を作る。GitHub に届く環境が必要）。
3. `python3 build.py` で out/dqm_kai.gbc ができる。
4. `python3 mkips.py` で out/patch.ips ができる。2つの元の ROM のどちらに当てても同じになることも確かめる。

v1.10.2 の組み立て結果：パッチ後の ROM の CRC32 は 8C768F4D。
