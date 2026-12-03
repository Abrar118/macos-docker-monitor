# Docker Monitor for macOS

Lightweight SwiftUI menu bar and Dynamic Island app (`DockerMonitor.app`) matching the GNOME Shell `docker-monitor@abrar.dev` design: live container counts, resource stats, images, volumes, disk summary, Start/Stop/Restart/Logs controls, LazyDocker launch, and an interactive Dynamic Island anchored seamlessly to the MacBook built-in camera notch alongside a compact status icon in the menu bar. Works seamlessly with OrbStack and Docker Desktop, and launches LazyDocker or logs in your default or selected terminal (Ghostty, kitty, iTerm2, WezTerm, Alacritty, Warp, Terminal.app, or custom).

## Features

- **Dynamic Island (Built-in Notch):** Automatically hugs the MacBook built-in display camera cutout and coexists side-by-side with `AIUsageMonitor.app` (`Auto (Coexist)` places Docker on the right and AI Usage on the left, or wraps both sides when running solo).
- **Menu Bar Icon:** Keeps a compact status-tinted Docker icon in the menu bar (with an option in Settings to include the container count text).
- **OrbStack & Docker Desktop:** Live stats, container controls, images, volumes, disk usage, and terminal-agnostic LazyDocker/logs launch.

## Requirements

- macOS 14 (Sonoma) or newer
- OrbStack or Docker Desktop (`docker` CLI)
- Optional: `lazydocker`

## Build & Run

```bash
swift test
./scripts/bundle.sh
open dist.noindex/DockerMonitor.app
```

To install into Applications:

```bash
cp -R dist.noindex/DockerMonitor.app /Applications/
```
