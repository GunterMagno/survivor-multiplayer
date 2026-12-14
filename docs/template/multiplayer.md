# Multiplayer — template-mp-2d

## Status

**Enabled via GodotSteam.** Multiplayer is built into this template using the GodotSteam GDExtension.

## Setup

1. Copy `steam_appid.example.txt` to `steam_appid.txt` and set your Steam App ID (use `480` for Spacewar testing)
2. Enable the **GodotSteam** plugin in **Project Settings > Plugins**
3. Run the game through the Steam client (Steam must be running)

## Architecture

- **Lobby-based:** Host creates a Steam lobby; clients join by lobby ID
- **Server-authoritative:** Lobby owner is the host and authority
- **Transport:** Steam P2P relay (`server_relay = true`) for NAT traversal
- **Peer IDs:** Match Steam user IDs

## Console Commands

| Command | Usage |
|---------|-------|
| `net host` | Create a Steam lobby and host |
| `net join <lobby_id>` | Join a Steam lobby |
| `net status` | Show network status |
| `net leave` | Leave and disconnect |

## Without Steam

If Steam is not available, the game runs in offline mode and multiplayer is disabled.