<p align="center">
  <img src="windows/assets/app.png" width="112" alt="VirtualDeck のアイコン">
</p>

<h1 align="center">VirtualDeck</h1>

<p align="center">
  画面に浮かぶ、ワンクリックで操作できるボタン板<br>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078d4.svg" alt="Windows 10 | 11">
  <img src="https://img.shields.io/badge/macOS-13%2B-555555.svg" alt="macOS 13+">
</p>

<table align="center">
  <tr>
    <th>Windows</th>
    <th>Mac</th>
  </tr>
  <tr>
    <td><img src="windows/assets/screenshot.png" alt="Windows 版のボタン板" height="280"></td>
    <td><img src="mac/assets/screenshot.png" alt="Mac 版のボタン板" height="280"></td>
  </tr>
</table>

ボタンを押すと、アプリやWebページを開いたり、ショートカットキーや定型文を送ったりできます。
専用のハードウェアは要りません。いつも画面の端に置いておける、小さなランチャー兼マクロパッドです。

## 対応OS

| OS | 場所 | 作り | 詳しい説明 |
| --- | --- | --- | --- |
| Windows 10 / 11 | [`windows/`](windows) | C#（Windows 標準の .NET Framework 4） | このページ |
| macOS 13 以降 | [`mac/`](mac) | Swift（AppKit） | このページ＋[mac/README.md](mac/README.md) |

設定ファイル `deck.json` の書式は共通です。Windows で作った設定を Mac に持っていっても（その逆も）そのまま読めます。

## 特長

- **フォーカスを奪わない** — 常に最前面に表示され、ボタンを押しても直前まで使っていたウィンドウからフォーカスが移りません。`Ctrl+C`（Mac では `⌘C`）などのキー操作はそのウィンドウに届きます
- **7種類のアクション** — アプリ・ファイルを開く／Webページを開く／フォルダを開く／コマンドを実行／キー操作を送る／文字を入力する（日本語OK）／全ウィンドウを1つのモニターに集める
- **画像・アニメGIFのボタン** — 画像をそのままボタンにして、文字を重ねられます（文字色・位置も変更可）
- **GUIの設定画面** — ボタンの追加・複製・並べ替え・一時的な非表示、色の選択、キーを押すだけで登録できる「キー記録」、初期設定へのリセット
- **JSONでも編集できる** — `deck.json` を保存すると、すぐボタン板に反映されます
- **邪魔にならない** — ドラッグで移動、折りたたみ、画面からはみ出さない自動位置調整。Windows はタスクトレイ、Mac はメニューバーに常駐
- **ドロップダウンモード** — 普段は隠しておき、画面上端にカーソルを当てると上から降りてきます（離れると自動で引っ込む）。出る位置（中央・左端・右端）、出し方（留まる・左右にゆする）、反応までの時間も変えられます
- **自動起動** — Windows の起動時／Mac のログイン時に立ち上げられます
- **手軽にビルド** — Windows は最初から入っている .NET Framework 4 のコンパイラで、Mac は Xcode か Command Line Tools でビルドできます

## はじめかた

### Windows

**1. ビルド** — リポジトリを取得して、`windows` フォルダで `build.ps1` を実行します。

```powershell
git clone https://github.com/GOLDXEGG/VirtualDeck.git
cd VirtualDeck\windows
.\build.ps1
```

`windows` フォルダに `VirtualDeck.exe` ができます。以降のコマンドもこのフォルダで実行します。

> スクリプトの実行が止められる場合は、そのウィンドウでだけ許可してから実行してください。
> ```powershell
> Set-ExecutionPolicy -Scope Process Bypass
> ```

**2. 起動**

```powershell
.\VirtualDeck.exe
```

初回起動時にサンプルのボタン入りの `deck.json` が作られ、画面右上にボタン板が表示されます。

**3. 自動起動（お好みで）** — 右クリックメニューの **「Windows 起動時に自動で起動」** で切り替えられます。スクリプトでも設定できます。

```powershell
.\startup.ps1          # 登録
.\startup.ps1 -Remove  # 解除
```

### Mac

**1. ビルド** — Xcode か Command Line Tools（`xcode-select --install`）が必要です。`mac` フォルダで `build.sh` を実行します。

```sh
git clone https://github.com/GOLDXEGG/VirtualDeck.git
cd VirtualDeck/mac
./build.sh --install
```

`/Applications/VirtualDeck.app` ができます（`--install` を付けなければ `mac/build/VirtualDeck.app` だけ作ります）。

**2. 起動** — `VirtualDeck.app` を開くと、画面右上にボタン板が、メニューバーにアイコンが出ます（Dock には出ません）。初回起動時にサンプルのボタン入りの `deck.json` が作られます。

**3. アクセシビリティの許可** — キー操作・文字入力・ウィンドウ集め（`keys` / `text` / `gather`）を使うには、**システム設定 › プライバシーとセキュリティ › アクセシビリティ** で VirtualDeck を許可してください。初めてボタンを押したときに案内が出ます。

**4. 自動起動（お好みで）** — メニューの **「ログイン時に自動で起動」** で切り替えられます（システム設定の「ログイン項目」に登録されます）。

署名や Xcode のライセンスまわりの補足は [mac/README.md](mac/README.md) にあります。

## 使い方

| 操作 | 内容 |
| --- | --- |
| 上のバーをドラッグ | 移動 |
| バーをダブルクリック／`—` | 折りたたみ・展開（画面の下半分にあるときは上に向かって開きます） |
| `⚙` | 設定画面を開く |
| `✕` | 終了 |
| 右クリック／トレイアイコン（Mac はメニューバーのアイコン） | メニュー（設定、JSONの直接編集、再読み込み、自動起動、ドロップダウン、終了など。Mac は表示・非表示も） |
| トレイアイコンをダブルクリック（Mac はメニューの「表示 / 非表示」） | 表示・非表示（ドロップダウンモードでは降ろす・引っ込める） |
| 画面上端にカーソル | ドロップダウンモードのとき、上から降りてくる（位置と出し方は設定で変更可） |

設定画面を開いた状態で起動するには、Windows は `VirtualDeck.exe --settings`、Mac は `open -a VirtualDeck --args --settings` とします。Mac では、起動中にもう一度アプリを開いても設定画面が出ます。

### 設定画面

<p align="center">
  <img src="windows/assets/settings.png" alt="Windows 版の設定画面" height="280">
  &nbsp;
  <img src="mac/assets/settings.png" alt="Mac 版の設定画面" height="280">
</p>

- 左の一覧でボタンを選び、右側で編集します。右上のプレビューにすぐ反映されます
- 一覧の左端のチェックを外すと、そのボタンを削除せずに非表示にできます（スペースキーでも切り替え）
- 種類を「keys」にして **● キー記録** を押し、実際にキーを押すと `ctrl+shift+s`（Mac なら `cmd+shift+s`）のように自動で入力されます
- **画像…** で画像を選ぶと「画像ボタン」になります。画像は `icons/` フォルダ（[置き場所](#設定ファイルの場所)）に置いてから選ぶと相対パスで保存されるので、フォルダごと移動しても壊れません
- **適用** で保存してボタン板に反映、**保存して閉じる** で画面も閉じます

## 設定ファイル（deck.json）

GUIを使わず直接書くこともできます。保存すると自動で反映され、書式が間違っているときは通知が出ます（ボタン板は前の状態のまま表示を続けます）。

### 設定ファイルの場所

| OS | 場所 |
| --- | --- |
| Windows | `VirtualDeck.exe` と同じフォルダ |
| Mac | `~/Library/Application Support/VirtualDeck/`（メニューの「設定フォルダを開く」で開けます） |

どちらも、`deck.json`（ボタンの設定）、`deck.pos`（ウィンドウの位置と折りたたみ状態）、`icons/`（ボタン用の画像）が置かれます。

### 書き方の例

```json
{
  "columns": 4,
  "size": 76,
  "opacity": 1.0,
  "buttons": [
    { "label": "メモ帳", "type": "run", "target": "notepad.exe" },
    { "label": "YouTube", "type": "url", "target": "https://www.youtube.com", "color": "#a33a3a" },
    { "label": "ドキュメント", "type": "folder", "target": "%USERPROFILE%\\Documents" },
    { "label": "コピー", "type": "keys", "target": "ctrl+c" },
    { "label": "挨拶", "type": "text", "target": "お疲れさまです！\n" },
    { "label": "配信", "type": "keys", "target": "ctrl+shift+f9",
      "icon": "icons\\live.gif", "iconStyle": "image", "textColor": "#ffd23c", "textPos": "top" }
  ]
}
```

Mac なら、たとえば `"target": "TextEdit"`（run）、`"target": "~/Documents"`（folder）、`"target": "cmd+c"`（keys）、`"icon": "icons/live.gif"` のように書きます。

### 全体の設定

| 項目 | 内容 | 既定値 |
| --- | --- | --- |
| `columns` | 1行に並べるボタンの数 | `4` |
| `size` | ボタンの一辺（px） | `76` |
| `opacity` | 不透明度（`0.2`〜`1.0`） | `1.0` |
| `dropdown` | `true` で、画面上端にカーソルを当てたときだけ上から出てくる | `false` |
| `dropPosition` | 出る位置 `center`（中央）／`left`（左端）／`right`（右端） | `center` |
| `dropTrigger` | 出し方 `dwell`（上端に留まる）／`shake`（上端でカーソルを左右に素早く往復させる） | `dwell` |
| `dropDelay` | `dwell` のとき、出るまでの時間（ミリ秒） | `120` |
| `hideDelay` | カーソルが離れてから引っ込むまでの時間（ミリ秒） | `350` |

### ボタンの設定

| 項目 | 内容 |
| --- | --- |
| `label` | 表示名。`\n` で改行 |
| `type` | 下の表を参照 |
| `target` | 開くもの・送るキー・入力する文字。環境変数も使えます（Windows は `%USERPROFILE%` など、Mac は `~` や `$HOME` のほか `%USERPROFILE%` も可） |
| `args` | `run` / `cmd` に渡す引数（任意） |
| `color` | ボタンの色 `#RRGGBB` |
| `icon` | 画像のパス（png / jpg / gif。Windows は bmp / ico / exe、Mac は icns / app も可）。相対パスは[設定ファイルの場所](#設定ファイルの場所)が基準 |
| `iconStyle` | 省略＝小さく表示／`full`＝全面＋文字帯／`image`＝画像がそのままボタンになる |
| `textColor` | 文字色 `#RRGGBB`（省略時は白） |
| `textPos` | `image` のときの文字位置。省略＝下／`center`／`top`／`none`＝文字なし |
| `disabled` | `true` にするとボタン板に表示しない（設定は残るので、消さずに一時的に隠せる） |

| `type` | 動作 | Windows での `target` の例 | Mac での `target` の例 |
| --- | --- | --- | --- |
| `run` | アプリ・ファイルを開く | `notepad.exe`、`C:\Tools\app.exe` | `Safari`、`/Applications/Music.app` |
| `url` | Webページを開く | `https://www.youtube.com` | （同じ） |
| `folder` | フォルダを開く | `%USERPROFILE%\Downloads` | `~/Downloads` |
| `cmd` | コマンドを裏で実行（ウィンドウなし） | `shutdown /s /t 60`（cmd.exe） | `say おはよう`（zsh） |
| `keys` | キー操作を送る | `ctrl+c`、`win+shift+s`、`ctrl+c ctrl+v` | `cmd+c`、`cmd+shift+4`、`cmd+c cmd+v` |
| `text` | 文字を入力する（日本語OK）。改行のところでは Enter を送る | `お疲れさまです！\n` | （同じ） |
| `gather` | 開いているウィンドウを全部1つのモニターに集める | 空欄＝メインモニター、`2`＝ディスプレイ2 | 空欄＝メインディスプレイ、`2`＝2台目 |

### keys で使えるキー名

| 種類 | 共通 | Windows のみ | Mac のみ |
| --- | --- | --- | --- |
| 修飾キー | `ctrl` `shift` `alt` | `win` | `cmd` `fn`（`alt` は option。`win` は `cmd` として扱う） |
| 特殊キー | `enter` `esc` `tab` `space` `bs` `del` `home` `end` `pgup` `pgdn` `up` `down` `left` `right` `prtsc` | `ins` | `eisu` `kana` |
| 文字・数字 | `a`〜`z` `0`〜`9`、記号（`;` `,` `.` など） | | |
| ファンクション | `f1`〜`f20` | `f21`〜`f24` | |
| メディア | `mute` `volup` `voldown` `play` `next` `prev` | `stop` | |

`+` でつなぐと同時押し、空白で区切ると順番に送ります（例: `ctrl+a ctrl+c`）。

## ファイル構成

```
VirtualDeck/
├─ README.md
├─ LICENSE
├─ windows/              Windows 版
│  ├─ VirtualDeck.cs     ボタン板本体・キー送信・自動起動
│  ├─ Config.cs          設定データと deck.json の読み書き
│  ├─ SettingsForm.cs    設定画面
│  ├─ build.ps1          ビルドスクリプト
│  ├─ startup.ps1        自動起動の登録／解除
│  ├─ uninstall.ps1      アンインストーラ
│  ├─ assets/            アプリのアイコンとスクリーンショット
│  └─ icons/             ボタン用の画像を置く場所
└─ mac/                  macOS 版
   ├─ Sources/           Swift のソース（各ファイルの役割は mac/README.md）
   ├─ Info.plist         アプリの情報
   ├─ build.sh           ビルドスクリプト
   ├─ uninstall.sh       アンインストーラ
   └─ assets/            スクリーンショット
```

ビルドしてできたもの（`VirtualDeck.exe`、`mac/build/`）と、実行時に作られる個人用のデータ（`deck.json`、`deck.pos`、`icons/` の中身）は Git には含めません（`.gitignore` 済み）。

## 注意

- Windows: 管理者権限で動いているアプリ（タスクマネージャーなど）には、Windows の仕組み上キー操作を送れません
- Mac: パスワード入力欄など、ほかのアプリからの入力を受け付けない欄には `keys` / `text` が届きません
- 一部のゲームなど、独自の方法でキー入力を読むアプリでは `keys` が効かないことがあります

## アンインストール

### Windows

`windows` フォルダで実行します。

```powershell
.\uninstall.ps1        # 確認しながら消す（ボタンの設定を消すかも聞く）
.\uninstall.ps1 -Yes   # 自動起動と VirtualDeck.exe だけ消す（deck.json などは残す）
.\uninstall.ps1 -All   # ボタンの設定・画像も含めて全部消す
```

自動起動の登録を外して終了させ、`VirtualDeck.exe` と、実行中に作られた `deck.json`・`deck.pos`・`icons/` の画像などを消します。
ソースコードは残るので、不要ならリポジトリのフォルダごと削除してください。

### Mac

`mac` フォルダで実行します。

```sh
./uninstall.sh          # 確認しながら消す（ボタンの設定を消すかも聞く）
./uninstall.sh --yes    # アプリだけ消す（ボタンの設定は残す）
./uninstall.sh --all    # ボタンの設定・画像も含めて全部消す
```

ログイン時の自動起動を外して終了させ、`/Applications/VirtualDeck.app`・`mac/build/`・アクセシビリティの許可・
`~/Library/Application Support/VirtualDeck/` を消します。

## ライセンス

[MIT License](LICENSE)
