# Folder Structure — template-mp-2d

Same as template-2d plus:

```
addons/
  godotsteam/          # GodotSteam GDExtension v4.24 addon
    godotsteam.gdextension
    plugin.cfg
    win64/, win32/, linux64/, osx/, androidarm64/, linuxarm64/, linux32/, editor/
```

Steam files:
- `steam_appid.example.txt` — copy to `steam_appid.txt` with your App ID (gitignored)