#!/usr/bin/env bash
# Build native Debian/Ubuntu/Zorin OS .deb package for Linux Port Killer

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="${ROOT_DIR}/packaging"
BUILD_DIR="${ROOT_DIR}/build/deb"
DIST_DIR="${ROOT_DIR}/dist"
VERSION="1.1.0"
PKG_NAME="linux-port-killer"
OUT_DEB="${DIST_DIR}/${PKG_NAME}_${VERSION}_all.deb"
SRC_PNG="${PKG_DIR}/io.github.ahmedbakr78.PortKiller.png"

rm -rf "$BUILD_DIR"
mkdir -p \
    "${BUILD_DIR}/DEBIAN" \
    "${BUILD_DIR}/usr/bin" \
    "${BUILD_DIR}/usr/share/applications" \
    "${BUILD_DIR}/usr/share/metainfo" \
    "${BUILD_DIR}/usr/share/doc/${PKG_NAME}" \
    "$DIST_DIR"

install -m 0755 "${ROOT_DIR}/port-killer.sh" "${BUILD_DIR}/usr/bin/port-killer"
install -m 0644 "${PKG_DIR}/io.github.ahmedbakr78.PortKiller.desktop" "${BUILD_DIR}/usr/share/applications/io.github.ahmedbakr78.PortKiller.desktop"
install -m 0644 "${PKG_DIR}/io.github.ahmedbakr78.PortKiller.metainfo.xml" "${BUILD_DIR}/usr/share/metainfo/io.github.ahmedbakr78.PortKiller.metainfo.xml"
install -m 0644 "${ROOT_DIR}/README.md" "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/README.md"
install -m 0644 "${ROOT_DIR}/LICENSE" "${BUILD_DIR}/usr/share/doc/${PKG_NAME}/copyright"

for sz in 512 256 128 64 48; do
    dest_dir="${BUILD_DIR}/usr/share/icons/hicolor/${sz}x${sz}/apps"
    mkdir -p "$dest_dir"
    if [[ "$sz" -eq 512 ]]; then
        install -m 0644 "$SRC_PNG" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    elif command -v convert >/dev/null 2>&1; then
        convert "$SRC_PNG" -resize "${sz}x${sz}" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    else
        install -m 0644 "$SRC_PNG" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    fi
done

cat > "${BUILD_DIR}/DEBIAN/control" <<EOF
Package: ${PKG_NAME}
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: all
Maintainer: Ahmedbakr78 <149273854+Ahmedbakr78@users.noreply.github.com>
Homepage: https://ahmedbakr78.github.io/port-killer/
Depends: bash, procps, python3, python3-gi, gir1.2-gtk-3.0 | zenity
Recommends: iproute2, gir1.2-ayatanaappindicator3-0.1, gir1.2-notify-0.7, zenity
Description: Fast GUI port manager and safe process killer for Linux
 Single-file GTK 3 + Zenity app that maps listening TCP/UDP ports from
 /proc to owning processes, with Ports/Apps/All views, White/Dark themes,
 checkbox multi-selector, kill tree, pause/resume, renice, inspector,
 live telemetry, CSV/JSON export, and mandatory kill confirmation.
EOF

cat > "${BUILD_DIR}/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -f -t /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 0755 "${BUILD_DIR}/DEBIAN/postinst"

cat > "${BUILD_DIR}/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -f -t /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 0755 "${BUILD_DIR}/DEBIAN/postrm"

dpkg-deb --build --root-owner-group "$BUILD_DIR" "$OUT_DEB"
echo "Built DEB package: ${OUT_DEB}"
ls -lh "$OUT_DEB"
