# Changelog

All notable changes to Linux Port Killer are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
