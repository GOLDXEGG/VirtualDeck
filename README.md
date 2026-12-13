<p align="center"><img src="assets/app.png" width="128" alt="VirtualDeck"></p>

# VirtualDeck

画面に浮かぶ Stream Deck 風のボタン板です（Windows 用）。
ボタンを押すと、アプリやWebページを開いたり、ショートカットキーや定型文を送ったりできます。

- 常に最前面に表示。ボタンを押してもフォーカスを奪わないので、キー操作は直前まで使っていたウィンドウに届きます
- 画像・アニメGIFをボタンにできる（文字を重ねる・文字色・位置も設定可）
- GUIの設定画面（ボタンの追加・並べ替え・色・キー記録）と、手で書ける JSON 設定の両方に対応
- ドラッグで移動、折りたたみ、画面外にはみ出さない自動位置調整
- タスクトレイ常駐、Windows 起動時の自動起動

## 必要なもの

- Windows 10 / 11
- 追加のインストールは不要です（Windows 付属の .NET Framework 4 のコンパイラでビルドします）

## ビルドと起動

```powershell
.\build.ps1          # VirtualDeck.exe を作る
.\VirtualDeck.exe    # 起動
```

初回起動時に、サンプルのボタンが入った `deck.json` が自動で作られます。

### 自動起動

右クリックメニューの「Windows 起動時に自動で起動」で切り替えられます。スクリプトからも設定できます。

```powershell
.\startup.ps1          # 登録
.\startup.ps1 -Remove  # 解除
```

## 使い方

| 操作 | 内容 |
| --- | --- |
| 上のバーをドラッグ | 移動 |
| バーをダブルクリック / `—` | 折りたたみ・展開 |
| `⚙` | 設定画面 |
| 右クリック / トレイアイコン | メニュー（設定、JSON編集、自動起動、終了など） |
| `VirtualDeck.exe --settings` | 設定画面を開いた状態で起動 |

## 設定ファイル（deck.json）

保存するとボタン板にすぐ反映されます。

```json
{
  "columns": 4,
  "size": 76,
  "opacity": 1.0,
  "buttons": [
    { "label": "メモ帳", "type": "run", "target": "notepad.exe" },
    { "label": "YouTube", "type": "url", "target": "https://www.youtube.com", "color": "#a33a3a" },
    { "label": "コピー", "type": "keys", "target": "ctrl+c" },
    { "label": "挨拶", "type": "text", "target": "お疲れさまです！\n" },
    { "label": "配信", "type": "keys", "target": "ctrl+shift+f9", "icon": "icons\\live.gif", "iconStyle": "image", "textColor": "#ffd23c", "textPos": "top" }
  ]
}
```

| 項目 | 内容 |
| --- | --- |
| `type` | `run` アプリ/ファイル、`url` Webページ、`folder` フォルダ、`cmd` コマンドを裏で実行、`keys` キー操作、`text` 文字入力 |
| `target` | 開くもの・送るキー・入力する文字。`%USERPROFILE%` などの環境変数も使えます |
| `args` | `run` / `cmd` に渡す引数 |
| `color` | ボタンの色 `#RRGGBB` |
| `icon` | 画像のパス（png / jpg / gif / bmp / ico / exe）。相対パスは exe のフォルダ基準。`icons/` に置くのがおすすめ |
| `iconStyle` | 省略=小さく表示、`full`=全面＋文字帯、`image`=画像がそのままボタンになる |
| `textColor` | 文字色 `#RRGGBB` |
| `textPos` | `image` のときの文字位置: 省略=下、`center`、`top`、`none`=文字なし |

`keys` で使えるキー名: `ctrl` `shift` `alt` `win` `enter` `esc` `tab` `space` `bs` `del` `ins` `home` `end` `pgup` `pgdn` `up` `down` `left` `right` `f1`〜`f24` `prtsc` `a`〜`z` `0`〜`9`、メディアキー `mute` `volup` `voldown` `play` `next` `prev` `stop`。
`ctrl+c ctrl+v` のように空白で区切ると順番に送ります。

## ファイル構成

| ファイル | 内容 |
| --- | --- |
| `VirtualDeck.cs` | ボタン板本体・キー送信・自動起動 |
| `Config.cs` | 設定データと deck.json の読み書き |
| `SettingsForm.cs` | 設定画面 |
| `build.ps1` | ビルドスクリプト |
| `startup.ps1` | 自動起動の登録／解除 |
| `assets/` | アプリのアイコン |

`deck.json`・`deck.pos`・`icons/` の中身・`VirtualDeck.exe` は個人の設定やビルド成果物なので、Git には含めません。
