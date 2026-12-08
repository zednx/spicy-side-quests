# Obsidian plugin: releasing and listing

## Releasing a version

1. Run `scripts/bump-version.sh plugin patch` (fixes) or `minor` (new features), then fill in the new CHANGELOG section and commit.
2. Push a tag that is **exactly** the version, with no `v` (Obsidian requires this):
   ```bash
   git tag 0.1.0
   git push origin 0.1.0
   ```
3. The **obsidian-release** workflow builds the plugin, checks the tag matches, and publishes a release with `main.js`, `manifest.json` and `styles.css` (plus a build attestation for `main.js`) in the plugin's own repo, **zednx/spicy-side-quests-obsidian**. It also copies the plugin's source (`obsidian-plugin/`, `companion/src/` and `companion/package.json`, same layout, so it builds the same `main.js`) and updates that repo's `manifest.json`, `versions.json`, README (from `obsidian-plugin/release-repo/README.md`) and LICENSE.

### Why a separate repo

Obsidian and BRAT install from the plugin repo's releases (BRAT picks the highest version number, which in this repo is always an addon release with no plugin files). The plugin repo gets a copy of the source with each release (Obsidian's reviewers read the source there); development stays here.

### Setting it up (once)

1. Create the public repo `zednx/spicy-side-quests-obsidian` (empty: no README or licence, the workflow adds them).
2. Create a fine-grained token: **Repository access** only `zednx/spicy-side-quests-obsidian`, **Permissions → Contents: Read and write**.
3. Add it to this repo as the Actions secret `PLUGIN_REPO_TOKEN` (Settings → Secrets and variables → Actions).

Addon releases keep using `v`-prefixed tags (`v0.1.0`), so the two never collide.

## Community plugins listing

Listed at <https://community.obsidian.md/plugins/spicy-side-quests>. Obsidian picks up each new release in the plugin repo by itself; nothing else to submit. Its automated review results are on the plugin's page in the directory (**Check for new releases** re-runs it).
