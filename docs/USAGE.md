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
- Quick chips: **All**, **TCP**, **UDP**, **IPv6**, **Established**.
- Filters combine: for example `--all` + **Established** + query `:443`.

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

## Pause, Resume & Renice

- **Pause** sends `SIGSTOP` to all PIDs of the selection; the button becomes
  **Resume** (`SIGCONT`) and rows show a `[Paused]` badge.
- Right-click -> **Set Priority (Renice)**: High (`-5`), Normal (`0`),
  Low (`+10`), Idle (`+19`). Negative values may require `CAP_SYS_NICE`.

## Inspector

Toggle with `Ctrl+I` or the **Inspector** button. It shows the endpoint
(protocol, address, service, state, socket count), owner process details
(PID, PPID, PGID, process state, nice, threads, uptime), executable path,
command line, and cgroup scope. Buttons: **Copy Port**, **Copy PID**,
**Copy Cmd**, **Open Folder**.

## Export

Menu -> **Export Visible Ports to CSV...** or **... to JSON...**. Only rows that
pass the current search/filter are exported, sorted by port. See the README for
the JSON schema and CSV column list.

## Themes & Refresh

- Linked header buttons **White | Dark | Auto** (or `Ctrl+T` cycles).
- Refresh speed combo: **1s**, **2s**, **3s**, **5s**, **Paused**.
- `F5` or `Ctrl+R` refreshes immediately.

## Tray & Notifications

- `--tray` adds an AppIndicator when `AyatanaAppIndicator3` is installed.
- Kill results are reported through `libnotify` when available (toggle in
  settings via `notify_kill`).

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
  "notify_kill": true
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
| `Space` | Toggle highlighted checkboxes |
| `Delete` | Kill dialog |
| `Enter` / double-click | Kill single row / toggle when multi-selecting |
| `F5`, `Ctrl+R` | Refresh |
| `Esc` | Clear search |
