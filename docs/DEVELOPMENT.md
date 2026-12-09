# Development & Testing Guide

## Repository Layout

```
.
├── port-killer.sh                      # the entire application
├── install.sh                          # user-local installer wrapper
├── packaging/
│   ├── build-appimage.sh
│   ├── build-deb.sh
│   ├── io.github.ahmedbakr78.PortKiller.{desktop,metainfo.xml,png}
│   └── flatpak/io.github.ahmedbakr78.PortKiller.yml
├── tests/test_port_killer.py
├── docs/
└── .github/workflows/ci.yml
```

## Running Locally

```bash
./port-killer.sh --all --theme=dark
./port-killer.sh --zenity          # force fallback UI
```

## Test Suite

```bash
python3 -m unittest discover -s tests -v
xvfb-run -a python3 -m unittest discover -s tests -v   # includes GUI tests
```

The suite has three layers:

1. **ShellAndCliTests** - `bash -n`, emoji policy, `--help`/`--version`,
   invalid-argument exit codes, install/uninstall round-trip in a temp HOME,
   desktop/meta/png packaging checks.
2. **PureLogicTests** - executes only the embedded section above the
   `# ======== GTK UI ========` marker, so it runs without GTK. Covers address
   decoding, state helpers, `/proc/net` line parsing, live socket tables,
   service lookup, cgroup parsing, row builders, descendant collection, settings
   persistence, advanced query matching with quick filters, TCP port probing,
   CSV/JSON/Markdown serializers, and end-to-end mapping of a real child
   listener to its PID.
3. **GuiTests** - requires GTK 3 and a display; skipped otherwise. Validates
   CSS parsing and drives the window: theme switches, checkbox selection,
   pause/resume, quick filters, view switching, search, CSV/JSON export,
   select-all, and signal delivery.

## CI Pipeline

`.github/workflows/ci.yml` installs GTK, Xvfb, ShellCheck, and packaging tools,
then runs:

```bash
bash -n port-killer.sh install.sh packaging/build-appimage.sh packaging/build-deb.sh
shellcheck -S warning port-killer.sh install.sh packaging/build-appimage.sh packaging/build-deb.sh
desktop-file-validate packaging/io.github.ahmedbakr78.PortKiller.desktop
appstreamcli validate --no-net packaging/io.github.ahmedbakr78.PortKiller.metainfo.xml
xvfb-run -a python3 -m unittest discover -s tests -v
./packaging/build-deb.sh
```

## Code Guidelines

- Pure logic must not import `gi`; keep it above the marker.
- No emojis in source, UI, or docs - use GTK symbolic icons.
- Every destructive action needs a Cancel-focused confirmation.
- Never signal a process owned by another UID.
- Escape all dynamic text before Pango markup.
- Update `CHANGELOG.md` for user-visible changes.
- Keep the script dependency-free at runtime beyond GTK 3 / Zenity.

## Extending

- **New view**: add a `view_mode` branch in `build_port_rows()` and a radio
  button in `_build_ui()`.
- **New column**: append a type to the `Gtk.TreeStore`, a constant, a renderer
  column, and a value in `_format_row_tuple()` (order must match).
- **New filter chip**: add an entry to the quick-filter loop and a predicate in
  `row_matches_filters()`.
- **New query field**: add it to `QUERY_FIELDS`, handle it in
  `_match_query_token()`, and extend `_row_haystack()` if it is text-based.
- **New CLI mode**: add a wrapper flag that exports `PORT_KILLER_CLI`, then
  branch in `cli_main()`.
- **New protocol table**: extend `PROC_NET_SOURCES` and `socket_state_label()`.
