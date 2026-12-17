# Game Design Document (GDD) — Survivor Multiplayer

Full design document for the survivor multiplayer project.

## 1. Overview

| Field | Value |
|-------|-------|
| Game title | Survivor Multiplayer |
| Genre | Wave-based Co-op Survivor FPS |
| Target platform | PC (Steam) |
| Target audience | Fans of co-op shooters and survivor games |
| Estimated playtime | Indefinite (wave-based survival) |
| Team size | Small indie team |
| Engine | Godot 4.8 |

## 2. Concept

### Elevator pitch

A cooperative wave-survival FPS where up to 4 players fight endless waves of enemies in a 3D arena via Steam.

### High concept

Up to 4 players cooperate in a closed 3D arena. Players experience the game in first person, with only their weapon visible; teammates see their character models. Between waves, each player chooses 1 of 3 randomized upgrades. Score is based on damage dealt to enemies. Difficulty scales with player count.

### Unique selling points

- Up to 4-player online co-op via Steam (GodotSteam)
- 3D character models for players and enemies
- Wave-based survival with scaling difficulty (+10% enemies and +10% HP per extra player)
- Randomized upgrade selection between waves (pick 1 of 3)
- Score based on damage dealt, not kill count
- Local records with post-match summary and historical leaderboard

## 3. Gameplay

### Core loop

1. Host creates a Steam lobby; up to 3 clients join by lobby ID
2. Wave 1 begins 10 seconds after the match loads in a closed 3D arena
3. Players shoot enemies with firearms; when all enemies die, the wave ends
4. Between waves, each player picks 1 of 3 randomized upgrades while movement is locked
5. Once everyone has chosen, a 10-second countdown starts the next wave
6. If all players die simultaneously, the match ends and results are shown

### Player actions

| Action | Input | Description |
|--------|-------|-------------|
| Move | WASD / Left stick | Move the player |
| Aim / Shoot | Mouse (left button; hold to fire) / Right stick + trigger | Aim and fire weapon |
| Reload | R / Controller button | Reload current weapon |
| Switch weapon | 1 / 2 / 3 / D-pad | Switch between weapons |
| Scoreboard | TAB | Show match statistics |
| Pause | P / Start | Pause game |

### Game mechanics

- Weapons: Players start with a pistol. Shotgun and machine gun are unlocked individually per player by killing enemies.
- Ammo: Infinite reserve ammo, but each weapon has its own magazine and must be reloaded separately. Magazines persist when switching weapons, and players can move while reloading.
- Shooting: Host-authoritative paper-style projectiles travel from the weapon muzzle, are blocked by walls, and deal damage only on impact. Firearm rounds look like folded cardboard darts; ranged enemies launch origami sparks. Projectiles never damage teammates, and shots keep their muzzle flash and spread.
- Health: Base 100 HP. Health only regenerates through upgrades or the between-wave upgrade menu (not automatic over time).
- Death: While dead, the player watches the other players from an overhead camera above the level and respawns after a short delay (currently 3 seconds). If all players die at the same time, the match ends.
- Upgrades: Between waves, 3 randomized upgrade options appear; each player picks 1. Each upgrade has a cap (maximum times it can be taken).
- Score: Points are awarded for damage dealt to enemies, not for kill count.
- Enemy scaling: +10% enemy count and +10% enemy HP for each additional player beyond the first.
- Wave scaling: the first wave has 5 enemies and each later wave adds 2. Enemy HP also increases by 10% per wave. Both player-count and wave scaling are rounded up to whole enemies/HP.

### Initial upgrade pool

| Upgrade | Effect | Maximum stacks |
|---------|--------|----------------|
| Vitality | +25 maximum HP and heal 25 HP | 15 |
| Weapon Power | +10% weapon damage, up to 3x | 20 |
| Mobility | +10% movement speed, up to 2x | 10 |
| Rapid Fire | +10% fire rate, up to 2x | 10 |
| Armor | -10% contact damage, up to 50% reduction | 5 |
| Piercing Rounds | +1 projectile penetration, up to 5 | 3 |
| Recovery | Restore up to 25 HP | 999 |

### Win / lose conditions

**Win:** Survive as many waves as possible (endless survival; high score chase).

**Lose:** All players die simultaneously in the same wave.

## 4. World & Levels

### World overview

Closed 3D arena with walls and interior obstacles (crates, pillars, etc.).

### Level list

| Level | Name | Objective | Unlock condition |
|-------|------|-----------|------------------|
| arena_01 | Closed Arena | Survive waves | Start |

### Progression

- Waves increase in difficulty over time
- Weapon unlocks via individual kill counts
- Upgrade choices between waves

## 5. Characters & Entities

### Player

- Health: 100 HP
- View: First-person (weapon only visible)
- Character model: Choose Knight, Barbarian, Mage, or Rogue in the lobby; each choice is exclusive per lobby.
- Animation: Teammates see the selected character animate while moving, firing, and dying.
- Controls: Keyboard and gamepad supported

### Enemies

Enemies use 3D models and animations.

| Enemy | HP | Damage | Behavior |
|-------|----|--------|----------|
| Melee | 50 | 10 | Approaches player and deals contact damage |
| Ranged | 30 | 5 | Launches a visible projectile at the player from distance |
| Tank | 150 | 20 | Slow movement, high HP, strong melee attacks |

### NPCs

- None planned for v1

## 6. User Interface

### HUD elements

- Score (damage dealt)
- Health
- Ammo in magazine
- Network status

### Menus

- Main menu
- Lobby
- In-game upgrade menu
- Pause menu
- Scoreboard
- Post-match summary
- Local records leaderboard

## 7. Audio

### Music

TBD

### SFX

- gunfire
- hit
- ui_click
- ui_hover

## 8. Technical Requirements

- Godot 4.8
- Forward Plus renderer
- GodotSteam GDExtension
- Steam client running
- Steam App ID (480 for testing)
- Save system: JSON (local records)
- Input: Keyboard and gamepad

## 9. Milestones

| Milestone | Target date | Deliverable |
|-----------|-------------|-------------|
| Prototype | | Core loop playable (1 player, 1 wave, shooting) |
| Vertical slice | | Two players connected via Steam |
| Beta | | All features implemented (upgrades, weapons, records) |
| Release | | Game shipped |

## 10. Appendix

- References
- Inspiration games
- Asset list
