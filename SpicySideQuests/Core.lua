-- Spicy Side Quests: data model, persistence and slash commands.
-- Works fully standalone; the companion app only feeds Inbox.lua.
local ADDON, ns = ...
ns.VERSION = "0.6.0"
ns.DEFAULT_CATEGORY = "General"
ns.TOMBSTONE_DAYS = 30

ns.DEFAULT_SETTINGS = {
	bgAlpha = 0.75,      -- background opacity
	alpha = 1.0,         -- whole window opacity
	fontSize = 13,
	locked = false,
	showDone = true,     -- (older setting: the list's view is now `view`)
	view = nil,          -- "open" | "all" | "done" (set from showDone on first load)
	wrap = true,         -- long side quests wrap onto extra lines
	hideInCombat = false,
	zoneReminders = true, -- list a zone's side quests in chat when you arrive
	reminderSound = "whisper", -- and play this sound (see ns.REMINDER_SOUNDS; "none" = silent)
	shown = true,
	minimized = false,   -- shrunk down to the chilli icon (or the overlay)
	minStyle = "chilli", -- what minimise shows: "chilli" (icon with a count) | "overlay" (see-through list)
	width = 320,
	height = 400,
	point = nil,         -- { point, relPoint, x, y }
	theme = "spicy",     -- "spicy" | "classic" | "modern"
	lastCategory = "General",
	collapsed = {},      -- [category] = true
	charView = "me",     -- whose side quests the list shows: "me", "all" or a character's name
}

local function copyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then
				dst[k] = {}
				copyDefaults(dst[k], v)
			else
				dst[k] = v
			end
		end
	end
end

local function now()
	return time()
end

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
ns.trim = trim

-- WoW treats "|" as an escape character (colours, textures, clickable links).
-- Every user-supplied string must go through this before it is displayed.
function ns.Escape(s)
	return (tostring(s):gsub("|", "||"))
end

function ns.Print(msg)
	print("|cffff7a3dSpicy Side Quests:|r " .. tostring(msg))
end

---------------------------------------------------------------------------
-- IDs
---------------------------------------------------------------------------
local ID_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789"

function ns:NewID()
	local id
	repeat
		local t = {}
		for i = 1, 6 do
			local n = math.random(1, #ID_CHARS)
			t[i] = ID_CHARS:sub(n, n)
		end
		id = table.concat(t)
	until not self.db.items[id]
	return id
end

---------------------------------------------------------------------------
-- Text parsing: "Kill boars #farming #quest @Durotar 52.1, 41.3"
---------------------------------------------------------------------------
-- Returns text, tags, loc where loc = { here = true } | { zone, x, y } | nil
function ns.ParseInput(input)
	-- "[for:: Name]" is pulled out first (so "@" can't swallow it) and put back at the end
	local names = ns.ForNames(input)
	input = input:gsub("%s*" .. ns.FOR_FIELD, " ")
	local tags, seen = {}, {}
	local text = input:gsub("#([%w_/%-]+)", function(tag)
		if tag:find("%a") then -- Obsidian tags need a non-digit
			local lower = tag:lower()
			if not seen[lower] then
				seen[lower] = true
				tags[#tags + 1] = tag
			end
			return ""
		end
	end)

	local loc
	local at = text:find("@", 1, true)
	if at then
		local spec = trim(text:sub(at + 1))
		text = text:sub(1, at - 1)
		if spec:lower() == "here" then
			loc = { here = true }
		elseif spec ~= "" then
			local zone, x, y = spec:match("^(.-)%s*(%d+%.?%d*)%s*[,%s]%s*(%d+%.?%d*)$")
			if x then
				loc = { zone = trim(zone) ~= "" and trim(zone) or nil, x = tonumber(x), y = tonumber(y) }
				if not loc.zone then loc.here = true end -- coords in current zone
			else
				loc = { zone = spec }
			end
		end
	end

	text = trim(text:gsub("%s+", " "))
	if names and text ~= "" then text = ns.WithFor(text, names) end
	return text, tags, loc
end

-- Inverse of ParseInput, used to prefill the edit box (an item goal's count as "x150").
function ns.FormatInput(item)
	local parts = { ns.StripFor(item.text) }
	-- the count of a counted goal (items, currencies, crafts), so editing keeps it
	local kind, count = (ns.CleanTrack(item.track) or ""):match("^(%a+) %d+ (%d+)$")
	if count and count ~= "1" and (kind == "item" or kind == "currency" or kind == "craft") then
		parts[#parts + 1] = "x" .. count
	end
	for _, tag in ipairs(item.tags or {}) do
		parts[#parts + 1] = "#" .. tag
	end
	if item.zone or item.x then
		local loc = "@" .. (item.zone or "")
		if item.x and item.y then
			loc = loc .. (item.zone and " " or "") .. string.format("%.1f, %.1f", item.x, item.y)
		end
		parts[#parts + 1] = loc
	end
	local names = ns.ForNames(item.text)
	if names then parts[#parts + 1] = "[for:: " .. table.concat(names, ", ") .. "]" end
	return table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
function ns:EnsureCategory(name)
	name = (name and trim(name) ~= "") and trim(name) or self.DEFAULT_CATEGORY
	for _, c in ipairs(self.db.categories) do
		if c:lower() == name:lower() then
			return c
		end
	end
	table.insert(self.db.categories, name)
	return name
end

-- Applies a parsed location to an item (resolving "@here").
function ns:ApplyLocation(item, loc)
	if not loc then return end
	if loc.here then
		local zone, mapID, x, y = self.GetPlayerLocation()
		item.zone = zone
		item.mapID = mapID
		item.x, item.y = loc.x or x, loc.y or y
	else
		item.zone = loc.zone
		item.mapID = self.ResolveMapID and self.ResolveMapID(loc.zone) or nil
		item.x, item.y = loc.x, loc.y
	end
end

-- input may hold item links (see ExtractGoal in Track.lua); track: a goal to use instead.
function ns:AddItem(input, category, track)
	local found
	input, found = self.ExtractGoal(input)
	local text, tags, loc = self.ParseInput(input)
	if text == "" then return nil end
	local t = now()
	local item = {
		id = self:NewID(),
		text = text,
		tags = tags,
		category = self:EnsureCategory(category),
		done = false,
		track = self.CleanTrack(track) or found,
		created = t,
		updated = t,
	}
	self:ApplyLocation(item, loc)
	self.db.items[item.id] = item
	table.insert(self.db.order, item.id)
	self:Changed()
	return item
end

function ns:EditItem(id, input, category)
	local item = self.db.items[id]
	if not item then return end
	local track
	input, track = self.ExtractGoal(input, item.track)
	local text, tags, loc = self.ParseInput(input)
	if text == "" then return end
	item.text, item.tags, item.track = text, tags, track
	item.category = self:EnsureCategory(category)
	item.zone, item.mapID, item.x, item.y = nil, nil, nil, nil
	self:ApplyLocation(item, loc)
	item.updated = now()
	self:Changed()
	return item
end

function ns:SetDone(id, done)
	local item = self.db.items[id]
	if not item then return end
	item.done = done and true or false
	item.updated = now()
	self:Changed()
end

-- Deleted items are kept as tombstones so the companion app can sync the delete.
function ns:DeleteItem(id)
	local item = self.db.items[id]
	if not item then return end
	item.deleted = true
	item.updated = now()
	self:Changed()
end

function ns:ClearCompleted()
	local n = 0
	for _, item in pairs(self.db.items) do
		if item.done and not item.deleted then
			item.deleted = true
			item.updated = now()
			n = n + 1
		end
	end
	self:Changed()
	return n
end

function ns:PurgeTombstones()
	local cutoff = now() - self.TOMBSTONE_DAYS * 86400
	local keep = {}
	for _, id in ipairs(self.db.order) do
		local item = self.db.items[id]
		if item and item.deleted and (item.updated or 0) < cutoff then
			self.db.items[id] = nil
		elseif item then
			keep[#keep + 1] = id
		end
	end
	self.db.order = keep
end

---------------------------------------------------------------------------
-- Characters: "[for:: Spicy Kaelia]" in a heading or a side quest ties it to characters
---------------------------------------------------------------------------
-- WoW Forever names are a given name and a family name ("Spicy Kaelia"), unique per region.
-- They're compared whole, ignoring case and spaces, so "Spicy Kaelia" never matches "Spicy Doran".
-- A side quest's own field wins over its heading's.
local FOR_FIELD = "%[[Ff][Oo][Rr]::([^%]]*)%]"
ns.FOR_FIELD = FOR_FIELD

local function nameKey(s)
	return (s:gsub("%s+", ""):lower())
end
ns.NameKey = nameKey

-- The characters in every "[for:: A, B]" field of a text (as written, trimmed, no repeats),
-- or nil when there's none (or only empty ones).
function ns.ForNames(s)
	if type(s) ~= "string" then return nil end
	local names, seen
	for list in s:gmatch(FOR_FIELD) do
		for name in list:gmatch("[^,;]+") do
			name = trim(name)
			if name ~= "" then
				names, seen = names or {}, seen or {}
				if not seen[nameKey(name)] then
					seen[nameKey(name)] = true
					names[#names + 1] = name
				end
			end
		end
	end
	return names
end
ns.CategoryOwners = ns.ForNames

-- A text without its "[for:: ...]" fields.
function ns.StripFor(s)
	if type(s) ~= "string" then return s end
	if not s:find("::", 1, true) then return s end
	return trim((s:gsub("%s*" .. FOR_FIELD, ""):gsub("%s+", " ")))
end

-- The category's name without its field, for headers.
function ns.CategoryLabel(cat)
	local label = ns.StripFor(tostring(cat))
	return label ~= "" and label or tostring(cat)
end

-- A text with its fields replaced by one "[for:: a, b]" at the end (none when names is empty).
function ns.WithFor(s, names)
	local out = ns.StripFor(s or "")
	if names and #names > 0 then
		out = (out ~= "" and (out .. " ") or "") .. "[for:: " .. table.concat(names, ", ") .. "]"
	end
	return out
end

-- Who a side quest is for: its own field, else its heading's (nil = everyone).
function ns.ItemOwners(item)
	return ns.ForNames(item.text) or ns.ForNames(item.category)
end

-- This character's full name ("Spicy Kaelia"), or just the given name if the family name
-- can't be read, or nil if the game hasn't said yet.
local myName
function ns.PlayerFullName()
	if myName then return myName end
	local function usable(v) return type(v) == "string" and v ~= "" and v ~= UNKNOWNOBJECT end
	local given, family
	pcall(function()
		if UnitNameUnmodified then given, family = UnitNameUnmodified("player") end
	end)
	if not usable(given) then
		pcall(function() given = UnitName and UnitName("player") end)
	end
	if not usable(given) then return nil end
	if usable(family) and not given:find(" ", 1, true) then
		myName = given .. " " .. family
	else
		-- (some clients put the family name in the full unit name instead)
		local full
		pcall(function() full = GetUnitName and GetUnitName("player", false) end)
		if usable(full) and full:find(" ", 1, true) and full:sub(1, #given) == given then
			myName = full
		else
			myName = given
		end
	end
	return myName
end
function ns.ResetPlayerName() myName = nil end -- (tests)

-- True when a list of names (nil = everyone) includes who (a full name; nil = not known yet).
function ns.IsFor(names, who)
	if not names or not who then return true end -- don't hide anything until we know who's playing
	local whole = who:find(" ", 1, true)
	who = nameKey(who)
	for _, name in ipairs(names) do
		-- without the family name, match on the given name only: better shown twice than hidden
		if nameKey(whole and name or (name:match("^%S+") or name)) == who then return true end
	end
	return false
end

-- True when a category is for this character (or for everyone).
function ns:IsMyCategory(cat)
	return self.IsFor(self.ForNames(cat), self.PlayerFullName())
end

-- Reminders and goals: only this character's side quests.
function ns:IsMine(item)
	return self.IsFor(self.ItemOwners(item), self.PlayerFullName())
end

-- Whose side quests the list shows: "me" (this character), "all", or a character's name.
function ns:CharView()
	local v = self.db.settings.charView
	if type(v) ~= "string" or v == "" then return "me" end
	return v
end

function ns:SetCharView(v)
	if type(v) == "string" and self.PlayerFullName() and nameKey(v) == nameKey(self.PlayerFullName()) then v = "me" end
	self.db.settings.charView = (v ~= nil and v ~= "") and v or "me"
	if self.ApplySettings then self:ApplySettings() elseif self.Refresh then self:Refresh() end
end

-- The character the list is shown for (nil when it shows everyone's or the name isn't known).
function ns:ViewedName()
	local v = self:CharView()
	if v == "all" then return self.PlayerFullName() end
	if v == "me" then return self.PlayerFullName() end
	return v
end

-- Shown in the list: the viewed character's and everyone's (all of them with "all").
function ns:IsShownHere(item)
	return self:CharView() == "all" or self.IsFor(self.ItemOwners(item), self:ViewedName())
end

-- Characters seen on this account (remembered at log-in) and named in [for:: ...] fields,
-- this character first, then A-Z.
function ns:KnownCharacters()
	self:RememberMe()
	local out, seen = {}, {}
	local function add(name)
		if type(name) == "string" and name ~= "" and not seen[nameKey(name)] then
			seen[nameKey(name)] = true
			out[#out + 1] = name
		end
	end
	local me = self.PlayerFullName()
	for name in pairs(self.db.characters or {}) do add(name) end
	for _, cat in ipairs(self.db.categories) do
		for _, name in ipairs(self.ForNames(cat) or {}) do add(name) end
	end
	for _, item in pairs(self.db.items) do
		if not item.deleted then
			for _, name in ipairs(self.ForNames(item.text) or {}) do add(name) end
		end
	end
	table.sort(out, function(a, b)
		if me and nameKey(a) == nameKey(me) then return true end
		if me and nameKey(b) == nameKey(me) then return false end
		return a:lower() < b:lower()
	end)
	return out
end

-- Remembers this character for the pickers (account-wide, so alts show up as you log in).
function ns:RememberMe()
	local me = self.PlayerFullName()
	if not me or not me:find(" ", 1, true) then return end -- only full names
	self.db.characters = self.db.characters or {}
	for name in pairs(self.db.characters) do
		if nameKey(name) == nameKey(me) then return end
	end
	self.db.characters[me] = true
end

-- Ties a side quest to characters (nil or {} = everyone). Edits its text's field.
function ns:SetItemOwners(id, names)
	local item = self.db.items[id]
	if not item then return end
	local text = self.WithFor(item.text, names)
	if text == "" then return end
	item.text = text
	item.updated = now()
	self:Changed()
	return item
end

-- Ties a whole category to characters by renaming it (its side quests move with it).
-- Returns the new name.
function ns:SetCategoryOwners(cat, names)
	local new = self.WithFor(cat, names)
	if new == "" then new = self.DEFAULT_CATEGORY end
	if new == cat then return cat end
	local existing
	for i, c in ipairs(self.db.categories) do
		if c:lower() == new:lower() and c ~= cat then existing = c end
	end
	local t = now()
	for _, item in pairs(self.db.items) do
		if item.category == cat then
			item.category = existing or new
			item.updated = t
		end
	end
	for i, c in ipairs(self.db.categories) do
		if c == cat then
			if existing then table.remove(self.db.categories, i) else self.db.categories[i] = new end
			break
		end
	end
	local s = self.db.settings
	if s.collapsed[cat] then s.collapsed[existing or new], s.collapsed[cat] = true, nil end
	if s.lastCategory == cat then s.lastCategory = existing or new end
	self:Changed()
	return existing or new
end

---------------------------------------------------------------------------
-- Filtering / view model
---------------------------------------------------------------------------
local function matches(item, terms)
	for _, term in ipairs(terms) do
		if term:sub(1, 1) == "#" then
			local want, found = term:sub(2), false
			for _, tag in ipairs(item.tags or {}) do
				if tag:lower():find(want, 1, true) == 1 then found = true break end
			end
			if not found then return false end
		else
			local hay = (item.text .. " " .. item.category .. " " .. (item.zone or "")):lower()
			if not hay:find(term, 1, true) then return false end
		end
	end
	return true
end

-- Returns a flat list of rows: { header = category, count, total } and { item = item }.
-- view: "open", "all" or "done" (true/false for all/open still work).
function ns:BuildRows(filter, view)
	if view == true then view = "all" elseif view == false or view == nil then view = "open" end
	local terms = {}
	for term in (filter or ""):lower():gmatch("%S+") do
		terms[#terms + 1] = term
	end

	local byCat = {}
	local viewed = self:ViewedName()
	for _, id in ipairs(self.db.order) do
		local item = self.db.items[id]
		if item and not item.deleted and matches(item, terms) and self:IsShownHere(item) then
			local list = byCat[item.category]
			if not list then
				list = { open = 0, total = 0 }
				byCat[item.category] = list
			end
			list.total = list.total + 1
			if not item.done then list.open = list.open + 1 end
			if self.IsFor(self.ItemOwners(item), viewed) then list.forViewed = true end
			if view == "all" or (view == "done") == (item.done and true or false) then
				list[#list + 1] = item
			end
		end
	end

	local rows = {}
	for _, cat in ipairs(self.db.categories) do
		local list = byCat[cat]
		if list and (view ~= "done" or #list > 0) then
			-- other: another character's (grey, with their names), when "all" is shown
			rows[#rows + 1] = { header = cat, open = list.open, total = list.total, other = not list.forViewed or nil }
			if not self.db.settings.collapsed[cat] then
				-- open items first, completed at the bottom
				for pass = 1, 2 do
					for _, item in ipairs(list) do
						if (pass == 1) ~= (item.done and true or false) then
							rows[#rows + 1] = { item = item, other = not self.IsFor(self.ItemOwners(item), viewed) or nil }
						end
					end
				end
			end
		end
	end
	return rows
end

---------------------------------------------------------------------------
-- Inbox merge (companion app → game). Last write wins per item.
---------------------------------------------------------------------------
local MAX_TEXT, MAX_CATEGORY = 500, 120 -- (room for a "[for:: ...]" list in a category)

local function validId(id)
	return type(id) == "string" and #id >= 1 and #id <= 64 and not id:find("[^%w%-]")
end

-- A number within [lo, hi], or nil (also rejects NaN).
local function coord(v, lo, hi)
	v = tonumber(v)
	if v and v >= lo and v <= hi then return v end
end

function ns:MergeInbox(inbox)
	if type(inbox) ~= "table" or type(inbox.items) ~= "table" then return 0 end
	local generated = tonumber(inbox.generated) or 0
	if generated <= (self.db.lastInbox or 0) then return 0 end

	if type(inbox.categories) == "table" then
		for _, cat in ipairs(inbox.categories) do
			if type(cat) == "string" and #cat <= MAX_CATEGORY then self:EnsureCategory(cat) end
		end
	end

	local n = 0
	for _, src in ipairs(inbox.items) do
		if type(src) == "table" and validId(src.id) and type(src.text) == "string" and src.text ~= "" then
			local cur = self.db.items[src.id]
			if not cur or (tonumber(src.updated) or 0) > (cur.updated or 0) then
				local tags = {}
				if type(src.tags) == "table" then
					for _, t in ipairs(src.tags) do
						if type(t) == "string" and t ~= "" and #tags < 20 then tags[#tags + 1] = t:sub(1, 40) end
					end
				end
				local item = {
					id = src.id,
					text = src.text:sub(1, MAX_TEXT),
					tags = tags,
					category = self:EnsureCategory(type(src.category) == "string" and src.category:sub(1, MAX_CATEGORY) or nil),
					done = src.done == true,
					deleted = src.deleted == true or nil,
					zone = type(src.zone) == "string" and src.zone ~= "" and src.zone:sub(1, 80) or nil,
					mapID = coord(src.mapID, 1, 1e6),
					x = coord(src.x, 0, 100),
					y = coord(src.y, 0, 100),
					track = self.CleanTrack(src.track),
					created = tonumber(src.created) or (cur and cur.created) or now(),
					updated = tonumber(src.updated) or now(),
				}
				if item.zone and not item.mapID and self.ResolveMapID then
					item.mapID = self.ResolveMapID(item.zone)
				end
				if not cur then table.insert(self.db.order, item.id) end
				self.db.items[item.id] = item
				n = n + 1
			end
		end
	end
	self.db.lastInbox = generated
	return n
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
function ns:InitDB(saved)
	local db = type(saved) == "table" and saved or {}
	db.version = db.version or 1
	db.items = db.items or {}
	db.order = db.order or {}
	db.categories = db.categories or {}
	db.settings = db.settings or {}
	if type(db.settings.reminderSound) ~= "string" then db.settings.reminderSound = nil end -- was on/off
	local fresh = db.settings.theme == nil
	copyDefaults(db.settings, self.DEFAULT_SETTINGS)
	-- 0.5.0: the Spicy look is the new default; players still on the old default get it once
	if not db.settings.spicyShown then
		db.settings.spicyShown = true
		if not fresh and db.settings.theme == "classic" then db.settings.theme = "spicy" end
	end
	local v = db.settings.view
	if v ~= "open" and v ~= "all" and v ~= "done" then
		db.settings.view = db.settings.showDone == false and "open" or "all"
	end
	if db.settings.minStyle ~= "overlay" then db.settings.minStyle = "chilli" end
	self.db = db
	self:EnsureCategory(self.DEFAULT_CATEGORY)
	return db
end

-- UI hooks this to redraw.
function ns:Changed()
	-- a goal that's already reached (just added, or edited) ticks itself off
	if self.CheckGoals and not self.checkingGoals then
		self.checkingGoals = true
		local ok, n = pcall(self.CheckGoals, self)
		self.checkingGoals = false
		if ok and n and n > 0 then return end -- (ticking it off refreshed already)
	end
	if self.Refresh then self:Refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		SpicySideQuestsDB = ns:InitDB(SpicySideQuestsDB)
		ns:PurgeTombstones()
	elseif event == "PLAYER_LOGIN" then
		-- Map data is ready by now, so zone names can be resolved.
		local merged = ns:MergeInbox(SpicySideQuests_Inbox)
		if merged > 0 then ns.Print(merged .. " item(s) synced from markdown.") end
		ns:RememberMe()
		if ns.CreateUI then ns:CreateUI() end
	end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local HELP = {
	"/spicy or /ssq - show/hide the window",
	"/ssq add <text> [#tag] [@here | @Zone x, y] - add a side quest to your last category",
	"/ssq config - settings",
	"/ssq others - show every character's side quests, or just this one's ([for:: Name])",
	"/ssq as <Name Surname> - show another character's list (/ssq as me to go back)",
	"/ssq me - the name this character matches in [for:: ...]",
	"/ssq reset - reset window position",
}

SLASH_SPICYSIDEQUESTS1 = "/spicy"
SLASH_SPICYSIDEQUESTS2 = "/ssq"
SlashCmdList.SPICYSIDEQUESTS = function(msg)
	msg = trim(msg or "")
	local cmd, rest = msg:match("^(%S+)%s*(.*)$")
	cmd = cmd and cmd:lower() or ""
	if cmd == "" then
		ns:ToggleUI()
	elseif cmd == "add" then
		local item = ns:AddItem(rest, ns.db.settings.lastCategory)
		if item then
			ns.Print("New side quest in " .. ns.Escape(ns.CategoryLabel(item.category)) .. ": " .. ns.Escape(ns.StripFor(item.text)))
		end
	elseif cmd == "others" or cmd == "alts" or cmd == "all" then
		local all = ns:CharView() ~= "all"
		ns:SetCharView(all and "all" or "me")
		ns.Print(all and "Showing every character's side quests."
			or "Showing this character's side quests.")
	elseif cmd == "as" or cmd == "view" then
		if rest == "" or rest:lower() == "me" then
			ns:SetCharView("me")
			ns.Print("Showing this character's side quests.")
		else
			ns:SetCharView(rest)
			ns.Print("Showing the side quests for |cffffd100" .. ns.Escape(rest) .. "|r (/ssq as me to go back).")
		end
	elseif cmd == "me" then
		local name = ns.PlayerFullName()
		ns.Print(name and ("This character is |cffffd100" .. ns.Escape(name) .. "|r: write [for:: " .. ns.Escape(name) .. "] in a heading or side quest to keep it to this character.")
			or "Your character's name isn't known yet; try again in a moment.")
	elseif cmd == "config" or cmd == "settings" or cmd == "options" then
		ns:ToggleSettings()
	elseif cmd == "reset" then
		ns:ResetPosition()
	else
		for _, line in ipairs(HELP) do ns.Print(line) end
	end
end

function SpicySideQuests_OnCompartmentClick()
	ns:ToggleUI()
end
