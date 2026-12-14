# Addons

This folder is intentionally empty. The template has no plugins and no GUT installation.

## Adding GUT later

1. Download GUT 9.6.1 (or newer for Godot 4.8) from its releases page.
2. Copy the `addons/gut` folder here.
3. Enable **GUT** in **Project Settings > Plugins**.
4. Follow `docs/testing.md` for test layout, headless runs and CI.

## Guidelines

- Commit addons you depend on so CI can run without network access.
- Check the addon's license before shipping.
- Prefer editor plugins that are compatible with Godot 4.8.
- Do not commit generated caches inside addons (`.godot/`, temporary files).
- Remove unused addons; they still affect import time and editor startup.

The template is designed to work without any addon. Add one only when it removes real work.
