<p align="center">
  <img src="windows/assets/app.png" width="112" alt="VirtualDeck のアイコン">
</p>

<h1 align="center">VirtualDeck</h1>

<p align="center">
  画面に浮かぶ、Stream Deck 風のボタン板<br>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-0078d4.svg" alt="Windows 10 | 11">
  <img src="https://img.shields.io/badge/.NET%20Framework-4.x-512bd4.svg" alt=".NET Framework 4.x">
</p>

<p align="center">
  <img src="windows/assets/screenshot.png" alt="ボタン板" height="300">
  &nbsp;
  <img src="windows/assets/settings.png" alt="設定画面" height="300">
</p>

ボタンを押すと、アプリやWebページを開いたり、ショートカットキーや定型文を送ったりできます。
専用のハードウェアは要りません。いつも画面の端に置いておける、小さなランチャー兼マクロパッドです。

## 対応OS

| OS | 場所 | 状態 |
| --- | --- | --- |
| Windows 10 / 11 | [`windows/`](windows) | 利用可能 |
| macOS | [`mac/`](mac) | 準備中 |

以下は Windows 版の説明です。

## 特長

- **フォーカスを奪わない** — 常に最前面に表示され、ボタンを押しても直前まで使っていたウィンドウからフォーカスが移りません。`Ctrl+C` などのキー操作はそのウィンドウに届きます
- **7種類のアクション** — アプリ・ファイルを開く／Webページを開く／フォルダを開く／コマンドを実行／キー操作を送る／文字を入力する（日本語OK）／全ウィンドウを1つのモニターに集める
- **画像・アニメGIFのボタン** — 画像をそのままボタンにして、文字を重ねられます（文字色・位置も変更可）
- **GUIの設定画面** — ボタンの追加・複製・並べ替え・一時的な非表示、色の選択、キーを押すだけで登録できる「キー記録」、初期設定へのリセット
- **JSONでも編集できる** — `deck.json` を保存すると、すぐボタン板に反映されます
- **邪魔にならない** — ドラッグで移動、折りたたみ、画面からはみ出さない自動位置調整、タスクトレイ常駐
- **ドロップダウンモード** — 普段は隠しておき、画面上端にカーソルを当てると上から降りてきます（離れると自動で引っ込む）。出る位置（中央・左端・右端）、出し方（留まる・左右にゆする）、反応までの時間を変えられます
- **自動起動** — Windows の起動時に立ち上げられます
- **インストール不要** — Windows に最初から入っている .NET Framework 4 のコンパイラでビルドできます

## はじめかた

### 1. ビルド

リポジトリを取得して、`windows` フォルダで `build.ps1` を実行します。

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

### 2. 起動

```powershell
.\VirtualDeck.exe
```

初回起動時にサンプルのボタン入りの `deck.json` が作られ、画面右上にボタン板が表示されます。

### 3. 自動起動（お好みで）

右クリックメニューの **「Windows 起動時に自動で起動」** で切り替えられます。スクリプトでも設定できます。

```powershell
.\startup.ps1          # 登録
.\startup.ps1 -Remove  # 解除
```

## 使い方

| 操作 | 内容 |
| --- | --- |
| 上のバーをドラッグ | 移動 |
| バーをダブルクリック／`—` | 折りたたみ・展開（画面の下半分にあるときは上に向かって開きます） |
| `⚙` | 設定画面を開く |
| `✕` | 終了 |
| 右クリック／トレイアイコン | メニュー（設定、JSONの直接編集、再読み込み、自動起動、終了） |
| トレイアイコンをダブルクリック | 表示・非表示（ドロップダウンモードでは降ろす・引っ込める） |
| 画面上端にカーソル | ドロップダウンモードのとき、上から降りてくる（位置と出し方は設定で変更） |

コマンドラインで `VirtualDeck.exe --settings` と起動すると、設定画面を開いた状態で起動します。

### 設定画面

- 左の一覧でボタンを選び、右側で編集します。右上のプレビューにすぐ反映されます
- 一覧の左端のチェックを外すと、そのボタンを削除せずに非表示にできます（スペースキーでも切り替え）
- 種類を「keys」にして **● キー記録** を押し、実際にキーを押すと `ctrl+shift+s` のように自動で入力されます
- **画像…** で画像を選ぶと「画像ボタン」になります。画像は `icons/` フォルダに置いてから選ぶと相対パスで保存されるので、フォルダごと移動しても壊れません
- **適用** で保存してボタン板に反映、**保存して閉じる** で画面も閉じます

## 設定ファイル（deck.json）

GUIを使わず直接書くこともできます。保存すると自動で反映され、書式が間違っているときは通知が出ます（ボタン板は前の状態のまま表示を続けます）。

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
| `target` | 開くもの・送るキー・入力する文字。`%USERPROFILE%` などの環境変数も使えます |
| `args` | `run` / `cmd` に渡す引数（任意） |
| `color` | ボタンの色 `#RRGGBB` |
| `icon` | 画像のパス（png / jpg / gif / bmp / ico / exe）。相対パスは `VirtualDeck.exe` のフォルダが基準 |
| `iconStyle` | 省略＝小さく表示／`full`＝全面＋文字帯／`image`＝画像がそのままボタンになる |
| `textColor` | 文字色 `#RRGGBB`（省略時は白） |
| `textPos` | `image` のときの文字位置。省略＝下／`center`／`top`／`none`＝文字なし |
| `disabled` | `true` にするとボタン板に表示しない（設定は残るので、消さずに一時的に隠せる） |

| `type` | 動作 | `target` の例 |
| --- | --- | --- |
| `run` | アプリ・ファイルを開く | `notepad.exe`、`C:\Tools\app.exe` |
| `url` | Webページを開く | `https://www.youtube.com` |
| `folder` | フォルダを開く | `%USERPROFILE%\Downloads` |
| `cmd` | コマンドを裏で実行（ウィンドウなし） | `shutdown /s /t 60` |
| `keys` | キー操作を送る | `ctrl+c`、`win+shift+s`、`ctrl+c ctrl+v` |
| `text` | 文字を入力する（日本語OK） | `お疲れさまです！\n` |
| `gather` | 開いているウィンドウを全部1つのモニターに集める（最大化・最小化の状態は保持） | 空欄＝メインモニター、`2`＝ディスプレイ2 |

### keys で使えるキー名

| 種類 | キー名 |
| --- | --- |
| 修飾キー | `ctrl` `shift` `alt` `win` |
| 特殊キー | `enter` `esc` `tab` `space` `bs` `del` `ins` `home` `end` `pgup` `pgdn` `up` `down` `left` `right` `prtsc` |
| 文字・数字 | `a`〜`z` `0`〜`9`、記号（`;` `,` `.` など） |
| ファンクション | `f1`〜`f24` |
| メディア | `mute` `volup` `voldown` `play` `next` `prev` `stop` |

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
│  ├─ assets/            アプリのアイコンとスクリーンショット
│  └─ icons/             ボタン用の画像を置く場所
└─ mac/                  macOS 版（準備中）
```

次のファイルは実行時に作られる個人用のデータなので、Git には含めません（`.gitignore` 済み）。

| ファイル | 内容 |
| --- | --- |
| `VirtualDeck.exe` | ビルド成果物 |
| `deck.json` | ボタンの設定 |
| `deck.pos` | ウィンドウの位置と折りたたみ状態 |
| `icons/` の中身 | 自分で入れた画像 |

## 注意

- 管理者権限で動いているアプリ（タスクマネージャーなど）には、Windows の仕組み上キー操作を送れません
- 一部のゲームなど、独自の方法でキー入力を読むアプリでは `keys` が効かないことがあります

## ライセンス

[MIT License](LICENSE)
