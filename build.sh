#!/bin/bash
# Richiede solo i Command Line Tools (xcode-select --install)
#   ./build.sh          compila, installa in /Applications e avvia
#   ./build.sh --check  compila e basta
#   ./build.sh --ci     compila e crea dist/ScrollSplit.dmg + dist/ScrollSplit.zip (usato dalle Release)
# Variabili per la firma: SIGN_IDENTITY (default: ad-hoc), DEVELOPER_ID=1 per una firma notarizzabile.
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-}"
IDENTITY="${SIGN_IDENTITY:--}"
SIGN=(codesign --force --sign "$IDENTITY")
[[ "${DEVELOPER_ID:-}" == 1 ]] && SIGN+=(--options runtime --timestamp)

# Cartella temporanea: iCloud (Scrivania/Documenti) aggiunge attributi che rompono codesign
OUT="${TMPDIR:-/tmp}/ScrollSplitBuild"
APP="$OUT/ScrollSplit.app"
rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

for arch in arm64 x86_64; do
  xcrun swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" main.swift -o "$OUT/ScrollSplit-$arch"
done
lipo -create "$OUT/ScrollSplit-arm64" "$OUT/ScrollSplit-x86_64" -output "$APP/Contents/MacOS/ScrollSplit"
cp Info.plist "$APP/Contents/Info.plist"
cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
"${SIGN[@]}" "$APP"
codesign --verify --strict "$APP"

case "$MODE" in
  --check)
    echo "✓ Compila"
    ;;
  --ci)
    mkdir -p dist
    rm -f dist/ScrollSplit.dmg dist/ScrollSplit.zip
    ditto -c -k --keepParent "$APP" dist/ScrollSplit.zip

    # Installer: finestra "trascina in Applicazioni"
    if command -v create-dmg >/dev/null; then
      create-dmg \
        --volname "ScrollSplit" \
        --volicon AppIcon.icns \
        --window-pos 200 120 \
        --window-size 540 340 \
        --icon-size 112 \
        --icon "ScrollSplit.app" 140 160 \
        --hide-extension "ScrollSplit.app" \
        --app-drop-link 400 160 \
        dist/ScrollSplit.dmg "$APP" || rm -f dist/ScrollSplit.dmg
    fi
    if [[ ! -f dist/ScrollSplit.dmg ]]; then
      # Fallback semplice: app + collegamento ad Applicazioni
      mkdir -p "$OUT/dmg"
      ditto "$APP" "$OUT/dmg/ScrollSplit.app"
      ln -s /Applications "$OUT/dmg/Applications"
      hdiutil create -volname ScrollSplit -srcfolder "$OUT/dmg" -ov -format UDZO dist/ScrollSplit.dmg
    fi
    "${SIGN[@]}" dist/ScrollSplit.dmg
    echo "✓ Creati dist/ScrollSplit.dmg e dist/ScrollSplit.zip"
    ;;
  *)
    pkill -x ScrollSplit || true
    sleep 1
    rm -rf /Applications/ScrollSplit.app
    ditto "$APP" /Applications/ScrollSplit.app
    # La firma ad-hoc cambia a ogni build: il vecchio permesso non vale piu'
    if [[ "$IDENTITY" == "-" ]]; then
      tccutil reset Accessibility com.andreapolazzo.scrollsplit >/dev/null 2>&1 || true
    fi
    open /Applications/ScrollSplit.app
    echo "✓ Installata e avviata: concedi il permesso Accessibilita'"
    ;;
esac
