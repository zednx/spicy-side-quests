-- Tracked goals: a side quest can track an item in your bags ("item <id> <count>"), your gold
-- ("gold <amount>"), a reputation ("rep <factionID> <standing 1-8>"), a currency ("currency
-- <id> <amount>"), a profession's skill ("skill <skillLine> <level>") or a craft ("craft
-- <recipeID> <count>": its materials, then the crafted item). The game works out the progress
-- and ticks the side quest off when it's reached. In the markdown file: [item:: 14047 x150],
-- [gold:: 500], [rep:: 72 > Revered], [currency:: 1901 x2000], [skill:: 197 > 300], [craft:: 17637 x2].
local _, ns = ...

-- Item quality colours (Blizzard's), by quality.
ns.QUALITY_COLORS = {
	[0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd",
	[4] = "a335ee", [5] = "ff8000", [6] = "e6cc80", [7] = "00ccff", [8] = "00ccff",
}
ns.GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"
ns.REP_ICON = "Interface\\Icons\\Achievement_Reputation_01"
ns.SKILL_ICON = "Interface\\Icons\\INV_Misc_Note_04"
ns.STANDINGS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
-- Blizzard's reputation bar colours, by standing
ns.STANDING_COLORS = { "cc2222", "ff0000", "ee6622", "ffff00", "00ff00", "00ff88", "00ffcc", "00ffff" }

-- A goal in its canonical form, or nil. The same rule as the companion (cleanTrack).
function ns.CleanTrack(v)
	if type(v) ~= "string" then return nil end
	local g = v:match("^gold (%d+)$")
	if g and #g <= 7 and tonumber(g) > 0 then return "gold " .. tonumber(g) end
	local rid, st = v:match("^rep (%d+) ([1-8])$")
	if rid and #rid <= 6 and tonumber(rid) > 0 then return "rep " .. tonumber(rid) .. " " .. st end
	-- <kind> <id> <amount>: the longest id and amount each kind takes
	for _, k in ipairs({ { "item", 9, 7 }, { "currency", 7, 9 }, { "skill", 6, 4 }, { "craft", 9, 4 } }) do
		local id, n = v:match("^" .. k[1] .. " (%d+) (%d+)$")
		if id and #id <= k[2] and #n <= k[3] and tonumber(id) > 0 and tonumber(n) > 0 then
			return k[1] .. " " .. tonumber(id) .. " " .. tonumber(n)
		end
	end
end

-- The kinds whose amount "x150" sets
local COUNTED = { item = 9999999, currency = 999999999, craft = 9999 }

-- Takes item links out of typed text: the first link becomes the goal (with "x150" or
-- "150x" as its count) and every link is replaced by the item's name. oldTrack: the side
-- quest's goal when editing (kept, and its count can be changed with "x200").
-- Returns the plain text and the goal (or nil).
function ns.ExtractGoal(input, oldTrack)
	input = input or ""
	local found
	local function linked(kind)
		return function(id, label)
			found = found or (kind .. " " .. tonumber(id) .. " 1")
			return label
		end
	end
	-- |cnIQ4:|Hitem:12590::...|h[Felstriker]|h|r, |cffa335ee|Hitem:...|h[...]|h|r, or bare |Hitem:...|h[...]|h
	for _, kind in ipairs({ "item", "currency" }) do
		input = input:gsub("|c[^|]*|H" .. kind .. ":(%d+)[^|]*|h%[(.-)%]|h|r", linked(kind))
		input = input:gsub("|H" .. kind .. ":(%d+)[^|]*|h%[(.-)%]|h", linked(kind))
	end
	-- a recipe you know (shift-clicked in the profession window): a craft
	local function recipe(id, label)
		if ns:Recipe(tonumber(id)) then found = found or ("craft " .. tonumber(id) .. " 1") end
		return label
	end
	for _, kind in ipairs({ "enchant", "spell", "trade" }) do
		input = input:gsub("|c[^|]*|H" .. kind .. ":(%d+)[^|]*|h%[(.-)%]|h|r", recipe)
		input = input:gsub("|H" .. kind .. ":(%d+)[^|]*|h%[(.-)%]|h", recipe)
	end
	-- other links (spells, quests...) keep just their name; other text is left as typed
	input = input:gsub("|c[^|]*|H[^|]*|h%[(.-)%]|h|r", "%1"):gsub("|H[^|]*|h%[(.-)%]|h", "%1")

	local track = found or ns.CleanTrack(oldTrack)
	local kind, id = (track or ""):match("^(%a+) (%d+)")
	if COUNTED[kind] then
		local count
		input = input:gsub("%f[%w]x(%d+)%f[%W]", function(n) count = count or tonumber(n) return "" end)
		input = input:gsub("%f[%w](%d+)x%f[%W]", function(n) count = count or tonumber(n) return "" end)
		if count and count > 0 then
			track = kind .. " " .. id .. " " .. math.min(count, COUNTED[kind])
		end
	end
	input = input:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return input, ns.CleanTrack(track)
end

-- What the Gold chip adds: "500" -> "Get 500 gold" tracking "gold 500"; "Save for the
-- mount 5000g" -> "Save for the mount" tracking "gold 5000". nil when there's no amount.
function ns.GoldInput(input)
	input = input or ""
	local amount
	input = input:gsub("(%d[%d,]*)%s*[gG]?[oO]?[lL]?[dD]?%f[%W]", function(n)
		if not amount then
			amount = tonumber((n:gsub(",", "")))
			return ""
		end
	end, 1)
	if not amount or amount <= 0 then return nil end
	amount = math.min(amount, 9999999)
	input = input:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if input == "" then input = "Get " .. amount .. " gold" end
	return input, "gold " .. amount
end

-- WoW API wrappers (C_Item where it exists, the old globals otherwise).
local function itemInfo(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name, _, quality, _, _, _, _, _, _, icon
	if get then name, _, quality, _, _, _, _, _, _, icon = get(id) end
	if not icon then
		local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
		icon = getIcon and getIcon(id) or nil
	end
	if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
	return name, quality, icon
end

ns.ItemInfo = function(id) return itemInfo(id) end

local function itemCount(id)
	local count = (C_Item and C_Item.GetItemCount) or GetItemCount
	return count and (count(id, true) or 0) or 0 -- bags and bank
end

---------------------------------------------------------------------------
-- What the game knows: factions, currencies, professions, recipes
---------------------------------------------------------------------------
-- { name, standing (1-8), value, min, max } for a faction, or nil
function ns.FactionInfo(id)
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
		if ok and type(d) == "table" and d.name then
			return { name = d.name, standing = d.reaction, value = d.currentStanding or 0,
				min = d.currentReactionThreshold or 0, max = d.nextReactionThreshold or 0 }
		end
	end
	if GetFactionInfoByID then
		local ok, name, _, standing, barMin, barMax, barValue = pcall(GetFactionInfoByID, id)
		if ok and name then return { name = name, standing = standing, value = barValue or 0, min = barMin or 0, max = barMax or 0 } end
	end
end

-- Every faction in your reputation list: { { id, name, standing } }
function ns.Factions()
	local list = {}
	local function add(id, name, standing, header)
		if id and id > 0 and name and not header then list[#list + 1] = { id = id, name = name, standing = standing } end
	end
	if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
		for i = 1, C_Reputation.GetNumFactions() or 0 do
			local d = C_Reputation.GetFactionDataByIndex(i)
			if d then add(d.factionID, d.name, d.reaction, d.isHeader and not d.isHeaderWithRep) end
		end
	elseif GetNumFactions and GetFactionInfo then
		for i = 1, GetNumFactions() or 0 do
			local name, _, standing, _, _, _, _, _, header, _, hasRep, _, _, id = GetFactionInfo(i)
			add(id, name, standing, header and not hasRep)
		end
	end
	return list
end

-- { name, quantity, icon, quality } for a currency, or nil
function ns.CurrencyInfo(id)
	if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
		local ok, d = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
		if ok and type(d) == "table" and d.name and d.name ~= "" then
			return { name = d.name, quantity = d.quantity or 0, icon = d.iconFileID, quality = d.quality }
		end
	end
end

-- Every currency in your currency list: { { id, name, quantity, icon, quality } }
function ns.Currencies()
	local list = {}
	if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize) then return list end
	for i = 1, C_CurrencyInfo.GetCurrencyListSize() or 0 do
		local d = C_CurrencyInfo.GetCurrencyListInfo(i)
		if d and not d.isHeader then
			local id = d.currencyID
			if not id and C_CurrencyInfo.GetCurrencyListLink then
				local link = C_CurrencyInfo.GetCurrencyListLink(i)
				id = link and tonumber(link:match("currency:(%d+)"))
			end
			if id then list[#list + 1] = { id = id, name = d.name, quantity = d.quantity or 0, icon = d.iconFileID, quality = d.quality } end
		end
	end
	return list
end

-- Your professions: { { id = skillLine, name, icon, level, max } }
function ns.Professions()
	local list = {}
	if not (GetProfessions and GetProfessionInfo) then return list end
	local slots = { GetProfessions() }
	for i = 1, 5 do
		local index = slots[i]
		if index then
			local name, icon, level, max, _, _, skillLine = GetProfessionInfo(index)
			if name and skillLine then list[#list + 1] = { id = skillLine, name = name, icon = icon, level = level or 0, max = max or 0 } end
		end
	end
	return list
end

-- Recipes are learned from the profession window (the game only lists them while it's open)
-- and kept per character: ns.db.recipes[recipeID] = { n = name, i = icon, p = profession,
-- o = crafted itemID, m = { { itemID, count }, ... } }; ns.db.known[GUID][recipeID] = true.
function ns:Recipe(id)
	return id and self.db and self.db.recipes and self.db.recipes[id]
end

-- The recipes this character knows: { { id, name, icon, prof } }, by name
function ns:KnownRecipes()
	local list = {}
	local guid = UnitGUID and UnitGUID("player")
	local known = self.db and self.db.known and guid and self.db.known[guid]
	for id in pairs(known or {}) do
		local r = self:Recipe(id)
		if r then list[#list + 1] = { id = id, name = r.n, icon = r.i, prof = r.p } end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

-- A recipe's crafted item and materials, from the game: o, m (nil when it can't say)
local function schematic(id)
	if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
	local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, id, false)
	if not ok or type(sch) ~= "table" then return nil end
	local mats = {}
	for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
		local reagent = slot.reagents and slot.reagents[1]
		local basic = slot.reagentType == nil or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic)
		if reagent and reagent.itemID and basic then mats[#mats + 1] = { reagent.itemID, slot.quantityRequired or 1 } end
	end
	return sch.outputItemID, mats
end

-- Reads the open profession window's recipes into the cache
function ns:LearnRecipes()
	if not (self.db and C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return 0 end
	local guid = UnitGUID and UnitGUID("player")
	if not guid then return 0 end
	local prof
	if C_TradeSkillUI.GetBaseProfessionInfo then
		local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
		prof = ok and type(info) == "table" and info.professionName or nil
	end
	self.db.recipes = self.db.recipes or {}
	self.db.known = self.db.known or {}
	self.db.known[guid] = self.db.known[guid] or {}
	local n = 0
	for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
		local info = C_TradeSkillUI.GetRecipeInfo(id)
		if info and info.learned and info.name then
			local r = self.db.recipes[id] or {}
			r.n, r.i, r.p = info.name, info.icon, prof or r.p
			if not r.o then r.o, r.m = schematic(id) end
			self.db.recipes[id] = r
			self.db.known[guid][id] = true
			n = n + 1
		end
	end
	return n
end

local function standingName(st) return ns.STANDINGS[st] or "?" end
function ns.StandingText(st)
	return "|cff" .. (ns.STANDING_COLORS[st] or "ffffff") .. standingName(st) .. "|r"
end

local function commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
ns.Commas = commas

-- A side quest's goal, or nil: { kind, need, have, done, frac (0-1, for the bar), name,
-- quality, icon, text (the progress, e.g. "28 / 150"), and for crafts mats = { { id, name,
-- quality, icon, have, need } } }
function ns:Goal(item)
	local track = item and ns.CleanTrack(item.track)
	if not track then return nil end
	local kind, a, b = track:match("^(%a+) (%d+) ?(%d*)$")
	a, b = tonumber(a), tonumber(b)
	local g = { kind = kind }
	if kind == "gold" then
		local money = GetMoney and GetMoney() or 0
		g.need, g.have, g.icon = a, math.floor(money / 10000), ns.GOLD_ICON
		g.text = commas(math.min(g.have, g.need)) .. " / " .. commas(g.need) .. " g"
	elseif kind == "item" then
		g.id, g.need, g.have = a, b, itemCount(a)
		g.name, g.quality, g.icon = itemInfo(a)
	elseif kind == "currency" then
		local c = ns.CurrencyInfo(a)
		g.id, g.need = a, b
		g.have = c and c.quantity or 0
		if c then g.name, g.quality, g.icon = c.name, c.quality, c.icon end
	elseif kind == "skill" then
		g.id, g.need, g.have, g.icon = a, b, 0, ns.SKILL_ICON
		for _, p in ipairs(ns.Professions()) do
			if p.id == a then g.name, g.have, g.icon = p.name, p.level, p.icon or g.icon end
		end
	elseif kind == "rep" then
		local f = ns.FactionInfo(a)
		g.id, g.need, g.icon = a, b, ns.REP_ICON
		g.have = f and f.standing or 0
		if f then
			g.name = f.name
			local span = f.max - f.min
			g.frac = g.have >= g.need and 1 or (span > 0 and (f.value - f.min) / span or 0)
			g.text = g.have >= g.need and ns.StandingText(g.have)
				or (ns.StandingText(g.have) .. " " .. commas(f.value - f.min) .. " / " .. commas(span))
		else
			g.text = "-> " .. ns.StandingText(g.need)
		end
	elseif kind == "craft" then
		local r = self:Recipe(a) or {}
		if not r.o then
			local o, m = schematic(a)
			if o then r.o, r.m = o, m end
		end
		g.id, g.need, g.icon = a, b, r.i
		g.have = r.o and itemCount(r.o) or 0
		if r.o then
			local name, quality, icon = itemInfo(r.o)
			g.name, g.quality, g.icon = name or r.n, quality, icon or r.i
		else
			g.name = r.n
		end
		g.mats = {}
		local ready = 0
		for _, m in ipairs(r.m or {}) do
			local name, quality, icon = itemInfo(m[1])
			local need = m[2] * b
			local have = itemCount(m[1])
			g.mats[#g.mats + 1] = { id = m[1], name = name, quality = quality, icon = icon, have = have, need = need }
			if have >= need then ready = ready + 1 end
		end
		g.matsReady = ready
		g.text = (#g.mats > 0 and ("mats " .. ready .. "/" .. #g.mats .. " · ") or "") .. math.min(g.have, g.need) .. " / " .. g.need
		g.frac = #g.mats > 0 and (g.have >= g.need and 1 or ready / #g.mats) or nil
	else
		return nil
	end
	g.done = g.have >= g.need
	g.text = g.text or (commas(math.min(g.have, g.need)) .. " / " .. commas(g.need))
	g.frac = g.frac or math.min(1, g.need > 0 and g.have / g.need or 0)
	return g
end

-- "|cffa335eeFelstriker|r": a goal's name in its quality colour (nil when unknown)
function ns.QualityName(goal)
	if not (goal and goal.name) then return nil end
	if goal.quality == nil and goal.kind ~= "item" and goal.kind ~= "craft" then return nil end
	return "|cff" .. (ns.QUALITY_COLORS[goal.quality or 1] or "ffffff") .. ns.Escape(goal.name) .. "|r"
end

-- "28 / 150", "226 / 500 g", "Honored 8,220 / 12,000", "mats 2/4 · 0 / 2"
function ns.GoalText(goal)
	return goal.text
end

-- The text a picked goal starts with: "Craft 2x Flask of Supreme Power", "Stormwind to Revered"...
function ns.GoalTitle(track)
	local g = ns:Goal({ track = track })
	if not g then return "" end
	local name = g.name or "?"
	if g.kind == "rep" then return name .. " to " .. standingName(g.need) end
	if g.kind == "skill" then return name .. " to " .. g.need end
	if g.kind == "craft" then return "Craft " .. (g.need > 1 and (g.need .. "x ") or "") .. name end
	if g.kind == "currency" then return "Get " .. commas(g.need) .. " " .. name end
	return name
end

---------------------------------------------------------------------------
-- Ticking goals off when they're reached
---------------------------------------------------------------------------
-- A reached goal is ticked off, also one that was already reached when it was added. One
-- you untick by hand while it's still reached is left open (until you drop below it again).
local keepOpen = {}

function ns:KeepOpen(id, open)
	keepOpen[id] = open or nil
end

function ns:CheckGoals()
	if not self.db then return end
	local done = {}
	for _, id in ipairs(self.db.order) do
		local item = self.db.items[id]
		-- another character's goal is theirs: this one's bags, gold or rep don't count
		if item and not item.deleted and not item.done and item.track and self:IsMine(item) then
			local goal = self:Goal(item)
			if goal then
				if not goal.done then
					keepOpen[id] = nil
				elseif not keepOpen[id] then
					done[#done + 1] = item
				end
			end
		end
	end
	local was = self.checkingGoals
	self.checkingGoals = true -- (SetDone -> Changed mustn't check again)
	for _, item in ipairs(done) do
		self:SetDone(item.id, true)
		self.Print("Side quest complete: " .. ns.Escape(ns.StripFor(item.text)))
	end
	self.checkingGoals = was
	if #done > 0 and PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then
		PlaySound(SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01)
	elseif #done > 0 and PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then
		PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE)
	end
	return #done
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
for _, e in ipairs({ "UPDATE_FACTION", "CURRENCY_DISPLAY_UPDATE", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW",
	"TRADE_SKILL_LIST_UPDATE" }) do
	pcall(events.RegisterEvent, events, e)
end
local pending = false
events:SetScript("OnEvent", function(_, event)
	if not ns.db then return end
	if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		pcall(ns.LearnRecipes, ns)
		return
	end
	if event == "GET_ITEM_INFO_RECEIVED" then
		-- names and icons arrive a moment later: redraw once
		if not pending and C_Timer then
			pending = true
			C_Timer.After(0.2, function()
				pending = false
				if ns.Refresh then ns:Refresh() end
			end)
		end
		return
	end
	if ns:CheckGoals() == 0 and ns.Refresh then ns:Refresh() end
end)
