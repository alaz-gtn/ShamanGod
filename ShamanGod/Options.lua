local addonName, ns = ...
local L = ns.L

-- A dark window with a menu down the side, in the shaman's class colour. Square pieces
-- only: Forever's client draws icons cut round with a mask as stripes
local WIDTH, HEIGHT = 660, 560
local SIDE = 170 -- the menu
local TOP = 60 -- the title bar
local PAGE_WIDTH = WIDTH - SIDE - 40
local ACCENT = ns.ACCENT -- #0070DD: the lines, the switches and the selected tab
local LIGHT = { 0.38, 0.68, 1 } -- the same blue, lighter: the words, which the dark one leaves hard to read
local TEXT = { 0.92, 0.94, 0.97 }
local MUTED = { 0.58, 0.62, 0.68 }
local window, scroll, scrollBar
local tabs, pages = {}, {}

local function SpellName(id)
	return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) or GetSpellInfo and GetSpellInfo(id)
end

local function SpellIcon(id, fallback)
	return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
		or GetSpellTexture and GetSpellTexture(id) or fallback
end

-- Drawing pieces

local function Rect(parent, layer, r, g, b, a, sublevel)
	local t = parent:CreateTexture(nil, layer, nil, sublevel)
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- A white block, to tint with SetVertexColor
local function Block(parent, layer, width, height)
	local t = Rect(parent, layer, 1, 1, 1)
	t:SetSize(width, height)
	return t
end

local function Icon(parent, size, texture, coords)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	t:SetTexture(texture)
	t:SetTexCoord(unpack(coords or { 0.08, 0.92, 0.08, 0.92 }))
	return t
end

-- The addon's round font, over the game's in case it can't load
local function Fancy(fs, size, flags)
	ns.UseFont(fs, ns.FONTS.fredoka, size, flags)
end

local function Text(parent, template, color)
	local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
	fs:SetTextColor(unpack(color or TEXT))
	fs:SetJustifyH("LEFT")
	return fs
end

-- A faint light behind a button while the mouse is on it
local function Highlight(button, alpha)
	local hl = button:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, alpha or 0.04)
end

-- An on/off switch for a CheckButton; returns the function that draws it
local function Switch(button, width, height)
	local track = Block(button, "ARTWORK", width, height)
	local knob = Block(button, "OVERLAY", height - 4, height - 4)
	local function Paint()
		local on = button:GetChecked()
		if on then track:SetVertexColor(unpack(ACCENT)) else track:SetVertexColor(0.22, 0.25, 0.3) end
		local shade = on and 1 or 0.7
		knob:SetVertexColor(shade, shade, shade)
		knob:ClearAllPoints()
		knob:SetPoint(on and "RIGHT" or "LEFT", track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
	end
	return track, Paint
end

local function Click()
	if SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
end

-- Controls: each one is a row of the page and knows how to read its setting back (Refresh)

-- A row with its text on the left, as tall as the text needs
local function Row(page, y, kind, text, textWidth, minHeight)
	local row = CreateFrame(kind, nil, page)
	local label = Text(row)
	label:SetPoint("LEFT", 10, 0)
	label:SetWidth(textWidth)
	label:SetText(text)
	local height = max(minHeight or 30, ceil(label:GetStringHeight() or 0) + 14)
	row:SetSize(PAGE_WIDTH, height)
	row:SetPoint("TOPLEFT", 0, y)
	row.label = label
	return row, y - height
end

local function Section(page, y, text)
	local title = page:CreateFontString(nil, "ARTWORK")
	Fancy(title, 14)
	title:SetTextColor(unpack(LIGHT))
	title:SetPoint("TOPLEFT", 10, y - 12)
	title:SetText(text)
	local line = Rect(page, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.25)
	line:SetHeight(1)
	line:SetPoint("LEFT", title, "RIGHT", 10, 0)
	line:SetPoint("RIGHT", page, "RIGHT", -10, 0)
	return y - 36
end

local function Check(page, y, text, get, set, icon, coords)
	local row
	row, y = Row(page, y, "CheckButton", text, PAGE_WIDTH - (icon and 92 or 66))
	Highlight(row)
	if icon then
		local picture = Icon(row, 18, icon, coords)
		picture:SetPoint("LEFT", 10, 0)
		row.label:SetPoint("LEFT", 36, 0)
	end
	local switch, Paint = Switch(row, 34, 18)
	switch:SetPoint("RIGHT", -10, 0)
	row:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		Paint()
		Click()
	end)
	row.Refresh = function()
		row:SetChecked(get())
		Paint()
	end
	row.setting = text
	table.insert(page.controls, row)
	return y
end

local function Slider(page, y, text, low, high, step, get, set)
	local row
	row, y = Row(page, y, "Frame", text, PAGE_WIDTH - 236)
	local value = Text(row, "GameFontHighlight", LIGHT)
	value:SetPoint("RIGHT", -10, 0)
	value:SetWidth(40)
	value:SetJustifyH("RIGHT")
	local slider = CreateFrame("Slider", nil, row)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(150, 18)
	slider:SetPoint("RIGHT", -58, 0)
	slider:EnableMouse(true)
	local track = Rect(slider, "BACKGROUND", 0.22, 0.25, 0.3)
	track:SetSize(150, 4)
	track:SetPoint("CENTER")
	local thumb = Block(slider, "OVERLAY", 10, 16)
	slider:SetThumbTexture(thumb)
	local fill = Rect(slider, "ARTWORK", unpack(ACCENT))
	fill:SetHeight(4)
	fill:SetPoint("LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")
	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:SetScript("OnValueChanged", function(self, v)
		v = floor(v / step + 0.5) * step
		value:SetText(v)
		if not self.loading then set(v) end
	end)
	slider.Refresh = function()
		slider.loading = true
		slider:SetValue(get())
		value:SetText(get())
		slider.loading = false
	end
	slider.setting = text
	table.insert(page.controls, slider)
	return y
end

-- One of a few values, with arrows to go through them: { { value, text, font =, icon = }, ... }
local function Choice(page, y, text, choices, get, set)
	local row
	row, y = Row(page, y, "Frame", text, PAGE_WIDTH - 280, 34)
	local box = CreateFrame("Button", nil, row)
	box:SetSize(250, 26)
	box:SetPoint("RIGHT", -10, 0)
	Rect(box, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
	Highlight(box)
	local value = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	value:SetPoint("LEFT", 26, 0)
	value:SetPoint("RIGHT", -26, 0)
	value:SetWordWrap(false)
	box:SetFontString(value)
	local picture = Icon(box, 16)
	local function Pick(step)
		local at = 1
		for i, c in ipairs(choices) do
			if c[1] == get() then at = i end
		end
		set(choices[(at - 1 + step) % #choices + 1][1])
		box.Refresh()
		Click()
	end
	box:SetScript("OnClick", function() Pick(1) end)
	for _, side in ipairs({ { "LEFT", "<", -1 }, { "RIGHT", ">", 1 } }) do
		local arrow = CreateFrame("Button", nil, box)
		arrow:SetSize(26, 26)
		arrow:SetPoint(side[1])
		local glyph = arrow:CreateFontString(nil, "ARTWORK")
		Fancy(glyph, 15)
		glyph:SetPoint("CENTER")
		glyph:SetText(side[2])
		glyph:SetTextColor(unpack(MUTED))
		arrow:SetScript("OnEnter", function() glyph:SetTextColor(unpack(LIGHT)) end)
		arrow:SetScript("OnLeave", function() glyph:SetTextColor(unpack(MUTED)) end)
		arrow:SetScript("OnClick", function() Pick(side[3]) end)
	end
	box.Refresh = function()
		for _, c in ipairs(choices) do
			if c[1] == get() then
				-- A font choice is written in that font
				ns.UseFont(value, c.font, c.font and 14 or 13)
				box:SetText(c[2])
				picture:SetShown(c.icon ~= nil)
				if c.icon then
					picture:SetTexture(c.icon)
					picture:ClearAllPoints()
					picture:SetPoint("RIGHT", value, "CENTER", -floor((value:GetStringWidth() or 0) / 2) - 5, 0)
				end
			end
		end
	end
	box.setting = text
	table.insert(page.controls, box)
	return y
end

local function PickColor(color, changed)
	local old = { r = color.r, g = color.g, b = color.b }
	local function apply()
		color.r, color.g, color.b = ColorPickerFrame:GetColorRGB()
		changed()
	end
	local function cancel()
		color.r, color.g, color.b = old.r, old.g, old.b
		changed()
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({ r = color.r, g = color.g, b = color.b, swatchFunc = apply, cancelFunc = cancel })
	else
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func, ColorPickerFrame.cancelFunc = apply, cancel
		ColorPickerFrame:SetColorRGB(color.r, color.g, color.b)
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

-- A row with a square of colour on the right: click it to pick another
local function Swatch(page, y, text, color, changed)
	local row
	row, y = Row(page, y, "Button", text, PAGE_WIDTH - 66)
	Highlight(row)
	local edge = Rect(row, "ARTWORK", 0, 0, 0, 1)
	edge:SetSize(36, 20)
	edge:SetPoint("RIGHT", -10, 0)
	local square = Rect(row, "OVERLAY", color.r, color.g, color.b, 1)
	square:SetSize(34, 18)
	square:SetPoint("CENTER", edge)
	row.Refresh = function() square:SetColorTexture(color.r, color.g, color.b, 1) end
	row:SetScript("OnClick", function()
		Click()
		PickColor(color, function()
			changed()
			row.Refresh()
		end)
	end)
	row.setting = text
	table.insert(page.controls, row)
	return y
end

-- A row that does something when you click it, its word on the right
local function Action(page, y, text, word, run)
	local row
	row, y = Row(page, y, "Button", text, PAGE_WIDTH - 130)
	Highlight(row)
	local label = Text(row, "GameFontHighlight", LIGHT)
	label:SetPoint("RIGHT", -10, 0)
	label:SetJustifyH("RIGHT")
	label:SetText(word)
	row:SetScript("OnClick", function()
		Click()
		run()
	end)
	row.Refresh = function() end
	row.setting = text
	table.insert(page.controls, row)
	return y
end

-- The range display as it will look, one sample per state: click one to change its colour
local SAMPLES = { melee = { 0, 5, 3 }, shock = { 5, 20, 12 }, ranged = { 20, 25, 22 }, far = { 25, 30, 28 },
	out = { 35, 40, 37 } }
local SAMPLE_ORDER = { "melee", "shock", "ranged", "far", "out" }

local function Preview(page, y, changed)
	local range = ns.db.range
	local card = CreateFrame("Frame", nil, page)
	card:SetSize(PAGE_WIDTH - 20, 96)
	card:SetPoint("TOPLEFT", 10, y - 4)
	Rect(card, "BACKGROUND", 0, 0, 0, 0.35):SetAllPoints()
	local hint = Text(card, "GameFontHighlightSmall", MUTED)
	hint:SetPoint("BOTTOM", 0, 6)
	hint:SetText(L.PREVIEW_HINT)
	for _, state in ipairs(SAMPLE_ORDER) do
		local s = SAMPLES[state]
		local sample = CreateFrame("Button", nil, card)
		Highlight(sample, 0.06)
		local glow = sample:CreateTexture(nil, "BACKGROUND")
		local glowReady = glow:SetTexture(ns.GLOW) ~= false
		glow:SetBlendMode("ADD")
		glow:SetPoint("CENTER", sample, "CENTER", 0, 8)
		local square = sample:CreateTexture(nil, "ARTWORK")
		local number = sample:CreateFontString(nil, "ARTWORK")
		local unit = sample:CreateFontString(nil, "ARTWORK")
		local caption = Text(sample, "GameFontHighlightSmall", MUTED)
		caption:SetPoint("BOTTOM", 0, 4)
		caption:SetText(L.RANGE[state])
		sample.number, sample.unit, sample.glow = number, unit, glow
		sample.Refresh = function()
			local row, place = SAMPLE_ORDER, nil
			for i, key in ipairs(row) do
				if key == state then place = i end
			end
			local cell = (PAGE_WIDTH - 20) / #row
			sample:SetSize(cell - 8, 70)
			sample:ClearAllPoints()
			sample:SetPoint("TOPLEFT", (place - 1) * cell + 4, -4)
			local c = range.colors[state]
			local size = min(range.textSize, 22)
			local font = ns.FONTS[range.font]
			ns.UseFont(number, font, size, "THICKOUTLINE")
			ns.UseFont(unit, font, max(floor(size * 0.5), 8), "OUTLINE")
			number:SetText(ns.RangeNumber(s[1], s[2], s[3]))
			unit:SetText(range.units == "meters" and L.METERS or L.YARDS)
			number:SetTextColor(c.r, c.g, c.b)
			unit:SetTextColor(c.r, c.g, c.b)
			square:SetColorTexture(c.r, c.g, c.b)
			-- Text, a colour square or both, centred together
			local showText, showSquare = range.style ~= "icon", range.style ~= "text"
			number:SetShown(showText)
			unit:SetShown(showText)
			square:SetShown(showSquare)
			local side = floor(size * 0.7)
			local width = (showSquare and side or 0) + (showSquare and showText and 6 or 0)
				+ (showText and (number:GetStringWidth() or 0) + 3 + (unit:GetStringWidth() or 0) or 0)
			local x = -width / 2
			square:SetSize(side, side)
			square:ClearAllPoints()
			square:SetPoint("LEFT", sample, "CENTER", x, 8)
			if showSquare then x = x + side + 6 end
			number:ClearAllPoints()
			number:SetPoint("LEFT", sample, "CENTER", x, 8)
			unit:ClearAllPoints()
			unit:SetPoint("BOTTOMLEFT", number, "BOTTOMRIGHT", 3, 2)
			glow:SetShown(state == "far" and range.farGlow and glowReady)
			glow:SetVertexColor(c.r, c.g, c.b, 0.7)
			glow:SetSize(width + size * 2, size * 2.4)
		end
		sample:SetScript("OnClick", function() PickColor(range.colors[state], changed) end)
		sample.setting = L.RANGE[state]
		table.insert(page.controls, sample)
	end
	return y - 108
end

-- Pages and the menu

local function UpdateScrollBar()
	local range, height = scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0
	if range < 1 or height < 1 then
		scrollBar:Hide()
		return
	end
	local thumb = max(height * height / (height + range), 30)
	scrollBar.thumb:SetHeight(thumb)
	scrollBar.thumb:ClearAllPoints()
	scrollBar.thumb:SetPoint("TOP", 0, -(scroll:GetVerticalScroll() or 0) / range * (height - thumb))
	scrollBar:Show()
end

local function NewPage(key, title, icon, coords)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(PAGE_WIDTH, 10)
	page:Hide()
	page.controls = {}
	page.key = key
	pages[#pages + 1] = page
	local tab = CreateFrame("Button", nil, window)
	tab:SetSize(SIDE, 38)
	tab:SetPoint("TOPLEFT", 0, -TOP - 12 - (#pages - 1) * 40)
	Highlight(tab)
	tab.selected = Rect(tab, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.18)
	tab.selected:SetAllPoints()
	tab.bar = Rect(tab, "ARTWORK", unpack(ACCENT))
	tab.bar:SetPoint("TOPLEFT")
	tab.bar:SetPoint("BOTTOMLEFT")
	tab.bar:SetWidth(3)
	tab.icon = Icon(tab, 22, icon, coords)
	tab.icon:SetPoint("LEFT", 18, 0)
	tab.label = tab:CreateFontString(nil, "ARTWORK")
	Fancy(tab.label, 15)
	tab.label:SetPoint("LEFT", tab.icon, "RIGHT", 10, 0)
	tab.label:SetText(title)
	tab:SetScript("OnClick", function()
		ns.ShowOptionsPage(key)
		Click()
	end)
	tab.key = key
	tabs[#tabs + 1] = tab
	return page, -4
end

-- The page is as tall as what's on it, so the window scrolls when it doesn't fit
local function Done(page, y)
	page:SetHeight(-y + 12)
end

function ns.ShowOptionsPage(key)
	for i, page in ipairs(pages) do
		local on = page.key == key
		local tab = tabs[i]
		page:SetShown(on)
		tab.selected:SetShown(on)
		tab.bar:SetShown(on)
		tab.label:SetTextColor(unpack(on and TEXT or MUTED))
		if on then
			scroll:SetScrollChild(page)
			scroll:SetVerticalScroll(0)
			for _, control in ipairs(page.controls) do control.Refresh() end
		end
	end
	window.page = key
	UpdateScrollBar()
end

local function RefreshPage(key)
	for _, page in ipairs(pages) do
		if page.key == key and page:IsShown() then
			for _, control in ipairs(page.controls) do control.Refresh() end
		end
	end
end
ns.RefreshOptionsPage = RefreshPage

local function BuildWindow()
	window = CreateFrame("Frame", "ShamanGodOptions", UIParent)
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	table.insert(UISpecialFrames, "ShamanGodOptions") -- Escape closes it

	local edge = Rect(window, "BACKGROUND", 0, 0, 0, 0.9, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	Rect(window, "BACKGROUND", 0.06, 0.07, 0.09, 0.97, -7):SetAllPoints()
	local side = Rect(window, "BACKGROUND", 0.04, 0.05, 0.07, 0.98, -6)
	side:SetPoint("TOPLEFT")
	side:SetPoint("BOTTOMLEFT")
	side:SetWidth(SIDE)
	local head = Rect(window, "BACKGROUND", 0.04, 0.05, 0.07, 0.98, -6)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(TOP)
	local headLine = Rect(window, "ARTWORK", ACCENT[1], ACCENT[2], ACCENT[3], 0.5)
	headLine:SetPoint("TOPLEFT", 0, -TOP)
	headLine:SetPoint("TOPRIGHT", 0, -TOP)
	headLine:SetHeight(1)
	local sideLine = Rect(window, "ARTWORK", 1, 1, 1, 0.06)
	sideLine:SetPoint("TOPLEFT", SIDE, -TOP - 1)
	sideLine:SetPoint("BOTTOMLEFT", SIDE, 0)
	sideLine:SetWidth(1)

	local logo = window:CreateTexture(nil, "ARTWORK")
	logo:SetSize(38, 38)
	logo:SetPoint("TOPLEFT", 16, -11)
	logo:SetTexture("Interface\\AddOns\\ShamanGod\\media\\icon")
	local title = window:CreateFontString(nil, "ARTWORK")
	Fancy(title, 22)
	title:SetTextColor(unpack(TEXT))
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -1)
	title:SetText("ShamanGod")
	local GetMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local version = GetMetadata and GetMetadata(addonName, "Version")
	local subtitle = Text(window, "GameFontHighlightSmall", MUTED)
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
	subtitle:SetText(version and L.SUBTITLE .. "  ·  v" .. version or L.SUBTITLE)

	local close = CreateFrame("Button", nil, window)
	close:SetSize(32, 32)
	close:SetPoint("TOPRIGHT", -12, -14)
	Highlight(close, 0.08)
	local cross = close:CreateFontString(nil, "ARTWORK")
	cross:SetFont(GameFontNormal:GetFont(), 22, "")
	cross:SetPoint("CENTER", 0, 1)
	cross:SetText("×")
	cross:SetTextColor(unpack(MUTED))
	close:SetScript("OnEnter", function() cross:SetTextColor(1, 0.4, 0.35) end)
	close:SetScript("OnLeave", function() cross:SetTextColor(unpack(MUTED)) end)
	close:SetScript("OnClick", function() window:Hide() end)

	scroll = CreateFrame("ScrollFrame", nil, window)
	scroll:SetPoint("TOPLEFT", SIDE + 16, -TOP - 8)
	scroll:SetPoint("BOTTOMRIGHT", -24, 10)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(min(max((self:GetVerticalScroll() or 0) - delta * 40, 0), range))
		UpdateScrollBar()
	end)
	scroll:SetScript("OnScrollRangeChanged", UpdateScrollBar)
	scrollBar = CreateFrame("Frame", nil, window)
	scrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 10, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 10, 0)
	scrollBar:SetWidth(4)
	Rect(scrollBar, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
	scrollBar.thumb = Rect(scrollBar, "ARTWORK", LIGHT[1], LIGHT[2], LIGHT[3], 0.6)
	scrollBar.thumb:SetWidth(4)
	scrollBar:Hide()
end

-- A hint under a section: muted, as wide as the page
local function Hint(page, y, text)
	local hint = Text(page, "GameFontHighlightSmall", MUTED)
	hint:SetPoint("TOPLEFT", 10, y - 6)
	hint:SetWidth(PAGE_WIDTH - 20)
	hint:SetText(text)
	return y - 16 - ceil(hint:GetStringHeight() or 14)
end

local function Build()
	local db = ns.db
	BuildWindow()

	-- Reminders: your shield, your weapon's imbue, the mana bar and the trainer
	local buffs = db.buffs
	local shields, imbues = ns.SHIELDS, ns.IMBUES
	local page, y = NewPage("buffs", L.TAB_BUFFS, SpellIcon(shields.lightning[1], "Interface\\Icons\\Spell_Nature_LightningShield"))
	local function Buffs() ns.UpdateBuffs() end
	y = Section(page, y, L.SEC_BUFFS)
	y = Check(page, y, L.OPT_BUFFS_ON, function() return buffs.enabled end, function(v) buffs.enabled = v Buffs() end)
	y = Check(page, y, L.OPT_SHIELD, function() return buffs.shield end, function(v) buffs.shield = v Buffs() end,
		SpellIcon(shields.lightning[1]))
	local shieldChoices = { { "auto", L.CHOICE_AUTO } }
	for _, key in ipairs(ns.SHIELD_ORDER) do
		local id = shields[key][1]
		shieldChoices[#shieldChoices + 1] = { key, SpellName(id) or key, icon = SpellIcon(id) }
	end
	y = Choice(page, y, L.OPT_SHIELD_CHOICE, shieldChoices, function() return buffs.shieldChoice end,
		function(v) buffs.shieldChoice = v Buffs() end)
	y = Check(page, y, L.OPT_WEAPON, function() return buffs.weapon end, function(v) buffs.weapon = v Buffs() end,
		SpellIcon(imbues.flametongue[1]))
	local weaponChoices = { { "auto", L.CHOICE_AUTO } }
	for _, key in ipairs(ns.IMBUE_ORDER) do
		local id = imbues[key][1]
		weaponChoices[#weaponChoices + 1] = { key, SpellName(id) or key, icon = SpellIcon(id) }
	end
	y = Choice(page, y, L.OPT_WEAPON_CHOICE, weaponChoices, function() return buffs.weaponChoice end,
		function(v) buffs.weaponChoice = v Buffs() end)
	y = Slider(page, y, L.OPT_WARN_TIME, 1, 10, 1, function() return buffs.warnMinutes end,
		function(v) buffs.warnMinutes = v Buffs() end)
	y = Check(page, y, L.OPT_IN_COMBAT, function() return buffs.combat end, function(v) buffs.combat = v Buffs() end)
	y = Check(page, y, L.OPT_CLICK, function() return buffs.click end, function(v) buffs.click = v Buffs() end)
	y = Hint(page, y, L.BUFFS_HINT)
	y = Section(page, y, L.SEC_REAGENTS)
	y = Check(page, y, format(L.OPT_REAGENTS, SpellName(1225503) or "Reagent Economy"),
		function() return db.reagents.enabled end, function(v) db.reagents.enabled = v ns.RefreshReagents() Buffs() end,
		"Interface\\Icons\\INV_Jewelry_Talisman_06")
	y = Check(page, y, ns.REAGENT_TEXT.OPT_BUY, function() return db.reagents.buy end, function(v) db.reagents.buy = v end)
	y = Check(page, y, ns.REAGENT_MAP_TEXT.OPT_MAP, function() return db.reagents.map end, function(v) db.reagents.map = v ns.RefreshReagentMap() end)
	y = Hint(page, y, L.REAGENTS_HINT)
	y = Section(page, y, L.SEC_REPAIR)
	y = Check(page, y, L.OPT_REPAIR, function() return db.repair.enabled end,
		function(v) db.repair.enabled = v ns.RefreshRepair() end, "Interface\\Icons\\Trade_BlackSmithing")
	y = Slider(page, y, L.OPT_REPAIR_LOW, 5, 75, 5, function() return db.repair.low end,
		function(v) db.repair.low = v ns.RefreshRepair() end)
	y = Slider(page, y, L.OPT_REPAIR_BAGS, 0, 10, 1, function() return db.repair.bags end,
		function(v) db.repair.bags = v ns.RefreshRepair() end)
	y = Check(page, y, ns.REPAIR_TEXT.OPT_AUTO, function() return db.repair.auto end, function(v) db.repair.auto = v end,
		"Interface\\Icons\\INV_Misc_Coin_02")
	y = Check(page, y, ns.GROUP_NEEDS_TEXT.OPT, function() return db.groupNeeds.enabled end,
		function(v) db.groupNeeds.enabled = v ns.UpdateGroupNeeds() end)
	y = Check(page, y, ns.GROUP_NEEDS_TEXT.OPT_ANYWHERE, function() return db.groupNeeds.anywhere end,
		function(v) db.groupNeeds.anywhere = v ns.UpdateGroupNeeds() end)
	y = Hint(page, y, L.REPAIR_HINT)
	y = Section(page, y, L.SEC_GROUP_BUFFS)
	y = Check(page, y, L.OPT_GROUP_BUFFS, function() return db.groupBuffs.enabled end,
		function(v) db.groupBuffs.enabled = v ns.RefreshGroupBuffs() end, "Interface\\Icons\\Spell_Holy_WordFortitude")
	y = Hint(page, y, L.GROUP_BUFFS_HINT)
	y = Section(page, y, L.SEC_GATHER)
	y = Check(page, y, format(L.OPT_GATHER, SpellName(2383) or "Find Herbs", SpellName(2580) or "Find Minerals"),
		function() return db.gather.enabled end, function(v) db.gather.enabled = v Buffs() end,
		SpellIcon(2580, "Interface\\Icons\\Spell_Nature_Earthquake"))
	local mana = db.mana
	local function ManaChanged()
		ns.StyleMana()
		ns.UpdateMana()
	end
	y = Section(page, y, L.SEC_MANA)
	y = Check(page, y, L.OPT_MANA, function() return mana.enabled end, function(v) mana.enabled = v ManaChanged() end,
		SpellIcon(5675, "Interface\\Icons\\Spell_Nature_ManaRegenTotem"))
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return mana.onlyCombat end,
		function(v) mana.onlyCombat = v ManaChanged() end)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return mana.width end,
		function(v) mana.width = v ManaChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 4, 30, 1, function() return mana.height end,
		function(v) mana.height = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_TEXT, function() return mana.text end, function(v) mana.text = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_TICKS, function() return mana.ticks end, function(v) mana.ticks = v ManaChanged() end)
	y = Check(page, y, L.OPT_MANA_LABEL, function() return mana.label end, function(v) mana.label = v ManaChanged() end)
	y = Swatch(page, y, L.OPT_MANA_WAIT_COLOR, mana.colors.wait, ManaChanged)
	y = Swatch(page, y, L.OPT_MANA_REGEN_COLOR, mana.colors.regen, ManaChanged)
	y = Hint(page, y, L.MANA_HINT)
	local absorb = db.absorb
	local function AbsorbChanged()
		ns.StyleAbsorb()
		ns.UpdateAbsorb()
	end
	y = Section(page, y, L.SEC_ABSORB)
	y = Check(page, y, L.OPT_ABSORB, function() return absorb.enabled end, function(v) absorb.enabled = v AbsorbChanged() end,
		SpellIcon(17543, "Interface\\Icons\\INV_Potion_24"))
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return absorb.width end,
		function(v) absorb.width = v AbsorbChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 6, 40, 1, function() return absorb.height end,
		function(v) absorb.height = v AbsorbChanged() end)
	y = Check(page, y, L.OPT_ABSORB_TEXT, function() return absorb.text end, function(v) absorb.text = v AbsorbChanged() end)
	y = Check(page, y, L.OPT_ABSORB_TIME, function() return absorb.time end, function(v) absorb.time = v AbsorbChanged() end)
	y = Check(page, y, L.OPT_ABSORB_ICON, function() return absorb.icon end, function(v) absorb.icon = v AbsorbChanged() end)
	y = Hint(page, y, L.ABSORB_HINT)
	y = Section(page, y, L.SEC_RESPEC)
	y = Check(page, y, L.OPT_RESPEC, function() return db.respec.enabled end, function(v) db.respec.enabled = v end,
		"Interface\\Icons\\INV_Misc_Coin_01")
	y = Hint(page, y, L.RESPEC_HINT)
	Done(page, y - 10)

	-- Totems
	local totems = db.totems
	local function TotemsChanged() ns.StyleTotems() end
	page, y = NewPage("totems", L.TAB_TOTEMS, SpellIcon(8075, "Interface\\Icons\\Spell_Nature_EarthBindTotem"))
	y = Section(page, y, L.SEC_TOTEMS)
	y = Check(page, y, L.OPT_TOTEMS, function() return totems.enabled end, function(v) totems.enabled = v TotemsChanged() end,
		SpellIcon(3599, "Interface\\Icons\\Spell_Fire_SearingTotem"))
	y = Check(page, y, L.OPT_TOTEMS_TIME, function() return totems.time end, function(v) totems.time = v TotemsChanged() end)
	y = Check(page, y, L.OPT_TOTEMS_FADE, function() return totems.fade end, function(v) totems.fade = v TotemsChanged() end)
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return totems.onlyCombat end,
		function(v) totems.onlyCombat = v TotemsChanged() end)
	y = Slider(page, y, L.OPT_SIZE, 20, 64, 1, function() return totems.size end, function(v) totems.size = v TotemsChanged() end)
	y = Hint(page, y, L.TOTEMS_HINT)
	Done(page, y - 10)

	-- Procs: Clearcasting and Maelstrom Weapon around you. Each change shows the samples a moment
	local procs = db.procs
	local function ProcsChanged(key)
		ns.StyleProcs()
		ns.PeekProcs(key)
	end
	page, y = NewPage("procs", L.TAB_PROCS, SpellIcon(16246, "Interface\\Icons\\Spell_Shadow_ManaBurn"))
	y = Section(page, y, L.SEC_PROCS)
	y = Slider(page, y, L.OPT_PROCS_SIZE, 30, 200, 10, function() return procs.size end,
		function(v) ns.SetProcsSize(v) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_X, -600, 600, 5, function() return (ns.ProcsOffset()) end,
		function(v) ns.MoveProcs(v, select(2, ns.ProcsOffset())) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_Y, -400, 400, 5, function() return select(2, ns.ProcsOffset()) end,
		function(v) ns.MoveProcs((ns.ProcsOffset()), v) ns.PeekProcs() end)
	y = Slider(page, y, L.OPT_PROCS_ALPHA, 20, 100, 5, function() return procs.alpha end,
		function(v) procs.alpha = v ProcsChanged() end)
	y = Slider(page, y, L.OPT_PROCS_CALM, 0, 100, 5, function() return procs.calm end,
		function(v) procs.calm = v ProcsChanged() end)
	y = Check(page, y, L.OPT_PROCS_TIMER, function() return procs.timer end, function(v) procs.timer = v ProcsChanged() end)
	y = Slider(page, y, L.OPT_PROCS_TIMER_SIZE, 12, 40, 1, function() return procs.timerSize end,
		function(v) procs.timerSize = v ProcsChanged() end)
	local hints = {
		clearcasting = L.CLEARCASTING_HINT, maelstrom = L.MAELSTROM_HINT, stormstrike = L.STORMSTRIKE_HINT,
		flurry = L.FLURRY_HINT, devastation = L.DEVASTATION_HINT, swiftness = L.COOLDOWN_HINT,
	}
	local labels = {
		clearcasting = L.OPT_PROC_CLEARCASTING, maelstrom = L.OPT_PROC_MAELSTROM, stormstrike = L.OPT_PROC_STORMSTRIKE,
		flurry = L.OPT_PROC_FLURRY, devastation = L.OPT_PROC_DEVASTATION, mastery = L.OPT_PROC_COOLDOWN,
		farseer = L.OPT_PROC_COOLDOWN, swiftness = L.OPT_PROC_COOLDOWN,
	}
	for _, key in ipairs(ns.PROC_ORDER) do
		local o = procs[key]
		local name = ns.ProcName(key)
		local spell = ns.PROC_SPELLS[key][1]
		y = Section(page, y, name)
		y = Check(page, y, format(labels[key], name), function() return o.enabled end,
			function(v) o.enabled = v ProcsChanged(key) end, SpellIcon(spell))
		y = Swatch(page, y, L.OPT_PROC_COLOR, o.color, function() ProcsChanged(key) end)
		y = Action(page, y, L.OPT_PROC_TEST, L.TRY, function() ns.TestProcs(key) end)
		if hints[key] then y = Hint(page, y, hints[key]) end
	end
	y = Hint(page, y, L.PROCS_HINT)
	local pulse = db.pulse
	local function PulseChanged()
		ns.StylePulse()
		ns.PulseSpell()
	end
	y = Section(page, y, L.SEC_PULSE)
	y = Check(page, y, L.OPT_PULSE, function() return pulse.enabled end,
		function(v) pulse.enabled = v ns.StylePulse() end, "Interface\\Icons\\Spell_Nature_RavenForm")
	for _, s in ipairs(ns.PULSE_SPELLS) do
		local id = s.ids[1]
		y = Check(page, y, SpellName(id) or s.key, function() return pulse.spells[s.key] end,
			function(v) pulse.spells[s.key] = v end, SpellIcon(id))
	end
	y = Check(page, y, L.OPT_PULSE_EARLY, function() return pulse.early end, function(v) pulse.early = v end)
	y = Slider(page, y, L.OPT_PULSE_SIZE, 40, 200, 5, function() return pulse.size end,
		function(v) pulse.size = v PulseChanged() end)
	y = Slider(page, y, L.OPT_PULSE_ALPHA, 20, 100, 5, function() return pulse.alpha end,
		function(v) pulse.alpha = v PulseChanged() end)
	y = Swatch(page, y, L.OPT_PULSE_COLOR, pulse.color, PulseChanged)
	y = Action(page, y, L.OPT_PULSE_TEST, L.TRY, function() ns.PulseSpell() end)
	y = Hint(page, y, L.PULSE_HINT)
	Done(page, y - 10)

	-- Swing timers
	local swing = db.swing
	local function SwingChanged()
		ns.StyleSwing()
		ns.SwingBlizzard()
		ns.TestSwing()
	end
	page, y = NewPage("swing", L.TAB_SWING, SpellIcon(17364, "Interface\\Icons\\Ability_Shaman_Stormstrike"))
	y = Section(page, y, L.SEC_SWING)
	y = Check(page, y, L.OPT_SWING, function() return swing.enabled end, function(v) swing.enabled = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_MAIN, function() return swing.main end, function(v) swing.main = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_OFF, function() return swing.off end, function(v) swing.off = v SwingChanged() end)
	y = Slider(page, y, L.OPT_WIDTH, 60, 400, 5, function() return swing.width end, function(v) swing.width = v SwingChanged() end)
	y = Slider(page, y, L.OPT_HEIGHT, 6, 30, 1, function() return swing.height end, function(v) swing.height = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_ICON, function() return swing.icon end, function(v) swing.icon = v SwingChanged() end)
	y = Check(page, y, L.OPT_SWING_TIME, function() return swing.time end, function(v) swing.time = v SwingChanged() end)
	y = Swatch(page, y, L.OPT_SWING_MAIN_COLOR, swing.colors.main, SwingChanged)
	y = Swatch(page, y, L.OPT_SWING_OFF_COLOR, swing.colors.off, SwingChanged)
	y = Check(page, y, L.OPT_SWING_BLIZZARD, function() return swing.hideBlizzard end,
		function(v) swing.hideBlizzard = v SwingChanged() end)
	y = Action(page, y, L.OPT_SWING_TEST, L.TRY, ns.TestSwing)
	y = Hint(page, y, L.SWING_HINT)
	Done(page, y - 10)

	-- Range
	local range = db.range
	local function RangeChanged()
		ns.StyleRange()
		ns.UpdateRange()
		RefreshPage("range") -- the preview follows
	end
	page, y = NewPage("range", L.TAB_RANGE, SpellIcon(ns.RANGE_SPELLS.bolt, "Interface\\Icons\\Spell_Nature_Lightning"))
	y = Preview(page, y, RangeChanged)
	y = Section(page, y, L.SEC_DISTANCE)
	y = Check(page, y, L.OPT_RANGE_ON, function() return range.enabled end, function(v) range.enabled = v RangeChanged() end)
	y = Check(page, y, L.OPT_ONLY_COMBAT, function() return range.onlyCombat end, function(v) range.onlyCombat = v RangeChanged() end)
	y = Check(page, y, L.OPT_SHOW_STATE, function() return range.showState end, function(v) range.showState = v RangeChanged() end)
	y = Check(page, y, L.OPT_FAR, function() return range.farGlow end, function(v) range.farGlow = v RangeChanged() end)
	y = Section(page, y, L.SEC_LOOK)
	y = Choice(page, y, L.OPT_DISPLAY, { { "number", L.DISPLAY.number }, { "bracket", L.DISPLAY.bracket } },
		function() return range.display end, function(v) range.display = v RangeChanged() end)
	y = Choice(page, y, L.OPT_UNITS, { { "yards", L.UNITS.yards }, { "meters", L.UNITS.meters } },
		function() return range.units end, function(v) range.units = v RangeChanged() end)
	y = Choice(page, y, L.OPT_FONT, {
		{ "fredoka", L.FONTS.fredoka, font = ns.FONTS.fredoka },
		{ "changa", L.FONTS.changa, font = ns.FONTS.changa },
		{ "game", L.FONTS.game },
	}, function() return range.font end, function(v) range.font = v RangeChanged() end)
	y = Choice(page, y, L.OPT_STYLE, { { "text", L.STYLE.text }, { "icon", L.STYLE.icon }, { "both", L.STYLE.both } },
		function() return range.style end, function(v) range.style = v RangeChanged() end)
	y = Choice(page, y, L.OPT_POSITION, { { "plate", L.POSITION.plate }, { "free", L.POSITION.free } },
		function() return range.anchor end, function(v) range.anchor = v RangeChanged() end)
	y = Choice(page, y, L.OPT_PLATE_SIDE, {
		{ "top", L.PLATE_SIDE.top }, { "bottom", L.PLATE_SIDE.bottom },
		{ "left", L.PLATE_SIDE.left }, { "right", L.PLATE_SIDE.right },
	}, function() return range.plateSide end, function(v) range.plateSide = v RangeChanged() end)
	y = Slider(page, y, L.OPT_PLATE_GAP, -20, 60, 1, function() return range.plateGap end,
		function(v) range.plateGap = v RangeChanged() end)
	y = Slider(page, y, L.OPT_SIZE, 12, 48, 1, function() return range.textSize end, function(v) range.textSize = v RangeChanged() end)
	Done(page, y)

	-- Your target: the timers of your shocks, and when to interrupt
	local debuffs = db.debuffs
	local function DebuffsChanged() ns.RefreshAll() end
	page, y = NewPage("target", L.TAB_TARGET, SpellIcon(8050, "Interface\\Icons\\Spell_Fire_FlameShock"))
	y = Section(page, y, L.SEC_DEBUFFS)
	y = Check(page, y, L.OPT_DEBUFFS, function() return debuffs.enabled end, function(v) debuffs.enabled = v DebuffsChanged() end)
	for _, e in ipairs(ns.DEBUFF_EFFECTS) do
		local id = e.spells[1]
		y = Check(page, y, SpellName(id) or e.key, function() return debuffs[e.key] end,
			function(v) debuffs[e.key] = v DebuffsChanged() end, SpellIcon(id))
	end
	y = Check(page, y, L.OPT_DEBUFFS_TIME, function() return debuffs.time end, function(v) debuffs.time = v DebuffsChanged() end)
	y = Slider(page, y, L.OPT_SIZE, 14, 40, 1, function() return debuffs.size end, function(v) debuffs.size = v DebuffsChanged() end)
	y = Hint(page, y, L.DEBUFFS_HINT)
	local interrupt = db.interrupt
	y = Section(page, y, L.SEC_INTERRUPT)
	y = Check(page, y, format(L.OPT_INTERRUPT, SpellName(8042) or "Earth Shock"), function() return interrupt.enabled end,
		function(v) interrupt.enabled = v ns.UpdateInterrupt() end, SpellIcon(8042))
	y = Hint(page, y, L.INTERRUPT_HINT)
	Done(page, y - 10)

	-- Aggro
	page, y = NewPage("threat", L.TAB_THREAT, "Interface\\Icons\\Ability_Warrior_Challange")
	y = Section(page, y, L.SEC_THREAT)
	y = Check(page, y, L.OPT_THREAT, function() return range.threat end, function(v) range.threat = v ns.UpdateThreat() end)
	y = Slider(page, y, L.OPT_THREAT_PCT, 50, 100, 5, function() return range.threatPct end, function(v) range.threatPct = v ns.UpdateThreat() end)
	y = Hint(page, y, L.THREAT_HINT)
	Done(page, y - 10)

	-- At the foot of the menu: moving the displays and the minimap button
	local unlock = CreateFrame("Button", nil, window)
	unlock:SetSize(SIDE - 28, 30)
	unlock:SetPoint("BOTTOMLEFT", 14, 46)
	Rect(unlock, "BACKGROUND", ACCENT[1], ACCENT[2], ACCENT[3], 0.18):SetAllPoints()
	Highlight(unlock, 0.08)
	local unlockText = unlock:CreateFontString(nil, "ARTWORK")
	Fancy(unlockText, 13)
	unlockText:SetTextColor(unpack(LIGHT))
	unlock:SetFontString(unlockText)
	unlock:SetScript("OnClick", function()
		ns.SetUnlocked(not ns.unlocked)
		unlock:SetText(ns.unlocked and L.LOCK or L.UNLOCK)
	end)
	window.unlockButton = unlock
	local minimap = CreateFrame("CheckButton", nil, window)
	minimap:SetSize(SIDE - 20, 26)
	minimap:SetPoint("BOTTOMLEFT", 10, 12)
	Highlight(minimap)
	local switch, Paint = Switch(minimap, 28, 16)
	switch:SetPoint("LEFT", 4, 0)
	local minimapLabel = Text(minimap, "GameFontHighlightSmall", MUTED)
	minimapLabel:SetPoint("LEFT", switch, "RIGHT", 8, 0)
	minimapLabel:SetPoint("RIGHT", -4, 0)
	minimapLabel:SetText(L.OPT_MINIMAP_BUTTON)
	minimap:SetScript("OnClick", function(self)
		db.minimapButton.hide = not self:GetChecked()
		ns.UpdateMinimapButton()
		Paint()
		Click()
	end)
	window.minimapCheck = minimap
	window:SetScript("OnShow", function()
		minimap:SetChecked(not db.minimapButton.hide)
		Paint()
		unlock:SetText(ns.unlocked and L.LOCK or L.UNLOCK)
	end)
	window:Hide()
end

function ns.ToggleOptions(key)
	if not window then Build() end
	if window:IsShown() and not key then
		window:Hide()
		return
	end
	window:Show()
	ns.ShowOptionsPage(key or window.page or "buffs")
end

-- For the tests
function ns.OptionsWindow()
	return window, pages
end

ns.commands.options = function() ns.ToggleOptions() end
ns.commands.opciones = ns.commands.options
ns.commands.config = ns.commands.options
