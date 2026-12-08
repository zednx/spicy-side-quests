# Obsidian plugin: releasing and listing

## Releasing a version

1. Run `scripts/bump-version.sh plugin patch` (fixes) or `minor` (new features), then fill in the new CHANGELOG section and commit.
2. Push a tag that is **exactly** the version, with no `v` (Obsidian requires this):
   ```bash
   git tag 0.1.0
   git push origin 0.1.0
   ```
3. The **obsidian-release** workflow builds the plugin, checks the tag matches, and publishes a release with `main.js`, `manifest.json` and `styles.css` (plus checksums and a build attestation) in the plugin's own repo, **zednx/spicy-side-quests-obsidian**. It also copies the plugin's source (`obsidian-plugin/`, `companion/src/` and `companion/package.json`, same layout, so it builds the same `main.js`) and updates that repo's `manifest.json`, `versions.json`, README (from `obsidian-plugin/release-repo/README.md`) and LICENSE.

### Why a separate repo

BRAT installs from the release with the highest version number. In this repo that's always an addon release (`v0.5.0` beats `0.1.1`), which has no plugin files, so BRAT couldn't install the plugin from here. The plugin repo gets a copy of the source with each release (Obsidian's reviewers read the source there); development stays here.

### Setting it up (once)

1. Create the public repo `zednx/spicy-side-quests-obsidian` (empty: no README or licence, the workflow adds them).
2. Create a fine-grained token: **Repository access** only `zednx/spicy-side-quests-obsidian`, **Permissions → Contents: Read and write**.
3. Add it to this repo as the Actions secret `PLUGIN_REPO_TOKEN` (Settings → Secrets and variables → Actions).

Addon releases keep using `v`-prefixed tags (`v0.1.0`), so the two never collide.

## Getting listed in Obsidian's Community Plugins

Until it's listed, people can install it with BRAT (`zednx/spicy-side-quests-obsidian`).

To submit it:
1. Make sure a plugin release exists (above).
2. Fork <https://github.com/obsidianmd/obsidian-releases> and add this to the end of `community-plugins.json`:
   ```json
   {
     "id": "spicy-side-quests",
     "name": "Spicy Side Quests",
     "author": "zednx",
     "description": "Sync a todo note with the Spicy Side Quests addon for World of Warcraft: Forever. Add side quests here, tick them off in game.",
     "repo": "zednx/spicy-side-quests-obsidian"
   }
   ```
3. Open a pull request and fill in its checklist. An automated bot checks the release first, then Obsidian's team reviews it by hand, which can take a few weeks.

## Local development

```bash
cd obsidian-plugin
npm install
npm run dev     # rebuilds main.js on save
npm test
```

To try it in a vault, copy `obsidian-plugin/main.js`, `obsidian-plugin/styles.css` and `manifest.json` (from the repo root) into `<vault>/.obsidian/plugins/spicy-side-quests/`, then enable the plugin.
