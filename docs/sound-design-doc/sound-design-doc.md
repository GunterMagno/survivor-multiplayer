# Sound Design Document — template-mp-2d

Music and sound effects design for your 2D multiplayer game.

## 1. Audio Buses

| Bus | Purpose | Volume |
|-----|---------|--------|
| Master | Overall output | |
| Music | Background music | |
| SFX | Sound effects | |
| UI | User interface sounds | |
| Voice | Dialogue / voiceover | |

## 2. Music

| Track | Context | Loop | Style |
|-------|---------|------|-------|
| | Main menu | | |
| | Gameplay | | |
| | Game over | | |

## 3. Sound Effects

| SFX | Trigger | Volume | Pitch variation |
|-----|---------|--------|-----------------|
| ui_click | Menu button click | | |
| ui_hover | Menu hover | | |
| coin_pickup | Coin collected | | |
| hurt | Player damaged | | |
| player_join | Player joins lobby | | |
| player_leave | Player leaves lobby | | |

## 4. Audio Implementation

- **Pool sizes:** SFX 8, UI 4, Music 2
- **Music crossfade:** 0.8 seconds
- **3D positional audio:** No (2D only)
- **Doppler:** No

## 5. Implementation Notes

- All audio events defined in `data/audio/audio_bank.tres`
- AudioManager handles pooling and bus routing
- SettingsManager controls per-bus volume

## 6. Asset List

| File | Format | Source | Location |
|------|--------|--------|----------|
| ui_click.wav | WAV | Placeholder | `shared/assets/audio/ui/` |
| ui_hover.wav | WAV | Placeholder | `shared/assets/audio/ui/` |
| coin_pickup.wav | WAV | Placeholder | `shared/assets/audio/sfx/` |
| hurt.wav | WAV | Placeholder | `shared/assets/audio/sfx/` |

> *Replace placeholder WAV files with your own sounds.*