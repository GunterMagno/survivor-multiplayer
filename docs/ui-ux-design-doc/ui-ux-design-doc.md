# UI/UX Design Document — template-mp-2d

Menus, HUD, and user experience design for your 2D multiplayer game.

## 1. Screen Flow

```
Main Menu ──> Host/Join ──> Gameplay ──> Pause ──> Settings
                    │              │
                    └──> Continue ─┘
```

## 2. Screens

| Screen | Purpose | Layer | Modal |
|--------|---------|-------|-------|
| Main menu | Start, continue, settings, quit | Menu (20) | No |
| HUD | Score, health, coins, network status | HUD (10) | No |
| Pause menu | Resume, save, load, settings, menu | Menu (20) | Yes |
| Save menu | Save/load/delete slots | Modal (20) | Yes |
| Settings | Audio, video, language | Menu (20) | Yes |
| Debug console | Developer commands (incl. net) | Debug (100) | No |

## 3. UI Elements

| Element | Type | States | Location |
|---------|------|--------|----------|
| Button | Button | Normal, hover, pressed, disabled | |
| Slider | HSlider | Normal, dragged | |
| CheckButton | CheckButton | On, off | |
| Label | Label | Static, dynamic | |
| Toast | PanelContainer | Fade in/out | |

## 4. HUD Layout

- Score: top-left
- Health: top-left below score
- Coins: top-left below health
- Network status: top-right (to be added)

## 5. Theme

- **Theme resource:** `ui/theme/theme.tres`
- **Default font size:** 16
- **Colors:** Defined in theme

## 6. Input Handling

- `ui_accept`: Confirm, select
- `ui_cancel`: Back, close menu
- `ui_up` / `ui_down`: Navigate menus
- `ui_left` / `ui_right`: Adjust sliders

## 7. Accessibility

- Colorblind-friendly palette
- Scalable UI (anchor presets)
- Keyboard navigation
- Screen reader support (planned)

## 8. Asset List

| Asset | Purpose | Location |
|-------|---------|----------|
| Font | UI text | `shared/assets/fonts/` |
| Icons | Buttons, HUD | `docs/ui-ux-design-doc/images/` |

> *Drop UI mockups, network status designs, and screenshots in `docs/ui-ux-design-doc/images/`.*