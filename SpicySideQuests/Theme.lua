-- Themes: "spicy" (the default: Spicy Kill Streaks' look, flat and warm, Bangers title),
-- "classic" (Blizzard look) and "modern" (flat, fits minimal UIs like Daylight / ElvUI).
-- Every widget is registered once and restyled live when the theme changes.
local ADDON, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.CHILLI = ns.MEDIA .. "Chilli"
ns.LOGO_FONT = ns.MEDIA .. "Fonts\\Bangers.ttf"

-- Arial Narrow ships with every client but only covers Latin scripts.
local LATIN = { enUS = true, enGB = true, deDE = true, frFR = true, esES = true, esMX = true, itIT = true, ptBR = true }
local MODERN_FONT = LATIN[GetLocale and GetLocale() or "enUS"] and "Fonts\\ARIALN.TTF" or nil

-- Theme fields: flat (our own flat controls instead of Blizzard's), headerH (title bar
-- height), gradient/line (title bar art), logo (title in Bangers), field/button (control
-- colours), tag/loc/count (text colours as |c codes), upper (category names in capitals).
ns.THEMES = {
	spicy = {
		name = "Spicy",
		flat = true,
		backdrop = {
			bgFile = WHITE,
			edgeFile = WHITE,
			edgeSize = 1,
			insets = { left = 1, right = 1, top = 1, bottom = 1 },
		},
		bg = { 0.086, 0.071, 0.059 },
		border = { 0.29, 0.24, 0.20 },
		title = { 0.93, 0.90, 0.87 },
		header = { 0.95, 0.76, 0.31 },
		accent = { 0.91, 0.33, 0.16 },
		text = { 0.93, 0.90, 0.87 },
		muted = { 0.66, 0.61, 0.56 },
		field = { 0.07, 0.06, 0.05, 1 },
		fieldBorder = { 0.29, 0.24, 0.20 },
		button = { 0.125, 0.10, 0.085 },
		gradient = { { 0.23, 0.06, 0.05 }, { 0.15, 0.08, 0.19 } },
		line = { 0.91, 0.33, 0.16 },
		headerH = 34,
		logo = true,
		iconBox = true,
		checkMark = true,
		upper = true,
		tag = "|cffc0784f",
		loc = "|cffa89c8f",
		locPrefix = "@",
		count = "|cffa89c8f",
		font = nil,
		titleSize = 20,
	},
	classic = {
		name = "Classic",
		backdrop = {
			bgFile = WHITE,
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		},
		bg = { 0.05, 0.05, 0.05 },
		border = { 0.4, 0.4, 0.4 },
		title = { 1, 0.82, 0 },
		header = { 1, 0.82, 0 },
		accent = { 1, 0.48, 0.24 },
		titleBar = nil,
		font = nil, -- use the game's fonts
		titleSize = 14,
		headerH = 24,
		tag = "|cff66bbff",
		loc = "|cffffd100",
		locPrefix = "",
		count = "|cff999999",
	},
	modern = {
		name = "Modern",
		backdrop = {
			bgFile = WHITE,
			edgeFile = WHITE,
			edgeSize = 1,
			insets = { left = 1, right = 1, top = 1, bottom = 1 },
		},
		bg = { 0.07, 0.07, 0.08 },
		border = { 0, 0, 0 },
		title = { 0.95, 0.95, 0.95 },
		header = { 1, 0.45, 0.22 },
		accent = { 1, 0.45, 0.22 },
		titleBar = { 0.12, 0.12, 0.13 },
		flat = true,
		field = { 0, 0, 0, 0.45 },
		fieldBorder = { 0, 0, 0 },
		button = { 0.14, 0.14, 0.15 },
		font = MODERN_FONT,
		titleSize = 13,
		headerH = 24,
		tag = "|cff66bbff",
		loc = "|cffffd100",
		locPrefix = "",
		count = "|cff999999",
	},
}
ns.THEME_ORDER = { "spicy", "classic", "modern" }

function ns:Theme()
	local s = self.db and self.db.settings
	return self.THEMES[s and s.theme or "spicy"] or self.THEMES.spicy
end

function ns:IsModern()
	return self:Theme() == self.THEMES.modern
end

-- Returns path, flags for a font in the current theme, falling back to `fallback` (a Font object).
function ns:ThemeFont(fallback)
	local path, _, flags = fallback:GetFont()
	return self:Theme().font or path, flags or ""
end

---------------------------------------------------------------------------
-- Registry
---------------------------------------------------------------------------
local styled = {}

local function register(obj, fn)
	if not obj.__ssqStyle then
		obj.__ssqStyle = fn
		styled[#styled + 1] = obj
	end
	local t = ns:Theme()
	fn(obj, t, t.flat and true or false)
end

ns.RegisterStyle = register

-- (the third argument styles get: true for our flat controls, Spicy and Modern)
function ns:ApplyTheme()
	local t = self:Theme()
	for _, obj in ipairs(styled) do
		obj.__ssqStyle(obj, t, t.flat and true or false)
	end
end

-- A horizontal gradient (newer clients take colour objects, older ones numbers).
function ns.Gradient(tex, c1, c2)
	tex:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and pcall(tex.SetGradient, tex, "HORIZONTAL",
		CreateColor(c1[1], c1[2], c1[3], 1), CreateColor(c2[1], c2[2], c2[3], 1))
	if not ok then ok = pcall(tex.SetGradient, tex, "HORIZONTAL", c1[1], c1[2], c1[3], c2[1], c2[2], c2[3]) end
	if not ok then tex:SetColorTexture(c1[1], c1[2], c1[3], 1) end
end

-- 1px border made of four textures (draws on the owner, under its text).
local function addBorder(owner, layer)
	local b = {}
	for i = 1, 4 do
		b[i] = owner:CreateTexture(nil, layer or "BACKGROUND", nil, 1)
		b[i]:SetColorTexture(0, 0, 0, 1)
	end
	b[1]:SetPoint("TOPLEFT", owner.flatBg, "TOPLEFT", -1, 1)
	b[1]:SetPoint("TOPRIGHT", owner.flatBg, "TOPRIGHT", 1, 1)
	b[1]:SetHeight(1)
	b[2]:SetPoint("BOTTOMLEFT", owner.flatBg, "BOTTOMLEFT", -1, -1)
	b[2]:SetPoint("BOTTOMRIGHT", owner.flatBg, "BOTTOMRIGHT", 1, -1)
	b[2]:SetHeight(1)
	b[3]:SetPoint("TOPLEFT", owner.flatBg, "TOPLEFT", -1, 1)
	b[3]:SetPoint("BOTTOMLEFT", owner.flatBg, "BOTTOMLEFT", -1, -1)
	b[3]:SetWidth(1)
	b[4]:SetPoint("TOPRIGHT", owner.flatBg, "TOPRIGHT", 1, 1)
	b[4]:SetPoint("BOTTOMRIGHT", owner.flatBg, "BOTTOMRIGHT", 1, -1)
	b[4]:SetWidth(1)
	owner.flatBorder = b
end

local function setFlat(owner, shown)
	if owner.flatBg then owner.flatBg:SetShown(shown) end
	for _, tex in ipairs(owner.flatBorder or {}) do tex:SetShown(shown) end
end

local function borderColor(owner, c, a)
	for _, tex in ipairs(owner.flatBorder or {}) do tex:SetColorTexture(c[1], c[2], c[3], a or 1) end
end

local function setShown(region, shown)
	if type(region) == "table" then region:SetShown(shown) end
end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
-- Panels (main window, settings). getAlpha returns the background alpha.
-- plain: no title bar (lists, the minimised chilli).
function ns.StylePanel(frame, getAlpha, plain)
	register(frame, function(fr, t)
		local a = getAlpha()
		fr:SetBackdrop(t.backdrop)
		fr:SetBackdropColor(t.bg[1], t.bg[2], t.bg[3], a)
		fr:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], math.max(a, t.titleBar and 0.6 or 0.15))
		if not fr.titleBg then
			fr.titleBg = fr:CreateTexture(nil, "BORDER")
			fr.titleBg:SetPoint("TOPLEFT", 1, -1)
			fr.titleBg:SetPoint("TOPRIGHT", -1, -1)
			fr.titleBg:SetHeight(22)
		end
		fr.titleBg:SetHeight(t.headerH - 2)
		if plain then
			fr.titleBg:Hide()
		elseif t.gradient then
			ns.Gradient(fr.titleBg, t.gradient[1], t.gradient[2])
			fr.titleBg:SetAlpha(math.max(a, 0.6))
			fr.titleBg:Show()
		elseif t.titleBar then
			fr.titleBg:SetColorTexture(t.titleBar[1], t.titleBar[2], t.titleBar[3], math.max(a, 0.3))
			fr.titleBg:SetAlpha(1)
			fr.titleBg:Show()
		else
			fr.titleBg:Hide()
		end
		if not fr.titleLine then
			fr.titleLine = fr:CreateTexture(nil, "BORDER", nil, 1)
			fr.titleLine:SetPoint("TOPLEFT", fr.titleBg, "BOTTOMLEFT", 0, 0)
			fr.titleLine:SetPoint("TOPRIGHT", fr.titleBg, "BOTTOMRIGHT", 0, 0)
			fr.titleLine:SetHeight(2)
		end
		if t.line and not plain then
			fr.titleLine:SetColorTexture(t.line[1], t.line[2], t.line[3], 1)
			fr.titleLine:Show()
		else
			fr.titleLine:Hide()
		end
	end)
end

-- Window titles: Bangers in the Spicy theme. size: the size in the other themes.
function ns.StyleTitle(fs, size)
	register(fs, function(obj, t)
		if t.logo then
			obj:SetFont(ns.LOGO_FONT, size and size + 4 or t.titleSize, "")
			obj:SetShadowOffset(1, -1)
		else
			local path, flags = ns:ThemeFont(GameFontNormal)
			obj:SetFont(path, size or t.titleSize, flags)
			obj:SetShadowOffset(0, 0)
		end
		obj:SetTextColor(t.title[1], t.title[2], t.title[3])
	end)
end

-- Edit boxes. The Spicy theme's border turns orange while you type.
function ns.StyleEditBox(box)
	register(box, function(b, t, modern)
		if not b.flatBg then
			b.flatBg = b:CreateTexture(nil, "BACKGROUND")
			b.flatBg:SetPoint("TOPLEFT", -5, -1)
			b.flatBg:SetPoint("BOTTOMRIGHT", 0, 1)
			addBorder(b)
			local function focus()
				local th = ns:Theme()
				if th.flat then
					borderColor(b, (th.logo and b:HasFocus()) and th.accent or th.fieldBorder)
				end
			end
			b:HookScript("OnEditFocusGained", focus)
			b:HookScript("OnEditFocusLost", focus)
			b.restyleFocus = focus
		end
		if modern then
			b.flatBg:SetColorTexture(t.field[1], t.field[2], t.field[3], t.field[4] or 1)
			b.restyleFocus()
		end
		setShown(b.Left, not modern)
		setShown(b.Middle, not modern)
		setShown(b.Right, not modern)
		setFlat(b, modern)
	end)
end

function ns.StyleCheck(cb)
	register(cb, function(c, t, modern)
		local function inset(tex, n)
			tex:ClearAllPoints()
			tex:SetPoint("TOPLEFT", n, -n)
			tex:SetPoint("BOTTOMRIGHT", -n, n)
		end
		if not c.flatBg then
			-- black square behind the box = 1px border in the modern theme
			c.flatBg = c:CreateTexture(nil, "BACKGROUND", nil, -1)
			c.flatBg:SetColorTexture(0, 0, 0, 1)
			inset(c.flatBg, 3)
		end
		if modern and t.checkMark then
			-- Spicy: a dark box with a thin border and an orange tick
			c.flatBg:SetColorTexture(t.fieldBorder[1], t.fieldBorder[2], t.fieldBorder[3], 1)
			inset(c.flatBg, 3)
			c:SetNormalTexture(WHITE)
			c:GetNormalTexture():SetVertexColor(t.field[1], t.field[2], t.field[3], 1)
			inset(c:GetNormalTexture(), 4)
			c:SetPushedTexture(WHITE)
			c:GetPushedTexture():SetVertexColor(0.2, 0.16, 0.14, 1)
			inset(c:GetPushedTexture(), 4)
			c:SetHighlightTexture(WHITE, "ADD")
			c:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)
			inset(c:GetHighlightTexture(), 4)
			c:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
			local tick = c:GetCheckedTexture()
			tick:SetDesaturated(true)
			tick:SetVertexColor(t.accent[1] * 1.15, t.accent[2] * 1.3, t.accent[3] * 1.3, 1)
			inset(tick, 1)
			c.flatBg:Show()
		elseif modern then
			c.flatBg:SetColorTexture(0, 0, 0, 1)
			inset(c.flatBg, 3)
			local tick = c:GetCheckedTexture()
			if tick then tick:SetDesaturated(false) end
			c:SetNormalTexture(WHITE)
			c:GetNormalTexture():SetVertexColor(0.16, 0.16, 0.17, 1)
			inset(c:GetNormalTexture(), 4)
			c:SetPushedTexture(WHITE)
			c:GetPushedTexture():SetVertexColor(0.25, 0.25, 0.27, 1)
			inset(c:GetPushedTexture(), 4)
			c:SetHighlightTexture(WHITE, "ADD")
			c:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)
			inset(c:GetHighlightTexture(), 4)
			c:SetCheckedTexture(WHITE)
			c:GetCheckedTexture():SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
			inset(c:GetCheckedTexture(), 6)
			c.flatBg:Show()
		else
			c.flatBg:Hide()
			local tick = c:GetCheckedTexture()
			if tick then tick:SetDesaturated(false) end
			for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetCheckedTexture" }) do
				local tex = c[get](c)
				if tex then
					tex:ClearAllPoints()
					tex:SetAllPoints()
					tex:SetVertexColor(1, 1, 1, 1)
				end
			end
			c:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
			c:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
			c:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
			c:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
		end
	end)
end

-- UIPanelButtonTemplate buttons. primary: the main action (orange in the flat themes).
-- b.selected (for segmented choices): accent text and a line under it.
function ns.StyleButton(btn, primary)
	btn.primary = primary
	register(btn, function(b, t, modern)
		if not b.flatBg then
			b.flatBg = b:CreateTexture(nil, "BACKGROUND")
			b.flatBg:SetAllPoints()
			addBorder(b)
			b.flatHover = b:CreateTexture(nil, "HIGHLIGHT")
			b.flatHover:SetAllPoints()
			b.flatHover:SetColorTexture(1, 1, 1, 0.08)
			b.selLine = b:CreateTexture(nil, "ARTWORK")
			b.selLine:SetPoint("BOTTOMLEFT", 1, 1)
			b.selLine:SetPoint("BOTTOMRIGHT", -1, 1)
			b.selLine:SetHeight(2)
		end
		local bg = b.primary and t.accent or t.button or { 0.14, 0.14, 0.15 }
		if b.selected and modern then bg = { 0.2, 0.11, 0.08 } end
		b.flatBg:SetColorTexture(bg[1], bg[2], bg[3], 1)
		borderColor(b, b.primary and t.accent or t.fieldBorder or { 0, 0, 0 })
		b.selLine:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 1)
		b.selLine:SetShown(b.selected and modern or false)
		if not modern then
			if b.selected then b:LockHighlight() else b:UnlockHighlight() end
		end
		setShown(b.Left, not modern)
		setShown(b.Middle, not modern)
		setShown(b.Right, not modern)
		setFlat(b, modern)
		b.flatHover:SetShown(modern)
		local hl = b:GetHighlightTexture()
		if hl then hl:SetAlpha(modern and 0 or 1) end
		local fs = b:GetFontString()
		if fs then
			if modern and b.selected and not b.primary then
				fs:SetTextColor(1, 1, 1)
			elseif modern and t.muted and not b.primary then
				fs:SetTextColor(t.text[1], t.text[2], t.text[3])
			elseif modern then
				fs:SetTextColor(0.95, 0.95, 0.95)
			else
				fs:SetTextColor(1, 0.82, 0)
			end
		end
	end)
end

function ns.StyleSlider(s)
	register(s, function(sl, t, modern)
		if modern then
			sl:SetBackdrop({ bgFile = WHITE, insets = { left = 0, right = 0, top = 6, bottom = 6 } })
			sl:SetBackdropColor(0.2, 0.2, 0.22, 1)
			sl:SetThumbTexture(WHITE)
			local th = sl:GetThumbTexture()
			th:SetSize(8, 14)
			th:SetVertexColor(t.accent[1], t.accent[2], t.accent[3], 1)
		else
			sl:SetBackdrop({
				bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
				edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
				tile = true, tileSize = 8, edgeSize = 8,
				insets = { left = 3, right = 3, top = 6, bottom = 6 },
			})
			sl:SetBackdropColor(1, 1, 1, 1)
			sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
			local th = sl:GetThumbTexture()
			th:SetSize(32, 32)
			th:SetVertexColor(1, 1, 1, 1)
		end
	end)
end

function ns.StyleRow(row)
	register(row, function(r, _, modern)
		if modern then
			r:SetHighlightTexture(WHITE, "ADD")
			r:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
			r:GetHighlightTexture():SetAlpha(1)
		else
			r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			r:GetHighlightTexture():SetVertexColor(1, 1, 1, 1)
			r:GetHighlightTexture():SetAlpha(0.35)
		end
	end)
end

-- Small icon buttons: muted in the flat themes, full colour in classic. boxed: in the
-- Spicy theme, drawn in a small bordered square (the title bar's buttons).
function ns.StyleIcon(btn, boxed)
	register(btn, function(b, t, modern)
		local tex = b:GetNormalTexture()
		if not tex then return end
		tex:SetDesaturated(modern)
		tex:SetVertexColor(modern and 0.85 or 1, modern and 0.85 or 1, modern and 0.85 or 1, 1)
		if boxed then
			local size = b.iconSize or 14
			if not b.flatBg then
				b.flatBg = b:CreateTexture(nil, "BACKGROUND")
				b.flatBg:SetAllPoints()
				addBorder(b)
			end
			local box = t.iconBox and true or false
			setFlat(b, box)
			tex:ClearAllPoints()
			if box then
				b:SetSize(size + 8, size + 8)
				b.flatBg:SetColorTexture(0, 0, 0, 0.25)
				borderColor(b, t.border, 0.9)
				tex:SetPoint("TOPLEFT", 4, -4)
				tex:SetPoint("BOTTOMRIGHT", -4, 4)
			else
				b:SetSize(size, size)
				tex:SetAllPoints()
			end
		end
	end)
end
