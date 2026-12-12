# Release History & Artifact Guide

Every release of Linux Port Killer ships the same single-file engine plus
portable packages. This page records what changed, what was published, and how
to verify a download.

Current version: **1.2.0** (2026-12-12)

---

## Release channels

| Channel | Source | Best for |
| --- | --- | --- |
| GitHub Releases | `dist/` artifacts | Everyone |
| AppImage | `Linux_Port_Killer-<version>-x86_64.AppImage` | Any x86_64 distribution |
| Debian package | `linux-port-killer_<version>_all.deb` | Ubuntu, Debian, Zorin |
| Flatpak manifest | `packaging/flatpak/` | Sandbox-friendly installs |
| Source | `port-killer.sh` | Auditing, hacking, minimal systems |

---

## 1.2.0 - Design & Controls release (2026-12-12)

### Highlights

- Rebuilt White and Dark stylesheets for every widget, with invisible
  scrollbars and silent, animation-free refresh.
- Responsive layout down to a 340px window with touch-friendly scrolling.
- Settings hub (`Ctrl+,`), searchable Feature Explorer (`F1`), Keyboard
  Shortcuts, About, and Kill History dialogs.
- Visual Query Builder, Kill Port by Number (`Ctrl+K`), Open in Browser
  (`Ctrl+B`), HTML report export, TSV/JSON clipboard actions.
- CLI snapshot modes `--csv`, `--markdown`, and `--html`.
- Faster refresh loop with diff-based cell updates and skipped refilters.

### Upgrade notes

- Settings are backward compatible; new keys get defaults on first launch.
- The version is bumped in the desktop entry, AppStream metadata, docs, and
  packaging scripts.
- `settings.json` gains `notify_new`, `highlight_new`, `animations`,
  `show_icons`, `throttle_unfocused`, `survivor_check`, and `columns`.

### Artifacts

- `dist/Linux_Port_Killer-1.2.0-x86_64.AppImage`
- `dist/linux-port-killer_1.2.0_all.deb`
- `port-killer.sh` (source)
- `docs/` website

---

## 1.1.0 - Power release (2026-12-10)

### Highlights

- Advanced query syntax with ranges, comparators, and field filters.
- Headless CLI: `--list`, `--json`, `--kill-port` with `--force` and `--yes`.
- `--query=TEXT` to pre-fill the GUI search.
- TCP connection testing, new-port badges, Kill All Visible, Markdown export,
  Mine quick filter, peer endpoint details, Copy Endpoint, Copy as JSON.
- Shared pure-logic query engine and more automated tests.

### Upgrade notes

- Version bumped to 1.1.0.
- Owner names now show the process name; the Apps view still groups by app.
- TCP/UDP quick filters correctly include `tcp6`/`udp6`.

---

## 1.0.0 - Initial release (2026-12-09)

### Highlights

- Single-file `port-killer.sh` GTK 3 GUI with an embedded pure-`/proc` engine.
- Ports, Apps, and All Sockets views.
- TCP/UDP/IPv4/IPv6 parsing with service-name resolution.
- Inode-to-PID mapping with UID scoping and `(pid, starttime)` caching.
- White, Dark, and System themes.
- Checkbox multi-selector, Select All, live search, quick filters.
- Mandatory kill confirmation with critical/ancestor/SSH warnings.
- Two-stage SIGTERM -> SIGKILL survivor recovery.
- Kill Tree, Pause/Resume, Renice, Inspector, CSV/JSON export.
- Live telemetry strip with CPU sparkline.
- Self installer, Zenity fallback, notifications, optional tray.
- AppImage, DEB, and Flatpak packaging.

---

## Artifact naming

| Pattern | Meaning |
| --- | --- |
| `Linux_Port_Killer-<version>-x86_64.AppImage` | Universal 64-bit AppImage |
| `linux-port-killer_<version>_all.deb` | Architecture-independent Debian package |
| `port-killer.sh` | The complete application source |

---

## Verifying a download

```bash
# AppImage
chmod +x Linux_Port_Killer-1.2.0-x86_64.AppImage
./Linux_Port_Killer-1.2.0-x86_64.AppImage --version

# Debian package
dpkg-deb -I linux-port-killer_1.2.0_all.deb
sudo apt install ./linux-port-killer_1.2.0_all.deb

# Source
bash -n port-killer.sh
./port-killer.sh --version
```

Expected version output: `Linux Port Killer 1.2.0`.

---

## Release checklist (maintainers)

1. Update the version in `port-killer.sh`, packaging scripts, metadata, docs,
   and tests.
2. Add a `CHANGELOG.md` entry and a section on this page.
3. Run `python3 -m unittest tests.test_port_killer -v`.
4. Rebuild packages with `packaging/build-appimage.sh` and
   `packaging/build-deb.sh`.
5. Verify `--version`, `--help`, `--list`, and the GUI on a desktop with GTK.
6. Tag the commit (`git tag -a v1.2.0 -m "v1.2.0"`) and push the tag.
7. Create the GitHub release, attach the AppImage and DEB, and paste the
   changelog.
8. Confirm the website version and install commands match the release.
