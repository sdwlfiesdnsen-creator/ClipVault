#!/bin/bash
# Собирает ClipVault.app и кладёт его в папку проекта.
# Запуск:  bash build.sh
set -e
cd "$(dirname "$0")"

if [ ! -f AppIcon.icns ]; then
    echo "→ Генерация иконки…"
    swift scripts/make-icon.swift
fi

echo "→ Компиляция (release)…"
swift build -c release

APP="ClipVault.app"
BIN=".build/release/ClipVault"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ClipVault"
[ -f AppIcon.icns ] && cp AppIcon.icns "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>            <string>ClipVault</string>
    <key>CFBundleDisplayName</key>     <string>ClipVault</string>
    <key>CFBundleIdentifier</key>      <string>com.vlad.clipvault</string>
    <key>CFBundleVersion</key>         <string>1.1</string>
    <key>CFBundleShortVersionString</key> <string>1.1</string>
    <key>CFBundleExecutable</key>      <string>ClipVault</string>
    <key>CFBundleIconFile</key>        <string>AppIcon</string>
    <key>CFBundlePackageType</key>     <string>APPL</string>
    <key>LSMinimumSystemVersion</key>  <string>14.0</string>
    <key>LSUIElement</key>             <true/>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
PLIST

# ad-hoc подпись, чтобы приложение нормально жило локально
codesign --force --sign - "$APP" 2>/dev/null || true

echo "✓ Готово: $(pwd)/$APP"
echo "  Запустить сейчас:   open $APP"
echo "  Поставить насовсем: cp -R $APP /Applications/ && open /Applications/$APP"
