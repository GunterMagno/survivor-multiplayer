# Entities

Gameplay entities are feature folders. The template includes three working examples and placeholders for common categories.

## Categories

| Folder | Purpose |
| --- | --- |
| `player/` | Player-controlled actors; 2D and 3D variants |
| `enemies/` | Hostile actors; `slime/` is the reference implementation |
| `npcs/` | Friendly or neutral characters |
| `pickups/` | Collectibles; `coin/` is the reference implementation |
| `projectiles/` | Bullets, arrows, thrown objects |
| `interactables/` | Doors, chests, switches, signs |
| `props/` | Decorative or physics props |
| `hazards/` | Spikes, lava, damage zones |
| `spawners/` | Enemy/item spawn points and wave logic |

The placeholder folders contain only `.gitkeep`. Delete the ones you do not use; nothing in the template references them.

## Folder shape

```text
entities/enemies/slime/
├── slime_2d.gd
├── slime_2d.tscn
├── slime_3d.gd
├── slime_3d.tscn
└── assets/
    ├── 2d/
    │   └── sprites/slime.svg
    └── 3d/
```

Rules:

- One feature folder per entity, flat inside it.
- No `scenes/` or `scripts/` subfolders.
- `_2d` / `_3d` suffixes when both dimensions exist.
- Assets live under `assets/2d/` and `assets/3d/`.
- Shared assets go to `shared/assets/`.
- Tunable stats go to `data/entities/` as `.tres` resources.

## Included examples

| Entity | Scenes | Script class | Group |
| --- | --- | --- | --- |
| Player | `player_2d.tscn`, `player_3d.tscn` | `Player2D`, `Player3D` | `player` |
| Coin | `pickups/coin/coin_2d.tscn`, `coin_3d.tscn` | `Coin2D`, `Coin3D` | `coin` |
| Slime | `enemies/slime/slime_2d.tscn`, `slime_3d.tscn` | `Slime2D`, `Slime3D` | `slime` |

### Player

- 2D: `CharacterBody2D`, clamped to the viewport, no gravity.
- 3D: `CharacterBody3D`, clamped to a 16x16 area, no gravity or jump.
- Both read `data/entities/player_stats.tres`.
- Both expose `get_player_position_array()` and `set_player_position_array()` for saves.
- Both add a `HealthComponent` child.

### Coin

- `Area2D` / `Area3D` with a `coin_id` export.
- Emits `collected(coin_id)` when a node in the `player` group enters.
- The level removes the coin and updates `GameSession`.

### Slime

- `Area2D` / `Area3D` with `contact_damage` from `data/entities/slime_stats.tres`.
- Emits `touched_player(damage)` when the player enters.
- The level applies damage unless god mode is active.

## Collision layers

Both 2D and 3D use the same layer names from `project.godot`:

| Layer | Name | Bit value | Used by |
| --- | --- | --- | --- |
| 1 | `world` | 1 | Ground, walls |
| 2 | `player` | 2 | Player body |
| 3 | `enemies` | 4 | Slime and other enemies |
| 4 | `pickups` | 8 | Coins and items |
| 5 | `interactables` | 16 | Doors, chests, triggers |

Current demo setup:

- Player: layer `2`, mask `1` (collides with world only).
- Coin: layer `8`, mask `2` (detects the player).
- Slime: layer `4`, mask `2` (detects the player).
- 3D ground: layer `1`, mask `2`.

Keep masks minimal. If you add walls for the 2D demo, give them layer `1` and let the player collide with them.

## Groups

| Group | Members |
| --- | --- |
| `player` | Player 2D/3D |
| `coin` | Coin 2D/3D |
| `slime` | Slime 2D/3D |

Gameplay code uses groups for broad queries (`get_tree().get_first_node_in_group(&"player")`). Prefer direct references for known children.

## Stats resources

`data/entities/*.tres` use `shared/resources/entity_stats.gd`:

| Field | Meaning |
| --- | --- |
| `display_name` | Human-readable name |
| `max_health` | Health for entities with a health component |
| `move_speed_2d` | Pixels per second |
| `move_speed_3d` | World units per second |
| `contact_damage` | Damage dealt on contact |
| `score_value` | Optional score reward |

Extend `EntityStats` or create a new resource class in `shared/resources/` when an entity needs more data. Keep instances in `data/entities/`.

## Adding a 2D/3D enemy

```text
entities/enemies/bat/
├── bat_2d.gd
├── bat_2d.tscn
├── bat_3d.gd
├── bat_3d.tscn
└── assets/
    ├── 2d/sprites/bat.svg
    └── 3d/
```

1. Copy the slime pattern or build the scenes from scratch.
2. Add `data/entities/bat_stats.tres`.
3. Add `bat` to the collision layer table if it needs a new category.
4. Place instances in the demo levels only if you want them in the template demo.
5. If the enemy should affect saves, update `GameSession` and the level controller.

## Shared components

Reusable gameplay nodes live in `shared/components/`:

| Component | Purpose |
| --- | --- |
| `HealthComponent` | Health, damage, heal, death signal |
| `HurtboxComponent` | Forwards damage to a health component |
| `InteractionComponent` | Emits `interacted(actor)` for interactables |

Attach them as children; they contain no rendering and no scene-specific logic.

## Cleanup checklist

When removing an entity:

1. Delete its folder under `entities/`.
2. Delete its `.tres` under `data/entities/`.
3. Remove instances from `gameplay/demo_level/*.tscn`.
4. Remove references from level scripts, groups or saves.
5. Remove audio events or UI references that only served that entity.
