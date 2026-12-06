# UI preview

See the addon's window outside the game, with sample side quests. It runs the real addon in a
fake WoW (`fakewow.lua`, taken from Spicy Kill Streaks), so what you see is what the code
builds. WoW's own textures are stand-ins (drawn shapes and symbols).

## In your browser

```powershell
node tools\preview\serve.js
```

Then open <http://localhost:5174>, pick a screen from the bar, and click buttons to use them.
Edit the Lua, save, refresh.

Needs **Node** and **Lua 5.1** (`LUA=C:\path\to\lua5.1.exe` in `.env` if it isn't on the PATH).

## Screenshots

```powershell
node tools\preview\shot.js main                    # saved in tools\preview\shots
node tools\preview\shot.js overlay out.png
node tools\preview\shot.js main:classic out.png --crop=400,100,380,510
```

Screens: `main`, `typing`, `linking`, `gold`, `pickcraft`, `pickrep`, `categories`, `chilli`, `overlay`, `settings`; add `:classic` or
`:modern` for another theme. Screenshots need Playwright.

## Fonts

WoW's Friz Quadrata is used if your copy is in `tools/preview/fonts/` (`FRIZQT__.TTF`; git
ignores the folder: it's a commercial font, for local previews only). Otherwise Marcellus
(`fonts-free/`, SIL OFL) stands in. Bangers comes from the addon's own `Media/Fonts`.
