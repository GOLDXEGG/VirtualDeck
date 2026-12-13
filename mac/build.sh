#!/bin/sh
# VirtualDeck.app をビルドする（Xcode のコマンドラインツールだけで OK）
#   ./build.sh            … build/VirtualDeck.app を作る
#   ./build.sh --install  … さらに /Applications にコピーする
#
# 署名について: アクセシビリティの許可は「署名」にひもづきます。
# Apple Development などの証明書があればそれで署名するので、作り直しても許可が外れません。
# 無い場合はアドホック署名になり、作り直すたびに許可をやり直す必要があります。
# 使う証明書は SIGN_IDENTITY="…" で指定することもできます。
set -e
cd "$(dirname "$0")"

APP="build/VirtualDeck.app"
ARCH="$(uname -m)"
mkdir -p build

# Xcode のライセンスに未同意でも、Command Line Tools があればそちらでビルドする
if ! xcrun --show-sdk-path >/dev/null 2>&1 && [ -d /Library/Developer/CommandLineTools ]; then
    export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

# SDK がコンパイラより新しいとビルドできないので、使える SDK を新しい順に試す
if [ -z "$SDKROOT" ]; then
    echo 'import AppKit' > build/sdkcheck.swift
    if ! swiftc -typecheck build/sdkcheck.swift >/dev/null 2>&1; then
        SDKDIR="$(xcode-select -p 2>/dev/null)"
        [ -n "$DEVELOPER_DIR" ] && SDKDIR="$DEVELOPER_DIR"
        for sdk in $(ls -d "$SDKDIR"/SDKs/MacOSX[0-9]*.sdk "$SDKDIR"/Platforms/MacOSX.platform/Developer/SDKs/MacOSX[0-9]*.sdk 2>/dev/null \
                     | while read -r p; do echo "$(basename "$p") $p"; done | sort -rV | cut -d' ' -f2-); do
            if SDKROOT="$sdk" swiftc -typecheck build/sdkcheck.swift >/dev/null 2>&1; then
                export SDKROOT="$sdk"; echo "SDK: $sdk"; break
            fi
        done
    fi
    rm -f build/sdkcheck.swift
fi

echo "コンパイル中…"
swiftc -O -swift-version 5 -target "$ARCH-apple-macos13.0" \
    -o build/VirtualDeck Sources/*.swift

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/VirtualDeck "$APP/Contents/MacOS/VirtualDeck"
cp Info.plist "$APP/Contents/Info.plist"

# アイコン（Windows 版と同じ画像から作る）
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
SRC=../windows/assets/app.png
for s in 16 32 128 256; do
    sips -z $s $s "$SRC" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d "$SRC" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# 署名
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Apple Development[^"]*\)".*/\1/p' | head -1)
fi
[ -z "$SIGN_IDENTITY" ] && SIGN_IDENTITY="-"
xattr -cr "$APP"
if ! codesign --force --sign "$SIGN_IDENTITY" "$APP" 2>/dev/null; then
    sleep 1; xattr -cr "$APP"   # Finder が付ける属性で失敗することがあるので1回だけやり直す
    codesign --force --sign "$SIGN_IDENTITY" "$APP"
fi
echo "署名: $SIGN_IDENTITY"
echo "OK: mac/$APP"

if [ "$1" = "--install" ]; then
    pkill -x VirtualDeck 2>/dev/null && sleep 0.5 || true
    rm -rf /Applications/VirtualDeck.app   # 上書きせず作り直す（署名の食い違いで起動できなくなるのを防ぐ）
    cp -R "$APP" /Applications/
    echo "インストール: /Applications/VirtualDeck.app"
fi
