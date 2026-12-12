# Changelog

All notable changes to Linux Port Killer are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-12-12

### Added

- Settings hub (`Ctrl+,`) with Appearance, Refresh & Scan, Panels & Columns, and Behavior pages; every control applies live and persists.
- Searchable Feature Explorer (`F1`) cataloging every capability, plus a Keyboard Shortcuts dialog.
- Kill Port by Number dialog (`Ctrl+K`) and a session Kill History dialog.
- Visual Query Builder dialog that composes search tokens from a field, operator, and value.
- Open in Browser action (`Ctrl+B`) for TCP ports, using an http/https localhost URL.
- HTML report export alongside CSV, JSON, and Markdown; Copy Selected Rows as TSV; Copy All Visible as JSON.
- CLI snapshot modes `--csv`, `--markdown`/`--md`, and `--html` printing to stdout without a display.
- Symbolic icons across view modes, quick filters, telemetry, context menus, tools menu, and inspector actions.
- New shortcuts: `F6` cycles views, `Ctrl+P` pauses/resumes refresh, `Ctrl+B` opens the browser, `Ctrl+K` kills by port.
- Responsive compact layout that collapses header labels, telemetry items, and table columns down to a 340px-wide window.
- Optional new-port desktop notifications and a toggle for `[new]` badges.
- Column chooser, process-icon toggle, animation toggle, survivor-check toggle, and unfocused-window throttling.
- Touch-friendly kinetic and overlay scrolling.
- Website: light/dark theme toggle, fully responsive mobile navigation with backdrop, hidden scrollbars, and mobile polish.
- About, Topics, and Releases sections on the website, with Open Graph, Twitter card, and JSON-LD metadata.
- Long-form documentation: Feature Catalog, Design System, and Release History, plus six new architecture diagrams in the README.
- Automated release workflow on version tags and citation metadata (`CITATION.cff`).

### Changed

- Reworked the White and Dark palettes across every widget: header bar, table, headers, popovers, menus, tooltips, entries, notebook tabs, switches, progress bars, and dialogs.
- Scrollbars are now invisible in both themes while wheel, touch, keyboard, and touch scrolling keep working.
- Interface animations are disabled by default for silent, flicker-free reloads.
- Faster refresh loop: diff-based cell updates, O(1) subtitle counts, skipped refilters when no query is active, and `scandir`-based fd walking.
- Version bumped to 1.2.0.

## [1.1.0] - 2026-12-10

### Added

- Advanced query syntax in the search box: `port:8080`, `port:3000-4000`,
  `port:>1024`, `pid:123`, `user:ahmed`, `proto:tcp`, `state:LISTEN`,
  `svc:http`, `addr:127.0.0.1`, `cmd:node`, `mem:>100M`, `cpu:>5`, all ANDed.
- Headless CLI modes: `--list` (aligned table), `--json` (export schema), and
  `--kill-port=PORT` with `--force` and `--yes`.
- `--query=TEXT` to pre-fill the GUI search with an advanced query.
- TCP **Test Connection** action in the context menu and inspector.
- New-port `[new]` badges on rows that appeared since the previous refresh.
- **Kill All Visible Ports...** action and **Markdown** snapshot export.
- **Mine** quick filter for ports owned by your processes.
- Peer endpoint details in tooltips and the inspector.
- Copy Endpoint and Copy as JSON context actions.
- Shared pure-logic query engine used by both the GUI and CLI.
- Additional automated tests for query matching, TCP probing, serializers, and
  headless CLI list/json/kill flows.

### Changed

- Port owner names now show the process name (e.g. `node`) rather than the
  inherited cgroup application name; the Apps view still groups by app.
- The TCP/UDP quick filters now correctly include `tcp6`/`udp6` sockets.
- Version bumped to 1.1.0.

## [1.0.0] - 2026-12-09

### Added

- Single-file `port-killer.sh` GTK 3 GUI with embedded pure-`/proc` Python engine.
- Ports (grouped endpoints), Apps (grouped by process), and All Sockets views.
- TCP/UDP/IPv4/IPv6 socket parsing from `/proc/net/{tcp,tcp6,udp,udp6}` with
  service-name resolution from `/etc/services`.
- Inode-to-PID mapping by walking `/proc/<pid>/fd` symlinks, with strict
  user-UID scoping and `(pid, starttime)` metadata caching.
- White (Light), Obsidian Dark, and System themes with linked header buttons.
- Checkbox multi-selector, Select All header checkbox, live search, and
  TCP / UDP / IPv6 / Established quick filters.
- Mandatory kill confirmation with Cancel focused, critical-process,
  ancestor-process, and SSH port 22 warnings.
- Two-stage SIGTERM then SIGKILL survivor recovery after 1.3 seconds.
- Kill Process Tree, Pause/Resume (SIGSTOP/SIGCONT), and Renice presets.
- Collapsible Port Inspector with Copy Port/PID/Command and Open Folder.
- CSV and JSON snapshot export of visible rows.
- Live telemetry strip with Cairo CPU sparkline, RAM bar, Swap, listening
  port counter, and load average.
- HeaderBar self-installer (`--install` / `--uninstall` and GUI Install button).
- Zenity checklist fallback backed by `ss`/`netstat` when GTK 3 is unavailable.
- Optional desktop notifications (`Notify 0.7`) and tray indicator
  (`AyatanaAppIndicator3 0.1`).
- Persistent settings in `~/.config/port-killer/settings.json`.
- Debian `.deb`, universal AppImage, and reference Flatpak manifests.
- Automated test suite covering shell syntax, CLI, installer round-trip,
  `/proc` parsing, live listener-to-PID mapping, row builders, and GTK window
  interaction under Xvfb.
- CI workflow for ShellCheck, desktop/AppStream validation, unit tests, and
  DEB packaging.
