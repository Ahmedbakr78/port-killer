#!/usr/bin/env bash
# Linux Port Killer v1.1.0 - Fast GUI Port Manager & Safe Process Killer
# Maps listening TCP/UDP sockets from /proc to owning processes, with GTK 3
# views, White & Dark themes, checkbox multi-selector, kill tree, pause/resume,
# renice, inspector, CSV/JSON export, and mandatory kill confirmation.
# Falls back to a Zenity checklist on systems without python3-gi.

set -u

APP_VERSION="1.1.0"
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

APP_VERSION = os.environ.get("PORT_KILLER_VERSION", "1.1.0")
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


def load_settings() -> Dict[str, object]:
    defaults: Dict[str, object] = {
        "theme": "system",
        "view": "ports",
        "refresh_sec": 3,
        "inspector": False,
        "telemetry": True,
        "notify_kill": True,
    }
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
                    fd_dir = f"/proc/{pid}/fd"
                    for fd in os.listdir(fd_dir):
                        try:
                            target = os.readlink(os.path.join(fd_dir, fd))
                        except OSError:
                            continue
                        if target.startswith("socket:["):
                            try:
                                inode = int(target[8:-1])
                            except ValueError:
                                continue
                            inode_owners.setdefault(inode, []).append(pid)
                except (FileNotFoundError, ProcessLookupError, PermissionError):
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
window, dialog, messagedialog {
    background-color: #f8fafc;
    color: #0f172a;
}
headerbar {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border-bottom: 1px solid #cbd5e1;
}
headerbar .title { color: #0f172a; font-weight: bold; }
headerbar .subtitle { color: #64748b; }
headerbar button, .toolbar-box button, actionbar button {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border: 1px solid #cbd5e1;
}
headerbar button:hover, .toolbar-box button:hover, actionbar button:hover {
    background-color: #f1f5f9;
}
headerbar button:checked, .toolbar-box button:checked, .linked > button:checked {
    background-color: #2563eb;
    color: #ffffff;
    border-color: #1d4ed8;
}
.telemetry-bar {
    background-color: #eef2f7;
    border-bottom: 1px solid #cbd5e1;
    padding: 6px 12px;
}
.telemetry-label { color: #1e293b; font-size: 12px; }
.toolbar-box {
    background-color: #f8fafc;
    border-bottom: 1px solid #e2e8f0;
}
entry {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border: 1px solid #cbd5e1;
}
treeview.view {
    background-color: #ffffff;
    color: #0f172a;
}
treeview.view:selected {
    background-color: #2563eb;
    color: #ffffff;
}
treeview.view header button {
    background-color: #f1f5f9;
    background-image: none;
    color: #334155;
    border-bottom: 1px solid #cbd5e1;
    border-right: 1px solid #e2e8f0;
}
.inspector-card {
    background-color: #f1f5f9;
    border-top: 1px solid #cbd5e1;
    padding: 8px 12px;
}
.inspector-title { color: #0f172a; font-weight: bold; }
.inspector-meta { color: #475569; }
actionbar, actionbar > revealer > box {
    background-color: #ffffff;
    background-image: none;
    color: #0f172a;
    border-top: 1px solid #cbd5e1;
}
popover, popover.background, menu, menuitem {
    background-color: #ffffff;
    color: #0f172a;
}
menuitem:hover {
    background-color: #dbeafe;
    color: #1e3a8a;
}
button.destructive-action {
    background-color: #dc2626;
    background-image: none;
    color: #ffffff;
    border-color: #b91c1c;
}
button.destructive-action:hover {
    background-color: #b91c1c;
}
button.destructive-action:disabled {
    background-color: #fecaca;
    color: #ffffff;
    border-color: #fca5a5;
}
button.suggested-action {
    background-color: #2563eb;
    background-image: none;
    color: #ffffff;
    border-color: #1d4ed8;
}
progressbar trough {
    background-color: #cbd5e1;
    min-height: 7px;
    border-radius: 4px;
}
progressbar progress {
    background-color: #2563eb;
    min-height: 7px;
    border-radius: 4px;
}
"""

DARK_CSS = b"""
window, dialog, messagedialog {
    background-color: #0d1117;
    color: #f0f6fc;
}
headerbar {
    background-color: #161b22;
    background-image: none;
    color: #f0f6fc;
    border-bottom: 1px solid #30363d;
}
headerbar .title { color: #f0f6fc; font-weight: bold; }
headerbar .subtitle { color: #8b949e; }
headerbar button, .toolbar-box button, actionbar button {
    background-color: #21262d;
    background-image: none;
    color: #f0f6fc;
    border: 1px solid #30363d;
}
headerbar button:hover, .toolbar-box button:hover, actionbar button:hover {
    background-color: #30363d;
}
headerbar button:checked, .toolbar-box button:checked, .linked > button:checked {
    background-color: #1f6feb;
    color: #ffffff;
    border-color: #388bfd;
}
.telemetry-bar {
    background-color: #121822;
    border-bottom: 1px solid #30363d;
    padding: 6px 12px;
}
.telemetry-label { color: #c9d1d9; font-size: 12px; }
.toolbar-box {
    background-color: #0d1117;
    border-bottom: 1px solid #21262d;
}
entry {
    background-color: #161b22;
    background-image: none;
    color: #f0f6fc;
    border: 1px solid #30363d;
}
treeview.view {
    background-color: #0d1117;
    color: #e6edf3;
}
treeview.view:selected {
    background-color: #1f6feb;
    color: #ffffff;
}
treeview.view header button {
    background-color: #161b22;
    background-image: none;
    color: #8b949e;
    border-bottom: 1px solid #30363d;
    border-right: 1px solid #21262d;
}
.inspector-card {
    background-color: #161b22;
    border-top: 1px solid #30363d;
    padding: 8px 12px;
}
.inspector-title { color: #f0f6fc; font-weight: bold; }
.inspector-meta { color: #8b949e; }
actionbar, actionbar > revealer > box {
    background-color: #161b22;
    background-image: none;
    color: #f0f6fc;
    border-top: 1px solid #30363d;
}
popover, popover.background, menu, menuitem {
    background-color: #161b22;
    color: #f0f6fc;
}
menuitem:hover {
    background-color: #1f6feb;
    color: #ffffff;
}
button.destructive-action {
    background-color: #da3633;
    background-image: none;
    color: #ffffff;
    border-color: #f85149;
}
button.destructive-action:hover {
    background-color: #b62324;
}
button.destructive-action:disabled {
    background-color: #3d1d20;
    color: #8b949e;
    border-color: #4c2326;
}
button.suggested-action {
    background-color: #1f6feb;
    background-image: none;
    color: #ffffff;
    border-color: #388bfd;
}
progressbar trough {
    background-color: #21262d;
    min-height: 7px;
    border-radius: 4px;
}
progressbar progress {
    background-color: #38bdf8;
    min-height: 7px;
    border-radius: 4px;
}
"""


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
        self.set_position(Gtk.WindowPosition.CENTER)

        self.settings = load_settings()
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

        self.refresh_sec = int(self.settings.get("refresh_sec", 3))
        if self.refresh_sec not in (0, 1, 2, 3, 5):
            self.refresh_sec = 3

        self.show_inspector = bool(self.settings.get("inspector", False))
        self.show_telemetry = bool(self.settings.get("telemetry", True))
        self.notify_kill = bool(self.settings.get("notify_kill", True))

        self.quick_filter = "all"
        self.dialog_open = False
        self.new_keys: Set[str] = set()
        self._last_view_for_new: Optional[str] = None
        self._closing = False
        self._updating_header_cb = False
        self._updating_theme_btns = False
        self._timer_id: Optional[int] = None
        self._css_provider: Optional[Gtk.CssProvider] = None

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
            is_dark_spark = True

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
    ) -> Gtk.RadioButton:
        btn = Gtk.RadioButton.new_from_widget(group)
        btn.set_mode(False)
        box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        img = Gtk.Image.new_from_icon_name(icon_name, Gtk.IconSize.BUTTON)
        lbl = Gtk.Label(label=label)
        box.pack_start(img, False, False, 0)
        box.pack_start(lbl, False, False, 0)
        btn.add(box)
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
            self.install_btn.set_visible(not installed)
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

        self.btn_ports = Gtk.RadioButton.new_with_label(None, "Ports")
        self.btn_ports.set_mode(False)
        self.btn_ports.set_tooltip_text("Grouped listening endpoints")

        self.btn_apps = Gtk.RadioButton.new_with_label_from_widget(self.btn_ports, "Apps")
        self.btn_apps.set_mode(False)
        self.btn_apps.set_tooltip_text("Listening ports grouped by owning app")

        self.btn_all = Gtk.RadioButton.new_with_label_from_widget(self.btn_ports, "All")
        self.btn_all.set_mode(False)
        self.btn_all.set_tooltip_text("Every socket, including established connections")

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
        self.btn_theme_light = self._make_icon_radio(
            None, "weather-clear-symbolic", "White", "White (Light) Theme (Ctrl+T)"
        )
        self.btn_theme_dark = self._make_icon_radio(
            self.btn_theme_light, "weather-clear-night-symbolic", "Dark", "Dark Theme (Ctrl+T)"
        )
        self.btn_theme_system = self._make_icon_radio(
            self.btn_theme_light, "preferences-system-symbolic", "Auto", "Follow System Theme (Ctrl+T)"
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

        self.cpu_tel_label = Gtk.Label(label="CPU: 0.0%")
        self.cpu_tel_label.get_style_context().add_class("telemetry-label")
        self.telemetry_box.pack_start(self.cpu_tel_label, False, False, 0)

        self.ram_progress = Gtk.ProgressBar()
        self.ram_progress.set_size_request(110, -1)
        self.ram_progress.set_valign(Gtk.Align.CENTER)
        self.telemetry_box.pack_start(self.ram_progress, False, False, 0)

        self.ram_tel_label = Gtk.Label(label="RAM: -")
        self.ram_tel_label.get_style_context().add_class("telemetry-label")
        self.telemetry_box.pack_start(self.ram_tel_label, False, False, 0)

        self.swap_tel_label = Gtk.Label(label="Swap: -")
        self.swap_tel_label.get_style_context().add_class("telemetry-label")
        self.telemetry_box.pack_start(self.swap_tel_label, False, False, 0)

        self.ports_tel_label = Gtk.Label(label="Ports: -")
        self.ports_tel_label.get_style_context().add_class("telemetry-label")
        self.telemetry_box.pack_start(self.ports_tel_label, False, False, 0)

        self.load_tel_label = Gtk.Label(label="Load: -")
        self.load_tel_label.get_style_context().add_class("telemetry-label")
        self.telemetry_box.pack_end(self.load_tel_label, False, False, 0)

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
        self.qf_buttons: Dict[str, Gtk.RadioButton] = {}
        first_qf: Optional[Gtk.RadioButton] = None
        for qkey, qlabel, qtip in (
            ("all", "All", "Show all ports and sockets"),
            ("mine", "Mine", "Show only ports owned by your processes"),
            ("tcp", "TCP", "Show only TCP sockets"),
            ("udp", "UDP", "Show only UDP sockets"),
            ("ipv6", "IPv6", "Show only IPv6 sockets"),
            ("est", "Established", "Show only established connections (All view)"),
        ):
            btn = Gtk.RadioButton.new_with_label_from_widget(first_qf, qlabel)
            if first_qf is None:
                first_qf = btn
            btn.set_mode(False)
            btn.set_tooltip_text(qtip)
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
        self.tree.append_column(col_task)

        self.tree.append_column(self._make_text_column("Port", self.COL_PORT_TEXT, self.COL_PORT_VAL, align=0.0, width=130))
        self.tree.append_column(self._make_text_column("Proto", self.COL_PROTO, self.COL_PROTO, align=0.5, width=62))
        self.tree.append_column(self._make_text_column("Address", self.COL_ADDRESS, self.COL_ADDRESS, align=0.0, width=126))
        self.tree.append_column(self._make_text_column("PID", self.COL_PID, self.COL_PID, align=1.0, width=72))
        self.tree.append_column(self._make_text_column("User", self.COL_USER, self.COL_USER, align=0.0, width=84))
        self.tree.append_column(self._make_text_column("State", self.COL_SOCK_STATE, self.COL_SOCK_STATE, align=0.5, width=92))
        self.tree.append_column(self._make_text_column("CPU", self.COL_CPU_TEXT, self.COL_CPU_VAL, align=1.0, width=66))
        self.tree.append_column(self._make_text_column("Memory", self.COL_MEM_TEXT, self.COL_MEM_VAL, align=1.0, width=86))
        self.tree.append_column(self._make_text_column("Uptime", self.COL_UPTIME, self.COL_UPTIME_VAL, align=1.0, width=76))

        col_cmd = self._make_text_column("Command", self.COL_CMD, self.COL_CMD, align=0.0, width=220, ellipsize=True)
        col_cmd.set_expand(True)
        self.tree.append_column(col_cmd)

        self.scrolled = Gtk.ScrolledWindow()
        self.scrolled.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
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
        self.copy_port_btn = self._make_icon_button("edit-copy-symbolic", "Copy Port")
        self.copy_port_btn.connect("clicked", lambda *_: self._copy_focused_field("port"))
        self.copy_pid_btn = self._make_icon_button("edit-copy-symbolic", "Copy PID")
        self.copy_pid_btn.connect("clicked", lambda *_: self._copy_focused_field("pid"))
        self.copy_cmd_btn = self._make_icon_button("edit-copy-symbolic", "Copy Cmd")
        self.copy_cmd_btn.connect("clicked", lambda *_: self._copy_focused_field("cmd"))
        self.open_dir_btn = self._make_icon_button("folder-open-symbolic", "Open Folder")
        self.open_dir_btn.connect("clicked", lambda *_: self._open_focused_folder())
        for b in (self.test_port_btn, self.copy_port_btn, self.copy_pid_btn, self.copy_cmd_btn, self.open_dir_btn):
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

        self.insp_toggle_btn = Gtk.ToggleButton(label="Inspector")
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

    def _sync_optional_panels(self, *_args: object) -> None:
        self.telemetry_box.set_visible(self.show_telemetry)
        self.inspector_box.set_visible(self.show_inspector)
        self._refresh_install_ui()

    def _build_tools_popover(self) -> Gtk.Popover:
        pop = Gtk.Popover()
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        box.set_border_width(8)

        def add_item(label: str, cb: object) -> Gtk.ModelButton:
            btn = Gtk.ModelButton(text=label)
            btn.connect("clicked", lambda *_: (pop.popdown(), cb()))
            box.pack_start(btn, False, False, 0)
            return btn

        add_item("White (Light) Theme", lambda: self.apply_theme("light"))
        add_item("Dark Theme", lambda: self.apply_theme("dark"))
        add_item("System Theme", lambda: self.apply_theme("system"))
        box.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 4)
        add_item("Toggle Telemetry Bar", self._toggle_telemetry_bar)
        add_item("Toggle Port Inspector (Ctrl+I)", lambda: self.insp_toggle_btn.set_active(not self.show_inspector))
        box.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 4)
        add_item("Export Visible Ports to CSV...", lambda: self.export_snapshot("csv"))
        add_item("Export Visible Ports to JSON...", lambda: self.export_snapshot("json"))
        add_item("Export Visible Ports to Markdown...", lambda: self.export_snapshot("md"))
        box.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 4)
        add_item("Kill All Visible Ports...", self.kill_all_visible)
        box.pack_start(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL), False, False, 4)
        self.menu_install_btn = add_item("Install to App Menu...", self.install_or_uninstall_interactive)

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
        if ctrl and event.keyval in (Gdk.KEY_f, Gdk.KEY_F):
            self.search_entry.grab_focus()
            return True
        if ctrl and event.keyval in (Gdk.KEY_t, Gdk.KEY_T):
            self._cycle_theme()
            return True
        if ctrl and event.keyval in (Gdk.KEY_i, Gdk.KEY_I):
            self.insp_toggle_btn.set_active(not self.show_inspector)
            return True
        if ctrl and event.keyval in (Gdk.KEY_a, Gdk.KEY_A) and not self.search_entry.has_focus():
            self.set_all_visible_checked(True)
            return True
        if event.keyval == Gdk.KEY_F5 or (ctrl and event.keyval in (Gdk.KEY_r, Gdk.KEY_R)):
            self.refresh_tasks()
            return True
        if event.keyval == Gdk.KEY_space and self.tree.has_focus():
            self._toggle_highlighted_checkboxes()
            return True
        if event.keyval == Gdk.KEY_Delete and self.tree.has_focus():
            if self.kill_btn.get_sensitive():
                self.confirm_and_kill_selected()
            return True
        if event.keyval == Gdk.KEY_Escape and self.search_entry.get_text():
            self.search_entry.set_text("")
            return True
        return False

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
        if not self.dialog_open:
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
        sort_iter = self.sort_model.get_iter_from_string(sort_path_str)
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

        def add_item(label: str, cb: object) -> None:
            item = Gtk.MenuItem(label=label)
            item.connect("activate", lambda *_: cb())
            menu.append(item)

        count_suffix = f" ({len(targets)})" if len(targets) > 1 else ""
        add_item(f"Kill Selected{count_suffix}...", lambda: self.confirm_and_kill_selected(tree_kill=False))
        add_item(f"Kill Process Tree{count_suffix}...", lambda: self.confirm_and_kill_selected(tree_kill=True))

        all_paused = all(r.state == "T" for r in targets)
        add_item("Resume (SIGCONT)" if all_paused else "Pause (SIGSTOP)", self.toggle_pause_selected)

        nice_item = Gtk.MenuItem(label="Set Priority (Renice)")
        nice_sub = Gtk.Menu()
        for val, lbl in ((-5, "High (-5)"), (0, "Normal (0)"), (10, "Low (+10)"), (19, "Idle (+19)")):
            sub_item = Gtk.MenuItem(label=lbl)
            sub_item.connect("activate", lambda _w, nv=val: self.renice_selected(nv))
            nice_sub.append(sub_item)
        nice_item.set_submenu(nice_sub)
        menu.append(nice_item)

        menu.append(Gtk.SeparatorMenuItem())
        add_item("Test Connection", self.test_connection_selected)
        add_item("Inspect Details", lambda: self.insp_toggle_btn.set_active(True))
        add_item("Copy Port", lambda: self._copy_focused_field("port"))
        add_item("Copy Endpoint", self._copy_endpoint_selected)
        add_item("Copy PID", lambda: self._copy_focused_field("pid"))
        add_item("Copy Command", lambda: self._copy_focused_field("cmd"))
        add_item("Copy as JSON", self._copy_json_selected)
        add_item("Open Executable Folder", self._open_focused_folder)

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
            for b in (self.test_port_btn, self.copy_port_btn, self.copy_pid_btn, self.copy_cmd_btn, self.open_dir_btn):
                b.set_sensitive(False)
            return

        for b in (self.test_port_btn, self.copy_port_btn, self.copy_pid_btn, self.copy_cmd_btn, self.open_dir_btn):
            b.set_sensitive(True)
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
            self.select_all_cb.set_active(self._are_all_visible_checked())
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
        visible_count = len(self._collect_visible_keys())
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
        if r.key in self.new_keys:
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
        vals = self._format_row_tuple(r)
        args: List[object] = []
        for idx, val in enumerate(vals):
            args.append(idx)
            args.append(val)
        self.store.set(treeiter, *args)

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
        self.filter_model.refilter()
        self._update_subtitle()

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

    def _notify(self, summary: str, body: str) -> None:
        if not self.notify_kill or not HAS_NOTIFY:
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

        GLib.timeout_add(250, lambda: (self.refresh_tasks(), False)[1])

        if sig == signal.SIGTERM and all_target_pids and not errors:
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
