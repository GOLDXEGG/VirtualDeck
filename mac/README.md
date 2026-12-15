# VirtualDeck for macOS

<p align="center">
  <img src="assets/screenshot.png" alt="ボタン板" height="260">
  &nbsp;
  <img src="assets/settings.png" alt="設定画面" height="260">
</p>

画面に浮かぶ、ワンクリックで操作できるボタン板の Mac 版です。Swift + AppKit のネイティブアプリで、設定ファイル `deck.json` の書式は Windows 版と共通です（項目の一覧はリポジトリ直下の [README](../README.md) を参照）。

## 対応OS

macOS 13 Ventura 以降（Apple シリコン / Intel）

## ビルド

Xcode か Command Line Tools（`xcode-select --install`）があればビルドできます。

```sh
cd VirtualDeck/mac
./build.sh            # build/VirtualDeck.app ができる
./build.sh --install  # さらに /Applications にコピーする
```

- Xcode のライセンスに未同意でも、Command Line Tools があればそちらで自動的にビルドします
- 「Apple Development」などの署名用証明書があれば自動でそれを使います。証明書で署名すると、作り直してもアクセシビリティの許可が外れません（証明書が無いときはアドホック署名になり、作り直すたびに許可し直しが必要です）。使う証明書は `SIGN_IDENTITY="…" ./build.sh` で指定できます

## 起動と初回の許可

`VirtualDeck.app` を開くと、画面右上にボタン板が、メニューバーにアイコンが出ます（Dock には出ません）。

`keys`・`text`・`gather` を使うには、**システム設定 › プライバシーとセキュリティ › アクセシビリティ** で VirtualDeck を許可してください。初めて押したときに案内が出ます。メニューの「アクセシビリティの設定を開く…」からも開けます。

## Windows 版との違い

| 項目 | Mac 版 |
| --- | --- |
| 設定ファイルの場所 | `~/Library/Application Support/VirtualDeck/`（`deck.json`、`deck.pos`、`icons/`）。メニューの「設定フォルダを開く」で開けます |
| タスクトレイ | メニューバーのアイコン。クリックでメニュー（表示 / 非表示 もここ） |
| 設定画面を開く | ⚙、メニュー、または起動中にもう一度アプリを開く。`open VirtualDeck.app --args --settings` でも可 |
| 自動起動 | メニューの「ログイン時に自動で起動」（システム設定の「ログイン項目」に登録されます） |
| `run` | アプリ名だけ（`Safari`、`TextEdit`）、`.app` やファイルのパス、コマンド名のどれでも可 |
| `cmd` | `zsh` で実行（例: `say おはよう`、`pmset displaysleepnow`） |
| `text` | 日本語入力がオンでも崩れないよう、クリップボード経由で貼り付けます（クリップボードの中身は直後に元に戻します）。改行のところでは Enter を送ります |
| `gather` | 数字はディスプレイの番号（1 = メインディスプレイ、以降は接続順）。フルスクリーンのウィンドウは動かしません |
| ドロップダウンモード | メニューバー（ノッチ）に隠れないよう、メニューバーのすぐ下に降りてきます。メニューバーの上にカーソルがあるあいだは引っ込みません |
| エラーの記録 | 予期しないエラーは設定フォルダの `error.log` に記録し、アプリは続行します |
| 環境変数 | `~`、`$HOME`、`${VAR}` のほか、Windows 版の `%USERPROFILE%` も使えます（ホームフォルダになります） |
| `icon` | png / jpg / gif（アニメも可）/ icns のほか、`.app` を指定するとそのアプリのアイコン |

### keys で使えるキー名（Mac）

| 種類 | キー名 |
| --- | --- |
| 修飾キー | `cmd` `shift` `ctrl` `alt`（= `option`）`fn`。Windows 版の設定との互換のため `win` は `cmd` として扱います |
| 特殊キー | `enter` `esc` `tab` `space` `bs` `del`（前方削除）`home` `end` `pgup` `pgdn` `up` `down` `left` `right` `eisu` `kana` |
| 文字・数字 | `a`〜`z` `0`〜`9`、記号（JIS / US 配列どちらでも、いま使っている配列に合わせて送ります） |
| ファンクション | `f1`〜`f20` |
| メディア | `mute` `volup` `voldown` `play` `next` `prev`（`stop` は macOS に無いので使えません） |
| その他 | `prtsc` は `cmd+shift+3`（画面全体のスクリーンショット）として送ります |

## ファイル構成

```
mac/
├─ Sources/
│  ├─ main.swift      起動処理・ボタンの動作・自動起動
│  ├─ Deck.swift      ボタン板本体・メニュー・ドロップダウンモード・通知
│  ├─ Tile.swift      ボタンの描画（画像・アニメGIF・文字）
│  ├─ Settings.swift  設定画面
│  ├─ Config.swift    設定データと deck.json の読み書き
│  ├─ Keys.swift      キー操作・文字入力の送信
│  └─ Gather.swift    ウィンドウを1つのモニターに集める
├─ Info.plist         アプリの情報
├─ build.sh           ビルドスクリプト
└─ assets/            スクリーンショット
```
