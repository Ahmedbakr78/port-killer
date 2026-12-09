#!/usr/bin/env bash
# User-local installer wrapper for Linux Port Killer (no root required).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PORT_KILLER_SCRIPT="${SCRIPT_DIR}/port-killer.sh"

usage() {
    cat <<'EOF'
Usage: install.sh [OPTIONS]

Install or uninstall Linux Port Killer for the current user.

Options:
  --install     Install to ~/.local/bin/port-killer and add a desktop menu entry (default)
  --uninstall   Remove installed binary and desktop menu entry
  -h, --help    Show this help message and exit
EOF
}

ACTION="--install"
for arg in "$@"; do
    case "$arg" in
        --install)
            ACTION="--install"
            ;;
        --uninstall)
            ACTION="--uninstall"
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

if [[ ! -x "$PORT_KILLER_SCRIPT" ]]; then
    echo "Error: Could not find executable ${PORT_KILLER_SCRIPT}" >&2
    exit 1
fi

exec "$PORT_KILLER_SCRIPT" "$ACTION"
