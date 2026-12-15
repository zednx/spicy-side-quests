<img src="docs/logo.png" width="128" align="right" alt="Spicy Side Quests logo">

# 🌶️ Spicy Side Quests

**Your own side quests for WoW Forever.** A lightweight in-game todo list: jot down the things *you* want to do, sorted by category, tagged, and pinned to the map.

Works entirely in-game. If you like keeping notes outside the game, **optional** syncing keeps the list in a markdown file (with an Obsidian plugin, a small Windows app, or a script), so you can plan your next session from your phone or desktop.

## Features

- **Categories**: group side quests under headers like *Professions*, *Dungeons* or *Gold*. Click a header to collapse it.
- **Tags**: add `#farming` or `#group` and filter the list by tag or text.
- **Per character**: tag a heading or a single side quest with `[for:: Character Name]`, or right-click it and tick who it's for. Other characters don't see it or get its reminders, and a person button lets you peek at any alt's list.
- **Tracked goals**: items (shift-click one to link it), gold, crafts (pick a recipe you know: its materials are listed with your counts), reputations, currencies and profession skill. The side quest shows the icon, the name in its rarity colour, your progress and a bar, and ticks itself off when you get there.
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

## Screenshots

| | |
|-|-|
| Classic theme |<img width="465" height="323" alt="Screenshot 2026-11-10 091327" src="https://github.com/user-attachments/assets/ee2924f4-7de2-4ad5-a4de-4702f0a78aed" />|
| Modern theme |<img width="492" height="355" alt="Screenshot 2026-11-10 091319" src="https://github.com/user-attachments/assets/a4e897f8-0a18-4398-8607-e4bb32ee4368" />|
| Desktop app (Windows) | <img width="480" alt="The desktop app's side quest list" src="docs/desktop-app.png" /> |
| Sync with companion|<img width="923" height="621" alt="Screenshot 2026-11-10 091547" src="https://github.com/user-attachments/assets/3fb1ab5e-9aed-4580-b5ff-bca9f5ca0a79" />|


## Install

Install from [CurseForge](https://www.curseforge.com/wow/addons/spicy-side-quest), or download `SpicySideQuests-vX.Y.Z.zip` from [Releases](https://github.com/zednx/spicy-side-quests/releases). Extract it into `World of Warcraft/_forever_/Interface/AddOns/`, then restart the game.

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

**Tracked goals**: pick **Item** above the input and shift-click an item (bags, chat, loot) to link it; add `x150` for a count. Or pick **Gold** and type an amount (`500`, or `Save for the mount 5000`). Progress shows on the side quest (`28 / 150`, `226 / 500 g`) and it's ticked off when you get there. Items count your bags and bank.

**Craft**, **Reputation**, **Currency** and **Skill** open a picker: the recipes you know (with a quantity; open your profession window once so the addon can read them), your factions (done at Friendly, Honored, Revered or Exalted), your currencies (with an amount) or your professions (to a level). Pick one and press Add. A craft lists its materials under the side quest, each ticked off when you have enough.

**Click** to complete, **right-click** to edit, hover and click the **X** to delete. Click the arrow in the category box to pick a category, or type a new one (**Tab** cycles through existing ones).

The **–** button in the title bar minimises the window to a chilli icon with your open count (or, with **When minimised: Overlay** in `/ssq config`, to a see-through list). Click it (or type `/ssq`) to open it again, or drag it to move it.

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

<details>
<summary><b>Zone reminders</b></summary>

When you arrive somewhere with open side quests, they're listed in chat:

```
Spicy Side Quests: 2 side quests in Stormwind City:
  - Buy a pet cat
  - Visit the bank (62.1, 75.0)
```

- A side quest needs a location: `@Stormwind City` or `@here` in game, or `[zone:: Stormwind City]` in the markdown file. Use the name the game shows (*Stormwind City*, not *Stormwind*).
- Subzones work too: `@Booty Bay` reminds you when you ride into Booty Bay.
- Completed side quests are skipped, and each one is reminded at most once every 5 minutes.
- In `/ssq config`, **Zone reminders in chat** turns them on or off, and **Reminder sound** picks the sound. It lists the built-in sounds plus any sounds your other addons share through LibSharedMedia (SharedMedia, ElvUI, Details…), in blue. Picking one plays it.

</details>

## Optional: sync with a markdown file

Keep the addon and a markdown file in step, so you can add or tick off side quests when you're not playing. I use an [Obsidian](https://obsidian.md) note synced to my phone, but **any `.md` file works**.

```markdown
## Professions
- [ ] Farm Arcanite #farming [zone:: Winterspring] [xy:: 63.2, 45.1] ^a1b2c3
- [x] Unlock Tanaris flight path #travel ^d4e5f6
```

- **Two-way:** changes sync every time you `/reload` or log out in game. If the same side quest changed on both sides, the newest change wins.
- **Leaves your notes alone:** only todo lines are rewritten. Frontmatter, other text, sub-tasks and code blocks stay as they are.
- **Safe:** if the file goes missing or suddenly has no todos, the sync is skipped rather than deleting anything.

Pick **one** way to sync (they behave the same; don't run both at once):

| | For | |
|---|---|---|
| **[Obsidian plugin](#obsidian-plugin)** (recommended) | Obsidian on desktop | Installs inside Obsidian; nothing for Windows to block |
| **[Desktop app](#desktop-app)** | Windows, any `.md` file | A small app with a window to view and edit your side quests |
| **[Sync script](#sync-script)** | Any `.md` file, any editor | A script you run in a terminal window |

### Obsidian plugin

Syncs a note in your vault while Obsidian is open. Desktop only. Besides that note, it reads and writes the addon's files in the WoW folder you choose (outside your vault); it never goes online.

<details>
<summary><b>Install and set up</b></summary>

1. In Obsidian, go to **Settings → Community plugins → Browse**, search for **Spicy Side Quests**, then **Install** and **Enable** ([listing](https://community.obsidian.md/plugins/spicy-side-quests)).
2. Open its settings:
   - **Side quests note:** pick a note, or type a new name and it's created on the first sync.
   - **WoW Forever folder:** click **Find**, or paste the path, e.g. `C:\Program Files (x86)\World of Warcraft\_forever_`. It should say **✓ Addon found**.
   - **WoW account:** only shown if you have more than one. *Auto* picks the one you played last.

Your in-game side quests appear in the note within a few seconds.

</details>

<details>
<summary><b>Using it</b></summary>

- **When it syncs:** once you've stopped typing in the note for 30 seconds (adjustable under **Wait after typing**), straight away when you switch to another note or app (like WoW), and whenever the game saves (on `/reload` or logout). New side quests from the note show up in game after your next `/reload`.
- **🌶 in the status bar** shows the last sync time. Click it to sync now.
- **Commands** (`Ctrl/Cmd+P`): *Sync now* and *Open side quests note*. The 🔥 ribbon button also opens the note.
- **Rename or move the note freely:** the plugin follows it.
- **On your phone:** edit the note as usual (e.g. with [Obsidian Git](https://github.com/Vinzent03/obsidian-git) or Obsidian Sync). It syncs to the game once your desktop Obsidian has the changes.
- **Recent activity** in the plugin settings lists what changed and when.

</details>

<details>
<summary><b>Switching from the sync script</b></summary>

1. Close the script's window, so only one thing syncs.
2. Set up the plugin with the same note.

The first sync merges what's in the game with what's in the note. Nothing is deleted.

</details>

<details>
<summary><b>Install by hand</b></summary>

1. Download `main.js`, `manifest.json` and `styles.css` from the latest release on the plugin's [Releases](https://github.com/zednx/spicy-side-quests-obsidian/releases) page.
2. Put them in `<your vault>/.obsidian/plugins/spicy-side-quests/`.
3. Restart Obsidian and enable the plugin.

Installing from Community plugins is easier for updates: Obsidian checks for new versions for you.

</details>

### Desktop app

A small Windows app that syncs while it's open, and lets you add, tick and edit side quests (or the whole markdown file) without another editor. Windows 10/11.

<details>
<summary><b>Set up</b></summary>

1. Download `SpicySideQuests-vX.Y.Z.exe` from [Releases](https://github.com/zednx/spicy-side-quests/releases) and put it anywhere (e.g. your Desktop). There's no installer.
2. Run it. If Windows shows **"Windows protected your PC"**, click **More info → Run anyway** (the app isn't code-signed yet).
3. In **Settings**:
   - **Markdown file:** **Browse…** for an existing file, or **New file…** to create one.
   - **WoW Forever folder:** click **Find**, or **Browse…** to it. It should say **✓ Addon found**.
   - **WoW account:** *Auto* picks the one you played last.

</details>

<details>
<summary><b>Using it</b></summary>

- **Side quests tab:** add one at the top (category + text, `#tags` work), tick boxes to complete, click the text to rename, ✕ to delete.
- **Markdown tab:** edit the whole file. Syncing pauses while there are unsaved changes; **Save** or `Ctrl+S` saves and syncs.
- **Sync now** syncs straight away; otherwise it checks for changes every few seconds. New side quests show up in game after your next `/reload`.
- **Activity tab:** what changed and when.
- It shares its settings with the sync script, so you can switch between them (just don't run both at once).
- It never goes online. It only touches your markdown file and the addon's files in the WoW folder.

</details>

### Sync script

For any markdown file and any editor. Runs in a terminal window that shows each change as it happens.

<details>
<summary><b>Set up</b></summary>

1. Download `SpicySideQuests-Companion-vX.Y.Z.zip` from [Releases](https://github.com/zednx/spicy-side-quests/releases). On Windows, **unblock it first**: right-click → **Properties** → tick **Unblock** → **OK**. Then extract it anywhere.
2. Start it:
   - **Windows:** double-click `start-powershell.cmd`. Nothing to install; it uses the PowerShell built into Windows 10/11.
   - **Linux/macOS:** run `./start.sh`. It needs [Node.js](https://nodejs.org) 22.18 or newer.
3. The first time, it walks you through picking:
   - your markdown file
   - your WoW Forever folder (e.g. `C:\Program Files (x86)\World of Warcraft\_forever_`)
   - your WoW account, if you have several
4. Leave it running while you play.

</details>

<details>
<summary><b>Changing paths later</b></summary>

Moved your vault, reinstalled WoW or want a different file? Run **`setup-powershell.cmd`** (Windows), or `./setup.sh` (Linux/macOS). Press Enter to keep any value as it is.

You don't have to remember this, though. If a saved path stops existing, the script tells you and offers to run setup.

Pointing it at a different markdown file is safe. The first sync merges what's in the game with what's in the new file and deletes nothing.

Settings are saved in `%APPDATA%\SpicySideQuests` on Windows, or `~/.config/spicysidequests` elsewhere.

</details>

<details>
<summary><b>Blocked by Windows?</b></summary>

The scripts aren't code-signed yet, so Windows may block them because they were downloaded from the internet. Please **don't turn off Smart App Control** to get around this: once it's off, Windows 11 can't turn it back on without a reinstall.

| You see | Fix |
|---|---|
| **"Windows protected your PC"** | Click **More info → Run anyway**, or unblock the zip (below). |
| **"Smart App Control blocked…"** | Unblock the zip **before** extracting it (below). If it's still blocked, see the options below. |
| **"…running scripts is disabled on this system"** | Unblock the zip (below). On a work PC, a policy may prevent scripts entirely. |

**Unblock the zip:** delete any folder you already extracted. Right-click `SpicySideQuests-Companion-vX.Y.Z.zip` → **Properties** → tick **Unblock** → **OK**. Then extract it again.

Already extracted? Run this in PowerShell inside the extracted folder:

```powershell
Get-ChildItem -Recurse | Unblock-File
```

**Still blocked by Smart App Control?** Use one of these:
- **Obsidian plugin:** if you use Obsidian, the [plugin](#obsidian-plugin) needs no scripts at all.
- **Node option:** install [Node.js](https://nodejs.org) (signed and trusted by Windows). Open a terminal in the companion folder and run `node src\index.ts --setup`, then `node src\index.ts` from then on. Run it from a terminal; the `.cmd` launchers may still be blocked.
- **Git clone:** files from `git clone` aren't marked as downloaded. Run `companion\setup-powershell.cmd` from a clone of this repo.

Signed scripts are on the way.

</details>

### Getting your note on your phone

The sync runs on your PC, so **any service that keeps a file in sync between your PC and phone** works. Put the note in a synced folder, point the plugin or script at it, and edit it from your phone. Changes reach the game once your PC has them (after your next `/reload`).

| Service | Cost | Good for |
|---|---|---|
| [OneDrive](#onedrive) | Free tier, built into Windows | Easiest on Windows |
| [Dropbox](#dropbox) | Free tier | Works everywhere |
| [Google Drive](#google-drive) | Free tier | Android users |
| [iCloud Drive](#icloud-drive) | Free tier | iPhone users |
| [Syncthing](#syncthing) | Free, open source, no cloud | Privacy |
| [Obsidian](#obsidian) | Free (Git) or paid (Obsidian Sync) | Obsidian users |

**On your phone** you need an app that edits plain text files:
- **Android:** [Markor](https://github.com/gsantner/markor) (free, open source) opens files from any of these services.
- **iPhone:** use the **Files** app to reach the file, plus a markdown or text editor that opens files from Files.
- **Obsidian:** works directly if your note is in a vault (see [Obsidian](#obsidian)).

#### OneDrive

<details>
<summary><b>Set up</b></summary>

1. Move your note into your OneDrive folder, e.g. `C:\Users\<you>\OneDrive\Documents\Side Quests.md`.
2. Right-click the note → **Always keep on this device**, so the sync always sees the latest version.
3. Point the plugin or script at it (script: run `setup-powershell.cmd`).
4. On your phone, install OneDrive and open the note with your editor (Android: Markor; iPhone: via the Files app).

</details>

#### Dropbox

<details>
<summary><b>Set up</b></summary>

1. Install Dropbox on your PC and move your note into the Dropbox folder.
2. Make sure the file is available offline (not online-only) on your PC.
3. Point the plugin or script at it.
4. On your phone, install Dropbox and open the note with your editor (Android: Markor; iPhone: via the Files app).

</details>

#### Google Drive

<details>
<summary><b>Set up</b></summary>

1. Install **Google Drive for desktop** and move your note into your Drive (e.g. `G:\My Drive\Side Quests.md`).
2. Right-click the note → **Offline access → Available offline**.
3. Point the plugin or script at it.
4. On your phone, open the note with your editor (Android: Markor can open files from Drive; iPhone: via the Files app with Google Drive enabled).

</details>

#### iCloud Drive

<details>
<summary><b>Set up</b></summary>

1. On Windows, install **iCloud for Windows** (Microsoft Store) and turn on **iCloud Drive**.
2. Move your note into the iCloud Drive folder, then right-click it → **Always keep on this device**.
3. Point the plugin or script at it.
4. On your iPhone, open it from the **Files** app → iCloud Drive with your editor.

iCloud for Windows can take a little while to pick up changes. If a phone edit doesn't show up, give it a minute.

</details>

#### Syncthing

<details>
<summary><b>Set up</b></summary>

[Syncthing](https://syncthing.net) syncs folders directly between your own devices. Nothing goes through a cloud.

1. Install Syncthing on your PC, and on your phone:
   - **Android:** Syncthing-Fork
   - **iPhone:** Möbius Sync
2. Pair the devices and share the folder that holds your note.
3. Point the plugin or script at the note on your PC.
4. Edit it on your phone (Android: Markor).

Both devices need to be on and connected for changes to move, so sync runs while both are awake.

</details>

#### Obsidian

<details>
<summary><b>Set up</b></summary>

If your note is in an Obsidian vault, use whatever already syncs your vault:
- **Obsidian Git** (free): what I use. Commits and pulls your vault through a private GitHub repo on desktop and mobile.
- **Obsidian Sync** (paid): the easiest. Turn it on in each device's Obsidian settings.
- **iCloud** (iPhone + Windows): keep the vault in iCloud Drive, and use iCloud for Windows on the PC.

Then use the [Obsidian plugin](#obsidian-plugin) on your desktop. Edits made on your phone reach the game once your desktop Obsidian has them.

</details>

<details>
<summary><b>Tips for any service</b></summary>

- **Keep the note on your PC, not online-only.** "Files on demand" placeholders can delay changes reaching the sync.
- **Edit one place at a time.** If the same file changes on your phone and PC at once, cloud services may save a "conflicted copy". The sync only reads the original file, so copy any side quests across from the conflicted copy by hand.
- **The game needs a `/reload`** to pick up changes from the note.
- **Nothing is lost if a sync is delayed.** If the note is missing or suddenly empty (e.g. halfway through downloading), the sync pauses instead of deleting anything.

</details>

### Markdown format

<details>
<summary><b>How todos are written in the file</b></summary>

- `## Headings` are categories. Todos above the first heading go to **General**.
- `[for:: Character Name]` in a heading (`## Sleeping Bag Quest [for:: Spicy Kaelia]`) or on a todo line ties it to one or more characters: see [Side quests for one character](#side-quests-for-one-character).
- `#tags` are normal tags.
- `[zone:: ]` and `[xy:: ]` are optional locations. They're [Dataview](https://blacksmithgames.github.io/obsidian-dataview/)-style fields, so you can query them in Obsidian.
- Tracked goals: `[item:: 14047 x150]` (an item ID and count; `[item:: 12590]` for one), `[gold:: 500]`, `[craft:: 17637 x2]` (a recipe ID and how many), `[rep:: 72 > Revered]` (a faction ID and standing), `[currency:: 1901 x2000]` and `[skill:: 197 > 300]` (a profession's skill line and level). The game shows the progress and ticks them off.
- `^a1b2c3` is an ID added to each line so the sync can track it. Leave it alone.
- `- [x]` (or any mark, like `- [-]`) counts as done.
- Indented sub-tasks, code blocks and lines longer than 1000 characters are left alone.

</details>

<details>
<summary><b>How <code>#tags</code> are read</b></summary>

Tags work like Obsidian's, and are only read on todo lines (`- [ ] …`):

- A tag is `#` followed by letters, numbers, `_`, `/` or `-`. It ends at any other character: `#raid!` is the tag `raid`.
- It must start the line's text or follow a space. `page#section`, URLs and `` `#code` `` aren't tags.
- It needs at least one letter: `#1` and `#2026` stay as text.
- `#gold/farming` is one tag (Obsidian's nested tags).
- Tags can go anywhere in the line. They're taken out of the side quest's text and shown as tags in game.
- Case doesn't matter for duplicates: `#Farm #farm` gives one tag, spelled the first way.
- `## Heading` (with a space) is a category, not a tag. Frontmatter `tags:` are ignored.
- In game, each side quest keeps up to 20 tags of up to 40 characters.

| You write | Text in game | Tags |
|---|---|---|
| `- [ ] Farm #gold Arcanite #farming` | Farm Arcanite | gold, farming |
| `- [ ] Kill #1 boss #raid!` | Kill #1 boss ! | raid |
| `- [ ] See wiki.com/page#loot #ref` | See wiki.com/page#loot | ref |

When the sync writes a line, tags go after the text: `- [ ] Farm Arcanite #gold #farming ^id`. Lines you haven't changed are left exactly as you wrote them.

</details>

## Security

The addon has no network access and only touches its own data. The optional scripts and Obsidian plugin never connect to the internet, and only touch the files listed in [SECURITY.md](SECURITY.md).

**Code signing policy:** see [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md). The Windows PowerShell script is set to be signed through the SignPath Foundation (application pending; releases aren't signed yet).

<details>
<summary><b>Uninstalling</b></summary>

- **Addon:** delete `Interface/AddOns/SpicySideQuests`. Optionally also delete `WTF/Account/<account>/SavedVariables/SpicySideQuests.lua`.
- **Sync script:** delete the folder you extracted, and the settings folder: `%APPDATA%\SpicySideQuests` (Windows) or `~/.config/spicysidequests`.
- **Obsidian plugin:** disable and uninstall it under Settings → Community plugins.

Nothing is installed system-wide. Your markdown note is never deleted.

</details>

## Contributing

Run the tests listed in [CLAUDE.md](CLAUDE.md#tests-run-before-pushing). Releases follow semantic versioning (patch for fixes, minor for new features); `scripts/bump-version.sh` does the bumping.

## Support

Spicy Side Quests is free, with no ads and no tracking. If it helps you plan your sessions, you can buy me a chilli:

[![Support me on Ko-fi](https://storage.ko-fi.com/cdn/kofi6.png?v=6)](https://ko-fi.com/zednx)

## License

[MIT](LICENSE)

---

> **Disclaimer:** This is a hobby project, 100% vibe coded with AI for my own use. I'm sharing it in case it's useful to someone else. It's provided as-is, with no guarantees, so back up anything important. Feedback and bug reports are welcome!
