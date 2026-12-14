# Debug Console — template-mp-2d

## Toggle

Press **F1** or **Backtick** (` `).

## Commands

Same as template-2d plus:

| Command | Usage | Description |
|---------|-------|-------------|
| `net` | `net <host\|join\|status\|leave> [address] [port]` | Steam multiplayer commands |

### `net` Subcommands

| Subcommand | Usage | Description |
|------------|-------|-------------|
| `host` | `net host` | Create a Steam lobby and host |
| `join` | `net join <lobby_id>` | Join a Steam lobby by ID |
| `status` | `net status` | Show network status |
| `leave` | `net leave` | Leave lobby and disconnect |