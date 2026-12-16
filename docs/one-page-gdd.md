# One-Page Game Design Summary

Quick pitch document for the survivor multiplayer project.

## Core Concept

**Game title:** Survivor Multiplayer

**Elevator pitch:** A cooperative wave-survival FPS where up to 4 players fight endless waves of enemies in a 3D arena via Steam.

**Genre:** Wave-based co-op survivor FPS

**Target platform:** PC (Steam)

**Players:** Online co-op, up to 4 players (GodotSteam)

## Core Loop

1. Host creates a Steam lobby and up to 3 friends join by lobby ID
2. Wave 1 begins in a closed 3D arena with walls and obstacles
3. Players shoot enemies with firearms; when all enemies die, the wave ends
4. Between waves, each player picks 1 of 3 randomized upgrades while movement is locked
5. Once everyone chooses, a countdown starts the next wave with more enemies and more HP
6. If all players die at the same time, the match ends and results are shown

## Key Features

- Up to 4-player online co-op via Steam (GodotSteam)
- First-person view with 3D characters and enemies
- Wave-based survival with scaling difficulty (+10% enemies and +10% HP per extra player)
- Three randomized upgrade options between waves; each upgrade has a cap
- Weapons: pistol, shotgun, and machine gun unlocked by individual kill counts, each with its own magazine and infinite reserve ammo
- Host-authoritative hitscan shooting: walls block shots, teammates cannot be hit, and tracers start at the weapon muzzle
- Overhead spectator camera above the level while dead, before respawning
- Score based on damage dealt to enemies, not kill count
- Local records with post-match summary and historical leaderboard

## Controls (summary)

| Input | Action |
|-------|--------|
| WASD / Left stick | Move |
| Mouse / Right stick | Aim |
| Click / hold / Trigger | Shoot |
| R / Controller button | Reload |
| 1 / 2 / 3 / D-pad | Switch weapon |
| TAB | Show scoreboard |
| P / Start | Pause |

## Art & Audio Direction

- **Visual style:** 3D arena and characters, viewed in first person
- **Placeholder 3D models** for characters and enemies
- **Placeholder audio** for gunfire, hits, and UI

## Success Criteria

- Two players connected and surviving waves together via Steam
- All weapon types and upgrade options implemented
- Local records saving and displaying correctly
- Match end conditions and post-match summary working

---
> *Tip: Keep this under one page. If it grows, move details into `gdd/gdd.md`*
