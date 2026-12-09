# Packaging & Distribution Guide

Linux Port Killer ships as a single portable shell script, a universal
AppImage, a Debian package, and a reference Flatpak manifest.

## Dependencies

Runtime:

- `bash`, `procps`, `python3`, `python3-gi`, `gir1.2-gtk-3.0`
- Fallback: `zenity` plus `iproute2` (`ss`) or `net-tools` (`netstat`)
- Optional: `gir1.2-notify-0.7` (notifications),
  `gir1.2-ayatanaappindicator3-0.1` (tray)

Build:

- `dpkg-dev` for `.deb`, `imagemagick` for icon resizing, `appimagetool`
  (downloaded automatically by the build script), `desktop-file-utils`,
  `appstream` for validation.

## 1. Portable Script

```bash
chmod +x port-killer.sh
./port-killer.sh
./port-killer.sh --install     # ~/.local/bin/port-killer + menu entry
./port-killer.sh --uninstall
```

The self-installer copies the script (or `$APPIMAGE`) to `~/.local/bin`, writes
`io.github.ahmedbakr78.PortKiller.desktop`, installs a 512x512 icon, and updates
desktop/icon caches when the tools are available.

## 2. Debian Package

```bash
./packaging/build-deb.sh
sudo apt install ./dist/linux-port-killer_1.0.0_all.deb
```

Layout:

```
/usr/bin/port-killer
/usr/share/applications/io.github.ahmedbakr78.PortKiller.desktop
/usr/share/metainfo/io.github.ahmedbakr78.PortKiller.metainfo.xml
/usr/share/icons/hicolor/{48,64,128,256,512}x.../apps/io.github.ahmedbakr78.PortKiller.png
/usr/share/doc/linux-port-killer/{README.md,copyright}
```

`DEBIAN/postinst` and `postrm` refresh the desktop database and icon cache.

## 3. AppImage

```bash
./packaging/build-appimage.sh
./dist/Linux_Port_Killer-1.0.0-x86_64.AppImage
```

The `AppDir` contains `AppRun`, the launcher, metadata, and multi-size icons.
`appimagetool` is reused from `PATH` or downloaded into `build/tools/`.

## 4. Flatpak (Reference)

```bash
flatpak-builder --user --install build-flatpak \
  packaging/flatpak/io.github.ahmedbakr78.PortKiller.yml
```

Flatpak's Bubblewrap PID namespace limits host process visibility. The manifest
is provided for reference; AppImage or `.deb` is recommended for real port
management.

## 5. Validation

```bash
desktop-file-validate packaging/io.github.ahmedbakr78.PortKiller.desktop
appstreamcli validate --no-net packaging/io.github.ahmedbakr78.PortKiller.metainfo.xml
```

## 6. Release Checklist

1. Update `APP_VERSION` in `port-killer.sh`, `VERSION` in both packaging
   scripts, and the metainfo `<release>` entry.
2. Update `CHANGELOG.md`.
3. Run `xvfb-run -a python3 -m unittest discover -s tests -v`.
4. Build `.deb` and `.AppImage`, smoke-test both.
5. Tag `vX.Y.Z`, attach artifacts to the GitHub release.
