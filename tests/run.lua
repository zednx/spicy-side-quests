-- Headless smoke test: stubs the WoW API, loads the addon and exercises it.
-- Run from the repo root: lua5.1 tests/run.lua
local ADDON = "SpicySideQuests"
local dir = "SpicySideQuests/"

---------------------------------------------------------------------------
-- Minimal WoW API stubs
---------------------------------------------------------------------------
local frames = {}
local function newObj(kind)
	local o = { kind = kind, scripts = {}, text = "", shown = true, checked = false,
		w = 300, h = 300, points = {} }
	local mt = {}
	mt.__index = function(t, k)
		local m = rawget(mt, "methods")[k]
		if m then return m end
		-- every other CamelCase widget method is a no-op; plain fields stay nil
		if k == "Left" or k == "Middle" or k == "Right" then return nil end -- template textures
		if type(k) == "string" and k:match("^%u") then return function() end end
	end
	mt.methods = {
		SetScript = function(self, n, fn) self.scripts[n] = fn end,
		GetScript = function(self, n) return self.scripts[n] end,
		HookScript = function(self, n, fn)
			local old = self.scripts[n]
			self.scripts[n] = function(...) if old then old(...) end fn(...) end
		end,
		SetText = function(self, t)
			self.text = t or ""
			if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, true) end
		end,
		GetText = function(self) return self.text end,
		SetShown = function(self, v) self.shown = v and true or false end,
		Show = function(self) self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end,
		Hide = function(self) self.shown = false end,
		IsShown = function(self) return self.shown end,
		SetChecked = function(self, v) self.checked = v and true or false end,
		GetChecked = function(self) return self.checked end,
		GetHeight = function(self) return self.h end,
		GetSize = function(self) return self.w, self.h end,
		SetSize = function(self, w, h) self.w, self.h = w, h end,
		SetWidth = function(self, w) self.w = w end,
		SetHeight = function(self, h) self.h = h end,
		GetWidth = function(self) return self.w end,
		SetWordWrap = function(self, v) self.wrap = v end,
		-- fake text measuring: ~6px per character, 13px per line
		GetStringHeight = function(self)
			local chars = #(self.text or "")
			if not self.wrap or (self.w or 0) <= 0 then return 13 end
			return 13 * math.max(1, math.ceil(chars * 6 / self.w))
		end,
		GetPoint = function() return "CENTER", nil, "CENTER", 10, 20 end,
		HasFocus = function() return false end,
		IsMouseOver = function() return false end,
		GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end,
		CreateFontString = function() return newObj("FontString") end,
		CreateTexture = function() return newObj("Texture") end,
		GetHighlightTexture = function(self) self.hl = self.hl or newObj("Texture"); return self.hl end,
		GetNormalTexture = function(self) self.nt = self.nt or newObj("Texture"); return self.nt end,
		GetPushedTexture = function(self) self.pt = self.pt or newObj("Texture"); return self.pt end,
		GetCheckedTexture = function(self) self.ct = self.ct or newObj("Texture"); return self.ct end,
		GetThumbTexture = function(self) self.th = self.th or newObj("Texture"); return self.th end,
		GetFontString = function(self) self.fs = self.fs or newObj("FontString"); return self.fs end,
		-- Some UI skins resize frames while textures are set; simulate that when asked.
		SetNormalTexture = function()
			if FIRE_SIZE_ON_TEXTURE then
				FIRE_SIZE_ON_TEXTURE = nil -- once is enough
				for _, fr in ipairs(frames) do
					if fr.scripts.OnSizeChanged then fr.scripts.OnSizeChanged(fr) end
				end
			end
		end,
		RegisterEvent = function(self, e) self.events = self.events or {}; self.events[e] = true end,
		ClearFocus = function() end,
		GetValue = function(self) return self.value or 0 end,
		SetValue = function(self, v)
			self.value = v
			if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
		end,
	}
	local o2 = setmetatable(o, mt)
	frames[#frames + 1] = o2
	return o2
end

function CreateFrame(kind, name)
	local o = newObj(kind)
	if name then _G[name] = o end
	return o
end
function CreateFont() return newObj("Font") end
GameFontHighlight, GameFontNormal, ChatFontNormal = newObj("Font"), newObj("Font"), newObj("Font")
function GetLocale() return "enUS" end
GameTooltip = newObj("GameTooltip")
GameTooltip_Hide = function() end
UIParent = newObj("Frame")
UISpecialFrames = {}
tinsert = table.insert
SlashCmdList = {}
function IsShiftKeyDown() return false end
function GetRealZoneText() return "Durotar" end
local printed = {}
function print(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local clock = 1000000
function time() return clock end

local MAPS = { [1411] = { name = "Durotar", mapType = 3 }, [1449] = { name = "Un'Goro Crater", mapType = 3 } }
C_Map = {
	GetBestMapForUnit = function() return 1411 end,
	GetMapInfo = function(id) return MAPS[id] end,
	GetPlayerMapPosition = function()
		return { GetXY = function() return 0.5214, 0.4137 end }
	end,
	CanSetUserWaypointOnMap = function() return true end,
	SetUserWaypoint = function(p) _G.lastWaypoint = p end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
Enum = { UIMapType = { Zone = 3 } }

---------------------------------------------------------------------------
-- Load addon files in TOC order
---------------------------------------------------------------------------
local ns = {}
for line in io.lines(dir .. ADDON .. ".toc") do
	if line:match("%.lua$") then
		local chunk = assert(loadfile(dir .. line))
		chunk(ADDON, ns)
	end
end

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events and f.events[event] and f.scripts.OnEvent then
			f.scripts.OnEvent(f, event, ...)
		end
	end
end

local passed, failed = 0, 0
local function check(name, cond)
	if cond then passed = passed + 1 else failed = failed + 1; io.write("FAIL: ", name, "\n") end
end

---------------------------------------------------------------------------
-- Tests
---------------------------------------------------------------------------
-- Parsing
local t, tags, loc = ns.ParseInput("Kill boars #farming #Quest #123 @Durotar 52.1, 41.3")
check("parse text", t == "Kill boars #123")
check("parse tags", #tags == 2 and tags[1] == "farming" and tags[2] == "Quest")
check("parse loc", loc.zone == "Durotar" and loc.x == 52.1 and loc.y == 41.3)
t, tags, loc = ns.ParseInput("Find chest @here")
check("parse here", t == "Find chest" and loc.here)
t, tags, loc = ns.ParseInput("Go @Un'Goro Crater")
check("parse zone only", loc.zone == "Un'Goro Crater" and not loc.x)
t, tags, loc = ns.ParseInput("Coords @45 60")
check("parse coords only", loc.here and loc.x == 45 and loc.y == 60)

-- Load with no saved data and no inbox (standalone)
fire("ADDON_LOADED", ADDON)
check("db created", type(SpicySideQuestsDB) == "table" and SpicySideQuestsDB.categories[1] == "General")
fire("PLAYER_LOGIN")
local mainWin, mainIcon, mainOverlay = SpicySideQuestsFrame, SpicySideQuestsMini, SpicySideQuestsOverlay -- later tests build more windows

-- Add via slash command
SlashCmdList.SPICYSIDEQUESTS("add Farm Arcanite #farming @here")
local db = SpicySideQuestsDB
local id = db.order[1]
local item = db.items[id]
check("slash add", item and item.text == "Farm Arcanite" and item.category == "General")
check("here resolved", item.zone == "Durotar" and item.mapID == 1411 and item.x == 52.1 and item.y == 41.4)
check("format roundtrip", ns.FormatInput(item) == "Farm Arcanite #farming @Durotar 52.1, 41.4")

-- Categories + add into a second category
local it2 = ns:AddItem("Run SM Cathedral #group", "dungeons")
local it3 = ns:AddItem("Visit Un'Goro @Un'Goro Crater 71, 72.5", "Dungeons")
check("category dedupe", it2.category == "dungeons" and it3.category == "dungeons" and #db.categories == 2)
check("zone resolved", it3.mapID == 1449)

-- Rows
local rows = ns:BuildRows("", true)
check("rows grouped", rows[1].header == "General" and rows[2].item == item and rows[3].header == "dungeons")
check("rows count", #rows == 5)
rows = ns:BuildRows("#farm", true)
check("tag filter", #rows == 2 and rows[2].item == item)
rows = ns:BuildRows("cathedral", true)
check("text filter", #rows == 2 and rows[2].item == it2)

-- Done / hide done / ordering
ns:SetDone(it2.id, true)
rows = ns:BuildRows("", false)
check("hide done", #rows == 4)
rows = ns:BuildRows("", true)
check("done sorted last", rows[4].item == it3 and rows[5].item == it2)

-- Collapse
db.settings.collapsed.dungeons = true
rows = ns:BuildRows("", true)
check("collapse", #rows == 3 and rows[3].header == "dungeons")
db.settings.collapsed.dungeons = nil

-- Edit
ns:EditItem(it3.id, "Visit Crater #explore", "General")
check("edit", it3.text == "Visit Crater" and it3.category == "General" and it3.zone == nil and it3.tags[1] == "explore")

-- Delete -> tombstone
ns:DeleteItem(item.id)
check("tombstone", item.deleted and #ns:BuildRows("#farming", true) == 0)

-- Waypoint
it3.zone, it3.mapID, it3.x, it3.y = "Un'Goro Crater", 1449, 71, 72.5
check("waypoint", ns:SetWaypoint(it3) and lastWaypoint.m == 1449 and lastWaypoint.x == 0.71)

-- Clear completed
check("clear completed", ns:ClearCompleted() == 1 and it2.deleted)

-- Inbox merge: new item, newer update wins, older ignored, same inbox not re-applied
clock = clock + 100
local inbox = {
	generated = clock,
	categories = { "Professions" },
	items = {
		{ id = "md0001", text = "From Obsidian", tags = { "obsidian" }, category = "Professions", done = false, created = clock, updated = clock, zone = "Durotar" },
		{ id = it3.id, text = "Newer text", category = "General", done = true, updated = clock + 1 },
		{ id = it2.id, text = "Stale", category = "dungeons", updated = 1 },
	},
}
check("merge count", ns:MergeInbox(inbox) == 2)
check("merge new", db.items.md0001 and db.items.md0001.mapID == 1411 and db.items.md0001.category == "Professions")
check("merge newer wins", db.items[it3.id].text == "Newer text" and db.items[it3.id].done)
check("merge older ignored", db.items[it2.id].text == "Run SM Cathedral")
check("merge once", ns:MergeInbox(inbox) == 0)

-- Tombstone purge
clock = clock + 31 * 86400
ns:PurgeTombstones()
check("purge", db.items[item.id] == nil and db.items[it2.id] == nil and db.items.md0001 ~= nil)

-- Reload with existing saved data keeps items + settings
db.settings.fontSize = 18
local ns2 = {}
for line in io.lines(dir .. ADDON .. ".toc") do
	if line:match("%.lua$") then assert(loadfile(dir .. line))(ADDON, ns2) end
end
ns2:InitDB(SpicySideQuestsDB)
check("reload keeps data", ns2.db.items.md0001 and ns2.db.settings.fontSize == 18)

-- UI paths run without errors
ns:Refresh()
ns:ToggleSettings()
ns:ToggleUI()
ns:ToggleUI()
SlashCmdList.SPICYSIDEQUESTS("reset")
SlashCmdList.SPICYSIDEQUESTS("help")
check("help printed", #printed > 0)

-- Themes switch both ways without errors
check("default theme", ns:Theme().name == "Spicy" and ns:Theme().flat)
db.settings.theme = "modern"
ns:ApplySettings()
ns:ApplyTheme()
check("modern theme", ns:IsModern() and ns:Theme().name == "Modern")
db.settings.theme = "classic"
ns:ApplySettings()
check("back to classic", not ns:IsModern())
db.settings.theme = "bogus"
check("unknown theme falls back", ns:Theme().name == "Spicy")
check("slash commands", SLASH_SPICYSIDEQUESTS1 == "/spicy" and SLASH_SPICYSIDEQUESTS2 == "/ssq")

-- Long side quests wrap onto extra lines (and don't when wrapping is off)
db.settings.theme = "classic"
local long = ns:AddItem("This is a very long side quest that should wrap onto several lines instead of being cut off at the edge", "Wrap")
local function rowFor(item)
	for _, fr in ipairs(frames) do
		if fr.label and fr.item == item and fr.shown then return fr end
	end
end
ns:Refresh()
local rowH = db.settings.fontSize + 8
local r = rowFor(long)
check("long item has a row", r ~= nil)
check("default wraps", db.settings.wrap == true)
check("wrapped row is taller", r and r.h > rowH)
check("wrapped label is word-wrapped", r and r.label.wrap == true)
db.settings.wrap = false
ns:Refresh()
r = rowFor(long)
check("no wrap keeps one line", r and r.h == rowH and r.label.wrap == false)
db.settings.wrap = true
-- a short item stays one line
local short = ns:AddItem("Short", "Wrap")
ns:Refresh()
check("short item stays one line", rowFor(short) and rowFor(short).h == rowH)

-- Security: escaping and a hostile/malformed inbox
check("escape pipes", ns.Escape("a|Hitem:1|h[x]|h|r") == "a||Hitem:1||h[x]||h||r")
clock = clock + 1000
local before = 0
for _ in pairs(db.items) do before = before + 1 end
local ok, merged = pcall(ns.MergeInbox, ns, {
	generated = clock,
	categories = { 42, { "x" }, "Good" },
	items = {
		{ id = "../evil", text = "bad id" },
		{ id = "ok0001", text = "fine", tags = { "a", 5, {}, "b" }, category = 7, zone = {}, x = "1e999", y = 0/0, mapID = -5, done = "yes" },
		{ id = "ok0002", text = string.rep("x", 5000), category = string.rep("c", 500) },
		"not a table",
		{ id = 123, text = "number id" },
	},
})
check("hostile inbox does not error", ok)
check("hostile inbox merged only valid items", merged == 2)
local o1, o2 = db.items.ok0001, db.items.ok0002
check("tags filtered to strings", o1 and #o1.tags == 2 and o1.tags[1] == "a" and o1.tags[2] == "b")
check("bad category falls back", o1 and o1.category == "General")
check("bad zone/coords dropped", o1 and o1.zone == nil and o1.x == nil and o1.y == nil and o1.mapID == nil)
check("done must be true", o1 and o1.done == false)
check("long text capped", o2 and #o2.text == 500 and #o2.category == 120)
check("bad id rejected", db.items["../evil"] == nil)

-- A skin resizing the window while it's being built must not error (UI.lua:244 'list' nil)
do
	local ns3 = {}
	for line in io.lines(dir .. ADDON .. ".toc") do
		if line:match("%.lua$") then assert(loadfile(dir .. line))(ADDON, ns3) end
	end
	ns3.db = ns3:InitDB(SpicySideQuestsDB)
	FIRE_SIZE_ON_TEXTURE = true
	local ok, err = pcall(ns3.CreateUI, ns3)
	check("the simulated resize happened", FIRE_SIZE_ON_TEXTURE == nil)
	check("resize during window creation does not error " .. tostring(err), ok)
end

-- Minimise: the window shrinks to the chilli icon and opens again with a click
do
	local win, icon = mainWin, mainIcon
	ns:ToggleUI(true)
	ns:SetMinimized(true)
	check("minimise hides the window and shows the icon", not win:IsShown() and icon:IsShown())
	check("minimised state is saved", ns.db.settings.minimized == true)
	icon.scripts.OnClick(icon)
	check("clicking the icon opens the window", win:IsShown() and not icon:IsShown() and not ns.db.settings.minimized)
	ns:SetMinimized(true)
	ns:ToggleUI()
	check("/ssq on the icon opens the window", win:IsShown() and not icon:IsShown())
	ns:ToggleUI()
	check("/ssq hides it", not win:IsShown() and not icon:IsShown())
	ns:ToggleUI(true)
	ns:SetMinimized(true)
	ns.db.settings.hideInCombat = true
	win.scripts.OnEvent(win, "PLAYER_REGEN_DISABLED")
	check("hide in combat hides the icon too", not icon:IsShown())
	win.scripts.OnEvent(win, "PLAYER_REGEN_ENABLED")
	check("and brings it back after", icon:IsShown() and not win:IsShown())
	ns.db.settings.hideInCombat = false
	ns:ResetPosition()
	check("reset position opens the window", win:IsShown() and not icon:IsShown())
end

-- Reminder sound dropdown: built-in sounds plus LibSharedMedia sounds from other addons
do
	local plays, files = 0, {}
	local oldPS, oldPSF = PlaySound, PlaySoundFile
	PlaySound = function() plays = plays + 1 end
	PlaySoundFile = function(path) files[#files + 1] = path end
	local sounds = { ["None"] = 1, ["Bell"] = [[Interface\AddOns\Media\bell.ogg]], ["Gong |cffff0000x"] = [[Interface\AddOns\Media\gong.ogg]] }
	LibStub = function(name, silent)
		if name ~= "LibSharedMedia-3.0" then return end
		return {
			List = function(_, kind) return kind == "sound" and { "Bell", "Gong |cffff0000x", "None" } or {} end,
			Fetch = function(_, kind, key) return sounds[key] end,
		}
	end
	local choices = ns:SoundChoices()
	local names = {}
	for _, c in ipairs(choices) do names[#names + 1] = c.name end
	check("dropdown lists built-in sounds first", choices[1].key == "whisper" and choices[#ns.REMINDER_SOUNDS].key == "none")
	check("dropdown lists shared sounds, not their 'None'", choices[#ns.REMINDER_SOUNDS + 1].name == "Bell" and #choices == #ns.REMINDER_SOUNDS + 2)

	local dd = ns.soundDropdown
	dd.button.scripts.OnClick(dd.button)
	check("dropdown opens", dd.list:IsShown())
	local bell
	for _, row in ipairs(dd.rows) do if row.choice and row.choice.name == "Bell" then bell = row end end
	check("shared sound has a row", bell ~= nil)
	bell.scripts.OnClick(bell)
	check("picking a shared sound saves it and previews it", ns.db.settings.reminderSound == "lsm:Bell" and files[#files] == sounds.Bell)
	check("dropdown closes after picking", not dd.list:IsShown())
	ns:PlayReminderSound()
	check("reminders play the shared sound file", #files == 2 and files[2] == sounds.Bell)

	LibStub = nil -- the addon sharing it was removed
	ns:PlayReminderSound()
	check("a missing shared sound falls back to the default", plays == 1 and ns:ReminderSound().key == "whisper")
	LibStub = function() return nil end
	check("no LibSharedMedia: just the built-in sounds", #ns:SoundChoices() == #ns.REMINDER_SOUNDS)
	ns.db.settings.reminderSound = "whisper"
	PlaySound, PlaySoundFile, LibStub = oldPS, oldPSF, nil
end

-- Old on/off reminder sound setting becomes the default sound
do
	local db = ns2:InitDB({ settings = { reminderSound = true } })
	check("old reminderSound setting migrates", db.settings.reminderSound == "whisper")
end

-- Zone reminders: entering a zone lists its open side quests in chat and plays a sound
do
	local zone, sub, now, sounds = "Durotar", "", 5000, 0
	local oldZone = GetRealZoneText
	GetRealZoneText = function() return zone end
	GetSubZoneText = function() return sub end
	GetTime = function() return now end
	local played
	PlaySound = function(id) sounds = sounds + 1; played = id end
	local oldBest = C_Map.GetBestMapForUnit
	C_Map.GetBestMapForUnit = function() return nil end -- match by zone name here
	local function said(text)
		for _, l in ipairs(printed) do if l:find(text, 1, true) then return true end end
	end
	local function enter(z, sz)
		zone, sub = z, sz or ""
		for i = #printed, 1, -1 do printed[i] = nil end
		ns:CheckZoneReminders() -- (fire() would also reach the extra copies loaded above)
	end

	ns:AddItem("Buy a pet cat @Stormwind City")
	ns:AddItem("Visit the |cffff0000bank @Stormwind City 62.1, 75.0")
	ns:AddItem("Already done @Stormwind City")
	for _, it in pairs(ns.db.items) do if it.text == "Already done" then ns:SetDone(it.id, true) end end
	ns:AddItem("Fish in the harbour @Booty Bay")

	enter("Stormwind City")
	check("reminder lists the zone's side quests", said("side quests in Stormwind City:") and said("Buy a pet cat"))
	check("reminder shows coordinates", said("(62.1, 75.0)"))
	check("reminder escapes text", said("Visit the ||cffff0000bank"))
	check("completed side quests are not reminded", not said("Already done"))
	check("reminder plays a sound, the gentle chime by default", sounds == 1 and played == 3081)

	enter("Elwynn Forest")
	enter("Stormwind City")
	check("no repeat within the cooldown", #printed == 0 and sounds == 1)
	now = now + ns.REMINDER_COOLDOWN + 1
	enter("Stormwind City")
	check("reminds again after the cooldown", said("Buy a pet cat") and sounds == 2)

	ns.db.settings.reminderSound = "ping"
	enter("Stranglethorn Vale", "Booty Bay")
	check("the picked sound plays", played == 3175)
	check("subzones count too", said("Side quest in Booty Bay:") and said("Fish in the harbour"))

	now = now + ns.REMINDER_COOLDOWN + 1
	ns.db.settings.reminderSound = "none"
	enter("Stormwind City")
	check("sound can be turned off", said("Buy a pet cat") and sounds == 3)
	now = now + ns.REMINDER_COOLDOWN + 1
	ns.db.settings.zoneReminders = false
	enter("Stormwind City")
	check("reminders can be turned off", #printed == 0)

	GetRealZoneText, GetSubZoneText, GetTime, PlaySound = oldZone, nil, nil, nil
	C_Map.GetBestMapForUnit = oldBest

	-- ...and by map ID, so a side quest saved with a zone's map matches there
	zone, sub = "Somewhere", ""
	for i = #printed, 1, -1 do printed[i] = nil end
	ns.db.settings.zoneReminders = true
	GetRealZoneText, GetSubZoneText = function() return zone end, function() return sub end
	ns:CheckZoneReminders()
	check("matches by map ID", said("From Obsidian"))
	GetRealZoneText, GetSubZoneText = oldZone, nil
end

-- 0.5.0: the Spicy look and the view choice
do
	local fresh = ns:InitDB({})
	check("new players get the Spicy theme", fresh.settings.theme == "spicy" and fresh.settings.view == "all")
	local old = ns:InitDB({ settings = { theme = "classic", showDone = false } })
	check("players on the old default move to Spicy once", old.settings.theme == "spicy" and old.settings.spicyShown)
	check("hidden completed becomes the Open view", old.settings.view == "open")
	old.settings.theme = "classic"
	ns:InitDB(old)
	check("choosing Classic again sticks", old.settings.theme == "classic")
	local modern = ns:InitDB({ settings = { theme = "modern" } })
	check("Modern players keep Modern", modern.settings.theme == "modern")
	ns:InitDB(SpicySideQuestsDB)
end

-- The list's Open / All / Done choice
do
	local a = ns:AddItem("View open one", "Views")
	local b = ns:AddItem("View done one", "Views")
	ns:SetDone(b.id, true)
	local function has(view, item)
		for _, r in ipairs(ns:BuildRows("view", view)) do
			if r.item == item then return true end
		end
	end
	check("Open shows only open", has("open", a) and not has("open", b))
	check("Done shows only completed", has("done", b) and not has("done", a))
	check("All shows both", has("all", a) and has("all", b))
	check("booleans still work", has(true, b) and not has(false, b))
	local empty = ns:AddItem("Nothing done here", "Only open")
	local cats = {}
	for _, r in ipairs(ns:BuildRows("", "done")) do if r.header then cats[r.header] = true end end
	check("Done skips categories with nothing completed", not cats["Only open"] and cats.Views)
	local win = mainWin
	ns:ToggleUI(true)
	ns:SetMinimized(false)
	win.views.done.scripts.OnClick(win.views.done)
	check("the Done button picks Done", ns.db.settings.view == "done" and win.views.done.selected and not win.views.all.selected)
	win.views.open.scripts.OnClick(win.views.open)
	check("the Open button picks Open", ns.db.settings.view == "open" and ns.db.settings.showDone == false)
	win.views.all.scripts.OnClick(win.views.all)
	ns:DeleteItem(a.id); ns:DeleteItem(b.id); ns:DeleteItem(empty.id)
end

-- The composer: the "Adds:" line, the Add button and the category list
do
	local win = mainWin
	win.catBox:SetText("Gold")
	win.textBox:SetText("Get 500 gold #strat @Tanaris")
	local line = win.preview:GetText()
	check("Adds line shows the parsed side quest", line:find("Adds:", 1, true) and line:find("#strat", 1, true)
		and line:find("Tanaris", 1, true) and line:find("in Gold", 1, true))
	win.add.scripts.OnClick(win.add)
	local added
	for _, it in pairs(ns.db.items) do if it.text == "Get 500 gold" and not it.deleted then added = it end end
	check("Add button adds it", added and added.category == "Gold" and added.zone == "Tanaris")
	check("and clears the input", win.textBox:GetText() == "" and win.preview:GetText():find("Enter adds it to Gold", 1, true))
	win.textBox:SetText("Evil |cff00ff00green")
	check("Adds line escapes pipes", win.preview:GetText():find("||cff00ff00", 1, true))
	win.textBox:SetText("")
	win.catList.Toggle()
	check("category list opens", win.catList:IsShown())
	local pick
	for _, r in ipairs(win.catList.rows) do if r.cat == "General" then pick = r end end
	pick.scripts.OnClick(pick)
	check("picking a category fills the box and closes", win.catBox:GetText() == "General" and not win.catList:IsShown())
	ns:BeginEdit(added)
	check("editing says Save", win.add:GetText() == "Save" and win.preview:GetText():find("Saves:", 1, true))
	win.textBox.scripts.OnEscapePressed(win.textBox)
	check("Esc leaves editing", win.add:GetText() == "Add")
	ns:DeleteItem(added.id)
end

-- Minimise as the overlay: open side quests over the game world
do
	local win, icon, ov = mainWin, mainIcon, mainOverlay
	ns:ToggleUI(true)
	ns.db.settings.minStyle = "overlay"
	ns:SetMinimized(true)
	check("overlay shows instead of the chilli", ov:IsShown() and not icon:IsShown() and not win:IsShown())
	local first = ov.lines[1]:GetText()
	check("overlay lists open side quests", first ~= "" and ov.lines[1]:IsShown())
	ov.scripts.OnClick(ov)
	check("clicking the overlay opens the window", win:IsShown() and not ov:IsShown())
	ns.db.settings.minStyle = "chilli"
	ns:SetMinimized(true)
	check("chilli shows its count", icon:IsShown() and tonumber(icon.count:GetText()) ~= nil)
	ns:SetMinimized(false)
end

-- Tracked goals: items in your bags and gold
do
	local ITEMS = {
		[12590] = { "Felstriker", 4, "Interface\\Icons\\INV_Sword_1" },
		[14047] = { "Runecloth", 1, "Interface\\Icons\\INV_Fabric_1" },
	}
	local bags = { [14047] = 28 }
	local money = 226 * 10000
	C_Item = {
		GetItemInfo = function(id)
			local i = ITEMS[id]
			if i then return i[1], nil, i[2], nil, nil, nil, nil, nil, nil, i[3] end
		end,
		GetItemCount = function(id) return bags[id] or 0 end,
		GetItemIconByID = function(id) return ITEMS[id] and ITEMS[id][3] end,
	}
	function GetMoney() return money end
	local played = 0
	SOUNDKIT = { UI_QUEST_ROLLING_FORWARD_01 = 1 }
	function PlaySound() played = played + 1 end

	check("CleanTrack keeps valid goals", ns.CleanTrack("item 014047 0150") == "item 14047 150"
		and ns.CleanTrack("gold 500") == "gold 500")
	check("CleanTrack drops bad ones", not ns.CleanTrack("gold 0") and not ns.CleanTrack("item 1")
		and not ns.CleanTrack("gold 12345678") and not ns.CleanTrack(5) and not ns.CleanTrack("rep 72"))

	local link = "|cffa335ee|Hitem:12590::::::::60:::::|h[Felstriker]|h|r"
	local text, track = ns.ExtractGoal("Farm " .. link .. " from Herod")
	check("an item link becomes the goal", text == "Farm Felstriker from Herod" and track == "item 12590 1")
	text, track = ns.ExtractGoal("|cnIQ1:|Hitem:14047::::|h[Runecloth]|h|r x150 for bandages")
	check("x150 sets the count", text == "Runecloth for bandages" and track == "item 14047 150")
	text, track = ns.ExtractGoal("Stack of 20x |Hitem:14047|h[Runecloth]|h")
	check("20x works too", text == "Stack of Runecloth" and track == "item 14047 20")
	text, track = ns.ExtractGoal("Learn |cff71d5ff|Hspell:133|h[Fireball]|h|r")
	check("other links keep their name, no goal", text == "Learn Fireball" and track == nil)
	text, track = ns.ExtractGoal("now x200", "item 14047 150")
	check("editing keeps the goal and changes the count", text == "now" and track == "item 14047 200")

	local t2, g2 = ns.GoldInput("500")
	local t3, g3 = ns.GoldInput("Save for the mount 5000g")
	check("gold input", t2 == "Get 500 gold" and g2 == "gold 500" and t3 == "Save for the mount" and g3 == "gold 5000"
		and ns.GoldInput("no amount") == nil)

	local cloth = ns:AddItem("|Hitem:14047|h[Runecloth]|h x150", "General")
	local gold = ns:AddItem("Get 500 gold", "General", "gold 500")
	local g = ns:Goal(cloth)
	check("item progress from the bags", g.kind == "item" and g.have == 28 and g.need == 150
		and g.name == "Runecloth" and ns.GoalText(g) == "28 / 150")
	check("gold progress", ns.GoalText(ns:Goal(gold)) == "226 / 500 g")
	check("rarity colour", ns.QualityName(ns:Goal({ track = "item 12590 1" })) == "|cffa335eeFelstriker|r")

	ns:Refresh()
	local row
	for _, r in ipairs(mainWin.rows or {}) do if r.item == cloth.id or (r.data and r.data.item == cloth) then row = r end end
	if row then
		check("rows show the icon, count and bar", row.icon:IsShown() and row.progress:GetText() == "28 / 150" and row.barBg:IsShown())
	end

	check("not ticked off below the target", ns:CheckGoals() == 0 and not cloth.done)
	bags[14047] = 150
	money = 600 * 10000
	check("ticked off once reached", ns:CheckGoals() == 2 and cloth.done and gold.done and played == 1)
	-- unticked by hand while still reached: stays open
	ns:KeepOpen(cloth.id, true)
	ns:SetDone(cloth.id, false)
	check("unticking a reached goal by hand sticks", not cloth.done)
	-- added when already reached: ticked off straight away
	local have = ns:AddItem("|Hitem:14047|h[Runecloth]|h x10", "General")
	check("a goal already reached ticks off when added", have.done)
	ns:DeleteItem(have.id)

	-- the composer: Gold chip, shift-click linking
	local win = mainWin
	ns:ToggleUI(true)
	win.chips.gold.scripts.OnClick(win.chips.gold)
	win.textBox:SetText("750")
	check("Gold chip: Adds line shows the goal", win.preview:GetText():find("Get 750 gold", 1, true)
		and win.badge.text:GetText() == "tracks your gold" and win.badge:IsShown() and win.previewBox:IsShown())
	win.add.scripts.OnClick(win.add)
	local added
	for _, it in pairs(ns.db.items) do if it.text == "Get 750 gold" and not it.deleted then added = it end end
	check("Gold chip adds a gold goal", added and added.track == "gold 750")
	win.chips.note.scripts.OnClick(win.chips.note)
	win.textBox.HasFocus = function() return true end
	win.textBox.Insert = function(self, s) self:SetText(self:GetText() .. s) end
	ns.InsertLink(link)
	check("shift-click links into the input and picks Item", win.textBox:GetText() == link and win.chips.item.selected)
	check("Adds line: rarity colour and bags", win.preview:GetText():find("|cffa335eeFelstriker|r", 1, true)
		and win.badge.text:GetText() == "tracks your bags")
	win.textBox:SetText("")
	win.chips.note.scripts.OnClick(win.chips.note)
	win.textBox.HasFocus = nil
	for _, it in ipairs({ cloth, gold, added }) do ns:DeleteItem(it.id) end

	-- the companion's track is checked when merged
	check("markdown goals are checked", ns.CleanTrack("item 12590 x") == nil)
end

-- Reputation, currency, skill and craft goals, and their pickers
do
	local FACTIONS = { [72] = { name = "Stormwind", reaction = 6, currentStanding = 17220, currentReactionThreshold = 9000, nextReactionThreshold = 21000 } }
	C_Reputation = {
		GetFactionDataByID = function(id) return FACTIONS[id] end,
		GetNumFactions = function() return 2 end,
		GetFactionDataByIndex = function(i)
			if i == 1 then return { name = "Alliance", isHeader = true, factionID = 0 } end
			return { name = "Stormwind", factionID = 72, reaction = 6 }
		end,
	}
	local marks = 1200
	C_CurrencyInfo = {
		GetCurrencyInfo = function(id) if id == 1901 then return { name = "Honor", quantity = marks, iconFileID = 1, quality = 1 } end end,
		GetCurrencyListSize = function() return 1 end,
		GetCurrencyListInfo = function() return { name = "Honor", quantity = marks, iconFileID = 1, quality = 1, currencyID = 1901 } end,
	}
	local tailoring = 175
	function GetProfessions() return 1, nil end
	function GetProfessionInfo() return "Tailoring", "icon", tailoring, 225, 0, 0, 197 end
	function UnitGUID() return "Player-1-0001" end
	local bags = { [13423] = 2, [13467] = 0, [3371] = 4, [13512] = 0 }
	C_Item.GetItemCount = function(id) return bags[id] or 0 end
	C_TradeSkillUI = {
		GetAllRecipeIDs = function() return { 17637 } end,
		GetRecipeInfo = function() return { name = "Flask of Supreme Power", icon = "flask", learned = true } end,
		GetBaseProfessionInfo = function() return { professionName = "Alchemy" } end,
		GetRecipeSchematic = function()
			return { outputItemID = 13512, reagentSlotSchematics = {
				{ reagents = { { itemID = 13423 } }, quantityRequired = 1 },
				{ reagents = { { itemID = 13467 } }, quantityRequired = 1 },
				{ reagents = { { itemID = 3371 } }, quantityRequired = 1 } } }
		end,
	}

	check("CleanTrack: the new kinds", ns.CleanTrack("rep 72 7") == "rep 72 7" and ns.CleanTrack("currency 01901 2000") == "currency 1901 2000"
		and ns.CleanTrack("skill 197 300") == "skill 197 300" and ns.CleanTrack("craft 17637 2") == "craft 17637 2")
	check("CleanTrack: bad ones", not ns.CleanTrack("rep 72 9") and not ns.CleanTrack("skill 197 12345") and not ns.CleanTrack("craft 1 0"))

	local rep = ns:Goal({ track = "rep 72 7" })
	check("reputation progress: standing and points", rep.have == 6 and not rep.done and rep.text:find("Honored", 1, true)
		and rep.text:find("8,220 / 12,000", 1, true) and math.abs(rep.frac - 8220 / 12000) < 0.001)
	check("reputation goal title", ns.GoalTitle("rep 72 7") == "Stormwind to Revered")
	local cur = ns:Goal({ track = "currency 1901 2000" })
	check("currency progress", cur.have == 1200 and cur.text == "1,200 / 2,000" and cur.name == "Honor")
	local sk = ns:Goal({ track = "skill 197 300" })
	check("skill progress", sk.have == 175 and sk.text == "175 / 300" and ns.GoalTitle("skill 197 300") == "Tailoring to 300")

	check("recipes are read from the profession window", ns:LearnRecipes() == 1 and ns:KnownRecipes()[1].name == "Flask of Supreme Power")
	local craft = ns:Goal({ track = "craft 17637 2" })
	check("craft: materials times the count", #craft.mats == 3 and craft.mats[1].need == 2 and craft.mats[1].have == 2
		and craft.matsReady == 2 and craft.text == "mats 2/3 · 0 / 2")
	check("craft goal title", ns.GoalTitle("craft 17637 2") == "Craft 2x Flask of Supreme Power")
	local text, track = ns.ExtractGoal("|cff71d5ff|Henchant:17637|h[Alchemy: Flask of Supreme Power]|h|r x3")
	check("a known recipe's link becomes a craft", track == "craft 17637 3" and text == "Alchemy: Flask of Supreme Power")
	text, track = ns.ExtractGoal("Farm |cffffffff|Hcurrency:1901:0|h[Honor]|h|r x5000")
	check("a currency link becomes a currency goal", track == "currency 1901 5000" and text == "Farm Honor")

	-- the window: seven chips in two lines, pickers, the picked goal added
	local win = mainWin
	ns:ToggleUI(true)
	check("seven chips", win.chips.craft and win.chips.rep and win.chips.currency and win.chips.skill)
	win.chips.rep.scripts.OnClick(win.chips.rep)
	local p = win.picker
	check("Reputation opens its picker, listing factions (not headers)", p:IsShown() and p.rows[1].entry
		and p.rows[1].entry.name == "Stormwind" and not p.rows[2]:IsShown())
	p.rows[1].scripts.OnClick(p.rows[1])
	check("picking a faction fills the input", not p:IsShown() and win.textBox:GetText() == "Stormwind to Revered"
		and win.badge.text:GetText() == "tracks your reputation")
	win.add.scripts.OnClick(win.add)
	local added
	for _, it in pairs(ns.db.items) do if it.text == "Stormwind to Revered" and not it.deleted then added = it end end
	check("and Add saves it with its goal", added and added.track == "rep 72 7")

	win.chips.currency.scripts.OnClick(win.chips.currency)
	p.rows[1].scripts.OnClick(p.rows[1])
	check("currency needs an amount first", p:IsShown() and win.textBox:GetText() == "")
	p.amount:SetText("2000")
	p.rows[1].scripts.OnClick(p.rows[1])
	check("then it's picked", win.textBox:GetText() == "Get 2,000 Honor")
	win.chips.craft.scripts.OnClick(win.chips.craft)
	check("the craft picker lists known recipes", p.rows[1].entry and p.rows[1].entry.id == 17637)
	p.amount:SetText("2")
	p.rows[1].scripts.OnClick(p.rows[1])
	check("picking a recipe with a quantity", win.textBox:GetText() == "Craft 2x Flask of Supreme Power")
	win.chips.note.scripts.OnClick(win.chips.note)
	check("going back to Note drops the picked goal", win.textBox:GetText() == "")
	ns:DeleteItem(added.id)

	-- reaching it ticks it off
	local goal = ns:AddItem("Tailoring to 200", "General", "skill 197 200")
	check("not yet at 175", not goal.done)
	tailoring = 200
	ns:CheckGoals()
	check("ticked off at 200", goal.done)
	ns:DeleteItem(goal.id)
end

-- Per-character categories: "## Sleeping Bag Quest [for:: Spicy Kaelia]" is only for that character
do
	local oldName, oldUnmod, oldGet = UnitName, UnitNameUnmodified, GetUnitName
	local owners = ns.CategoryOwners("Sleeping Bag Quest [for:: Spicy Kaelia, Spicy Doran]")
	check("owners parsed", owners and #owners == 2 and owners[1] == "Spicy Kaelia" and owners[2] == "Spicy Doran")
	check("no owners", ns.CategoryOwners("Sleeping Bag Quest") == nil and ns.CategoryOwners("Gold @ 500") == nil)
	check("empty field", ns.CategoryOwners("Bags [for:: ]") == nil)
	check("field is case-insensitive", #ns.CategoryOwners("Bags [For:: Spicy Kaelia]") == 1)
	check("label drops the field", ns.CategoryLabel("Sleeping Bag Quest [for:: Spicy Kaelia]") == "Sleeping Bag Quest")
	check("label of a plain category", ns.CategoryLabel("Errands") == "Errands")

	-- until the game says who's playing, nothing is hidden
	UnitName, UnitNameUnmodified, GetUnitName = nil, nil, nil
	ns.ResetPlayerName()
	check("unknown player sees everything", ns:IsMyCategory("Bags [for:: Someone Else]"))

	-- WoW Forever: a given name and a family name
	UnitNameUnmodified = function() return "Spicy", "Kaelia" end
	UnitName = function() return "Spicy" end
	ns.ResetPlayerName()
	check("full name read", ns.PlayerFullName() == "Spicy Kaelia")
	check("full name matches", ns:IsMyCategory("Bags [for:: Spicy Kaelia]") and ns:IsMyCategory("Bags [for:: spicy kaelia]"))
	check("same given name, other family name doesn't", not ns:IsMyCategory("Bags [for:: Spicy Doran]"))
	check("given name alone doesn't", not ns:IsMyCategory("Bags [for:: Spicy]"))
	check("one of several", ns:IsMyCategory("Bags [for:: Spicy Doran, Spicy Kaelia]"))
	check("untagged is everyone's", ns:IsMyCategory("Bags") and ns:IsMyCategory("Bags @Spicy"))

	-- a client that can't read the family name falls back to the given name (shown, not hidden)
	UnitNameUnmodified = nil
	ns.ResetPlayerName()
	check("given name only", ns.PlayerFullName() == "Spicy" and ns:IsMyCategory("Bags [for:: Spicy Doran]"))
	check("other given name still hidden", not ns:IsMyCategory("Bags [for:: Salty Doran]"))
	-- ...or reads it from the full unit name
	GetUnitName = function() return "Spicy Kaelia" end
	ns.ResetPlayerName()
	check("full name from GetUnitName", ns.PlayerFullName() == "Spicy Kaelia")
	UnitNameUnmodified, GetUnitName = function() return "Spicy", "Kaelia" end, oldGet
	ns.ResetPlayerName()

	-- the list, the counts, reminders and goals skip another character's side quests
	db.settings.charView = "me"
	local MINE, THEIRS = "Sleeping Bag [for:: Spicy Kaelia]", "Sleeping Bag [for:: Spicy Doran]"
	local mine = ns:AddItem("Mine @Durotar", MINE)
	local theirs = ns:AddItem("Theirs @Durotar", THEIRS)
	local shared = ns:AddItem("Shared @Durotar", "Errands")
	local function listed(it)
		for _, r in ipairs(ns:BuildRows("", "all")) do if r.item == it then return true end end
	end
	local function header(cat)
		for _, r in ipairs(ns:BuildRows("", "all")) do if r.header == cat then return r end end
	end
	check("mine listed", listed(mine) and listed(shared))
	check("theirs hidden", not listed(theirs) and not header(THEIRS))
	local due = {}
	for _, it in ipairs(ns:DueReminders()) do due[it] = true end
	check("reminder for mine", due[mine] and due[shared])
	check("no reminder for theirs", not due[theirs])
	ns:Refresh()

	SlashCmdList.SPICYSIDEQUESTS("others")
	check("slash toggles others", ns:CharView() == "all")
	check("theirs shown on request", listed(theirs) and header(THEIRS).other)
	check("mine not marked other", not header(MINE).other)
	-- (collapse the rest so both headers fit in the window)
	local collapsed = db.settings.collapsed
	db.settings.collapsed = {}
	for _, c in ipairs(db.categories) do
		if c ~= MINE and c ~= THEIRS then db.settings.collapsed[c] = true end
	end
	ns:Refresh()
	local function headerRow(cat)
		for _, fr in ipairs(frames) do
			if fr.label and fr.header == cat and fr.shown then return fr end
		end
	end
	local mineRow, theirsRow = headerRow(MINE), headerRow(THEIRS)
	check("my header hides the field", mineRow and not mineRow.label.text:find("for::", 1, true) and mineRow.label.text:upper():find("SLEEPING BAG", 1, true))
	check("their header says who it's for", theirsRow and theirsRow.label.text:find("(Spicy Doran)", 1, true))
	db.settings.collapsed = collapsed
	for _, it in ipairs(ns:DueReminders()) do due[it] = true end
	check("still no reminder for theirs", not due[theirs])
	SlashCmdList.SPICYSIDEQUESTS("others")
	check("slash toggles back", ns:CharView() == "me")
	local n = #printed
	SlashCmdList.SPICYSIDEQUESTS("me")
	check("/ssq me names the character", printed[n + 1] and printed[n + 1]:find("Spicy Kaelia", 1, true))

	-- another character's gold goal isn't ticked off by this character's gold
	local oldMoney = GetMoney
	GetMoney = function() return 1000 * 10000 end
	local gold = ns:AddItem("Their mount", "Saving [for:: Spicy Doran]", "gold 500")
	local myGold = ns:AddItem("My mount", "Saving [for:: Spicy Kaelia]", "gold 500")
	ns:CheckGoals()
	check("their goal stays open", not gold.done)
	check("my goal ticks off", myGold.done)
	GetMoney = oldMoney

	for _, it in ipairs({ gold, myGold }) do ns:DeleteItem(it.id) end

	-- a side quest can carry its own [for:: ...], which wins over its heading's
	local t2, _, loc2 = ns.ParseInput("Get the bag @Durotar 40, 50 [for:: Spicy Doran]")
	check("field kept out of the place", loc2 and loc2.zone == "Durotar" and loc2.x == 40)
	check("field kept at the end of the text", t2 == "Get the bag [for:: Spicy Doran]")
	check("field alone isn't a side quest", ns.ParseInput("[for:: Spicy Doran]") == "")
	check("strip", ns.StripFor("Get the bag [for:: Spicy Doran]") == "Get the bag")
	check("with", ns.WithFor("Get the bag [for:: Spicy Doran]", { "Spicy Kaelia" }) == "Get the bag [for:: Spicy Kaelia]"
		and ns.WithFor("Get the bag [for:: Spicy Doran]", nil) == "Get the bag")
	db.settings.collapsed = {}
	local hers = ns:AddItem("Step 1 [for:: Spicy Doran]", "Errands")
	local mineInTheirs = ns:AddItem("Step 2 @Durotar [for:: Spicy Kaelia]", THEIRS)
	check("own field hides it", not listed(hers))
	check("own field wins over the heading", listed(mineInTheirs) and not header(THEIRS).other)
	check("edit box puts the field last", ns.FormatInput(mineInTheirs) == "Step 2 @Durotar [for:: Spicy Kaelia]")
	due = {}
	for _, it in ipairs(ns:DueReminders()) do due[it] = true end
	check("reminder follows the side quest's own field", due[mineInTheirs] and not due[hers])

	-- the window: a row shows the text without the field
	db.settings.collapsed = {}
	for _, c in ipairs(db.categories) do if c ~= THEIRS then db.settings.collapsed[c] = true end end
	ns:Refresh()
	local function itemRow(it)
		for _, fr in ipairs(frames) do
			if fr.label and fr.item == it and fr.shown then return fr end
		end
	end
	local r2 = itemRow(mineInTheirs)
	check("row hides the field", r2 and r2.label.text:find("Step 2", 1, true) and not r2.label.text:find("for::", 1, true))

	-- right-click: assign it to characters
	r2.scripts.OnClick(r2, "RightButton")
	local m = ns.menu
	check("right-click opens the menu", m and m:IsShown() and m.entries[1].text == "Edit")
	local function entry(text)
		for i, e in ipairs(m.entries) do
			if (e.text or ""):sub(1, #text) == text then return m.rows[i - m.offset], e end
		end
	end
	check("known characters listed", entry("Spicy Kaelia") and entry("Spicy Doran"))
	local row, e = entry("Spicy Doran")
	row.scripts.OnClick(row)
	local owners = ns.ForNames(mineInTheirs.text)
	check("ticking adds a character", owners and #owners == 2 and m:IsShown())
	row = entry("Spicy Kaelia")
	row.scripts.OnClick(row)
	check("unticking removes one", ns.ForNames(mineInTheirs.text)[1] == "Spicy Doran" and #ns.ForNames(mineInTheirs.text) == 1)
	check("and it's gone from this list", not listed(mineInTheirs))
	m:Hide()

	-- right-click a heading: the whole heading
	ns:SetCharView("all")
	ns:Refresh()
	local hr = headerRow(THEIRS)
	hr.scripts.OnClick(hr, "RightButton")
	check("heading menu", m:IsShown() and m.entries[1].text == "Add a side quest here")
	row = entry("Spicy Kaelia")
	row.scripts.OnClick(row)
	local NEW = "Sleeping Bag [for:: Spicy Doran, Spicy Kaelia]"
	check("heading renamed", theirs.category == NEW and mineInTheirs.category == NEW)
	local hasNew, hasOld = false, false
	for _, c in ipairs(db.categories) do hasNew = hasNew or c == NEW; hasOld = hasOld or c == THEIRS end
	check("category list follows", hasNew and not hasOld)
	row = entry("Everyone")
	row.scripts.OnClick(row)
	check("Everyone drops the field (and joins the plain heading)", theirs.category == "Sleeping Bag")
	m:Hide()
	ns:SetCategoryOwners("Sleeping Bag", { "Spicy Doran" })
	check("back to Doran's", theirs.category == "Sleeping Bag [for:: Spicy Doran]")

	-- the composer's "for" chip writes the field into the input
	local win = mainWin
	win.catBox:SetText("Errands")
	win.textBox:SetText("Fish @Durotar")
	win.forChip.scripts.OnClick(win.forChip)
	check("chip opens the menu", m:IsShown())
	row = entry("Spicy Doran")
	row.scripts.OnClick(row)
	check("chip writes the field", win.textBox:GetText() == "Fish @Durotar [for:: Spicy Doran]")
	check("chip says who", win.forChip.label.text:find("Spicy Doran", 1, true))
	check("Adds line says who", win.preview.text:find("for Spicy Doran", 1, true) and not win.preview.text:find("for::", 1, true))
	row = entry("Everyone")
	row.scripts.OnClick(row)
	check("Everyone clears it", win.textBox:GetText() == "Fish @Durotar")
	m:Hide()
	win.textBox:SetText("")

	-- the list's character filter
	db.settings.collapsed = {}
	ns:SetCharView("me")
	win.viewChar.scripts.OnClick(win.viewChar)
	check("filter menu", m:IsShown() and m.entries[2].tick)
	row = entry("Spicy Doran")
	row.scripts.OnClick(row)
	check("show Doran's list", ns:CharView() == "Spicy Doran" and listed(theirs) and listed(hers) and not listed(mine))
	check("title says whose", win.openCount.text:find("Spicy Doran", 1, true))
	due = {}
	for _, it in ipairs(ns:DueReminders()) do due[it] = true end
	check("reminders stay this character's", not due[theirs] and not due[hers])
	SlashCmdList.SPICYSIDEQUESTS("as me")
	check("/ssq as me", ns:CharView() == "me" and listed(mine) and not listed(theirs))
	SlashCmdList.SPICYSIDEQUESTS("as spicy doran")
	check("/ssq as a name", ns:CharView() == "spicy doran" and listed(theirs))
	SlashCmdList.SPICYSIDEQUESTS("as Spicy Kaelia")
	check("viewing yourself is 'me'", ns:CharView() == "me")

	-- characters are remembered as you log in
	db.characters = nil
	ns:RememberMe()
	check("remembered", db.characters and db.characters["Spicy Kaelia"])
	local known = ns:KnownCharacters()
	check("this character first", known[1] == "Spicy Kaelia")

	db.settings.collapsed = collapsed
	for _, it in ipairs({ mine, theirs, shared, hers, mineInTheirs }) do ns:DeleteItem(it.id) end
	UnitName, UnitNameUnmodified, GetUnitName = oldName, oldUnmod, oldGet
	ns.ResetPlayerName()
end

print = _G.print
io.write(string.format("%d passed, %d failed\n", passed, failed))
os.exit(failed == 0 and 0 or 1)
