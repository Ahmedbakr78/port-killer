[![Linux Port Killer Logo](docs/assets/logo.png)](docs/assets/logo.png)

[![Linux Port Killer Banner](docs/assets/banner.svg)](docs/assets/banner.svg)

# Linux Port Killer v1.1.0

**Fast, installable, zero-dependency Linux GUI Port Manager & Safe Process Killer - built with pure `/proc` socket telemetry, native GTK 3 icon buttons, White & Obsidian Dark themes, Ports / Apps / All views, checkbox multi-selector, Pause/Resume, Renice, Kill Process Tree, Port Inspector, CSV/JSON export, mandatory confirmation, and universal AppImage & DEB packages.**

[![Website](https://img.shields.io/badge/Website-GitHub%20Pages-2563eb?style=for-the-badge&logo=githubpages&logoColor=white)](https://ahmedbakr78.github.io/port-killer/)
[![Latest Release](https://img.shields.io/github/v/release/Ahmedbakr78/port-killer?style=for-the-badge&color=16a34a)](https://github.com/Ahmedbakr78/port-killer/releases)
[![CI Status](https://img.shields.io/github/actions/workflow/status/Ahmedbakr78/port-killer/ci.yml?style=for-the-badge&label=CI)](https://github.com/Ahmedbakr78/port-killer/actions/workflows/ci.yml)
[![AGPL-3.0 License](https://img.shields.io/badge/License-AGPL--3.0-f59e0b?style=for-the-badge)](LICENSE)
[![Themes](https://img.shields.io/badge/Themes-White%20%7C%20Dark%20%7C%20Auto-38bdf8?style=for-the-badge)](docs/USAGE.md)
[![Packages](https://img.shields.io/badge/Packages-AppImage%20%7C%20DEB%20%7C%20.sh-6366f1?style=for-the-badge)](docs/PACKAGING.md)
[![Platform](https://img.shields.io/badge/Platform-Wayland%20%26%20X11-0ea5e9?style=for-the-badge&logo=linux&logoColor=white)](docs/USAGE.md)

---

## Table of Contents

- [Overview & Design Philosophy](#overview--design-philosophy)
- [Quick Start (30 Seconds)](#quick-start-30-seconds)
- [Full List of Features](#full-list-of-features)
- [Easy Installation Options](#easy-installation-options)
- [Packaging Choice: AppImage vs DEB vs Flatpak](#packaging-choice-appimage-vs-deb-vs-flatpak)
- [Diagram 1: End-to-End Runtime Architecture](#diagram-1-end-to-end-runtime-architecture)
- [Diagram 2: Pure /proc Socket Sampling & Inode-to-PID Pipeline](#diagram-2-pure-proc-socket-sampling--inode-to-pid-pipeline)
- [Diagram 3: Socket State & Address Decoding](#diagram-3-socket-state--address-decoding)
- [Diagram 4: Unified GTK 3 TreeStore, Filter & Sort Pipeline](#diagram-4-unified-gtk-3-treestore-filter--sort-pipeline)
- [Diagram 5: White, Dark & System Theme CSS Cascade](#diagram-5-white-dark--system-theme-css-cascade)
- [Diagram 6: Multi-Selector & Quick-Filter State Machine](#diagram-6-multi-selector--quick-filter-state-machine)
- [Diagram 7: Two-Stage Kill & Survivor Recovery Sequence](#diagram-7-two-stage-kill--survivor-recovery-sequence)
- [Diagram 8: Self-Installer & Package Deployment Flow](#diagram-8-self-installer--package-deployment-flow)
- [Diagram 9: Worked Example - Resolving Port 5173](#diagram-9-worked-example---resolving-port-5173)
- [Diagram 10: Zenity Fallback Architecture](#diagram-10-zenity-fallback-architecture)
- [Diagram 11: Settings & Export Data Flow](#diagram-11-settings--export-data-flow)
- [Diagram 12: Advanced Query Parsing & Row Matching](#diagram-12-advanced-query-parsing--row-matching)
- [Socket States, Signals & Priority Reference](#socket-states-signals--priority-reference)
- [Common Development Ports Reference](#common-development-ports-reference)
- [CLI Options, Keyboard Shortcuts & Context Menu](#cli-options-keyboard-shortcuts--context-menu)
- [Advanced Search Syntax](#advanced-search-syntax)
- [Headless CLI Mode](#headless-cli-mode)
- [Configuration & Snapshot Export Schemas](#configuration--snapshot-export-schemas)
- [Environment Variables & Exit Codes](#environment-variables--exit-codes)
- [Safety Guarantees & Protected Processes](#safety-guarantees--protected-processes)
- [Compatibility & Tested Environments](#compatibility--tested-environments)
- [Performance & Resource Footprint](#performance--resource-footprint)
- [Comparison with Other Tools](#comparison-with-other-tools)
- [Repository Layout](#repository-layout)
- [Documentation Index](#documentation-index)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [Roadmap](#roadmap)
- [Contributing & License](#contributing--license)

---

## Overview & Design Philosophy

**Linux Port Killer** (`port-killer.sh`) is a fast, native desktop port manager and safe process killer for Linux (tested on **Zorin OS 18.1 / Ubuntu 24.04 GNOME Wayland**). It combines the simplicity of a single portable shell entrypoint with the speed of a direct `/proc` socket reader in Python and GTK 3 - while automatically falling back to `zenity --list --checklist` on minimal systems.

The classic "port already in use" error costs developers minutes of `lsof -i`, `ss -tulpn`, `fuser -k`, and `kill -9` archaeology. Linux Port Killer collapses that workflow into one window:

- **Reads `/proc/net/{tcp,tcp6,udp,udp6}` directly** and maps every socket inode to its owning process through `/proc/<pid>/fd`, with `(pid, starttime)` metadata caching.
- **Groups by endpoint or by app**: one clean row per listening port, or every socket of an application together.
- **Works identically on Wayland and X11** without root privileges or third-party `pip` packages.
- **Never terminates silently** - every kill requires interactive confirmation with **Cancel** focused by default, warnings for critical desktop services, ancestor processes, and SSH port 22, plus automatic 1.3-second survivor recovery.

> Live Website: **[https://ahmedbakr78.github.io/port-killer/](https://ahmedbakr78.github.io/port-killer/)**

---

## Quick Start (30 Seconds)

```bash
# 1. Run from source (falls back to Zenity if GTK bindings are missing)
chmod +x port-killer.sh
./port-killer.sh

# 2. Jump straight to a port you care about
./port-killer.sh --port=8080

# 3. See every socket, including established connections
./port-killer.sh --all --tcp

# 4. Install to ~/.local/bin + application menu, then launch "Linux Port Killer"
./port-killer.sh --install

# 5. Headless or minimal system? Force the Zenity checklist UI
./port-killer.sh --zenity
```

Select a row, press `Delete`, review the dialog, and choose **Kill (SIGTERM)**.
If the process survives for 1.3 seconds, you are offered **Force Kill (SIGKILL)**.

---

## Full List of Features

All capabilities below are **100% free, unlimited, offline, and included out of the box**:

### Themes & Interface

1. **Linked White, Dark & Auto Icon Buttons**: Dedicated `[White | Dark | Auto]` linked buttons in the HeaderBar using native GTK symbolic icons (`weather-clear-symbolic`, `weather-clear-night-symbolic`, `preferences-system-symbolic`) with zero emojis.
2. **High-Contrast White (Light) Mode (`LIGHT_CSS`)**: Explicit daylight stylesheet with `background-image: none;` rules that override dark OS themes cleanly so white mode remains crisp on every desktop theme.
3. **Obsidian Dark Mode (`DARK_CSS`)**: Deep dark slate palette optimized for low glare.
4. **System Theme (`Auto`)**: Resets theme overrides so your desktop environment's native GTK theme applies automatically.
5. **Persistent Preferences**: Automatically saves `theme`, `view`, `refresh_sec`, `inspector`, `telemetry`, and `notify_kill` to `~/.config/port-killer/settings.json`.
6. **Built-In HeaderBar Installer**: Displays a one-click **Install** button when running uninstalled, plus **Install / Uninstall from App Menu...** in the tools popover.

### High-Speed Telemetry & Monitoring

7. **Pure `/proc` Socket Engine (`PortScanner`)**: Scans `/proc/stat`, `/proc/meminfo`, `/proc/loadavg`, `/proc/uptime`, `/proc/net/*`, and `/proc/<pid>/{stat,statm,fd}` directly in Python without spawning `ss`, `lsof`, or `netstat` on refresh ticks.
8. **`(pid, starttime)` Static Metadata Caching**: Caches `cmdline`, `cgroup`, resolved `.desktop` names, and icons (`StaticProcMeta`) so repeat refreshes only read dynamic counters and socket tables.
9. **Flicker-Free In-Place Row Updates**: Uses `_sync_flat_store` to update existing `Gtk.TreeStore` rows in place without clearing the model or resetting scroll position.
10. **Live Cairo CPU Sparkline (`CpuSparkline`)**: Renders a 36-point smooth filled CPU history curve alongside live CPU %, RAM usage bar, Swap readout, listening-port counter, and 1-minute Load Average + CPU core count.
11. **Configurable Refresh Speeds**: Switch between **1s** (fast), **2s**, **3s**, **5s**, or **Paused** directly from the HeaderBar.

### Views, Search & Multi-Selector

12. **Ports View (Grouped Endpoints)**: One row per listening `(protocol, port, address)` endpoint showing service name, owner process, PID, and user.
13. **Apps View (Grouped by Process)**: Groups every listening socket of an application or process into a single row - perfect for Node, Electron, IDE, and Flatpak apps that open many ports.
14. **All Sockets View (`--all`)**: Lists every individual TCP/UDP socket including established connections with local port, protocol, address, state, CPU, memory, uptime, and command.
15. **Checkbox Multi-Selector**: Clickable `Select` column (`Gtk.CellRendererToggle`), header **Select All / Deselect All** checkbox, **Select All** / **Clear** icon buttons, `Ctrl+A`, `Space`, and dynamic `Kill N Ports...` CTA.
16. **Live Search & Quick-Filter Chips**: Instant filtering across port, process, PID, user, address, service, state, and command (`Ctrl+F`), plus 1-click filters for **All**, **TCP**, **UDP**, **IPv6**, and **Established**.
17. **Rich Hover Tooltips**: Hovering any row displays full task name, endpoint, state, user, PID / socket count, CPU %, memory, threads, and the full untruncated command line.

### Power Port Controls & Safeguards

18. **Mandatory Kill Confirmation**: Every termination opens a modal dialog asking *"Do you want to kill ...?"* with **Cancel** focused by default.
19. **Two-Stage Graceful & Force Signaling**: **Kill (`SIGTERM`)** targets root PIDs first; after 1.3s, non-zombie surviving PIDs prompt for **Force Kill (`SIGKILL`)**.
20. **Kill Process Tree (`Kill Tree...`)**: Recursively walks parent-child relationships (`collect_descendant_pids`) and confirms before terminating an entire process subtree.
21. **Pause & Resume (`SIGSTOP` / `SIGCONT`)**: Freeze heavy CPU/RAM jobs temporarily without losing their state and resume them later (`[Paused]` badge displayed automatically).
22. **Priority Adjustment (`Renice`)**: Change process CPU scheduling priority via right-click menu (**High `-5`**, **Normal `0`**, **Low `+10`**, **Idle `+19`**).
23. **Toggleable Port Inspector (`Ctrl+I`)**: Collapsible bottom card showing protocol, endpoint, service, socket state, inode count, user, `PPID`, `PGID`, process state, threads, nice, uptime, executable, command, and cgroup scope with **Copy Port**, **Copy PID**, **Copy Cmd**, and **Open Folder** (`xdg-open`).
24. **CSV & JSON Snapshot Export**: Export all currently visible ports to `.csv` or `.json` via a native save dialog.
25. **Desktop Notifications, Tray Mode & Zenity Fallback**: `libnotify` (`Notify 0.7`) status notifications, optional `--tray` indicator (`AyatanaAppIndicator3`), and automatic `zenity --list --checklist` fallback (`--zenity`) backed by `ss`/`netstat`.
26. **Advanced Query Syntax**: Search with field filters - `port:8080`, `port:3000-4000`, `port:>1024`, `pid:123`, `user:ahmed`, `proto:tcp`, `state:LISTEN`, `svc:http`, `addr:127.0.0.1`, `cmd:node`, `mem:>100M`, `cpu:>5` - all combined with AND.
27. **Headless CLI Modes**: `--list` prints an aligned table, `--json` prints the export schema, and `--kill-port=PORT` terminates the listener with `--force` (SIGKILL) and `--yes` options - usable from scripts and CI without a display.
28. **TCP Connection Tester**: The context menu and inspector can probe a TCP port with a short timeout and report success latency in milliseconds or the refusal reason.
29. **New-Port Badges**: Rows that appeared since the previous refresh are marked `[new]` so a freshly opened port is immediately visible.
30. **Kill All Visible Ports**: Batch-terminate every killable row under the current filter through the same confirmation flow.
31. **Markdown Export**: Snapshot the visible table as a Markdown table in addition to CSV and JSON.
32. **Mine Quick Filter**: One click restricts the table to ports owned by your own processes.
33. **Peer Endpoint Details**: Established sockets show their remote peer in the tooltip, inspector, JSON export, and Copy Endpoint action, with Copy as JSON available from the context menu.

---

## Easy Installation Options

### 1. Native `.deb` Package (Zorin OS / Ubuntu / Debian - System Install)

Download `linux-port-killer_1.1.0_all.deb` from [Releases](https://github.com/Ahmedbakr78/port-killer/releases) and double-click it, or install from terminal:

```bash
sudo apt install ./linux-port-killer_1.1.0_all.deb
```

Installs `/usr/bin/port-killer`, the desktop launcher, AppStream metadata, and `48x48`-`512x512` rounded PNG icons.

### 2. Universal AppImage (Any x86_64 Linux Distribution)

Download `Linux_Port_Killer-1.1.0-x86_64.AppImage` from [Releases](https://github.com/Ahmedbakr78/port-killer/releases):

```bash
chmod +x Linux_Port_Killer-1.1.0-x86_64.AppImage
./Linux_Port_Killer-1.1.0-x86_64.AppImage             # run directly
./Linux_Port_Killer-1.1.0-x86_64.AppImage --install   # install to ~/.local/bin & App Menu
```

### 3. Built-In GUI Install Button

Launch `./port-killer.sh` or the `.AppImage` directly and click **Install** in the HeaderBar (or open the menu and select **Install to App Menu...**). To uninstall later, use **Uninstall from App Menu...** or run `--uninstall`.

### 4. From Repository Source

```bash
chmod +x port-killer.sh install.sh
./port-killer.sh --install      # or ./install.sh
./port-killer.sh --uninstall    # or ./install.sh --uninstall
```

---

## Packaging Choice: AppImage vs DEB vs Flatpak

| Package Format | Host `/proc` & Signaling | Integration & Portability | Verdict |
| --- | --- | --- | --- |
| **AppImage** (`Linux_Port_Killer-1.1.0-x86_64.AppImage`) | **Full native host access** (no PID sandbox) | ~1 MB single portable executable, runs on any distro, supports `--install` | **Best Universal Format** |
| **Debian `.deb`** (`linux-port-killer_1.1.0_all.deb`) | **Full native host access** | Native package (`apt`, `/usr/bin/port-killer`, multi-size icons) | **Best for Ubuntu / Zorin / Debian** |
| **Flatpak** (`packaging/flatpak/io.github.ahmedbakr78.PortKiller.yml`) | Restricted by Bubblewrap PID namespace | Sandboxed; requires `flatpak-spawn --host` workarounds to view host ports | Reference manifest included |

See [docs/PACKAGING.md](docs/PACKAGING.md) for complete build instructions and package layouts.

---

## Diagram 1: End-to-End Runtime Architecture

```
flowchart TB
    Entry["port-killer.sh / AppImage / .deb"] --> Flags["Parse --ports, --apps, --all, --tcp, --udp, --port, --theme, --install, --uninstall, --tray, --zenity"]
    Flags --> InstallCheck{"--install or --uninstall?"}
    InstallCheck -- "Yes" --> Installer["install_user_app() / uninstall_user_app() -> exit 0"]
    InstallCheck -- "No" --> Display{"DISPLAY or WAYLAND_DISPLAY set?"}
    Display -- "No" --> ErrExit["Print error to stderr and exit 1"]
    Display -- "Yes" --> ModeCheck{"python3 + Gtk 3.0 available and not --zenity?"}
    ModeCheck -- "No" --> Zenity["run_zenity_fallback() (ss/netstat -> zenity --list --checklist)"]
    ModeCheck -- "Yes" --> App["PortKillerWindow (GTK 3)"]

    subgraph Core ["Linux Port Killer v1.1.0 Core"]
        Sampler["PortScanner (/proc/net/*, /proc/<pid>/fd inode map, /proc/stat + cache)"]
        Theme["Theme Engine (White / Dark / Auto CSS + settings.json)"]
        Spark["CpuSparkline (Cairo 36-point area graph)"]
        Table["Gtk.TreeStore -> TreeModelFilter -> TreeModelSort"]
        Inspector["Port Inspector Drawer + Clipboard + xdg-open"]
        Actions["Kill / Kill Tree / Pause / Resume / Renice / CSV & JSON Export / Install"]

        Sampler --> Spark
        Sampler --> Table
        Theme --> Table
        Theme --> Spark
        Table --> Inspector
        Table --> Actions
    end

    App --> Core
```

---

## Diagram 2: Pure /proc Socket Sampling & Inode-to-PID Pipeline

```
flowchart LR
    Sys["Read /proc/stat, /proc/meminfo, /proc/loadavg, /proc/uptime"] --> Tel["Build SystemTelemetry (CPU%, RAM, Swap, Load)"]
    Scan["os.scandir('/proc') filtered by st_uid == os.getuid()"] --> Stat["Parse /proc/pid/stat & /proc/pid/statm"]
    Stat --> FDs["Walk /proc/pid/fd -> readlink 'socket:[INODE]'"]
    FDs --> InodeMap["inode_owners: INODE -> [PIDs]"]
    Net["Parse /proc/net/tcp{tcp6} & /proc/net/udp{udp6}"] --> Socks["SocketInfo rows (address, port, state, uid, inode)"]
    InodeMap --> Join["Join socket.inode -> pids"]
    Socks --> Join
    Stat --> Key{"(pid, starttime) in _meta_cache?"}
    Key -- "Yes (Fast Hit)" --> Hit["Reuse cached StaticProcMeta"]
    Key -- "No (Cache Miss)" --> Miss["Read cmdline, cgroup, exe symlink; resolve DesktopIndex"]
    Hit --> Delta["Compute delta CPU% using total jiffies & ncpus"]
    Miss --> Delta
    Delta --> Prune["Prune exited PIDs from _meta_cache"]
    Join --> Rows["build_port_rows(sockets, procs, view_mode)"]
    Prune --> Rows
```

---

## Diagram 3: Socket State & Address Decoding

```
flowchart TD
    Line["/proc/net/tcp line: 0: 0100007F:1F90 00000000:0000 0A ... uid inode"] --> Split["Split whitespace fields"]
    Split --> Local["local_address = '0100007F:1F90'"]
    Local --> HexSplit["rsplit(':') -> hex IP + hex port"]
    HexSplit --> Family{"IPv4 or IPv6 table?"}
    Family -- "IPv4" --> Reverse["Reverse 4 bytes -> inet_ntop(AF_INET)"]
    Family -- "IPv6" --> Words["Reverse each 32-bit word -> inet_ntop(AF_INET6)"]
    Reverse --> Port["int(port_hex, 16)"]
    Words --> Port
    Split --> State{"state code"}
    State -- "TCP 0A" --> Listen["LISTEN (killable endpoint)"]
    State -- "UDP 07" --> UdpListen["LISTEN (bound UDP)"]
    State -- "TCP 01 / UDP 01" --> Est["ESTABLISHED"]
    State -- "Other" --> Code["TCP_STATES lookup / UDP-XX label"]
    Port --> SocketInfo["SocketInfo(proto, family, addr, port, state, uid, user, inode, pids)"]
    Listen --> SocketInfo
    UdpListen --> SocketInfo
    Est --> SocketInfo
    Code --> SocketInfo
```

---

## Diagram 4: Unified GTK 3 TreeStore, Filter & Sort Pipeline

```
flowchart LR
    Store["Gtk.TreeStore (19 typed columns: checked, key, pixbuf, markup, name_sort, port_text, port_val, proto, address, pid, user, sock_state, cpu_text, cpu_val, mem_text, mem_val, uptime, uptime_val, cmd)"]
    Filter["Gtk.TreeModelFilter (_filter_visible_func checks search query and quick filter)"]
    Sort["Gtk.TreeModelSort (numeric sort on Port, PID, CPU, Memory, Uptime; lexical on Name, Proto, Address, User, State, Command)"]
    View["Gtk.TreeView (CellRendererToggle + Pixbuf + Pango Markup + Hover Tooltip + Context Menu)"]

    Store --> Filter --> Sort --> View
```

---

## Diagram 5: White, Dark & System Theme CSS Cascade

```
flowchart TD
    Action["User clicks [White | Dark | Auto] or presses Ctrl+T or passes --theme="] --> Clear["Remove previous _css_provider from Gdk.Screen"]
    Clear --> Mode{"Selected Mode?"}
    Mode -- "light (White)" --> LightSet["gtk-application-prefer-dark-theme = False"]
    LightSet --> LightCSS["Apply LIGHT_CSS (PRIORITY_USER, background-image: none)"]
    Mode -- "dark (Dark)" --> DarkSet["gtk-application-prefer-dark-theme = True"]
    DarkSet --> DarkCSS["Apply DARK_CSS (PRIORITY_USER, background-image: none)"]
    Mode -- "system (Auto)" --> SysReset["Reset gtk-application-prefer-dark-theme; inherit OS GTK theme"]
    LightCSS --> Redraw["Update CpuSparkline palette, sync toggle button, persist settings.json"]
    DarkCSS --> Redraw
    SysReset --> Redraw
```

---

## Diagram 6: Multi-Selector & Quick-Filter State Machine

```
stateDiagram-v2
    [*] --> Idle: "Launch (checked_keys empty)"
    Idle --> Highlighted: "Click / Shift+Click / Ctrl+Click row(s)"
    Idle --> MultiChecked: "Click checkbox / Space / Select All / Ctrl+A"
    Highlighted --> MultiChecked: "Click checkbox or press Space"
    MultiChecked --> MultiChecked: "Toggle checkboxes (preserved across refreshes)"
    MultiChecked --> Filtered: "Type search or choose TCP / UDP / IPv6 / Established"
    Filtered --> MultiChecked: "Select All checks only currently visible matches"
    MultiChecked --> Idle: "Click Clear or uncheck last item"
    Highlighted --> ConfirmPrompt: "Kill / Kill Tree / Delete / Double-click"
    MultiChecked --> ConfirmPrompt: "Kill N Ports / Kill Tree / Delete"
    ConfirmPrompt --> MultiChecked: "Cancel (selection preserved)"
    ConfirmPrompt --> ExecutingKill: "Confirm SIGTERM or SIGKILL"
    ExecutingKill --> SurvivorCheck: "SIGTERM sent (1300ms timer)"
    ExecutingKill --> Idle: "SIGKILL sent & exited keys pruned"
    SurvivorCheck --> ForceKillPrompt: "Non-zombie PIDs still alive"
    SurvivorCheck --> Idle: "All targets exited"
    ForceKillPrompt --> Idle: "Keep Running or Force Kill complete"
```

---

## Diagram 7: Two-Stage Kill & Survivor Recovery Sequence

```
sequenceDiagram
    actor User
    participant GUI as "PortKillerWindow"
    participant Dialog as "Modal Confirmation Dialog"
    participant Kernel as "Linux Kernel (/proc & os.kill)"

    User->>GUI: Select port(s) and click Kill (or Kill Tree)
    GUI->>GUI: Pause auto-refresh (dialog_open = True)
    GUI->>Dialog: Ask "Do you want to kill ...?" (Cancel focused + ancestor/system/SSH warnings)

    alt User cancels
        Dialog-->>User: No signal sent
        GUI->>GUI: Resume auto-refresh
    else User confirms Kill (SIGTERM)
        GUI->>Kernel: os.kill(pid, SIGTERM) on root PIDs (or descendant tree)
        GUI->>GUI: Refresh table after 250ms & send Notify notification
        GUI->>Kernel: Poll _is_pid_alive(pid) at 1300ms (ignore 'Z' zombies)
        alt Non-zombie survivors remain
            GUI->>Dialog: Prompt "Still running - Force Kill (SIGKILL)?"
            opt User clicks Force Kill (SIGKILL)
                GUI->>Kernel: os.kill(pid, SIGKILL) on alive PIDs
                GUI->>GUI: Refresh table after 250ms
            end
        else All exited cleanly
            GUI->>GUI: Prune exited keys from checked_keys
        end
    else User confirms Force Kill (SIGKILL)
        GUI->>Kernel: os.kill(pid, SIGKILL) on all target PIDs immediately
        GUI->>GUI: Refresh table after 250ms
    end
```

---

## Diagram 8: Self-Installer & Package Deployment Flow

```
flowchart TB
    Source["Source: port-killer.sh / AppImage ($APPIMAGE) / .deb"] --> Method{"Installation Path"}
    Method -- ".deb (apt install)" --> SysBin["/usr/bin/port-killer + /usr/share/applications + 48..512px icons"]
    Method -- "--install / install.sh / GUI Install Button" --> UserBin["~/.local/bin/port-killer + ~/.local/share/applications/io.github.ahmedbakr78.PortKiller.desktop + 512px icon"]
    Method -- "Portable Run" --> DirectRun["Execute AppImage or port-killer.sh directly with zero system changes"]
    UserBin --> CacheUpdate["Run update-desktop-database & gtk-update-icon-cache"]
    SysBin --> MenuEntry["Appears in GNOME / Zorin OS Application Menu as Linux Port Killer"]
    CacheUpdate --> MenuEntry
```

---

## Diagram 9: Worked Example - Resolving Port 5173

A concrete trace of what happens when Vite is running on port 5173.

```
sequenceDiagram
    participant User
    participant App as PortKillerWindow
    participant Scan as PortScanner
    participant Proc as "/proc"
    participant Kernel

    User->>App: Launch ./port-killer.sh (3s refresh)
    App->>Scan: sample()
    Scan->>Proc: read /proc/net/tcp
    Proc-->>Scan: "0: 0100007F:1435 ... 0A ... uid=1000 inode=225944"
    Scan->>Scan: decode -> 127.0.0.1:5173, LISTEN, uid 1000
    Scan->>Proc: scandir /proc (st_uid == 1000)
    Scan->>Proc: readlink /proc/4120/fd/23
    Proc-->>Scan: "socket:[225944]"
    Scan->>Scan: inode_owners[225944] = [4120]
    Scan->>Proc: read /proc/4120/{stat,statm,cmdline,cgroup,exe}
    Proc-->>Scan: node, state S, ppid 3801, 182 MB RSS
    Scan-->>App: sockets + procs + telemetry
    App->>App: build_port_rows -> "ep:tcp:5173:127.0.0.1"
    User->>App: Select row, press Delete
    App->>User: Confirm dialog (Cancel focused)
    User->>App: Kill (SIGTERM)
    App->>Kernel: os.kill(4120, SIGTERM)
    App->>App: refresh after 250ms; poll liveness at 1300ms
    Kernel-->>App: /proc/4120 gone -> no survivor prompt
```

---

## Diagram 10: Zenity Fallback Architecture

When GTK 3 bindings are missing (or `--zenity` is forced), the same single file
provides a complete checklist UI with no Python GUI dependency.

```
flowchart TB
    Check{"python3 + Gtk 3.0 available?"} -- "No / --zenity" --> Zenity["run_zenity_fallback()"]
    Zenity --> Enumerate{"ss available?"}
    Enumerate -- "Yes" --> SS["ss -H -tulpn (or -tlpn / -ulpn)"]
    Enumerate -- "No" --> Netstat["netstat -tulpn | tail -n +3"]
    SS --> Awk["awk: parse port, proto, address, process name, pid"]
    Netstat --> Awk
    Awk --> Rows["Zenity checklist rows: Select, Port, Proto, Address, Process, PID"]
    Rows --> List["zenity --list --checklist --print-column=6"]
    List --> Choice{"User action"}
    Choice -- "Refresh" --> Enumerate
    Choice -- "Close / empty" --> Exit["exit 0"]
    Choice -- "Kill Selected" --> Confirm["zenity --question (Cancel default) + Force Kill extra button"]
    Confirm -- "Cancel" --> List
    Confirm -- "SIGTERM / SIGKILL" --> Kill["kill -TERM/-KILL on selected PIDs"]
    Kill --> Errors{"Errors?"}
    Errors -- "Yes" --> ErrBox["zenity --error"]
    Errors -- "No" --> Sleep["sleep 0.25"] --> List
    ErrBox --> List
```

---

## Diagram 11: Settings & Export Data Flow

```
flowchart LR
    UI["User actions: theme, view, speed, inspector, telemetry, notify"] --> Persist["_persist_settings()"]
    Persist --> JSON["~/.config/port-killer/settings.json"]
    Boot["App start"] --> Load["load_settings() + defaults"]
    JSON --> Load
    Load --> UI

    Rows["rows_by_key (visible after filter)"] --> Export{"Export format?"}
    Export -- "CSV" --> CSV["FileChooserDialog -> ports-snapshot.csv"]
    Export -- "JSON" --> JS["FileChooserDialog -> ports-snapshot.json"]
    CSV --> Fields["Port, Protocol, Address, State, Service, User, Process, PID, ProcessCount, CPU%, MemoryKB, Threads, Uptime, Command"]
    JS --> Objects["Array of objects with port, protocol, address, ipv6, state, service, user, process, pid, pids, socket_count, cpu_percent, memory_kb, threads, nice, uptime, command"]
```

---

## Diagram 12: Advanced Query Parsing & Row Matching

```
flowchart LR
    Query["Search text: 'port:>1024 proto:tcp user:ahmed'"] --> Tokenize["parse_query_tokens(): split on whitespace"]
    Tokenize --> Field{"field in QUERY_FIELDS?"}
    Field -- "Yes" --> Typed["(field, value) e.g. (port, '>1024')"]
    Field -- "No" --> Text["(text, raw token)"]
    Typed --> Eval["_match_query_token()"]
    Text --> Hay["_row_haystack(): name, pid, port(s), cmd, user, service, address, state, peer"]
    Hay --> Eval
    Eval --> Num{"Numeric field?"}
    Num -- "port / pid / mem / cpu" --> Matcher["_numeric_matcher(): N, N-M, >N, >=N, <N, <=N, K/M/G"]
    Num -- "No" --> Sub["case-insensitive substring test"]
    Matcher --> All{"All tokens matched?"}
    Sub --> All
    All -- "Yes" --> Chip{"Quick-filter chip"}
    All -- "No" --> Hide["Row hidden"]
    Chip -- "tcp / udp / ipv6 / est / mine" --> Show["Row visible"]
    Chip -- "all" --> Show
```

---

## Socket States, Signals & Priority Reference

### Socket States (`/proc/net` codes)

| Code | TCP Label | UDP Label | Meaning |
| --- | --- | --- | --- |
| `01` | `ESTABLISHED` | `ESTABLISHED` | Active connection |
| `02` | `SYN_SENT` | - | Connecting |
| `03` | `SYN_RECV` | - | Incoming handshake |
| `04` | `FIN_WAIT1` | - | Closing, waiting ACK |
| `05` | `FIN_WAIT2` | - | Closing, waiting FIN |
| `06` | `TIME_WAIT` | - | Waiting for late packets |
| `07` | `CLOSE` | `LISTEN` | TCP closed / bound UDP socket |
| `08` | `CLOSE_WAIT` | - | Peer closed, local close pending |
| `09` | `LAST_ACK` | - | Final ACK pending |
| `0A` | `LISTEN` | - | Listening TCP endpoint |
| `0B` | `CLOSING` | - | Both sides closing |
| `0C` | `NEW_SYN_RECV` | - | Fast-open handshake |

### Process States (`PROC_STATE_LABELS`)

| `/proc` Code | UI State Label | Meaning |
| --- | --- | --- |
| `R` | `Running` | Currently executing or runnable |
| `S` | `Sleeping` | Interruptible sleep (normal idle app) |
| `I` | `Idle` | Idle kernel/worker thread |
| `D` | `Disk I/O` | Uninterruptible sleep on I/O |
| `T` | `Paused` | Stopped by `SIGSTOP` - resumes via `SIGCONT` |
| `t` | `Tracing` | Stopped by debugger tracing |
| `Z` | `Zombie` | Terminated, waiting for parent `wait()` (skipped in survivor check) |
| `X` | `Dead` | Terminated |

### Supported Signals & Priority Presets

| Action | Signal / Call | Scope | Confirmation Required? |
| --- | --- | --- | --- |
| **Kill** | `SIGTERM` (`15`) | Root PIDs of selected rows | Yes (Cancel default) |
| **Force Kill** | `SIGKILL` (`9`) | All PIDs of selected rows | Yes (Cancel default) |
| **Kill Tree** | `SIGTERM` / `SIGKILL` | Recursive `collect_descendant_pids` | Yes (Cancel default) |
| **Pause** | `SIGSTOP` (`19`) | All PIDs of selected rows | Immediate reversible stop |
| **Resume** | `SIGCONT` (`18`) | All paused PIDs | Immediate resume |
| **Set Priority** | `os.setpriority` (`PRIO_PROCESS`) | `High (-5)`, `Normal (0)`, `Low (+10)`, `Idle (+19)` | Context menu (`-5` may require `CAP_SYS_NICE`) |

---

## Common Development Ports Reference

A handy cheat sheet of ports you will meet in the table every day.

| Port | Proto | Service | Typical Owner |
| --- | --- | --- | --- |
| `22` | TCP | `ssh` | `sshd` (warned before kill) |
| `53` | TCP/UDP | `domain` | `systemd-resolved`, `dnsmasq`, `unbound` |
| `80` | TCP | `http` | `nginx`, `apache2`, `caddy` |
| `443` | TCP | `https` | `nginx`, `apache2`, `caddy` |
| `3000` | TCP | - | Node / Next.js / Rails dev server |
| `3306` | TCP | `mysql` | `mysqld`, MariaDB |
| `4000` | TCP | - | Phoenix, Gatsby, various dev servers |
| `4321` | TCP | - | Astro dev server |
| `5000` | TCP | - | Flask, .NET, macOS AirPlay (conflict magnet) |
| `5173` | TCP | - | Vite dev server |
| `5432` | TCP | `postgresql` | `postgres` |
| `6000` | TCP | `X11` | X server (avoid killing) |
| `6379` | TCP | `redis` | `redis-server` |
| `8000` | TCP | - | `python3 -m http.server`, Django |
| `8080` | TCP | `http-alt` | Proxies, Tomcat, dev servers |
| `8443` | TCP | `https-alt` | Alternative HTTPS |
| `9000` | TCP | - | PHP-FPM, SonarQube, MinIO |
| `9090` | TCP | `zeus-admin` / - | Prometheus, Cockpit |
| `27017` | TCP | `mongod` | MongoDB |

> Tip: type the port number into the search box - matching works against the
> port, the service name, and the owning command line at the same time.

---

## CLI Options, Keyboard Shortcuts & Context Menu

### CLI Options

| Flag | Description |
| --- | --- |
| `--ports` | Start in grouped **Ports** view (default) |
| `--apps` | Start in **Apps** view grouped by process |
| `--all` | Start in **All Sockets** view (includes established) |
| `--tcp` / `--udp` | Restrict to TCP or UDP sockets |
| `--port=PORT` | Pre-fill the search box with a port number |
| `--query=TEXT` | Pre-fill the search box with an advanced query |
| `--list` | Print an aligned table of matching ports to stdout and exit |
| `--json` | Print matching ports as JSON (export schema) to stdout and exit |
| `--kill-port=PORT` | Kill the process(es) listening on PORT without the GUI |
| `--force` | With `--kill-port`: send SIGKILL instead of SIGTERM |
| `--yes` | With `--kill-port`: skip the interactive prompt (required when not a TTY) |
| `--theme=light\|white\|dark\|system` | Override initial theme |
| `--tray` | Enable system tray indicator icon (`AyatanaAppIndicator3`) |
| `--zenity` | Force the `zenity --list --checklist` fallback interface |
| `--install` | Install binary, `512x512` PNG logo, and `.desktop` launcher to `~/.local` |
| `--uninstall` | Remove user-local installation from `~/.local` |
| `-v`, `--version` | Print `Linux Port Killer 1.1.0` and exit |
| `-h`, `--help` | Show CLI usage and exit |

### Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Ctrl+F` | Focus the live search box |
| `Ctrl+T` | Cycle **White / Dark / Auto** theme |
| `Ctrl+I` | Toggle the **Port Inspector** drawer |
| `Ctrl+A` | Check all currently visible ports (when search box is unfocused) |
| `Space` | Toggle checkboxes on currently highlighted row(s) |
| `Delete` | Open Kill confirmation dialog for checked/highlighted row(s) |
| `Enter` / Double-click | Confirm kill on single row (or toggle checkbox when multi-selecting) |
| `F5` or `Ctrl+R` | Refresh socket telemetry and port list immediately |
| `Esc` | Clear the active search query |

### Right-Click Context Menu

Right-clicking any row opens quick actions for the selected task(s):

- **Kill Selected...** (`SIGTERM` / `SIGKILL` confirmation)
- **Kill Process Tree...** (recursive descendant confirmation)
- **Pause (`SIGSTOP`)** / **Resume (`SIGCONT`)**
- **Set Priority (Renice)** (`High (-5)`, `Normal (0)`, `Low (+10)`, `Idle (+19)`)
- **Inspect Details** (opens Port Inspector drawer)
- **Copy Port** / **Copy PID** / **Copy Command**
- **Open Executable Folder** (`xdg-open` on `os.path.dirname(exe_path)`)

---

## Advanced Search Syntax

The search box understands field filters. Every whitespace-separated token must
match (logical AND); bare words match across name, port, PID, user, address,
service, state, peer, and command.

| Token | Matches |
| --- | --- |
| `port:8080` | Exact port (any port of a grouped app row) |
| `port:3000-4000` | Inclusive port range |
| `port:>1024` | Comparison (`>`, `>=`, `<`, `<=`) |
| `pid:1234` | Owning PID |
| `user:ahmed` | Username substring |
| `proto:tcp` | Protocol (`tcp`, `tcp6`, `udp`, `udp6`) |
| `state:LISTEN` | Socket state substring |
| `svc:http` | Service name from `/etc/services` |
| `addr:127.0.0.1` | Local address (or peer) substring |
| `cmd:node` | Process name or command line substring |
| `mem:>100M` | Resident memory in KB with K/M/G suffixes |
| `cpu:>5` | CPU percentage comparison |

Examples:

```
port:5173                 # exactly Vite's port
port:3000-4000 proto:tcp  # TCP dev servers in a range
user:root state:LISTEN    # root-owned listeners
mem:>500M cmd:firefox     # memory-heavy Firefox processes
port:>1024 pid:>1000     # high ports owned by higher PIDs
```

Unknown `field:value` tokens are treated as plain text, so a search for
`http://localhost:3000` still works as a substring match.

---

## Headless CLI Mode

The same file works without a display for scripts, CI, and remote shells:

```bash
./port-killer.sh --list                      # aligned table
./port-killer.sh --list --tcp --port=8080    # filters compose
./port-killer.sh --list --query='mem:>100M'  # advanced query
./port-killer.sh --json --all > ports.json   # machine-readable snapshot
./port-killer.sh --kill-port=5173            # asks y/N when interactive
./port-killer.sh --kill-port=5173 --yes      # no prompt (scripts)
./port-killer.sh --kill-port=5173 --yes --force   # SIGKILL immediately
```

`--kill-port` resolves the listening socket owners, prints the processes it
will signal, and refuses to run without `--yes` when stdin is not a TTY. After
SIGTERM it waits 1.3 seconds and reports survivors so you can decide whether to
re-run with `--force`. Exit codes: `0` success, `1` failure/refused, `2` bad
arguments.

---

## Configuration & Snapshot Export Schemas

### Persistent Settings (`~/.config/port-killer/settings.json`)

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

### Exported JSON Snapshot Schema

Export via the HeaderBar menu -> **Export Visible Ports to JSON...**:

```json
[
  {
    "port": 8080,
    "ports": [8080],
    "protocol": "TCP",
    "address": "0.0.0.0",
    "peer": "",
    "ipv6": false,
    "state": "LISTEN",
    "service": "http-alt",
    "user": "ahmed",
    "process": "python3",
    "pid": 4120,
    "pids": [4120],
    "socket_count": 1,
    "cpu_percent": 0.4,
    "memory_kb": 24320,
    "threads": 1,
    "nice": 0,
    "uptime": "2h 14m",
    "command": "python3 -m http.server 8080"
  }
]
```

CSV exports include columns: `Port, Protocol, Address, State, Service, User, Process, PID, ProcessCount, CPU%, MemoryKB, Threads, Uptime, Command`.

---

## Environment Variables & Exit Codes

### Environment Variables

| Variable | Set By | Purpose |
| --- | --- | --- |
| `PORT_KILLER_VERSION` | wrapper | Injects `APP_VERSION` into the embedded Python |
| `PORT_KILLER_START_VIEW` | wrapper | Initial view: `ports`, `apps`, or `all` |
| `PORT_KILLER_START_THEME` | wrapper | Initial theme: `light`, `dark`, or `system` |
| `PORT_KILLER_START_PROTO` | wrapper | Initial protocol filter: `tcp` or `udp` |
| `PORT_KILLER_START_PORT` | wrapper | Initial search text (port number) |
| `PORT_KILLER_TRAY` | wrapper | `1` enables the AppIndicator tray |
| `PORT_KILLER_SCRIPT_PATH` | wrapper | Absolute path used by the in-app installer |
| `DISPLAY` / `WAYLAND_DISPLAY` | session | Required - the app refuses to start without a display |
| `XDG_CONFIG_HOME` | user | Overrides the base for `port-killer/settings.json` |
| `APPIMAGE` | AppImage runtime | Used by `--install` to copy the AppImage itself |
| `APPDIR` | AppImage runtime | Used to locate bundled icons |

### Exit Codes

| Code | Meaning |
| --- | --- |
| `0` | Normal exit, `--help`, `--version`, or successful install/uninstall |
| `1` | No graphical display, missing GTK 3 and Zenity, or a runtime failure |
| `2` | Invalid CLI argument (unknown flag, bad `--port`, bad `--theme`) |

---

## Safety Guarantees & Protected Processes

- **Strict User-UID Scoping**: Maps inodes to PIDs only for processes where `st_uid == os.getuid()` - never invokes `sudo` or signals root daemons. Ports owned by other users are still listed, marked with their user, and cannot be killed.
- **Cancel-Focused Prompts**: Every confirmation dialog focuses **Cancel** or **Keep Running** by default.
- **Ancestor Process Detection**: Walks `ppid` links from the app PID up to PID `1`; targeting an ancestor terminal or IDE displays an explicit warning.
- **Core Desktop Protection**: Processes in `CRITICAL_NAMES` (`gnome-shell`, `systemd`, `dbus-daemon`, `pipewire`, `wireplumber`, `xwayland`, `gdm-wayland-session`, `gnome-keyring-daemon`, etc.) are hidden in **Apps** mode, marked `[system]` in **Ports**/**All** modes, and trigger a session-disruption warning if selected.
- **SSH Port Warning**: Killing the owner of port `22` displays an explicit remote-session warning.
- **Markup & Shell Safety**: Escapes all dynamic text via `GLib.markup_escape_text()` and uses direct `os.kill()` calls without shell interpolation.

See [docs/SAFETY.md](docs/SAFETY.md) for the complete list of protected and infrastructure process names.

---

## Compatibility & Tested Environments

| Component | Supported |
| --- | --- |
| Kernel interface | Linux `/proc` (all modern kernels), `/proc/net/tcp{tcp6,udp,udp6}` |
| Display servers | Wayland (GNOME, KDE, Sway) and X11 |
| Distributions | Zorin OS, Ubuntu, Debian, Fedora, Arch, openSUSE, Linux Mint, Pop!_OS |
| Python | `python3` (3.8+) with `python3-gi` |
| GTK | GTK 3.0 (`gir1.2-gtk-3.0`) |
| Fallback | Zenity + `iproute2` (`ss`) or `net-tools` (`netstat`) |
| Optional notify | `gir1.2-notify-0.7` |
| Optional tray | `gir1.2-ayatanaappindicator3-0.1` |
| Privileges | Regular user only - never root |

---

## Performance & Resource Footprint

| Metric | Typical Value |
| --- | --- |
| Startup time | ~0.3-0.6 s (GTK warm start) |
| Idle RAM | ~35-55 MB (GTK 3 + Python) |
| Refresh cost | One `/proc` scan + descriptor walk (~5-30 ms on a desktop) |
| External processes per refresh | 0 in GTK mode |
| Network access | None - fully offline |
| Disk writes | Only `settings.json` and files you export |
| Supported refresh intervals | 1 s, 2 s, 3 s (default), 5 s, Paused |

The desktop metadata index (`DesktopIndex`) is built once at startup; per-refresh
work is bounded by the number of your processes and their open descriptors.

---

## Comparison with Other Tools

| Feature | Linux Port Killer v1.1.0 | `fuser -k` | `lsof -i` | `ss -tulpn` | `kill-port` (npx) |
| --- | --- | --- | --- | --- | --- |
| Works on native Wayland & X11 | Yes | Yes (CLI) | Yes (CLI) | Yes (CLI) | Yes (CLI) |
| White, Dark & System themes (explicit CSS) | Yes | N/A | N/A | Terminal theme | N/A |
| Groups sockets by endpoint and by app | Yes | No | No | No | No |
| Checkbox multi-selector + Search-Select | Yes | No | No | No | No |
| Always confirms before killing | Yes | **No** | N/A | N/A | **No** |
| Kill Process Tree + Pause/Resume + Renice | Yes | Partial | No | No | No |
| 1.3s non-zombie Force Kill recovery | Yes | No | N/A | N/A | No |
| CSV/JSON export + Inspector | Yes | No | No | No | No |
| AppImage, `.deb`, and single `.sh` with fallback | Yes | Distro package | Distro package | Distro package | npm package |

---

## Repository Layout

```
.
|-- port-killer.sh                      # the entire application (Bash + embedded Python/GTK)
|-- install.sh                          # user-local installer wrapper
|-- README.md / CHANGELOG.md / CONTRIBUTING.md / SECURITY.md / LICENSE
|-- packaging/
|   |-- build-appimage.sh
|   |-- build-deb.sh
|   |-- io.github.ahmedbakr78.PortKiller.desktop
|   |-- io.github.ahmedbakr78.PortKiller.metainfo.xml
|   |-- io.github.ahmedbakr78.PortKiller.png
|   `-- flatpak/io.github.ahmedbakr78.PortKiller.yml
|-- tests/
|   `-- test_port_killer.py
|-- docs/
|   |-- ARCHITECTURE.md / USAGE.md / SAFETY.md / PACKAGING.md / DEVELOPMENT.md
|   |-- index.html                      # project website
|   `-- assets/logo.png, banner.svg
`-- .github/
    |-- workflows/ci.yml
    |-- ISSUE_TEMPLATE/{bug_report,feature_request}.md
    `-- PULL_REQUEST_TEMPLATE.md
```

---

## Documentation Index

- **[Architecture Deep Dive](docs/ARCHITECTURE.md)** - `PortScanner` internals, `/proc/net` decoding, inode-to-PID mapping, `TreeStore` schema, and class diagrams.
- **[Usage & Power Features Guide](docs/USAGE.md)** - Workflows for themes, multi-selector, views, Pause/Resume, and export.
- **[Safety & Security Model](docs/SAFETY.md)** - Process classification tables, signal semantics, and escaping guarantees.
- **[Packaging & Distribution Guide](docs/PACKAGING.md)** - AppImage, `.deb`, AppStream metadata, and Flatpak sandbox comparison.
- **[Development & Testing Guide](docs/DEVELOPMENT.md)** - Automated test matrix, `xvfb-run` CI pipeline, and code guidelines.
- **[Changelog](CHANGELOG.md)** - Version history.
- **[Contributing Guide](CONTRIBUTING.md)** & **[Security Policy](SECURITY.md)** & **[Code of Conduct](CODE_OF_CONDUCT.md)**
- **[Interactive Website](https://ahmedbakr78.github.io/port-killer/)**

---

## Troubleshooting & FAQ

**1. Why does a port show a user but no PID?** Mapping a socket inode to a PID requires reading `/proc/<pid>/fd`, which the kernel only allows for your own processes (or root). Ports owned by `root` or other users are still listed with their owner name but cannot be killed from your session.

**2. Why does a frozen app sometimes trigger a second dialog 1.3 seconds after `SIGTERM`?** `SIGTERM` politely asks the application to save and close. If non-zombie processes remain alive after `1300ms`, `_check_survivors()` asks whether you want to send `SIGKILL`.

**3. Why can't I renice a process to `-5`?** Standard Linux user privileges allow raising `nice` (`0` to `+19`) freely, while negative `nice` values (`-5`) require `CAP_SYS_NICE` or `RLIMIT_NICE` configured on your system. When blocked, the app displays a clear permission error dialog.

**4. Why do established connections disappear from the Ports view?** The Ports and Apps views list listening endpoints by design. Switch to **All** (`--all`) to see every socket, including established connections, or use the **Established** quick filter.

**5. What if `python3-gi` is missing on a minimal Linux system?** `port-killer.sh` automatically detects the absence of `Gtk 3.0` bindings and launches `run_zenity_fallback()` using `ss`/`netstat` and `zenity --list --checklist` with confirmation prompts.

**6. Is a port kill the same as a process kill?** Yes. On Linux a port is owned by a process, so Linux Port Killer resolves the owning PID(s) and signals them - exactly like `fuser -k 8080/tcp`, but with a preview, confirmation, and survivor recovery.

**7. Does it work over SSH or inside a container?** The GUI needs a graphical display (Wayland or X11). Inside containers you only see the container's PID namespace. The Zenity fallback covers minimal desktops without GTK.

**8. Why is a port listed twice - once for TCP and once for UDP?** They are independent sockets. TCP `8080` and UDP `8080` can be held by different processes; the Ports view keeps them as separate rows and the group key includes the protocol.

**9. What does the `[system]` badge mean?** The owning process is a core desktop/session service. It can still be selected, but the confirmation dialog warns that killing it may log you out or break audio/input.

**10. Can I use it without a display?** Not for the GUI. Headless servers should use `ss`, `lsof`, or `fuser`; the Zenity fallback still requires a display.

---

## Roadmap

- [ ] Optional process-tree view for port owners
- [ ] Per-port notes and "favorite/pin" markers
- [ ] CLI one-shot mode: `port-killer --list --json`
- [ ] Watchdog mode that restarts or alerts on port hijacking
- [ ] Translations / gettext support
- [ ] Flatpak refinements for host PID access

Have an idea? Open a feature request on the issue tracker.

---

## Contributing & License

Contributions, bug reports, and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

Licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** - see [LICENSE](LICENSE).
