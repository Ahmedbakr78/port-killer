# Design System & Interface Guide

Linux Port Killer uses a small, deliberate design system so the GTK app stays
readable in both themes and usable at any window size.

---

## 1. Principles

1. **Information first.** Every pixel should help you find or understand a port.
2. **Two complete themes.** White and Dark are both first-class; System simply
   defers to the desktop.
3. **No visual noise.** Animations are off by default, scrollbars are invisible,
   and rows update in place instead of rebuilding.
4. **Safety is visible.** Destructive actions are red, confirmations focus
   Cancel, and risky targets carry badges and warnings.
5. **Icons carry meaning.** Symbolic icons label views, filters, tools, and
   actions without depending on color alone.
6. **Small screens are real screens.** The layout collapses gracefully down to
   a 340px-wide window.

---

## 2. Palettes

### White (Light)

| Role | Hex | Used for |
| --- | --- | --- |
| Window background | `#f6f8fc` | Main canvas |
| Surface | `#ffffff` | Table, header, dialogs, popovers |
| Surface soft | `#eef2f8` | Telemetry bar, inspector, headers |
| Border | `#dbe3ee` | Dividers and outlines |
| Border strong | `#cbd5e1` | Inputs and table rules |
| Text | `#0f172a` | Primary text |
| Muted text | `#64748b` | Subtitles and metadata |
| Accent | `#2563eb` | Selection, links, primary actions |
| Accent strong | `#1d4ed8` | Pressed accents |
| Success | `#15803d` | New-port badges |
| Warning | `#b45309` | System-process badges |
| Danger | `#dc2626` | Destructive actions |

### Dark (Obsidian)

| Role | Hex | Used for |
| --- | --- | --- |
| Window background | `#0b1020` | Main canvas |
| Surface | `#121a2b` | Table, header, dialogs, popovers |
| Surface soft | `#0f1626` | Telemetry bar |
| Border | `#26334d` | Dividers and outlines |
| Border strong | `#2b3a57` | Inputs and table rules |
| Text | `#e8eef8` | Primary text |
| Muted text | `#93a3bc` | Subtitles and metadata |
| Accent | `#1f6feb` | Selection and primary actions |
| Accent bright | `#38bdf8` | Sparkline and highlights |
| Success | `#3fb950` | New-port badges |
| Warning | `#e3b341` | System-process badges |
| Danger | `#da3633` | Destructive actions |

Both palettes meet WCAG AA contrast for body text on their surfaces.

---

## 3. Typography

- UI text uses the desktop's GTK font.
- Compact sizes: 11px metadata, 12px telemetry and descriptions, 13-14px titles.
- Monospace is used for query previews and shortcut keys.
- Numeric columns (PID, CPU, memory, uptime) are right-aligned; address and
  command columns are left-aligned.

---

## 4. Icons

All icons are GTK symbolic names so they recolor with the theme:

- Views: `network-server-symbolic`, `applications-system-symbolic`,
  `network-transmit-receive-symbolic`.
- Filters: `view-list-symbolic`, `avatar-default-symbolic`,
  `network-wired-symbolic`, `network-workgroup-symbolic`,
  `emblem-ok-symbolic`.
- Actions: `process-stop-symbolic`, `edit-delete-symbolic`,
  `media-playback-pause-symbolic`, `edit-copy-symbolic`,
  `folder-open-symbolic`, `web-browser-symbolic`.
- Tools: `preferences-system-symbolic`, `help-about-symbolic`,
  `preferences-desktop-keyboard-symbolic`, `document-open-recent-symbolic`,
  `system-search-symbolic`.

No emoji are used anywhere in the app or documentation.

---

## 5. Motion

- GTK animations are disabled by default for silent reloads.
- Users can re-enable them in Settings -> Appearance.
- The table updates rows in place; there are no transitions or flashing
  highlights. New rows are marked with a static `[new]` badge (optional).

---

## 6. Scrollbars

Scrollbars are hidden in both themes (app and website) to keep the interface
calm. Scrolling remains available through:

- Mouse wheel,
- Touchpad gestures,
- Touch drag (kinetic scrolling),
- Keyboard Page Up / Page Down / arrows,
- The scroll position is also preserved across refreshes.

---

## 7. Spacing & Shape

- 8px base rhythm for padding and gaps.
- 8-10px corner radius for buttons, entries, chips, and popovers.
- 14px radius for larger cards and dialogs.
- 1px borders; no heavy shadows except detached popovers and the header.

---

## 8. Responsive Layout

The window watches its allocated width and switches between four densities:

| Width | Level | Header | Table columns | Telemetry |
| --- | --- | --- | --- | --- |
| >= 900px | Full | Labels + install + speed | All columns | Full |
| 720-899px | Compact | Icons only for modes | Hides User, State, Uptime | Hides sparkline, swap, load |
| 560-719px | Narrow | No speed combo | Also hides Address, Memory, Protocol | CPU, RAM, ports |
| < 560px | Tiny | Menu + refresh | Also hides Command, CPU | CPU, ports |

The minimum window size is 340x380. Search, kill, and the tools menu are always
available because they are the core workflow.

---

## 9. Theme Application

```
settings.json / --theme / Ctrl+T
            |
            v
    apply_theme(mode)
            |
   +--------+---------+
   |                  |
light/dark        system
   |                  |
   v                  v
Gtk.CssProvider   remove provider
load LIGHT/DARK   reset prefer-dark
add at USER       follow GTK theme
priority
   |
   v
update header radios + sparkline palette
   |
   v
persist to settings.json (unless startup/CLI)
```

The CSS provider is removed and re-added on each switch, so no stale rules
survive a theme change.
