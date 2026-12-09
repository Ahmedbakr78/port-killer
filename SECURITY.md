# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| 1.0.x | Yes |

## Reporting a Vulnerability

Please do not open a public issue for security problems. Instead, use GitHub's
private vulnerability reporting on the repository
(https://github.com/Ahmedbakr78/port-killer/security/advisories/new) or email
the maintainer with:

- A description of the issue and its impact.
- Steps to reproduce or a proof of concept.
- The affected version and your distribution / display server.

You can expect an acknowledgement within a few days. Once confirmed, a fix
will be prepared and released, and you will be credited unless you prefer to
remain anonymous.

## Security Model

- The app never runs as root and never calls `sudo`; it only maps sockets to
  processes owned by the current UID.
- No shell interpolation is used for signaling - PIDs are passed directly to
  `os.kill()` and `os.setpriority()`.
- Dynamic text is escaped with `GLib.markup_escape_text()` before Pango markup.
- Settings are stored as plain JSON in `~/.config/port-killer/settings.json`
  and contain no credentials.
- `/proc` data is treated as untrusted input: parsing is defensive and skips
  malformed lines.
