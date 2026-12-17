# Level Design Document — template-mp-2d

Level layout, progression, and pacing for your 2D multiplayer game.

## 1. Level Overview

| Level | Name | Theme | Objective | Playtime |
|-------|------|-------|-----------|----------|
| demo_2d | 2D Arena | Top-down | Play together, collect coins | ~2 min |
| demo_3d | Medieval Forest Arena | Medieval courtyard and forest | Survive enemy waves and choose upgrades | Endless |

## 2. Level Flow

```
Main Menu ──> Host/Join Lobby ──> Demo Level ──> Leave Lobby
```

## 3. Level Details

### demo_2d

**Theme:** Top-down multiplayer arena

**Objective:** Play together, collect coins, avoid skeleton enemies

**Enemies:** KayKit skeletons (contact damage)

**Pickups:** 5 coins

**Layout notes:** Flat arena with coins around the edges and a skeleton in the center

### demo_3d

**Theme:** Medieval hexagonal courtyard framed by forest and village buildings

**Objective:** Survive escalating skeleton waves and choose an upgrade between waves

**Enemies:** Four skeleton variants that path around the central well and separate while attacking

**Layout notes:** The open, navigable courtyard stays clear for combat; hex grass and a paved road form its floor, while buildings, trees, bushes, and rocks decorate the perimeter.

## 4. Progression

- Level unlock conditions
- Difficulty curve
- Checkpoint placement

## 5. Enemy Placement

| Level | Enemy | Count | Location | Purpose |
|-------|-------|-------|----------|---------|
| demo_2d | Skeleton Warrior | 1 | Center | Contact damage |

## 6. Pickup Placement

| Level | Pickup | Count | Location | Purpose |
|-------|--------|-------|----------|---------|
| demo_2d | Coin | 5 | Around arena | Score points |

## 7. Environmental Hazards

| Hazard | Level | Damage | Placement |
|--------|-------|--------|-----------|
| Skeleton contact | demo_2d | 10 | Center |

## 8. Secrets & Optional Areas

- 
- 

## 9. Level Assets

| Asset | Level | Status | Location |
|-------|-------|--------|----------|
| Skeleton_Warrior.glb | demo_3d | Implemented | `entities/enemies/skeleton_warrior/assets/3d/` |
| coin.svg | demo_2d | Placeholder | `entities/pickups/coin/assets/2d/sprites/` |
| player.svg | demo_2d | Placeholder | `entities/player/assets/2d/sprites/` |

> *Drop level sketches, tilemaps, or reference images in `docs/level-design-doc/images/`.*