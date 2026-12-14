# Architecture — template-mp-2d

High-level overview of the 2D + GodotSteam multiplayer template.

## Autoloads

| Autoload | File | Responsibility |
|----------|------|----------------|
| LogManager | `core/autoload/logger.gd` | Buffered logging |
| SignalBus | `core/autoload/signal_bus.gd` | Global notifications |
| SettingsManager | `core/autoload/settings_manager.gd` | User settings |
| SaveManager | `core/autoload/save_manager.gd` | Versioned JSON saves |
| AudioManager | `core/autoload/audio_manager.gd` | Audio buses, pooled players |
| UIManager | `core/autoload/ui_manager.gd` | CanvasLayer stacks, UI screens |
| SceneManager | `core/autoload/scene_manager.gd` | Threaded scene loading |
| GameManager | `core/autoload/game_manager.gd` | Session lifecycle |
| NetworkManager | `core/autoload/network_manager.gd` | **Steam-based** lobby host/join/leave, P2P relay |
| DebugConsole | `core/autoload/debug_console.gd` | In-game console with `net` commands |

## Multiplayer (GodotSteam)

- **Addon:** `addons/godotsteam/` (GodotSteam GDExtension v4.24, Windows/Linux/macOS)
- **Transport:** Steam P2P relay (`SteamMultiplayerPeer`)
- **Architecture:** Lobby-based, server-authoritative (lobby owner = host)
- **App ID:** `480` (Spacewar for testing) via `steam_appid.txt` (gitignored)
- **NAT traversal:** `server_relay = true`

## Scene Catalog

Same routes as template-2d (main_menu, demo_2d).

## Rendering

Forward Plus, 1280x720.

## Resource Catalogs

Same as template-2d plus GodotSteam addon in `addons/`.