# CurseForge listing

Project: <https://authors.curseforge.com/#/projects/1794870/general> (id **1794870**)

## Automatic uploads

Each `v*` tag uploads the addon zip to CurseForge, set to the newest **WoW Forever** game version, with the changelog section as release notes. To turn it on:

1. On CurseForge, create an **API token** (your account settings → API tokens).
2. On GitHub, open the repo's **Settings → Secrets and variables → Actions → New repository secret**:
   - Name: `CF_API_KEY`
   - Secret: the token
3. If the upload picks the wrong game version, also add a repository **variable** `CF_GAME_VERSIONS` with the right version id(s), comma-separated. The workflow log lists them.

Without the secret, releases still publish on GitHub and just skip CurseForge.

Everything to fill in when creating the project at <https://authors.curseforge.com> (Create Project → World of Warcraft → Addon).

## Project settings

| Field | Value |
|---|---|
| Name | Spicy Side Quests |
| Summary (one line) | Your own side quests: an in-game todo list with categories, tags and waypoints, with optional sync to Obsidian/markdown. |
| Primary category | Quests & Leveling |
| Other categories | Map & Minimap, Miscellaneous |
| License | MIT |
| Source | GitHub: `https://github.com/zednx/spicy-side-quests` |
| Issues | `https://github.com/zednx/spicy-side-quests/issues` |
| Logo / avatar | `docs/logo.png` (1024×1024), or `docs/logo-400.png` if the uploader wants a smaller file |
| File to upload | `SpicySideQuests-v0.1.0.zip` from the GitHub Release |
| Game version for the file | WoW Forever |
| Release type | Release (or Beta for a soft launch) |

## Description

Paste everything below the line into the description editor (switch it to Markdown).

---

# 🌶️ Spicy Side Quests

**Your own side quests for WoW Forever.** A lightweight in-game todo list: jot down the things *you* want to do, sorted by category, tagged, and pinned to the map.

Works entirely in-game. If you like keeping notes outside the game, **optional** syncing keeps the list in a markdown file (great with **Obsidian**), using a small Windows app, an Obsidian plugin or a script, so you can plan your next session from your phone or desktop.

## Features

- **Categories**: group side quests under headers like *Professions*, *Dungeons* or *Gold*. Click a header to collapse it.
- **Tags**: add `#farming` or `#group` and filter the list by tag or text.
- **Per character**: tag a heading or a single side quest with `[for:: Character Name]`, or right-click it and tick who it's for. Other characters don't see it or get its reminders, and a person button lets you peek at any alt's list.
- **Locations and waypoints**: attach your current position with one click, or type a zone and coordinates. Click the map icon to set a waypoint (uses **TomTom** if installed, otherwise the built-in map pin).
- **Three themes**:
  - **Spicy** (default): the same look as Spicy Kill Streaks
  - **Classic**: the familiar Blizzard look
  - **Modern**: flat and minimal, fits UIs like Daylight or ElvUI
- **Open / All / Done**: show what's left, everything, or what you've finished.
- **Easy input**: pick a category from a list, see exactly what will be added before you press Enter.
- **Zone reminders**: arrive in a zone or town with open side quests (e.g. `@Stormwind City`) and they're listed in chat, with a sound you pick (built-in, any **SharedMedia** sound, or none).
- **Minimise**: shrink the window to a chilli showing how many side quests are open, or to a see-through overlay that lists them over the game world like a quest tracker.
- **Adjustable**: background and window opacity, font size, wrap long side quests, lock position, hide completed, hide in combat.
- **Lightweight**: no libraries, no dependencies, no ads, nothing phoning home.

## Commands

| Command | What it does |
|---|---|
| `/spicy` or `/ssq` | Show or hide the window (opens it if it's minimised) |
| `/ssq add <text>` | Add a side quest |
| `/ssq config` | Settings |
| `/ssq others` | Show every character's side quests, or just this one's |
| `/ssq as <name>` | Show another character's list (`/ssq as me` to go back) |
| `/ssq me` | Show the name this character matches in `[for:: ...]` |
| `/ssq reset` | Reset the window position |

## Adding side quests

Type in the box at the bottom of the window and press Enter:

```
Farm Arcanite #farming #alchemy @here
Run SM Cathedral #group
Find the Un'Goro pylons @Un'Goro Crater 44.2, 11.8
Loot chest @52.1, 41.3
```

- `#tag`: add any number of tags
- `@here`: your current zone and coordinates (or click the map button next to the input)
- `@Zone Name x, y`: a specific zone and coordinates

**Click** to complete, **right-click** to edit, hover and click the **X** to delete. Click the arrow in the category box to pick a category, or type a new one (**Tab** cycles through existing ones).

## Side quests for one character

Add `[for:: Character Name]` to a heading or to one side quest, and it only shows on that character:

```markdown
## Sleeping Bag Quest [for:: Spicy Kaelia]
- [ ] Get the pattern [zone:: Ashenvale]

## Sleeping Bag Quest [for:: Spicy Doran, Spicy Vessa]
- [ ] Get the pattern [zone:: Ashenvale]

## Errands
- [ ] Train First Aid [zone:: Ironforge] [for:: Spicy Doran]
```

- Your other characters don't list them, count them or get zone reminders for them, and their goals are only ticked off by that character.
- A side quest's own `[for:: ...]` wins over its heading's, so one step under Kaelia's heading can still be Doran's.
- Write the character's whole name, family name included (`Spicy Kaelia`). It has to match exactly (capitals and spaces don't matter), so `Spicy Doran` never matches `Spicy Kaelia`. Type `/ssq me` in game to see the name a character goes by.
- Name several characters with commas, or keep a copy per character as above if each should tick it off on their own (a side quest is one item, so ticking it off ticks it off everywhere).
- In game, **right-click a side quest** (or a heading) and tick who it's for, or use the person chip next to Note / Gold / Item when you add one. Your characters are listed as you log in on them. The window never shows the `[for:: ...]` itself.
- The **person button** next to Open / All / Done picks whose list you see: this character (the default), every character, or one alt. Other characters' side quests are grey, with who they're for, and never remind you. `/ssq others` and `/ssq as Spicy Doran` do the same from chat.

## Zone reminders

Give a side quest a location (`@Stormwind City`, `@Booty Bay` or `@here`) and when you arrive there it's listed in chat with a sound. Pick the sound in `/ssq config`: a few built-in ones, any **SharedMedia** sound from your other addons, or none. Each side quest is reminded at most once every 5 minutes, and completed ones are skipped.

The **–** button in the title bar minimises the window to a small chilli icon. Click it (or type `/ssq`) to open it again.

## Optional: sync with Obsidian / markdown

Want to add side quests when you're not playing? Keep the addon in sync with a markdown file:

```markdown
## Professions
- [ ] Farm Arcanite #farming [zone:: Winterspring] [xy:: 63.2, 45.1] ^a1b2c3
- [x] Unlock Tanaris flight path #travel ^d4e5f6
```

- **Desktop app** (Windows 10/11, easiest): one small `.exe`, no installer. Add, tick and edit your side quests in a window, or edit the whole markdown file, and it syncs with the game while it's open. Download `SpicySideQuests-vX.Y.Z.exe` from the GitHub Releases page.
- **Obsidian plugin** (recommended for Obsidian users): installs inside Obsidian on desktop, with a settings page to pick your note and WoW folder. Nothing to download or run. Install it from Obsidian's **Community plugins** (search for *Spicy Side Quests*), or see its [listing](https://community.obsidian.md/plugins/spicy-side-quests).
- **Sync script**, for any markdown file: uses the PowerShell built into Windows 10/11 (nothing to install), or Node.js on Linux and macOS. It's plain, readable source code running in a terminal window that shows every change.

Whichever you pick:
- **Two-way:** changes sync every time you `/reload` or log out.
- **Leaves your notes alone:** only todo lines are touched, never your other notes.

Addons can't access files or the internet, so syncing runs outside the game, and only reads and writes this addon's own files and your chosen note.

**Setup instructions:** see the GitHub page linked on this project.

> **Windows SmartScreen:** the desktop app isn't code-signed yet, so Windows may say *"Windows protected your PC"* the first time. Click **More info → Run anyway**. It's built from the public source by GitHub Actions, and never goes online.

## Feedback

Bugs and ideas are welcome on GitHub Issues. Happy questing! 🌶️

---

> **Disclaimer:** This is a hobby project, 100% vibe coded with AI for my own use. I'm sharing it in case it's useful to someone else. It's provided as-is, with no guarantees, so back up anything important. Feedback and bug reports are welcome!
