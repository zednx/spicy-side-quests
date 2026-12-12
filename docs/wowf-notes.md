# WoW Forever addons: notes for the Spicy suite

Notes for Claude when building or changing a WoW Forever addon in the Spicy suite. They were learned building **Spicy Kill Streaks** (`zednx/spicy-kill-streaks`, SKS) and **Spicy Side Quests** (`zednx/spicy-side-quests`, SSQ).

- **Verified** means seen working (or failing) in game.
- **Untested** means it still needs checking in game before you build on it.

When unsure, add a `/<addon> debug` log line and ask the user to try it in game. A debug log has settled most questions faster than guessing.

## The platform

- **Retail client, interface `16001`.** WoW Forever runs on the modern retail client (client 1.60.x at the time of writing).
  - Retail APIs, `C_*` namespaces, `SOUNDKIT` ids (`PlaySound(id)`), file IDs, atlases and textures are all there. Use them freely, and don't hedge about whether a modern API exists.
  - The reference is Blizzard's retail UI source: `Gethe/wow-ui-source`, e.g. `Blizzard_SharedXML/Mainline/SoundKitConstants.lua`.
- **`.toc`:** UTF-8 **without a BOM**. A BOM stops the addon loading; CI checks for it.
- **Restarts:** new files (a new `.lua`, a new sound or texture) need a **full game restart**; `/reload` only picks up edits to existing files.
- **Installs:** players install and update through **WowUp** or CurseForge. WowUp can't update over a junction or symlink, so the dev copy is synced by script (`scripts/sync-local.ps1`), not linked.

## Combat and detection (SKS, verified)

### Kills

- **`COMBAT_LOG_EVENT_UNFILTERED` is blocked** for addons. Kills, deaths and damage have to come from other signals.
- **`PARTY_KILL(attackerGUID, targetGUID)` fires outside instances**, solo too (no party needed), with readable GUIDs, and names the exact killing blow. It's the main kill source in the open world.
- **Battlegrounds:** `PARTY_KILL` still fires, but its **GUIDs are secret**.
  - Ours vs a teammate's: `UnitTokenFromGUID(attackerGUID)` returns a (secret) token when the attacker is us and `nil` for a teammate. Only test "is there one"; never compare it.
- **A pet's killing blow sends nothing:** no `PARTY_KILL`, and **no `UNIT_HEALTH` for the death** either.
  - The target only showed as dead on the next `PLAYER_TARGET_CHANGED`.
  - Fix (SKS 2.7.1): poll every 0.2 s while in combat (`C_Timer.NewTicker` from `PLAYER_REGEN_DISABLED`, plus one last check on `PLAYER_REGEN_ENABLED`). Also remember `pettarget` (via `UNIT_TARGET("pet")`) and look its GUID up with `UnitTokenFromGUID` (e.g. a nameplate) to see it die.
  - Count it as a guess only if it isn't `UnitIsTapDenied`. Give `PARTY_KILL` ~0.6 s to overrule the guess.
- **The client clears your target the moment it dies.** In battlegrounds, a target disappearing within ~0.5 s of a killing blow names the victim.
  - Your target also disappears when **you** die, so check you're alive first.

### The battleground scoreboard

- **Killing blows are hidden during the match** and all appear on the final scoreboard. Don't treat that jump as a burst of new kills.
- Kills the addon couldn't see (e.g. a pet's) can be "topped up" from the final count, but only for a match seen from the start.
- `PLAYER_PVP_KILLS_CHANGED` is the trigger to re-read the scoreboard.
- Honorable kills (`HONOR`) are readable. An honorable kill arriving near your target's disappearance means it died (rather than stealthing or running off).

### Other signals

- **Enemy health is secret in combat**, so "finish him" / low-health warnings mostly can't work.
- **Our own death:** `PLAYER_DEAD`, with the killer taken from the **Death Recap** (the entry with `overkill >= 0`). No killer in the recap almost always means falling, drowning or lava.
- **Duels:** the system chat lines "X has defeated Y in a duel" / "Y has fled".
- **Levels:** battlegrounds bracket them, so level-based logic (ganks, grey kills) only works outside them. "Grey" uses the game's own rule (no honor or XP).

## Secret values (the rule that breaks most code)

- Some values come back **secret** in combat and in restricted content: GUIDs, unit tokens, scoreboard numbers, enemy health, even `CHAT_MSG_ADDON` payloads and senders.
- **Comparing a secret value, doing arithmetic on it or concatenating it throws an error.**
- **Before touching a value that may be secret, check it.** Use `issecretvalue(v)` (wrapped as `isSecret` / `usableString` / `usableNumber` in SKS) before any comparison or arithmetic.
- **Wrap risky API calls in `pcall`.** Some return secret values or error in restricted content.
- **Safe things to do with a secret value:**
  - pass it on to a Blizzard API, e.g. `SetText` on a font string (it shows but can't be read);
  - test it for `nil`.
- A secret value may not be allowed in chat. Post without it if `SendChatMessage` fails.
- **Tables:** looking up a table by a secret GUID can fail. Don't build logic that needs it.
- **Debug logs** should print secret values as `<secret>`, never `tostring` them blindly.

## Addon messages (sync between players)

- **Setup:** register the prefix with `C_ChatInfo.RegisterAddonMessagePrefix` (≤ 16 chars); send with `C_ChatInfo.SendAddonMessage`.
- **Results:** sends return a result code; log it. `0` success, `3` addon throttle, `5` not in group, `8` channel throttle, `10` not in guild, **`11` addon message lockdown**.
- **Where they work:** party, guild and whisper work **outside instances**.
- **Battlegrounds and arenas lock all addon messages** for the whole match (result 11). SKS sends nothing there.
- **Untested:** raid and dungeon instances. Test RAID/GUILD sends inside one, in and out of combat, before designing around them.
- **Whispers:**
  - Addon whispers to a friend on another realm can trigger "No player named 'X' is currently playing." SKS hides that message for names it whispered in the last few seconds.
  - Battle.net friend info **doesn't say which realm** they're on.
- **Size and rate:** messages are ≤ 255 bytes; split long data (SKS's board goes in several `B` messages). Rate-limit both sending and **receiving** per sender (SKS: 12 per 10 s each). Expect the same message via party **and** guild, so dedupe it.
- **Everything received is untrusted:**
  - check its length, the fields' types and ranges, and pass text through a `safeText` that escapes `|`;
  - never run anything from it;
  - accept whispers only from friends.
- **Versioning:** put a version in each message (`B 2.7.0 …`). Old clients (e.g. 2.1.0) keep sending for months, so stay compatible or ignore old formats on purpose.
- **Own echo:** guild messages come back to the sender, so ignore your own (match by GUID, see below).

## Names and identity

- **Characters have a family name.** `UnitName("player")` gives "Xc", but kills, the Death Recap, the scoreboard and addon-message senders can say "Xc Bnm", "Xc-Realm" or "Xc".
  - Key players by **GUID** whenever possible.
  - When only a name is available, use the **first word, lower-cased** (`strmatch(name, "^[^%s%-]+")`).
  - Sync messages carry the sender's GUID for this reason.
- **AceDB's `db.char`** is keyed by first name + realm, so two characters with the same first name share it. Keep per-character data in `db.global[...][GUID]` instead.
- **Death Recap and chat** write names differently; normalise them before matching.

## Protected actions

- **Posting to chat** (`SendChatMessage` to guild, party or say) only works **from a click or key press**, run inside that handler. A post from an event handler is blocked ("Interface action failed because of an addon").
  - Make the post one line (≤ 255 chars). Several posts at once can arrive out of order.
  - `{skull}`, `{cross}` etc. become raid-marker icons; no other images.
- **Emotes:**
  - Built-in emotes (`C_ChatInfo.PerformEmote`, e.g. `/cheer`) work from code, but **not in combat**: queue them until `PLAYER_REGEN_ENABLED`.
  - Custom emote text needs a click or key press (SKS has the player bind `/sks emote` in a macro).
- **Screenshots:** take them ~0.8 s after the event, so the on-screen effects are in the picture.

## UI quirks

- **WoW's Options > AddOns** (`Settings.RegisterCanvasLayoutCategory` / subcategories):
  - A canvas frame must start **hidden** (`f:Hide()`). A frame created shown gets no `OnShow` when WoW shows it, so the page stays blank on first visit.
  - To open your own window from inside Options, hide `SettingsPanel` first (`HideUIPanel(SettingsPanel)` in a `pcall`).
- **Hidden frames don't run their `OnUpdate` timers.** Anything that counts down while hidden needs `GetTime()` maths.
- **Fonts:**
  - `Fonts\ARIALN.TTF` ships with every client but covers Latin scripts only; check `GetLocale()`.
  - Ship your own fonts (OFL) in `Media/Fonts` with their licences.
- **Sounds:**
  - `PlaySoundFile` with `.ogg` files.
  - Give quieter variants their own files (SKS ships 75% copies in `sounds/quiet/`, made by `tools/make_quiet.sh`; CI checks every sound has one).
  - Players can drop their own files into a `custom/` folder (restart needed).

## The Spicy suite's look and feel

- **Two themes**, switchable live (every open window, popup and the setup restyles at once):
  - **Classic WoW** (the default for new players): `UI-DialogBox-Background-Dark` + `UI-DialogBox-Border` (edge 32, insets 11) for windows; `UI-Tooltip-Background` + `UI-Tooltip-Border` (edge 16) for cards. Gold Friz headings `{1, 0.82, 0}` with a shadow, grey edges `{0.6, 0.6, 0.6}`, Blizzard button templates.
  - **Modern** (saved as `"spicy"`): flat 1 px `WHITE8X8` edges, **Bangers** headings.
  - When changing a default, never change an existing user's saved choice: migrate them once to keep what they had.
- **Modern palette** (SKS `UI.lua` `COLORS`, SSQ `Theme.lua` `spicy`):
  `bg {0.086,0.071,0.059}`, `panel {0.125,0.10,0.085}`, `field {0.07,0.06,0.05}`, `border {0.29,0.24,0.20}`, `accent {0.91,0.33,0.16}` (chilli orange), `gold {0.95,0.76,0.31}`, `text {0.93,0.90,0.87}`, `muted {0.66,0.61,0.56}`, `on {0.35,1,0.48}`.
- **Branding:** the chilli icon (`Media/Chilli.tga`, also the `.toc` `IconTexture`); the logo tile from `tools/make_art.py`.
- **Building blocks:**
  - A settings window with a grouped left menu, a tint and a 64×64 white line icon per page (`tools/make_icons.js`). Every page is also in Options > AddOns, drawn by the same builders.
  - A first-run setup, re-runnable from Home.
  - A minimap button and a slash command.
  - A "New in X.Y" popup after an update, plus a Patch notes page (`PatchNotes.lua`, `{ area, line }` entries under `new` / `fixed`).
- **Libraries:** Ace3 (AceDB, AceConsole, AceGUI, AceConfig) in `libs/`, unchanged.
- **Approved mockups:** build every element of one (fonts, icons, sample lines, badges, spacing). Compare element by element before calling it done.

## Code rules

- **Lua 5.1 allows at most 200 locals per chunk.** A big main file hits it (SKS's has). Put helpers in a table (`SPECIAL.x`) or a `do` block.
- **Escape `|`** in anything shown that came from a player or a message.
- **Sharing:** party and guild sharing may default on, whispers to friends off. Nothing is sent while its switch is off; never add a send that bypasses it.
- **No network access** in addons or scripts, apart from CI uploads (CurseForge) and Discord posts.
- **No personal details** (character or account names) in code, comments or commits. The one exception: the author credit **Spicy Bubbletea** in About and the docs.

## Testing and tooling

- **Smoke test:** `tests/ui_smoke.lua` is a fake WoW API that loads the real addon and Ace3 headless and drives every page, popup and event path. Run it with `lua5.1 tests/ui_smoke.lua <AddonFolder>`; CI runs it.
  - Add a test for every bug fixed.
  - Check the test fails without the fix.
  - Save and restore any globals a test replaces; tests share state, e.g. streaks.
- **Preview** (`tools/preview/`): `scene.lua` runs the addon in the fake WoW and records frames; `render.js` lays them out like WoW in Chromium; `shot.js` takes screenshots; `serve.js` runs on localhost:5174.
  - Use it to check every UI change and to show the user screenshots.
  - WoW's own fonts go in `tools/preview/fonts/`: git-ignored, **never committed**. Marcellus (OFL) stands in.
- **Debug log:** `/<addon> debug` writes timestamped lines (sync sends with result codes, detection decisions, `<secret>` values) to a copyable window. Ask the user to paste it when something misbehaves in game.

## Releases

- **Semver:** patch = fixes, minor = features, major = saved data or sync format breaks. Bump the `.toc` `## Version` and the Lua `VERSION`, and add `CHANGELOG.md` and `PatchNotes.lua` sections. `scripts/check-release.sh` checks them all.
- **Tags:** Claude can't push tags. The user releases with `.\scripts\release.ps1 major|minor|patch`, which runs on **Windows PowerShell 5.1**: no `&&`, nothing that only PowerShell 7 has.
- **CI:** GitHub Release, CurseForge upload and a Discord post to the addon's releases channel. Pin Actions to commit SHAs.
- **Discord:** SpicyBot posts through a Network secret for `discord.com` (send `Authorization: Bot dummy`). Never print the token or a webhook link, and show the user any post before sending it.

## Still untested

- Addon messages inside **raid and dungeon instances** (RAID, PARTY, GUILD; in and out of combat).
- Loot: which rules the server uses (personal, group or master), and which events and APIs work: `LOOT_OPENED`, `START_LOOT_ROLL`, `ENCOUNTER_LOOT_RECEIVED`, `C_LootHistory`, trade events.
- Whether secret values cover more in raids (unit health, GUIDs, encounter events).
