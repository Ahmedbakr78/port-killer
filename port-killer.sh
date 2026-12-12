#!/usr/bin/env bash
# Linux Port Killer v1.2.0 - Fast GUI Port Manager & Safe Process Killer
# Maps listening TCP/UDP sockets from /proc to owning processes, with GTK 3
# views, White & Dark themes, checkbox multi-selector, kill tree, pause/resume,
# renice, inspector, CSV/JSON/Markdown/HTML export, settings hub, feature
# explorer, responsive layout, and mandatory kill confirmation.
# Falls back to a Zenity checklist on systems without python3-gi.

set -u

APP_VERSION="1.2.0"
SCRIPT_PATH="$(readlink -f -- "${BASH_SOURCE[0]}")"

usage() {
    cat <<'EOF'
Usage: port-killer.sh [OPTIONS]

Launch a fast GUI to inspect listening ports and safely kill their processes.

Options:
  --ports                Start in "Ports" (grouped endpoints) view (default)
  --apps                 Start in "Apps" (grouped by process) view
  --all                  Start in "All Sockets" view (includes established)
  --tcp                  Only show TCP sockets
  --udp                  Only show UDP sockets
  --port=PORT            Pre-fill the search box with a port number
  --query=TEXT           Pre-fill the search box with an advanced query
  --list                 Print a table of matching ports to stdout and exit
  --json                 Print matching ports as JSON to stdout and exit
  --csv                  Print matching ports as CSV to stdout and exit
  --markdown             Print matching ports as a Markdown table and exit
  --html                 Print matching ports as an HTML report and exit
  --kill-port=PORT       Kill the process(es) listening on PORT (headless)
  --force                With --kill-port: send SIGKILL instead of SIGTERM
  --yes                  With --kill-port: skip the interactive prompt
  --theme=MODE           Set theme: light (white), dark, or system
  --tray                 Enable system tray indicator icon (if supported)
  --zenity               Use the lightweight Zenity checklist fallback
  --install              Install to ~/.local/bin and desktop application menu
  --uninstall            Remove user installation from ~/.local/bin and menu
  -v, --version          Show version and exit
  -h, --help             Show this help message and exit
EOF
}

install_user_app() {
    local bin_dir="${HOME}/.local/bin"
    local app_dir="${HOME}/.local/share/applications"
    local icon_dir="${HOME}/.local/share/icons/hicolor/512x512/apps"
    local bin_path="${bin_dir}/port-killer"
    local desktop_path="${app_dir}/io.github.ahmedbakr78.PortKiller.desktop"
    local icon_dest="${icon_dir}/io.github.ahmedbakr78.PortKiller.png"
    local src_bin="$SCRIPT_PATH"

    if [[ -n "${APPIMAGE:-}" && -f "${APPIMAGE}" ]]; then
        src_bin="${APPIMAGE}"
    fi

    mkdir -p "$bin_dir" "$app_dir" "$icon_dir"
    if [[ "$(readlink -f -- "$src_bin")" != "$(readlink -f -- "$bin_path" 2>/dev/null || echo "")" ]]; then
        install -m 0755 "$src_bin" "$bin_path"
    fi

    local script_dir
    script_dir="$(cd -- "$(dirname -- "$SCRIPT_PATH")" && pwd)"
    local icon_name="network-server"
    for cand in \
        "${script_dir}/packaging/io.github.ahmedbakr78.PortKiller.png" \
        "${script_dir}/docs/assets/logo.png" \
        "${script_dir}/../share/icons/hicolor/512x512/apps/io.github.ahmedbakr78.PortKiller.png" \
        "${APPDIR:-}/io.github.ahmedbakr78.PortKiller.png"; do
        if [[ -n "$cand" && -f "$cand" ]]; then
            install -m 0644 "$cand" "$icon_dest"
            icon_name="io.github.ahmedbakr78.PortKiller"
            break
        fi
    done

    cat > "$desktop_path" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Linux Port Killer
GenericName=GUI Port Manager and Process Killer
Comment=Inspect listening ports, find their processes, and safely kill them with confirmation
Exec=${bin_path}
Icon=${icon_name}
Terminal=false
Categories=System;Monitor;Network;
Keywords=port;kill;socket;process;network;tcp;udp;pid;listen;
StartupNotify=true
EOF
    chmod 0644 "$desktop_path"

    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$app_dir" >/dev/null 2>&1 || true
    fi
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
    fi

    echo "Installed Linux Port Killer to: ${bin_path}"
    echo "Created application menu entry: ${desktop_path}"
}

uninstall_user_app() {
    local bin_path="${HOME}/.local/bin/port-killer"
    local app_dir="${HOME}/.local/share/applications"
    local icon_png="${HOME}/.local/share/icons/hicolor/512x512/apps/io.github.ahmedbakr78.PortKiller.png"

    rm -f "$bin_path" "${app_dir}/io.github.ahmedbakr78.PortKiller.desktop" "$icon_png"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$app_dir" >/dev/null 2>&1 || true
    fi
    echo "Uninstalled Linux Port Killer from ${bin_path} and ${app_dir}."
}

START_VIEW=""
START_THEME=""
START_PROTO=""
START_PORT=""
START_QUERY=""
CLI_MODE=""
CLI_PORT=""
CLI_FORCE=0
CLI_YES=0
ENABLE_TRAY=0
FORCE_ZENITY=0

for arg in "$@"; do
    case "$arg" in
        --ports)
            START_VIEW="ports"
            ;;
        --apps)
            START_VIEW="apps"
            ;;
        --all)
            START_VIEW="all"
            ;;
        --tcp)
            START_PROTO="tcp"
            ;;
        --udp)
            START_PROTO="udp"
            ;;
        --port=*)
            START_PORT="${arg#--port=}"
            if [[ ! "$START_PORT" =~ ^[0-9]+$ ]]; then
                echo "Invalid port: $START_PORT (expected a number)" >&2
                exit 2
            fi
            ;;
        --query=*)
            START_QUERY="${arg#--query=}"
            ;;
        --list)
            CLI_MODE="list"
            ;;
        --json)
            CLI_MODE="json"
            ;;
        --csv)
            CLI_MODE="csv"
            ;;
        --markdown|--md)
            CLI_MODE="md"
            ;;
        --html)
            CLI_MODE="html"
            ;;
        --kill-port=*)
            CLI_MODE="kill"
            CLI_PORT="${arg#--kill-port=}"
            if [[ ! "$CLI_PORT" =~ ^[0-9]+$ ]]; then
                echo "Invalid port: $CLI_PORT (expected a number)" >&2
                exit 2
            fi
            ;;
        --force)
            CLI_FORCE=1
            ;;
        --yes)
            CLI_YES=1
            ;;
        --theme=*)
            START_THEME="${arg#--theme=}"
            case "$START_THEME" in
                white) START_THEME="light" ;;
                light|dark|system) ;;
                *)
                    echo "Invalid theme: $START_THEME (use light, dark, or system)" >&2
                    exit 2
                    ;;
            esac
            ;;
        --tray)
            ENABLE_TRAY=1
            ;;
        --zenity)
            FORCE_ZENITY=1
            ;;
        --install)
            install_user_app
            exit 0
            ;;
        --uninstall)
            uninstall_user_app
            exit 0
            ;;
        -v|--version)
            echo "Linux Port Killer ${APP_VERSION}"
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            usage >&2
            exit 2
            ;;
    esac
done

export PORT_KILLER_SCRIPT_PATH="$SCRIPT_PATH"
export PORT_KILLER_VERSION="$APP_VERSION"
export PORT_KILLER_START_VIEW="$START_VIEW"
export PORT_KILLER_START_THEME="$START_THEME"
export PORT_KILLER_START_PROTO="$START_PROTO"
export PORT_KILLER_START_PORT="$START_PORT"
export PORT_KILLER_QUERY="$START_QUERY"
export PORT_KILLER_TRAY="$ENABLE_TRAY"
export PORT_KILLER_CLI="$CLI_MODE"
export PORT_KILLER_KILL_PORT="$CLI_PORT"
export PORT_KILLER_FORCE="$CLI_FORCE"
export PORT_KILLER_YES="$CLI_YES"

if [[ -z "$CLI_MODE" && -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    echo "Error: No graphical display detected (DISPLAY and WAYLAND_DISPLAY are unset)." >&2
    exit 1
fi

run_zenity_fallback() {
    if ! command -v zenity >/dev/null 2>&1; then
        echo "Error: Neither Python GTK3 (python3-gi) nor zenity is available." >&2
        exit 1
    fi
    if ! command -v ss >/dev/null 2>&1 && ! command -v netstat >/dev/null 2>&1; then
        echo "Error: Neither ss nor netstat is available to enumerate ports." >&2
        exit 1
    fi

    local -a ss_args=(-H -t -u -l -p -n)
    if [[ "$START_PROTO" == "tcp" ]]; then
        ss_args=(-H -t -l -p -n)
    elif [[ "$START_PROTO" == "udp" ]]; then
        ss_args=(-H -u -l -p -n)
    fi

    while true; do
        mapfile -t rows < <(
            if command -v ss >/dev/null 2>&1; then
                ss "${ss_args[@]}" 2>/dev/null
            else
                netstat -tulpn 2>/dev/null | tail -n +3
            fi | awk '
            {
                proto = $1; state = $2;
                if (proto !~ /^(tcp|udp)/) next;
                local_addr = $5;
                split(local_addr, parts, ":");
                port = parts[length(parts)];
                addr = local_addr;
                sub(/:[^:]*$/, "", addr);
                gsub(/^\[|\]$/, "", addr);
                sub(/%.*/, "", addr);
                if (proto ~ /^tcp/ && state != "LISTEN") next;

                line = $0;
                pid = ""; name = "";
                u = index(line, "users:((");
                if (u > 0) {
                    rest = substr(line, u + 8);
                    q1 = index(rest, "\"");
                    rest2 = substr(rest, q1 + 1);
                    q2 = index(rest2, "\"");
                    name = substr(rest2, 1, q2 - 1);
                }
                p = index(line, "pid=");
                if (p > 0) pid = substr(line, p + 4) + 0;
                if (pid == "") next;
                if (name == "") name = "unknown";
                print "FALSE";
                print port;
                print toupper(proto);
                print addr;
                print name;
                print pid;
            }'
        )

        if [[ ${#rows[@]} -eq 0 ]]; then
            zenity --info --title="Port Killer" --text="No listening ports with visible processes found." 2>/dev/null
            exit 0
        fi

        selection=$(
            zenity --list \
                --checklist \
                --title="Port Killer v${APP_VERSION}" \
                --text="Check one or more listening ports to kill their processes:" \
                --column="Select" \
                --column="Port" \
                --column="Proto" \
                --column="Address" \
                --column="Process" \
                --column="PID" \
                --print-column=6 \
                --separator="|" \
                --extra-button="Refresh" \
                --ok-label="Kill Selected..." \
                --cancel-label="Close" \
                --width=880 \
                --height=560 \
                "${rows[@]}" 2>/dev/null
        )
        rc=$?

        if [[ "$selection" == "Refresh" ]]; then
            continue
        fi

        if [[ $rc -ne 0 || -z "$selection" ]]; then
            exit 0
        fi

        IFS='|' read -r -a pids <<< "$selection"
        summary=""
        for p in "${pids[@]}"; do
            pname=$(ps -p "$p" -o comm= 2>/dev/null || echo "unknown")
            summary="${summary}  - ${pname} (PID ${p})\n"
        done

        answer=$(
            zenity --question \
                --no-markup \
                --default-cancel \
                --title="Confirm Kill" \
                --text="Do you want to kill the selected process(es)?\n\n${summary}" \
                --ok-label="Kill (SIGTERM)" \
                --extra-button="Force Kill (SIGKILL)" \
                --cancel-label="Cancel" \
                --width=480 2>/dev/null
        )
        q_rc=$?

        sig=""
        if [[ $q_rc -eq 0 ]]; then
            sig="TERM"
        elif [[ "$answer" == "Force Kill (SIGKILL)" ]]; then
            sig="KILL"
        else
            continue
        fi

        errors=""
        for p in "${pids[@]}"; do
            if kill -0 "$p" 2>/dev/null; then
                if ! err=$(kill "-${sig}" "$p" 2>&1); then
                    errors="${errors}PID ${p}: ${err}\n"
                fi
            fi
        done

        if [[ -n "$errors" ]]; then
            zenity --error --no-markup --title="Kill Failed" --text="Could not kill some processes:\n\n${errors}" 2>/dev/null
        else
            sleep 0.25
        fi
    done
}

run_python_app() {
    exec python3 - "$@" <<'PYEOF'
import csv
import html as html_mod
import json
import os
import pwd
import re
import signal
import socket
import subprocess
import sys
import time
from collections import deque
from dataclasses import dataclass
from typing import Deque, Dict, List, Optional, Sequence, Set, Tuple

APP_VERSION = os.environ.get("PORT_KILLER_VERSION", "1.2.0")
XDG_CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
CONFIG_DIR = os.path.join(XDG_CONFIG_HOME, "port-killer")
SETTINGS_PATH = os.path.join(CONFIG_DIR, "settings.json")

PROC_NET_SOURCES = (
    ("tcp", "/proc/net/tcp", socket.AF_INET),
    ("tcp6", "/proc/net/tcp6", socket.AF_INET6),
    ("udp", "/proc/net/udp", socket.AF_INET),
    ("udp6", "/proc/net/udp6", socket.AF_INET6),
)

TCP_STATES = {
    "01": "ESTABLISHED",
    "02": "SYN_SENT",
    "03": "SYN_RECV",
    "04": "FIN_WAIT1",
    "05": "FIN_WAIT2",
    "06": "TIME_WAIT",
    "07": "CLOSE",
    "08": "CLOSE_WAIT",
    "09": "LAST_ACK",
    "0A": "LISTEN",
    "0B": "CLOSING",
    "0C": "NEW_SYN_RECV",
}

PROC_STATE_LABELS = {
    "R": "Running",
    "S": "Sleeping",
    "I": "Idle",
    "D": "Disk I/O",
    "T": "Paused",
    "t": "Tracing",
    "Z": "Zombie",
    "X": "Dead",
}

CRITICAL_NAMES = {
    "systemd", "(sd-pam)", "gnome-shell", "gnome-session-binary",
    "gnome-session-ctl", "gdm-wayland-session", "gdm-x-session",
    "dbus-daemon", "dbus-broker", "pipewire", "pipewire-pulse",
    "wireplumber", "xwayland", "mutter-x11-frames", "gnome-keyring-daemon",
}

INFRA_NAMES = CRITICAL_NAMES | {
    "at-spi-bus-launcher", "at-spi2-registryd", "dconf-service",
    "evolution-addressbook-factory", "evolution-calendar-factory",
    "evolution-source-registry", "flatpak-portal", "flatpak-session-helper",
    "gcr-ssh-agent", "gnome-shell-calendar-server", "goa-daemon",
    "goa-identity-service", "ibus-daemon", "ibus-dconf", "ibus-engine-simple",
    "ibus-portal", "ibus-x11", "p11-kit-remote", "p11-kit-server",
    "ssh-agent", "tracker-miner-fs-3", "xdg-dbus-proxy",
    "xdg-desktop-portal", "xdg-desktop-portal-gnome",
    "xdg-desktop-portal-gtk", "xdg-document-portal", "xdg-permission-store",
    "bwrap",
}

INFRA_PREFIXES = ("gvfs", "gsd-", "xdg-desktop-portal", "at-spi")
INTERACTIVE_SHELLS = {"bash", "zsh", "fish", "sh", "dash"}

GENERIC_EXECUTABLES = {
    "sh", "bash", "dash", "zsh", "fish", "env", "python", "python3", "python2",
    "perl", "ruby", "node", "nodejs", "java", "gjs", "flatpak", "bwrap",
    "xdg-open", "gio", "pkexec", "sudo",
}


@dataclass
class SystemTelemetry:
    cpu_percent: float
    mem_used_kb: int
    mem_total_kb: int
    swap_used_kb: int
    swap_total_kb: int
    load_1m: float
    ncpus: int


@dataclass
class StaticProcMeta:
    comm: str
    exe_path: str
    name: str
    cmd: str
    app_id: Optional[str]
    display_name: str
    icon_name: str
    is_critical: bool
    is_infra: bool


@dataclass
class ProcessInfo:
    pid: int
    ppid: int
    pgrp: int
    state: str
    cpu: float
    rss_kb: int
    threads: int
    nice: int
    uptime_sec: float
    name: str
    cmd: str
    exe_path: str
    app_id: Optional[str]
    display_name: str
    icon_name: str
    is_critical: bool
    is_infra: bool
    is_ancestor: bool
    user: str


@dataclass
class SocketInfo:
    proto: str
    family: int
    local_addr: str
    local_port: int
    remote_addr: str
    remote_port: int
    state_code: str
    state_label: str
    uid: int
    user: str
    inode: int
    is_listening: bool
    pids: Tuple[int, ...] = ()

    @property
    def is_ipv6(self) -> bool:
        return self.family == socket.AF_INET6


@dataclass
class PortRow:
    key: str
    name: str
    subtitle: str
    main_pid: int
    ppid: int
    pgrp: int
    state: str
    pids: Tuple[int, ...]
    root_pids: Tuple[int, ...]
    cpu: float
    rss_kb: int
    threads: int
    nice: int
    uptime_sec: float
    cmd: str
    exe_path: str
    app_id: Optional[str]
    icon_name: str
    is_critical: bool
    is_ancestor: bool
    user: str
    port: int
    port_text: str
    protos: Tuple[str, ...]
    address: str
    is_ipv6: bool
    socket_state: str
    service: str
    socket_count: int
    ports: Tuple[int, ...] = ()
    peer: str = ""


class DefaultResolver:
    """Fallback app resolver used when the GTK desktop index is unavailable."""

    def resolve(self, app_id: Optional[str], proc_name: str) -> Tuple[str, str]:
        return (app_id or proc_name), "application-x-executable"


def systemd_unescape(text: str) -> str:
    """Decode systemd cgroup \\xHH escapes (e.g. \\x2d -> -)."""
    return re.sub(r"\\x([0-9a-fA-F]{2})", lambda m: chr(int(m.group(1), 16)), text)


def parse_cgroup_app(cgroup_text: str) -> Optional[str]:
    """Extract a normalized app identifier from a systemd cgroup path, if present."""
    if not cgroup_text:
        return None
    last = cgroup_text.splitlines()[0].strip().rsplit("/", 1)[-1]
    if not last.endswith(".scope"):
        return None

    stem = last[:-6]
    for prefix in ("app-flatpak-", "app-gnome-", "app-"):
        if stem.startswith(prefix):
            body = re.sub(r"-\d+$", "", stem[len(prefix):])
            return systemd_unescape(body)

    if stem.startswith("snap."):
        parts = stem.split(".")
        if len(parts) >= 2:
            return parts[1]

    return None


def format_memory(rss_kb: int) -> str:
    """Format memory size in KB/MB/GB."""
    if rss_kb < 1024:
        return f"{rss_kb} KB"
    mb = rss_kb / 1024.0
    if mb < 1024:
        return f"{mb:.1f} MB"
    return f"{mb / 1024.0:.2f} GB"


def format_duration(seconds: float) -> str:
    """Format process runtime nicely (e.g. 42s, 14m 05s, 3h 12m, 2d 5h)."""
    sec = max(0, int(seconds))
    if sec < 60:
        return f"{sec}s"
    mins, s = divmod(sec, 60)
    if mins < 60:
        return f"{mins}m {s:02d}s"
    hrs, m = divmod(mins, 60)
    if hrs < 24:
        return f"{hrs}h {m:02d}m"
    days, h = divmod(hrs, 24)
    return f"{days}d {h}h"


def endpoint_text(addr: str, port: int) -> str:
    """Render an address:port pair, bracketing IPv6 hosts."""
    host = f"[{addr}]" if ":" in addr else addr
    return f"{host}:{port}"


def browser_url(port: int, service: str = "") -> str:
    """Best-effort local web URL for a listening TCP port."""
    if port <= 0:
        return ""
    scheme = "https" if (service.startswith("https") or port in (443, 8443)) else "http"
    return f"{scheme}://localhost:{port}/"


def probe_tcp_port(host: str, port: int, timeout: float = 0.35) -> Tuple[bool, float, str]:
    """Attempt a short TCP connection to host:port. Returns (ok, elapsed_ms, error)."""
    start = time.monotonic()
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True, (time.monotonic() - start) * 1000.0, ""
    except OSError as exc:
        return False, (time.monotonic() - start) * 1000.0, exc.strerror or str(exc)


def is_pid_alive(pid: int) -> bool:
    """True when /proc/<pid> exists and is not a zombie."""
    try:
        with open(f"/proc/{pid}/stat", "r", encoding="utf-8", errors="replace") as fh:
            stat_text = fh.read()
        rparen = stat_text.rfind(")")
        if rparen != -1 and stat_text[rparen + 2:rparen + 3] == "Z":
            return False
        return True
    except (FileNotFoundError, ProcessLookupError, PermissionError):
        return False


def send_signal_to_pids(
    pid_labels: Sequence[Tuple[int, str]],
    sig: int,
) -> Tuple[List[int], List[str]]:
    """Signal PIDs directly (no shell). Returns (sent_pids, error_messages)."""
    sent: List[int] = []
    errors: List[str] = []
    seen: Set[int] = set()
    for pid, label in pid_labels:
        if pid in seen:
            continue
        seen.add(pid)
        try:
            os.kill(pid, sig)
            sent.append(pid)
        except ProcessLookupError:
            pass
        except PermissionError:
            errors.append(f"{label} (PID {pid}): Permission denied")
        except OSError as exc:
            errors.append(f"{label} (PID {pid}): {exc.strerror}")
    return sent, errors


DEFAULT_SETTINGS: Dict[str, object] = {
    "theme": "system",
    "view": "ports",
    "refresh_sec": 3,
    "inspector": False,
    "telemetry": True,
    "notify_kill": True,
    "notify_new": False,
    "highlight_new": True,
    "animations": False,
    "show_icons": True,
    "throttle_unfocused": True,
    "survivor_check": True,
    "columns": {},
}


def load_settings() -> Dict[str, object]:
    defaults: Dict[str, object] = dict(DEFAULT_SETTINGS)
    try:
        with open(SETTINGS_PATH, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict):
            defaults.update(data)
    except Exception:
        pass
    return defaults


def save_settings(data: Dict[str, object]) -> None:
    try:
        os.makedirs(CONFIG_DIR, exist_ok=True)
        with open(SETTINGS_PATH, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2)
    except Exception:
        pass


_USER_CACHE: Dict[int, str] = {}


def user_name(uid: int) -> str:
    """Resolve a numeric UID to a username (cached)."""
    if uid in _USER_CACHE:
        return _USER_CACHE[uid]
    try:
        name = pwd.getpwuid(uid).pw_name
    except (KeyError, OverflowError):
        name = str(uid)
    _USER_CACHE[uid] = name
    return name


_SERVICE_CACHE: Dict[Tuple[int, str], str] = {}


def service_name(port: int, proto: str) -> str:
    """Look up the /etc/services name for a port, or return an empty string."""
    base = "tcp" if proto.startswith("tcp") else "udp"
    cache_key = (port, base)
    if cache_key in _SERVICE_CACHE:
        return _SERVICE_CACHE[cache_key]
    try:
        name = socket.getservbyport(port, base)
    except OSError:
        name = ""
    _SERVICE_CACHE[cache_key] = name
    return name


def decode_proc_address(hex_addr: str, family: int) -> str:
    """Decode a /proc/net address word (host-endian per 32-bit group) to text."""
    raw = bytes.fromhex(hex_addr)
    if family == socket.AF_INET:
        return socket.inet_ntop(socket.AF_INET, raw[::-1])
    words = b"".join(raw[i:i + 4][::-1] for i in range(0, len(raw), 4))
    return socket.inet_ntop(socket.AF_INET6, words)


def socket_state_label(proto: str, code: str) -> str:
    """Human label for a /proc/net socket state code."""
    code = (code or "").upper()
    if proto.startswith("udp"):
        if code == "07":
            return "LISTEN"
        if code == "01":
            return "ESTABLISHED"
        return f"UDP-{code}"
    return TCP_STATES.get(code, f"TCP-{code}")


def is_listening_socket(proto: str, code: str) -> bool:
    """True when a socket is bound and waiting for connections."""
    code = (code or "").upper()
    if proto.startswith("udp"):
        return code == "07"
    return code == "0A"


def parse_proc_net_line(line: str, proto: str, family: int) -> Optional[SocketInfo]:
    """Parse one data line from /proc/net/{tcp,tcp6,udp,udp6}."""
    parts = line.split()
    if len(parts) < 10 or not parts[0].endswith(":"):
        return None
    try:
        local_hex, local_port_hex = parts[1].rsplit(":", 1)
        remote_hex, remote_port_hex = parts[2].rsplit(":", 1)
        state_code = parts[3].upper()
        uid = int(parts[7])
        inode = int(parts[9])
        local_addr = decode_proc_address(local_hex, family)
        remote_addr = decode_proc_address(remote_hex, family)
        local_port = int(local_port_hex, 16)
        remote_port = int(remote_port_hex, 16)
    except (ValueError, OSError, IndexError):
        return None

    return SocketInfo(
        proto=proto,
        family=family,
        local_addr=local_addr,
        local_port=local_port,
        remote_addr=remote_addr,
        remote_port=remote_port,
        state_code=state_code,
        state_label=socket_state_label(proto, state_code),
        uid=uid,
        user=user_name(uid),
        inode=inode,
        is_listening=is_listening_socket(proto, state_code),
    )


def read_socket_table(path: str, proto: str, family: int) -> List[SocketInfo]:
    """Read and parse every socket from one /proc/net table."""
    sockets: List[SocketInfo] = []
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            next(fh, None)
            for line in fh:
                parsed = parse_proc_net_line(line, proto, family)
                if parsed is not None and parsed.inode > 0:
                    sockets.append(parsed)
    except (FileNotFoundError, PermissionError, OSError):
        pass
    return sockets


def read_all_sockets() -> List[SocketInfo]:
    """Snapshot every TCP/UDP socket visible in /proc/net."""
    sockets: List[SocketInfo] = []
    for proto, path, family in PROC_NET_SOURCES:
        sockets.extend(read_socket_table(path, proto, family))
    return sockets


class PortScanner:
    """High-speed pure-/proc port sampler with process metadata caching."""

    def __init__(self, resolver: Optional[object] = None) -> None:
        self.resolver = resolver if resolver is not None else DefaultResolver()
        self.uid = os.getuid()
        self.self_pid = os.getpid()
        self.ncpus = os.cpu_count() or 1
        self.clk_tck = os.sysconf(os.sysconf_names["SC_CLK_TCK"])
        self.page_size_kb = os.sysconf("SC_PAGE_SIZE") // 1024

        self._prev_total_jiffies: Optional[int] = None
        self._prev_idle_jiffies: Optional[int] = None
        self._prev_proc_ticks: Dict[Tuple[int, int], int] = {}
        self._meta_cache: Dict[Tuple[int, int], StaticProcMeta] = {}

    def _read_system_counters(self) -> Tuple[float, int, SystemTelemetry]:
        with open("/proc/stat", "r", encoding="utf-8") as fh:
            cpu_vals = [int(x) for x in fh.readline().split()[1:]]
        total_jiffies = sum(cpu_vals)
        idle_jiffies = cpu_vals[3] + (cpu_vals[4] if len(cpu_vals) > 4 else 0)

        sys_cpu = 0.0
        if self._prev_total_jiffies is not None and self._prev_idle_jiffies is not None:
            dt = total_jiffies - self._prev_total_jiffies
            di = idle_jiffies - self._prev_idle_jiffies
            if dt > 0:
                sys_cpu = max(0.0, min(100.0, 100.0 * (dt - di) / dt))

        delta_total = (
            total_jiffies - self._prev_total_jiffies
            if self._prev_total_jiffies is not None
            else 0
        )
        self._prev_total_jiffies = total_jiffies
        self._prev_idle_jiffies = idle_jiffies

        with open("/proc/uptime", "r", encoding="utf-8") as fh:
            uptime_sec = float(fh.read().split()[0])

        mem_info: Dict[str, int] = {}
        with open("/proc/meminfo", "r", encoding="utf-8") as fh:
            for line in fh:
                key, rest = line.split(":", 1)
                mem_info[key] = int(rest.strip().split()[0])

        mem_total = mem_info.get("MemTotal", 0)
        mem_avail = mem_info.get("MemAvailable", mem_info.get("MemFree", 0))
        swap_total = mem_info.get("SwapTotal", 0)
        swap_free = mem_info.get("SwapFree", 0)

        with open("/proc/loadavg", "r", encoding="utf-8") as fh:
            load_1m = float(fh.read().split()[0])

        telemetry = SystemTelemetry(
            cpu_percent=sys_cpu,
            mem_used_kb=max(0, mem_total - mem_avail),
            mem_total_kb=mem_total,
            swap_used_kb=max(0, swap_total - swap_free),
            swap_total_kb=swap_total,
            load_1m=load_1m,
            ncpus=self.ncpus,
        )
        return uptime_sec, delta_total, telemetry

    def _build_static_meta(self, pid: int, comm: str) -> StaticProcMeta:
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as fh:
                raw_cmd = fh.read()
            cmdline = [p.decode("utf-8", errors="replace") for p in raw_cmd.split(b"\x00") if p]
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            cmdline = []

        try:
            with open(f"/proc/{pid}/cgroup", "r", encoding="utf-8", errors="replace") as fh:
                cgroup = fh.read().strip()
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            cgroup = ""

        try:
            exe_path = os.readlink(f"/proc/{pid}/exe")
        except OSError:
            exe_path = cmdline[0] if cmdline else ""

        cmd_str = " ".join(cmdline) if cmdline else f"[{comm}]"
        exe_base = os.path.basename(cmdline[0]) if cmdline else comm
        if exe_base.startswith("-"):
            exe_base = exe_base.lstrip("-") or comm

        proc_name = exe_base or comm
        if proc_name.lower() in GENERIC_EXECUTABLES and len(cmdline) >= 2:
            for arg in cmdline[1:]:
                if arg.startswith("-") or ":" in arg:
                    continue
                if arg.endswith((".py", ".js", ".sh", ".mjs")):
                    proc_name = os.path.basename(arg)
                    break

        app_id = parse_cgroup_app(cgroup)
        display_name, icon_name = self.resolver.resolve(app_id, proc_name)

        lower_comm = comm.lower()
        lower_exe = exe_base.lower()
        is_critical = lower_comm in CRITICAL_NAMES or lower_exe in CRITICAL_NAMES

        is_gnome_shell_gjs = (
            lower_exe == "gjs"
            and ("gnome-shell" in cmd_str or "extensions/" in cmd_str)
        )
        is_bare_shell = (
            lower_exe in INTERACTIVE_SHELLS
            and (len(cmdline) <= 1 or all(a.startswith("-") for a in cmdline[1:]))
        )
        is_infra = (
            is_critical
            or is_gnome_shell_gjs
            or is_bare_shell
            or lower_comm in INFRA_NAMES
            or lower_exe in INFRA_NAMES
            or lower_comm.startswith(INFRA_PREFIXES)
            or lower_exe.startswith(INFRA_PREFIXES)
        )
        if app_id and (app_id.startswith("org.gnome.SettingsDaemon") or app_id.startswith("at-spi")):
            is_infra = True

        return StaticProcMeta(
            comm=comm,
            exe_path=exe_path,
            name=proc_name,
            cmd=cmd_str,
            app_id=app_id,
            display_name=display_name,
            icon_name=icon_name,
            is_critical=is_critical,
            is_infra=is_infra,
        )

    def sample(self) -> Tuple[List[SocketInfo], Dict[int, ProcessInfo], SystemTelemetry]:
        uptime_sec, delta_total, telemetry = self._read_system_counters()

        raw_records: List[Tuple[int, int, int, str, str, int, int, int, int, int]] = []
        ppid_map: Dict[int, int] = {}
        inode_owners: Dict[int, List[int]] = {}

        for entry in os.scandir("/proc"):
            if not entry.name.isdigit():
                continue
            pid = int(entry.name)
            try:
                if entry.stat(follow_symlinks=False).st_uid != self.uid:
                    continue
                with open(f"/proc/{pid}/stat", "r", encoding="utf-8", errors="replace") as sf:
                    stat_s = sf.read()
                rp = stat_s.rfind(")")
                lp = stat_s.find("(")
                if rp == -1 or lp == -1:
                    continue
                comm = stat_s[lp + 1:rp]
                rest = stat_s[rp + 2:].split()
                state = rest[0]
                ppid = int(rest[1])
                pgrp = int(rest[2])
                utime = int(rest[11])
                stime = int(rest[12])
                nice = int(rest[16])
                threads = int(rest[17])
                starttime = int(rest[19])
                with open(f"/proc/{pid}/statm", "r", encoding="utf-8") as mf:
                    rss_pages = int(mf.read().split()[1])
                rss_kb = rss_pages * self.page_size_kb
            except (FileNotFoundError, ProcessLookupError, PermissionError, IndexError, ValueError):
                continue

            if pid != self.self_pid:
                try:
                    with os.scandir(f"/proc/{pid}/fd") as fd_entries:
                        for fd_entry in fd_entries:
                            try:
                                target = os.readlink(fd_entry.path)
                            except OSError:
                                continue
                            if target.startswith("socket:["):
                                try:
                                    inode = int(target[8:-1])
                                except ValueError:
                                    continue
                                inode_owners.setdefault(inode, []).append(pid)
                except (FileNotFoundError, ProcessLookupError, PermissionError, OSError):
                    pass

            ppid_map[pid] = ppid
            if pid != self.self_pid:
                raw_records.append(
                    (pid, ppid, pgrp, state, comm, utime + stime, nice, threads, starttime, rss_kb)
                )

        ancestors: Set[int] = set()
        cur = ppid_map.get(self.self_pid, 0)
        while cur > 1 and cur not in ancestors:
            ancestors.add(cur)
            cur = ppid_map.get(cur, 0)

        new_proc_ticks: Dict[Tuple[int, int], int] = {}
        active_cache_keys: Set[Tuple[int, int]] = set()
        procs_by_pid: Dict[int, ProcessInfo] = {}

        for pid, ppid, pgrp, state, comm, total_ticks, nice, threads, starttime, rss_kb in raw_records:
            cache_key = (pid, starttime)
            active_cache_keys.add(cache_key)
            new_proc_ticks[cache_key] = total_ticks

            meta = self._meta_cache.get(cache_key)
            if meta is None or meta.comm != comm:
                meta = self._build_static_meta(pid, comm)
                self._meta_cache[cache_key] = meta

            proc_uptime = max(0.0, uptime_sec - (starttime / self.clk_tck))
            prev_ticks = self._prev_proc_ticks.get(cache_key)
            if prev_ticks is not None and delta_total > 0:
                cpu = 100.0 * self.ncpus * max(0, total_ticks - prev_ticks) / delta_total
            else:
                cpu = 100.0 * (total_ticks / self.clk_tck) / max(0.25, proc_uptime)
            cpu = max(0.0, min(100.0 * self.ncpus, cpu))

            is_ancestor = pid in ancestors
            procs_by_pid[pid] = ProcessInfo(
                pid=pid,
                ppid=ppid,
                pgrp=pgrp,
                state=state,
                cpu=cpu,
                rss_kb=rss_kb,
                threads=threads,
                nice=nice,
                uptime_sec=proc_uptime,
                name=meta.name,
                cmd=meta.cmd,
                exe_path=meta.exe_path,
                app_id=meta.app_id,
                display_name=meta.display_name,
                icon_name=meta.icon_name,
                is_critical=meta.is_critical or is_ancestor,
                is_infra=meta.is_infra or is_ancestor,
                is_ancestor=is_ancestor,
                user=user_name(self.uid),
            )

        self._prev_proc_ticks = new_proc_ticks
        for stale in list(self._meta_cache.keys()):
            if stale not in active_cache_keys:
                del self._meta_cache[stale]

        sockets = read_all_sockets()
        for sock in sockets:
            sock.pids = tuple(dict.fromkeys(inode_owners.get(sock.inode, ())))

        return sockets, procs_by_pid, telemetry


def _root_pids(pids: Sequence[int], procs_by_pid: Dict[int, ProcessInfo]) -> Tuple[int, ...]:
    """Return the subset of PIDs that are not children of another PID in the set."""
    pid_set = set(pids)
    roots = [
        pid for pid in pids
        if pid not in procs_by_pid or procs_by_pid[pid].ppid not in pid_set
    ]
    return tuple(roots) if roots else tuple(pids)


def _owners(pids: Sequence[int], procs_by_pid: Dict[int, ProcessInfo]) -> List[ProcessInfo]:
    return [procs_by_pid[pid] for pid in pids if pid in procs_by_pid]


def _row_process_fields(
    owners: Sequence[ProcessInfo],
) -> Tuple[int, int, int, str, float, int, int, int, float, str, str, Optional[str], str, bool, bool]:
    """Aggregate the process columns shared by every PortRow builder."""
    if not owners:
        return (0, 0, 0, "S", 0.0, 0, 0, 0, 0.0, "", "", None, "network-server-symbolic", False, False)

    lead = max(owners, key=lambda p: p.rss_kb)
    state = "T" if all(p.state == "T" for p in owners) else lead.state
    return (
        lead.pid,
        lead.ppid,
        lead.pgrp,
        state,
        sum(p.cpu for p in owners),
        sum(p.rss_kb for p in owners),
        sum(p.threads for p in owners),
        lead.nice,
        max(p.uptime_sec for p in owners),
        lead.cmd,
        lead.exe_path,
        lead.app_id,
        lead.icon_name,
        any(p.is_critical for p in owners),
        any(p.is_ancestor for p in owners),
    )


def _make_socket_row(sock: SocketInfo, procs_by_pid: Dict[int, ProcessInfo]) -> PortRow:
    owners = _owners(sock.pids, procs_by_pid)
    lead = owners[0] if owners else None
    service = service_name(sock.local_port, sock.proto)
    (
        pid, ppid, pgrp, state, cpu, rss, threads, nice, uptime, cmd, exe, app_id,
        icon, critical, ancestor,
    ) = _row_process_fields(owners)

    return PortRow(
        key=f"sock:{sock.proto}:{sock.inode}",
        name=lead.name if lead else (sock.user or "unknown"),
        subtitle="",
        main_pid=pid,
        ppid=ppid,
        pgrp=pgrp,
        state=state,
        pids=sock.pids,
        root_pids=_root_pids(sock.pids, procs_by_pid),
        cpu=cpu,
        rss_kb=rss,
        threads=threads,
        nice=nice,
        uptime_sec=uptime,
        cmd=cmd or f"{sock.proto.upper()} socket inode {sock.inode}",
        exe_path=exe,
        app_id=app_id,
        icon_name=icon,
        is_critical=critical,
        is_ancestor=ancestor,
        user=sock.user,
        port=sock.local_port,
        port_text=f"{sock.local_port}" + (f" ({service})" if service else ""),
        protos=(sock.proto,),
        address=sock.local_addr,
        is_ipv6=sock.is_ipv6,
        socket_state=sock.state_label,
        service=service,
        socket_count=1,
        ports=(sock.local_port,),
        peer=endpoint_text(sock.remote_addr, sock.remote_port) if sock.remote_port else "",
    )


def _make_endpoint_row(key: str, group: Sequence[SocketInfo], procs_by_pid: Dict[int, ProcessInfo]) -> PortRow:
    pids = tuple(dict.fromkeys(pid for s in group for pid in s.pids))
    owners = _owners(pids, procs_by_pid)
    (
        pid, ppid, pgrp, state, cpu, rss, threads, nice, uptime, cmd, exe, app_id,
        icon, critical, ancestor,
    ) = _row_process_fields(owners)

    first = group[0]
    service = service_name(first.local_port, first.proto)
    lead = owners[0] if owners else None
    addresses = sorted({s.local_addr for s in group})
    addr_text = addresses[0] + (f" (+{len(addresses) - 1})" if len(addresses) > 1 else "")
    users = sorted({s.user for s in group if s.user})
    protos = tuple(dict.fromkeys(s.proto for s in group))
    peers = sorted({endpoint_text(s.remote_addr, s.remote_port) for s in group if s.remote_port})

    return PortRow(
        key=key,
        name=lead.name if lead else (service or "unknown"),
        subtitle=service,
        main_pid=pid,
        ppid=ppid,
        pgrp=pgrp,
        state=state,
        pids=pids,
        root_pids=_root_pids(pids, procs_by_pid),
        cpu=cpu,
        rss_kb=rss,
        threads=threads,
        nice=nice,
        uptime_sec=uptime,
        cmd=cmd or f"{'/'.join(protos).upper()} port {first.local_port}",
        exe_path=exe,
        app_id=app_id,
        icon_name=icon,
        is_critical=critical,
        is_ancestor=ancestor,
        user="/".join(users) if users else "",
        port=first.local_port,
        port_text=f"{first.local_port}" + (f" ({service})" if service else ""),
        protos=protos,
        address=addr_text,
        is_ipv6=any(s.is_ipv6 for s in group),
        socket_state=first.state_label,
        service=service,
        socket_count=len(group),
        ports=tuple(sorted({s.local_port for s in group})),
        peer=peers[0] if len(peers) == 1 else "",
    )


def _make_app_row(key: str, group: Sequence[SocketInfo], procs_by_pid: Dict[int, ProcessInfo]) -> PortRow:
    pids = tuple(dict.fromkeys(pid for s in group for pid in s.pids))
    owners = _owners(pids, procs_by_pid)
    (
        pid, ppid, pgrp, state, cpu, rss, threads, nice, uptime, cmd, exe, app_id,
        icon, critical, ancestor,
    ) = _row_process_fields(owners)

    lead = max(owners, key=lambda p: p.rss_kb) if owners else None
    ports = sorted({s.local_port for s in group})
    services = [service_name(port, group[0].proto) for port in ports[:2]]
    service = next((s for s in services if s), "")
    port_text = ", ".join(str(p) for p in ports[:3])
    if len(ports) > 3:
        port_text += f" +{len(ports) - 3}"

    addresses = sorted({s.local_addr for s in group})
    users = sorted({s.user for s in group if s.user})

    return PortRow(
        key=key,
        name=lead.display_name if lead else "unknown",
        subtitle=f"{len(ports)} ports" if len(ports) > 1 else "",
        main_pid=pid,
        ppid=ppid,
        pgrp=pgrp,
        state=state,
        pids=pids,
        root_pids=_root_pids(pids, procs_by_pid),
        cpu=cpu,
        rss_kb=rss,
        threads=threads,
        nice=nice,
        uptime_sec=uptime,
        cmd=cmd,
        exe_path=exe,
        app_id=app_id,
        icon_name=icon,
        is_critical=critical,
        is_ancestor=ancestor,
        user="/".join(users) if users else "",
        port=ports[0] if ports else 0,
        port_text=port_text or "-",
        protos=tuple(dict.fromkeys(s.proto for s in group)),
        address=addresses[0] + (f" (+{len(addresses) - 1})" if len(addresses) > 1 else ""),
        is_ipv6=any(s.is_ipv6 for s in group),
        socket_state="LISTEN",
        service=service,
        socket_count=len(group),
        ports=tuple(ports),
    )


QUERY_FIELDS = {
    "port", "pid", "user", "proto", "state", "svc", "service",
    "addr", "address", "cmd", "name", "mem", "cpu",
}


def parse_query_tokens(query: str) -> List[Tuple[str, str]]:
    """Split a search query into (field, value) tokens; unknown fields become text."""
    tokens: List[Tuple[str, str]] = []
    for raw in (query or "").lower().split():
        field, sep, value = raw.partition(":")
        if sep and field in QUERY_FIELDS and value:
            if field == "service":
                field = "svc"
            elif field == "address":
                field = "addr"
            elif field == "name":
                field = "cmd"
            tokens.append((field, value))
        else:
            tokens.append(("text", raw))
    return tokens


def _numeric_matcher(spec: str, units: Optional[Dict[str, float]] = None) -> Optional[object]:
    """Build a predicate for 'N', 'N-M', '>N', '>=N', '<N', '<=N' with K/M/G suffixes."""
    match = re.match(r"^(>=|<=|>|<)?(\d+(?:\.\d+)?)([kmg])?(?:-(\d+(?:\.\d+)?)([kmg])?)?$", spec)
    if not match:
        return None
    op, low, low_suffix, high, high_suffix = match.groups()
    factors = units or {"k": 1024.0, "m": 1024.0 ** 2, "g": 1024.0 ** 3}

    def scale(value: str, suffix: Optional[str]) -> float:
        return float(value) * factors.get((suffix or "").lower(), 1.0)

    low_val = scale(low, low_suffix)
    if high is not None:
        high_val = scale(high, high_suffix)
        return lambda n: low_val <= n <= high_val
    if op == ">":
        return lambda n: n > low_val
    if op == ">=":
        return lambda n: n >= low_val
    if op == "<":
        return lambda n: n < low_val
    if op == "<=":
        return lambda n: n <= low_val
    return lambda n: n == low_val


def _row_haystack(row: PortRow) -> List[str]:
    fields = [
        row.name.lower(),
        str(row.main_pid),
        str(row.port),
        row.cmd.lower(),
        row.user.lower(),
        row.service.lower(),
        row.address.lower(),
        row.socket_state.lower(),
        row.peer.lower(),
    ]
    fields.extend(str(p) for p in row.ports)
    fields.extend(row.protos)
    if row.app_id:
        fields.append(row.app_id.lower())
    return fields


def _match_query_token(row: PortRow, field: str, value: str) -> bool:
    if field == "text":
        return any(value in item for item in _row_haystack(row))

    if field == "port":
        predicate = _numeric_matcher(value)
        if predicate is None:
            return False
        candidates = row.ports or (row.port,)
        return any(predicate(n) for n in candidates if n > 0)
    if field == "pid":
        predicate = _numeric_matcher(value)
        return predicate is not None and bool(row.pids) and any(predicate(pid) for pid in row.pids)
    if field == "user":
        return value in row.user.lower()
    if field == "proto":
        return any(value == proto or value in proto for proto in row.protos)
    if field == "state":
        return value in row.socket_state.lower()
    if field == "svc":
        return value in row.service.lower()
    if field == "addr":
        return value in row.address.lower() or value in row.peer.lower()
    if field == "cmd":
        return value in row.cmd.lower() or value in row.name.lower()
    if field == "mem":
        predicate = _numeric_matcher(value, {"k": 1.0, "m": 1024.0, "g": 1024.0 * 1024.0})
        return predicate is not None and predicate(row.rss_kb)
    if field == "cpu":
        predicate = _numeric_matcher(value)
        return predicate is not None and predicate(row.cpu)
    return False


def match_query(row: PortRow, query: str) -> bool:
    """True when every token of the advanced query matches the row."""
    return all(_match_query_token(row, field, value) for field, value in parse_query_tokens(query))


def row_matches_filters(row: PortRow, query: str = "", quick_filter: str = "all") -> bool:
    """Combine a quick-filter chip with the advanced search query."""
    if quick_filter == "tcp" and not any(p.startswith("tcp") for p in row.protos):
        return False
    if quick_filter == "udp" and not any(p.startswith("udp") for p in row.protos):
        return False
    if quick_filter == "ipv6" and not row.is_ipv6:
        return False
    if quick_filter == "est" and row.socket_state != "ESTABLISHED":
        return False
    if quick_filter == "mine" and not row.pids:
        return False
    return match_query(row, query)


def build_port_rows(
    sockets: Sequence[SocketInfo],
    procs_by_pid: Dict[int, ProcessInfo],
    view_mode: str = "ports",
) -> List[PortRow]:
    """Convert raw sockets into endpoint rows, app rows, or individual socket rows."""
    if view_mode == "all":
        return [_make_socket_row(s, procs_by_pid) for s in sockets]

    listening = [s for s in sockets if s.is_listening]

    if view_mode == "ports":
        groups: Dict[str, List[SocketInfo]] = {}
        for s in listening:
            gkey = f"ep:{s.proto}:{s.local_port}:{s.local_addr}"
            groups.setdefault(gkey, []).append(s)
        return [_make_endpoint_row(k, v, procs_by_pid) for k, v in groups.items()]

    groups = {}
    for s in listening:
        owners = _owners(s.pids, procs_by_pid)
        if not owners:
            continue
        p = owners[0]
        if p.is_infra:
            continue
        gkey = f"app:{p.app_id.lower()}" if p.app_id else f"proc:{p.name.lower()}"
        groups.setdefault(gkey, []).append(s)
    return [_make_app_row(k, v, procs_by_pid) for k, v in groups.items()]


def collect_descendant_pids(procs: Sequence[ProcessInfo], root_pids: Sequence[int]) -> List[int]:
    """Return all target PIDs plus all recursive child/descendant PIDs."""
    children_by_ppid: Dict[int, List[int]] = {}
    for p in procs:
        children_by_ppid.setdefault(p.ppid, []).append(p.pid)

    result: List[int] = []
    seen: Set[int] = set()
    stack = list(root_pids)
    while stack:
        pid = stack.pop()
        if pid in seen:
            continue
        seen.add(pid)
        result.append(pid)
        stack.extend(children_by_ppid.get(pid, ()))
    return result


CSV_HEADER = [
    "Port", "Protocol", "Address", "State", "Service", "User", "Process",
    "PID", "ProcessCount", "CPU%", "MemoryKB", "Threads", "Uptime", "Command",
]


def row_to_snapshot_dict(r: PortRow) -> Dict[str, object]:
    """Serialize one row exactly as documented in the JSON export schema."""
    return {
        "port": r.port,
        "ports": list(r.ports),
        "protocol": "/".join(p.upper() for p in r.protos),
        "address": r.address,
        "peer": r.peer,
        "ipv6": r.is_ipv6,
        "state": r.socket_state,
        "service": r.service,
        "user": r.user,
        "process": r.name,
        "pid": r.main_pid,
        "pids": list(r.pids),
        "socket_count": r.socket_count,
        "cpu_percent": round(r.cpu, 2),
        "memory_kb": r.rss_kb,
        "threads": r.threads,
        "nice": r.nice,
        "uptime": format_duration(r.uptime_sec),
        "command": r.cmd,
    }


def rows_to_json_payload(rows: Sequence[PortRow]) -> List[Dict[str, object]]:
    return [row_to_snapshot_dict(r) for r in rows]


def rows_to_csv_matrix(rows: Sequence[PortRow]) -> List[List[object]]:
    matrix: List[List[object]] = [list(CSV_HEADER)]
    for r in rows:
        matrix.append([
            r.port, "/".join(p.upper() for p in r.protos), r.address,
            r.socket_state, r.service, r.user, r.name, r.main_pid,
            len(r.pids), f"{r.cpu:.1f}", r.rss_kb, r.threads,
            format_duration(r.uptime_sec), r.cmd,
        ])
    return matrix


def rows_to_markdown(rows: Sequence[PortRow]) -> str:
    lines = [
        "| " + " | ".join(CSV_HEADER) + " |",
        "| " + " | ".join("---" for _ in CSV_HEADER) + " |",
    ]
    for row in rows_to_csv_matrix(rows)[1:]:
        cells = [str(v).replace("|", "\\|").replace("\n", " ") for v in row]
        lines.append("| " + " | ".join(cells) + " |")
    return "\n".join(lines) + "\n"


def rows_to_html(rows: Sequence[PortRow], title: str = "Port Killer Snapshot") -> str:
    """Render visible rows as a self-contained, responsive HTML report."""
    head = "".join(f"<th>{html_mod.escape(h)}</th>" for h in CSV_HEADER)
    body: List[str] = []
    for row in rows_to_csv_matrix(rows)[1:]:
        cells = "".join(f"<td>{html_mod.escape(str(v))}</td>" for v in row)
        body.append(f"<tr>{cells}</tr>")
    generated = time.strftime("%Y-%m-%d %H:%M:%S")
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html_mod.escape(title)}</title>
<style>
  :root {{ color-scheme: light dark; --bg:#f8fafc; --card:#ffffff; --text:#0f172a; --muted:#64748b; --line:#dbe3ee; --accent:#2563eb; }}
  @media (prefers-color-scheme: dark) {{ :root {{ --bg:#0b1020; --card:#121a2b; --text:#e8eef8; --muted:#93a3bc; --line:#26334d; --accent:#60a5fa; }} }}
  * {{ box-sizing: border-box; }}
  body {{ margin:0; padding:28px 18px 56px; background:var(--bg); color:var(--text); font-family:'Inter','Segoe UI','Ubuntu',system-ui,sans-serif; }}
  .wrap {{ max-width:1280px; margin:0 auto; }}
  h1 {{ font-size:clamp(22px,3vw,32px); margin:0 0 4px; letter-spacing:-.02em; }}
  .meta {{ color:var(--muted); font-size:13px; margin-bottom:22px; }}
  .meta b {{ color:var(--accent); }}
  .table-box {{ background:var(--card); border:1px solid var(--line); border-radius:14px; overflow:auto; scrollbar-width:none; }}
  .table-box::-webkit-scrollbar {{ display:none; }}
  table {{ width:100%; border-collapse:collapse; font-size:12.5px; min-width:900px; }}
  th {{ text-align:left; position:sticky; top:0; background:var(--card); color:var(--muted); font-size:11px; text-transform:uppercase; letter-spacing:.06em; padding:12px 14px; border-bottom:1px solid var(--line); white-space:nowrap; }}
  td {{ padding:10px 14px; border-bottom:1px solid var(--line); white-space:nowrap; max-width:340px; overflow:hidden; text-overflow:ellipsis; font-family:'JetBrains Mono','Fira Code',Consolas,monospace; font-size:11.5px; }}
  tr:last-child td {{ border-bottom:0; }}
  tr:nth-child(even) td {{ background:rgba(127,127,127,.045); }}
  tr:hover td {{ background:rgba(37,99,235,.08); }}
  td:first-child {{ color:var(--accent); font-weight:700; }}
  footer {{ margin-top:18px; color:var(--muted); font-size:12px; }}
</style>
</head>
<body>
<div class="wrap">
  <h1>{html_mod.escape(title)}</h1>
  <p class="meta"><b>{len(rows)}</b> row(s) - generated {html_mod.escape(generated)} by Linux Port Killer</p>
  <div class="table-box">
    <table>
      <thead><tr>{head}</tr></thead>
      <tbody>
        {''.join(body)}
      </tbody>
    </table>
  </div>
  <footer>Snapshot from /proc. No analytics, no network calls.</footer>
</div>
</body>
</html>
"""


def _cli_query() -> str:
    query = os.environ.get("PORT_KILLER_QUERY", "").strip()
    port = os.environ.get("PORT_KILLER_START_PORT", "").strip()
    if not query and port:
        query = f"port:{port}"
    return query


def _cli_view() -> str:
    view = os.environ.get("PORT_KILLER_START_VIEW", "") or "ports"
    return view if view in ("ports", "apps", "all") else "ports"


def _cli_quick_filter() -> str:
    proto = os.environ.get("PORT_KILLER_START_PROTO", "")
    return proto if proto in ("tcp", "udp") else "all"


def collect_cli_rows(scanner: "PortScanner") -> List[PortRow]:
    """Sample once and return filtered, sorted rows for headless output."""
    sockets, procs, _telemetry = scanner.sample()
    rows = build_port_rows(sockets, procs, _cli_view())
    query = _cli_query()
    quick = _cli_quick_filter()
    rows = [r for r in rows if row_matches_filters(r, query, quick)]
    rows.sort(key=lambda r: (r.port, "/".join(r.protos), r.name.lower()))
    return rows


def run_cli_list() -> int:
    rows = collect_cli_rows(PortScanner())
    if not rows:
        print("No matching ports.")
        return 0
    print(
        f"{'PORT':>6}  {'PROTO':<5} {'ADDRESS':<22} {'PID':>7}  "
        f"{'USER':<12} {'PROCESS':<22} {'STATE':<12} SERVICE"
    )
    print("-" * 104)
    for r in rows:
        proto = "/".join(p.upper() for p in r.protos)
        print(
            f"{r.port:>6}  {proto:<5} {r.address[:22]:<22} {r.main_pid:>7}  "
            f"{r.user[:12]:<12} {r.name[:22]:<22} {r.socket_state[:12]:<12} {r.service}"
        )
    print(f"\n{len(rows)} row(s).")
    return 0


def run_cli_json() -> int:
    rows = collect_cli_rows(PortScanner())
    json.dump(rows_to_json_payload(rows), sys.stdout, indent=2)
    print()
    return 0


def run_cli_csv() -> int:
    rows = collect_cli_rows(PortScanner())
    writer = csv.writer(sys.stdout)
    for line in rows_to_csv_matrix(rows):
        writer.writerow(line)
    return 0


def run_cli_markdown() -> int:
    rows = collect_cli_rows(PortScanner())
    sys.stdout.write(rows_to_markdown(rows))
    return 0


def run_cli_html() -> int:
    rows = collect_cli_rows(PortScanner())
    sys.stdout.write(rows_to_html(rows))
    return 0


def run_cli_kill() -> int:
    try:
        port = int(os.environ.get("PORT_KILLER_KILL_PORT", "0"))
    except ValueError:
        print("Invalid --kill-port value.", file=sys.stderr)
        return 1
    if port <= 0:
        print("Missing --kill-port=PORT.", file=sys.stderr)
        return 1

    force = os.environ.get("PORT_KILLER_FORCE") == "1"
    assume_yes = os.environ.get("PORT_KILLER_YES") == "1"

    sockets, procs, _telemetry = PortScanner().sample()
    matches = [s for s in sockets if s.local_port == port and s.is_listening]
    if not matches:
        print(f"No listening socket found on port {port}.", file=sys.stderr)
        return 1

    pids = sorted({pid for s in matches for pid in s.pids})
    users = sorted({s.user for s in matches if s.user})
    protos = sorted({s.proto.upper() for s in matches})
    endpoints = sorted({endpoint_text(s.local_addr, s.local_port) for s in matches})
    print(f"Port {port} ({'/'.join(protos)}) on {', '.join(endpoints)}")
    if not pids:
        print(
            f"Owned by {', '.join(users) or 'another user'}; refusing to signal processes you do not own.",
            file=sys.stderr,
        )
        return 1

    for pid in pids:
        p = procs.get(pid)
        print(f"  - {p.display_name if p else 'process'} (PID {pid})")

    sig = signal.SIGKILL if force else signal.SIGTERM
    sig_name = "SIGKILL" if force else "SIGTERM"
    if not assume_yes:
        if not sys.stdin.isatty():
            print("Refusing to kill without --yes in a non-interactive shell.", file=sys.stderr)
            return 1
        answer = input(f"Send {sig_name} to {len(pids)} process(es)? [y/N] ")
        if answer.strip().lower() not in ("y", "yes"):
            print("Aborted.")
            return 1

    labels = [(pid, procs[pid].display_name if pid in procs else "process") for pid in pids]
    sent, errors = send_signal_to_pids(labels, sig)
    for err in errors:
        print(err, file=sys.stderr)
    print(f"Sent {sig_name} to {len(sent)} process(es).")
    if not force:
        time.sleep(1.3)
        alive = [pid for pid in pids if is_pid_alive(pid)]
        if alive:
            print(
                f"Still running: {', '.join(map(str, alive))}. Re-run with --force for SIGKILL.",
                file=sys.stderr,
            )
            return 1
    return 0 if sent and not errors else 1


def cli_main() -> int:
    """Headless entrypoints; returns -1 when the GUI should start instead."""
    mode = os.environ.get("PORT_KILLER_CLI", "")
    if mode == "list":
        return run_cli_list()
    if mode == "json":
        return run_cli_json()
    if mode == "csv":
        return run_cli_csv()
    if mode == "md":
        return run_cli_markdown()
    if mode == "html":
        return run_cli_html()
    if mode == "kill":
        return run_cli_kill()
    return -1


if __name__ == "__main__":
    _cli_rc = cli_main()
    if _cli_rc >= 0:
        sys.exit(_cli_rc)

# ======== GTK UI ========

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GdkPixbuf, Gio, GLib, Gtk, Pango

try:
    gi.require_version("Notify", "0.7")
    from gi.repository import Notify
    HAS_NOTIFY = True
except Exception:
    Notify = None
    HAS_NOTIFY = False

try:
    gi.require_version("AyatanaAppIndicator3", "0.1")
    from gi.repository import AyatanaAppIndicator3 as AppIndicator3
    HAS_TRAY = True
except Exception:
    AppIndicator3 = None
    HAS_TRAY = False

LIGHT_CSS = b"""
/* ============================================================
   Linux Port Killer - Light palette ("White" theme)
   Slate/azure on paper white. Flat, rounded, high contrast.
   Scrollbars are intentionally invisible (wheel/keys still scroll).
   ============================================================ */

window, dialog, messagedialog, .background {
    background-color: #f6f8fc;
    color: #0f172a;
}

headerbar {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border-bottom: 1px solid #dbe3ee;
    box-shadow: 0 1px 3px rgba(15, 23, 42, 0.06);
    min-height: 46px;
    padding: 4px 8px;
}
headerbar:backdrop { background-color: #f8fafc; color: #64748b; }
headerbar .title { color: #0f172a; font-weight: 700; font-size: 14px; }
headerbar .subtitle { color: #64748b; font-size: 11px; }

button {
    background-color: #ffffff;
    background-image: none;
    color: #1e293b;
    border: 1px solid #d5deea;
    border-radius: 8px;
    box-shadow: none;
    padding: 4px 10px;
}
button:hover { background-color: #f1f5fb; border-color: #c2cede; }
button:active, button:checked { background-color: #e8eefb; border-color: #9db4d8; }
button:disabled { background-color: #f2f5f9; color: #94a3b8; border-color: #e2e8f0; }
button:focus { border-color: #2563eb; }
button.flat { background-color: transparent; border-color: transparent; }
button.flat:hover { background-color: #eef3fa; }

headerbar button, .toolbar-box button, actionbar button {
    background-color: #ffffff;
    background-image: none;
    color: #1e293b;
    border: 1px solid #d5deea;
    border-radius: 8px;
    box-shadow: none;
}
headerbar button:hover, .toolbar-box button:hover, actionbar button:hover { background-color: #f1f5fb; }
headerbar button.titlebutton {
    background-color: transparent;
    background-image: none;
    border: none;
    box-shadow: none;
    color: #475569;
    padding: 0;
    min-width: 26px;
    min-height: 26px;
    border-radius: 7px;
}
headerbar button.titlebutton:hover { background-color: rgba(71, 85, 105, 0.14); }
headerbar button.titlebutton.close:hover { background-color: #dc2626; color: #ffffff; }
headerbar button:active, headerbar button:checked,
.toolbar-box button:active, .toolbar-box button:checked,
actionbar button:active, actionbar button:checked {
    background-color: #2563eb;
    color: #ffffff;
    border-color: #1d4ed8;
}

.linked > button, .linked > radio, .linked > check {
    border-radius: 0px;
    border-left-width: 0;
    margin-left: 0;
}
.linked > button:first-child, .linked > radio:first-child, .linked > check:first-child {
    border-top-left-radius: 8px;
    border-bottom-left-radius: 8px;
    border-left-width: 1px;
}
.linked > button:last-child, .linked > radio:last-child, .linked > check:last-child {
    border-top-right-radius: 8px;
    border-bottom-right-radius: 8px;
}

.mode-chip, .theme-chip, .qf-chip {
    background-color: #ffffff;
    background-image: none;
    color: #334155;
    border: 1px solid #d5deea;
    min-height: 22px;
    padding: 4px 10px;
}
.mode-chip:hover, .theme-chip:hover, .qf-chip:hover { background-color: #f1f5fb; }
.mode-chip:checked, .theme-chip:checked, .qf-chip:checked {
    background-color: #2563eb;
    color: #ffffff;
    border-color: #1d4ed8;
}
.mode-chip:checked:hover, .theme-chip:checked:hover, .qf-chip:checked:hover {
    background-color: #1d4ed8;
}

.telemetry-bar {
    background-color: #eef2f8;
    border-bottom: 1px solid #dbe3ee;
    padding: 6px 12px;
}
.telemetry-label { color: #334155; font-size: 12px; font-weight: 600; }
.telemetry-icon { color: #64748b; }

.toolbar-box {
    background-color: #f8fafd;
    border-bottom: 1px solid #e2e8f0;
    padding: 6px 10px;
}

entry {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border: 1px solid #cbd5e1;
    border-radius: 8px;
    padding: 5px 9px;
    box-shadow: none;
}
entry:focus { border-color: #2563eb; box-shadow: 0 0 0 2px rgba(37, 99, 235, 0.16); }
entry:disabled { background-color: #f2f5f9; color: #94a3b8; }
entry selection { background-color: #2563eb; color: #ffffff; }
entry.search { border-radius: 8px; }

combobox button, combobox button.combo {
    background-color: #ffffff;
    background-image: none;
    color: #1e293b;
    border: 1px solid #d5deea;
    border-radius: 8px;
    box-shadow: none;
}
combobox arrow { color: #64748b; }
combobox window.popup, combobox menu {
    background-color: #ffffff;
    border: 1px solid #dbe3ee;
}

spinbutton {
    background-color: #ffffff;
    color: #0f172a;
    border: 1px solid #cbd5e1;
    border-radius: 8px;
}
spinbutton entry { border: none; box-shadow: none; }

treeview.view {
    background-color: #ffffff;
    color: #0f172a;
}
treeview.view:hover { background-color: #f1f6ff; }
treeview.view:selected, treeview.view:selected:focus {
    background-color: #2563eb;
    color: #ffffff;
}
treeview.view:selected:backdrop { background-color: #93b4ea; color: #ffffff; }
treeview.view header button {
    background-color: #eef2f8;
    background-image: none;
    color: #334155;
    border: none;
    border-bottom: 1px solid #d3dce8;
    border-right: 1px solid #e2e8f0;
    border-radius: 0px;
    padding: 5px 8px;
    font-weight: 700;
    font-size: 12px;
    box-shadow: none;
}
treeview.view header button:hover { background-color: #e2e9f4; }
treeview.view header button:active { background-color: #d7e1ef; }

.inspector-card {
    background-color: #eef2f8;
    border-top: 1px solid #d3dce8;
    padding: 8px 12px;
}
.inspector-title { color: #0f172a; font-weight: 700; }
.inspector-meta { color: #475569; font-size: 12px; }

actionbar, actionbar > revealer > box {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border-top: 1px solid #dbe3ee;
    padding: 4px 8px;
}

popover, popover.background {
    background-color: #ffffff;
    color: #0f172a;
    border: 1px solid #dbe3ee;
    border-radius: 10px;
    box-shadow: 0 12px 28px rgba(15, 23, 42, 0.14);
}
popover.background > contents {
    background-color: #ffffff;
    border: 1px solid #dbe3ee;
    border-radius: 10px;
}
menu, .menu {
    background-color: #ffffff;
    color: #0f172a;
    border: 1px solid #dbe3ee;
    border-radius: 10px;
    padding: 4px;
}
menuitem {
    color: #1e293b;
    padding: 5px 8px;
    border-radius: 6px;
}
menuitem:hover { background-color: #dbeafe; color: #1e3a8a; }
menuitem:disabled { color: #94a3b8; }
menu separator, popover separator, .menu separator { background-color: #e2e8f0; min-height: 1px; }

modelbutton {
    color: #1e293b;
    padding: 6px 10px;
    border-radius: 7px;
    min-height: 24px;
}
modelbutton:hover { background-color: #eef4fd; }
modelbutton:disabled { color: #94a3b8; }

tooltip, tooltip.background {
    background-color: #0f172a;
    color: #f8fafc;
    border: 1px solid #1e293b;
    border-radius: 7px;
    padding: 4px 8px;
}
tooltip label { color: #f8fafc; font-size: 12px; }

button.destructive-action {
    background-color: #dc2626;
    background-image: none;
    color: #ffffff;
    border-color: #b91c1c;
}
button.destructive-action:hover { background-color: #b91c1c; }
button.destructive-action:disabled { background-color: #fecaca; color: #ffffff; border-color: #fca5a5; }
button.suggested-action {
    background-color: #2563eb;
    background-image: none;
    color: #ffffff;
    border-color: #1d4ed8;
}
button.suggested-action:hover { background-color: #1d4ed8; }

progressbar trough {
    background-color: #dbe3ee;
    min-height: 7px;
    border-radius: 4px;
}
progressbar progress {
    background-color: #2563eb;
    min-height: 7px;
    border-radius: 4px;
}
progressbar text { color: #475569; font-size: 11px; }

notebook > header {
    background-color: #eef2f8;
    border-color: #dbe3ee;
}
notebook > header > tabs > tab {
    padding: 7px 14px;
    color: #475569;
    border: none;
    border-radius: 8px 8px 0 0;
    font-weight: 600;
}
notebook > header > tabs > tab:hover { background-color: #e2e9f4; color: #0f172a; }
notebook > header > tabs > tab:checked {
    background-color: #ffffff;
    color: #0f172a;
    border-bottom: 2px solid #2563eb;
}
notebook stack, notebook {
    background-color: #f6f8fc;
    color: #0f172a;
}

check, radio { min-width: 16px; min-height: 16px; }
check:checked, radio:checked {
    background-color: #2563eb;
    border-color: #1d4ed8;
    color: #ffffff;
}
switch {
    border-radius: 999px;
    background-color: #cbd5e1;
    border: 1px solid #b6c2d3;
}
switch:checked { background-color: #2563eb; border-color: #1d4ed8; }
switch slider {
    border-radius: 999px;
    background-color: #ffffff;
    border: 1px solid #cbd5e1;
}

separator { background-color: #dbe3ee; min-width: 1px; min-height: 1px; }
scale trough { background-color: #dbe3ee; border-radius: 4px; }
scale highlight { background-color: #2563eb; border-radius: 4px; }
scale slider { background-color: #ffffff; border: 1px solid #94a3b8; border-radius: 999px; }

.pill {
    border-radius: 999px;
    padding: 2px 9px;
    font-size: 11px;
    font-weight: 700;
    background-color: #e2e8f0;
    color: #334155;
}
.dim-label { color: #64748b; }
.mono { font-family: monospace; font-size: 11px; }
.section-title { font-weight: 700; font-size: 12px; color: #475569; }

.feature-row { padding: 8px 4px; border-bottom: 1px solid #e6ecf4; }
.feature-title { font-weight: 700; color: #0f172a; font-size: 13px; }
.feature-desc { color: #64748b; font-size: 12px; }
.feature-cat { font-weight: 800; color: #2563eb; font-size: 11px; }
.history-row { padding: 6px 4px; border-bottom: 1px solid #e6ecf4; color: #475569; }

/* Invisible scrollbars: keep scrolling, lose the chrome. */
scrollbar {
    background-color: transparent;
    border: none;
    opacity: 0;
    min-width: 0px;
    min-height: 0px;
}
scrollbar.vertical { min-width: 0px; }
scrollbar.horizontal { min-height: 0px; }
scrollbar trough { background-color: transparent; border: none; }
scrollbar slider {
    background-color: transparent;
    border: none;
    min-width: 0px;
    min-height: 0px;
    margin: 0;
}
scrollbar button { min-width: 0px; min-height: 0px; padding: 0; border: none; }

scrolledwindow undershoot, scrolledwindow overshoot { background-image: none; }
"""

DARK_CSS = b"""
/* ============================================================
   Linux Port Killer - Dark palette ("Obsidian" theme)
   Deep navy surfaces with azure accents and soft borders.
   Scrollbars are intentionally invisible (wheel/keys still scroll).
   ============================================================ */

window, dialog, messagedialog, .background {
    background-color: #0b1020;
    color: #e8eef8;
}

headerbar {
    background-color: #121a2b;
    background-image: none;
    color: #e8eef8;
    border-bottom: 1px solid #26334d;
    box-shadow: 0 1px 4px rgba(0, 0, 0, 0.35);
    min-height: 46px;
    padding: 4px 8px;
}
headerbar:backdrop { background-color: #0f1626; color: #93a3bc; }
headerbar .title { color: #f1f5fb; font-weight: 700; font-size: 14px; }
headerbar .subtitle { color: #93a3bc; font-size: 11px; }

button {
    background-color: #172136;
    background-image: none;
    color: #dbe5f3;
    border: 1px solid #2b3a57;
    border-radius: 8px;
    box-shadow: none;
    padding: 4px 10px;
}
button:hover { background-color: #1e2b45; border-color: #3a4d70; }
button:active, button:checked { background-color: #233655; border-color: #4a6490; }
button:disabled { background-color: #121a2b; color: #66758f; border-color: #1f2a40; }
button:focus { border-color: #3b82f6; }
button.flat { background-color: transparent; border-color: transparent; }
button.flat:hover { background-color: #172136; }

headerbar button, .toolbar-box button, actionbar button {
    background-color: #172136;
    background-image: none;
    color: #dbe5f3;
    border: 1px solid #2b3a57;
    border-radius: 8px;
    box-shadow: none;
}
headerbar button:hover, .toolbar-box button:hover, actionbar button:hover { background-color: #1e2b45; }
headerbar button.titlebutton {
    background-color: transparent;
    background-image: none;
    border: none;
    box-shadow: none;
    color: #93a3bc;
    padding: 0;
    min-width: 26px;
    min-height: 26px;
    border-radius: 7px;
}
headerbar button.titlebutton:hover { background-color: rgba(147, 163, 188, 0.18); }
headerbar button.titlebutton.close:hover { background-color: #da3633; color: #ffffff; }
headerbar button:active, headerbar button:checked,
.toolbar-box button:active, .toolbar-box button:checked,
actionbar button:active, actionbar button:checked {
    background-color: #1f6feb;
    color: #ffffff;
    border-color: #388bfd;
}

.linked > button, .linked > radio, .linked > check {
    border-radius: 0px;
    border-left-width: 0;
    margin-left: 0;
}
.linked > button:first-child, .linked > radio:first-child, .linked > check:first-child {
    border-top-left-radius: 8px;
    border-bottom-left-radius: 8px;
    border-left-width: 1px;
}
.linked > button:last-child, .linked > radio:last-child, .linked > check:last-child {
    border-top-right-radius: 8px;
    border-bottom-right-radius: 8px;
}

.mode-chip, .theme-chip, .qf-chip {
    background-color: #172136;
    background-image: none;
    color: #c3d0e2;
    border: 1px solid #2b3a57;
    min-height: 22px;
    padding: 4px 10px;
}
.mode-chip:hover, .theme-chip:hover, .qf-chip:hover { background-color: #1e2b45; }
.mode-chip:checked, .theme-chip:checked, .qf-chip:checked {
    background-color: #1f6feb;
    color: #ffffff;
    border-color: #388bfd;
}
.mode-chip:checked:hover, .theme-chip:checked:hover, .qf-chip:checked:hover {
    background-color: #388bfd;
}

.telemetry-bar {
    background-color: #0f1626;
    border-bottom: 1px solid #26334d;
    padding: 6px 12px;
}
.telemetry-label { color: #c3d0e2; font-size: 12px; font-weight: 600; }
.telemetry-icon { color: #7d8faa; }

.toolbar-box {
    background-color: #0e1524;
    border-bottom: 1px solid #1c2739;
    padding: 6px 10px;
}

entry {
    background-color: #121a2b;
    background-image: none;
    color: #e8eef8;
    border: 1px solid #2b3a57;
    border-radius: 8px;
    padding: 5px 9px;
    box-shadow: none;
}
entry:focus { border-color: #3b82f6; box-shadow: 0 0 0 2px rgba(59, 130, 246, 0.22); }
entry:disabled { background-color: #0e1524; color: #66758f; }
entry selection { background-color: #1f6feb; color: #ffffff; }
entry.search { border-radius: 8px; }

combobox button, combobox button.combo {
    background-color: #172136;
    background-image: none;
    color: #dbe5f3;
    border: 1px solid #2b3a57;
    border-radius: 8px;
    box-shadow: none;
}
combobox arrow { color: #93a3bc; }
combobox window.popup, combobox menu {
    background-color: #121a2b;
    border: 1px solid #26334d;
}

spinbutton {
    background-color: #121a2b;
    color: #e8eef8;
    border: 1px solid #2b3a57;
    border-radius: 8px;
}
spinbutton entry { border: none; box-shadow: none; }

treeview.view {
    background-color: #0b1020;
    color: #dbe5f3;
}
treeview.view:hover { background-color: #131c2f; }
treeview.view:selected, treeview.view:selected:focus {
    background-color: #1f6feb;
    color: #ffffff;
}
treeview.view:selected:backdrop { background-color: #2b4a78; color: #ffffff; }
treeview.view header button {
    background-color: #121a2b;
    background-image: none;
    color: #93a3bc;
    border: none;
    border-bottom: 1px solid #26334d;
    border-right: 1px solid #1c2739;
    border-radius: 0px;
    padding: 5px 8px;
    font-weight: 700;
    font-size: 12px;
    box-shadow: none;
}
treeview.view header button:hover { background-color: #1a2438; }
treeview.view header button:active { background-color: #22304a; }

.inspector-card {
    background-color: #121a2b;
    border-top: 1px solid #26334d;
    padding: 8px 12px;
}
.inspector-title { color: #f1f5fb; font-weight: 700; }
.inspector-meta { color: #93a3bc; font-size: 12px; }

actionbar, actionbar > revealer > box {
    background-color: #121a2b;
    background-image: none;
    color: #e8eef8;
    border-top: 1px solid #26334d;
    padding: 4px 8px;
}

popover, popover.background {
    background-color: #121a2b;
    color: #e8eef8;
    border: 1px solid #26334d;
    border-radius: 10px;
    box-shadow: 0 14px 32px rgba(0, 0, 0, 0.5);
}
popover.background > contents {
    background-color: #121a2b;
    border: 1px solid #26334d;
    border-radius: 10px;
}
menu, .menu {
    background-color: #121a2b;
    color: #e8eef8;
    border: 1px solid #26334d;
    border-radius: 10px;
    padding: 4px;
}
menuitem {
    color: #dbe5f3;
    padding: 5px 8px;
    border-radius: 6px;
}
menuitem:hover { background-color: #1f6feb; color: #ffffff; }
menuitem:disabled { color: #66758f; }
menu separator, popover separator, .menu separator { background-color: #26334d; min-height: 1px; }

modelbutton {
    color: #dbe5f3;
    padding: 6px 10px;
    border-radius: 7px;
    min-height: 24px;
}
modelbutton:hover { background-color: #1a2438; }
modelbutton:disabled { color: #66758f; }

tooltip, tooltip.background {
    background-color: #1c2739;
    color: #f1f5fb;
    border: 1px solid #33425e;
    border-radius: 7px;
    padding: 4px 8px;
}
tooltip label { color: #f1f5fb; font-size: 12px; }

button.destructive-action {
    background-color: #da3633;
    background-image: none;
    color: #ffffff;
    border-color: #f85149;
}
button.destructive-action:hover { background-color: #b62324; }
button.destructive-action:disabled { background-color: #3d1d20; color: #8b949e; border-color: #4c2326; }
button.suggested-action {
    background-color: #1f6feb;
    background-image: none;
    color: #ffffff;
    border-color: #388bfd;
}
button.suggested-action:hover { background-color: #388bfd; }

progressbar trough {
    background-color: #26334d;
    min-height: 7px;
    border-radius: 4px;
}
progressbar progress {
    background-color: #38bdf8;
    min-height: 7px;
    border-radius: 4px;
}
progressbar text { color: #93a3bc; font-size: 11px; }

notebook > header {
    background-color: #121a2b;
    border-color: #26334d;
}
notebook > header > tabs > tab {
    padding: 7px 14px;
    color: #93a3bc;
    border: none;
    border-radius: 8px 8px 0 0;
    font-weight: 600;
}
notebook > header > tabs > tab:hover { background-color: #1a2438; color: #e8eef8; }
notebook > header > tabs > tab:checked {
    background-color: #0b1020;
    color: #f1f5fb;
    border-bottom: 2px solid #3b82f6;
}
notebook stack, notebook {
    background-color: #0b1020;
    color: #e8eef8;
}

check, radio { min-width: 16px; min-height: 16px; }
check:checked, radio:checked {
    background-color: #1f6feb;
    border-color: #388bfd;
    color: #ffffff;
}
switch {
    border-radius: 999px;
    background-color: #26334d;
    border: 1px solid #33425e;
}
switch:checked { background-color: #1f6feb; border-color: #388bfd; }
switch slider {
    border-radius: 999px;
    background-color: #e8eef8;
    border: 1px solid #33425e;
}

separator { background-color: #26334d; min-width: 1px; min-height: 1px; }
scale trough { background-color: #26334d; border-radius: 4px; }
scale highlight { background-color: #3b82f6; border-radius: 4px; }
scale slider { background-color: #e8eef8; border: 1px solid #33425e; border-radius: 999px; }

.pill {
    border-radius: 999px;
    padding: 2px 9px;
    font-size: 11px;
    font-weight: 700;
    background-color: #1c2739;
    color: #c3d0e2;
}
.dim-label { color: #93a3bc; }
.mono { font-family: monospace; font-size: 11px; }
.section-title { font-weight: 700; font-size: 12px; color: #93a3bc; }

.feature-row { padding: 8px 4px; border-bottom: 1px solid #1c2739; }
.feature-title { font-weight: 700; color: #f1f5fb; font-size: 13px; }
.feature-desc { color: #93a3bc; font-size: 12px; }
.feature-cat { font-weight: 800; color: #60a5fa; font-size: 11px; }
.history-row { padding: 6px 4px; border-bottom: 1px solid #1c2739; color: #93a3bc; }

/* Invisible scrollbars: keep scrolling, lose the chrome. */
scrollbar {
    background-color: transparent;
    border: none;
    opacity: 0;
    min-width: 0px;
    min-height: 0px;
}
scrollbar.vertical { min-width: 0px; }
scrollbar.horizontal { min-height: 0px; }
scrollbar trough { background-color: transparent; border: none; }
scrollbar slider {
    background-color: transparent;
    border: none;
    min-width: 0px;
    min-height: 0px;
    margin: 0;
}
scrollbar button { min-width: 0px; min-height: 0px; padding: 0; border: none; }

scrolledwindow undershoot, scrolledwindow overshoot { background-image: none; }
"""


def apply_gtk_animations(enabled: bool) -> None:
    """Best-effort global animation toggle for a silent interface."""
    gtk_settings = Gtk.Settings.get_default()
    if gtk_settings is None:
        return
    try:
        gtk_settings.set_property("gtk-enable-animations", enabled)
    except TypeError:
        pass


class DesktopIndex:
    """Maps app IDs and executable names to friendly display names and cached icons."""

    def __init__(self) -> None:
        self.by_id: Dict[str, Gio.AppInfo] = {}
        self.by_exec: Dict[str, Gio.AppInfo] = {}
        self.icon_theme = Gtk.IconTheme.get_default()
        self._pixbuf_cache: Dict[Tuple[str, int], Optional[GdkPixbuf.Pixbuf]] = {}

        for app in Gio.DesktopAppInfo.get_all():
            aid = app.get_id() or ""
            base_id = aid[:-8] if aid.endswith(".desktop") else aid
            if base_id:
                self.by_id[base_id.lower()] = app
            exe = app.get_executable()
            if exe:
                exe_base = os.path.basename(exe).lower()
                if exe_base and exe_base not in GENERIC_EXECUTABLES:
                    self.by_exec.setdefault(exe_base, app)

    def resolve(self, app_id: Optional[str], proc_name: str) -> Tuple[str, str]:
        app: Optional[Gio.AppInfo] = None
        if app_id:
            app = self.by_id.get(app_id.lower()) or self.by_exec.get(app_id.lower())
        if app is None:
            app = self.by_exec.get(proc_name.lower()) or self.by_id.get(proc_name.lower())

        display_name = app.get_display_name() if app else (app_id or proc_name)
        icon_name = "application-x-executable"

        if app and app.get_icon():
            cand = app.get_icon().to_string()
            if cand and self._icon_exists(cand):
                icon_name = cand

        if icon_name == "application-x-executable":
            for cand in (app_id, proc_name, proc_name.lower()):
                if cand and self._icon_exists(cand):
                    icon_name = cand
                    break

        if icon_name == "application-x-executable" and proc_name.lower() in INTERACTIVE_SHELLS:
            if self._icon_exists("utilities-terminal"):
                icon_name = "utilities-terminal"

        return display_name, icon_name

    def _icon_exists(self, icon_name: str) -> bool:
        if os.path.isabs(icon_name):
            return os.path.isfile(icon_name)
        return self.icon_theme.has_icon(icon_name)

    def get_pixbuf(self, icon_name: str, size: int = 20) -> Optional[GdkPixbuf.Pixbuf]:
        key = (icon_name, size)
        if key in self._pixbuf_cache:
            return self._pixbuf_cache[key]

        pixbuf: Optional[GdkPixbuf.Pixbuf] = None
        try:
            if os.path.isabs(icon_name) and os.path.isfile(icon_name):
                pixbuf = GdkPixbuf.Pixbuf.new_from_file_at_scale(icon_name, size, size, True)
            else:
                pixbuf = self.icon_theme.load_icon(icon_name, size, Gtk.IconLookupFlags.FORCE_SIZE)
        except Exception:
            try:
                pixbuf = self.icon_theme.load_icon("application-x-executable", size, Gtk.IconLookupFlags.FORCE_SIZE)
            except Exception:
                pixbuf = None

        self._pixbuf_cache[key] = pixbuf
        return pixbuf


class CpuSparkline(Gtk.DrawingArea):
    """Lightweight Cairo sparkline chart showing recent CPU usage."""

    def __init__(self) -> None:
        super().__init__()
        self.set_size_request(92, 22)
        self.history: Deque[float] = deque([0.0] * 36, maxlen=36)
        self.is_dark = True
        self.connect("draw", self._on_draw)

    def push(self, cpu_percent: float) -> None:
        self.history.append(max(0.0, min(100.0, cpu_percent)))
        self.queue_draw()

    def _on_draw(self, _widget: Gtk.Widget, cr: object) -> bool:
        alloc = self.get_allocation()
        w = max(1, alloc.width)
        h = max(1, alloc.height)

        bg = (0.11, 0.14, 0.20, 1.0) if self.is_dark else (0.98, 0.99, 1.0, 1.0)
        border = (0.20, 0.25, 0.33, 1.0) if self.is_dark else (0.80, 0.85, 0.91, 1.0)
        stroke = (0.22, 0.74, 0.97, 1.0) if self.is_dark else (0.15, 0.39, 0.92, 1.0)
        fill = (0.22, 0.74, 0.97, 0.22) if self.is_dark else (0.15, 0.39, 0.92, 0.16)

        cr.set_source_rgba(*bg)
        cr.rectangle(0, 0, w, h)
        cr.fill()

        pts = list(self.history)
        n = len(pts)
        if n >= 2:
            step_x = (w - 2) / (n - 1)
            cr.move_to(1, h - 1)
            for i, val in enumerate(pts):
                x = 1 + i * step_x
                y = (h - 2) - (val / 100.0) * (h - 4)
                cr.line_to(x, y)
            cr.line_to(w - 1, h - 1)
            cr.close_path()
            cr.set_source_rgba(*fill)
            cr.fill()

            cr.set_line_width(1.6)
            cr.set_source_rgba(*stroke)
            for i, val in enumerate(pts):
                x = 1 + i * step_x
                y = (h - 2) - (val / 100.0) * (h - 4)
                if i == 0:
                    cr.move_to(x, y)
                else:
                    cr.line_to(x, y)
            cr.stroke()

        cr.set_line_width(1.0)
        cr.set_source_rgba(*border)
        cr.rectangle(0.5, 0.5, w - 1, h - 1)
        cr.stroke()
        return False


class PortKillerWindow(Gtk.Window):
    COL_CHECKED = 0
    COL_KEY = 1
    COL_ICON = 2
    COL_LABEL_MARKUP = 3
    COL_NAME_SORT = 4
    COL_PORT_TEXT = 5
    COL_PORT_VAL = 6
    COL_PROTO = 7
    COL_ADDRESS = 8
    COL_PID = 9
    COL_USER = 10
    COL_SOCK_STATE = 11
    COL_CPU_TEXT = 12
    COL_CPU_VAL = 13
    COL_MEM_TEXT = 14
    COL_MEM_VAL = 15
    COL_UPTIME = 16
    COL_UPTIME_VAL = 17
    COL_CMD = 18

    RESP_SIGTERM = 10
    RESP_SIGKILL = 20

    def __init__(
        self,
        start_view: Optional[str] = None,
        start_theme: Optional[str] = None,
        start_proto: Optional[str] = None,
        start_port: Optional[str] = None,
        start_query: Optional[str] = None,
        enable_tray: bool = False,
    ) -> None:
        super().__init__(title="Port Killer")
        self.set_default_size(1180, 680)
        self.set_size_request(340, 380)
        self.set_position(Gtk.WindowPosition.CENTER)

        self.settings = load_settings()

        def _as_bool(key: str, default: bool) -> bool:
            value = self.settings.get(key, default)
            if isinstance(value, bool):
                return value
            if isinstance(value, str):
                return value.strip().lower() in ("1", "true", "yes", "on")
            return bool(value)

        def _as_int(key: str, default: int, allowed: Tuple[int, ...]) -> int:
            try:
                value = int(self.settings.get(key, default))  # type: ignore[arg-type]
            except (TypeError, ValueError):
                return default
            return value if value in allowed else default

        if start_view in ("ports", "apps", "all"):
            self.view_mode = start_view
        else:
            self.view_mode = str(self.settings.get("view", "ports"))
            if self.view_mode not in ("ports", "apps", "all"):
                self.view_mode = "ports"

        if start_theme in ("light", "dark", "system"):
            self.theme_mode = start_theme
        else:
            self.theme_mode = str(self.settings.get("theme", "system"))
            if self.theme_mode not in ("light", "dark", "system"):
                self.theme_mode = "system"

        self.refresh_sec = _as_int("refresh_sec", 3, (0, 1, 2, 3, 5))
        self._restore_refresh_sec = self.refresh_sec or 3

        self.show_inspector = _as_bool("inspector", False)
        self.show_telemetry = _as_bool("telemetry", True)
        self.notify_kill = _as_bool("notify_kill", True)
        self.notify_new = _as_bool("notify_new", False)
        self.highlight_new = _as_bool("highlight_new", True)
        self.animations = _as_bool("animations", False)
        self.show_icons = _as_bool("show_icons", True)
        self.throttle_unfocused = _as_bool("throttle_unfocused", True)
        self.survivor_check = _as_bool("survivor_check", True)

        raw_columns = self.settings.get("columns", {})
        self.columns_pref: Dict[str, bool] = {}
        if isinstance(raw_columns, dict):
            for cid, visible in raw_columns.items():
                if isinstance(cid, str) and isinstance(visible, bool):
                    self.columns_pref[cid] = visible

        apply_gtk_animations(self.animations)

        self.quick_filter = "all"
        self.dialog_open = False
        self.new_keys: Set[str] = set()
        self._last_view_for_new: Optional[str] = None
        self._closing = False
        self._updating_header_cb = False
        self._updating_theme_btns = False
        self._updating_settings_widgets = False
        self._timer_id: Optional[int] = None
        self._css_provider: Optional[Gtk.CssProvider] = None
        self._compact_level = -1
        self._skip_ticks = 0
        self.history: List[Dict[str, object]] = []

        self.desktop_index = DesktopIndex()
        self.scanner = PortScanner(self.desktop_index)
        self.last_sockets: List[SocketInfo] = []
        self.last_procs: List[ProcessInfo] = []
        self.procs_by_pid: Dict[int, ProcessInfo] = {}
        self.rows_by_key: Dict[str, PortRow] = {}
        self.row_iters: Dict[str, Gtk.TreeIter] = {}
        self.checked_keys: Set[str] = set()

        logo_set = False
        script_path = os.environ.get("PORT_KILLER_SCRIPT_PATH", "")
        script_dir = os.path.dirname(script_path) if script_path else ""
        for logo_cand in (
            os.path.join(script_dir, "packaging", "io.github.ahmedbakr78.PortKiller.png") if script_dir else "",
            os.path.join(script_dir, "docs", "assets", "logo.png") if script_dir else "",
            os.path.join(os.environ.get("APPDIR", ""), "io.github.ahmedbakr78.PortKiller.png") if os.environ.get("APPDIR") else "",
            os.path.join(script_dir, "..", "share", "icons", "hicolor", "512x512", "apps", "io.github.ahmedbakr78.PortKiller.png") if script_dir else "",
            os.path.join(os.path.expanduser("~"), ".local", "share", "icons", "hicolor", "512x512", "apps", "io.github.ahmedbakr78.PortKiller.png"),
            "/usr/share/icons/hicolor/512x512/apps/io.github.ahmedbakr78.PortKiller.png",
        ):
            if logo_cand and os.path.isfile(logo_cand):
                try:
                    self.set_icon_from_file(logo_cand)
                    logo_set = True
                    break
                except Exception:
                    pass
        if not logo_set:
            for win_icon in ("io.github.ahmedbakr78.PortKiller", "network-server", "network-wired", "utilities-system-monitor", "system-run"):
                if self.desktop_index.icon_theme.has_icon(win_icon):
                    self.set_icon_name(win_icon)
                    break

        if HAS_NOTIFY:
            try:
                Notify.init("Linux Port Killer")
            except Exception:
                pass

        self.connect("destroy", self._on_destroy)
        self._build_ui()
        self.apply_theme(self.theme_mode, persist=False)

        if start_query:
            self.search_entry.set_text(start_query)
        elif start_port:
            self.search_entry.set_text(start_port)
        if start_proto in ("tcp", "udp"):
            qf_btn = self.qf_buttons.get(start_proto)
            if qf_btn is not None:
                qf_btn.set_active(True)

        self.refresh_tasks()
        self._restart_timer()

        self.tray_indicator = None
        if enable_tray and HAS_TRAY:
            self._init_tray()

    def _on_destroy(self, *_args: object) -> None:
        self._closing = True
        if self._timer_id is not None:
            GLib.source_remove(self._timer_id)
            self._timer_id = None

    def _persist_settings(self) -> None:
        self.settings.update({
            "theme": self.theme_mode,
            "view": self.view_mode,
            "refresh_sec": self.refresh_sec,
            "inspector": self.show_inspector,
            "telemetry": self.show_telemetry,
            "notify_kill": self.notify_kill,
            "notify_new": self.notify_new,
            "highlight_new": self.highlight_new,
            "animations": self.animations,
            "show_icons": self.show_icons,
            "throttle_unfocused": self.throttle_unfocused,
            "survivor_check": self.survivor_check,
            "columns": dict(self.columns_pref),
        })
        save_settings(self.settings)

    def _init_tray(self) -> None:
        try:
            ind = AppIndicator3.Indicator.new(
                "linux-port-killer",
                "network-server",
                AppIndicator3.IndicatorCategory.APPLICATION_STATUS,
            )
            ind.set_status(AppIndicator3.IndicatorStatus.ACTIVE)
            menu = Gtk.Menu()

            item_show = Gtk.MenuItem(label="Show / Hide Port Killer")
            item_show.connect("activate", lambda *_: self.set_visible(not self.get_visible()))
            menu.append(item_show)

            item_ref = Gtk.MenuItem(label="Refresh Now")
            item_ref.connect("activate", lambda *_: self.refresh_tasks())
            menu.append(item_ref)

            menu.append(Gtk.SeparatorMenuItem())
            item_quit = Gtk.MenuItem(label="Quit")
            item_quit.connect("activate", lambda *_: self.close())
            menu.append(item_quit)

            menu.show_all()
            ind.set_menu(menu)
            self.tray_indicator = ind
        except Exception:
            self.tray_indicator = None

    def apply_theme(self, mode: str, persist: bool = True) -> None:
        if mode == "white":
            mode = "light"
        if mode not in ("light", "dark", "system"):
            mode = "system"
        self.theme_mode = mode

        screen = Gdk.Screen.get_default()
        if self._css_provider is not None and screen is not None:
            Gtk.StyleContext.remove_provider_for_screen(screen, self._css_provider)
            self._css_provider = None

        gtk_settings = Gtk.Settings.get_default()
        if mode == "light":
            if gtk_settings:
                gtk_settings.set_property("gtk-application-prefer-dark-theme", False)
            css_bytes = LIGHT_CSS
            is_dark_spark = False
        elif mode == "dark":
            if gtk_settings:
                gtk_settings.set_property("gtk-application-prefer-dark-theme", True)
            css_bytes = DARK_CSS
            is_dark_spark = True
        else:
            if gtk_settings:
                gtk_settings.reset_property("gtk-application-prefer-dark-theme")
            css_bytes = None
            theme_name = (gtk_settings.get_property("gtk-theme-name") or "").lower() if gtk_settings else ""
            prefers_dark = bool(gtk_settings.get_property("gtk-application-prefer-dark-theme")) if gtk_settings else False
            is_dark_spark = "dark" in theme_name or prefers_dark

        if css_bytes and screen is not None:
            provider = Gtk.CssProvider()
            provider.load_from_data(css_bytes)
            Gtk.StyleContext.add_provider_for_screen(
                screen,
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_USER,
            )
            self._css_provider = provider

        self._updating_theme_btns = True
        try:
            target_btn = {
                "light": self.btn_theme_light,
                "dark": self.btn_theme_dark,
                "system": self.btn_theme_system,
            }[mode]
            if not target_btn.get_active():
                target_btn.set_active(True)
        finally:
            self._updating_theme_btns = False

        self.sparkline.is_dark = is_dark_spark
        self.sparkline.queue_draw()

        if persist:
            self._persist_settings()

    def _on_theme_btn_toggled(self, btn: Gtk.RadioButton, mode: str) -> None:
        if self._updating_theme_btns or not btn.get_active():
            return
        self.apply_theme(mode)

    def _cycle_theme(self, *_args: object) -> None:
        order = ("light", "dark", "system")
        next_mode = order[(order.index(self.theme_mode) + 1) % len(order)]
        self.apply_theme(next_mode)

    @staticmethod
    def _make_icon_button(icon_name: str, label: str, tooltip: str = "") -> Gtk.Button:
        btn = Gtk.Button()
        box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
        img = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.BUTTON)
        lbl = Gtk.Label(label=label)
        box.pack_start(img, False, False, 0)
        box.pack_start(lbl, False, False, 0)
        btn.add(box)
        btn._btn_icon = img
        btn._btn_label = lbl
        if tooltip:
            btn.set_tooltip_text(tooltip)
        return btn

    @staticmethod
    def _make_icon_radio(
        group: Optional[Gtk.RadioButton],
        icon_name: str,
        label: str,
        tooltip: str,
        css_class: str = "",
    ) -> Gtk.RadioButton:
        btn = Gtk.RadioButton.new_from_widget(group)
        btn.set_mode(False)
        box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        img = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.BUTTON)
        lbl = Gtk.Label(label=label)
        box.pack_start(img, False, False, 0)
        box.pack_start(lbl, False, False, 0)
        btn.add(box)
        btn._btn_icon = img
        btn._btn_label = lbl
        if css_class:
            btn.get_style_context().add_class(css_class)
        btn.set_tooltip_text(tooltip)
        return btn

    @staticmethod
    def is_system_installed() -> bool:
        return os.path.isfile("/usr/share/applications/io.github.ahmedbakr78.PortKiller.desktop")

    @staticmethod
    def is_user_installed() -> bool:
        user_desktop = os.path.join(
            os.path.expanduser("~"),
            ".local",
            "share",
            "applications",
            "io.github.ahmedbakr78.PortKiller.desktop",
        )
        return os.path.isfile(user_desktop)

    @classmethod
    def is_app_installed(cls) -> bool:
        return cls.is_system_installed() or cls.is_user_installed()

    def _refresh_install_ui(self) -> None:
        sys_inst = self.is_system_installed()
        user_inst = self.is_user_installed()
        installed = sys_inst or user_inst
        if hasattr(self, "install_btn"):
            self.install_btn.set_visible(not installed and getattr(self, "_compact_level", 0) == 0)
        if hasattr(self, "menu_install_btn"):
            if sys_inst:
                self.menu_install_btn.set_property("text", "Installed (System Package)")
                self.menu_install_btn.set_sensitive(False)
            elif user_inst:
                self.menu_install_btn.set_property("text", "Uninstall from App Menu...")
                self.menu_install_btn.set_sensitive(True)
            else:
                self.menu_install_btn.set_property("text", "Install to App Menu...")
                self.menu_install_btn.set_sensitive(True)

    def install_or_uninstall_interactive(self) -> None:
        installed = self.is_app_installed()
        action_flag = "--uninstall" if installed else "--install"
        title = "Uninstall Linux Port Killer?" if installed else "Install Linux Port Killer?"
        body = (
            "Remove ~/.local/bin/port-killer and the desktop application menu entry?"
            if installed
            else "Install Linux Port Killer to ~/.local/bin/port-killer and add it to your desktop application menu?"
        )
        confirm_lbl = "Uninstall" if installed else "Install App"

        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text=title,
        )
        dialog.format_secondary_text(body)
        cancel_btn = dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        ok_btn = dialog.add_button(confirm_lbl, Gtk.ResponseType.ACCEPT)
        if not installed:
            ok_btn.get_style_context().add_class("suggested-action")
        dialog.set_default_response(Gtk.ResponseType.ACCEPT)
        cancel_btn.grab_focus()

        if self._run_modal_dialog(dialog) != Gtk.ResponseType.ACCEPT:
            return

        script_path = os.environ.get("PORT_KILLER_SCRIPT_PATH") or os.environ.get("APPIMAGE")
        if not script_path or not os.path.exists(script_path):
            self._show_error("Install Failed", "Could not locate installer source path.")
            return

        res = subprocess.run([script_path, action_flag], capture_output=True, text=True)
        if res.returncode != 0:
            self._show_error("Operation Failed", res.stderr or res.stdout or "Unknown error")
            return

        self._refresh_install_ui()
        msg = "Uninstalled from application menu" if installed else "Installed to ~/.local/bin/port-killer and App Menu"
        self.status_label.set_text(msg)
        self._notify("Linux Port Killer", msg)

    def _build_ui(self) -> None:
        self.header = Gtk.HeaderBar(title="Port Killer")
        self.header.set_show_close_button(True)
        self.set_titlebar(self.header)

        mode_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        mode_box.get_style_context().add_class("linked")
        self.mode_box = mode_box

        self.btn_ports = self._make_icon_radio(
            None, "network-server-symbolic", "Ports", "Grouped listening endpoints", "mode-chip"
        )
        self.btn_apps = self._make_icon_radio(
            self.btn_ports, "applications-system-symbolic", "Apps",
            "Listening ports grouped by owning app", "mode-chip",
        )
        self.btn_all = self._make_icon_radio(
            self.btn_ports, "network-transmit-receive-symbolic", "All",
            "Every socket, including established connections", "mode-chip",
        )

        {"ports": self.btn_ports, "apps": self.btn_apps, "all": self.btn_all}[self.view_mode].set_active(True)
        self.btn_ports.connect("toggled", self._on_mode_toggled)
        self.btn_apps.connect("toggled", self._on_mode_toggled)
        self.btn_all.connect("toggled", self._on_mode_toggled)

        for b in (self.btn_ports, self.btn_apps, self.btn_all):
            mode_box.pack_start(b, False, False, 0)
        self.header.pack_start(mode_box)

        menu_btn = Gtk.MenuButton()
        menu_btn.set_image(Gtk.Image.new_from_icon_name("open-menu-symbolic", Gtk.IconSize.BUTTON))
        menu_btn.set_tooltip_text("Tools, Export & Install")
        menu_btn.set_popover(self._build_tools_popover())
        self.header.pack_end(menu_btn)

        self.settings_btn = Gtk.Button.new_from_icon_name("preferences-system-symbolic", Gtk.IconSize.BUTTON)
        self.settings_btn.set_tooltip_text("Settings (Ctrl+,)")
        self.settings_btn.connect("clicked", lambda *_: self.open_settings_dialog())
        self.header.pack_end(self.settings_btn)

        refresh_btn = Gtk.Button.new_from_icon_name("view-refresh-symbolic", Gtk.IconSize.BUTTON)
        refresh_btn.set_tooltip_text("Refresh now (F5)")
        refresh_btn.connect("clicked", lambda *_: self.refresh_tasks())
        self.header.pack_end(refresh_btn)

        self.speed_combo = Gtk.ComboBoxText()
        for sec, label in ((1, "1s"), (2, "2s"), (3, "3s"), (5, "5s"), (0, "Paused")):
            self.speed_combo.append(str(sec), label)
        self.speed_combo.set_active_id(str(self.refresh_sec))
        self.speed_combo.set_tooltip_text("Auto-refresh interval")
        self.speed_combo.connect("changed", self._on_speed_changed)
        self.header.pack_end(self.speed_combo)

        self.install_btn = self._make_icon_button(
            "system-software-install-symbolic",
            "Install",
            "Install Linux Port Killer to your application menu",
        )
        self.install_btn.get_style_context().add_class("suggested-action")
        self.install_btn.connect("clicked", lambda *_: self.install_or_uninstall_interactive())
        self.header.pack_end(self.install_btn)

        theme_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        theme_box.get_style_context().add_class("linked")
        self.theme_box = theme_box
        self.btn_theme_light = self._make_icon_radio(
            None, "weather-clear-symbolic", "White", "White (Light) Theme (Ctrl+T)", "theme-chip"
        )
        self.btn_theme_dark = self._make_icon_radio(
            self.btn_theme_light, "weather-clear-night-symbolic", "Dark", "Dark Theme (Ctrl+T)", "theme-chip"
        )
        self.btn_theme_system = self._make_icon_radio(
            self.btn_theme_light, "preferences-system-symbolic", "Auto",
            "Follow System Theme (Ctrl+T)", "theme-chip",
        )
        self.btn_theme_light.connect("toggled", self._on_theme_btn_toggled, "light")
        self.btn_theme_dark.connect("toggled", self._on_theme_btn_toggled, "dark")
        self.btn_theme_system.connect("toggled", self._on_theme_btn_toggled, "system")
        for b in (self.btn_theme_light, self.btn_theme_dark, self.btn_theme_system):
            theme_box.pack_start(b, False, False, 0)
        self.header.pack_end(theme_box)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.add(vbox)

        # Live telemetry strip
        self.telemetry_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=14)
        self.telemetry_box.get_style_context().add_class("telemetry-bar")

        self.sparkline = CpuSparkline()
        self.telemetry_box.pack_start(self.sparkline, False, False, 0)

        def tel_item(icon_name: str, label: Gtk.Label) -> Gtk.Box:
            item = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
            img = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.MENU)
            img.get_style_context().add_class("telemetry-icon")
            label.get_style_context().add_class("telemetry-label")
            item.pack_start(img, False, False, 0)
            item.pack_start(label, False, False, 0)
            return item

        self.cpu_tel_label = Gtk.Label(label="CPU: 0.0%")
        self.cpu_tel_box = tel_item("utilities-system-monitor-symbolic", self.cpu_tel_label)
        self.telemetry_box.pack_start(self.cpu_tel_box, False, False, 0)

        self.ram_progress = Gtk.ProgressBar()
        self.ram_progress.set_size_request(110, -1)
        self.ram_progress.set_valign(Gtk.Align.CENTER)
        self.telemetry_box.pack_start(self.ram_progress, False, False, 0)

        self.ram_tel_label = Gtk.Label(label="RAM: -")
        self.ram_tel_box = tel_item("media-flash-symbolic", self.ram_tel_label)
        self.telemetry_box.pack_start(self.ram_tel_box, False, False, 0)

        self.swap_tel_label = Gtk.Label(label="Swap: -")
        self.swap_tel_box = tel_item("drive-harddisk-symbolic", self.swap_tel_label)
        self.telemetry_box.pack_start(self.swap_tel_box, False, False, 0)

        self.ports_tel_label = Gtk.Label(label="Ports: -")
        self.ports_tel_box = tel_item("network-server-symbolic", self.ports_tel_label)
        self.telemetry_box.pack_start(self.ports_tel_box, False, False, 0)

        self.load_tel_label = Gtk.Label(label="Load: -")
        self.load_tel_box = tel_item("system-run-symbolic", self.load_tel_label)
        self.telemetry_box.pack_end(self.load_tel_box, False, False, 0)

        self.tel_items = {
            "cpu": self.cpu_tel_box,
            "ram": self.ram_tel_box,
            "swap": self.swap_tel_box,
            "ports": self.ports_tel_box,
            "load": self.load_tel_box,
        }

        vbox.pack_start(self.telemetry_box, False, False, 0)

        # Search + quick filter toolbar
        toolbar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        toolbar.get_style_context().add_class("toolbar-box")
        toolbar.set_border_width(8)

        self.search_entry = Gtk.SearchEntry()
        self.search_entry.set_placeholder_text("Search by port, process, PID, user, address, or command (Ctrl+F)...")
        self.search_entry.set_tooltip_text(
            "Advanced query syntax: port:8080  port:3000-4000  port:>1024  pid:123  user:ahmed  "
            "proto:tcp  state:LISTEN  svc:http  addr:127.0.0.1  cmd:node  mem:>100M  cpu:>5"
        )
        self.search_entry.connect("changed", self._on_filter_changed)
        toolbar.pack_start(self.search_entry, True, True, 0)

        qf_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        qf_box.get_style_context().add_class("linked")
        self.qf_box = qf_box
        self.qf_buttons: Dict[str, Gtk.RadioButton] = {}
        first_qf: Optional[Gtk.RadioButton] = None
        for qkey, qlabel, qicon, qtip in (
            ("all", "All", "view-list-symbolic", "Show all ports and sockets"),
            ("mine", "Mine", "avatar-default-symbolic", "Show only ports owned by your processes"),
            ("tcp", "TCP", "network-wired-symbolic", "Show only TCP sockets"),
            ("udp", "UDP", "network-workgroup-symbolic", "Show only UDP sockets"),
            ("ipv6", "IPv6", "network-server-symbolic", "Show only IPv6 sockets"),
            ("est", "Established", "emblem-ok-symbolic", "Show only established connections (All view)"),
        ):
            btn = self._make_icon_radio(first_qf, qicon, qlabel, qtip, "qf-chip")
            if first_qf is None:
                first_qf = btn
            btn.connect("toggled", self._on_quick_filter_toggled, qkey)
            qf_box.pack_start(btn, False, False, 0)
            self.qf_buttons[qkey] = btn
        toolbar.pack_start(qf_box, False, False, 0)

        vbox.pack_start(toolbar, False, False, 0)

        # Unified TreeStore -> TreeModelFilter -> TreeModelSort
        self.store = Gtk.TreeStore(
            bool,              # COL_CHECKED
            str,               # COL_KEY
            GdkPixbuf.Pixbuf,  # COL_ICON
            str,               # COL_LABEL_MARKUP
            str,               # COL_NAME_SORT
            str,               # COL_PORT_TEXT
            int,               # COL_PORT_VAL
            str,               # COL_PROTO
            str,               # COL_ADDRESS
            int,               # COL_PID
            str,               # COL_USER
            str,               # COL_SOCK_STATE
            str,               # COL_CPU_TEXT
            float,             # COL_CPU_VAL
            str,               # COL_MEM_TEXT
            int,               # COL_MEM_VAL
            str,               # COL_UPTIME
            float,             # COL_UPTIME_VAL
            str,               # COL_CMD
        )
        self.filter_model = self.store.filter_new()
        self.filter_model.set_visible_func(self._filter_visible_func)
        self.sort_model = Gtk.TreeModelSort(model=self.filter_model)
        self.sort_model.set_sort_column_id(self.COL_PORT_VAL, Gtk.SortType.ASCENDING)

        self.tree = Gtk.TreeView(model=self.sort_model)
        self.tree.set_headers_visible(True)
        self.tree.set_enable_search(False)
        self.tree.set_has_tooltip(True)
        self.tree.connect("query-tooltip", self._on_query_tooltip)
        self.tree.connect("row-activated", self._on_row_activated)
        self.tree.connect("button-press-event", self._on_tree_button_press)

        selection = self.tree.get_selection()
        selection.set_mode(Gtk.SelectionMode.MULTIPLE)
        selection.connect("changed", self._on_selection_changed)

        toggle_renderer = Gtk.CellRendererToggle()
        toggle_renderer.set_property("activatable", True)
        toggle_renderer.connect("toggled", self._on_row_toggled)

        col_select = Gtk.TreeViewColumn()
        col_select.set_sizing(Gtk.TreeViewColumnSizing.FIXED)
        col_select.set_fixed_width(44)
        col_select.pack_start(toggle_renderer, True)
        col_select.add_attribute(toggle_renderer, "active", self.COL_CHECKED)
        self.select_all_cb = Gtk.CheckButton()
        self.select_all_cb.set_tooltip_text("Select / Deselect all visible ports (Ctrl+A)")
        self.select_all_cb.connect("toggled", self._on_select_all_cb_toggled)
        self.select_all_cb.show()
        col_select.set_widget(self.select_all_cb)
        col_select.set_clickable(True)
        col_select.connect("clicked", self._on_select_all_header_clicked)
        self.tree.append_column(col_select)

        col_task = Gtk.TreeViewColumn("Task / App")
        col_task.set_expand(True)
        col_task.set_resizable(True)
        col_task.set_min_width(210)
        col_task.set_sort_column_id(self.COL_NAME_SORT)
        pix_renderer = Gtk.CellRendererPixbuf()
        pix_renderer.set_padding(4, 2)
        col_task.pack_start(pix_renderer, False)
        col_task.add_attribute(pix_renderer, "pixbuf", self.COL_ICON)
        text_renderer = Gtk.CellRendererText()
        text_renderer.set_property("ellipsize", Pango.EllipsizeMode.END)
        col_task.pack_start(text_renderer, True)
        col_task.add_attribute(text_renderer, "markup", self.COL_LABEL_MARKUP)
        self.icon_renderer = pix_renderer
        self.tree.append_column(col_task)

        self.columns_by_id: Dict[str, Gtk.TreeViewColumn] = {"task": col_task}

        def add_column(cid: str, title: str, text_col: int, sort_col: int, **kwargs: object) -> Gtk.TreeViewColumn:
            col = self._make_text_column(title, text_col, sort_col, **kwargs)
            self.columns_by_id[cid] = col
            self.tree.append_column(col)
            return col

        add_column("port", "Port", self.COL_PORT_TEXT, self.COL_PORT_VAL, align=0.0, width=130)
        add_column("proto", "Proto", self.COL_PROTO, self.COL_PROTO, align=0.5, width=62)
        add_column("address", "Address", self.COL_ADDRESS, self.COL_ADDRESS, align=0.0, width=126)
        add_column("pid", "PID", self.COL_PID, self.COL_PID, align=1.0, width=72)
        add_column("user", "User", self.COL_USER, self.COL_USER, align=0.0, width=84)
        add_column("state", "State", self.COL_SOCK_STATE, self.COL_SOCK_STATE, align=0.5, width=92)
        add_column("cpu", "CPU", self.COL_CPU_TEXT, self.COL_CPU_VAL, align=1.0, width=66)
        add_column("memory", "Memory", self.COL_MEM_TEXT, self.COL_MEM_VAL, align=1.0, width=86)
        add_column("uptime", "Uptime", self.COL_UPTIME, self.COL_UPTIME_VAL, align=1.0, width=76)

        col_cmd = add_column(
            "command", "Command", self.COL_CMD, self.COL_CMD, align=0.0, width=220, ellipsize=True
        )
        col_cmd.set_expand(True)

        self.scrolled = Gtk.ScrolledWindow()
        self.scrolled.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        self.scrolled.set_overlay_scrolling(True)
        self.scrolled.set_kinetic_scrolling(True)
        self.scrolled.add(self.tree)
        vbox.pack_start(self.scrolled, True, True, 0)

        # Collapsible inspector drawer
        self.inspector_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.inspector_box.get_style_context().add_class("inspector-card")
        insp_top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.inspector_title = Gtk.Label(label="Port Inspector: Select a row to inspect details")
        self.inspector_title.get_style_context().add_class("inspector-title")
        self.inspector_title.set_xalign(0.0)
        self.inspector_title.set_ellipsize(Pango.EllipsizeMode.END)
        insp_top.pack_start(self.inspector_title, True, True, 0)

        self.test_port_btn = self._make_icon_button("network-transmit-receive-symbolic", "Test Port")
        self.test_port_btn.connect("clicked", lambda *_: self.test_connection_selected())
        self.web_port_btn = self._make_icon_button("web-browser-symbolic", "Open Browser")
        self.web_port_btn.set_tooltip_text("Open http://localhost:PORT in your default browser")
        self.web_port_btn.connect("clicked", lambda *_: self.open_selected_in_browser())
        self.copy_port_btn = self._make_icon_button("edit-copy-symbolic", "Copy Port")
        self.copy_port_btn.connect("clicked", lambda *_: self._copy_focused_field("port"))
        self.copy_pid_btn = self._make_icon_button("edit-copy-symbolic", "Copy PID")
        self.copy_pid_btn.connect("clicked", lambda *_: self._copy_focused_field("pid"))
        self.copy_cmd_btn = self._make_icon_button("edit-copy-symbolic", "Copy Cmd")
        self.copy_cmd_btn.connect("clicked", lambda *_: self._copy_focused_field("cmd"))
        self.open_dir_btn = self._make_icon_button("folder-open-symbolic", "Open Folder")
        self.open_dir_btn.connect("clicked", lambda *_: self._open_focused_folder())
        self.inspector_buttons = (
            self.test_port_btn, self.web_port_btn, self.copy_port_btn,
            self.copy_pid_btn, self.copy_cmd_btn, self.open_dir_btn,
        )
        for b in self.inspector_buttons:
            b.set_sensitive(False)
            insp_top.pack_end(b, False, False, 0)

        self.inspector_meta = Gtk.Label(label="")
        self.inspector_meta.get_style_context().add_class("inspector-meta")
        self.inspector_meta.set_xalign(0.0)
        self.inspector_meta.set_selectable(True)
        self.inspector_meta.set_line_wrap(True)

        self.inspector_box.pack_start(insp_top, False, False, 0)
        self.inspector_box.pack_start(self.inspector_meta, False, False, 0)
        vbox.pack_start(self.inspector_box, False, False, 0)

        # Bottom action bar
        action_bar = Gtk.ActionBar()

        sel_btns = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        sel_btns.get_style_context().add_class("linked")
        self.select_all_btn = self._make_icon_button(
            "edit-select-all-symbolic", "Select All", "Check all visible ports (Ctrl+A)"
        )
        self.select_all_btn.connect("clicked", lambda *_: self.set_all_visible_checked(True))

        self.clear_sel_btn = self._make_icon_button(
            "edit-clear-symbolic", "Clear", "Uncheck all ports"
        )
        self.clear_sel_btn.set_sensitive(False)
        self.clear_sel_btn.connect("clicked", lambda *_: self.set_all_visible_checked(False, clear_all=True))

        self.insp_toggle_btn = Gtk.ToggleButton()
        insp_toggle_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=5)
        insp_toggle_box.pack_start(
            Gtk.Image.new_from_icon_name("edit-find-symbolic", Gtk.IconSize.BUTTON), False, False, 0
        )
        insp_toggle_box.pack_start(Gtk.Label(label="Inspector"), False, False, 0)
        self.insp_toggle_btn.add(insp_toggle_box)
        self.insp_toggle_btn.set_active(self.show_inspector)
        self.insp_toggle_btn.set_tooltip_text("Toggle detailed Port Inspector drawer (Ctrl+I)")
        self.insp_toggle_btn.connect("toggled", self._on_inspector_toggled)

        sel_btns.pack_start(self.select_all_btn, False, False, 0)
        sel_btns.pack_start(self.clear_sel_btn, False, False, 0)
        action_bar.pack_start(sel_btns)
        action_bar.pack_start(self.insp_toggle_btn)

        self.status_label = Gtk.Label(label="Check boxes to select multiple ports, or click a row")
        self.status_label.set_ellipsize(Pango.EllipsizeMode.END)
        self.status_label.set_xalign(0.0)
        action_bar.pack_start(self.status_label)

        self.kill_btn = self._make_icon_button("process-stop-symbolic", "Kill Port...")
        self.kill_btn.get_style_context().add_class("destructive-action")
        self.kill_btn.set_sensitive(False)
        self.kill_btn.connect("clicked", lambda *_: self.confirm_and_kill_selected(tree_kill=False))

        self.kill_tree_btn = self._make_icon_button(
            "edit-delete-symbolic",
            "Kill Tree...",
            "Terminate selected process(es) and all descendant child processes",
        )
        self.kill_tree_btn.set_sensitive(False)
        self.kill_tree_btn.connect("clicked", lambda *_: self.confirm_and_kill_selected(tree_kill=True))

        self.pause_btn = self._make_icon_button(
            "media-playback-pause-symbolic",
            "Pause",
            "Pause (SIGSTOP) or Resume (SIGCONT) selected process(es)",
        )
        self.pause_btn.set_sensitive(False)
        self.pause_btn.connect("clicked", lambda *_: self.toggle_pause_selected())

        action_bar.pack_end(self.kill_btn)
        action_bar.pack_end(self.kill_tree_btn)
        action_bar.pack_end(self.pause_btn)

        vbox.pack_end(action_bar, False, False, 0)

        self.connect("key-press-event", self._on_key_press)
        self.connect("show", self._sync_optional_panels)
        self.connect("size-allocate", self._on_size_allocate)
        self._apply_column_visibility()

    def _sync_optional_panels(self, *_args: object) -> None:
        self.telemetry_box.set_visible(self.show_telemetry)
        self.inspector_box.set_visible(self.show_inspector)
        self._refresh_install_ui()
        self._apply_column_visibility()

    def _build_tools_popover(self) -> Gtk.Popover:
        pop = Gtk.Popover()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        box.set_border_width(8)

        def add_item(label: str, cb: object, icon: str = "") -> Gtk.ModelButton:
            btn = Gtk.ModelButton(text=label)
            if icon:
                try:
                    btn.set_property("icon", Gio.ThemedIcon.new(icon))
                except (TypeError, GLib.Error):
                    pass
            btn.connect("clicked", lambda *_: (pop.popdown(), cb()))
            box.pack_start(btn, False, False, 0)
            return btn

        def sep() -> None:
            box.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 4)

        add_item("Settings...", self.open_settings_dialog, "preferences-system-symbolic")
        add_item("Feature Explorer...", self.open_features_dialog, "help-about-symbolic")
        add_item("Keyboard Shortcuts...", self.open_shortcuts_dialog, "preferences-desktop-keyboard-symbolic")
        sep()
        add_item("Kill Port by Number...", self.open_kill_port_dialog, "process-stop-symbolic")
        add_item("Query Builder...", self.open_query_builder_dialog, "system-search-symbolic")
        add_item("Kill History...", self.open_history_dialog, "document-open-recent-symbolic")
        add_item("Kill All Visible Ports...", self.kill_all_visible, "edit-delete-symbolic")
        sep()
        add_item("White (Light) Theme", lambda: self.apply_theme("light"), "weather-clear-symbolic")
        add_item("Dark Theme", lambda: self.apply_theme("dark"), "weather-clear-night-symbolic")
        add_item("System Theme", lambda: self.apply_theme("system"), "preferences-system-symbolic")
        sep()
        add_item("Toggle Telemetry Bar", self._toggle_telemetry_bar, "utilities-system-monitor-symbolic")
        add_item(
            "Toggle Port Inspector",
            lambda: self.insp_toggle_btn.set_active(not self.show_inspector),
            "edit-find-symbolic",
        )
        sep()
        add_item("Export Visible Ports to CSV...", lambda: self.export_snapshot("csv"), "document-save-symbolic")
        add_item("Export Visible Ports to JSON...", lambda: self.export_snapshot("json"), "x-office-document-symbolic")
        add_item("Export Visible Ports to Markdown...", lambda: self.export_snapshot("md"), "text-x-generic-symbolic")
        add_item("Export Visible Ports to HTML...", lambda: self.export_snapshot("html"), "text-html-symbolic")
        add_item("Copy All Visible as JSON", self._copy_all_visible_json, "edit-copy-symbolic")
        sep()
        self.menu_install_btn = add_item(
            "Install to App Menu...", self.install_or_uninstall_interactive, "system-software-install-symbolic"
        )
        add_item("About Linux Port Killer", self.open_about_dialog, "help-about-symbolic")

        box.show_all()
        pop.add(box)
        return pop

    def _toggle_telemetry_bar(self) -> None:
        self.show_telemetry = not self.show_telemetry
        self.telemetry_box.set_visible(self.show_telemetry)
        self._persist_settings()

    def _on_inspector_toggled(self, btn: Gtk.ToggleButton) -> None:
        self.show_inspector = btn.get_active()
        self.inspector_box.set_visible(self.show_inspector)
        self._update_inspector()
        self._persist_settings()

    # ---------- Responsive layout ----------

    def _on_size_allocate(self, _widget: Gtk.Widget, alloc: object) -> None:
        width = int(getattr(alloc, "width", 1180))
        if width < 560:
            level = 3
        elif width < 720:
            level = 2
        elif width < 900:
            level = 1
        else:
            level = 0
        if level == self._compact_level:
            return
        self._compact_level = level
        self._apply_responsive_layout()

    def _apply_responsive_layout(self) -> None:
        level = max(0, self._compact_level)
        self._apply_column_visibility()

        for btn in (
            self.btn_ports, self.btn_apps, self.btn_all,
            self.btn_theme_light, self.btn_theme_dark, self.btn_theme_system,
        ):
            label = getattr(btn, "_btn_label", None)
            if label is not None:
                label.set_visible(level < 2)

        self.install_btn.set_visible(level == 0 and not self.is_app_installed())
        self.settings_btn.set_visible(level < 3)
        self.speed_combo.set_visible(level < 2)
        self.theme_box.set_visible(level < 3)
        self.qf_box.set_visible(level < 2)
        self.sparkline.set_visible(level < 1)
        self.ram_progress.set_visible(level < 2)
        self.ram_tel_box.set_visible(level < 3)
        self.swap_tel_box.set_visible(level < 1)
        self.load_tel_box.set_visible(level < 1)
        self.status_label.set_visible(level < 1)
        self.insp_toggle_btn.set_visible(level < 2)
        self.pause_btn.set_visible(level < 2)
        self.kill_tree_btn.set_visible(level < 2)

        if level >= 2:
            self.search_entry.set_placeholder_text("Search ports, apps, PIDs...")
        else:
            self.search_entry.set_placeholder_text(
                "Search by port, process, PID, user, address, or command (Ctrl+F)..."
            )

    def _column_pref(self, cid: str) -> bool:
        return self.columns_pref.get(cid, True)

    def _apply_column_visibility(self) -> None:
        if not hasattr(self, "columns_by_id"):
            return
        level = max(0, getattr(self, "_compact_level", 0))
        hidden_by_level: Dict[int, Set[str]] = {
            0: set(),
            1: {"user", "state", "uptime"},
            2: {"user", "state", "uptime", "address", "memory", "proto"},
            3: {"user", "state", "uptime", "address", "memory", "proto", "command", "cpu"},
        }
        hidden = hidden_by_level.get(level, set())
        for cid, col in self.columns_by_id.items():
            col.set_visible(self._column_pref(cid) and cid not in hidden)
        if hasattr(self, "icon_renderer"):
            self.icon_renderer.set_visible(self.show_icons)
        widths_compact = {
            "task": 120, "port": 90, "pid": 56, "proto": 52,
            "address": 90, "cpu": 56, "memory": 70,
        }
        widths_full = {
            "task": 210, "port": 130, "pid": 72, "proto": 62,
            "address": 126, "cpu": 66, "memory": 86,
        }
        for cid, min_width in (widths_compact if level >= 2 else widths_full).items():
            col = self.columns_by_id.get(cid)
            if col is not None:
                col.set_min_width(min_width)

    def _on_column_pref_toggled(self, cid: str, active: bool) -> None:
        self.columns_pref[cid] = active
        self._apply_column_visibility()
        self._persist_settings()

    # ---------- Settings hub ----------

    def open_settings_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Port Killer Settings", transient_for=self, modal=True)
        dialog.add_button("Close", Gtk.ResponseType.CLOSE)
        dialog.set_default_size(600, 560)
        notebook = Gtk.Notebook()
        notebook.set_border_width(10)
        dialog.get_content_area().add(notebook)

        def page(title: str) -> Gtk.Box:
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
            box.set_border_width(14)
            box.get_style_context().add_class("settings-page")
            scroll = Gtk.ScrolledWindow()
            scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
            scroll.add(box)
            notebook.append_page(scroll, Gtk.Label(label=title))
            return box

        def heading(parent: Gtk.Box, text: str) -> None:
            lbl = Gtk.Label(label=text, xalign=0)
            lbl.get_style_context().add_class("section-title")
            lbl.set_margin_top(6)
            parent.pack_start(lbl, False, False, 0)

        def switch_row(
            parent: Gtk.Box,
            title: str,
            subtitle: str,
            value: bool,
            on_toggle: object,
        ) -> Gtk.Switch:
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
            text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
            top = Gtk.Label(label=title, xalign=0)
            top.get_style_context().add_class("feature-title")
            desc = Gtk.Label(label=subtitle, xalign=0)
            desc.get_style_context().add_class("feature-desc")
            desc.set_line_wrap(True)
            text.pack_start(top, False, False, 0)
            text.pack_start(desc, False, False, 0)
            sw = Gtk.Switch()
            sw.set_active(value)
            sw.set_valign(Gtk.Align.CENTER)
            sw.connect("notify::active", lambda w, _p: on_toggle(w.get_active()))
            row.pack_start(text, True, True, 0)
            row.pack_end(sw, False, False, 0)
            parent.pack_start(row, False, False, 0)
            return sw

        # --- Appearance ---
        appear = page("Appearance")
        heading(appear, "THEME")
        theme_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        theme_row.get_style_context().add_class("linked")
        first_theme: Optional[Gtk.RadioButton] = None
        for mode, label, icon in (
            ("light", "White", "weather-clear-symbolic"),
            ("dark", "Dark", "weather-clear-night-symbolic"),
            ("system", "Auto", "preferences-system-symbolic"),
        ):
            rb = self._make_icon_radio(first_theme, icon, label, f"{label} theme", "theme-chip")
            if first_theme is None:
                first_theme = rb
            if self.theme_mode == mode:
                rb.set_active(True)
            rb.connect("toggled", self._on_theme_btn_toggled, mode)
            theme_row.pack_start(rb, False, False, 0)
        appear.pack_start(theme_row, False, False, 0)

        def set_animations(enabled: bool) -> None:
            self.animations = enabled
            apply_gtk_animations(enabled)
            self._persist_settings()

        switch_row(
            appear, "Interface animations", "Off means instant, silent redraws with no transitions.",
            self.animations, set_animations,
        )

        def set_icons(enabled: bool) -> None:
            self.show_icons = enabled
            self._apply_column_visibility()
            self._persist_settings()

        switch_row(appear, "Show process icons", "Display each app's icon in the task column.", self.show_icons, set_icons)

        # --- Refresh & scan ---
        refresh = page("Refresh & Scan")
        heading(refresh, "AUTO-REFRESH INTERVAL")
        speed = Gtk.ComboBoxText()
        for sec, label in ((1, "1 second"), (2, "2 seconds"), (3, "3 seconds"), (5, "5 seconds"), (0, "Paused")):
            speed.append(str(sec), label)
        speed.set_active_id(str(self.refresh_sec))
        refresh.pack_start(speed, False, False, 0)

        def on_speed(combo: Gtk.ComboBoxText) -> None:
            aid = combo.get_active_id()
            if aid is None:
                return
            self.refresh_sec = int(aid)
            self._restore_refresh_sec = self.refresh_sec or 3
            self.speed_combo.set_active_id(aid)
            self._persist_settings()
            self._restart_timer()

        speed.connect("changed", on_speed)

        def set_highlight(enabled: bool) -> None:
            self.highlight_new = enabled
            self._persist_settings()
            self.refresh_tasks()

        switch_row(
            refresh, "Highlight new ports", "Flag rows that appeared since the previous refresh with a [new] badge.",
            self.highlight_new, set_highlight,
        )

        def set_notify_new(enabled: bool) -> None:
            self.notify_new = enabled
            self._persist_settings()

        switch_row(
            refresh, "Notify about new ports", "Send a desktop notification when a new listening port appears.",
            self.notify_new, set_notify_new,
        )

        def set_throttle(enabled: bool) -> None:
            self.throttle_unfocused = enabled
            self._persist_settings()

        switch_row(
            refresh, "Throttle when unfocused", "Refresh every third tick while the window is in the background.",
            self.throttle_unfocused, set_throttle,
        )

        # --- Panels & columns ---
        panels = page("Panels & Columns")
        heading(panels, "PANELS")

        def set_telemetry(enabled: bool) -> None:
            self.show_telemetry = enabled
            self.telemetry_box.set_visible(enabled)
            self._persist_settings()

        switch_row(panels, "Telemetry bar", "CPU sparkline, RAM, swap, port count, and load.", self.show_telemetry, set_telemetry)

        def set_inspector(enabled: bool) -> None:
            self.insp_toggle_btn.set_active(enabled)

        switch_row(panels, "Port Inspector", "Detail drawer with endpoint, owner, and process metadata.", self.show_inspector, set_inspector)

        heading(panels, "TABLE COLUMNS")
        for cid, label in (
            ("port", "Port"), ("proto", "Protocol"), ("address", "Address"), ("pid", "PID"),
            ("user", "User"), ("state", "State"), ("cpu", "CPU"), ("memory", "Memory"),
            ("uptime", "Uptime"), ("command", "Command"),
        ):
            cb = Gtk.CheckButton(label=label)
            cb.set_active(self._column_pref(cid))
            cb.connect("toggled", lambda w, c=cid: self._on_column_pref_toggled(c, w.get_active()))
            panels.pack_start(cb, False, False, 0)

        # --- Behavior ---
        behavior = page("Behavior")
        heading(behavior, "KILLING")

        def set_notify_kill(enabled: bool) -> None:
            self.notify_kill = enabled
            self._persist_settings()

        switch_row(behavior, "Notifications after kill", "Show a desktop notification when signals are sent.",
                   self.notify_kill, set_notify_kill)

        def set_survivor(enabled: bool) -> None:
            self.survivor_check = enabled
            self._persist_settings()

        switch_row(behavior, "Check survivors after SIGTERM", "Offer Force Kill if processes survive the polite signal.",
                   self.survivor_check, set_survivor)

        heading(behavior, "MAINTENANCE")
        reset_btn = Gtk.Button(label="Reset all settings to defaults")
        reset_btn.connect("clicked", lambda *_: self._reset_settings())
        behavior.pack_start(reset_btn, False, False, 0)
        open_cfg = Gtk.Button(label="Open settings.json folder")
        open_cfg.connect("clicked", lambda *_: self._open_config_folder())
        behavior.pack_start(open_cfg, False, False, 0)

        dialog.show_all()
        self._run_modal_dialog(dialog)

    def _open_config_folder(self) -> None:
        if os.path.isdir(CONFIG_DIR):
            folder = CONFIG_DIR
        else:
            folder = os.path.dirname(CONFIG_DIR)
        try:
            subprocess.Popen(["xdg-open", folder], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.status_label.set_text(f"Opened {folder}")
        except Exception:
            self.status_label.set_text(f"Settings live in {CONFIG_DIR}")

    def _reset_settings(self) -> None:
        self.settings = dict(DEFAULT_SETTINGS)
        self.theme_mode = "system"
        self.apply_theme("system", persist=False)
        self.refresh_sec = 3
        self._restore_refresh_sec = 3
        self.speed_combo.set_active_id("3")
        self.show_telemetry = True
        self.telemetry_box.set_visible(True)
        self.show_inspector = False
        self.insp_toggle_btn.set_active(False)
        self.notify_kill = True
        self.notify_new = False
        self.highlight_new = True
        self.animations = False
        apply_gtk_animations(False)
        self.show_icons = True
        self.throttle_unfocused = True
        self.survivor_check = True
        self.columns_pref = {}
        self._persist_settings()
        self._apply_column_visibility()
        self._restart_timer()
        self.refresh_tasks()
        self.status_label.set_text("Settings reset to defaults")

    # ---------- Feature explorer ----------

    FEATURES: List[Tuple[str, str, str, str]] = [
        ("Views & Search", "network-server-symbolic", "Three focused views",
         "Ports groups listening endpoints, Apps groups by owning process, All lists every socket including established peers."),
        ("Views & Search", "system-search-symbolic", "Advanced query syntax",
         "Search with port:8080, port:3000-4000, port:>1024, pid:123, user:ahmed, proto:tcp, state:LISTEN, svc:http, addr:127.0.0.1, cmd:node, mem:>100M, cpu:>5."),
        ("Views & Search", "view-list-symbolic", "Quick filter chips",
         "Stack All, Mine, TCP, UDP, IPv6, and Established filters on top of the live search."),
        ("Views & Search", "system-search-symbolic", "Visual query builder",
         "Compose port, pid, user, proto, state, svc, addr, cmd, mem, and cpu filters with operators and apply them to the search box."),
        ("Views & Search", "edit-find-symbolic", "Live filtering",
         "Rows filter instantly while you type. No Apply button, no modal search."),
        ("Views & Search", "network-wired-symbolic", "IPv4 and IPv6 aware",
         "TCP, TCP6, UDP, and UDP6 sockets are parsed directly from /proc/net with correct address decoding."),

        ("Safety & Control", "security-high-symbolic", "Confirm before killing",
         "Every kill opens a confirmation with Cancel focused by default. Nothing is signaled without a choice."),
        ("Safety & Control", "dialog-warning-symbolic", "Critical process warnings",
         "Desktop and session processes get a [system] badge plus an explicit warning, and ancestors of the app are flagged."),
        ("Safety & Control", "network-server-symbolic", "SSH port 22 warning",
         "Killing an SSH listener is called out because it may end remote login sessions."),
        ("Safety & Control", "process-stop-symbolic", "Two-stage kill",
         "SIGTERM first, then a 1.3s survivor check that offers SIGKILL for anything still alive. Zombies count as dead."),
        ("Safety & Control", "media-playback-pause-symbolic", "Pause and resume",
         "SIGSTOP freezes a runaway process without losing its state; SIGCONT brings it back."),
        ("Safety & Control", "utilities-system-monitor-symbolic", "Renice presets",
         "High (-5), Normal (0), Low (+10), and Idle (+19) priority adjustments for your own processes."),
        ("Safety & Control", "edit-delete-symbolic", "Kill process tree",
         "Terminate a process plus every recursive descendant, with a preview count before you confirm."),

        ("Inspect & Export", "edit-find-symbolic", "Port Inspector",
         "Endpoint, service, state, owner, PPID, PGID, nice, threads, uptime, executable, command, and cgroup scope."),
        ("Inspect & Export", "network-transmit-receive-symbolic", "TCP connection tester",
         "Probe a TCP port with a short timeout and see handshake latency in milliseconds or the exact refusal reason."),
        ("Inspect & Export", "web-browser-symbolic", "Open in browser",
         "Jump straight to http://localhost:PORT (or https for TLS services) from the inspector or context menu."),
        ("Inspect & Export", "document-save-symbolic", "Four export formats",
         "Snapshot exactly what is visible to CSV, JSON, Markdown, or a self-contained styled HTML report."),
        ("Inspect & Export", "edit-copy-symbolic", "Copy anything",
         "Copy port, endpoint, PID, command, selected rows as TSV, selected rows as JSON, or all visible rows as JSON."),
        ("Inspect & Export", "document-open-recent-symbolic", "Kill history",
         "Every signal sent in this session is timestamped and listed with target names and PIDs."),
        ("Inspect & Export", "terminal-symbolic", "Headless CLI",
         "--list, --json, and --kill-port=PORT share the exact same /proc parser and query engine as the GUI."),

        ("Appearance & Comfort", "weather-clear-symbolic", "White theme",
         "A crisp paper-white palette with slate text, soft borders, and azure highlights."),
        ("Appearance & Comfort", "weather-clear-night-symbolic", "Dark theme",
         "An obsidian navy palette tuned for long sessions, with readable muted text and gentle contrast."),
        ("Appearance & Comfort", "preferences-system-symbolic", "System theme",
         "Follow the desktop's own GTK theme, and cycle White, Dark, and Auto with Ctrl+T."),
        ("Appearance & Comfort", "preferences-system-symbolic", "Silent refresh",
         "Rows update in place. Interface animations are off by default, so refreshes never flash or jump."),
        ("Appearance & Comfort", "video-display-symbolic", "Invisible scrollbars",
         "Scroll chrome is hidden in both themes while wheel, touchpad, and keyboard scrolling keep working."),
        ("Appearance & Comfort", "preferences-desktop-keyboard-symbolic", "Keyboard first",
         "Ctrl+F search, F5 refresh, F6 cycle views, Ctrl+P pause, Ctrl+I inspector, Ctrl+, settings, F1 features."),
        ("Appearance & Comfort", "phone-symbolic", "Responsive layout",
         "Columns, header controls, and action bar collapse automatically as the window gets narrow, down to 340px wide."),
        ("Appearance & Comfort", "input-mouse-symbolic", "Touch friendly",
         "Kinetic scrolling and overlay scrolling make the table usable on touchscreens and small tablets."),

        ("Power", "utilities-system-monitor-symbolic", "Live telemetry",
         "Cairo CPU sparkline, RAM bar, swap usage, listening port count, and 1-minute load average."),
        ("Power", "view-refresh-symbolic", "Adaptive refresh",
         "Choose 1s, 2s, 3s, 5s, or Paused. Unfocused windows can throttle to every third tick to save power."),
        ("Power", "applications-system-symbolic", "Process metadata cache",
         "Static metadata is cached per (PID, starttime), and only changed table cells are written on refresh."),
        ("Power", "system-software-install-symbolic", "Self installer",
         "Install or remove the app from ~/.local/bin and the desktop menu without root, from the header or menu."),
        ("Power", "folder-open-symbolic", "Open executable folder",
         "Jump to the binary's directory in your file manager from the inspector or context menu."),
        ("Power", "preferences-system-symbolic", "Settings hub",
         "Appearance, refresh, panels, columns, notifications, and behavior - all persisted in settings.json."),
    ]

    def open_features_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Feature Explorer", transient_for=self, modal=True)
        dialog.add_button("Close", Gtk.ResponseType.CLOSE)
        dialog.set_default_size(660, 620)
        area = dialog.get_content_area()
        search = Gtk.SearchEntry()
        search.set_placeholder_text("Filter features...")
        search.set_margin_start(10)
        search.set_margin_end(10)
        search.set_margin_top(10)
        area.pack_start(search, False, False, 0)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        list_box.set_border_width(10)
        scroll.add(list_box)
        area.pack_start(scroll, True, True, 0)

        feature_rows: List[Tuple[Gtk.Widget, str]] = []
        cat_headers: List[Gtk.Widget] = []
        last_cat = ""
        for cat, icon, title, desc in self.FEATURES:
            if cat != last_cat:
                cat_lbl = Gtk.Label(label=cat.upper(), xalign=0)
                cat_lbl.get_style_context().add_class("feature-cat")
                cat_lbl.set_margin_top(10)
                list_box.pack_start(cat_lbl, False, False, 0)
                cat_headers.append(cat_lbl)
                last_cat = cat
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
            row.get_style_context().add_class("feature-row")
            img = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.DND)
            img.set_valign(Gtk.Align.START)
            text = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
            title_lbl = Gtk.Label(label=title, xalign=0)
            title_lbl.get_style_context().add_class("feature-title")
            desc_lbl = Gtk.Label(label=desc, xalign=0)
            desc_lbl.get_style_context().add_class("feature-desc")
            desc_lbl.set_line_wrap(True)
            desc_lbl.set_max_width_chars(70)
            text.pack_start(title_lbl, False, False, 0)
            text.pack_start(desc_lbl, False, False, 0)
            row.pack_start(img, False, False, 0)
            row.pack_start(text, True, True, 0)
            list_box.pack_start(row, False, False, 0)
            feature_rows.append((row, f"{cat} {title} {desc}".lower()))

        def on_search(entry: Gtk.SearchEntry) -> None:
            query = entry.get_text().strip().lower()
            for header in cat_headers:
                header.set_visible(not query)
            for widget, haystack in feature_rows:
                widget.set_visible(not query or query in haystack)

        search.connect("search-changed", on_search)
        dialog.show_all()
        self._run_modal_dialog(dialog)

    # ---------- Shortcuts ----------

    SHORTCUTS: List[Tuple[str, str, str]] = [
        ("Ctrl+F", "Focus live search", "edit-find-symbolic"),
        ("Ctrl+T", "Cycle White / Dark / Auto theme", "weather-clear-symbolic"),
        ("Ctrl+I", "Toggle Port Inspector", "edit-find-symbolic"),
        ("Ctrl+A", "Select all visible rows", "edit-select-all-symbolic"),
        ("Space", "Toggle highlighted checkboxes", "object-select-symbolic"),
        ("Delete", "Open kill confirmation", "process-stop-symbolic"),
        ("F5 / Ctrl+R", "Refresh immediately", "view-refresh-symbolic"),
        ("F6", "Cycle Ports / Apps / All views", "network-server-symbolic"),
        ("Ctrl+P", "Pause / resume auto-refresh", "media-playback-pause-symbolic"),
        ("Ctrl+B", "Open selected port in browser", "web-browser-symbolic"),
        ("Ctrl+K", "Kill port by number", "process-stop-symbolic"),
        ("Ctrl+,", "Open Settings", "preferences-system-symbolic"),
        ("F1", "Open Feature Explorer", "help-about-symbolic"),
        ("Esc", "Clear search", "edit-clear-symbolic"),
        ("Enter", "Kill row / toggle checkbox", "go-next-symbolic"),
    ]

    def open_shortcuts_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Keyboard Shortcuts", transient_for=self, modal=True)
        dialog.add_button("Close", Gtk.ResponseType.CLOSE)
        dialog.set_default_size(520, 560)
        area = dialog.get_content_area()
        grid = Gtk.Grid()
        grid.set_row_spacing(6)
        grid.set_column_spacing(14)
        grid.set_border_width(14)
        for idx, (keys, action, icon) in enumerate(self.SHORTCUTS):
            img = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.BUTTON)
            key_lbl = Gtk.Label(xalign=0)
            key_lbl.set_markup(f"<b>{GLib.markup_escape_text(keys)}</b>")
            key_lbl.get_style_context().add_class("mono")
            act_lbl = Gtk.Label(label=action, xalign=0)
            act_lbl.set_hexpand(True)
            grid.attach(img, 0, idx, 1, 1)
            grid.attach(key_lbl, 1, idx, 1, 1)
            grid.attach(act_lbl, 2, idx, 1, 1)
        area.add(grid)
        dialog.show_all()
        self._run_modal_dialog(dialog)

    # ---------- About ----------

    def open_about_dialog(self) -> None:
        about = Gtk.AboutDialog()
        about.set_transient_for(self)
        about.set_modal(True)
        about.set_program_name("Linux Port Killer")
        about.set_version(APP_VERSION)
        about.set_comments("Fast GTK 3 port manager and safe process killer for Linux.")
        about.set_website("https://github.com/Ahmedbakr78/port-killer")
        about.set_website_label("Project on GitHub")
        about.set_license_type(Gtk.License.AGPL_3_0)
        about.set_authors(["Ahmed Bakr"])
        about.set_logo_icon_name("io.github.ahmedbakr78.PortKiller")
        about.run()
        about.destroy()

    # ---------- Kill port by number ----------

    def open_kill_port_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Kill Port by Number", transient_for=self, modal=True)
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        kill_btn = dialog.add_button("Find & Kill...", Gtk.ResponseType.ACCEPT)
        kill_btn.get_style_context().add_class("destructive-action")
        area = dialog.get_content_area()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_border_width(14)
        lbl = Gtk.Label(label="Enter a listening port number (1-65535):", xalign=0)
        spin = Gtk.SpinButton.new_with_range(1, 65535, 1)
        spin.set_value(8080)
        spin.set_activates_default(True)
        box.pack_start(lbl, False, False, 0)
        box.pack_start(spin, False, False, 0)
        area.add(box)
        dialog.set_default_response(Gtk.ResponseType.ACCEPT)
        dialog.show_all()
        self.dialog_open = True
        try:
            response = dialog.run()
            port = int(spin.get_value())
        finally:
            self.dialog_open = False
            dialog.destroy()
        if response != Gtk.ResponseType.ACCEPT:
            return
        matches = [r for r in self.rows_by_key.values() if port in (r.ports or (r.port,))]
        if matches:
            self.confirm_and_kill_selected(override_rows=matches)
        else:
            self.status_label.set_text(f"No visible process is listening on port {port}")

    # ---------- Query builder ----------

    QUERY_BUILDER_FIELDS: List[Tuple[str, str, str]] = [
        ("port", "Port", "number"),
        ("pid", "PID", "number"),
        ("cpu", "CPU %", "number"),
        ("mem", "Memory (KB)", "number"),
        ("user", "User", "text"),
        ("proto", "Protocol", "text"),
        ("state", "Socket state", "text"),
        ("svc", "Service", "text"),
        ("addr", "Address", "text"),
        ("cmd", "Command / name", "text"),
    ]

    def open_query_builder_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Query Builder", transient_for=self, modal=True)
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        apply_btn = dialog.add_button("Apply to Search", Gtk.ResponseType.ACCEPT)
        apply_btn.get_style_context().add_class("suggested-action")
        dialog.set_default_response(Gtk.ResponseType.ACCEPT)
        area = dialog.get_content_area()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        box.set_border_width(14)
        area.add(box)

        hint = Gtk.Label(
            label="Compose a filter token, then apply it to the live search box.", xalign=0
        )
        hint.get_style_context().add_class("feature-desc")
        box.pack_start(hint, False, False, 0)

        grid = Gtk.Grid()
        grid.set_row_spacing(8)
        grid.set_column_spacing(10)
        field_combo = Gtk.ComboBoxText()
        for fid, label, _kind in self.QUERY_BUILDER_FIELDS:
            field_combo.append(fid, label)
        field_combo.set_active_id("port")
        op_combo = Gtk.ComboBoxText()
        value_entry = Gtk.Entry()
        value_entry.set_placeholder_text("Value, e.g. 8080, 3000-4000, node")
        preview = Gtk.Label(xalign=0)
        preview.get_style_context().add_class("mono")
        preview.set_selectable(True)

        grid.attach(Gtk.Label(label="Field", xalign=0), 0, 0, 1, 1)
        grid.attach(field_combo, 1, 0, 1, 1)
        grid.attach(Gtk.Label(label="Match", xalign=0), 0, 1, 1, 1)
        grid.attach(op_combo, 1, 1, 1, 1)
        grid.attach(Gtk.Label(label="Value", xalign=0), 0, 2, 1, 1)
        grid.attach(value_entry, 1, 2, 1, 1)
        box.pack_start(grid, False, False, 0)
        box.pack_start(preview, False, False, 0)

        state = {"query": ""}

        def field_kind() -> str:
            fid = field_combo.get_active_id() or "port"
            return next(
                (kind for f, _label, kind in self.QUERY_BUILDER_FIELDS if f == fid), "text"
            )

        def refresh_ops() -> None:
            current = op_combo.get_active_id()
            op_combo.remove_all()
            if field_kind() == "number":
                for op, label in (
                    ("eq", "equals"), ("gt", "greater than"), ("lt", "less than"),
                    ("ge", "at least"), ("le", "at most"),
                ):
                    op_combo.append(op, label)
            else:
                for op, label in (("contains", "contains"), ("eq", "equals")):
                    op_combo.append(op, label)
            if current and not op_combo.set_active_id(current):
                op_combo.set_active(0)
            elif op_combo.get_active_id() is None:
                op_combo.set_active(0)

        def compose(*_args: object) -> None:
            fid = field_combo.get_active_id() or "port"
            value = value_entry.get_text().strip()
            op = op_combo.get_active_id() or "contains"
            token = ""
            if value:
                if field_kind() == "number" and op in ("gt", "lt", "ge", "le"):
                    symbol = {"gt": ">", "lt": "<", "ge": ">=", "le": "<="}[op]
                    token = f"{fid}:{symbol}{value}"
                else:
                    token = f"{fid}:{value}"
            state["query"] = token
            preview.set_text(f"Query token: {token}" if token else "Query token: (type a value)")
            dialog.set_response_sensitive(Gtk.ResponseType.ACCEPT, bool(token))

        field_combo.connect("changed", lambda *_: (refresh_ops(), compose()))
        op_combo.connect("changed", compose)
        value_entry.connect("changed", compose)
        refresh_ops()
        compose()

        dialog.show_all()
        response = self._run_modal_dialog(dialog)
        if response == Gtk.ResponseType.ACCEPT and state["query"]:
            current = self.search_entry.get_text().strip()
            self.search_entry.set_text((current + " " + state["query"]).strip())
            self.search_entry.grab_focus()

    # ---------- Kill history ----------

    def open_history_dialog(self) -> None:
        dialog = Gtk.Dialog(title="Kill History (this session)", transient_for=self, modal=True)
        dialog.add_button("Clear", Gtk.ResponseType.REJECT)
        dialog.add_button("Close", Gtk.ResponseType.CLOSE)
        dialog.set_default_size(560, 420)
        area = dialog.get_content_area()
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        box.set_border_width(10)
        scroll.add(box)
        area.pack_start(scroll, True, True, 0)
        if not self.history:
            empty = Gtk.Label(label="Nothing has been killed in this session yet.")
            empty.get_style_context().add_class("dim-label")
            empty.set_margin_top(20)
            box.pack_start(empty, False, False, 0)
        for entry in reversed(self.history):
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            row.get_style_context().add_class("history-row")
            img = Gtk.Image.new_from_icon_name("process-stop-symbolic", Gtk.IconSize.BUTTON)
            lbl = Gtk.Label(xalign=0)
            pids = ", ".join(str(p) for p in entry.get("pids", []))  # type: ignore[union-attr]
            lbl.set_text(
                f"{entry.get('time', '')}  -  {entry.get('signal', '')}  -  "
                f"{entry.get('names', '')}  (PID {pids})"
            )
            lbl.set_ellipsize(Pango.EllipsizeMode.END)
            row.pack_start(img, False, False, 0)
            row.pack_start(lbl, True, True, 0)
            box.pack_start(row, False, False, 0)
        dialog.show_all()
        if self._run_modal_dialog(dialog) == Gtk.ResponseType.REJECT:
            self.history.clear()
            self.status_label.set_text("Kill history cleared")

    # ---------- Browser & clipboard helpers ----------

    def open_selected_in_browser(self) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        row = rows[0]
        if not row.port:
            self.status_label.set_text("No port to open in the browser")
            return
        url = browser_url(row.port, row.service)
        try:
            Gio.AppInfo.launch_default_for_uri(url, None)
            self.status_label.set_text(f"Opened {url}")
        except Exception as exc:  # noqa: BLE001 - report any launcher failure
            self.status_label.set_text(f"Could not open {url}: {exc}")

    def _copy_all_visible_json(self) -> None:
        visible_keys = self._collect_visible_keys()
        rows = [self.rows_by_key[k] for k in visible_keys if k in self.rows_by_key]
        payload = json.dumps(rows_to_json_payload(rows), indent=2)
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(payload, -1)
        self.status_label.set_text(f"Copied {len(rows)} visible row(s) as JSON")

    def _copy_rows_tsv(self) -> None:
        rows = self._get_selected_rows()
        if not rows:
            return
        lines = ["\t".join(CSV_HEADER)]
        lines.extend("\t".join(str(v) for v in row) for row in rows_to_csv_matrix(rows)[1:])
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text("\n".join(lines), -1)
        self.status_label.set_text(f"Copied {len(rows)} row(s) as TSV")

    def _make_text_column(
        self,
        title: str,
        text_col: int,
        sort_col: int,
        align: float = 0.0,
        width: int = 100,
        ellipsize: bool = False,
    ) -> Gtk.TreeViewColumn:
        renderer = Gtk.CellRendererText()
        renderer.set_property("xalign", align)
        if ellipsize:
            renderer.set_property("ellipsize", Pango.EllipsizeMode.END)
        col = Gtk.TreeViewColumn(title, renderer, text=text_col)
        col.set_sort_column_id(sort_col)
        col.set_resizable(True)
        col.set_min_width(width)
        col.set_alignment(align)
        return col

    def _on_key_press(self, _widget: Gtk.Widget, event: Gdk.EventKey) -> bool:
        ctrl = bool(event.state & Gdk.ModifierType.CONTROL_MASK)
        key = event.keyval
        if ctrl and key in (Gdk.KEY_f, Gdk.KEY_F):
            self.search_entry.grab_focus()
            return True
        if ctrl and key in (Gdk.KEY_t, Gdk.KEY_T):
            self._cycle_theme()
            return True
        if ctrl and key in (Gdk.KEY_i, Gdk.KEY_I):
            self.insp_toggle_btn.set_active(not self.show_inspector)
            return True
        if ctrl and key in (Gdk.KEY_a, Gdk.KEY_A) and not self.search_entry.has_focus():
            self.set_all_visible_checked(True)
            return True
        if ctrl and key in (Gdk.KEY_comma, Gdk.KEY_less):
            self.open_settings_dialog()
            return True
        if ctrl and key in (Gdk.KEY_p, Gdk.KEY_P):
            self._toggle_auto_refresh()
            return True
        if ctrl and key in (Gdk.KEY_b, Gdk.KEY_B):
            self.open_selected_in_browser()
            return True
        if ctrl and key in (Gdk.KEY_k, Gdk.KEY_K):
            self.open_kill_port_dialog()
            return True
        if key == Gdk.KEY_F1:
            self.open_features_dialog()
            return True
        if key == Gdk.KEY_F6:
            self._cycle_view()
            return True
        if key == Gdk.KEY_F5 or (ctrl and key in (Gdk.KEY_r, Gdk.KEY_R)):
            self.refresh_tasks()
            return True
        if key == Gdk.KEY_space and self.tree.has_focus():
            self._toggle_highlighted_checkboxes()
            return True
        if key == Gdk.KEY_Delete and self.tree.has_focus():
            if self.kill_btn.get_sensitive():
                self.confirm_and_kill_selected()
            return True
        if key == Gdk.KEY_Escape and self.search_entry.get_text():
            self.search_entry.set_text("")
            return True
        return False

    def _toggle_auto_refresh(self) -> None:
        if self.refresh_sec > 0:
            self._restore_refresh_sec = self.refresh_sec
            target = 0
        else:
            target = self._restore_refresh_sec or 3
        self.speed_combo.set_active_id(str(target))

    def _cycle_view(self) -> None:
        order = (self.btn_ports, self.btn_apps, self.btn_all)
        current = {"ports": 0, "apps": 1, "all": 2}.get(self.view_mode, 0)
        order[(current + 1) % len(order)].set_active(True)

    def _on_mode_toggled(self, btn: Gtk.RadioButton) -> None:
        if not btn.get_active():
            return
        if btn is self.btn_ports:
            new_mode = "ports"
        elif btn is self.btn_apps:
            new_mode = "apps"
        else:
            new_mode = "all"
        if new_mode != self.view_mode:
            self.view_mode = new_mode
            self.row_iters.clear()
            self.store.clear()
            self._persist_settings()
            self.refresh_tasks()

    def _on_speed_changed(self, combo: Gtk.ComboBoxText) -> None:
        aid = combo.get_active_id()
        if aid is None:
            return
        self.refresh_sec = int(aid)
        if self.refresh_sec > 0:
            self._restore_refresh_sec = self.refresh_sec
        self._persist_settings()
        self._restart_timer()

    def _restart_timer(self) -> None:
        if self._timer_id is not None:
            GLib.source_remove(self._timer_id)
            self._timer_id = None
        if self.refresh_sec > 0:
            self._timer_id = GLib.timeout_add_seconds(self.refresh_sec, self._on_auto_refresh_tick)

    def _on_auto_refresh_tick(self) -> bool:
        if self._closing:
            return False
        if self.dialog_open:
            return True
        if self.throttle_unfocused and self.get_window() is not None and not self.has_toplevel_focus():
            self._skip_ticks += 1
            if self._skip_ticks % 3 != 0:
                return True
        else:
            self._skip_ticks = 0
        self.refresh_tasks()
        return True

    def _on_quick_filter_toggled(self, btn: Gtk.RadioButton, qkey: str) -> None:
        if not btn.get_active():
            return
        self.quick_filter = qkey
        self._on_filter_changed()

    def _on_filter_changed(self, *_args: object) -> None:
        self.filter_model.refilter()
        self._update_subtitle()
        self._update_action_state()

    def _row_matches_filter(self, row: PortRow, query: str) -> bool:
        return row_matches_filters(row, query, self.quick_filter)

    def _filter_visible_func(self, model: Gtk.TreeModel, treeiter: Gtk.TreeIter, _data: object) -> bool:
        key = model.get_value(treeiter, self.COL_KEY)
        if not key:
            return True
        row = self.rows_by_key.get(key)
        if row is None:
            return False
        query = self.search_entry.get_text().strip().lower()
        return self._row_matches_filter(row, query)

    def _on_select_all_header_clicked(self, _col: Gtk.TreeViewColumn) -> None:
        if self._updating_header_cb:
            return
        self.set_all_visible_checked(not self._are_all_visible_checked())

    def _on_select_all_cb_toggled(self, cb: Gtk.CheckButton) -> None:
        if self._updating_header_cb:
            return
        self.set_all_visible_checked(cb.get_active())

    def _collect_visible_keys(self) -> Set[str]:
        keys: Set[str] = set()

        def walk(parent: Optional[Gtk.TreeIter]) -> None:
            it = self.filter_model.iter_children(parent)
            while it is not None:
                keys.add(self.filter_model.get_value(it, self.COL_KEY))
                if self.filter_model.iter_has_child(it):
                    walk(it)
                it = self.filter_model.iter_next(it)

        walk(None)
        return keys

    def _are_all_visible_checked(self) -> bool:
        visible = self._collect_visible_keys()
        return bool(visible) and visible.issubset(self.checked_keys)

    def _walk_store_iters(self, fn: object, parent: Optional[Gtk.TreeIter] = None) -> None:
        it = self.store.iter_children(parent)
        while it is not None:
            fn(it)
            if self.store.iter_has_child(it):
                self._walk_store_iters(fn, it)
            it = self.store.iter_next(it)

    def set_all_visible_checked(self, checked: bool, clear_all: bool = False) -> None:
        if clear_all:
            self.checked_keys.clear()
            self._walk_store_iters(lambda it: self.store.set_value(it, self.COL_CHECKED, False))
        else:
            visible_keys = self._collect_visible_keys()
            for key in visible_keys:
                if checked:
                    self.checked_keys.add(key)
                else:
                    self.checked_keys.discard(key)
                it = self.row_iters.get(key)
                if it is not None and self.store.iter_is_valid(it):
                    self.store.set_value(it, self.COL_CHECKED, checked)
        self._update_action_state()

    def _toggle_row_by_key(self, key: str, checked: Optional[bool] = None) -> None:
        it = self.row_iters.get(key)
        if it is not None and self.store.iter_is_valid(it):
            cur = self.store.get_value(it, self.COL_CHECKED)
            new_val = (not cur) if checked is None else checked
            self.store.set_value(it, self.COL_CHECKED, new_val)
        else:
            new_val = (key not in self.checked_keys) if checked is None else checked

        if new_val:
            self.checked_keys.add(key)
        else:
            self.checked_keys.discard(key)
        self._update_action_state()

    def _on_row_toggled(self, _renderer: Gtk.CellRendererToggle, sort_path_str: str) -> None:
        try:
            sort_iter = self.sort_model.get_iter_from_string(sort_path_str)
        except (ValueError, TypeError):
            return
        if sort_iter is None:
            return
        key = self.sort_model.get_value(sort_iter, self.COL_KEY)
        self._toggle_row_by_key(key)

    def _toggle_highlighted_checkboxes(self) -> None:
        highlighted = self._get_highlighted_rows()
        if not highlighted:
            return
        target_state = any(r.key not in self.checked_keys for r in highlighted)
        for r in highlighted:
            self._toggle_row_by_key(r.key, checked=target_state)

    def _on_query_tooltip(
        self,
        tree: Gtk.TreeView,
        x: int,
        y: int,
        keyboard_mode: bool,
        tooltip: Gtk.Tooltip,
    ) -> bool:
        ok, _x, _y, model, path, _iter = tree.get_tooltip_context(x, y, keyboard_mode)
        if not ok:
            return False
        key = model.get_value(model.get_iter(path), self.COL_KEY)
        row = self.rows_by_key.get(key)
        if not row:
            return False
        pid_note = f"{row.main_pid} ({len(row.pids)} procs)" if len(row.pids) > 1 else str(row.main_pid)
        if row.main_pid == 0:
            pid_note = "-"
        proto = "/".join(p.upper() for p in row.protos) or "-"
        peer_note = f"  |  Peer: {row.peer}" if row.peer else ""
        tooltip.set_text(
            f"{row.name}\n"
            f"Port: {proto} {endpoint_text(row.address, row.port)}"
            + (f" ({row.service})" if row.service else "")
            + f"  |  State: {row.socket_state}  |  User: {row.user or '-'}  |  Sockets: {row.socket_count}{peer_note}\n"
            f"PID: {pid_note}  |  CPU: {row.cpu:.1f}%  |  Memory: {format_memory(row.rss_kb)}  |  Threads: {row.threads}\n"
            f"{row.cmd}"
        )
        return True

    def _on_row_activated(self, _tree: Gtk.TreeView, path: Gtk.TreePath, _col: Gtk.TreeViewColumn) -> None:
        if self.checked_keys:
            key = self.sort_model.get_value(self.sort_model.get_iter(path), self.COL_KEY)
            self._toggle_row_by_key(key)
            return
        self.confirm_and_kill_selected(tree_kill=False)

    def _on_tree_button_press(self, tree: Gtk.TreeView, event: Gdk.EventButton) -> bool:
        if event.button != 3:
            return False
        path_info = tree.get_path_at_pos(int(event.x), int(event.y))
        if path_info is None:
            return False
        path, _col, _cx, _cy = path_info
        sel = tree.get_selection()
        if not sel.path_is_selected(path):
            sel.unselect_all()
            sel.select_path(path)
        self._show_context_menu(event)
        return True

    def _show_context_menu(self, event: Gdk.EventButton) -> None:
        targets = self._get_selected_rows()
        if not targets:
            return
        menu = Gtk.Menu()

        def add_item(label: str, cb: object, icon: str = "") -> Gtk.MenuItem:
            item = Gtk.MenuItem()
            if icon:
                hbox = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
                hbox.pack_start(
                    Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.MENU), False, False, 0
                )
                hbox.pack_start(Gtk.Label(label=label), False, False, 0)
                item.add(hbox)
            else:
                item.set_label(label)
            item.connect("activate", lambda *_: cb())
            menu.append(item)
            return item

        count_suffix = f" ({len(targets)})" if len(targets) > 1 else ""
        add_item(
            f"Kill Selected{count_suffix}...",
            lambda: self.confirm_and_kill_selected(tree_kill=False),
            "process-stop-symbolic",
        )
        add_item(
            f"Kill Process Tree{count_suffix}...",
            lambda: self.confirm_and_kill_selected(tree_kill=True),
            "edit-delete-symbolic",
        )

        all_paused = all(r.state == "T" for r in targets)
        add_item(
            "Resume (SIGCONT)" if all_paused else "Pause (SIGSTOP)",
            self.toggle_pause_selected,
            "media-playback-start-symbolic" if all_paused else "media-playback-pause-symbolic",
        )

        nice_item = Gtk.MenuItem()
        nice_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        nice_box.pack_start(
            Gtk.Image.new_from_icon_name("utilities-system-monitor-symbolic", Gtk.IconSize.MENU),
            False, False, 0,
        )
        nice_box.pack_start(Gtk.Label(label="Set Priority (Renice)"), False, False, 0)
        nice_item.add(nice_box)
        nice_sub = Gtk.Menu()
        for val, lbl in ((-5, "High (-5)"), (0, "Normal (0)"), (10, "Low (+10)"), (19, "Idle (+19)")):
            sub_item = Gtk.MenuItem(label=lbl)
            sub_item.connect("activate", lambda _w, nv=val: self.renice_selected(nv))
            nice_sub.append(sub_item)
        nice_item.set_submenu(nice_sub)
        menu.append(nice_item)

        menu.append(Gtk.SeparatorMenuItem())
        add_item("Test Connection", self.test_connection_selected, "network-transmit-receive-symbolic")
        add_item("Open in Browser", self.open_selected_in_browser, "web-browser-symbolic")
        add_item("Inspect Details", lambda: self.insp_toggle_btn.set_active(True), "edit-find-symbolic")
        menu.append(Gtk.SeparatorMenuItem())
        add_item("Copy Port", lambda: self._copy_focused_field("port"), "edit-copy-symbolic")
        add_item("Copy Endpoint", self._copy_endpoint_selected, "edit-copy-symbolic")
        add_item("Copy PID", lambda: self._copy_focused_field("pid"), "edit-copy-symbolic")
        add_item("Copy Command", lambda: self._copy_focused_field("cmd"), "edit-copy-symbolic")
        add_item("Copy Selected Rows (TSV)", self._copy_rows_tsv, "edit-copy-symbolic")
        add_item("Copy as JSON", self._copy_json_selected, "edit-copy-symbolic")
        add_item("Open Executable Folder", self._open_focused_folder, "folder-open-symbolic")

        menu.show_all()
        menu.popup_at_pointer(event)

    def _get_highlighted_rows(self) -> List[PortRow]:
        model, paths = self.tree.get_selection().get_selected_rows()
        selected: List[PortRow] = []
        for path in paths:
            key = model.get_value(model.get_iter(path), self.COL_KEY)
            row = self.rows_by_key.get(key)
            if row:
                selected.append(row)
        return selected

    def _get_selected_rows(self) -> List[PortRow]:
        if self.checked_keys:
            checked_rows: List[PortRow] = []

            def walk(parent: Optional[Gtk.TreeIter]) -> None:
                it = self.sort_model.iter_children(parent)
                while it is not None:
                    key = self.sort_model.get_value(it, self.COL_KEY)
                    if key in self.checked_keys and key in self.rows_by_key:
                        checked_rows.append(self.rows_by_key[key])
                    if self.sort_model.iter_has_child(it):
                        walk(it)
                    it = self.sort_model.iter_next(it)

            walk(None)
            if checked_rows:
                return checked_rows
        return self._get_highlighted_rows()

    def _on_selection_changed(self, _sel: Gtk.TreeSelection) -> None:
        self._update_action_state()
        self._update_inspector()

    def _update_inspector(self) -> None:
        if not self.show_inspector:
            return
        highlighted = self._get_highlighted_rows()
        selected = self._get_selected_rows()
        target = highlighted[0] if highlighted else (selected[0] if selected else None)
        if target is None:
            self.inspector_title.set_text("Port Inspector: Select a row to inspect details")
            self.inspector_meta.set_text("")
            for b in self.inspector_buttons:
                b.set_sensitive(False)
            return

        for b in self.inspector_buttons:
            b.set_sensitive(True)
        self.web_port_btn.set_sensitive(
            bool(target.port) and any(p.startswith("tcp") for p in target.protos)
        )
        if target.port:
            self.inspector_title.set_text(f"{target.name}  (Port {target.port_text})")
        else:
            self.inspector_title.set_text(f"{target.name}  (PID {target.main_pid})")
        proto = "/".join(p.upper() for p in target.protos) or "-"
        peer_line = f"  |  Peer: {target.peer}" if target.peer else ""
        self.inspector_meta.set_text(
            f"Endpoint: {proto} {endpoint_text(target.address, target.port) if target.port else '-'}"
            f"  |  Service: {target.service or '-'}  |  Socket State: {target.socket_state}"
            f"  |  Sockets: {target.socket_count}{peer_line}\n"
            f"Owner: {target.name} (PID {target.main_pid})  |  User: {target.user or '-'}"
            f"  |  PPID: {target.ppid}  |  PGID: {target.pgrp}  |  Process State: {PROC_STATE_LABELS.get(target.state, target.state)}"
            f"  |  Nice: {target.nice}  |  Threads: {target.threads}  |  Uptime: {format_duration(target.uptime_sec)}\n"
            f"Executable: {target.exe_path or '-'}\n"
            f"Command: {target.cmd}\n"
            f"Scope: {target.app_id or 'None'}"
        )

    def _copy_focused_field(self, field: str) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        r = rows[0]
        if field == "port":
            value = str(r.port)
        elif field == "pid":
            value = str(r.main_pid)
        else:
            value = r.cmd
        cb = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
        cb.set_text(value, -1)
        label = {"port": "port", "pid": "PID", "cmd": "command"}[field]
        self.status_label.set_text(f"Copied {label} {value} to clipboard")

    def _open_focused_folder(self) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        exe = rows[0].exe_path
        folder = os.path.dirname(exe) if exe and os.path.isabs(exe) else ""
        if folder and os.path.isdir(folder):
            subprocess.Popen(["xdg-open", folder], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            self.status_label.set_text("Executable folder unavailable for this process")

    def test_connection_selected(self) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        r = rows[0]
        if not any(p.startswith("tcp") for p in r.protos):
            self.status_label.set_text(f"Port {r.port}: connection test is only available for TCP sockets")
            return
        addr = r.address.split(" ")[0]
        if addr in ("0.0.0.0", "*", ""):
            host = "127.0.0.1"
        elif addr == "::":
            host = "::1"
        else:
            host = addr
        ok, elapsed_ms, err = probe_tcp_port(host, r.port)
        if ok:
            self.status_label.set_text(
                f"Port {r.port} accepted a TCP connection on {host} in {elapsed_ms:.0f} ms"
            )
        else:
            self.status_label.set_text(f"Could not connect to {host}:{r.port} - {err or 'refused'}")

    def _copy_endpoint_selected(self) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        r = rows[0]
        proto = "/".join(p.upper() for p in r.protos) or "-"
        value = f"{proto} {endpoint_text(r.address, r.port)}" if r.port else proto
        cb = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
        cb.set_text(value, -1)
        self.status_label.set_text(f"Copied endpoint {value} to clipboard")

    def _copy_json_selected(self) -> None:
        rows = self._get_highlighted_rows() or self._get_selected_rows()
        if not rows:
            return
        payload = json.dumps(rows_to_json_payload(rows), indent=2)
        cb = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
        cb.set_text(payload, -1)
        self.status_label.set_text(f"Copied {len(rows)} row(s) as JSON to clipboard")

    def kill_all_visible(self) -> None:
        rows = [
            self.rows_by_key[k]
            for k in sorted(self._collect_visible_keys())
            if k in self.rows_by_key and self.rows_by_key[k].root_pids
        ]
        if not rows:
            self.status_label.set_text("No killable rows are visible")
            return
        self.confirm_and_kill_selected(tree_kill=False, override_rows=rows)

    def _update_action_state(self) -> None:
        checked_count = sum(1 for k in self.checked_keys if k in self.rows_by_key)
        self.clear_sel_btn.set_sensitive(checked_count > 0)

        self._updating_header_cb = True
        try:
            visible_count = self.filter_model.iter_n_children(None)
            if visible_count == 0 or len(self.checked_keys) < visible_count:
                all_checked = False
            else:
                all_checked = self._are_all_visible_checked()
            self.select_all_cb.set_active(all_checked)
        finally:
            self._updating_header_cb = False

        targets = self._get_selected_rows()
        killable = [r for r in targets if r.root_pids]
        has_targets = len(targets) > 0
        has_killable = len(killable) > 0
        self.kill_btn.set_sensitive(has_killable)
        self.kill_tree_btn.set_sensitive(has_killable)
        self.pause_btn.set_sensitive(any(r.pids for r in targets))

        noun = "App" if self.view_mode == "apps" else "Port"
        self.kill_btn._btn_label.set_text(
            f"Kill {len(killable)} {noun}s..." if len(killable) > 1 else f"Kill {noun}..."
        )
        if has_targets and all(r.state == "T" for r in targets):
            self.pause_btn._btn_label.set_text("Resume")
            self.pause_btn._btn_icon.set_from_icon_name("media-playback-start-symbolic", Gtk.IconSize.BUTTON)
        else:
            self.pause_btn._btn_label.set_text("Pause")
            self.pause_btn._btn_icon.set_from_icon_name("media-playback-pause-symbolic", Gtk.IconSize.BUTTON)

        if not targets:
            self.status_label.set_text("Check boxes to select multiple ports, or click a row")
            return

        total_rss = sum(r.rss_kb for r in targets)
        total_pids = sum(len(r.pids) for r in targets)
        if checked_count > 0:
            noun2 = "port" if len(targets) == 1 else "ports"
            self.status_label.set_text(
                f"Checked: {len(targets)} {noun2} ({total_pids} processes · {format_memory(total_rss)})"
            )
        elif len(targets) == 1:
            r = targets[0]
            proc_txt = f" · {len(r.pids)} processes" if len(r.pids) > 1 else ""
            pid_txt = f" · PID {r.main_pid}" if r.main_pid else ""
            self.status_label.set_text(
                f"Selected: {r.name} (Port {r.port_text}{pid_txt}{proc_txt} · {format_memory(r.rss_kb)})"
            )
        else:
            self.status_label.set_text(
                f"Selected: {len(targets)} ports ({total_pids} processes · {format_memory(total_rss)})"
            )

    def _update_subtitle(self) -> None:
        visible_count = self.filter_model.iter_n_children(None)
        total_count = len(self.rows_by_key)
        noun = {"ports": "ports", "apps": "apps", "all": "sockets"}[self.view_mode]
        listening = sum(1 for s in self.last_sockets if s.is_listening)
        if visible_count == total_count:
            self.header.set_subtitle(
                f"{total_count} {noun} · {listening} listening · {len(self.procs_by_pid)} processes"
            )
        else:
            self.header.set_subtitle(f"{visible_count} of {total_count} {noun}")

    def _format_row_tuple(self, r: PortRow) -> List[object]:
        esc_name = GLib.markup_escape_text(r.name)
        badges: List[str] = []
        if r.subtitle:
            badges.append(f"<span size='small' alpha='65%'>({GLib.markup_escape_text(r.subtitle)})</span>")
        if self.highlight_new and r.key in self.new_keys:
            badges.append("<span size='small' foreground='#3fb950'>[new]</span>")
        if r.state == "T":
            badges.append("<span size='small' foreground='#38bdf8'>[Paused]</span>")
        elif r.state == "Z":
            badges.append("<span size='small' foreground='#f85149'>[Zombie]</span>")
        if r.is_critical:
            badges.append("<span size='small' foreground='#e5a50a'>[system]</span>")
        if r.main_pid == 0:
            badges.append(f"<span size='small' alpha='60%'>[{GLib.markup_escape_text(r.user or 'other user')}]</span>")

        base_name = f"<b>{esc_name}</b>" if (self.view_mode != "all" or r.subtitle) else esc_name
        markup = f"{base_name} {' '.join(badges)}" if badges else base_name

        pixbuf = self.desktop_index.get_pixbuf(r.icon_name, 20)
        return [
            r.key in self.checked_keys,
            r.key,
            pixbuf,
            markup,
            r.name.lower(),
            r.port_text,
            r.port,
            "/".join(p.upper() for p in r.protos),
            r.address,
            r.main_pid,
            r.user,
            r.socket_state,
            f"{r.cpu:.1f}%",
            r.cpu,
            format_memory(r.rss_kb),
            r.rss_kb,
            format_duration(r.uptime_sec),
            r.uptime_sec,
            r.cmd,
        ]

    def _update_store_row(self, treeiter: Gtk.TreeIter, r: PortRow) -> None:
        for idx, val in enumerate(self._format_row_tuple(r)):
            if self.store.get_value(treeiter, idx) != val:
                self.store.set_value(treeiter, idx, val)

    def _update_telemetry_ui(self, tel: SystemTelemetry) -> None:
        self.sparkline.push(tel.cpu_percent)
        self.cpu_tel_label.set_text(f"CPU: {tel.cpu_percent:.1f}%")
        mem_frac = (tel.mem_used_kb / tel.mem_total_kb) if tel.mem_total_kb > 0 else 0.0
        self.ram_progress.set_fraction(max(0.0, min(1.0, mem_frac)))
        self.ram_tel_label.set_text(
            f"RAM: {format_memory(tel.mem_used_kb)} / {format_memory(tel.mem_total_kb)} ({mem_frac * 100:.0f}%)"
        )
        self.swap_tel_label.set_text(
            f"Swap: {format_memory(tel.swap_used_kb)} / {format_memory(tel.swap_total_kb)}"
        )
        listening = len({(s.proto, s.local_port) for s in self.last_sockets if s.is_listening})
        self.ports_tel_label.set_text(f"Ports: {listening} listening")
        self.load_tel_label.set_text(f"Load: {tel.load_1m:.2f} · {tel.ncpus} cores")

    def _sync_flat_store(self, rows: Sequence[PortRow]) -> None:
        new_keys = {r.key for r in rows}
        for stale_key in list(self.row_iters.keys()):
            if stale_key not in new_keys:
                it = self.row_iters.pop(stale_key)
                if self.store.iter_is_valid(it):
                    self.store.remove(it)

        for r in rows:
            existing_it = self.row_iters.get(r.key)
            if existing_it is not None and self.store.iter_is_valid(existing_it):
                self._update_store_row(existing_it, r)
            else:
                self.row_iters[r.key] = self.store.append(None, self._format_row_tuple(r))

    def refresh_tasks(self) -> None:
        highlighted_keys = {r.key for r in self._get_highlighted_rows()}
        vadj = self.scrolled.get_vadjustment()
        scroll_pos = vadj.get_value() if vadj else 0.0

        sockets, procs_by_pid, telemetry = self.scanner.sample()
        self.last_sockets = sockets
        self.procs_by_pid = procs_by_pid
        self.last_procs = list(procs_by_pid.values())
        self._update_telemetry_ui(telemetry)

        rows = build_port_rows(sockets, procs_by_pid, self.view_mode)
        same_view = self.view_mode == self._last_view_for_new
        self._last_view_for_new = self.view_mode
        previous_keys = set(self.rows_by_key)
        self.rows_by_key = {r.key: r for r in rows}
        self.new_keys = (set(self.rows_by_key) - previous_keys) if (previous_keys and same_view) else set()
        self.checked_keys = {k for k in self.checked_keys if k in self.rows_by_key}

        self._sync_flat_store(rows)
        query_active = bool(self.search_entry.get_text().strip()) or self.quick_filter != "all"
        if query_active:
            self.filter_model.refilter()
        self._update_subtitle()

        if self.new_keys and self.notify_new:
            names = sorted({self.rows_by_key[k].name for k in self.new_keys if k in self.rows_by_key})
            self._notify(
                "New listening port",
                ", ".join(names[:4]) or f"{len(self.new_keys)} new entry(ies)",
                enabled=True,
            )

        if highlighted_keys:
            sel = self.tree.get_selection()

            def reselect(parent: Optional[Gtk.TreeIter]) -> None:
                it = self.sort_model.iter_children(parent)
                while it is not None:
                    if self.sort_model.get_value(it, self.COL_KEY) in highlighted_keys:
                        sel.select_iter(it)
                    if self.sort_model.iter_has_child(it):
                        reselect(it)
                    it = self.sort_model.iter_next(it)

            reselect(None)

        self._update_action_state()
        self._update_inspector()
        if vadj and scroll_pos > 0:
            GLib.idle_add(lambda: (vadj.set_value(scroll_pos), False)[1])

    def _run_modal_dialog(self, dialog: Gtk.Dialog) -> int:
        self.dialog_open = True
        try:
            return dialog.run()
        finally:
            dialog.destroy()
            self.dialog_open = False

    @staticmethod
    def _format_target_names(targets: Sequence[PortRow]) -> str:
        names = ", ".join(r.name for r in targets[:3])
        if len(targets) > 3:
            names += f" (+{len(targets) - 3} more)"
        return names

    def _notify(self, summary: str, body: str, enabled: Optional[bool] = None) -> None:
        allowed = self.notify_kill if enabled is None else enabled
        if not allowed or not HAS_NOTIFY:
            return
        try:
            n = Notify.Notification.new(summary, body, "network-server")
            n.show()
        except Exception:
            pass

    def toggle_pause_selected(self) -> None:
        targets = self._get_selected_rows()
        if not targets:
            return
        resume = all(r.state == "T" for r in targets)
        sig = signal.SIGCONT if resume else signal.SIGSTOP
        pid_labels = [(pid, r.name) for r in targets for pid in r.pids]
        sent, errors = send_signal_to_pids(pid_labels, sig)
        if errors:
            self._show_error("Pause / Resume Failed", "\n".join(errors))
        if sent:
            verb = "Resumed" if resume else "Paused"
            self.status_label.set_text(f"{verb} {self._format_target_names(targets)}")
        GLib.timeout_add(150, lambda: (self.refresh_tasks(), False)[1])

    def renice_selected(self, nice_val: int) -> None:
        targets = self._get_selected_rows()
        if not targets:
            return
        errors: List[str] = []
        changed = 0
        for r in targets:
            for pid in r.pids:
                try:
                    os.setpriority(os.PRIO_PROCESS, pid, nice_val)
                    changed += 1
                except ProcessLookupError:
                    pass
                except PermissionError:
                    errors.append(f"{r.name} (PID {pid}): Permission denied for nice {nice_val}")
                except OSError as exc:
                    errors.append(f"{r.name} (PID {pid}): {exc.strerror}")
        if errors:
            self._show_error("Priority Change Failed", "\n".join(errors))
        if changed:
            self.status_label.set_text(
                f"Set priority (nice {nice_val}) on {self._format_target_names(targets)}"
            )
            self.refresh_tasks()

    def confirm_and_kill_selected(self, tree_kill: bool = False, override_rows: Optional[Sequence[PortRow]] = None) -> None:
        source = list(override_rows) if override_rows else self._get_selected_rows()
        selected = [r for r in source if r.root_pids]
        if not selected:
            return

        if tree_kill:
            question = (
                f'Do you want to kill "{selected[0].name}" and all its child processes?'
                if len(selected) == 1
                else f"Do you want to kill these {len(selected)} tasks and all child processes?"
            )
        elif len(selected) == 1:
            row = selected[0]
            port_note = f" listening on port {row.port}" if row.port else ""
            question = f'Do you want to kill "{row.name}"{port_note}?'
        else:
            question = f"Do you want to kill these {len(selected)} tasks?"

        detail_lines = []
        for r in selected[:8]:
            if tree_kill:
                tree_pids = collect_descendant_pids(self.last_procs, r.pids)
                pid_info = f"PID {r.main_pid} + {max(0, len(tree_pids) - 1)} tree processes"
            elif len(r.pids) > 1:
                pid_info = f"PID {r.main_pid} + {len(r.pids) - 1} child processes"
            else:
                pid_info = f"PID {r.main_pid}"
            port_info = f"port {r.port_text}" if r.port else "socket"
            detail_lines.append(
                f"- {r.name} ({port_info}, {pid_info}) - {format_memory(r.rss_kb)}, CPU {r.cpu:.1f}%"
            )
        if len(selected) > 8:
            detail_lines.append(f"...and {len(selected) - 8} more")

        warn_lines = []
        if any(r.is_ancestor for r in selected):
            warn_lines.append(
                "Warning: This task is an ancestor of Port Killer (killing it may close your terminal or this window)."
            )
        elif any(r.is_critical for r in selected):
            warn_lines.append(
                "Warning: This is a core desktop/session process. Killing it could log you out or disrupt audio/desktop."
            )
        if any(r.port == 22 for r in selected):
            warn_lines.append(
                "Warning: Port 22 is the SSH service. Killing it may terminate remote login sessions."
            )

        secondary_parts = ["\n".join(detail_lines)]
        if warn_lines:
            secondary_parts.append("\n".join(warn_lines))

        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.WARNING if warn_lines else Gtk.MessageType.QUESTION,
            buttons=Gtk.ButtonsType.NONE,
            text=question,
        )
        dialog.format_secondary_text("\n\n".join(secondary_parts))

        cancel_btn = dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        dialog.add_button("Kill (SIGTERM)", self.RESP_SIGTERM)
        force_btn = dialog.add_button("Force Kill (SIGKILL)", self.RESP_SIGKILL)
        force_btn.get_style_context().add_class("destructive-action")

        dialog.set_default_response(Gtk.ResponseType.CANCEL)
        cancel_btn.grab_focus()

        response = self._run_modal_dialog(dialog)
        if response == self.RESP_SIGTERM:
            self._execute_kill(selected, signal.SIGTERM, tree_kill=tree_kill)
        elif response == self.RESP_SIGKILL:
            self._execute_kill(selected, signal.SIGKILL, tree_kill=tree_kill)

    def _execute_kill(self, targets: Sequence[PortRow], sig: int, tree_kill: bool = False) -> None:
        pid_labels: List[Tuple[int, str]] = []
        all_target_pids: List[int] = []

        for r in targets:
            if tree_kill:
                pids_all = collect_descendant_pids(self.last_procs, r.pids)
                pids_to_signal = pids_all
            else:
                pids_all = list(r.pids)
                pids_to_signal = list(r.root_pids) if sig == signal.SIGTERM else pids_all

            all_target_pids.extend(pids_all)
            for pid in pids_to_signal:
                if pid != self.scanner.self_pid:
                    pid_labels.append((pid, r.name))

        sent_pids, errors = send_signal_to_pids(pid_labels, sig)
        if errors:
            self._show_error("Could not kill some tasks", "\n".join(errors))

        sig_name = "SIGTERM" if sig == signal.SIGTERM else "SIGKILL"
        if sent_pids:
            names = self._format_target_names(targets)
            self.status_label.set_text(f"Sent {sig_name} to {names}")
            self._notify("Port Killer", f"Sent {sig_name} to {names}")
            self.history.append({
                "time": time.strftime("%H:%M:%S"),
                "signal": sig_name,
                "names": names,
                "pids": list(dict.fromkeys(sent_pids)),
            })
            if len(self.history) > 200:
                del self.history[:-200]

        GLib.timeout_add(250, lambda: (self.refresh_tasks(), False)[1])

        if sig == signal.SIGTERM and all_target_pids and not errors and self.survivor_check:
            GLib.timeout_add(
                1300,
                lambda: (self._check_survivors(targets, all_target_pids), False)[1],
            )

    def _is_pid_alive(self, pid: int) -> bool:
        return is_pid_alive(pid)

    def _check_survivors(self, targets: Sequence[PortRow], pids: Sequence[int]) -> None:
        if self._closing:
            return
        alive = [pid for pid in dict.fromkeys(pids) if self._is_pid_alive(pid)]
        if not alive:
            self.refresh_tasks()
            return

        names = self._format_target_names(targets)
        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text=f"{names} is still running.",
        )
        dialog.format_secondary_text(
            f"{len(alive)} process(es) did not exit after SIGTERM.\nDo you want to Force Kill (SIGKILL)?"
        )
        keep_btn = dialog.add_button("Keep Running", Gtk.ResponseType.CANCEL)
        force_btn = dialog.add_button("Force Kill (SIGKILL)", self.RESP_SIGKILL)
        force_btn.get_style_context().add_class("destructive-action")
        dialog.set_default_response(Gtk.ResponseType.CANCEL)
        keep_btn.grab_focus()

        if self._run_modal_dialog(dialog) == self.RESP_SIGKILL:
            _, errors = send_signal_to_pids([(pid, "Process") for pid in alive], signal.SIGKILL)
            if errors:
                self._show_error("Force Kill Failed", "\n".join(errors))
            GLib.timeout_add(250, lambda: (self.refresh_tasks(), False)[1])

    def export_snapshot(self, fmt: str, target_path: Optional[str] = None) -> Optional[str]:
        visible_keys = self._collect_visible_keys()
        rows = [self.rows_by_key[k] for k in visible_keys if k in self.rows_by_key]
        rows.sort(key=lambda r: (r.port, r.name.lower()))

        if target_path is None:
            chooser = Gtk.FileChooserDialog(
                title=f"Export Ports ({fmt.upper()})",
                transient_for=self,
                action=Gtk.FileChooserAction.SAVE,
            )
            chooser.add_buttons(
                Gtk.STOCK_CANCEL, Gtk.ResponseType.CANCEL,
                Gtk.STOCK_SAVE, Gtk.ResponseType.ACCEPT,
            )
            chooser.set_current_name(f"ports-snapshot.{fmt}")
            resp = self._run_modal_dialog_with_chooser(chooser)
            if not resp:
                return None
            target_path = resp

        if fmt == "json":
            with open(target_path, "w", encoding="utf-8") as fh:
                json.dump(rows_to_json_payload(rows), fh, indent=2)
        elif fmt == "md":
            with open(target_path, "w", encoding="utf-8") as fh:
                fh.write(rows_to_markdown(rows))
        elif fmt == "html":
            with open(target_path, "w", encoding="utf-8") as fh:
                fh.write(rows_to_html(rows))
        else:
            with open(target_path, "w", newline="", encoding="utf-8") as fh:
                writer = csv.writer(fh)
                for line in rows_to_csv_matrix(rows):
                    writer.writerow(line)

        self.status_label.set_text(f"Exported {len(rows)} rows to {os.path.basename(target_path)}")
        return target_path

    def _run_modal_dialog_with_chooser(self, chooser: Gtk.FileChooserDialog) -> Optional[str]:
        self.dialog_open = True
        try:
            if chooser.run() == Gtk.ResponseType.ACCEPT:
                return chooser.get_filename()
            return None
        finally:
            chooser.destroy()
            self.dialog_open = False

    def _show_error(self, title: str, message: str) -> None:
        dialog = Gtk.MessageDialog(
            transient_for=self,
            modal=True,
            message_type=Gtk.MessageType.ERROR,
            buttons=Gtk.ButtonsType.OK,
            text=title,
        )
        dialog.format_secondary_text(message)
        self._run_modal_dialog(dialog)


def main() -> None:
    GLib.set_prgname("port-killer")
    GLib.set_application_name("Port Killer")
    start_view = os.environ.get("PORT_KILLER_START_VIEW") or None
    start_theme = os.environ.get("PORT_KILLER_START_THEME") or None
    start_proto = os.environ.get("PORT_KILLER_START_PROTO") or None
    start_port = os.environ.get("PORT_KILLER_START_PORT") or None
    start_query = os.environ.get("PORT_KILLER_QUERY") or None
    enable_tray = os.environ.get("PORT_KILLER_TRAY") == "1"
    win = PortKillerWindow(
        start_view=start_view,
        start_theme=start_theme,
        start_proto=start_proto,
        start_port=start_port,
        start_query=start_query,
        enable_tray=enable_tray,
    )
    win.connect("destroy", Gtk.main_quit)
    win.show_all()
    win._sync_optional_panels()
    Gtk.main()


if __name__ == "__main__":
    main()
PYEOF
}

if [[ -n "$CLI_MODE" ]]; then
    if ! command -v python3 >/dev/null 2>&1; then
        echo "Error: python3 is required for --list, --json, and --kill-port." >&2
        exit 1
    fi
    run_python_app "$@"
fi

if [[ "$FORCE_ZENITY" -eq 0 ]] && command -v python3 >/dev/null 2>&1 && \
   python3 -c "import gi; gi.require_version('Gtk', '3.0'); from gi.repository import Gtk" >/dev/null 2>&1; then
    run_python_app "$@"
fi

run_zenity_fallback
