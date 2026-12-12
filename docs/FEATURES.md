# Linux Port Killer - Complete Feature Catalog

This is the long-form catalog of every capability in Linux Port Killer 1.2.0.
The same list is available inside the app through the **Feature Explorer** (`F1`),
and the short version lives in the [README](../README.md).

All features are free, unlimited, offline, and included in every package.
No account, no telemetry, no network calls.

---

## 1. Views & Discovery

| Feature | What it does |
| --- | --- |
| **Ports view** | One row per listening endpoint, grouped by `(protocol, port, address)`. The fastest answer to "what is on 8080?". |
| **Apps view** | Groups every listening socket of a process or application into one killable row. Ideal for Electron, Node, Flatpak, and IDE processes that open many ports. |
| **All Sockets view** | Every TCP/UDP socket, including established connections, with local port, peer, state, CPU, memory, uptime, and command. |
| **Live search** | Filters while you type across name, port, PID, user, address, service, state, peer, command, and app ID. `Ctrl+F` focuses it. |
| **Advanced query syntax** | `port:8080`, `port:3000-4000`, `port:>1024`, `pid:123`, `user:ahmed`, `proto:tcp`, `state:LISTEN`, `svc:http`, `addr:127.0.0.1`, `cmd:node`, `mem:>100M`, `cpu:>5` - all ANDed. |
| **Visual Query Builder** | Pick a field, operator, and value; the token is previewed and appended to the search box. |
| **Quick filter chips** | All, Mine, TCP, UDP, IPv6, Established - stacked on top of the search query. |
| **View cycling** | `F6` rotates Ports -> Apps -> All. |
| **IPv4 + IPv6** | `tcp`, `tcp6`, `udp`, and `udp6` are parsed from `/proc/net` with correct per-32-bit-group address decoding. |

---

## 2. Selection & Batch Actions

| Feature | What it does |
| --- | --- |
| **Checkbox selector** | Per-row checkboxes, `Space` on highlighted rows, a header Select-All checkbox, and Select All / Clear buttons. |
| **Selection survives refresh** | Checked keys are kept across telemetry ticks and view updates. |
| **Dynamic kill label** | The action bar counts the selection live: `Kill 3 Ports...`. |
| **Kill All Visible** | Batch-terminates every killable row under the current filter with the same confirmation flow. |
| **Multi-row context menu** | Right-click acts on the whole checked or highlighted set. |

---

## 3. Safety & Process Control

| Feature | What it does |
| --- | --- |
| **Mandatory confirmation** | Every kill opens a dialog with **Cancel** focused by default. |
| **SIGTERM first** | Polite termination of root PIDs, giving apps a chance to save. |
| **1.3 s survivor recovery** | Non-zombie survivors trigger an offer of **Force Kill (SIGKILL)**. Zombies count as dead. |
| **Kill Process Tree** | Recursively signals a process plus all descendants, with a preview count. |
| **Pause / Resume** | `SIGSTOP` / `SIGCONT` with a `[Paused]` badge. |
| **Renice presets** | High `-5`, Normal `0`, Low `+10`, Idle `+19`; permission errors are reported, not hidden. |
| **Critical-process warnings** | Desktop/session processes get a `[system]` badge and an explicit warning. |
| **Ancestor awareness** | If a target is an ancestor of Port Killer or your terminal, you are warned first. |
| **SSH port 22 warning** | Killing an SSH listener is called out because it can end remote sessions. |
| **UID scoping** | Only your own processes are resolved and signaled. Foreign ports are shown but not killable. |
| **No privilege escalation** | No `sudo`, no `pkexec`, no password prompts, ever. |
| **Direct syscalls** | Signals use integer PIDs with `os.kill()`, never shell interpolation. |

---

## 4. Inspector & Diagnostics

| Feature | What it does |
| --- | --- |
| **Port Inspector** (`Ctrl+I`) | Endpoint, service, socket state, socket count, peer, owner, PPID, PGID, process state, nice, threads, uptime, executable, command, cgroup scope. |
| **TCP connection tester** | Probes a TCP port with a short timeout and reports handshake latency in ms or the refusal reason. |
| **Open in Browser** (`Ctrl+B`) | Opens `http://localhost:PORT` or `https://` for TLS services. |
| **Copy actions** | Copy port, endpoint, PID, command, selected rows as TSV, selected rows as JSON, or all visible rows as JSON. |
| **Open executable folder** | `xdg-open` on the binary's directory. |
| **Rich tooltips** | Full endpoint, state, user, PID/socket count, CPU, memory, threads, and command per row. |
| **Peer details** | Established sockets show the remote endpoint in tooltips, the inspector, and JSON export. |

---

## 5. Export & Clipboard

| Format | Where | Contents |
| --- | --- | --- |
| **CSV** | GUI menu, CLI `--csv` | 14 columns: Port, Protocol, Address, State, Service, User, Process, PID, ProcessCount, CPU, MemoryKB, Threads, Uptime, Command |
| **JSON** | GUI menu, CLI `--json` | Full snapshot schema with ports array, peer, ipv6, pids, socket_count, nice, and command |
| **Markdown** | GUI menu, CLI `--markdown` | GitHub-flavored table |
| **HTML** | GUI menu, CLI `--html` | Self-contained responsive report with light/dark support and no external assets |
| **TSV** | Context menu | Selected rows for spreadsheets and terminals |
| **JSON clipboard** | Context menu, tools menu | Selected rows or all visible rows |

Only rows that pass the current search and quick filter are exported.

---

## 6. Appearance, Themes & Comfort

| Feature | What it does |
| --- | --- |
| **White theme** | Paper-white surfaces, slate text, soft borders, azure highlights. |
| **Dark theme** | Obsidian navy palette tuned for long sessions. |
| **System theme** | Follows the desktop GTK theme; the sparkline detects dark themes too. |
| **Theme cycling** | `Ctrl+T` rotates White -> Dark -> Auto. |
| **Full-widget styling** | Header bar, table, headers, popovers, menus, tooltips, entries, notebook, switches, progress bars, dialogs, window controls. |
| **Invisible scrollbars** | Scroll chrome hidden in both themes; wheel, touchpad, touch, and keyboard scrolling still work. |
| **Silent refresh** | GTK animations off by default; rows update in place without flashing. |
| **Process icons toggle** | Hide the task-column icons if you prefer a denser table. |
| **Column chooser** | Show or hide Port, Protocol, Address, PID, User, State, CPU, Memory, Uptime, Command. |
| **Icon-first controls** | Symbolic icons on views, chips, telemetry, menus, inspector, and header. |
| **Touch friendly** | Kinetic + overlay scrolling for touchscreens and tablets. |

---

## 7. Settings & In-App Help

The **Settings hub** (`Ctrl+,`) has four pages and persists every change to
`~/.config/port-killer/settings.json`:

- **Appearance**: theme, interface animations, process icons.
- **Refresh & Scan**: interval (1/2/3/5 s or Paused), highlight new ports, notify new ports, throttle when unfocused.
- **Panels & Columns**: telemetry bar, inspector, per-column visibility.
- **Behavior**: kill notifications, survivor check, reset to defaults, open settings folder.

In-app help:

- **Feature Explorer** (`F1`) - searchable catalog of everything.
- **Keyboard Shortcuts** dialog - complete reference.
- **About** dialog - version, license, project link.
- **Kill History** - timestamped session log of every signal sent.

---

## 8. Performance

| Technique | Effect |
| --- | --- |
| Pure `/proc` reads | No `ss`, `lsof`, or `netstat` spawned on refresh ticks. |
| `(pid, starttime)` metadata cache | `cmdline`, `cgroup`, executable, names, and icons are resolved once per process. |
| `scandir` fd walking | Fewer syscalls and allocations when mapping socket inodes to PIDs. |
| Diff-based cell updates | Only changed TreeStore cells are written per refresh. |
| O(1) subtitle counts | Visible row counts come from the filter model instead of a full walk. |
| Skipped refilters | No refilter is needed when no query or quick filter is active. |
| Unfocused throttling | Background windows refresh every third tick (optional). |
| In-place rows | Selection, sort, and scroll position survive every refresh. |
| Icon and service caches | Pixbufs and `/etc/services` lookups are cached. |

---

## 9. CLI & Automation

```bash
./port-killer.sh --list                      # aligned table
./port-killer.sh --list --tcp --port=8080    # filters compose
./port-killer.sh --list --query='mem:>100M'  # advanced query
./port-killer.sh --json --all > ports.json   # machine-readable snapshot
./port-killer.sh --csv --tcp > ports.csv     # CSV snapshot
./port-killer.sh --markdown > ports.md       # Markdown table
./port-killer.sh --html > report.html        # styled HTML report
./port-killer.sh --kill-port=5173            # asks y/N when interactive
./port-killer.sh --kill-port=5173 --yes      # no prompt (scripts)
./port-killer.sh --kill-port=5173 --yes --force   # SIGKILL
```

Exit codes: `0` success, `1` failure or refused, `2` invalid arguments.
No display is required for CLI modes.

---

## 10. Packaging & Integration

| Channel | Details |
| --- | --- |
| **AppImage** | Universal x86_64, single file, `--install` support. |
| **Debian package** | `/usr/bin/port-killer`, desktop entry, AppStream metadata, multi-size icons. |
| **Flatpak manifest** | Reference manifest in `packaging/flatpak/`. |
| **Source** | Single `port-killer.sh`; `install.sh` helper included. |
| **Self installer** | Header Install button and `--install` / `--uninstall`, no root required. |
| **Desktop entry** | Categories `System;Monitor;Network;` with search keywords. |
| **Zenity fallback** | Checklist UI backed by `ss`/`netstat` when GTK bindings are missing. |
| **Tray indicator** | Optional `--tray` with Ayatana AppIndicator when available. |
| **Notifications** | Optional libnotify for kill results and new ports. |

---

## 11. Compatibility

- Linux only (reads `/proc`).
- Wayland and X11.
- GTK 3 through `python3-gi`; Zenity fallback otherwise.
- Python 3.8+ for CLI modes and the GTK UI (dataclasses, f-strings).
- Bash 4+ for the wrapper.
- No third-party Python packages, no pip, no network.
