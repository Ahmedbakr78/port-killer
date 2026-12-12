# Architecture Deep Dive

Linux Port Killer is a single portable entrypoint (`port-killer.sh`) that embeds a
Python GTK 3 application. This document describes how data flows from raw kernel
tables to the GUI and how the code is organized.

## 1. File Layout

```
port-killer.sh
├── Bash wrapper
│   ├── usage() / install_user_app() / uninstall_user_app()
│   ├── Argument parsing (--ports, --apps, --all, --tcp, --udp, --port, --theme,
│   │                     --tray, --zenity, --install, --uninstall, -v, -h)
│   ├── Display check (DISPLAY / WAYLAND_DISPLAY)
│   ├── run_zenity_fallback()  (ss/netstat + zenity checklist)
│   └── GTK availability check -> exec python3 <<'PYEOF'
└── Embedded Python
    ├── Pure logic (no gi imports)          <- unit-testable headless
    │   ├── Dataclasses: SystemTelemetry, StaticProcMeta, ProcessInfo,
    │   │                SocketInfo, PortRow
    │   ├── Helpers: format_memory, format_duration, endpoint_text,
    │   │           user_name, service_name
    │   ├── /proc/net parsing: decode_proc_address, socket_state_label,
    │   │                     is_listening_socket, parse_proc_net_line,
    │   │                     read_socket_table, read_all_sockets
    │   ├── PortScanner (process sampling, inode owners, CPU deltas, cache)
    │   ├── Row builders: build_port_rows, collect_descendant_pids
    │   ├── Query engine: parse_query_tokens, match_query, row_matches_filters
    │   ├── Serializers: rows_to_json_payload, rows_to_csv_matrix, rows_to_markdown,
    │   │                  rows_to_html
    │   ├── Process control: send_signal_to_pids, is_pid_alive, probe_tcp_port
    │   └── CLI entry: cli_main (--list / --json / --csv / --md / --html / --kill-port)
    └── GTK UI (requires gi)                <- marker: # ======== GTK UI ========
        ├── LIGHT_CSS / DARK_CSS (full-widget themes, invisible scrollbars)
        ├── DesktopIndex, CpuSparkline
        ├── PortKillerWindow (header, telemetry, toolbar, table, inspector, action bar,
        │                     settings hub, feature explorer, history, responsive layout)
        └── main()
```

The marker `# ======== GTK UI ========` lets the test suite execute only the pure
section on machines without GTK, keeping core logic fully covered headless.

## 2. Data Model

| Dataclass | Purpose | Key Fields |
| --- | --- | --- |
| `SystemTelemetry` | System-wide counters per refresh | `cpu_percent`, `mem_used_kb`, `mem_total_kb`, `swap_used_kb`, `load_1m`, `ncpus` |
| `StaticProcMeta` | Cached immutable process metadata | `comm`, `exe_path`, `name`, `cmd`, `app_id`, `display_name`, `icon_name`, `is_critical`, `is_infra` |
| `ProcessInfo` | One sampled process | `pid`, `ppid`, `pgrp`, `state`, `cpu`, `rss_kb`, `threads`, `nice`, `uptime_sec`, `user`, ... |
| `SocketInfo` | One socket parsed from `/proc/net` | `proto`, `family`, `local_addr/port`, `remote_addr/port`, `state_code/label`, `uid`, `user`, `inode`, `is_listening`, `pids` |
| `PortRow` | One table row (endpoint, app, or socket) | Aggregated process fields + `port_text`, `protos`, `address`, `is_ipv6`, `socket_state`, `service`, `socket_count`, `ports`, `peer` |

## 3. `/proc/net` Socket Tables

Four tables are read: `/proc/net/tcp`, `tcp6`, `udp`, `udp6`. Each data line looks like:

```
sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode
 0: 0100007F:1F90 00000000:0000 0A 00000000:00000000 00:00000000 00000000  1000        0 123456
```

Relevant fields: `local_address` (hex IP + hex port), `rem_address`, `st` (state),
`uid`, and `inode`. Lines with `inode == 0` (kernel-owned time-wait entries) are skipped.

### Address Decoding

`/proc/net` stores each 32-bit word in host byte order:

```python
def decode_proc_address(hex_addr, family):
    raw = bytes.fromhex(hex_addr)
    if family == socket.AF_INET:
        return socket.inet_ntop(socket.AF_INET, raw[::-1])
    words = b"".join(raw[i:i + 4][::-1] for i in range(0, len(raw), 4))
    return socket.inet_ntop(socket.AF_INET6, words)
```

- IPv4 `0100007F` -> bytes `01 00 00 7F` -> reversed `7F 00 00 01` -> `127.0.0.1`.
- IPv6 reverses each 4-byte group, then `inet_ntop` compresses: `...01000000` -> `::1`.

### State Classification

`TCP_STATES` maps the two-hex kernel codes to labels (`0A` = LISTEN, `01` =
ESTABLISHED, `06` = TIME_WAIT, ...). For UDP, `07` means an unconnected (bound)
socket and is presented as `LISTEN`; `01` is `ESTABLISHED`. `is_listening_socket()`
is the single predicate used by the Ports and Apps views.

## 4. Inode-to-PID Mapping

A socket has no PID in `/proc/net`; the kernel exposes it through file descriptors:

1. For each process owned by the current UID, list `/proc/<pid>/fd`.
2. `readlink()` each descriptor; socket descriptors resolve to `socket:[INODE]`.
3. Build `inode_owners: INODE -> [PID, ...]` (duplicates removed).
4. Join every `SocketInfo.inode` against that map.

This is the same mechanism `lsof` and `ss -p` use. Reading other users' descriptors
is not permitted without root, which is why foreign-owned ports are listed but not
killable. The app's own PID is excluded from the map.

## 5. Process Sampling & CPU Math

`PortScanner.sample()` performs one pass over `/proc`:

- `st_uid` filter, then parse `/proc/<pid>/stat` (comm, state, ppid, pgrp, utime,
  stime, nice, threads, starttime) and `/proc/<pid>/statm` (RSS pages).
- CPU delta: `cpu% = 100 * ncpus * (ticks_now - ticks_prev) / delta_total_jiffies`,
  clamped to `[0, 100 * ncpus]`. First sample falls back to lifetime average.
- Uptime: `system_uptime - starttime / CLK_TCK`.
- Ancestors of the app are marked by walking `ppid` links to PID 1.
- Metadata cache keyed by `(pid, starttime)` avoids re-reading `cmdline`,
  `cgroup`, `exe` and re-resolving desktop icons; exited keys are pruned.

## 6. Row Builders

| View | Grouping Key | Notes |
| --- | --- | --- |
| Ports | `ep:<proto>:<port>:<addr>` | One row per listening endpoint; ownerless endpoints still appear |
| Apps | `app:<app_id>` or `proc:<name>` | Only listening sockets with owners; infrastructure processes hidden |
| All | `sock:<proto>:<inode>` | Every socket including established connections |

Each builder aggregates CPU, RSS, threads, and uptime across unique owner PIDs,
computes `root_pids` (PIDs whose parent is not also in the set), and records
whether any member is critical or an ancestor.

## 7. GTK Model Schema

A single `Gtk.TreeStore` with 19 typed columns feeds a `TreeModelFilter` and a
`TreeModelSort`:

| Index | Column | Type | Sorted By |
| --- | --- | --- | --- |
| 0 | Checked | bool | - |
| 1 | Key | str | - |
| 2 | Icon | GdkPixbuf | - |
| 3 | Label markup | str | - |
| 4 | Name sort | str | Task column |
| 5-6 | Port text / value | str / int | Port column (numeric) |
| 7-8 | Proto / Address | str | Columns |
| 9 | PID | int | PID column |
| 10-11 | User / Socket state | str | Columns |
| 12-13 | CPU text / value | str / float | CPU column |
| 14-15 | Memory text / value | str / int | Memory column |
| 16-17 | Uptime text / value | str / float | Uptime column |
| 18 | Command | str | Command column |

`_sync_flat_store()` updates rows in place by key, removing stale rows and
appending new ones, so selection, sorting, and scroll position stay stable.

## 8. Theme Engine

`apply_theme(mode)` removes the previous `Gtk.CssProvider`, then:

- `light`: prefer-dark = False, apply `LIGHT_CSS`.
- `dark`: prefer-dark = True, apply `DARK_CSS`.
- `system`: reset the property and apply no provider.

Both stylesheets use `background-image: none;` at `STYLE_PROVIDER_PRIORITY_USER`
so they win over desktop gradients. The Cairo sparkline receives a matching
palette via `is_dark`.

## 9. Kill Pipeline

1. Confirmation dialog (Cancel focused) builds target PID labels from
   `root_pids` (SIGTERM) or every PID (SIGKILL / tree).
2. `_send_signal_to_pids()` calls `os.kill()` directly, collecting
   `PermissionError`/`OSError` messages.
3. On SIGTERM, a 1300 ms timer checks liveness, ignoring zombies, and offers
   SIGKILL for survivors.
4. The table refreshes 250 ms after signaling.

## 10. Performance

- No external processes are spawned per refresh in GTK mode.
- `(pid, starttime)` caching keeps static metadata reads to one hit per process.
- Socket tables are small (a few hundred lines); the descriptor walk is the
  dominant cost and is bounded by the number of own processes x descriptors.
- Refresh intervals of 1/2/3/5 s (or Paused) are user-selectable.

## 11. Query Engine

`parse_query_tokens()` splits a search string into `(field, value)` tokens. A
token is typed only when its prefix is a known field (`port`, `pid`, `user`,
`proto`, `state`, `svc`, `addr`, `cmd`, `mem`, `cpu`); anything else becomes a
plain-text token. `match_query()` requires every token to match (AND).

Numeric fields accept `N`, `N-M`, `>N`, `>=N`, `<N`, `<=N` and `K/M/G` suffixes
through `_numeric_matcher()`. Memory values are in KB, so `mem:>100M` means
more than 102400 KB. `row_matches_filters()` layers the quick-filter chips
(`tcp`, `udp`, `ipv6`, `est`, `mine`) on top, and is shared verbatim by the GUI
and the CLI.

## 12. Headless CLI

`cli_main()` runs only when the process is `__main__` and the wrapper exported
`PORT_KILLER_CLI`. It returns `-1` to continue into the GTK UI, or an exit code
for:

- `--list`: sample once, filter, sort by port, print an aligned table.
- `--json`: print `rows_to_json_payload()` - the same schema as the GUI export.
- `--kill-port=PORT`: resolve listening owners, print them, require `--yes`
  when stdin is not a TTY, send SIGTERM (or SIGKILL with `--force`), then report
  survivors after 1.3 s. It never signals processes owned by another user.

Because these modes run before the `gi` import, they work on servers with no
display and no GTK installation.
