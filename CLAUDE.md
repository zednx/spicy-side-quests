# Spicy Side Quests: working notes for Claude

A WoW Forever addon (in-game side quest/todo list) with optional markdown sync, through a companion script (PowerShell or Node) or an Obsidian plugin.


**Read `docs/wowf-notes.md` first** when working on the addon: everything learned about WoW Forever (blocked APIs, secret values, addon-message limits, family names, protected actions, UI quirks) and the Spicy suite's conventions. Add to it when something new is verified in game.

## Layout

| Path | What |
|---|---|
| `SpicySideQuests/` | The addon (Lua). Interface 16001. Only this folder ships to CurseForge. `Track.lua`: tracked goals (`item <id> <count>`, `gold <amount>`, `rep <faction> <1-8>`, `currency <id> <amount>`, `skill <skillLine> <level>`, `craft <recipe> <count>`; the same `cleanTrack` rule in Lua, TS and PowerShell). Recipes are read from the open profession window into `db.recipes` / `db.known[GUID]`. |
| `companion/src/` | Sync engine + Node CLI (TypeScript, no runtime deps, runs with `node src/index.ts`). |
| `companion/powershell/` | PowerShell edition of the CLI: must behave the same as the Node one and share config/state files. |
| `desktop/` | Windows desktop app (Tauri 2: Rust file commands in `src-tauri/`, web UI in `src/` bundled with esbuild). Uses the engine through the `Fsys` interface in `companion/src/engine.ts`. |
| `obsidian-plugin/` | Obsidian plugin. Bundles the engine from `companion/src` with esbuild. Its manifest is `manifest.json` at the repo root. Its releases are published in its own repo, **zednx/spicy-side-quests-obsidian** (BRAT installs the highest-versioned release, which here is always an addon one), by `obsidian-release.yml` with the `PLUGIN_REPO_TOKEN` secret, which also copies the plugin's source there (`obsidian-plugin/`, `companion/src/`); that repo's README is `obsidian-plugin/release-repo/README.md`. See `docs/obsidian.md`. |
| `tools/preview/` | The window outside the game (see its README): `node tools/preview/shot.js <screen> [out.png] [--crop=x,y,w,h]` (screens: `main`, `typing`, `linking`, `gold`, `pickcraft`, `pickrep`, `categories`, `chilli`, `overlay`, `settings`, add `:classic`/`:modern`) and `node tools/preview/serve.js` (localhost:5174). `scene.lua` runs the real addon with sample side quests in `fakewow.lua` (taken from Spicy Kill Streaks' smoke test, it records how things are drawn); `render.js` lays it out in Chromium. `tools/preview/fonts/` (WoW's Friz, local only) is git-ignored: never commit it. **Use it to check a UI change and to send the user screenshots.** |
| `scripts/` | `bump-version.sh`, `check-version.sh`, `check-release.sh`, `curseforge-upload.sh`. |

Themes live in `SpicySideQuests/Theme.lua`: `spicy` (default, Spicy Kill Streaks' look: Bangers from `Media/Fonts`), `classic` and `modern`. Widgets register a style function and are restyled live; its third argument is `t.flat` (our flat controls, Spicy and Modern).

## Tests (run before pushing)

```bash
lua5.1 tests/run.lua                                   # addon
cd companion && npm test && npx tsc --noEmit -p .      # engine + Node CLI
cd obsidian-plugin && npm run build && npm test        # plugin (typecheck: npm run typecheck)
cd desktop && npm test && npm run typecheck              # desktop app (UI smoke: node build.mjs && node test/ui-smoke.mjs)
pwsh companion/powershell/test.ps1                     # PowerShell (CI also runs it on Windows PowerShell 5.1)
```

`companion/src/engine.ts` must stay free of Node imports (the desktop app runs it in a web view).

A change to the sync behaviour must land in **both** the Node engine and the PowerShell edition, with tests in both.

## Versioning and releases

Every release **must** bump the version:
- **patch** (0.1.0 → 0.1.1): bug fixes and small tweaks
- **minor** (0.1.0 → 0.2.0): new features
- **major**: breaking changes (e.g. the saved data or markdown format changes incompatibly)

There are two version tracks:

| Track | Bump | Tag | Workflow |
|---|---|---|---|
| Addon + companion scripts | `scripts/bump-version.sh addon patch\|minor` | `vX.Y.Z` | `release.yml`: GitHub Release + CurseForge upload |
| Obsidian plugin | `scripts/bump-version.sh plugin patch\|minor` | `X.Y.Z` (no `v`, Obsidian requires it) | `obsidian-release.yml` |

The bump script updates every version string and adds a CHANGELOG section with a `TODO` placeholder. Fill it in before tagging. `scripts/check-release.sh` (run by both workflows) refuses a release whose version isn't higher than the last one, or whose CHANGELOG section is missing or still says TODO.

Code signing (SignPath) for `SpicySideQuests.ps1` is wired into `release.yml` and switches on with the `SIGNPATH_*` secret and variables; see `docs/signing.md`. A signed release needs the user to approve the request in SignPath.

Claude sessions can't push tags. Ask the user to run `git tag … && git push origin …`.

## Rules that matter

- **No network access anywhere** (addon, scripts, plugin), apart from the CurseForge upload and the Discord post (`scripts/discord-post.sh`, `DISCORD_WEBHOOK` secret) in CI. Never execute anything read from files.
- **Escape user text:** `|` in anything the addon shows (`ns.Escape`), terminal escape sequences in script output (`terminalSafe` / `Get-TerminalSafe`), Lua strings via `toLua` / `ConvertTo-Lua`. Values written to markdown go through `oneLine`.
- **Never delete the user's todos by accident:** keep the mass-delete guard, and reset the sync history when the markdown file changes.
- **Leave non-todo markdown untouched.**
- The GitHub owner is **zednx** (repo: `zednx/spicy-side-quests`).
- Pin GitHub Actions to commit SHAs; pin new npm dev dependencies to versions at least two weeks old.
