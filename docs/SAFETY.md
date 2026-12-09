# Safety & Security Model

Linux Port Killer is designed to make destructive actions deliberate, visible,
and reversible where possible.

## 1. Strict User-UID Scoping

- The scanner enumerates only processes whose `/proc/<pid>` ownership matches
  `os.getuid()`.
- Socket ownership comes from the `uid` field in `/proc/net/*`; the UI displays
  the resolved username for every socket, including foreign ones.
- Inode-to-PID mapping relies on reading `/proc/<pid>/fd`, which the kernel
  restricts to the owning user (or root). Foreign-owned ports therefore appear
  with a user but no PID, and the kill buttons stay disabled for them.
- The application never calls `sudo`, `pkexec`, or escalates privileges.

## 2. Protected & Infrastructure Processes

`CRITICAL_NAMES` (session-breaking if killed):

```
systemd, (sd-pam), gnome-shell, gnome-session-binary, gnome-session-ctl,
gdm-wayland-session, gdm-x-session, dbus-daemon, dbus-broker, pipewire,
pipewire-pulse, wireplumber, xwayland, mutter-x11-frames, gnome-keyring-daemon
```

`INFRA_NAMES` extends the list with portals, accessibility buses, input methods,
keyring agents, tracker miners, `bwrap` sandboxes, and similar plumbing.
`INFRA_PREFIXES` covers `gvfs`, `gsd-`, `xdg-desktop-portal`, and `at-spi`.

Behavior:

- **Apps** view hides infrastructure processes.
- **Ports** and **All** views show them with a `[system]` badge.
- Selecting one triggers a warning in the confirmation dialog.

## 3. Ancestor Detection

The app walks `ppid` links from its own PID to PID 1. Any selected process in
that chain is flagged as an ancestor, with a warning that killing it may close
the terminal or the app window itself. The app's own PID is never listed or
signaled.

## 4. Port-Specific Warnings

- Port `22` (SSH): warns that remote login sessions may be terminated.
- Rows without an owner PID cannot be selected for killing.

## 5. Signal Semantics

| Stage | Signal | Target | Reversible? |
| --- | --- | --- | --- |
| Kill | `SIGTERM` (15) | Root PIDs | Yes - app can save and exit |
| Force Kill | `SIGKILL` (9) | All PIDs | No - kernel-enforced |
| Kill Tree | `SIGTERM`/`SIGKILL` | PIDs + descendants | Depends on signal |
| Pause | `SIGSTOP` (19) | All PIDs | Yes - `SIGCONT` |
| Resume | `SIGCONT` (18) | All PIDs | Yes |

The confirmation dialog defaults to **Cancel**, and the survivor dialog
defaults to **Keep Running**.

## 6. Zombie Handling

A terminated process that has not been reaped shows state `Z`. `_is_pid_alive()`
reads `/proc/<pid>/stat`, detects `Z`, and treats it as dead so the survivor
prompt is not raised for unreapable zombies.

## 7. Input & Output Safety

- All dynamic labels are escaped with `GLib.markup_escape_text()` before being
  embedded in Pango markup.
- Signaling uses `os.kill(pid, sig)` and `os.setpriority()` with integer PIDs -
  no shell interpolation, no `kill` subprocess.
- `/proc` content is treated as untrusted: malformed lines, bad hex, and short
  records are skipped rather than raising.
- The Zenity fallback passes data through array arguments, never `eval`.
- Settings and exports are plain JSON/CSV written to user-chosen paths.

## 8. Known Limitations

- Killing processes owned by other users requires elevated privileges and is
  intentionally unsupported.
- `nice` values below 0 require `CAP_SYS_NICE` or `RLIMIT_NICE`; failures are
  reported in a dialog.
- Flatpak's PID namespace hides host processes unless `flatpak-spawn --host`
  bridging is used; prefer AppImage or `.deb`.
- A port may be shared by several processes (`SO_REUSEPORT`); all owners of the
  selected endpoint are shown and signaled.

## 9. What the App Will Never Do

- Run as root or request a password.
- Kill without an explicit confirmation.
- Kill its own process or silently ignore a failed signal.
- Send signals to a PID that was not resolved from the selected row.
- Modify system files outside `~/.local` during installation.
