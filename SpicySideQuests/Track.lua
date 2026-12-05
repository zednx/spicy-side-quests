-- Tracked goals: a side quest can track an item in your bags ("item <id> <count>") or your
-- gold ("gold <amount>"). The game works out the progress and ticks the side quest off when
-- it's reached. In the markdown file: [item:: 14047 x150] and [gold:: 500].
local _, ns = ...

-- Item quality colours (Blizzard's), by quality.
ns.QUALITY_COLORS = {
	[0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd",
	[4] = "a335ee", [5] = "ff8000", [6] = "e6cc80", [7] = "00ccff", [8] = "00ccff",
}
ns.GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"

-- A goal in its canonical form, or nil. The same rule as the companion (cleanTrack).
function ns.CleanTrack(v)
	if type(v) ~= "string" then return nil end
	local g = v:match("^gold (%d+)$")
	if g and #g <= 7 and tonumber(g) > 0 then return "gold " .. tonumber(g) end
	local id, n = v:match("^item (%d+) (%d+)$")
	if id and #id <= 9 and #n <= 7 and tonumber(id) > 0 and tonumber(n) > 0 then
		return "item " .. tonumber(id) .. " " .. tonumber(n)
	end
end

-- Takes item links out of typed text: the first link becomes the goal (with "x150" or
-- "150x" as its count) and every link is replaced by the item's name. oldTrack: the side
-- quest's goal when editing (kept, and its count can be changed with "x200").
-- Returns the plain text and the goal (or nil).
function ns.ExtractGoal(input, oldTrack)
	input = input or ""
	local itemID
	local function name(id, label)
		itemID = itemID or tonumber(id)
		return label
	end
	-- |cnIQ4:|Hitem:12590::...|h[Felstriker]|h|r, |cffa335ee|Hitem:...|h[...]|h|r, or bare |Hitem:...|h[...]|h
	input = input:gsub("|c[^|]*|Hitem:(%d+)[^|]*|h%[(.-)%]|h|r", name)
	input = input:gsub("|Hitem:(%d+)[^|]*|h%[(.-)%]|h", name)
	-- other links (spells, quests...) keep just their name; other text is left as typed
	input = input:gsub("|c[^|]*|H[^|]*|h%[(.-)%]|h|r", "%1"):gsub("|H[^|]*|h%[(.-)%]|h", "%1")

	local track = itemID and ("item " .. itemID .. " 1") or ns.CleanTrack(oldTrack)
	if track and track:find("^item") then
		local count
		input = input:gsub("%f[%w]x(%d+)%f[%W]", function(n) count = count or tonumber(n) return "" end)
		input = input:gsub("%f[%w](%d+)x%f[%W]", function(n) count = count or tonumber(n) return "" end)
		if count and count > 0 then
			track = "item " .. track:match("^item (%d+)") .. " " .. math.min(count, 9999999)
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

local function itemCount(id)
	local count = (C_Item and C_Item.GetItemCount) or GetItemCount
	return count and (count(id, true) or 0) or 0 -- bags and bank
end

-- A side quest's goal: { kind, need, have, name, quality, icon } or nil.
function ns:Goal(item)
	local track = item and ns.CleanTrack(item.track)
	if not track then return nil end
	local gold = track:match("^gold (%d+)$")
	if gold then
		local money = GetMoney and GetMoney() or 0
		return { kind = "gold", need = tonumber(gold), have = math.floor(money / 10000), icon = ns.GOLD_ICON }
	end
	local id, need = track:match("^item (%d+) (%d+)$")
	id, need = tonumber(id), tonumber(need)
	local name, quality, icon = itemInfo(id)
	return { kind = "item", id = id, need = need, have = itemCount(id), name = name, quality = quality, icon = icon }
end

-- "|cffa335eeFelstriker|r": an item's name in its quality colour (nil when unknown).
function ns.QualityName(goal)
	if not (goal and goal.name) then return nil end
	return "|cff" .. (ns.QUALITY_COLORS[goal.quality or 1] or "ffffff") .. ns.Escape(goal.name) .. "|r"
end

-- "28 / 150" or "226 / 500 g"
function ns.GoalText(goal)
	local have = math.min(goal.have, goal.need)
	return have .. " / " .. goal.need .. (goal.kind == "gold" and " g" or "")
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
		if item and not item.deleted and not item.done and item.track then
			local goal = self:Goal(item)
			if goal then
				if goal.have < goal.need then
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
		self.Print("Side quest complete: " .. ns.Escape(item.text))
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
local pending = false
events:SetScript("OnEvent", function(_, event)
	if not ns.db then return end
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
