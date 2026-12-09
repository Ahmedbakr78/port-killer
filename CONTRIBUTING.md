# Contributing to Linux Port Killer

Thanks for your interest in improving Linux Port Killer.

## Development Setup

Requirements: `bash`, `python3`, `python3-gi`, `gir1.2-gtk-3.0`, `zenity`,
`iproute2`, and optionally `shellcheck`, `desktop-file-utils`, `appstream`,
`imagemagick`, and `xvfb`.

```bash
git clone https://github.com/Ahmedbakr78/port-killer.git
cd port-killer
chmod +x port-killer.sh install.sh packaging/*.sh
./port-killer.sh
```

## Before Opening a Pull Request

Run the same checks as CI:

```bash
bash -n port-killer.sh install.sh packaging/build-appimage.sh packaging/build-deb.sh
shellcheck -S warning port-killer.sh install.sh packaging/build-appimage.sh packaging/build-deb.sh
desktop-file-validate packaging/io.github.ahmedbakr78.PortKiller.desktop
appstreamcli validate --no-net packaging/io.github.ahmedbakr78.PortKiller.metainfo.xml
xvfb-run -a python3 -m unittest discover -s tests -v
```

## Code Guidelines

- Keep the app a single portable `port-killer.sh` entrypoint with the embedded
  Python block delimited by `PYEOF`.
- Never introduce emojis in UI labels, source, or documentation - use GTK
  symbolic icons instead.
- Never add a destructive action without a Cancel-focused confirmation dialog.
- Keep the pure-logic section (above `# ======== GTK UI ========`) free of
  `gi` imports so it stays unit-testable on headless systems.
- Preserve user-UID scoping: never signal processes owned by other users.
- Update `CHANGELOG.md` and the relevant file in `docs/` with user-visible changes.

## Reporting Bugs

Use the GitHub issue template and include your distribution, display server
(Wayland/X11), install method, version, reproduction steps, and expected vs
actual behavior.
