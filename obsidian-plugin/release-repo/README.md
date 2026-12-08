# Spicy Side Quests for Obsidian

Keeps a note in your vault in sync with **Spicy Side Quests**, the in-game side quest list for World of Warcraft: Forever. Add side quests in the note, tick them off in game. Desktop only.

This repo holds the plugin's releases and its source (`obsidian-plugin/`, plus the sync engine it bundles in `companion/src/`). It's developed in **[zednx/spicy-side-quests](https://github.com/zednx/spicy-side-quests)**, together with the addon, the docs and the issue tracker.

## What it accesses

- **Files outside your vault:** it reads `WTF/Account/*/SavedVariables/SpicySideQuests.lua` and reads and writes `Interface/AddOns/SpicySideQuests/Inbox.lua` in the World of Warcraft folder you choose in its settings. That's how the list gets in and out of the game. Nothing else outside the vault is touched.
- **Your vault:** only the note you choose, edited through Obsidian's vault API (only its todo lines change).
- **No network access**, no accounts, no telemetry, no ads. Free and open source (MIT).

## Install

1. In Obsidian, go to **Settings → Community plugins → Browse**, install **BRAT** and enable it.
2. Open the command palette (`Ctrl/Cmd+P`), run **BRAT: Add a beta plugin**, and enter `zednx/spicy-side-quests-obsidian`.
3. Enable **Spicy Side Quests** under **Settings → Community plugins**, then open its settings.

Setup and use: see the [main README](https://github.com/zednx/spicy-side-quests#obsidian-plugin).

Without BRAT: download `main.js`, `manifest.json` and `styles.css` from the latest [release](https://github.com/zednx/spicy-side-quests-obsidian/releases) into `<your vault>/.obsidian/plugins/spicy-side-quests/`, restart Obsidian and enable the plugin.

## Build from source

```bash
cd obsidian-plugin
npm install
npm run build   # writes obsidian-plugin/main.js
npm test
```

## Where the files come from

Every release here is built and published by GitHub Actions in zednx/spicy-side-quests, from that repo's tag of the same name. To check `main.js`:

```bash
gh attestation verify main.js --repo zednx/spicy-side-quests
```

Nothing is committed here by hand: the workflow copies the source, this README, `manifest.json`, `versions.json` and `LICENSE` with each release.
