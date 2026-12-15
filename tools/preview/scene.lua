-- tools/preview/scene.lua: loads the addon in a fake WoW (fakewow.lua) with sample side quests,
-- opens one screen, and writes everything drawn to a JSON scene for tools/preview/render.js.
--   lua5.1 tools/preview/scene.lua <screen> <out.json> [tall] [clicks]
-- Screens: main, typing (the input with text in it), categories (the category list open),
-- chilli and overlay (minimised), settings, alts/altsme/altmenu/altheader/altview/altchip (side quests for one character). Add ":classic" or ":modern" for another theme
-- (e.g. main:classic). clicks: object ids to click after the screen opens ("12,340").
local screen, out, tall, clicks = arg[1] or "main", arg[2] or "scene.json", arg[3] == "tall", arg[4] or ""

PREVIEW = {} -- (the fake measures text and sizes from anchors)
local W, H = 1366, tall and 1400 or 768

-- JSON ---------------------------------------------------------------------------------------
local function encode(v, ids)
	local t = type(v)
	if t == "nil" then return "null" end
	if t == "boolean" then return v and "true" or "false" end
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "0" end
		return string.format("%.4f", v):gsub("%.?0+$", "")
	end
	if t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" end
			return string.format("\\u%04x", c:byte())
		end) .. '"'
	end
	if t == "table" then
		if ids and ids[v] then return tostring(ids[v]) end -- (an object: its id)
		if #v > 0 or next(v) == nil then
			local parts = {}
			for i = 1, #v do parts[i] = encode(v[i], ids) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local parts = {}
		for k, val in pairs(v) do parts[#parts + 1] = encode(tostring(k)) .. ":" .. encode(val, ids) end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "null"
end

local KEYS = { "__name", "__w", "__h", "__wset", "__hset", "__scale", "__alpha", "__hid", "__layer", "__sub", "__level",
	"__strata", "__color", "__tex", "__vc", "__grad", "__blend", "__bdc", "__bdb", "__text", "__font", "__fontSize",
	"__flags", "__template", "__tc", "__so", "__jh", "__jv", "__ww", "__round", "__clip", "__vscroll", "__isRoot",
	"__disabled", "__gname", "__nomouse", "__rot", "__desat" }

local function dump(path)
	-- text drawn with a font object (SetFontObject): take the object's font, size and colour
	for _, o in ipairs(OBJECTS) do
		local fo = rawget(o, "__font")
		if type(fo) == "table" then
			o.__font, o.__fontSize, o.__flags = rawget(fo, "__font"), rawget(o, "__fontSize") or rawget(fo, "__fontSize"), rawget(fo, "__flags")
			if not rawget(o, "__tc") then o.__tc = rawget(fo, "__tc") end
		end
	end
	for _, o in ipairs(OBJECTS) do
		-- edit boxes with a font object we don't know (ChatFontNormal): WoW's chat font
		if rawget(o, "__name") == "EditBox" and not rawget(o, "__font") then o.__font, o.__fontSize = "Fonts\\FRIZQT__.TTF", 13 end
		-- buttons made from UIPanelButtonTemplate: their label, in its colour
		local fs = rawget(o, "__GetFontString")
		if rawget(o, "__text") and rawget(o, "__name") == "Button" and not rawget(o, "__font") then
			o.__font, o.__fontSize, o.__tc = "Fonts\\FRIZQT__.TTF", 12, fs and rawget(fs, "__tc") or { 1, 0.82, 0, 1 }
		end
	end
	local ids = {}
	for _, o in ipairs(OBJECTS) do ids[o] = o.__id end
	local list = {}
	for _, o in ipairs(OBJECTS) do
		local e = { id = o.__id, parent = o.__parent and ids[o.__parent] or nil, scrollParent = o.__scrollParent and ids[o.__scrollParent] }
		for _, k in ipairs(KEYS) do
			local v = rawget(o, k)
			if v ~= nil then e[k:sub(3)] = v end
		end
		if o.__backdrop then e.backdrop = { edgeSize = o.__backdrop.edgeSize or 0 } end
		if o.__scripts and o.__scripts.OnClick then e.click = true end
		local points = {}
		for _, p in ipairs(o.__points or {}) do
			local rel = p.rel
			if type(rel) == "string" then rel = rawget(_G, rel) end
			points[#points + 1] = { point = p.point, rel = rel and ids[rel] or nil, relPoint = p.relPoint, x = p.x, y = p.y }
		end
		if #points > 0 then e.points = points end
		list[#list + 1] = e
	end
	local fh = assert(io.open(path, "w"))
	fh:write(encode({ width = W, height = H, screen = screen, objects = list }))
	fh:close()
end

-- Load the addon -------------------------------------------------------------------------------
local here = debug.getinfo(1, "S").source:match("^@(.*)/tools/preview/scene%.lua$") or "."
local fake = dofile(here .. "/tools/preview/fakewow.lua")
local root = here .. "/SpicySideQuests"
UIParent.__w, UIParent.__h = W, H
local ns = {}
for line in io.lines(root .. "/SpicySideQuests.toc") do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then assert(loadfile(root .. "/" .. line))("SpicySideQuests", ns) end
end

local name, theme = screen:match("^([%w]+):?(%w*)$")
-- items and gold for tracked goals (names, qualities and icons as the game would give them)
local ITEMS = {
	[12590] = { "Felstriker", 4, "Interface\\Icons\\INV_Sword_43" },
	[14047] = { "Runecloth", 1, "Interface\\Icons\\INV_Fabric_Linen_02" },
	[13512] = { "Flask of Supreme Power", 1, "Interface\\Icons\\INV_Potion_41" },
	[14513] = { "Pattern: Robe of the Archmage", 4, "Interface\\Icons\\INV_Misc_Note_01" },
	[14112] = { "Felcloth Shoulders", 3, "Interface\\Icons\\INV_Shoulder_25" },
	[13463] = { "Dreamfoil", 1, "Interface\\Icons\\INV_Misc_Herb_Dreamfoil" },
	[13465] = { "Mountain Silversage", 1, "Interface\\Icons\\INV_Misc_Herb_MountainSilverSage" },
	[13468] = { "Black Lotus", 2, "Interface\\Icons\\INV_Misc_Herb_BlackLotus" },
	[8925] = { "Crystal Vial", 1, "Interface\\Icons\\INV_Drink_06" },
}
local BAGS = { [14047] = 28, [13512] = 0, [13463] = 64, [13465] = 22, [13468] = 1, [8925] = 0 }
C_Reputation = {
	GetFactionDataByID = function(id)
		if id == 72 then return { name = "Stormwind", reaction = 6, currentStanding = 17220, currentReactionThreshold = 9000, nextReactionThreshold = 21000 } end
		if id == 730 then return { name = "Stormpike Guard", reaction = 6, currentStanding = 12000, currentReactionThreshold = 9000, nextReactionThreshold = 21000 } end
	end,
	GetNumFactions = function() return 4 end,
	GetFactionDataByIndex = function(i)
		return ({ { name = "Alliance", isHeader = true }, { name = "Stormwind", factionID = 72, reaction = 6 },
			{ name = "Ironforge", factionID = 47, reaction = 5 }, { name = "Stormpike Guard", factionID = 730, reaction = 6 } })[i]
	end,
}
C_CurrencyInfo = {
	GetCurrencyInfo = function() end,
	GetCurrencyListSize = function() return 0 end,
}
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i)
	if i == 1 then return "Alchemy", "Interface\\Icons\\Trade_Alchemy", 300, 300, 0, 0, 171 end
	return "Herbalism", "Interface\\Icons\\INV_Misc_Herb_07", 300, 300, 0, 0, 182
end
function UnitGUID() return "Player-1-0001" end
C_Item = {
	GetItemInfo = function(id)
		local i = ITEMS[id]
		if i then return i[1], nil, i[2], nil, nil, nil, nil, nil, nil, i[3] end
	end,
	GetItemCount = function(id) return BAGS[id] or 0 end,
	GetItemIconByID = function(id) return ITEMS[id] and ITEMS[id][3] end,
}
function GetMoney() return 226 * 10000 + 41 * 100 end
-- sample side quests
SpicySideQuestsDB = {
	categories = { "Gold & Gear", "Professions", "Reputation" },
	settings = { theme = theme ~= "" and theme or "spicy", spicyShown = true, view = "all",
		width = 360, height = 620, point = { "TOPLEFT", "TOPLEFT", 420, -120 },
		lastCategory = "Professions", minimized = name == "chilli" or name == "overlay",
		minStyle = name == "overlay" and "overlay" or "chilli" },
	items = {}, order = {},
	-- recipes read from the profession window
	recipes = {
		[17637] = { n = "Flask of Supreme Power", i = "Interface\\Icons\\INV_Potion_41", p = "Alchemy", o = 13512,
			m = { { 13463, 30 }, { 13465, 10 }, { 13468, 1 }, { 8925, 1 } } },
		[17635] = { n = "Flask of the Titans", i = "Interface\\Icons\\INV_Potion_62", p = "Alchemy", o = 13510, m = {} },
		[17636] = { n = "Flask of Distilled Wisdom", i = "Interface\\Icons\\INV_Potion_97", p = "Alchemy", o = 13511, m = {} },
		[17638] = { n = "Flask of Chromatic Resistance", i = "Interface\\Icons\\INV_Potion_48", p = "Alchemy", o = 13513, m = {} },
	},
	known = { ["Player-1-0001"] = { [17637] = true, [17635] = true, [17636] = true, [17638] = true } },
}
local n = 0
local function add(text, cat, extra)
	n = n + 1
	local id = string.format("pv%04d", n)
	local item = { id = id, text = text, category = cat, tags = {}, done = false, created = 1, updated = 1 }
	for k, v in pairs(extra or {}) do item[k] = v end
	SpicySideQuestsDB.items[id] = item
	table.insert(SpicySideQuestsDB.order, id)
end
add("Save for the epic mount", "Gold & Gear", { tags = { "gold" }, track = "gold 500" })
add("Felstriker from Baron Rivendare", "Gold & Gear", { tags = { "strat" }, zone = "Stratholme", track = "item 12590 1" })
add("Felcloth Shoulders", "Gold & Gear", { zone = "Scholomance", track = "item 14112 1", done = true })
add("Craft 2x Flask of Supreme Power", "Professions", { track = "craft 17637 2" })
add("Herbalism to 300", "Professions", { done = true, track = "skill 182 300" })
add("Farm Runecloth", "Professions", { tags = { "farming" }, zone = "Eastern Plaguelands", track = "item 14047 150" })
add("Stormwind to Revered", "Reputation", { track = "rep 72 7" })
add("Turn in Argent Dawn coins", "Reputation", { zone = "Light's Hope Chapel", x = 81.4, y = 59.7 })
local ALTS = { alts = "all", altsme = "me", altmenu = "all", altview = "me", altchip = "me", altheader = "all" }
if ALTS[name] then
	-- side quests for one character: the fake player is "Spicy Kaelia"; "Spicy Doran" is an alt
	UnitNameUnmodified = function() return "Spicy", "Kaelia" end
	SpicySideQuestsDB.characters = { ["Spicy Kaelia"] = true, ["Spicy Doran"] = true, ["Spicy Vessa"] = true }
	SpicySideQuestsDB.settings.charView = ALTS[name]
	SpicySideQuestsDB.settings.collapsed = { ["Gold & Gear"] = true, Professions = true, Reputation = true }
	local KAELIA, DORAN = "Sleeping Bag Quest [for:: Spicy Kaelia]", "Sleeping Bag Quest [for:: Spicy Doran]"
	table.insert(SpicySideQuestsDB.categories, KAELIA)
	table.insert(SpicySideQuestsDB.categories, DORAN)
	table.insert(SpicySideQuestsDB.categories, "Errands")
	add("Get the sleeping bag pattern", KAELIA, { zone = "Ashenvale" })
	add("Collect 8 Wool Cloth", KAELIA, { track = "item 2592 8" })
	add("Get the sleeping bag pattern", DORAN, { zone = "Ashenvale" })
	add("Collect 8 Wool Cloth", DORAN, { done = true })
	add("Train First Aid [for:: Spicy Doran]", "Errands", { zone = "Ironforge" })
	add("Sell the green gear", "Errands", { tags = { "gold" } })
end
for _, f in ipairs(ALLFRAMES) do
	if f.__events and f.__events.ADDON_LOADED and f.__scripts.OnEvent then f.__scripts.OnEvent(f, "ADDON_LOADED", "SpicySideQuests") end
end
for _, f in ipairs(ALLFRAMES) do
	if f.__events and f.__events.PLAYER_LOGIN and f.__scripts.OnEvent then f.__scripts.OnEvent(f, "PLAYER_LOGIN") end
end

local win = rawget(_G, "SpicySideQuestsFrame")
if name == "typing" then
	win.textBox:SetText("Get Thunderfury #legendary @Molten Core")
	ns:Refresh()
elseif name == "linking" then
	-- shift-clicked an item into the input
	win.textBox.HasFocus = function() return true end
	win.textBox.Insert = function(self, s) self:SetText(self:GetText() .. s) end
	win.textBox:SetText("Farm ")
	ns.InsertLink("|cffa335ee|Hitem:12590::::::::60:::::|h[Felstriker]|h|r")
	win.textBox:SetText(win.textBox:GetText() .. " #strat")
elseif name == "pickcraft" or name == "pickrep" then
	local chip = win.chips[name == "pickcraft" and "craft" or "rep"]
	chip.__scripts.OnClick(chip)
	if name == "pickcraft" then win.picker.amount:SetText("2"); win.picker.search:SetText("flask") end
elseif name == "gold" then
	win.chips.gold.__scripts.OnClick(win.chips.gold)
	win.textBox:SetText("Save for the mount 5000")
elseif name == "categories" then
	win.catList.Toggle()
elseif name == "settings" then
	ns:ToggleSettings()
	local panel = rawget(_G, "SpicySideQuestsSettings")
	panel:Show() -- (the fake's SetShown doesn't run OnShow)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 790, -120)
elseif name == "altmenu" or name == "altheader" then
	-- right-click a side quest (or a heading)
	for _, o in ipairs(ALLFRAMES) do
		local want = name == "altmenu" and o.item and o.item.text == "Train First Aid [for:: Spicy Doran]"
			or name == "altheader" and o.header == "Sleeping Bag Quest [for:: Spicy Doran]"
		if want and o.__scripts and o.__scripts.OnClick then o.__scripts.OnClick(o, "RightButton") break end
	end
elseif name == "altview" then
	win.viewChar.__scripts.OnClick(win.viewChar)
elseif name == "altchip" then
	win.catBox:SetText("Errands")
	win.textBox:SetText("Fish for Deviate Fish @The Barrens [for:: Spicy Doran]")
	win.forChip.__scripts.OnClick(win.forChip)
elseif name ~= "main" and name ~= "chilli" and name ~= "overlay" and not ALTS[name] then
	error("unknown screen: " .. tostring(screen))
end
for _ = 1, 3 do fake.runTimers() end
for id in clicks:gmatch("%d+") do
	local o = OBJECTS[tonumber(id)]
	if o and o.__scripts.OnClick then
		local ok, err = pcall(o.__scripts.OnClick, o, "LeftButton")
		if not ok then io.stderr:write("click " .. id .. ": " .. tostring(err) .. "\n") end
		for _ = 1, 3 do fake.runTimers() end
	end
end
dump(out)
