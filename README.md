[![Linux Port Killer Logo](docs/assets/logo.png)](docs/assets/logo.png)

[![Linux Port Killer Banner](docs/assets/banner.svg)](docs/assets/banner.svg)

# Linux Port Killer v1.2.0

**Fast, installable, zero-dependency Linux GUI Port Manager & Safe Process Killer - built with pure `/proc` socket telemetry, native GTK 3 icon buttons, complete White & Obsidian Dark themes, Ports / Apps / All views, checkbox multi-selector, Pause/Resume, Renice, Kill Process Tree, Port Inspector, a Settings hub, Feature Explorer, responsive layout, silent refresh, CSV/JSON/Markdown/HTML export, mandatory confirmation, and universal AppImage & DEB packages.**

[![Website](https://img.shields.io/badge/Website-GitHub%20Pages-2563eb?style=for-the-badge&logo=githubpages&logoColor=white)](https://ahmedbakr78.github.io/port-killer/)
[![Latest Release](https://img.shields.io/github/v/release/Ahmedbakr78/port-killer?style=for-the-badge&color=16a34a)](https://github.com/Ahmedbakr78/port-killer/releases)
[![CI Status](https://img.shields.io/github/actions/workflow/status/Ahmedbakr78/port-killer/ci.yml?style=for-the-badge&label=CI)](https://github.com/Ahmedbakr78/port-killer/actions/workflows/ci.yml)
[![AGPL-3.0 License](https://img.shields.io/badge/License-AGPL--3.0-f59e0b?style=for-the-badge)](LICENSE)
[![Themes](https://img.shields.io/badge/Themes-White%20%7C%20Dark%20%7C%20Auto-38bdf8?style=for-the-badge)](docs/DESIGN.md)
[![Packages](https://img.shields.io/badge/Packages-AppImage%20%7C%20DEB%20%7C%20.sh-6366f1?style=for-the-badge)](docs/PACKAGING.md)
[![Platform](https://img.shields.io/badge/Platform-Wayland%20%26%20X11-0ea5e9?style=for-the-badge&logo=linux&logoColor=white)](docs/USAGE.md)
[![GTK 3](https://img.shields.io/badge/GTK-3.x-4a86cf?style=for-the-badge&logo=gtk&logoColor=white)](docs/ARCHITECTURE.md)
[![Python 3](https://img.shields.io/badge/Python-3.8%2B-3776ab?style=for-the-badge&logo=python&logoColor=white)](docs/ARCHITECTURE.md)
[![Bash](https://img.shields.io/badge/Bash-4%2B-4eaa25?style=for-the-badge&logo=gnubash&logoColor=white)](docs/ARCHITECTURE.md)
[![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero%20pip%20packages-16a34a?style=for-the-badge)](docs/PACKAGING.md)

---

## Table of Contents

- [Overview & Design Philosophy](#overview--design-philosophy)
- [What's New in 1.2.0](#whats-new-in-120)
- [Quick Start (30 Seconds)](#quick-start-30-seconds)
- [Full List of Features](#full-list-of-features)
- [Design System, Themes & Responsive Layout](#design-system-themes--responsive-layout)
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
- [Diagram 13: Settings Hub & Persistence Pipeline](#diagram-13-settings-hub--persistence-pipeline)
- [Diagram 14: Responsive Layout Breakpoint Cascade](#diagram-14-responsive-layout-breakpoint-cascade)
- [Diagram 15: Visual Query Builder Flow](#diagram-15-visual-query-builder-flow)
- [Diagram 16: Silent Refresh & Diff Update Loop](#diagram-16-silent-refresh--diff-update-loop)
- [Diagram 17: Export & Clipboard Matrix](#diagram-17-export--clipboard-matrix)
- [Diagram 18: Kill History & Notification Flow](#diagram-18-kill-history--notification-flow)
- [Socket States, Signals & Priority Reference](#socket-states-signals--priority-reference)
- [Common Development Ports Reference](#common-development-ports-reference)
- [CLI Options, Keyboard Shortcuts & Context Menu](#cli-options-keyboard-shortcuts--context-menu)
- [Advanced Search Syntax](#advanced-search-syntax)
- [Headless CLI Mode](#headless-cli-mode)
- [Configuration & Snapshot Export Schemas](#configuration--snapshot-export-schemas)
- [Settings Reference](#settings-reference)
- [Environment Variables & Exit Codes](#environment-variables--exit-codes)
- [Safety Guarantees & Protected Processes](#safety-guarantees--protected-processes)
- [Compatibility & Tested Environments](#compatibility--tested-environments)
- [Performance & Resource Footprint](#performance--resource-footprint)
- [Comparison with Other Tools](#comparison-with-other-tools)
- [Repository Layout](#repository-layout)
- [Documentation Index](#documentation-index)
- [Repository Topics, Tags & Metadata](#repository-topics-tags--metadata)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [Release History](#release-history)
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

## What's New in 1.2.0

Version 1.2.0 is the design-and-controls release. It keeps the same safe
`/proc` engine and rebuilds everything around it:

| Area | New in 1.2.0 |
| --- | --- |
| **Themes** | Complete White and Dark stylesheets for every widget, including dialogs, popovers, notebook tabs, switches, tooltips, and window controls |
| **Calm UI** | Invisible scrollbars everywhere and interface animations off by default for silent, flicker-free reloads |
| **Responsive** | Four layout densities that collapse header labels, telemetry items, and table columns down to a 340px window |
| **Touch** | Kinetic scrolling and overlay scrolling for touchscreens and tablets |
| **Controls** | Settings hub (`Ctrl+,`), Feature Explorer (`F1`), Shortcuts, About, Kill History, column chooser, icon/animation/survivor/throttle toggles |
| **Actions** | Visual Query Builder, Kill Port by Number (`Ctrl+K`), Open in Browser (`Ctrl+B`), Kill All Visible |
| **Formats** | HTML report export, TSV/JSON clipboard actions, and CLI `--csv`, `--markdown`, `--html` |
| **Speed** | Diff-based table cell updates, O(1) subtitle counts, skipped refilters, `scandir` fd walking |
| **Icons** | Symbolic icons on views, filters, telemetry, menus, inspector, and header |
| **Docs** | Website light/dark toggle, mobile drawer, new feature/design/release documentation |

```
 Before 1.2.0                          After 1.2.0
 ------------                          -----------
 theme buttons + partial CSS           full-widget Light / Dark / System themes
 visible scrollbars                    invisible scrollbars (scroll still works)
 fixed-width desktop window            responsive 340px -> 1180px layout
 menu with a few actions               Settings hub + Feature Explorer + Query Builder
 CSV / JSON / Markdown export          CSV / JSON / Markdown / HTML + clipboard matrix
 full TreeStore row rewrite per tick    diff-based cell writes, silent refresh
```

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
5. **Persistent Preferences**: Automatically saves `theme`, `view`, `refresh_sec`, `inspector`, `telemetry`, `notify_kill`, `notify_new`, `highlight_new`, `animations`, `show_icons`, `throttle_unfocused`, `survivor_check`, and per-column visibility to `~/.config/port-killer/settings.json`.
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
24. **CSV, JSON, Markdown & HTML Snapshot Export**: Export all currently visible ports to `.csv`, `.json`, `.md`, or a self-contained styled `.html` report via a native save dialog.
25. **Desktop Notifications, Tray Mode & Zenity Fallback**: `libnotify` (`Notify 0.7`) status notifications, optional `--tray` indicator (`AyatanaAppIndicator3`), and automatic `zenity --list --checklist` fallback (`--zenity`) backed by `ss`/`netstat`.
26. **Advanced Query Syntax**: Search with field filters - `port:8080`, `port:3000-4000`, `port:>1024`, `pid:123`, `user:ahmed`, `proto:tcp`, `state:LISTEN`, `svc:http`, `addr:127.0.0.1`, `cmd:node`, `mem:>100M`, `cpu:>5` - all combined with AND.
27. **Headless CLI Modes**: `--list` prints an aligned table, `--json` prints the export schema, and `--kill-port=PORT` terminates the listener with `--force` (SIGKILL) and `--yes` options - usable from scripts and CI without a display.
28. **TCP Connection Tester**: The context menu and inspector can probe a TCP port with a short timeout and report success latency in milliseconds or the refusal reason.
29. **New-Port Badges**: Rows that appeared since the previous refresh are marked `[new]` so a freshly opened port is immediately visible.
30. **Kill All Visible Ports**: Batch-terminate every killable row under the current filter through the same confirmation flow.
31. **Markdown & HTML Export**: Snapshot the visible table as a Markdown table or a styled HTML report in addition to CSV and JSON.
32. **Mine Quick Filter**: One click restricts the table to ports owned by your own processes.
33. **Peer Endpoint Details**: Established sockets show their remote peer in the tooltip, inspector, JSON export, and Copy Endpoint action, with Copy as JSON available from the context menu.

### Design, Comfort & Responsive Layout

34. **Redesigned White & Dark Palettes**: Complete stylesheets for every widget - header bar, table, column headers, popovers, menus, tooltips, entries, notebook tabs, switches, progress bars, and dialogs - with no unstyled corners.
35. **Invisible Scrollbars**: Scroll chrome is hidden in every view in both themes while wheel, touchpad, touch, and keyboard scrolling keep working.
36. **Silent Refresh**: Interface animations are disabled by default and rows update in place, so the list never flashes, jumps, or plays transition effects while reloading.
37. **Responsive Compact Layout**: As the window narrows, header labels drop, the telemetry strip trims, and secondary table columns hide automatically. The app stays usable down to a 340px-wide window.
38. **Touch-Friendly Scrolling**: Kinetic scrolling plus overlay scrolling for touchscreens and small tablets.
39. **Icon-First Interface**: Symbolic icons on view modes, quick filters, telemetry items, context menus, the tools menu, inspector actions, and the header bar.

### Settings, Controls & Explorers

40. **Settings Hub (`Ctrl+,`)**: Four pages - Appearance, Refresh & Scan, Panels & Columns, and Behavior - with every control applied live and persisted.
41. **Feature Explorer (`F1`)**: A searchable in-app catalog of every capability, grouped by category.
42. **Keyboard Shortcuts Dialog**: Complete shortcut reference without leaving the app.
43. **Column Chooser**: Show or hide the Port, Protocol, Address, PID, User, State, CPU, Memory, Uptime, and Command columns.
44. **Process Icon Toggle**: Turn app icons on or off in the task column.
45. **Animation Toggle**: Re-enable GTK transitions if you want them; they are off by default for silent redraws.
46. **Unfocused-Window Throttling**: Background windows refresh every third tick to save power, toggleable in Settings.
47. **Survivor-Check Toggle**: Keep the SIGTERM-to-SIGKILL recovery prompt or disable it.
48. **New-Port Notifications**: Optional desktop notification whenever a new listening port appears.
49. **Reset to Defaults**: One button restores every setting.

### More Actions & Formats

50. **HTML Report Export**: A self-contained, responsive, styled HTML snapshot of the visible table.
51. **Kill Port by Number (`Ctrl+K`)**: Type a port and kill its listener without hunting through the table.
52. **Kill History**: Timestamped session log of every signal sent, with target names and PIDs.
53. **Open in Browser (`Ctrl+B`)**: Jump to `http://localhost:PORT` (or https for TLS services) from the inspector or context menu.
54. **Copy Selected Rows as TSV** and **Copy All Visible as JSON**.
55. **View Cycling (`F6`)** and **Pause/Resume Refresh (`Ctrl+P`)**.
56. **Visual Query Builder**: Pick a field, an operator, and a value; the composed token is previewed and appended to the live search box.

---

## Design System, Themes & Responsive Layout

### White and Dark palettes

Both themes are complete stylesheets, not partial overrides. They style the
window, header bar, table and headers, popovers, menus, tooltips, entries,
notebook tabs, switches, progress bars, dialogs, and window controls.

| Role | White | Dark |
| --- | --- | --- |
| Canvas | `#f6f8fc` | `#0b1020` |
| Surface | `#ffffff` | `#121a2b` |
| Soft surface | `#eef2f8` | `#0f1626` |
| Border | `#dbe3ee` | `#26334d` |
| Text | `#0f172a` | `#e8eef8` |
| Muted text | `#64748b` | `#93a3bc` |
| Accent | `#2563eb` | `#1f6feb` |
| Bright accent | `#1d4ed8` | `#38bdf8` |
| Danger | `#dc2626` | `#da3633` |

`Auto` removes the custom provider and follows the desktop GTK theme. The CPU
sparkline also switches its palette based on the system theme name.

### Responsive layout

The window watches its width and switches density automatically:

| Width | Density | Header | Columns hidden | Telemetry hidden |
| --- | --- | --- | --- | --- |
| 900px+ | Full | All controls | None | None |
| 720-899px | Compact | Mode labels become icons | User, State, Uptime | Sparkline, Swap, Load |
| 560-719px | Narrow | Speed combo hidden | + Address, Memory, Protocol | RAM bar |
| below 560px | Tiny | Menu and refresh only | + Command, CPU | RAM text, theme buttons |

The minimum window is 340x380. Search, kill, and the tools menu never
disappear, because they are the core workflow.

### Silent refresh and invisible scrollbars

- GTK animations are disabled by default. Rows update in place; nothing flashes.
- Scrollbars are hidden in both themes. Wheel, touchpad, touch, and keyboard
  scrolling continue to work.
- New rows can still be flagged with a static `[new]` badge, which you can turn
  off in Settings.

### Iconography

Every control uses a GTK symbolic icon that recolors with the theme: view modes,
quick filters, telemetry items, context menu, tools menu, inspector buttons,
and the header bar. No emoji are used anywhere in the app or documentation.

### Accessibility

- AA contrast for body text in both palettes.
- Full keyboard operation, with shortcuts documented in the in-app dialog.
- Cancel is focused in every destructive confirmation.
- Color is never the only signal: state uses text labels and badges as well.

Read the full guide in **[docs/DESIGN.md](docs/DESIGN.md)**.

---

## Easy Installation Options

### 1. Native `.deb` Package (Zorin OS / Ubuntu / Debian - System Install)

Download `linux-port-killer_1.2.0_all.deb` from [Releases](https://github.com/Ahmedbakr78/port-killer/releases) and double-click it, or install from terminal:

```bash
sudo apt install ./linux-port-killer_1.2.0_all.deb
```

Installs `/usr/bin/port-killer`, the desktop launcher, AppStream metadata, and `48x48`-`512x512` rounded PNG icons.

### 2. Universal AppImage (Any x86_64 Linux Distribution)

Download `Linux_Port_Killer-1.2.0-x86_64.AppImage` from [Releases](https://github.com/Ahmedbakr78/port-killer/releases):

```bash
chmod +x Linux_Port_Killer-1.2.0-x86_64.AppImage
./Linux_Port_Killer-1.2.0-x86_64.AppImage             # run directly
./Linux_Port_Killer-1.2.0-x86_64.AppImage --install   # install to ~/.local/bin & App Menu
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
| **AppImage** (`Linux_Port_Killer-1.2.0-x86_64.AppImage`) | **Full native host access** (no PID sandbox) | ~1 MB single portable executable, runs on any distro, supports `--install` | **Best Universal Format** |
| **Debian `.deb`** (`linux-port-killer_1.2.0_all.deb`) | **Full native host access** | Native package (`apt`, `/usr/bin/port-killer`, multi-size icons) | **Best for Ubuntu / Zorin / Debian** |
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

    subgraph Core ["Linux Port Killer v1.2.0 Core"]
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

## Diagram 13: Settings Hub & Persistence Pipeline

```
flowchart TD
    Entry["Header gear, Ctrl+, or Tools menu"] --> Hub["Settings hub (Gtk.Notebook)"]
    Hub --> P1["Appearance: theme, animations, process icons"]
    Hub --> P2["Refresh & Scan: interval, new-port badges, notifications, throttling"]
    Hub --> P3["Panels & Columns: telemetry, inspector, column chooser"]
    Hub --> P4["Behavior: kill notifications, survivor check, reset, config folder"]
    P1 --> Live["Apply to widgets immediately"]
    P2 --> Live
    P3 --> Live
    P4 --> Live
    Live --> Persist["_persist_settings()"]
    Persist --> File["~/.config/port-killer/settings.json"]
    File --> Boot["Next launch: load_settings()"]
    Boot --> Merge["Merge over DEFAULT_SETTINGS"]
    Merge --> Coerce["Clamp types and allowed values"]
    Coerce --> Hub
```

---

## Diagram 14: Responsive Layout Breakpoint Cascade

```
flowchart LR
    Alloc["size-allocate (width)"] --> W1{"width < 560?"}
    W1 -- "yes" --> Tiny["Level 3 - Tiny"]
    W1 -- "no" --> W2{"width < 720?"}
    W2 -- "yes" --> Narrow["Level 2 - Narrow"]
    W2 -- "no" --> W3{"width < 900?"}
    W3 -- "yes" --> Compact["Level 1 - Compact"]
    W3 -- "no" --> Full["Level 0 - Full"]
    Tiny --> Apply["_apply_responsive_layout() + _apply_column_visibility()"]
    Narrow --> Apply
    Compact --> Apply
    Full --> Apply
    Apply --> Result["Header labels, telemetry items, column widths and visibility"]
```

| Level | Width | Hidden columns | Hidden header items |
| --- | --- | --- | --- |
| 0 | 900+ | none | none |
| 1 | 720-899 | User, State, Uptime | Mode labels |
| 2 | 560-719 | + Address, Memory, Protocol | Speed combo, quick filters, pause/tree/inspector |
| 3 | below 560 | + Command, CPU | Theme buttons, settings button |

---

## Diagram 15: Visual Query Builder Flow

```
flowchart LR
    Open["Tools -> Query Builder"] --> Form["Field + Match + Value"]
    Form --> Kind{"Numeric field?"}
    Kind -- "yes" --> OpsN["equals, greater, less, at least, at most"]
    Kind -- "no" --> OpsT["contains, equals"]
    OpsN --> Compose["compose(): field:>value"]
    OpsT --> Compose
    Compose --> Preview["Live token preview"]
    Preview --> Enable{"Token non-empty?"}
    Enable -- "yes" --> ApplyBtn["Apply to Search enabled"]
    Enable -- "no" --> Disabled["Apply disabled"]
    ApplyBtn --> Merge["Append token to the live search"]
    Merge --> Filter["filter_model.refilter()"]
```

---

## Diagram 16: Silent Refresh & Diff Update Loop

```
sequenceDiagram
    participant Timer as GLib timer (1-5 s)
    participant Scan as PortScanner.sample()
    participant Rows as build_port_rows()
    participant Store as TreeStore
    participant UI as TreeView
    Timer->>Scan: tick (every third tick when unfocused and throttled)
    Scan-->>Rows: sockets, processes, telemetry
    Rows-->>Store: new PortRow list
    loop each row
        Store->>Store: compare existing cell values
        Store->>UI: write only changed cells
    end
    Note over Store,UI: no clear, no scroll reset, no animation
    UI-->>Timer: selection and scroll position preserved
```

---

## Diagram 17: Export & Clipboard Matrix

```
flowchart TD
    Rows["Visible or selected rows"] --> Visible["collect_visible_keys()"]
    Rows --> Selected["_get_selected_rows()"]
    Visible --> CSV["CSV (file or --csv)"]
    Visible --> JSON["JSON (file, --json, clipboard)"]
    Visible --> MD["Markdown (file or --markdown)"]
    Visible --> HTML["HTML report (file or --html)"]
    Selected --> TSV["TSV clipboard"]
    Selected --> J2["JSON clipboard"]
    CSV --> Save["Native save dialog or stdout"]
    JSON --> Save
    MD --> Save
    HTML --> Save
    TSV --> Clip["Gtk.Clipboard"]
    J2 --> Clip
```

---

## Diagram 18: Kill History & Notification Flow

```
sequenceDiagram
    participant User
    participant Kill as _execute_kill()
    participant Sig as send_signal_to_pids()
    participant Hist as history[]
    participant Notify as libnotify
    participant Timer as GLib 250 ms / 1300 ms
    User->>Kill: confirm signal
    Kill->>Sig: os.kill(pid, sig)
    Sig-->>Kill: sent PIDs, errors
    Kill->>Hist: append time, signal, names, PIDs
    Kill->>Notify: notification (if enabled)
    Kill->>Timer: refresh after 250 ms
    alt SIGTERM and survivor check enabled
        Timer->>Timer: 1300 ms survivor check
        Timer->>User: offer SIGKILL for live PIDs
    end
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
| `--csv` | Print matching ports as CSV to stdout and exit |
| `--markdown` / `--md` | Print matching ports as a Markdown table and exit |
| `--html` | Print matching ports as a styled HTML report and exit |
| `--kill-port=PORT` | Kill the process(es) listening on PORT without the GUI |
| `--force` | With `--kill-port`: send SIGKILL instead of SIGTERM |
| `--yes` | With `--kill-port`: skip the interactive prompt (required when not a TTY) |
| `--theme=light\|white\|dark\|system` | Override initial theme |
| `--tray` | Enable system tray indicator icon (`AyatanaAppIndicator3`) |
| `--zenity` | Force the `zenity --list --checklist` fallback interface |
| `--install` | Install binary, `512x512` PNG logo, and `.desktop` launcher to `~/.local` |
| `--uninstall` | Remove user-local installation from `~/.local` |
| `-v`, `--version` | Print `Linux Port Killer 1.2.0` and exit |
| `-h`, `--help` | Show CLI usage and exit |

### Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Ctrl+F` | Focus the live search box |
| `Ctrl+T` | Cycle **White / Dark / Auto** theme |
| `Ctrl+I` | Toggle the **Port Inspector** drawer |
| `Ctrl+A` | Check all currently visible ports (when search box is unfocused) |
| `Ctrl+,` | Open the **Settings** hub |
| `Ctrl+P` | Pause / resume auto-refresh |
| `Ctrl+B` | Open the selected TCP port in your browser |
| `Ctrl+K` | Kill a port by number |
| `F1` | Open the searchable **Feature Explorer** |
| `F6` | Cycle **Ports / Apps / All** views |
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
- **Test Connection** (TCP probe with latency)
- **Open in Browser** (`http://localhost:PORT`)
- **Inspect Details** (opens Port Inspector drawer)
- **Copy Port** / **Copy Endpoint** / **Copy PID** / **Copy Command**
- **Copy Selected Rows (TSV)** / **Copy as JSON**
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
./port-killer.sh --csv --tcp > ports.csv     # CSV snapshot
./port-killer.sh --markdown > ports.md       # Markdown table
./port-killer.sh --html > report.html        # styled HTML report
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

## Settings Reference

Every key lives in `~/.config/port-killer/settings.json` and is editable from the
Settings hub (`Ctrl+,`). Unknown or invalid values fall back to defaults.

| Key | Type | Default | Meaning |
| --- | --- | --- | --- |
| `theme` | string | `system` | `light`, `dark`, or `system` |
| `view` | string | `ports` | `ports`, `apps`, or `all` |
| `refresh_sec` | int | `3` | `0` (paused), `1`, `2`, `3`, or `5` |
| `inspector` | bool | `false` | Show the Port Inspector drawer |
| `telemetry` | bool | `true` | Show the telemetry strip |
| `notify_kill` | bool | `true` | Desktop notification after signals |
| `notify_new` | bool | `false` | Desktop notification for new ports |
| `highlight_new` | bool | `true` | Show the `[new]` badge |
| `animations` | bool | `false` | Enable GTK interface animations |
| `show_icons` | bool | `true` | Show process icons in the task column |
| `throttle_unfocused` | bool | `true` | Refresh every third tick while unfocused |
| `survivor_check` | bool | `true` | Offer SIGKILL after SIGTERM survivors |
| `columns` | object | `{}` | Per-column visibility overrides (`port`, `proto`, `address`, `pid`, `user`, `state`, `cpu`, `memory`, `uptime`, `command`) |

Delete `settings.json` (or press **Reset all settings** in the hub) to restore
every default.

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
| Row update strategy | Diff-based TreeStore cell writes (only changed values) |
| Subtitle counting | O(1) from the filter model |
| Refilter policy | Skipped when no query or quick filter is active |
| fd scan | `os.scandir` without intermediate path strings |
| Background behavior | Optional 3-tick throttle when the window is unfocused |
| External processes per refresh | 0 in GTK mode |
| Network access | None - fully offline |
| Disk writes | Only `settings.json` and files you export |
| Supported refresh intervals | 1 s, 2 s, 3 s (default), 5 s, Paused |

The desktop metadata index (`DesktopIndex`) is built once at startup; per-refresh
work is bounded by the number of your processes and their open descriptors.
Updates are written only for cells whose value changed, the visible-row count
comes straight from the filter model, and the filter is not recomputed when no
query is active - so an idle window costs almost nothing.

---

## Comparison with Other Tools

| Feature | Linux Port Killer v1.2.0 | `fuser -k` | `lsof -i` | `ss -tulpn` | `kill-port` (npx) |
| --- | --- | --- | --- | --- | --- |
| Works on native Wayland & X11 | Yes | Yes (CLI) | Yes (CLI) | Yes (CLI) | Yes (CLI) |
| White, Dark & System themes (explicit CSS) | Yes | N/A | N/A | Terminal theme | N/A |
| Groups sockets by endpoint and by app | Yes | No | No | No | No |
| Checkbox multi-selector + Search-Select | Yes | No | No | No | No |
| Always confirms before killing | Yes | **No** | N/A | N/A | **No** |
| Kill Process Tree + Pause/Resume + Renice | Yes | Partial | No | No | No |
| 1.3s non-zombie Force Kill recovery | Yes | No | N/A | N/A | No |
| CSV/JSON export + Inspector | Yes | No | No | No | No |
| Export to CSV, JSON, Markdown, HTML + clipboard | Yes | No | No | No | No |
| Settings hub + Feature Explorer + Query Builder | Yes | No | No | No | No |
| Responsive layout + White/Dark themes | Yes | No | No | No | No |
| AppImage, `.deb`, and single `.sh` with fallback | Yes | Distro package | Distro package | Distro package | npm package |

---

## Repository Layout

```
.
|-- port-killer.sh                      # the entire application (Bash + embedded Python/GTK)
|-- install.sh                          # user-local installer wrapper
|-- README.md / CHANGELOG.md / CONTRIBUTING.md / SECURITY.md / LICENSE
|-- CITATION.cff                        # citation metadata for the project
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
|   |-- FEATURES.md / DESIGN.md / RELEASES.md
|   |-- index.html                      # project website
|   `-- assets/logo.png, banner.svg
`-- .github/
    |-- workflows/{ci,release}.yml
    |-- ISSUE_TEMPLATE/{bug_report,feature_request}.md, config.yml
    `-- PULL_REQUEST_TEMPLATE.md
```

---

## Documentation Index

- **[Architecture Deep Dive](docs/ARCHITECTURE.md)** - `PortScanner` internals, `/proc/net` decoding, inode-to-PID mapping, `TreeStore` schema, and class diagrams.
- **[Usage & Power Features Guide](docs/USAGE.md)** - Workflows for themes, multi-selector, views, Pause/Resume, and export.
- **[Complete Feature Catalog](docs/FEATURES.md)** - Every capability grouped by area, from views to packaging.
- **[Design System & Interface Guide](docs/DESIGN.md)** - Palettes, typography, icons, motion, scrollbars, spacing, and responsive breakpoints.
- **[Release History & Artifacts](docs/RELEASES.md)** - Every release, upgrade notes, artifact naming, verification, and the maintainer checklist.
- **[Safety & Security Model](docs/SAFETY.md)** - Process classification tables, signal semantics, and escaping guarantees.
- **[Packaging & Distribution Guide](docs/PACKAGING.md)** - AppImage, `.deb`, AppStream metadata, and Flatpak sandbox comparison.
- **[Development & Testing Guide](docs/DEVELOPMENT.md)** - Automated test matrix, `xvfb-run` CI pipeline, and code guidelines.
- **[Changelog](CHANGELOG.md)** - Version history.
- **[Contributing Guide](CONTRIBUTING.md)** & **[Security Policy](SECURITY.md)** & **[Code of Conduct](CODE_OF_CONDUCT.md)**
- **[Interactive Website](https://ahmedbakr78.github.io/port-killer/)**

---

## Repository Topics, Tags & Metadata

### About

Suggested repository description:

> Fast, zero-dependency GTK 3 port manager and safe process killer for Linux - inspect listening TCP/UDP ports, map them to owning processes, and kill them with confirmation.

- **Homepage:** https://ahmedbakr78.github.io/port-killer/
- **License:** AGPL-3.0
- **Primary language:** Python (embedded) + Bash wrapper
- **Platform:** Linux, Wayland and X11

### Topics

| Topic | Why it fits |
| --- | --- |
| `linux` | Linux-only, `/proc` based |
| `gtk3` | Native GTK 3 interface |
| `python` | Embedded engine and UI |
| `bash` | Single-file shell entrypoint |
| `port-manager` | Core purpose |
| `process-killer` | Core purpose |
| `tcp` / `udp` / `ipv6` | Socket families supported |
| `procfs` | Direct `/proc` telemetry |
| `networking` | Network diagnostics |
| `system-monitor` | Live telemetry strip |
| `devops` | Developer and sysadmin tool |
| `cli` | Headless snapshot and kill modes |
| `appimage` / `debian` / `flatpak` | Packaging channels |
| `wayland` / `x11` | Display servers |
| `desktop-application` | Installable GUI app |
| `opensource` / `agpl` | License and community |

### Tags and release labels

- Release tags: `v1.2.0`, `v1.1.0`, `v1.0.0`.
- Suggested issue labels: `bug`, `enhancement`, `documentation`, `packaging`,
  `design`, `performance`, `good first issue`, `help wanted`, `question`,
  `security`.

### Apply with the GitHub CLI

```bash
gh repo edit Ahmedbakr78/port-killer \
  --description "Fast, zero-dependency GTK 3 port manager and safe process killer for Linux" \
  --homepage "https://ahmedbakr78.github.io/port-killer/" \
  --add-topic linux,gtk3,python,bash,port-manager,process-killer,tcp,udp,ipv6,procfs,networking,system-monitor,devops,cli,appimage,debian,flatpak,wayland,x11,desktop-application,opensource,agpl

git tag -a v1.2.0 -m "Linux Port Killer 1.2.0 - design and controls release"
git push origin v1.2.0
gh release create v1.2.0 \
  dist/Linux_Port_Killer-1.2.0-x86_64.AppImage \
  dist/linux-port-killer_1.2.0_all.deb \
  --title "Linux Port Killer 1.2.0" \
  --notes-file CHANGELOG.md
```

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

**11. Does it run on mobile?** Linux Port Killer is a Linux desktop app built on GTK 3, so it runs on desktops, laptops, and Linux tablets - not on Android or iOS. The layout is responsive down to a 340px window with touch-friendly kinetic scrolling, and the documentation website works on any phone.

**12. Where did the scrollbars go?** They are intentionally invisible in both themes while scrolling still works with the wheel, touchpad, touch, and keyboard. If you prefer visible scrollbars, remove the `scrollbar` rules at the end of `LIGHT_CSS` / `DARK_CSS`.

**13. Where are my settings stored?** In `~/.config/port-killer/settings.json`. The Settings hub can reset them, and the Behavior page can open the folder. Invalid values fall back to defaults on the next launch.

**14. Why did nothing change when I picked System theme?** System mode removes Port Killer's stylesheet and follows your desktop's GTK theme. If the desktop is already dark, it looks similar to Dark; switching the desktop theme updates it.

**15. Can I hide the new-port badges or notifications?** Yes. Settings -> Refresh & Scan has separate toggles for `[new]` highlighting and desktop notifications. Both are stored in `settings.json`.

---

## Release History

| Version | Date | Theme | Highlights |
| --- | --- | --- | --- |
| **1.2.0** | 2026-12-12 | Design & Controls | Full-widget White/Dark themes, invisible scrollbars, silent refresh, responsive layout, Settings hub, Feature Explorer, Query Builder, kill history, HTML export, CLI snapshot formats, faster diff updates |
| **1.1.0** | 2026-12-10 | Power | Advanced query syntax, headless CLI (`--list`, `--json`, `--kill-port`), TCP test, new-port badges, Kill All Visible, Markdown export, Mine filter, peer details |
| **1.0.0** | 2026-12-09 | Initial | Pure `/proc` engine, three views, checkbox multi-select, White/Dark/Auto themes, kill tree, pause/resume, renice, inspector, CSV/JSON export, Zenity fallback, AppImage/DEB packaging |

Artifact names follow `Linux_Port_Killer-<version>-x86_64.AppImage` and
`linux-port-killer_<version>_all.deb`. See **[docs/RELEASES.md](docs/RELEASES.md)**
for full notes, upgrade notes, verification commands, and the maintainer
release checklist.

---

## Roadmap

- [x] Headless CLI snapshot modes (`--list`, `--json`, `--csv`, `--markdown`, `--html`)
- [x] Settings hub, Feature Explorer, Query Builder, Kill History
- [x] Responsive compact layout and touch-friendly scrolling
- [x] White/Dark full-widget themes with silent refresh and hidden scrollbars
- [ ] Optional process-tree view for port owners
- [ ] Per-port notes and "favorite/pin" markers
- [ ] Watchdog mode that restarts or alerts on port hijacking
- [ ] Per-process CPU and memory mini-graphs in the inspector
- [ ] Translations / gettext support
- [ ] Flatpak refinements for host PID access
- [ ] Dedicated systemd unit restart action

Have an idea? Open a feature request on the issue tracker.

---

## Contributing & License

Contributions, bug reports, and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

Licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** - see [LICENSE](LICENSE).
