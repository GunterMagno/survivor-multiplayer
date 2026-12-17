# Entities

Gameplay entities are feature folders. The template includes three working examples and placeholders for common categories.

## Categories

| Folder | Purpose |
| --- | --- |
| `player/` | Player-controlled actors; 2D and 3D variants |
| `enemies/` | Hostile actors; each enemy has its own feature folder |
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
entities/enemies/skeleton_warrior/
├── skeleton_warrior_3d.gd
├── skeleton_warrior_3d.tscn
└── assets/3d/Skeleton_Warrior.glb
```

Rules:

- One feature folder per entity, flat inside it.
- No `scenes/` or `scripts/` subfolders.
- `_2d` / `_3d` suffixes when both dimensions exist.
- Assets live under `assets/2d/` and `assets/3d/`.
- Enemy-specific assets stay in that enemy's folder; only genuinely shared assets go to `shared/assets/`.
- Tunable stats go to `data/entities/` as `.tres` resources.

## Included examples

| Entity | Scenes | Script class | Group |
| --- | --- | --- | --- |
| Player | `player_2d.tscn`, `player_3d.tscn` | `Player2D`, `Player3D` | `player` |
| Coin | `pickups/coin/coin_2d.tscn`, `coin_3d.tscn` | `Coin2D`, `Coin3D` | `coin` |
| Skeleton enemies | `enemies/skeleton_{warrior,rogue,minion,mage}/*_3d.tscn` | `SkeletonWarrior3D`, `SkeletonRogue3D`, `SkeletonMinion3D`, `SkeletonMage3D` | `enemy` |

### Player

- 2D: `CharacterBody2D`, clamped to the viewport, no gravity.
- 3D: `CharacterBody3D`, clamped to a 16x16 area, no gravity or jump.
- Both read `data/entities/player_stats.tres`.
- Both expose `get_player_position_array()` and `set_player_position_array()` for saves.
- Both add a `HealthComponent` child.
- In the lobby, players choose Knight, Barbarian, Mage, or Rogue; the host reserves each choice for one peer.
- Remote players show their selected model and play idle, running, item-use, and death animations.
- Player models and their animation clips live in `player/characters/<character>/assets/3d/`.

### Coin

- `Area2D` / `Area3D` with a `coin_id` export.
- Emits `collected(coin_id)` when a node in the `player` group enters.
- The level removes the coin and updates `GameSession`.

### Skeleton enemies

- `Area3D` scenes use their own KayKit GLB model and `data/entities/skeleton_stats.tres`.
- Emit `touched_player(body, damage)` when the player enters.
- The level applies damage unless god mode is active.
- Skeletons play idle, hit, and death animations from their own animation assets.

## Collision layers

Both 2D and 3D use the same layer names from `project.godot`:

| Layer | Name | Bit value | Used by |
| --- | --- | --- | --- |
| 1 | `world` | 1 | Ground, walls |
| 2 | `player` | 2 | Player body |
| 3 | `enemies` | 4 | Skeletons and other enemies |
| 4 | `pickups` | 8 | Coins and items |
| 5 | `interactables` | 16 | Doors, chests, triggers |

Current demo setup:

- Player: layer `2`, mask `1` (collides with world only).
- Skeleton enemies: layer `4`, mask `2` (detects the player).
- 3D ground: layer `1`, mask `2`.

Keep masks minimal. If you add walls for the 2D demo, give them layer `1` and let the player collide with them.

## Groups

| Group | Members |
| --- | --- |
| `player` | Player 2D/3D |
| `coin` | Coin 2D/3D |
| `enemy` | Skeleton enemy variants |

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

## Adding a 3D enemy

```text
entities/enemies/bat/
├── bat_3d.gd
├── bat_3d.tscn
└── assets/3d/
```

1. Copy a skeleton enemy's scene/script pattern or build the scene from scratch.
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

## Wave enemies

`gameplay/demo_level/enemy_spawn.gd` is the host-authoritative spawner. Call
`begin_wave(wave, player_count)` once the previous wave is cleared; spawned
enemy nodes are replicated with matching names on every peer. Its static
scaling helpers calculate the per-wave count and health.

`gameplay/demo_level/wave_manager.gd` owns the match phases and per-player
upgrade choices. Enemies use `NavigationAgent3D` to pursue the nearest living
player, and `SkeletonEnemy3D.State` exposes their idle, chase, attack, hit, and
dead states.

## Cleanup checklist

When removing an entity:

1. Delete its folder under `entities/`.
2. Delete its `.tres` under `data/entities/`.
3. Remove instances from `gameplay/demo_level/*.tscn`.
4. Remove references from level scripts, groups or saves.
5. Remove audio events or UI references that only served that entity.
