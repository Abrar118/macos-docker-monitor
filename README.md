# Docker Monitor for macOS

Lightweight SwiftUI menu bar app (`DockerMonitor.app`) matching the GNOME Shell `docker-monitor@abrar.dev` design: live container counts, resource stats, images, volumes, disk summary, Start/Stop/Restart/Logs controls, and LazyDocker launch. Works seamlessly with OrbStack and Docker Desktop, and launches LazyDocker or logs in your default or selected terminal (Ghostty, kitty, iTerm2, WezTerm, Alacritty, Warp, Terminal.app, or custom).

## Requirements

- macOS 14 (Sonoma) or newer
- OrbStack or Docker Desktop (`docker` CLI)
- Optional: `lazydocker`

## Build & Run

```bash
swift test
./scripts/bundle.sh
open dist/DockerMonitor.app
```

To install into Applications:

```bash
cp -R dist/DockerMonitor.app /Applications/
```
