#!/usr/bin/env bash
# Build universal Linux_Port_Killer-1.1.0-x86_64.AppImage

set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="${ROOT_DIR}/packaging"
BUILD_DIR="${ROOT_DIR}/build/appimage"
APPDIR="${BUILD_DIR}/AppDir"
TOOLS_DIR="${ROOT_DIR}/build/tools"
DIST_DIR="${ROOT_DIR}/dist"
VERSION="1.1.0"
OUT_APPIMAGE="${DIST_DIR}/Linux_Port_Killer-${VERSION}-x86_64.AppImage"
SRC_PNG="${PKG_DIR}/io.github.ahmedbakr78.PortKiller.png"

rm -rf "$APPDIR"
mkdir -p \
    "${APPDIR}/usr/bin" \
    "${APPDIR}/usr/share/applications" \
    "${APPDIR}/usr/share/metainfo" \
    "$TOOLS_DIR" "$DIST_DIR"

install -m 0755 "${ROOT_DIR}/port-killer.sh" "${APPDIR}/usr/bin/port-killer"
install -m 0644 "${PKG_DIR}/io.github.ahmedbakr78.PortKiller.desktop" "${APPDIR}/io.github.ahmedbakr78.PortKiller.desktop"
install -m 0644 "${PKG_DIR}/io.github.ahmedbakr78.PortKiller.desktop" "${APPDIR}/usr/share/applications/io.github.ahmedbakr78.PortKiller.desktop"
install -m 0644 "${PKG_DIR}/io.github.ahmedbakr78.PortKiller.metainfo.xml" "${APPDIR}/usr/share/metainfo/io.github.ahmedbakr78.PortKiller.metainfo.xml"

install -m 0644 "$SRC_PNG" "${APPDIR}/io.github.ahmedbakr78.PortKiller.png"
install -m 0644 "$SRC_PNG" "${APPDIR}/.DirIcon"
for sz in 512 256 128 64 48; do
    dest_dir="${APPDIR}/usr/share/icons/hicolor/${sz}x${sz}/apps"
    mkdir -p "$dest_dir"
    if [[ "$sz" -eq 512 ]]; then
        install -m 0644 "$SRC_PNG" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    elif command -v convert >/dev/null 2>&1; then
        convert "$SRC_PNG" -resize "${sz}x${sz}" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    else
        install -m 0644 "$SRC_PNG" "${dest_dir}/io.github.ahmedbakr78.PortKiller.png"
    fi
done

cat > "${APPDIR}/AppRun" <<'EOF'
#!/usr/bin/env bash
HERE="$(dirname -- "$(readlink -f -- "$0")")"
export APPDIR="${HERE}"
export PATH="${HERE}/usr/bin:${PATH}"
exec "${HERE}/usr/bin/port-killer" "$@"
EOF
chmod 0755 "${APPDIR}/AppRun"

if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "${APPDIR}/io.github.ahmedbakr78.PortKiller.desktop"
fi
if command -v appstreamcli >/dev/null 2>&1; then
    appstreamcli validate --no-net "${APPDIR}/usr/share/metainfo/io.github.ahmedbakr78.PortKiller.metainfo.xml"
fi

APPIMAGETOOL_BIN="$(command -v appimagetool || true)"
if [[ -z "$APPIMAGETOOL_BIN" ]]; then
    APPIMAGETOOL_BIN="${TOOLS_DIR}/appimagetool-x86_64.AppImage"
    if [[ ! -x "$APPIMAGETOOL_BIN" ]]; then
        echo "Downloading appimagetool-x86_64.AppImage..."
        curl -fL "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage" -o "$APPIMAGETOOL_BIN"
        chmod +x "$APPIMAGETOOL_BIN"
    fi
fi

export ARCH=x86_64
if "$APPIMAGETOOL_BIN" --appimage-extract-and-run --no-appstream "$APPDIR" "$OUT_APPIMAGE" 2>/dev/null; then
    true
else
    "$APPIMAGETOOL_BIN" --no-appstream "$APPDIR" "$OUT_APPIMAGE"
fi

chmod 0755 "$OUT_APPIMAGE"
echo "Built AppImage: ${OUT_APPIMAGE}"
ls -lh "$OUT_APPIMAGE"
