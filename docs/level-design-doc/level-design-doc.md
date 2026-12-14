# Level Design Document — template-mp-2d

Level layout, progression, and pacing for your 2D multiplayer game.

## 1. Level Overview

| Level | Name | Theme | Objective | Playtime |
|-------|------|-------|-----------|----------|
| demo_2d | 2D Arena | Top-down | Play together, collect coins | ~2 min |

## 2. Level Flow

```
Main Menu ──> Host/Join Lobby ──> Demo Level ──> Leave Lobby
```

## 3. Level Details

### demo_2d

**Theme:** Top-down multiplayer arena

**Objective:** Play together, collect coins, avoid slime

**Enemies:** Slime (contact damage)

**Pickups:** 5 coins

**Layout notes:** Flat arena with coins around the edges and slime in the center

## 4. Progression

- Level unlock conditions
- Difficulty curve
- Checkpoint placement

## 5. Enemy Placement

| Level | Enemy | Count | Location | Purpose |
|-------|-------|-------|----------|---------|
| demo_2d | Slime | 1 | Center | Contact damage |

## 6. Pickup Placement

| Level | Pickup | Count | Location | Purpose |
|-------|--------|-------|----------|---------|
| demo_2d | Coin | 5 | Around arena | Score points |

## 7. Environmental Hazards

| Hazard | Level | Damage | Placement |
|--------|-------|--------|-----------|
| Slime contact | demo_2d | 1 | Center |

## 8. Secrets & Optional Areas

- 
- 

## 9. Level Assets

| Asset | Level | Status | Location |
|-------|-------|--------|----------|
| slime.svg | demo_2d | Placeholder | `entities/enemies/slime/assets/2d/sprites/` |
| coin.svg | demo_2d | Placeholder | `entities/pickups/coin/assets/2d/sprites/` |
| player.svg | demo_2d | Placeholder | `entities/player/assets/2d/sprites/` |

> *Drop level sketches, tilemaps, or reference images in `docs/level-design-doc/images/`.*