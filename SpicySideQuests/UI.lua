-- Main todo window, and what minimise shows (the chilli with a count, or the overlay).
local _, ns = ...

local f, list, mini, overlay
local built = false -- true once CreateUI has made every part of the window
local rows = {}
local offset = 0
local filterText = ""
local editingId
local rowFont = CreateFont("SpicySideQuestsRowFont")
local headerFont = CreateFont("SpicySideQuestsHeaderFont")
rowFont:CopyFontObject(GameFontHighlight)
headerFont:CopyFontObject(GameFontNormal)

local DONE_COLOR = "|cff808080"
local MUTED = "|cffa89c8f"
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"
local PIN = "Interface\\Icons\\INV_Misc_Map_01"
local PLACEHOLDER = "New side quest...  #tag  @place"
-- The composer's kinds of side quest (chips above the input)
local GOAL_MODES = {
	{ key = "note", label = "Note", icon = "Interface\\Icons\\INV_Misc_Note_01",
		placeholder = PLACEHOLDER },
	{ key = "gold", label = "Gold", icon = "Interface\\MoneyFrame\\UI-GoldIcon",
		placeholder = "Gold to reach, e.g. 500  (or: Save for the mount 5000)" },
	{ key = "item", label = "Item", icon = "Interface\\Icons\\INV_Misc_Bag_08",
		placeholder = "Shift-click an item, then x20 for a count" },
	-- these open a picker
	{ key = "craft", label = "Craft", icon = "Interface\\Icons\\Trade_Alchemy", picker = true,
		placeholder = "Pick a recipe you know", title = "ADD A CRAFT", amount = "Qty", search = "Search recipes" },
	{ key = "rep", label = "Reputation", icon = "Interface\\Icons\\Achievement_Reputation_01", picker = true,
		placeholder = "Pick a faction", title = "TRACK A REPUTATION", search = "Search factions" },
	{ key = "currency", label = "Currency", icon = "Interface\\Icons\\INV_Misc_Coin_17", picker = true,
		placeholder = "Pick a currency", title = "TRACK A CURRENCY", amount = "Amount", search = "Search currencies" },
	{ key = "skill", label = "Skill", icon = "Interface\\Icons\\INV_Misc_Note_04", picker = true,
		placeholder = "Pick a profession", title = "TRACK A SKILL", amount = "Level", search = "Search professions" },
}
local goalMode = "note"
local pendingTrack -- a goal picked in a picker, waiting for Add
local openPicker, layoutChips -- (made with the window)
local menu -- the right-click / character menu (made with the window)
local itemMenu, headerMenu -- (below)
local OTHER = "|cff8c8c8c" -- another character's side quests (grey)
local PERSON = "Interface\\Icons\\INV_Misc_GroupNeedMore"
-- The list ends above the composer, which grows when the chips take two lines.
local LIST_BOTTOM = 122
local listBottom = LIST_BOTTOM
-- what the Adds box's badge says, by kind
local BADGE = { gold = "tracks your gold", item = "tracks your bags", craft = "tracks your bags",
	rep = "tracks your reputation", currency = "tracks your currency", skill = "tracks your skill" }
local OVERLAY_LINES = 8 -- open side quests the overlay lists

local function S() return ns.db.settings end

local escape = ns.Escape

local function hex(c)
	return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

-- Open side quests in list order (categories in order, items in order).
local function openItems()
	local out, byCat = {}, {}
	for _, id in ipairs(ns.db.order) do
		local item = ns.db.items[id]
		if item and not item.deleted and not item.done and ns:IsShownHere(item) then
			byCat[item.category] = byCat[item.category] or {}
			table.insert(byCat[item.category], item)
		end
	end
	for _, cat in ipairs(ns.db.categories) do
		for _, item in ipairs(byCat[cat] or {}) do out[#out + 1] = item end
	end
	return out
end

local function countOpen()
	local open = 0
	for _, item in pairs(ns.db.items) do
		if not item.deleted and not item.done and ns:IsShownHere(item) then open = open + 1 end
	end
	return open
end

---------------------------------------------------------------------------
-- Small widget helpers
---------------------------------------------------------------------------
local function addPlaceholder(box, text)
	local ph = box:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	ph:SetPoint("LEFT", 2, 0)
	ph:SetPoint("RIGHT", -2, 0)
	ph:SetJustifyH("LEFT")
	ph:SetWordWrap(false)
	ph:SetText(text)
	box.placeholder = ph
	local function update()
		ph:SetShown(box:GetText() == "" and not box:HasFocus())
	end
	box:HookScript("OnEditFocusGained", update)
	box:HookScript("OnEditFocusLost", update)
	box:HookScript("OnTextChanged", update)
	box.UpdatePlaceholder = update
	update()
end

local function makeEditBox(parent, placeholder, maxLetters, height)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetHeight(height or 20)
	box:SetAutoFocus(false)
	box:SetMaxLetters(maxLetters or 200)
	box:SetFontObject(ChatFontNormal)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	addPlaceholder(box, placeholder)
	ns.StyleEditBox(box)
	return box
end

local function makeIconButton(parent, texture, size, tooltip, boxed)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.iconSize = size
	b:SetNormalTexture(texture)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	if tooltip then
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tooltip)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
	end
	ns.StyleIcon(b, boxed)
	return b
end

local function makeButton(parent, label, width, height, primary)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, height)
	b:SetText(label)
	ns.StyleButton(b, primary)
	return b
end

-- The text a row shows for a side quest (also the overlay and the "Adds:" line).
local function itemText(text, tags, zone, coords, done)
	local t = ns:Theme()
	local out = escape(text)
	if tags and #tags > 0 then
		out = out .. " " .. (done and "" or t.tag) .. "#" .. escape(table.concat(tags, " #")) .. (done and "" or "|r")
	end
	if zone and not done then
		out = out .. " " .. t.loc .. t.locPrefix .. escape(zone) .. "|r"
	elseif coords and not done and t.locPrefix ~= "" then
		out = out .. " " .. t.loc .. "@" .. coords .. "|r"
	end
	return out
end

-- Escaped text with a tracked item's name in its quality colour (the whole text when the
-- name isn't in it).
local function goalText(text, goal)
	local esc = escape(text)
	if goal.kind == "rep" then
		-- "Stormwind to Revered": the standing in its colour
		local st = ns.STANDINGS[goal.need]
		local at = st and esc:find(st, 1, true)
		if at then return esc:sub(1, at - 1) .. ns.StandingText(goal.need) .. esc:sub(at + #st) end
		return esc
	end
	local coloured = ns.QualityName(goal)
	if not coloured then return esc end
	local name = escape(goal.name)
	local at = esc:find(name, 1, true)
	if at then return esc:sub(1, at - 1) .. coloured .. esc:sub(at + #name) end
	return esc .. " " .. coloured
end

-- What a goal adds to the "Adds:" line and the overlay: icon, name, count.
local function inlineIcon(path, size)
	return path and ("|T" .. path .. ":" .. (size or 14) .. ":" .. (size or 14) .. "|t ") or ""
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function showItemTooltip(row)
	local item = row.item
	if not item then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(escape(ns.StripFor(item.text)), 1, 1, 1, true)
	GameTooltip:AddLine(escape(ns.CategoryLabel(item.category)), 1, 0.82, 0)
	local owners = ns.ItemOwners(item)
	if owners then GameTooltip:AddLine("For " .. escape(table.concat(owners, ", ")), 0.75, 0.75, 0.75, true) end
	if item.tags and #item.tags > 0 then
		GameTooltip:AddLine(escape("#" .. table.concat(item.tags, " #")), 0.4, 0.73, 1, true)
	end
	local loc = ns.FormatLocation(item)
	if loc then GameTooltip:AddLine(escape(loc), 1, 0.82, 0) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Click: complete  |  Right-click: edit or assign", 0.6, 0.6, 0.6)
	if loc then GameTooltip:AddLine("Map icon: set waypoint", 0.6, 0.6, 0.6) end
	GameTooltip:Show()
end

local function rowLeave(row)
	if not row:IsMouseOver() then
		row.del:Hide()
		GameTooltip:Hide()
	end
end

local function createRow(i)
	local row = CreateFrame("Button", nil, list)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	ns.StyleRow(row)

	row.check = CreateFrame("CheckButton", nil, row)
	row.check:SetPoint("LEFT", 0, 0)
	ns.StyleCheck(row.check)
	row.check:SetScript("OnClick", function(self)
		if row.item then
			ns:KeepOpen(row.item.id, not self:GetChecked())
			ns:SetDone(row.item.id, self:GetChecked())
		end
	end)

	row.del = makeIconButton(row, "Interface\\Buttons\\UI-StopButton", 14)
	row.del:SetPoint("RIGHT", -2, 0)
	row.del:Hide()
	row.del:SetScript("OnClick", function()
		if row.item then ns:DeleteItem(row.item.id) end
	end)
	row.del:SetScript("OnLeave", function() rowLeave(row) end)

	row.loc = makeIconButton(row, PIN, 14)
	row.loc:SetPoint("RIGHT", row.del, "LEFT", -2, 0)
	row.loc:SetScript("OnClick", function()
		if row.item then ns:SetWaypoint(row.item) end
	end)
	row.loc:SetScript("OnEnter", function() showItemTooltip(row) end)
	row.loc:SetScript("OnLeave", function() rowLeave(row) end)

	row.label = row:CreateFontString(nil, "ARTWORK")
	row.label:SetFontObject(rowFont)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)

	-- headers: an arrow, the name, the count on the right
	row.arrow = row:CreateTexture(nil, "ARTWORK")
	row.arrow:SetTexture(ARROW)
	row.arrow:SetSize(10, 10)
	row.count = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	row.count:SetPoint("RIGHT", -4, 0)
	-- completed side quests are struck through
	row.strike = row:CreateTexture(nil, "OVERLAY")
	row.strike:SetHeight(1)
	-- goals: the item's (or gold) icon, "28 / 150" on the right and a thin bar underneath
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.progress = row:CreateFontString(nil, "ARTWORK")
	row.progress:SetFontObject(rowFont)
	row.progress:SetJustifyH("RIGHT")
	row.barBg = row:CreateTexture(nil, "BORDER")
	row.barBg:SetHeight(2)
	row.bar = row:CreateTexture(nil, "ARTWORK")
	row.bar:SetHeight(2)
	row.mats = {} -- a craft's materials, one line each (made as needed)

	row:SetScript("OnClick", function(self, button)
		if self.header then
			if button == "RightButton" then
				if menu then menu:OpenAtCursor(self, headerMenu(self.header)) end
			else
				local c = S().collapsed
				c[self.header] = not c[self.header] or nil
				ns:Refresh()
			end
		elseif self.item then
			if button == "RightButton" then
				if menu then menu:OpenAtCursor(self, itemMenu(self.item)) else ns:BeginEdit(self.item) end
			else
				ns:KeepOpen(self.item.id, self.item.done)
				ns:SetDone(self.item.id, not self.item.done)
			end
		end
	end)
	row:SetScript("OnEnter", function(self)
		if self.item then
			self.del:Show()
			showItemTooltip(self)
		elseif self.header then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(escape(ns.CategoryLabel(self.header)), 1, 0.82, 0)
			local owners = ns.ForNames(self.header)
			if owners then GameTooltip:AddLine("For " .. escape(table.concat(owners, ", ")), 0.75, 0.75, 0.75, true) end
			GameTooltip:AddLine("Click: collapse/expand  |  Right-click: add here or assign", 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", rowLeave)

	rows[i] = row
	return row
end

-- Lays out one row and returns its height. Items wrap onto extra lines when the
-- "wrap" setting is on (checkbox and icons stay on the first line).
local function layoutRow(row, data, rowH, width)
	local t = ns:Theme()
	row.item, row.header = data.item, data.header
	row.label:ClearAllPoints()
	row.strike:Hide()
	row.icon:Hide()
	row.progress:Hide()
	row.barBg:Hide()
	row.bar:Hide()
	for _, m in ipairs(row.mats) do m:Hide() end

	if data.header then
		row:SetHeight(rowH)
		row.check:Hide()
		row.loc:Hide()
		row.del:Hide()
		local collapsed = S().collapsed[data.header]
		row.arrow:ClearAllPoints()
		row.arrow:SetPoint("LEFT", 2, 0)
		row.arrow:SetRotation(collapsed and 0 or -math.pi / 2) -- right when collapsed, down when open
		row.arrow:SetVertexColor(t.header[1], t.header[2], t.header[3], 1)
		row.arrow:Show()
		row.label:SetFontObject(headerFont)
		row.label:SetWordWrap(false)
		row.label:SetWidth(0)
		row.label:SetPoint("LEFT", row.arrow, "RIGHT", 4, 0)
		row.label:SetPoint("RIGHT", row.count, "LEFT", -4, 0)
		local name = escape(ns.CategoryLabel(data.header)) -- (without its "[for:: ...]")
		if t.upper then name = name:upper() end
		local owners = ns.ForNames(data.header)
		if data.other then -- another character's (shown on request): grey, with who it's for
			name = OTHER .. name .. (owners and (" (" .. escape(table.concat(owners, ", ")) .. ")") or "") .. "|r"
		elseif owners and ns:CharView() ~= "me" then
			name = name .. " " .. OTHER .. "(" .. escape(table.concat(owners, ", ")) .. ")|r"
		end
		row.label:SetText(name)
		row.count:SetText(t.count .. data.open .. "/" .. data.total .. "|r")
		row.count:Show()
		return rowH
	end

	row.arrow:Hide()
	row.count:Hide()
	local s = S()
	local item = data.item
	local box = rowH - 2
	row.check:ClearAllPoints()
	row.check:SetPoint("TOPLEFT", 0, -1)
	row.check:SetSize(box, box)
	row.check:SetChecked(item.done)
	row.check:Show()

	local iconY = -math.floor((rowH - 14) / 2)
	row.del:ClearAllPoints()
	row.del:SetPoint("TOPRIGHT", -2, iconY)
	local hasLoc = (item.zone or item.x) and true or false
	row.loc:SetShown(hasLoc)
	row.del:SetShown(row:IsMouseOver())

	-- Label: fixed width so wrapped height can be measured; first line centred on the checkbox.
	local wrap = s.wrap ~= false
	local goal = ns:Goal(item)
	local textY = -math.max(0, math.floor((box - s.fontSize) / 2))
	local left = box + 4
	if goal then
		row.icon:SetTexture(goal.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		row.icon:SetSize(box - 2, box - 2)
		row.icon:ClearAllPoints()
		row.icon:SetPoint("TOPLEFT", row.check, "TOPRIGHT", 4, -1)
		row.icon:SetDesaturated(item.done)
		row.icon:SetAlpha(item.done and 0.6 or 1)
		row.icon:Show()
		left = left + box + 2
	end
	row.label:SetFontObject(rowFont)
	row.label:SetWordWrap(wrap)
	if row.label.SetNonSpaceWrap then row.label:SetNonSpaceWrap(wrap) end
	row.label:SetPoint("TOPLEFT", row, "TOPLEFT", left, textY - 1)
	local iconsW = hasLoc and 34 or 18
	local progressW = 0
	local counted = goal and (goal.kind ~= "item" or goal.need > 1)
	if goal then
		local c = item.done and { 0.5, 0.5, 0.5 } or t.header
		row.progress:SetText(ns.GoalText(goal))
		row.progress:SetTextColor(c[1], c[2], c[3])
		row.progress:ClearAllPoints()
		row.progress:SetPoint("TOPRIGHT", row, "TOPRIGHT", -36, textY - 1)
		row.progress:Show()
		progressW = math.ceil(row.progress:GetStringWidth() or 0) + 8
	end
	local labelW = math.max(40, width - left - (progressW > 0 and 34 or iconsW) - 6 - progressW)
	row.label:SetWidth(labelW)

	local coords = item.x and item.y and string.format("%.1f, %.1f", item.x, item.y) or nil
	local shown = ns.StripFor(item.text) -- (without its "[for:: ...]")
	local text = itemText(shown, item.tags, item.zone, coords, item.done)
	if goal and goal.name and not item.done then
		-- the item's name in its rarity colour
		text = goalText(shown, goal) .. text:sub(#escape(shown) + 1)
	end
	-- its own characters, when they differ from this view (or the list shows everyone's)
	local own = ns.ForNames(item.text)
	if own and (data.other or ns:CharView() ~= "me") then
		text = text .. " " .. OTHER .. "(" .. escape(table.concat(own, ", ")) .. ")|r"
	end
	if item.done then text = DONE_COLOR .. text .. "|r"
	elseif data.other then text = OTHER .. text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "|r" end
	row.label:SetText(text)

	local h = rowH
	local lines = 1
	if wrap then
		local textH = row.label:GetStringHeight() or 0
		h = math.max(rowH, math.ceil(textH + (rowH - s.fontSize)))
		lines = math.floor(textH / s.fontSize + 0.3)
	end
	-- a craft's materials: tick, icon, name and count, one line each
	if goal and goal.mats and #goal.mats > 0 and not item.done then
		local lineH = s.fontSize + 6
		for i, m in ipairs(goal.mats) do
			local line = row.mats[i]
			if not line then
				line = CreateFrame("Frame", nil, row)
				line.box = line:CreateTexture(nil, "BORDER")
				line.box:SetSize(10, 10)
				line.box:SetPoint("LEFT", 0, 0)
				line.tick = line:CreateTexture(nil, "ARTWORK")
				line.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
				line.tick:SetSize(14, 14)
				line.tick:SetPoint("CENTER", line.box, "CENTER", 0, 0)
				line.icon = line:CreateTexture(nil, "ARTWORK")
				line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				line.icon:SetPoint("LEFT", line.box, "RIGHT", 6, 0)
				line.name = line:CreateFontString(nil, "ARTWORK")
				line.name:SetFontObject(rowFont)
				line.name:SetJustifyH("LEFT")
				line.name:SetWordWrap(false)
				line.name:SetPoint("LEFT", line.icon, "RIGHT", 5, 0)
				line.count = line:CreateFontString(nil, "ARTWORK")
				line.count:SetFontObject(rowFont)
				line.count:SetJustifyH("RIGHT")
				line.count:SetPoint("RIGHT", 0, 0)
				line.strike = line:CreateTexture(nil, "OVERLAY")
				line.strike:SetHeight(1)
				row.mats[i] = line
			end
			local ready = m.have >= m.need
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", row, "TOPLEFT", left + 4, -(h + (i - 1) * lineH))
			line:SetPoint("TOPRIGHT", row, "TOPRIGHT", -36, -(h + (i - 1) * lineH))
			line:SetHeight(lineH)
			local b = t.fieldBorder or { 0.4, 0.4, 0.4 }
			line.box:SetColorTexture(b[1], b[2], b[3], 0.9)
			line.tick:SetShown(ready)
			line.tick:SetVertexColor(t.accent[1], t.accent[2], t.accent[3])
			line.icon:SetTexture(m.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			line.icon:SetSize(lineH - 6, lineH - 6)
			line.icon:SetDesaturated(ready)
			local name = m.name and escape(m.name) or ("item " .. m.id)
			if ready then
				line.name:SetText(DONE_COLOR .. name .. "|r")
			else
				line.name:SetText("|cff" .. (ns.QUALITY_COLORS[m.quality or 1] or "ffffff") .. name .. "|r")
			end
			line.name:SetPoint("RIGHT", line.count, "LEFT", -6, 0)
			line.count:SetText(math.min(m.have, m.need) .. " / " .. m.need)
			local c = ready and { 0.5, 0.5, 0.5 } or t.header
			line.count:SetTextColor(c[1], c[2], c[3])
			line.strike:SetShown(ready)
			if ready then
				line.strike:ClearAllPoints()
				line.strike:SetPoint("LEFT", line.name, "LEFT", 0, 0)
				line.strike:SetWidth(math.max(1, math.min(line.name:GetStringWidth() or 0, 200)))
				line.strike:SetColorTexture(0.5, 0.5, 0.5, 0.9)
			end
			line:Show()
		end
		h = h + #goal.mats * lineH + 2
	end
	-- the progress bar (open goals)
	if counted and not item.done then
		h = h + 4
		local barW = math.max(10, width - left - 22)
		row.barBg:ClearAllPoints()
		row.barBg:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", left, 2)
		row.barBg:SetWidth(barW)
		row.barBg:SetColorTexture(1, 1, 1, 0.08)
		row.barBg:Show()
		local frac = math.max(0, math.min(1, goal.frac or 0))
		if frac > 0 then
			row.bar:ClearAllPoints()
			row.bar:SetPoint("BOTTOMLEFT", row.barBg, "BOTTOMLEFT", 0, 0)
			row.bar:SetWidth(math.max(1, barW * frac))
			ns.Gradient(row.bar, t.accent, t.header)
			row.bar:Show()
		end
	end
	-- strike through a completed one-line side quest
	if item.done and lines <= 1 then
		local w = math.min(row.label:GetStringWidth() or 0, labelW)
		if w > 0 then
			row.strike:ClearAllPoints()
			row.strike:SetPoint("LEFT", row.label, "TOPLEFT", 0, -math.floor(s.fontSize / 2 + 0.5))
			row.strike:SetWidth(w)
			row.strike:SetColorTexture(0.5, 0.5, 0.5, 0.9)
			row.strike:Show()
		end
	end
	row:SetHeight(h)
	return h
end

---------------------------------------------------------------------------
-- Minimised: the chilli (with a count) or the overlay
---------------------------------------------------------------------------
local function updateMini()
	if not mini then return end
	local open = countOpen()
	mini.count:SetText(open > 99 and "99+" or tostring(open))
	mini.badge:SetShown(open > 0)
	mini.count:SetShown(open > 0)
	if not overlay:IsShown() then return end

	local items = openItems()
	local n = 0
	for i = 1, OVERLAY_LINES do
		local line = overlay.lines[i]
		local item = items[i]
		if item then
			local goal = ns:Goal(item)
			local text = itemText(ns.StripFor(item.text), item.tags, item.zone, nil, false)
			local y = -30 - (i - 1) * 18
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", 12, y)
			line:SetPoint("TOPRIGHT", -8, y)
			line.progress:Hide()
			if goal then
				local t = ns:Theme()
				-- like a quest tracker: icon, name and progress (no tags or place)
				text = inlineIcon(goal.icon, 14) .. goalText(ns.StripFor(item.text), goal)
				line.progress:SetText(ns.GoalText(goal))
				line.progress:SetTextColor(t.header[1], t.header[2], t.header[3])
				line.progress:Show()
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", 12, y)
				line:SetPoint("TOPRIGHT", -(math.ceil(line.progress:GetStringWidth() or 40) + 16), y)
			end
			line:SetText(text)
			line:Show()
			n = i
		else
			line:Hide()
			line.progress:Hide()
		end
	end
	local more = #items - OVERLAY_LINES
	local y = -30 - n * 18
	overlay.more:ClearAllPoints()
	overlay.more:SetPoint("TOPLEFT", 12, y)
	if more > 0 then
		overlay.more:SetText(MUTED .. "+" .. more .. " more|r")
	elseif #items == 0 then
		overlay.more:SetText(MUTED .. "Nothing open. Nice!|r")
	end
	overlay.more:SetShown(more > 0 or #items == 0)
	if more > 0 or #items == 0 then y = y - 16 end
	overlay:SetHeight(-y + 6)
	overlay.title:SetText("SPICY " .. hex(ns:Theme().accent) .. "SIDE QUESTS|r")
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local atEnd = true

local function updateTitle()
	local t = ns:Theme()
	f.title:ClearAllPoints()
	if t.logo then
		f.title:SetText("SPICY " .. hex(t.accent) .. "SIDE QUESTS|r")
		f.title:SetPoint("LEFT", f.icon, "RIGHT", 5, -1)
	else
		f.title:SetText("Spicy Side Quests")
		f.title:SetPoint("LEFT", f.icon, "RIGHT", 3, 0)
	end
	local open = countOpen()
	local v = ns:CharView()
	local who = v == "all" and " · everyone" or v ~= "me" and (" · " .. escape(v)) or ""
	f.openCount:SetText(t.count .. (t.logo and (open .. " open") or ("(" .. open .. ")")) .. who .. "|r")
	f.viewChar:SetAlpha(v == "me" and 0.6 or 1)
end

function ns:Refresh()
	-- Other addons (UI skins) can resize the window while it's still being built.
	if not built then return end
	updateMini()
	if not f:IsShown() then return end
	local s = S()
	local data = self:BuildRows(filterText, s.view)
	local rowH = s.fontSize + 8
	local listH, width = list:GetHeight() or 0, list:GetWidth() or 0
	offset = math.max(0, math.min(offset, #data - 1))

	-- Stack rows by their real (possibly wrapped) heights until the list is full.
	local y, shown, partial = 0, 0, false
	while data[offset + shown + 1] do
		local idx = shown + 1
		local row = rows[idx] or createRow(idx)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -y)
		local h = layoutRow(row, data[offset + idx], rowH, width)
		row:Show()
		shown = idx
		if shown > 1 and y + h > listH then
			-- the last row doesn't fit: shown cut off at the bottom (the list clips), so there's no gap
			partial = true
			break
		end
		y = y + h
	end
	for i = shown + 1, #rows do rows[i]:Hide() end
	atEnd = offset + shown >= #data and not partial

	updateTitle()

	if offset > 0 or not atEnd then
		f.scrollInfo:SetText(string.format("%d-%d / %d", offset + 1, offset + shown - (partial and 1 or 0), #data))
		f.scrollInfo:Show()
	else
		f.scrollInfo:Hide()
	end
	if #data == 0 then
		local empty = {
			open = "Nothing open.\nType below or use /ssq add",
			done = "Nothing completed yet.",
			all = "No side quests yet.\nType below or use /ssq add",
		}
		f.empty:SetText(filterText ~= "" and "Nothing matches." or empty[s.view] or empty.all)
	end
	f.empty:SetShown(#data == 0)
	local restyle = false
	for key, b in pairs(f.views) do
		local sel = key == s.view
		if b.selected ~= sel then b.selected, restyle = sel, true end
	end
	if restyle then ns:ApplyTheme() end
end

---------------------------------------------------------------------------
-- Editing
---------------------------------------------------------------------------
-- The "Adds:" line under the input: what Enter will add, parsed.
local function updatePreview()
	if not built then return end
	local t = ns:Theme()
	local raw = ns.trim(f.textBox:GetText())
	local cat = ns.trim(f.catBox:GetText())
	if cat == "" then cat = ns.DEFAULT_CATEGORY end
	if raw == "" then
		f.preview:SetText(t.count .. (editingId and "Editing: Enter saves, Esc cancels"
			or ("Enter adds it to " .. escape(ns.CategoryLabel(cat)))) .. "|r")
		return
	end
	local input, track = ns.ExtractGoal(raw, editingId and ns.db.items[editingId] and ns.db.items[editingId].track)
	if not track and pendingTrack and not editingId then track = pendingTrack end
	if not track and goalMode == "gold" and not editingId then
		local goldText, goldTrack = ns.GoldInput(input)
		if goldTrack then input, track = goldText, goldTrack end
	end
	local text, tags, loc = ns.ParseInput(input)
	local forNames = ns.ForNames(text)
	text = ns.StripFor(text)
	if text == "" then text = "..." end
	local zone = loc and (loc.zone or (loc.here and "here")) or nil
	local coords = loc and loc.x and string.format("%.1f, %.1f", loc.x, loc.y) or nil
	local body = itemText(text, tags, zone, coords, false)
	local goal = track and ns:Goal({ track = track })
	local extra = "  " .. t.count .. "in " .. escape(ns.CategoryLabel(cat)) .. "|r"
	forNames = forNames or ns.ForNames(cat)
	if forNames then extra = extra .. "  " .. t.count .. "for " .. escape(table.concat(forNames, ", ")) .. "|r" end
	local badge
	if goal then
		body = inlineIcon(goal.icon, 14) .. goalText(text, goal) .. body:sub(#escape(text) + 1)
		local k = goal.kind
		extra = (goal.need > 1 and (k == "item" or k == "currency")) and ("  " .. t.count .. "x" .. ns.Commas(goal.need) .. "|r") or ""
		local have
		if k == "rep" then have = goal.name and ("you're " .. ns.StandingText(goal.have)) or nil
		elseif k == "craft" then have = #goal.mats > 0 and ("mats " .. goal.matsReady .. "/" .. #goal.mats) or nil
		else have = "you have " .. ns.Commas(goal.have) .. (k == "gold" and " g" or "") end
		if have then extra = extra .. "  " .. t.count .. "· " .. have .. "|r" end
		badge = BADGE[k]
	elseif goalMode == "item" and not editingId then
		extra = "  " .. t.count .. "· shift-click an item to track it|r"
	elseif goalMode == "gold" and not editingId then
		extra = "  " .. t.count .. "· type an amount, e.g. 500|r"
	end
	f.previewBox:SetShown(goal ~= nil)
	if badge then
		f.badge.text:SetText(badge)
		f.badge:SetWidth(math.ceil(f.badge.text:GetStringWidth() or 80) + 12)
		local b = t.fieldBorder or { 0.3, 0.3, 0.3 }
		f.badge.edge:SetColorTexture(b[1], b[2], b[3], 1)
		local fl = t.field or { 0, 0, 0, 0.5 }
		f.badge.fill:SetColorTexture(fl[1], fl[2], fl[3], 1)
		f.preview:ClearAllPoints()
		f.preview:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
		f.preview:SetPoint("RIGHT", f.badge, "LEFT", -6, 0)
	else
		f.preview:ClearAllPoints()
		f.preview:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
		f.preview:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 12)
	end
	f.badge:SetShown(badge ~= nil)
	if goal then f.previewBox.redraw(f.previewBox) end
	f.preview:SetText(t.count .. (editingId and "Saves: " or "Adds: ") .. "|r" .. body .. extra)
end

-- Picks Note / Gold / Item above the input.
local function setGoalMode(key)
	goalMode = key
	local mode
	for _, m in ipairs(GOAL_MODES) do if m.key == key then mode = m end end
	if not (mode and mode.picker) then
		if pendingTrack then pendingTrack = nil; f.textBox:SetText("") end
		if f.picker then f.picker:Hide() end
	end
	for _, b in pairs(f.chips) do b.selected = b.key == key end
	if not editingId then
		for _, m in ipairs(GOAL_MODES) do
			if m.key == key then f.textBox.placeholder:SetText(m.placeholder) end
		end
		f.textBox:UpdatePlaceholder()
	end
	ns:ApplyTheme()
	updatePreview()
	if mode and mode.picker and openPicker then openPicker(mode) end
end

local function endEdit()
	editingId = nil
	pendingTrack = nil
	for _, m in ipairs(GOAL_MODES) do
		if m.key == goalMode then f.textBox.placeholder:SetText(m.placeholder) end
	end
	f.textBox:SetText("")
	f.textBox:UpdatePlaceholder()
	f.add:SetText("Add")
	updatePreview()
end

function ns:BeginEdit(item)
	editingId = item.id
	f.catBox:SetText(item.category)
	f.textBox:SetText(ns.FormatInput(item))
	f.textBox.placeholder:SetText("Editing...")
	f.add:SetText("Save")
	f.textBox:SetFocus()
	f.textBox:SetCursorPosition(#f.textBox:GetText())
	updatePreview()
end

local function submit()
	local text = ns.trim(f.textBox:GetText())
	if text == "" then
		if editingId then endEdit() end
		f.textBox:ClearFocus()
		return
	end
	local cat = ns:EnsureCategory(f.catBox:GetText())
	f.catBox:SetText(cat)
	S().lastCategory = cat
	if editingId then
		ns:EditItem(editingId, text, cat)
		endEdit()
		f.textBox:ClearFocus()
	else
		local track = pendingTrack
		if not track and goalMode == "gold" and not text:find("|Hitem:") then
			local goldText, goldTrack = ns.GoldInput(text)
			if goldTrack then text, track = goldText, goldTrack end
		end
		ns:AddItem(text, cat, track)
		pendingTrack = nil
		f.textBox:SetText("")
	end
	updatePreview()
end

-- Tab in the category box cycles through matching existing categories.
local function completeCategory(box)
	local typed = box.typed or box:GetText()
	box.typed = typed
	local matchesList = {}
	for _, c in ipairs(ns.db.categories) do
		if c:lower():find(typed:lower(), 1, true) == 1 then
			matchesList[#matchesList + 1] = c
		end
	end
	if #matchesList == 0 then return end
	box.tabIndex = (box.tabIndex or 0) % #matchesList + 1
	box.completing = true
	box:SetText(matchesList[box.tabIndex])
	box.completing = false
end

-- The picker for Craft, Reputation, Currency and Skill: a searchable list of what you have
-- (recipes you know, your factions, currencies, professions), opening above the composer.
local PICK_ROWS = 7
local PICK_STANDINGS = { 5, 6, 7, 8 } -- Done at: Friendly, Honored, Revered, Exalted
local function createPicker()
	local p = CreateFrame("Frame", nil, f, "BackdropTemplate")
	p:SetFrameStrata("FULLSCREEN_DIALOG")
	p:EnableMouse(true)
	p:EnableMouseWheel(true)
	ns.StylePanel(p, function() return 0.97 end, true)
	-- solid, whatever the window's opacity setting: the list mustn't show through
	p.solid = p:CreateTexture(nil, "BACKGROUND", nil, -8)
	p.solid:SetPoint("TOPLEFT", 1, -1)
	p.solid:SetPoint("BOTTOMRIGHT", -1, 1)
	ns.RegisterStyle(p.solid, function(tex, t)
		local c = t.bg or { 0.08, 0.07, 0.06 }
		tex:SetColorTexture(c[1] * 0.9, c[2] * 0.9, c[3] * 0.9, 1)
	end)
	p:Hide()
	p.offset, p.entries, p.st = 0, {}, 7

	p.title = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	p.title:SetPoint("TOPLEFT", 10, -8)
	ns.StyleTitle(p.title, 13)
	p.close = makeIconButton(p, "Interface\\Buttons\\UI-StopButton", 12, "Close", true)
	p.close:SetPoint("TOPRIGHT", -6, -6)
	p.close:SetScript("OnClick", function() p:Hide() end)

	p.amount = makeEditBox(p, "", 9, 20)
	p.amount:SetWidth(54)
	p.amount:SetNumeric(true)
	p.amount:SetPoint("RIGHT", p.close, "LEFT", -8, 0)
	p.amountLabel = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	p.amountLabel:SetPoint("RIGHT", p.amount, "LEFT", -6, 0)

	p.search = makeEditBox(p, "Search", 40, 22)
	p.search:SetPoint("TOPLEFT", 14, -32)
	p.search:SetPoint("TOPRIGHT", -10, -32)
	p.info = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	p.info:SetPoint("TOPLEFT", p.search, "BOTTOMLEFT", -4, -6)
	p.info:SetPoint("RIGHT", -10, 0)
	p.info:SetJustifyH("LEFT")

	p.rows = {}
	for i = 1, PICK_ROWS do
		local r = CreateFrame("Button", nil, p)
		r:SetHeight(22)
		r:SetPoint("TOPLEFT", p.info, "BOTTOMLEFT", 0, -4 - (i - 1) * 22)
		r:SetPoint("RIGHT", -8, 0)
		r.hl = r:CreateTexture(nil, "HIGHLIGHT")
		r.hl:SetAllPoints()
		r.hl:SetColorTexture(1, 1, 1, 0.07)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(16, 16)
		r.icon:SetPoint("LEFT", 4, 0)
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.right = r:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		r.right:SetPoint("RIGHT", -4, 0)
		r.name = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
		r.name:SetJustifyH("LEFT")
		r.name:SetWordWrap(false)
		r:SetScript("OnClick", function(self) if self.entry then p.choose(self.entry) end end)
		p.rows[i] = r
	end

	-- Reputation: "Done at" Friendly / Honored / Revered / Exalted
	p.doneAt = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	p.doneAt:SetText("Done at:")
	p.doneAt:SetPoint("TOPLEFT", p.rows[PICK_ROWS], "BOTTOMLEFT", 4, -10)
	p.standings = {}
	local prev = p.doneAt
	for _, st in ipairs(PICK_STANDINGS) do
		local b = makeButton(p, ns.STANDINGS[st], 62, 20)
		b:SetPoint("LEFT", prev, "RIGHT", prev == p.doneAt and 8 or 3, 0)
		b:SetScript("OnClick", function()
			p.st = st
			for _, o in ipairs(p.standings) do o.selected = o.st == st end
			ns:ApplyTheme()
		end)
		b.st, b.selected = st, st == p.st
		p.standings[#p.standings + 1] = b
		prev = b
	end

	local function matches(e, q)
		return q == "" or e.name:lower():find(q, 1, true) ~= nil
	end
	function p.render()
		local q = ns.trim(p.search:GetText()):lower()
		local shown = {}
		for _, e in ipairs(p.entries) do if matches(e, q) then shown[#shown + 1] = e end end
		p.offset = math.max(0, math.min(p.offset, #shown - PICK_ROWS))
		for i, r in ipairs(p.rows) do
			local e = shown[p.offset + i]
			r.entry = e
			if e then
				r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
				r.name:SetText(e.label or escape(e.name))
				r.right:SetText(e.right or "")
				r:Show()
			else
				r:Hide()
			end
		end
		local k = p.mode.key
		if k == "craft" and #p.entries == 0 then
			p.info:SetText("Open your profession window once, so I can read the recipes you know.")
		else
			local from = ({ craft = "From the recipes you know", rep = "Your factions",
				currency = "Your currencies", skill = "Your professions" })[k]
			p.info:SetText(from .. ": " .. #shown .. (#shown == 1 and " match" or " matches"))
		end
	end

	local function quality(id)
		local _, q = ns.ItemInfo(id)
		return "|cff" .. (ns.QUALITY_COLORS[q or 1] or "ffffff")
	end
	local function load(key)
		local list = {}
		if key == "craft" then
			for _, r in ipairs(ns:KnownRecipes()) do
				local rec = ns:Recipe(r.id)
				r.label = (rec and rec.o and quality(rec.o) or "|cffffffff") .. escape(r.name) .. "|r"
				r.right = r.prof and escape(r.prof) or ""
				list[#list + 1] = r
			end
		elseif key == "rep" then
			for _, e in ipairs(ns.Factions()) do
				e.icon, e.right = ns.REP_ICON, ns.StandingText(e.standing)
				list[#list + 1] = e
			end
		elseif key == "currency" then
			for _, e in ipairs(ns.Currencies()) do
				e.label = "|cff" .. (ns.QUALITY_COLORS[e.quality or 1] or "ffffff") .. escape(e.name) .. "|r"
				e.right = ns.Commas(e.quantity)
				list[#list + 1] = e
			end
		elseif key == "skill" then
			for _, e in ipairs(ns.Professions()) do
				e.right = e.level .. " / " .. e.max
				list[#list + 1] = e
			end
		end
		return list
	end

	-- A row was picked: the goal waits in the input for Add
	function p.choose(e)
		local k = p.mode.key
		local amount = tonumber(p.amount:GetText())
		local track
		if k == "craft" then
			track = "craft " .. e.id .. " " .. (amount and amount > 0 and amount or 1)
		elseif k == "rep" then
			local st = p.st
			if e.standing and st <= e.standing then st = math.min(8, e.standing + 1) end
			track = "rep " .. e.id .. " " .. st
		elseif k == "currency" then
			if not amount or amount <= 0 then
				p.info:SetText("|cffff8040Type an amount first (top right), then pick it.|r")
				p.amount:SetFocus()
				return
			end
			track = "currency " .. e.id .. " " .. amount
		elseif k == "skill" then
			track = "skill " .. e.id .. " " .. ((amount and amount > 0) and amount or math.max(1, e.max or 1))
		end
		track = ns.CleanTrack(track)
		if not track then return end
		pendingTrack = track
		p:Hide()
		f.textBox:SetText(ns.GoalTitle(track))
		f.textBox:SetFocus()
		f.textBox:SetCursorPosition(#f.textBox:GetText())
		updatePreview()
	end

	function p.open(mode)
		p.mode = mode
		p.title:SetText(mode.title)
		p.search.placeholder:SetText(mode.search)
		p.search:SetText("")
		p.amount:SetShown(mode.amount ~= nil)
		p.amountLabel:SetText(mode.amount or "")
		p.amountLabel:SetShown(mode.amount ~= nil)
		p.amount:SetText(mode.key == "craft" and "1" or "")
		local rep = mode.key == "rep"
		p.doneAt:SetShown(rep)
		for _, b in ipairs(p.standings) do b:SetShown(rep) end
		p.entries, p.offset = load(mode.key), 0
		p:ClearAllPoints()
		p:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, listBottom + 2)
		p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, listBottom + 2)
		local rowsTall = math.max(3, math.min(PICK_ROWS, #p.entries)) -- short lists, a shorter picker
		p.doneAt:ClearAllPoints()
		p.doneAt:SetPoint("TOPLEFT", p.rows[rowsTall], "BOTTOMLEFT", 4, -10)
		p:SetHeight(32 + 26 + 18 + rowsTall * 22 + (rep and 36 or 10))
		p:Show()
		p.render()
		p.search:SetFocus()
	end
	openPicker = p.open

	p.search:HookScript("OnTextChanged", function() p.offset = 0; if p.mode then p.render() end end)
	p.search:SetScript("OnEnterPressed", function()
		local first = p.rows[1].entry
		if first then p.choose(first) end
	end)
	p.search:SetScript("OnEscapePressed", function() p:Hide() end)
	p.amount:SetScript("OnEnterPressed", function() p.search:SetFocus() end)
	p:SetScript("OnMouseWheel", function(_, delta)
		p.offset = math.max(0, p.offset - delta)
		p.render()
	end)
	f:HookScript("OnHide", function() p:Hide() end)
	return p
end

-- The category box's list: every category, opening upwards (the box is at the bottom).
local CAT_ROWS = 8
local function createCategoryList()
	local cl = CreateFrame("Frame", nil, f, "BackdropTemplate")
	cl:SetPoint("BOTTOMLEFT", f.catBox, "TOPLEFT", -5, 3)
	cl:SetWidth(170)
	cl:SetFrameStrata("FULLSCREEN_DIALOG")
	cl:EnableMouse(true)
	cl:EnableMouseWheel(true)
	ns.StylePanel(cl, function() return 0.97 end, true)
	cl:Hide()
	cl.rows, cl.offset = {}, 0

	local function render()
		local cats = ns.db.categories
		local current = ns.trim(f.catBox:GetText()):lower()
		for i, r in ipairs(cl.rows) do
			local c = cats[cl.offset + i]
			r.cat = c
			if c then
				r.label:SetText(escape(c))
				r.tick:SetShown(c:lower() == current)
				r:Show()
			else
				r:Hide()
			end
		end
		cl:SetHeight(math.max(1, math.min(#cats, CAT_ROWS)) * 18 + 8)
	end
	for i = 1, CAT_ROWS do
		local r = CreateFrame("Button", nil, cl)
		r:SetSize(162, 18)
		r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
		ns.StyleRow(r)
		r.tick = r:CreateTexture(nil, "ARTWORK")
		r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		r.tick:SetSize(14, 14)
		r.tick:SetPoint("LEFT", 2, 0)
		r.label = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		r.label:SetPoint("LEFT", 18, 0)
		r.label:SetPoint("RIGHT", -4, 0)
		r.label:SetJustifyH("LEFT")
		r.label:SetWordWrap(false)
		r:SetScript("OnClick", function(self)
			if not self.cat then return end
			f.catBox:SetText(self.cat)
			S().lastCategory = self.cat
			cl:Hide()
			f.textBox:SetFocus()
		end)
		cl.rows[i] = r
	end
	cl:SetScript("OnMouseWheel", function(_, delta)
		cl.offset = math.max(0, math.min(cl.offset - delta * 2, #ns.db.categories - CAT_ROWS))
		render()
	end)
	cl.Toggle = function()
		if cl:IsShown() then cl:Hide() return end
		cl.offset = 0
		render()
		cl:Show()
	end
	f:HookScript("OnHide", function() cl:Hide() end)
	return cl
end

-- A small menu (right-click on a row, and the character buttons). build() returns its entries:
-- { text, tick, title, keep, func }; keep: stays open and rebuilds (for ticking several).
local MENU_ROWS = 12
local function createMenu()
	local m = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	m:SetWidth(200)
	m:SetFrameStrata("FULLSCREEN_DIALOG")
	m:SetClampedToScreen(true)
	m:EnableMouse(true)
	m:EnableMouseWheel(true)
	ns.StylePanel(m, function() return 0.97 end, true)
	m:Hide()
	m.rows, m.offset, m.entries = {}, 0, {}

	local function render()
		local e = m.entries
		for i, r in ipairs(m.rows) do
			local entry = e[m.offset + i]
			r.entry = entry
			if entry then
				r.label:SetText(entry.title and (MUTED .. entry.text .. "|r") or entry.text)
				r.label:SetPoint("LEFT", entry.title and 6 or 20, 0)
				r.tick:SetShown(entry.tick and true or false)
				r:EnableMouse(not entry.title)
				r:Show()
			else
				r:Hide()
			end
		end
		m:SetHeight(math.max(1, math.min(#e, MENU_ROWS)) * 18 + 8)
	end
	m.render = render
	for i = 1, MENU_ROWS do
		local r = CreateFrame("Button", nil, m)
		r:SetSize(192, 18)
		r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
		ns.StyleRow(r)
		r.tick = r:CreateTexture(nil, "ARTWORK")
		r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		r.tick:SetSize(14, 14)
		r.tick:SetPoint("LEFT", 2, 0)
		r.label = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		r.label:SetPoint("LEFT", 20, 0)
		r.label:SetPoint("RIGHT", -4, 0)
		r.label:SetJustifyH("LEFT")
		r.label:SetWordWrap(false)
		r:SetScript("OnClick", function(self)
			local entry = self.entry
			if not entry or entry.title then return end
			if entry.func then entry.func() end
			if entry.keep and m:IsShown() then
				m.entries = m.build()
				render()
			else
				m:Hide()
			end
		end)
		m.rows[i] = r
	end
	m:SetScript("OnMouseWheel", function(_, delta)
		m.offset = math.max(0, math.min(m.offset - delta * 2, #m.entries - MENU_ROWS))
		render()
	end)
	-- a click anywhere else closes it
	pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")
	m:SetScript("OnEvent", function()
		if m:IsShown() and not m:IsMouseOver() and not (m.anchor and m.anchor:IsMouseOver()) then m:Hide() end
	end)

	-- anchor: the frame it opens from (clicking it again closes it); up: opens upwards.
	function m:Open(anchor, build, up)
		if self:IsShown() and self.anchor == anchor and self.build == build then self:Hide() return end
		self.anchor, self.build, self.offset = anchor, build, 0
		self.entries = build()
		render()
		self:ClearAllPoints()
		if up then
			self:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 3)
		else
			self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
		end
		self:Show()
	end
	-- at the mouse (right-clicks on rows)
	function m:OpenAtCursor(owner, build)
		self:Open(owner, build)
		local x, y = GetCursorPosition and GetCursorPosition()
		if not (x and y) then return end
		local scale = UIParent:GetEffectiveScale() or 1
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - 4, y / scale + 4)
	end
	return m
end

-- Menu entries that tie something to characters: "Everyone", then each known character
-- (ticks; several can be ticked). get(): the names now (nil = everyone); set(names).
local function characterEntries(entries, get, set, everyone)
	local cur = get() or {}
	local function has(name)
		for _, n in ipairs(cur) do
			if ns.NameKey(n) == ns.NameKey(name) then return true end
		end
	end
	entries[#entries + 1] = { text = everyone or "Everyone", tick = #cur == 0, keep = true, func = function() set(nil) end }
	local me = ns.PlayerFullName()
	local known = ns:KnownCharacters()
	for _, name in ipairs(known) do
		local label = escape(name)
		if me and ns.NameKey(name) == ns.NameKey(me) then label = label .. MUTED .. "  (this one)|r" end
		entries[#entries + 1] = { text = label, tick = has(name), keep = true, func = function()
			local new, on = {}, has(name)
			for _, n in ipairs(cur) do
				if ns.NameKey(n) ~= ns.NameKey(name) then new[#new + 1] = n end
			end
			if not on then new[#new + 1] = name end
			set(new)
		end }
	end
	if #known <= 1 then
		entries[#entries + 1] = { text = "Alts appear as you log in on them", title = true }
	end
	return entries
end

-- Right-click on a side quest: edit, or choose who it's for.
function itemMenu(item)
	local id = item.id
	return function()
		local e = {
			{ text = "Edit", func = function() if ns.db.items[id] then ns:BeginEdit(ns.db.items[id]) end end },
			{ text = "For", title = true },
		}
		local inherited = ns.ForNames(item.category)
		return characterEntries(e,
			function() return ns.db.items[id] and ns.ForNames(ns.db.items[id].text) end,
			function(names) ns:SetItemOwners(id, names) end,
			inherited and ("Same as heading (" .. escape(table.concat(inherited, ", ")) .. ")") or "Everyone")
	end
end

-- Right-click on a heading: add a side quest here, or choose who the whole heading is for.
function headerMenu(cat)
	return function()
		local e = {
			{ text = "Add a side quest here", func = function()
				f.catBox:SetText(cat)
				f.textBox:SetFocus()
			end },
			{ text = "Whole heading for", title = true },
		}
		return characterEntries(e,
			function() return ns.ForNames(cat) end,
			function(names) cat = ns:SetCategoryOwners(cat, names) end)
	end
end

-- Who the composer's side quest is for: its "[for:: ...]", or the category's.
local function composerOwners()
	return ns.ForNames(f.textBox:GetText())
end

local function updateForChip()
	if not (f and f.forChip) then return end
	local own = composerOwners()
	local cat = ns.ForNames(f.catBox:GetText())
	local label
	if own then
		label = #own == 1 and escape(own[1]) or (#own .. " characters")
	elseif cat then
		label = MUTED .. (#cat == 1 and escape(cat[1]) or (#cat .. " characters")) .. "|r"
	else
		label = "Everyone"
	end
	f.forChip.label:SetText(label)
	local w = math.max(60, math.min(150, math.ceil(f.forChip.label:GetStringWidth() or 40) + 34))
	if math.abs((f.forChip:GetWidth() or 0) - w) > 0.5 then
		f.forChip:SetWidth(w)
		if layoutChips and list then layoutChips() end
	end
end

local function composerMenu()
	local e = { { text = "This side quest is for", title = true } }
	local cat = ns.ForNames(f.catBox:GetText())
	return characterEntries(e, composerOwners, function(names)
		f.textBox:SetText(ns.WithFor(f.textBox:GetText(), names))
		updateForChip()
	end, cat and ("Same as heading (" .. escape(table.concat(cat, ", ")) .. ")") or "Everyone")
end

-- The list's character filter: this character, every character, or one of them.
local function viewMenu()
	local v = ns:CharView()
	local me = ns.PlayerFullName()
	local e = {
		{ text = "Show side quests for", title = true },
		{ text = "This character" .. (me and (MUTED .. "  " .. escape(me) .. "|r") or ""), tick = v == "me",
			func = function() ns:SetCharView("me") end },
		{ text = "Every character", tick = v == "all", func = function() ns:SetCharView("all") end },
	}
	for _, name in ipairs(ns:KnownCharacters()) do
		if not (me and ns.NameKey(name) == ns.NameKey(me)) then
			e[#e + 1] = { text = escape(name), tick = v ~= "me" and v ~= "all" and ns.NameKey(v) == ns.NameKey(name),
				func = function() ns:SetCharView(name) end }
		end
	end
	return e
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function savePosition()
	local p, _, rp, x, y = f:GetPoint()
	S().point = { p, rp, x, y }
	S().width, S().height = f:GetSize()
end

function ns:ResetPosition()
	local s = S()
	s.point, s.width, s.height = nil, ns.DEFAULT_SETTINGS.width, ns.DEFAULT_SETTINGS.height
	if f then
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
		f:SetSize(s.width, s.height)
		s.shown = true
		ns:SetMinimized(false)
	end
end


-- Places the chips in lines that fit the window, and the list and divider above them.
function layoutChips()
	if not (f and f.chips) then return end
	local avail = (f:GetWidth() or 340) - 24
	local lines, x = 1, 0
	local place = {}
	local flow = {}
	for _, m in ipairs(GOAL_MODES) do flow[#flow + 1] = f.chips[m.key] end
	if f.forChip then flow[#flow + 1] = f.forChip end
	for _, b in ipairs(flow) do
		local w = b:GetWidth() or 58
		if x > 0 and x + w > avail then lines, x = lines + 1, 0 end
		place[#place + 1] = { b, lines, x }
		x = x + w + 4
	end
	for _, p in ipairs(place) do
		p[1]:ClearAllPoints()
		p[1]:SetPoint("BOTTOMLEFT", f.catBox, "TOPLEFT", -5 + p[3], 8 + (lines - p[2]) * 24)
	end
	local bottom = LIST_BOTTOM + (lines - 1) * 24
	if bottom ~= listBottom or not f.chipsPlaced then
		listBottom, f.chipsPlaced = bottom, true
		list:ClearAllPoints()
		list:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(ns:Theme().headerH + 36))
		list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, listBottom)
		f.divider:ClearAllPoints()
		f.divider:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 1, listBottom - 3)
		f.divider:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -1, listBottom - 3)
	end
end

-- Places what depends on the theme's title bar height.
local function layoutHeader()
	local t = ns:Theme()
	local h = t.headerH
	local icon = t.logo and 22 or 18
	f.icon:SetSize(icon, icon)
	f.icon:ClearAllPoints()
	f.icon:SetPoint("TOPLEFT", t.logo and 8 or 6, -math.floor((h - icon) / 2))
	f.close:ClearAllPoints()
	f.close:SetPoint("TOPRIGHT", -6, -math.floor((h - (t.iconBox and 22 or 14)) / 2))
	f.viewDone:ClearAllPoints()
	f.viewDone:SetPoint("TOPRIGHT", -8, -(h + 7))
	f.filterBox:ClearAllPoints()
	f.filterBox:SetPoint("TOPLEFT", 14, -(h + 8))
	f.viewChar:ClearAllPoints()
	f.viewChar:SetPoint("RIGHT", f.viewOpen, "LEFT", -4, 0)
	f.filterBox:SetPoint("RIGHT", f.viewChar, "LEFT", -6, 0)
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(h + 36))
	list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, listBottom)
	layoutChips()
end

function ns:ApplySettings()
	if not f then return end
	local s = S()
	f:SetAlpha(s.alpha)
	mini:SetAlpha(s.alpha)
	overlay:SetAlpha(s.alpha)

	local t = ns:Theme()
	local path, flags = ns:ThemeFont(GameFontHighlight)
	rowFont:SetFont(path, s.fontSize, flags)
	local hpath, hflags = ns:ThemeFont(GameFontNormal)
	headerFont:SetFont(hpath, t.upper and s.fontSize - 1 or s.fontSize + 1, hflags)
	headerFont:SetTextColor(t.header[1], t.header[2], t.header[3])
	ns:ApplyTheme() -- restyles every widget, including the backdrop alpha
	layoutHeader()
	mini.badge:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
	overlay.edge:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 1)
	f.divider:SetColorTexture(t.border[1], t.border[2], t.border[3], t.flat and 0.8 or 0)
	for _, d in ipairs(f.previewBox.dashes) do d:SetColorTexture(t.header[1], t.header[2], t.header[3], 0.45) end
	f.previewBox.bg:SetColorTexture(t.header[1], t.header[2], t.header[3], 0.05)

	f.grip:SetShown(not s.locked)
	updatePreview()
	self:Refresh()
end

-- Shows the window, the minimised chilli or overlay, or nothing. combatHidden: hidden by "Hide in combat".
local combatHidden = false
local function updateVisibility()
	local s = S()
	local visible = s.shown and not combatHidden
	local minimized = visible and s.minimized and true or false
	f:SetShown(visible and not s.minimized)
	overlay:SetShown(minimized and s.minStyle == "overlay")
	mini:SetShown(minimized and s.minStyle ~= "overlay")
	updateMini()
end

function ns:ToggleUI(show)
	if not f then return end
	local s = S()
	if show == nil then
		-- /ssq on the minimised icon opens the window rather than hiding everything
		if s.shown and s.minimized then
			self:SetMinimized(false)
			return
		end
		show = not s.shown
	end
	s.shown = show
	updateVisibility()
end

function ns:SetMinimized(minimized)
	if not f then return end
	S().minimized = minimized and true or false
	updateVisibility()
end

-- Called after the minimise style changes in the settings.
function ns:UpdateMinimized()
	if f then updateVisibility() end
end

-- Both minimised looks sit at the window's top-left corner and move it when dragged.
local function makeDraggable(frame)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if not S().locked then self:StartMoving() end
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		-- move the (hidden) window to where it was dropped, then pin it to the window again
		local left, top = self:GetLeft(), self:GetTop()
		if left and top then
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
			savePosition()
		end
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", f, "TOPLEFT")
	end)
end

-- The tooltip both show; the chilli's also lists the first few open side quests.
local function miniTooltip(self)
	local items = openItems()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText("Spicy Side Quests")
	GameTooltip:AddLine(#items .. " open side quest" .. (#items == 1 and "" or "s"), 1, 1, 1)
	if self == mini then
		for i = 1, math.min(3, #items) do
			GameTooltip:AddDoubleLine(escape(ns.StripFor(items[i].text)), escape(ns.CategoryLabel(items[i].category)), 0.93, 0.9, 0.87, 0.6, 0.6, 0.6)
		end
		if #items > 3 then GameTooltip:AddLine("+" .. (#items - 3) .. " more", 0.6, 0.6, 0.6) end
	end
	GameTooltip:AddLine("Click to open, drag to move", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end

-- Minimised (chilli): the chilli with an orange count badge.
local function createMini()
	mini = CreateFrame("Button", "SpicySideQuestsMini", UIParent, "BackdropTemplate")
	mini:SetSize(34, 30)
	mini:SetPoint("TOPLEFT", f, "TOPLEFT")
	mini:SetFrameStrata("MEDIUM")
	mini:SetClampedToScreen(true)
	ns.StylePanel(mini, function() return math.max(S().bgAlpha, 0.6) end, true)
	mini.icon = mini:CreateTexture(nil, "ARTWORK")
	mini.icon:SetTexture(ns.CHILLI)
	mini.icon:SetSize(22, 22)
	mini.icon:SetPoint("CENTER")
	mini.badge = mini:CreateTexture(nil, "OVERLAY")
	mini.badge:SetTexture("Interface\\Buttons\\WHITE8X8")
	mini.badge:SetSize(16, 16)
	mini.badge:SetPoint("CENTER", mini, "TOPRIGHT", -2, -2)
	local mask = mini:CreateMaskTexture()
	if mask then -- (round badge)
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(mini.badge)
		mini.badge:AddMaskTexture(mask)
	end
	mini.count = mini:CreateFontString(nil, "OVERLAY")
	mini.count:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 9, "")
	mini.count:SetPoint("CENTER", mini.badge, "CENTER", 0, 0)
	mini.count:SetTextColor(1, 1, 1)
	mini:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	mini:RegisterForClicks("LeftButtonUp")
	mini:SetScript("OnClick", function() ns:SetMinimized(false) end)
	makeDraggable(mini)
	mini:SetScript("OnEnter", miniTooltip)
	mini:SetScript("OnLeave", GameTooltip_Hide)
	mini:Hide()
end

-- Minimised (overlay): the open side quests over the game world, no frame or checkboxes.
local function createOverlay()
	overlay = CreateFrame("Button", "SpicySideQuestsOverlay", UIParent)
	overlay:SetWidth(290)
	overlay:SetHeight(60)
	overlay:SetPoint("TOPLEFT", f, "TOPLEFT")
	overlay:SetFrameStrata("MEDIUM")
	overlay:SetClampedToScreen(true)
	overlay.bg = overlay:CreateTexture(nil, "BACKGROUND")
	overlay.bg:SetAllPoints()
	overlay.bg:SetColorTexture(0, 0, 0, 0.3)
	overlay.edge = overlay:CreateTexture(nil, "BORDER")
	overlay.edge:SetPoint("TOPLEFT")
	overlay.edge:SetPoint("BOTTOMLEFT")
	overlay.edge:SetWidth(2)
	overlay.title = overlay:CreateFontString(nil, "ARTWORK")
	overlay.title:SetFont(ns.LOGO_FONT, 16, "")
	overlay.title:SetShadowOffset(1, -1)
	overlay.title:SetPoint("TOPLEFT", 12, -8)
	overlay.title:SetTextColor(1, 1, 1)
	overlay.lines = {}
	for i = 1, OVERLAY_LINES do
		local line = overlay:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		line:SetPoint("TOPLEFT", 12, -30 - (i - 1) * 18)
		line:SetPoint("TOPRIGHT", -8, -30 - (i - 1) * 18)
		line:SetJustifyH("LEFT")
		line:SetWordWrap(false)
		line:SetShadowOffset(1, -1)
		-- a goal's progress, in a column on the right
		line.progress = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		line.progress:SetPoint("TOPRIGHT", -8, -30 - (i - 1) * 18)
		line.progress:SetJustifyH("RIGHT")
		line.progress:SetShadowOffset(1, -1)
		overlay.lines[i] = line
	end
	overlay.more = overlay:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	overlay:RegisterForClicks("LeftButtonUp")
	overlay:SetScript("OnClick", function() ns:SetMinimized(false) end)
	makeDraggable(overlay)
	overlay:SetScript("OnEnter", function(self)
		self.bg:SetColorTexture(0, 0, 0, 0.5)
		miniTooltip(self)
	end)
	overlay:SetScript("OnLeave", function(self)
		self.bg:SetColorTexture(0, 0, 0, 0.3)
		GameTooltip:Hide()
	end)
	overlay:SetScript("OnShow", updateMini)
	overlay:Hide()
end

function ns:CreateUI()
	local s = S()
	f = CreateFrame("Frame", "SpicySideQuestsFrame", UIParent, "BackdropTemplate")
	ns.StylePanel(f, function() return S().bgAlpha end)
	f:SetSize(s.width, s.height)
	if s.point then
		f:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
	else
		f:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
	end
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	if f.SetResizeBounds then
		f:SetResizeBounds(260, 240, 900, 1200)
	elseif f.SetMinResize then
		f:SetMinResize(260, 240)
	end
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if not S().locked then self:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePosition()
	end)
	f:SetScript("OnSizeChanged", function()
		if layoutChips then layoutChips() end
		ns:Refresh()
	end)
	f:SetScript("OnShow", function() ns:Refresh() end)

	-- Title bar: chilli, title, open count; minimise, settings, close
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetTexture(ns.CHILLI)
	f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	f.title:SetJustifyH("LEFT")
	f.title:SetWordWrap(false)
	ns.StyleTitle(f.title, 14)
	f.openCount = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	f.openCount:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 6, 2)

	f.close = makeIconButton(f, "Interface\\Buttons\\UI-StopButton", 14, "Hide (/ssq)", true)
	f.close:SetScript("OnClick", function() ns:ToggleUI(false) end)

	local gear = makeIconButton(f, "Interface\\Icons\\INV_Misc_Gear_01", 14, "Settings", true)
	gear:SetPoint("RIGHT", f.close, "LEFT", -4, 0)
	gear:SetScript("OnClick", function() ns:ToggleSettings() end)

	local minimise = makeIconButton(f, "Interface\\ChatFrame\\UI-ChatIcon-Minimize-Up", 14, "Minimise", true)
	minimise:SetPoint("RIGHT", gear, "LEFT", -4, 0)
	minimise:SetScript("OnClick", function() ns:SetMinimized(true) end)

	-- Search and the Open / All / Done choice
	f.views = {}
	local function view(key, label, width)
		local b = makeButton(f, label, width, 22)
		b:SetScript("OnClick", function()
			S().view = key
			S().showDone = key ~= "open"
			offset = 0
			ns:Refresh()
		end)
		f.views[key] = b
		return b
	end
	f.viewDone = view("done", "Done", 44)
	f.viewAll = view("all", "All", 34)
	f.viewAll:SetPoint("RIGHT", f.viewDone, "LEFT", 1, 0)
	f.viewOpen = view("open", "Open", 44)
	f.viewOpen:SetPoint("RIGHT", f.viewAll, "LEFT", 1, 0)

	-- whose side quests: this character, every character or one of them
	menu = createMenu()
	ns.menu = menu -- (tests)
	f:HookScript("OnHide", function() menu:Hide() end)
	f.viewChar = makeIconButton(f, PERSON, 18, nil, true)
	f.viewChar:SetScript("OnClick", function(self) menu:Open(self, viewMenu) end)
	f.viewChar:SetScript("OnEnter", function(self)
		local v = ns:CharView()
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(v == "me" and "This character's side quests" or v == "all" and "Every character's side quests"
			or ("Side quests for " .. escape(v)))
		GameTooltip:AddLine("Click to show another character's, or all", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	f.viewChar:SetScript("OnLeave", GameTooltip_Hide)

	f.filterBox = makeEditBox(f, "Search side quests or #tags")
	f.filterBox:HookScript("OnTextChanged", function(self)
		filterText = self:GetText()
		offset = 0
		ns:Refresh()
	end)
	f.filterBox:SetScript("OnEnterPressed", f.filterBox.ClearFocus)

	f.grip = CreateFrame("Button", nil, f)
	f.grip:SetSize(14, 14)
	f.grip:SetPoint("BOTTOMRIGHT", -2, 2)
	f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	f.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	f.grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	f.grip:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		savePosition()
	end)

	-- Composer (built bottom-up): the "Adds:" line, the hints, then category, input and Add
	-- "tracks your bags": a small badge at the right of the Adds box
	f.badge = CreateFrame("Frame", nil, f)
	f.badge:SetHeight(14)
	f.badge:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 10)
	f.badge.edge = f.badge:CreateTexture(nil, "BACKGROUND")
	f.badge.edge:SetAllPoints()
	f.badge.fill = f.badge:CreateTexture(nil, "BORDER")
	f.badge.fill:SetPoint("TOPLEFT", 1, -1)
	f.badge.fill:SetPoint("BOTTOMRIGHT", -1, 1)
	f.badge.text = f.badge:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	f.badge.text:SetPoint("CENTER")
	f.badge:Hide()
	f.preview = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	f.preview:SetPoint("BOTTOMLEFT", 14, 12)
	f.preview:SetPoint("BOTTOMRIGHT", -18, 12)
	f.preview:SetJustifyH("LEFT")
	f.preview:SetWordWrap(false)
	-- a dashed box around the "Adds:" line when it tracks something
	f.previewBox = CreateFrame("Frame", nil, f)
	f.previewBox:SetPoint("BOTTOMLEFT", 8, 5)
	f.previewBox:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -14, 29)
	f.previewBox.bg = f.previewBox:CreateTexture(nil, "BACKGROUND")
	f.previewBox.bg:SetAllPoints()
	f.previewBox.dashes = {}
	local function dashes(box)
		local w, h = box:GetWidth() or 0, box:GetHeight() or 0
		if w < 10 then return end
		local n, i = 0, 0
		local function dash(point, x, y, dw, dh)
			i = i + 1
			local d = box.dashes[i]
			if not d then
				d = box:CreateTexture(nil, "BORDER")
				box.dashes[i] = d
				local t = ns:Theme()
				d:SetColorTexture(t.header[1], t.header[2], t.header[3], 0.45)
			end
			d:ClearAllPoints()
			d:SetPoint(point, box, point, x, y)
			d:SetSize(dw, dh)
			d:Show()
		end
		for x = 0, w - 4, 8 do dash("TOPLEFT", x, 0, 4, 1); dash("BOTTOMLEFT", x, 0, 4, 1) end
		for y = 0, h - 4, 8 do dash("TOPLEFT", 0, -y, 1, 4); dash("TOPRIGHT", 0, -y, 1, 4) end
		for j = i + 1, #box.dashes do box.dashes[j]:Hide() end
		n = i
		return n
	end
	f.previewBox.redraw = dashes
	f.previewBox:SetScript("OnSizeChanged", dashes)
	f.previewBox:SetScript("OnShow", dashes)
	f.previewBox:Hide()

	-- Hints: [Shift-click] an item to link it   [#] tag   [@] place   [pin] here
	f.hints = CreateFrame("Frame", nil, f) -- (the row's left edge; the category box sits on it)
	f.hints:SetSize(1, 14)
	f.hints:SetPoint("BOTTOMLEFT", f.preview, "TOPLEFT", 0, 9)
	local function keycap(parent, label, iconPath)
		local k = CreateFrame("Frame", nil, parent)
		k:SetHeight(14)
		k.edge = k:CreateTexture(nil, "BACKGROUND")
		k.edge:SetAllPoints()
		k.fill = k:CreateTexture(nil, "BORDER")
		k.fill:SetPoint("TOPLEFT", 1, -1)
		k.fill:SetPoint("BOTTOMRIGHT", -1, 1)
		if iconPath then
			k.icon = k:CreateTexture(nil, "ARTWORK")
			k.icon:SetTexture(iconPath)
			k.icon:SetSize(10, 10)
			k.icon:SetPoint("CENTER")
			k:SetWidth(16)
		else
			k.text = k:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			k.text:SetPoint("CENTER", 0, 0)
			k.text:SetText(label)
			k:SetWidth(math.max(14, math.ceil(k.text:GetStringWidth() or 0) + 8))
		end
		ns.RegisterStyle(k, function(kk, t)
			local b, fl = t.fieldBorder or { 0.3, 0.3, 0.3 }, t.field or { 0, 0, 0, 0.5 }
			kk.edge:SetColorTexture(b[1], b[2], b[3], 1)
			kk.fill:SetColorTexture(fl[1], fl[2], fl[3], 1)
		end)
		return k
	end
	local function hintText(after, text, gap)
		local fs = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		fs:SetPoint("LEFT", after, "RIGHT", gap or 4, 0)
		fs:SetText(text)
		return fs
	end
	f.keyShift = keycap(f, "Shift-click")
	f.keyShift:SetPoint("LEFT", f.hints, "LEFT", 0, 0)
	f.linkHint = hintText(f.keyShift, "an item to link it")
	f.keyTag = keycap(f, "#")
	f.keyTag:SetPoint("LEFT", f.linkHint, "RIGHT", 8, 0)
	local tagHint = hintText(f.keyTag, "tag")
	f.keyPlace = keycap(f, "@")
	f.keyPlace:SetPoint("LEFT", tagHint, "RIGHT", 8, 0)
	local placeHint = hintText(f.keyPlace, "place")
	f.here = CreateFrame("Button", nil, f)
	f.here:SetSize(48, 14)
	f.here:SetPoint("LEFT", placeHint, "RIGHT", 8, 0)
	f.here.cap = keycap(f.here, nil, PIN)
	f.here.cap:SetPoint("LEFT")
	f.here.icon = f.here.cap.icon
	f.here.text = f.here:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	f.here.text:SetPoint("LEFT", f.here.cap, "RIGHT", 4, 0)
	f.here.text:SetText("here")
	f.here:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	f.here:SetScript("OnClick", function()
		local t = f.textBox:GetText():gsub("%s*@.*$", "")
		f.textBox:SetText(t .. " @here")
		f.textBox:SetFocus()
	end)
	f.here:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Attach where you are now (@here)")
		GameTooltip:Show()
	end)
	f.here:SetScript("OnLeave", GameTooltip_Hide)

	f.catBox = makeEditBox(f, "Category", 60, 26)
	f.catBox:SetWidth(96)
	-- the input row sits on one line with the Add button; the hints hang under it
	f.catBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 19, 53)
	f.hints:ClearAllPoints()
	f.hints:SetPoint("TOPLEFT", f.catBox, "BOTTOMLEFT", -5, -6)
	f.catBox:SetText(s.lastCategory or ns.DEFAULT_CATEGORY)
	f.catBox:SetTextInsets(0, 16, 0, 0)
	f.catBox:SetScript("OnTabPressed", completeCategory)
	f.catBox:HookScript("OnTextChanged", function(self)
		if not self.completing then self.typed, self.tabIndex = nil, nil end
		updatePreview()
	end)
	f.catBox:SetScript("OnEnterPressed", function() f.textBox:SetFocus() end)
	f.catDrop = CreateFrame("Button", nil, f.catBox)
	f.catDrop:SetSize(18, 22)
	f.catDrop:SetPoint("RIGHT", 0, 0)
	f.catDrop.arrow = f.catDrop:CreateTexture(nil, "ARTWORK")
	f.catDrop.arrow:SetTexture(ARROW)
	f.catDrop.arrow:SetSize(10, 10)
	f.catDrop.arrow:SetPoint("CENTER")
	f.catDrop.arrow:SetRotation(-math.pi / 2)
	f.catDrop:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	f.catDrop:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Pick a category")
		GameTooltip:AddLine("Or type a new one (Tab completes)", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	f.catDrop:SetScript("OnLeave", GameTooltip_Hide)

	f.add = makeButton(f, "Add", 52, 26, true)
	f.add:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 53)
	f.add:SetScript("OnClick", submit)

	f.textBox = makeEditBox(f, PLACEHOLDER, 600, 26)
	f.textBox:SetPoint("LEFT", f.catBox, "RIGHT", 12, 0)
	f.textBox:SetPoint("RIGHT", f.add, "LEFT", -6, 0)
	f.textBox:SetScript("OnEnterPressed", submit)
	-- typing goes here, not to your keybinds, while the box has focus
	f.textBox:EnableKeyboard(true)
	if f.textBox.SetPropagateKeyboardInput then f.textBox:SetPropagateKeyboardInput(false) end
	f.textBox:HookScript("OnMouseDown", function(self) self:SetFocus() end)
	f.textBox:SetScript("OnEscapePressed", function(self)
		if editingId then endEdit() end
		self:ClearFocus()
	end)
	f.textBox:HookScript("OnTextChanged", function(self)
		if pendingTrack and ns.trim(self:GetText()) == "" then pendingTrack = nil end -- cleared: no goal
		updatePreview()
	end)

	f.catList = createCategoryList()
	f.catDrop:SetScript("OnClick", f.catList.Toggle)

	-- Note / Gold / Item chips above the input
	f.chips = {}
	local prevChip
	for _, m in ipairs(GOAL_MODES) do
		local b = makeButton(f, "", 58, 20)
		b.key = m.key
		b.mode = m
		-- our own label, so the icon and the text are centred together
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.label:SetPoint("CENTER", 8, 0)
		b.label:SetText(m.label)
		b:SetWidth(math.max(50, math.ceil(b.label:GetStringWidth() or 30) + 34))
		b.icon = b:CreateTexture(nil, "OVERLAY")
		b.icon:SetTexture(m.icon)
		b.icon:SetSize(12, 12)
		b.icon:SetPoint("RIGHT", b.label, "LEFT", -4, 0)
		if m.key ~= "gold" then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		ns.RegisterStyle(b.label, function(label, t, flat)
			if b.selected then label:SetTextColor(1, 1, 1)
			elseif flat then local c = t.text or { 0.93, 0.90, 0.87 }; label:SetTextColor(c[1], c[2], c[3])
			else label:SetTextColor(1, 0.82, 0) end
		end)
		b:SetScript("OnClick", function()
			setGoalMode(m.key)
			if not m.picker then f.textBox:SetFocus() end
		end)
		f.chips[m.key] = b
		prevChip = b
	end
	f.chips.note.selected = true
	f.picker = createPicker()

	-- who the new side quest is for (writes "[for:: Name]" into the input)
	f.forChip = makeButton(f, "", 70, 20)
	f.forChip.label = f.forChip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.forChip.label:SetPoint("LEFT", 22, 0)
	f.forChip.label:SetPoint("RIGHT", -6, 0)
	f.forChip.label:SetJustifyH("LEFT")
	f.forChip.label:SetWordWrap(false)
	f.forChip.icon = f.forChip:CreateTexture(nil, "OVERLAY")
	f.forChip.icon:SetTexture(PERSON)
	f.forChip.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.forChip.icon:SetSize(12, 12)
	f.forChip.icon:SetPoint("LEFT", 6, 0)
	f.forChip:SetScript("OnClick", function(self) menu:Open(self, composerMenu, true) end)
	f.forChip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Who it's for")
		GameTooltip:AddLine("Other characters won't see it or be reminded", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	f.forChip:SetScript("OnLeave", GameTooltip_Hide)
	f.textBox:HookScript("OnTextChanged", updateForChip)
	f.catBox:HookScript("OnTextChanged", updateForChip)
	updateForChip()

	-- Shift-clicking an item (bags, chat, loot...) while the input has focus links it there,
	-- as it does in the chat box.
	local lastLink, lastTime
	local function insertLink(link)
		if not (built and f:IsShown() and f.textBox:HasFocus() and type(link) == "string") then return end
		local now = GetTime and GetTime() or 0
		if link == lastLink and lastTime == now then return end -- both hooks fired for one click
		lastLink, lastTime = link, now
		f.textBox:Insert(link)
		if link:find("|Hitem:") and goalMode ~= "item" then setGoalMode("item") end
	end
	if hooksecurefunc then
		if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insertLink) end
		if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insertLink) end
	end
	ns.InsertLink = insertLink -- (tests)

	-- List
	list = CreateFrame("Frame", nil, f)
	list:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -60) -- (moved by layoutHeader)
	list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, LIST_BOTTOM)
	list:EnableMouseWheel(true)
	list:SetClipsChildren(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		if delta < 0 and atEnd then return end -- already showing the last row
		offset = offset - delta * (IsShiftKeyDown() and 5 or 1)
		if offset < 0 then offset = 0 end
		ns:Refresh()
	end)
	list:SetScript("OnSizeChanged", function() ns:Refresh() end)

	-- a thin line between the list and the composer (flat themes)
	f.divider = f:CreateTexture(nil, "BORDER")
	f.divider:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 1, LIST_BOTTOM - 3)
	f.divider:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -1, LIST_BOTTOM - 3)
	f.divider:SetHeight(1)

	f.scrollInfo = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	f.scrollInfo:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -2, 2)

	f.empty = list:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	f.empty:SetPoint("CENTER")

	-- Hide in combat (optional)
	f:RegisterEvent("PLAYER_REGEN_DISABLED")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", function(self, event)
		combatHidden = event == "PLAYER_REGEN_DISABLED" and S().hideInCombat
		updateVisibility()
	end)

	createMini()
	createOverlay()
	built = true
	updateVisibility()
	self:ApplySettings()
end
