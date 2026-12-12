# Usage & Power Features Guide

## Getting Started

```bash
./port-killer.sh                 # default Ports view
./port-killer.sh --all           # every socket, including established
./port-killer.sh --tcp --port=8080
./port-killer.sh --apps --theme=dark
```

The window opens with the current user's processes. Ports owned by other users
(for example a system DNS resolver on port 53) are listed for awareness but
cannot be signaled from your session.

## Views

### Ports (default)

One row per listening endpoint `(protocol, port, address)`. Columns include the
service name from `/etc/services`, the owning process, PID, user, CPU, memory,
and command. This is the view to use for "port already in use" problems.

### Apps

Listening sockets grouped by application or process. A Node or Electron app
that opens a dozen ports appears once, with a `(N ports)` badge and the port
list in the Port column. Infrastructure processes (shell, session daemons,
portals) are hidden here, exactly like a desktop task manager.

### All

Every socket in `/proc/net`, including established connections, with state,
remote peer information available in the inspector, and full process columns.
Use the **Established** quick filter to focus on active connections.

## Search & Quick Filters

- Type in the search box (`Ctrl+F`) to match port, process name, PID, user,
  address, service, socket state, cgroup app id, or command line.
- Quick chips: **All**, **Mine**, **TCP**, **UDP**, **IPv6**, **Established**.
- Filters combine: for example `--all` + **Established** + query `:443`.

### Advanced query syntax

Field tokens can be mixed with plain text; all tokens must match (AND):

| Token | Matches |
| --- | --- |
| `port:8080` | Exact port (any port of a grouped app row) |
| `port:3000-4000` | Inclusive port range |
| `port:>1024` | Comparison (`>`, `>=`, `<`, `<=`) |
| `pid:1234` | Owning PID |
| `user:ahmed` | Username substring |
| `proto:tcp` | Protocol (`tcp`, `tcp6`, `udp`, `udp6`) |
| `state:LISTEN` | Socket state substring |
| `svc:http` | Service name |
| `addr:127.0.0.1` | Local address or peer substring |
| `cmd:node` | Process name or command line |
| `mem:>100M` | Resident memory (K/M/G suffixes) |
| `cpu:>5` | CPU percentage |

Example: `port:3000-4000 proto:tcp user:ahmed` finds your TCP dev servers in
that range. Unknown `field:value` tokens are treated as plain text.

## Selecting Rows

- Click the checkbox cell, press `Space` on a highlighted row, or click
  **Select All** (`Ctrl+A`).
- The header checkbox toggles every visible row under the current filter.
- **Clear** unchecks everything, including rows hidden by a filter.
- Selections survive refreshes while the underlying port remains present.

## Killing a Port

1. Select one or more rows.
2. Click **Kill Port...** (or press `Delete`, or double-click).
3. Review the dialog - it lists the endpoint, owning process, PID, memory, and
   CPU, plus warnings for system processes, ancestors, and SSH port 22.
4. Choose **Kill (SIGTERM)**, **Force Kill (SIGKILL)**, or **Cancel**.
5. If processes survive SIGTERM for 1.3 seconds, a second prompt offers
   **Force Kill (SIGKILL)** or **Keep Running**.

**Kill Tree...** signals the selected processes and all descendants - useful for
launcher scripts and parent workers.

**Kill All Visible Ports...** in the tools menu batch-terminates every killable
row under the current filter through the same confirmation dialog.

**Test Connection** (context menu or inspector) opens a short TCP probe against
the selected port and reports latency or the refusal reason in the status bar.

## Pause, Resume & Renice

- **Pause** sends `SIGSTOP` to all PIDs of the selection; the button becomes
  **Resume** (`SIGCONT`) and rows show a `[Paused]` badge.
- Right-click -> **Set Priority (Renice)**: High (`-5`), Normal (`0`),
  Low (`+10`), Idle (`+19`). Negative values may require `CAP_SYS_NICE`.

## Inspector

Toggle with `Ctrl+I` or the **Inspector** button. It shows the endpoint
(protocol, address, service, state, socket count, peer), owner process details
(PID, PPID, PGID, process state, nice, threads, uptime), executable path,
command line, and cgroup scope. Buttons: **Test Port**, **Open Browser**,
**Copy Port**, **Copy PID**, **Copy Cmd**, **Open Folder**.

## Export

Menu -> **Export Visible Ports to CSV...**, **... to JSON...**,
**... to Markdown...**, or **... to HTML...**. Only rows that pass the current
search/filter are exported, sorted by port. The context menu can also copy the
selected rows as TSV or JSON, and the tools menu copies all visible rows as
JSON. See the README for the JSON schema and CSV columns.

## Settings, Feature Explorer & History

- **Settings** (`Ctrl+,` or the gear button): Appearance, Refresh & Scan,
  Panels & Columns, and Behavior. Everything applies immediately and persists.
- **Feature Explorer** (`F1`): searchable list of every capability.
- **Keyboard Shortcuts** (tools menu): full shortcut reference.
- **Kill Port by Number** (`Ctrl+K`): type a port and kill its listener.
- **Query Builder** (tools menu): compose `field:value` tokens with operators.
- **Kill History** (tools menu): every signal sent this session.
- **Kill All Visible Ports** (tools menu): batch kill under the current filter.

## Headless CLI

No display is required for these modes:

```bash
./port-killer.sh --list                      # aligned table
./port-killer.sh --list --tcp --port=8080    # filters compose
./port-killer.sh --list --query='mem:>100M'  # advanced query
./port-killer.sh --json --all > ports.json   # export schema on stdout
./port-killer.sh --csv --tcp > ports.csv     # CSV snapshot
./port-killer.sh --markdown > ports.md       # Markdown table
./port-killer.sh --html > report.html        # styled HTML report
./port-killer.sh --kill-port=5173            # asks y/N when interactive
./port-killer.sh --kill-port=5173 --yes      # no prompt (scripts)
./port-killer.sh --kill-port=5173 --yes --force   # SIGKILL
```

`--kill-port` prints the resolved owner processes first, refuses to run without
`--yes` when stdin is not a TTY, and reports survivors 1.3 seconds after
SIGTERM so you can decide whether to re-run with `--force`. Exit codes: `0`
success, `1` failure or refused, `2` invalid arguments.

## Themes & Refresh

- Linked header buttons **White | Dark | Auto** (or `Ctrl+T` cycles).
- Refresh speed combo: **1s**, **2s**, **3s**, **5s**, **Paused**.
- `F5` or `Ctrl+R` refreshes immediately. `Ctrl+P` pauses/resumes.
- Animations are off by default for silent in-place reloads; enable them in
  Settings -> Appearance if you want transitions back.
- Scrollbars are hidden in both themes; wheel, touchpad, touch, and keyboard
  scrolling still work.

## Tray & Notifications

- `--tray` adds an AppIndicator when `AyatanaAppIndicator3` is installed.
- Kill results are reported through `libnotify` when available (toggle in
  settings via `notify_kill`). New listening ports can notify separately
  (`notify_new`).

## Zenity Fallback

When GTK 3 bindings are not installed (or `--zenity` is passed), the app uses a
Zenity checklist built from `ss` (or `netstat`) output. Selection, confirmation,
and two-stage kill behavior are preserved. This requires `zenity` and
`iproute2` (or `net-tools`).

## Configuration

Settings persist in `~/.config/port-killer/settings.json`:

```json
{
  "theme": "dark",
  "view": "ports",
  "refresh_sec": 3,
  "inspector": false,
  "telemetry": true,
  "notify_kill": true,
  "notify_new": false,
  "highlight_new": true,
  "animations": false,
  "show_icons": true,
  "throttle_unfocused": true,
  "survivor_check": true,
  "columns": {}
}
```

Delete the file to restore defaults.

## Keyboard Reference

| Shortcut | Action |
| --- | --- |
| `Ctrl+F` | Focus search |
| `Ctrl+T` | Cycle theme |
| `Ctrl+I` | Toggle inspector |
| `Ctrl+A` | Select all visible |
| `Ctrl+,` | Open Settings |
| `Ctrl+P` | Pause / resume refresh |
| `Ctrl+B` | Open selected port in browser |
| `Ctrl+K` | Kill port by number |
| `F1` | Feature Explorer |
| `F6` | Cycle Ports / Apps / All |
| `Space` | Toggle highlighted checkboxes |
| `Delete` | Kill dialog |
| `Enter` / double-click | Kill single row / toggle when multi-selecting |
| `F5`, `Ctrl+R` | Refresh |
| `Esc` | Clear search |
