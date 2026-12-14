# Technical Design Document — template-mp-2d

Architecture, systems, and engine design for your Godot 4.8 2D + Steam multiplayer project.

## 1. Architecture Overview

### High-level diagram

```text
GameManager ──> SceneManager ──> SceneCatalog
     │               ├────────> LoadingScreen
     ├───────────> UIManager ──> UICatalog ──> screens
     ├───────────> SaveManager ─> SaveData / SaveStorage
     ├───────────> AudioManager ─> AudioBank
     ├───────────> SettingsManager
     ├───────────> SignalBus
     └───────────> LogManager
     └───────────> NetworkManager (Steam-based)
```

### Autoloads

| Autoload | File | Responsibility |
|----------|------|----------------|
| LogManager | `core/autoload/logger.gd` | Buffered logging |
| SignalBus | `core/autoload/signal_bus.gd` | Global notifications |
| SettingsManager | `core/autoload/settings_manager.gd` | User settings |
| SaveManager | `core/autoload/save_manager.gd` | Versioned JSON saves |
| AudioManager | `core/autoload/audio_manager.gd` | Audio buses, pools |
| UIManager | `core/autoload/ui_manager.gd` | CanvasLayer stacks, UI screens |
| SceneManager | `core/autoload/scene_manager.gd` | Threaded scene loading |
| GameManager | `core/autoload/game_manager.gd` | Session lifecycle |
| NetworkManager | `core/autoload/network_manager.gd` | Steam lobby host/join/leave, P2P relay |
| DebugConsole | `core/autoload/debug_console.gd` | In-game console with `net` commands |

## 2. Rendering

- **Renderer:** Forward Plus
- **Viewport:** 1280x720, stretch mode canvas_items, aspect expand
- **2D:** Works in Forward Plus renderer

## 3. Physics Layers

| Layer | Name | Bit | Used by |
|-------|------|-----|---------|
| 1 | world | 1 | Ground, walls |
| 2 | player | 2 | Player body |
| 3 | enemies | 4 | Enemies |
| 4 | pickups | 8 | Coins, items |
| 5 | interactables | 16 | Doors, chests |

## 4. Save System

- **Format:** Versioned JSON
- **Location:** `user://saves/slot_XX.json`
- **Slots:** 0 (autosave), 1-3 (manual)
- **Integrity:** SHA-256 checksum, atomic writes, backups

## 5. Input

| Action | Keys |
|--------|------|
| move_left | A, Left |
| move_right | D, Right |
| move_up | W, Up |
| move_down | S, Down |
| pause | P |
| debug_console | F1, Backtick |
| interact | E |

## 6. Folder Structure (feature-first)

```
entities/         # 2D entities only
ui/               # screens, theme, components
gameplay/         # demo_level_2d only
core/             # autoload managers (incl. Steam NetworkManager)
shared/           # components, resources, assets
addons/           # godotsteam GDExtension addon
data/             # .tres resource instances
docs/             # documentation (generic + template-specific)
```

## 7. Dependencies

- Godot 4.8 (official)
- GodotSteam GDExtension v4.24 (in `addons/godotsteam/`)
- Steam client running for multiplayer
- No GUT, no CI (documented how to add later)

## 8. Known Limitations

- `.tscn` and `.tres` files are handcrafted; first editor import may need small fixes
- No 3D content included
- Steam required for multiplayer testing