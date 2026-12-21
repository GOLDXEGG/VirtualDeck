#!/bin/sh
# VirtualDeck（Mac 版）のアンインストーラ
#   ./uninstall.sh        … 確認しながら消す（ボタンの設定を消すかも聞く）
#   ./uninstall.sh --yes  … 確認なしでアプリを消す（ボタンの設定 deck.json などは残す）
#   ./uninstall.sh --all  … ボタンの設定・画像も含めて全部消す（確認なし）
set -e

APP="/Applications/VirtualDeck.app"
BIN="$APP/Contents/MacOS/VirtualDeck"
BUNDLE_ID="io.github.goldxegg.VirtualDeck"
DATA="$HOME/Library/Application Support/VirtualDeck"
BUILD="$(cd "$(dirname "$0")" && pwd)/build"

YES=0; ALL=0
case "$1" in
    --yes) YES=1 ;;
    --all) YES=1; ALL=1 ;;
esac

ask() {   # ask "質問" → y なら 0
    [ "$YES" = 1 ] && return 0
    printf '%s [y/N] ' "$1"
    read -r a
    [ "$a" = "y" ] || [ "$a" = "Y" ]
}

echo "VirtualDeck をアンインストールします。"
ask "続けますか？" || { echo "やめました。"; exit 0; }

# 1. ログイン時の自動起動を外す（アプリ自身にしか外せないので、消す前に頼む）
#    古いビルドは --login を知らず、渡すとボタン板が起動してしまうので、対応しているときだけ
if [ -x "$BIN" ] && grep -a -q -- '--login の結果' "$BIN"; then
    "$BIN" --login off || true
elif [ -d "$APP" ]; then
    echo "メモ: 古いビルドなので、ログイン時の自動起動は外せませんでした。"
    echo "      残っていたら システム設定 › 一般 › ログイン項目 から VirtualDeck を外してください。"
fi

# 2. 終了させる
if pgrep -x VirtualDeck >/dev/null; then
    osascript -e 'tell application id "'"$BUNDLE_ID"'" to quit' >/dev/null 2>&1 || true
    sleep 1
    pkill -x VirtualDeck 2>/dev/null || true
fi

# 3. アプリ本体と、ビルドしてできたもの
if [ -d "$APP" ]; then
    rm -rf "${APP:?}"
    echo "削除: $APP"
fi
if [ -d "$BUILD" ]; then
    rm -rf "${BUILD:?}"
    echo "削除: $BUILD"
fi

# 4. アクセシビリティの許可と、macOS が持っている設定
tccutil reset All "$BUNDLE_ID" >/dev/null 2>&1 || true
defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true

# 5. ボタンの設定（deck.json・deck.pos・icons/・error.log）
if [ -d "$DATA" ]; then
    if [ "$ALL" = 1 ] || { [ "$YES" = 0 ] && ask "ボタンの設定と画像（$DATA）も削除しますか？"; }; then
        rm -rf "${DATA:?}"
        echo "削除: $DATA"
    else
        echo "残しました: $DATA"
    fi
fi

echo "アンインストールしました。"
