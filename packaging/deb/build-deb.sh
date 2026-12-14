#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-0.1.0}"
OUT_DIR="${2:-dist}"
ARCH="${3:-amd64}"

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

if [ ! -x "$ROOT/build/ajandist" ]; then
  APP_VERSION="$VERSION" "$ROOT/bin/build"
fi

mkdir -p "$STAGE/DEBIAN"
install -Dm755 "$ROOT/build/ajandist" "$STAGE/usr/bin/ajandist"
install -Dm644 "$ROOT/pkgbuild/ajandist.desktop" "$STAGE/usr/share/applications/ajandist.desktop"
install -Dm644 "$ROOT/pkgbuild/ajandist.png" "$STAGE/usr/share/icons/hicolor/1024x1024/apps/ajandist.png"
for size in 32 48 64 128 256; do
  install -Dm644 "$ROOT/pkgbuild/icons/ajandist-${size}.png" \
    "$STAGE/usr/share/icons/hicolor/${size}x${size}/apps/ajandist.png"
done
install -Dm644 "$ROOT/LICENSE" "$STAGE/usr/share/doc/ajandist/copyright"
for license in "$ROOT"/src/fonts/OFL-*.txt; do
  install -Dm644 "$license" "$STAGE/usr/share/doc/ajandist/fonts/$(basename "$license")"
done

INSTALLED_SIZE="$(du -sk "$STAGE/usr" | awk '{print $1}')"

cat > "$STAGE/DEBIAN/control" <<EOF
Package: ajandist
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: ${ARCH}
Installed-Size: ${INSTALLED_SIZE}
Maintainer: TATLINR <https://github.com/TATLINR/Ajandist>
Homepage: https://github.com/TATLINR/Ajandist
Depends: libqt6core6t64 | libqt6core6, libqt6gui6t64 | libqt6gui6, libqt6dbus6t64 | libqt6dbus6, libqt6qml6, libqt6quick6, libqt6quickcontrols2-6, libqt6multimedia6, libqt6svg6, qt6-image-formats-plugins, qml6-module-qtcore, qml6-module-qtqml-models, qml6-module-qtqml-workerscript, qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-dialogs, qml6-module-qtquick-layouts, qml6-module-qtquick-shapes, qml6-module-qtquick-window, qml6-module-qtquick-templates
Description: Dated planner with styled writing, drawings and reminders
 Ajandist is a dated desktop planner with styled writing, freehand drawing,
 stickers, note cards, habit tracking, yearly log, and desktop reminders.
EOF

mkdir -p "$ROOT/$OUT_DIR"
DEB_PATH="$ROOT/$OUT_DIR/Ajandist-${VERSION}-${ARCH}.deb"
dpkg-deb --build --root-owner-group "$STAGE" "$DEB_PATH"
echo "Built $DEB_PATH"
