# Changelog

## Obsidian plugin 0.2.3

- Keeps `[for:: Character Name]` on side quests and headings, for the addon's new side quests for one character (addon v0.6.0).
- A heading that only gained or lost its `[for:: ...]` in game is renamed in place in your note, rather than left behind empty.

## v0.6.0

### Addon
- New: **side quests for one character**. Add `[for:: Character Name]` to a heading, like `## Sleeping Bag Quest [for:: Spicy Kaelia]`, or to a single side quest, and only that character lists it, counts it, gets its zone reminders and ticks off its goals. A side quest's own tag wins over its heading's. Use the whole name, family name included: it must match exactly, so characters that share a given name stay apart. Name several with commas. `/ssq me` shows the name a character goes by. Thanks for the idea!
- Right-click a side quest or a heading to tick who it's for, or pick it with the new person chip when you add one. Your characters are listed as you log in on them.
- The person button next to Open / All / Done shows this character's side quests, every character's (grey, with who they're for) or one alt's. `/ssq others` and `/ssq as <name>` do the same.
- Category names can now be up to 120 characters (was 60), so there's room for a few names.

### Companion and desktop app
- A heading that only gained or lost its `[for:: ...]` in game is renamed in place in your notes, rather than left behind empty.

## Obsidian plugin 0.2.2

- Code tidy-up for the community plugin review (no casts to TFile), and the release no longer carries an extra checksums file.
- Fixed: **Sync now** did nothing if a background sync was already running; it now waits for it and then syncs.

## Obsidian plugin 0.2.1

- Ready for Obsidian's community plugin directory: checks folders through the vault API, no console logging, and the release repo's README says which files outside the vault it uses.
- The plugin repo (zednx/spicy-side-quests-obsidian) now carries the plugin's source too, so you can build it from there.

## Obsidian plugin 0.2.0

- **Install with BRAT from `zednx/spicy-side-quests-obsidian`**, the plugin's own release repo. BRAT couldn't install it from `zednx/spicy-side-quests`, because it always picked an addon release, which has no plugin files. Thanks for the report!
- Keeps the addon's newer markdown: tracked goals (`[item:: 14047 x150]`, `[gold:: 500]`, `[craft:: ...]`, `[rep:: ...]`, `[currency:: ...]`, `[skill:: ...]`, from addon 0.5.0) and reminder places (`@Stormwind City`, `[zone:: ...]`, from 0.4.0).

## v0.5.0

### Addon
- New look: **Spicy**, the same style as Spicy Kill Streaks. A red-to-purple title bar with an orange line, the title in the Bangers font, flat dark controls, gold category names in capitals with their count on the right, orange ticks, and completed side quests struck through. It's the new default (players on the old default get it once); Classic and Modern are still in `/ssq config`.
- New: **Open / All / Done** next to the search box, to show only what's left, everything, or what you've finished.
- Better input: a bigger box with an **Add** button, a list of your categories to pick from (the arrow in the category box; you can still type a new one, and Tab still completes), hints for `#tag`, `@place` and **here** (click it to add where you are), and a line underneath showing exactly what will be added, and where.
- Minimise now shows your **open count** on the chilli, and its tooltip lists the first few side quests. Or pick **When minimised: Overlay** in `/ssq config`: your open side quests over the game world like a quest tracker, no frame or checkboxes; click it to open the window.
- New: **tracked goals**. Pick **Item** above the input and **shift-click an item** (in your bags, chat, loot...) to link it, with `x150` for a count; or pick **Gold** and type an amount (`500`, or `Save for the mount 5000`). The side quest shows the item's icon, its name in its rarity colour, your progress (`28 / 150`, `226 / 500 g`) and a progress bar, and ticks itself off when you get there (also straight away if you already have them; untick it by hand to keep it open). Items count your bags and bank. The "Adds:" line shows the goal before you add it. The overlay shows progress too.
- More goals, each with its own picker: **Craft** (the recipes you know, with a quantity: the side quest lists the materials with your counts, ticks each one off, and is done when you have the crafted items), **Reputation** (your factions, done at Friendly, Honored, Revered or Exalted: shows your standing and points), **Currency** (your currencies, with an amount) and **Skill** (your professions, to a level). Open a profession window once so the Craft picker knows your recipes. Shift-clicking a currency or a recipe you know into the input works too.
- In the markdown file, goals are `[item:: 14047 x150]`, `[gold:: 500]`, `[craft:: 17637 x2]`, `[rep:: 72 > Revered]`, `[currency:: 1901 x2000]` and `[skill:: 197 > 300]` (the sync script, desktop app and Obsidian plugin all keep them).
- The list fills the window: a side quest that doesn't quite fit at the bottom is shown cut off instead of leaving a gap.
- Fix: a long placeholder could run past the edge of its box.

### Desktop app
- The same **Spicy** look as the addon: the red-to-purple title bar with the Bangers title and your open count, gold category names, orange ticks.
- **Open / All / Done** and a **search** box (text or `#tag`) above the list; click a category to collapse it. Both are remembered.
- The input moved to the bottom like in game, with hints and an "Adds:" line showing exactly what will be added. `@Zone 52.1, 41.3` (or just `@Zone`) now saves the location, as in game.
- Tracked goals show as a pill (`500 g`, `Item 14047 ×150`, `Rep 72 → Revered`, `Craft 17637 ×2`...); editing a side quest keeps its goal. Progress and ticking off happen in game.

## v0.4.0

### Addon
- New: **zone reminders**. When you arrive in a zone or subzone (like Stormwind City or Booty Bay) with open side quests, they're listed in chat and a sound plays. Each side quest is reminded at most once every 5 minutes.
- Pick the sound from a dropdown in `/ssq config`; each one plays when you pick it. Built in: Whisper chime (default), Map ping, Quest log, Ready check, Alarm clock, Raid warning or None. Sounds that other addons share through **LibSharedMedia** (e.g. SharedMedia, ElvUI, Details) are listed too, in blue. Reminders can also be turned off completely.
- New: **minimise button** in the title bar. The window shrinks to the chilli icon; click it (or `/ssq`) to open it again. Drag the icon to move it. The window remembers being minimised across reloads.
- Side quests need a location to be reminded: add `@Stormwind City` (or `@here`) when you write them, or `[zone:: Stormwind City]` in the markdown file.

## v0.3.1

### Addon
- Fix: a Lua error at login (`UI.lua:244: attempt to index upvalue 'list'`) when another addon, such as a UI skin, resizes the window while it's being created.

## v0.3.0

### Desktop app (new)
- **Spicy Side Quests.exe**: a small Windows app that does the sync for you. An alternative to the scripts, nothing to install (uses the WebView2 that comes with Windows 10/11).
- **Side quests** tab: add, tick, rename and delete side quests in your markdown file.
- **Markdown** tab: edit the whole file. Syncing pauses while you have unsaved changes; **Save** (or Ctrl+S) syncs.
- **Settings**: pick or create the markdown file, find the WoW folder, choose the account. Shares its settings with the sync scripts.
- No network access; it only reads and writes the markdown file and the addon's files.

### Companion
- Internal: the sync engine no longer depends on Node, so the desktop app can share it. No change in behaviour.

## Obsidian plugin 0.1.1

- Fix: the plugin no longer syncs while you're typing in the note. It used to add `^id`s to half-written lines and send them to the game mid-sentence.
- It now waits until you've stopped typing for **30 seconds**, or syncs straight away when you switch to another note or app (like WoW). Change the wait under **Wait after typing** in the plugin settings.
- **Sync now** (status bar or command) still syncs immediately.

## v0.2.0

### Addon
- Long side quests now wrap onto extra lines instead of being cut off. Turn it off with **Wrap long side quests** in `/ssq config`.

### Companion
- Internal: the sync engine is shared with the new Obsidian plugin. No change in behaviour.
- Docs: troubleshooting for Windows blocking scripts, and an uninstall section.

## Obsidian plugin 0.1.0

- New: sync a note in your vault with the addon, from inside Obsidian (desktop). No scripts to run, nothing for Windows to block.
- Settings: note picker, WoW folder with **Find**, account choice, check interval, **Sync now**, recent activity.
- Syncs when you edit the note and when the game saves (on `/reload` or logout). Follows the note if you rename or move it.
- Same sync engine and safety checks as the companion scripts.

## v0.1.0

First release.

### Addon
- In-game side quest list with categories (collapsible headers) and `#tags`
- Filter box: plain text or `#tag`
- Locations: `@here`, `@Zone x, y` or `@x, y`; click the map icon to set a waypoint (TomTom if installed, otherwise the built-in map pin)
- Click to complete, right-click to edit, hover and click X to delete
- Two themes: Classic and Modern (flat, minimal; suits Daylight / ElvUI-style UIs)
- Settings: background and window opacity, font size, lock, show completed, hide in combat
- Commands: `/spicy`, `/ssq`, `/ssq add <text>`, `/ssq config`, `/ssq reset`
- AddOn compartment button

### Companion (optional)
- Two-way sync between the addon and a markdown file (e.g. an Obsidian note) on every `/reload` or logout
- PowerShell edition (nothing to install on Windows 10/11) and Node.js edition (Linux/macOS), sharing the same settings
- Keeps non-todo markdown untouched; refuses syncs that would delete everything
- Guided setup (`setup-powershell.cmd`, `setup.sh`, `--setup`): numbered WoW folder and account choices, Enter keeps current values; warns and offers setup when a saved path no longer exists; switching markdown files never deletes todos

### Security
- Hardened against malformed or hostile input; see [SECURITY.md](SECURITY.md)
