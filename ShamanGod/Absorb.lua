local _, ns = ...
local L = ns.L

-- What's left of a shield on you, MageGod's barrier bar. The shaman has no shield of their own in
-- Forever (no Earth Shield; Water Shield gives mana), so it's the protection potions, each in its
-- school's colour, a priest's Power Word: Shield, and every other class's shield should one land on
-- you (the same table as MageGod's and WarlockGod's). Forever hides how much a shield absorbs, but
-- lets the addon hand it to a bar and its text, which the game fills in itself. The bar starts full
-- at what the shield absorbs as it goes on, and goes when it ends. The game only gives the total of
-- every shield on you: with two at once the bar shows both, in the colour of the last one
local SHIELDS = {
	-- The protection potions, two minutes each: by their numbers only, as other buffs share their
	-- names (a priest's Shadow Protection)
	{ key = "fire", ids = { 7233, 17543 }, seconds = 120, potion = true },
	{ key = "frost", ids = { 7239, 17544 }, seconds = 120, potion = true },
	{ key = "nature", ids = { 7254, 17546 }, seconds = 120, potion = true },
	{ key = "shadow", ids = { 7242, 17548 }, seconds = 120, potion = true },
	{ key = "arcane", ids = { 17549 }, seconds = 120, potion = true },
	{ key = "holy", ids = { 7245, 17545 }, seconds = 120, potion = true },
	-- Cast on you by a priest: the bar only sees it when the game lets it read your buffs
	{ key = "powerWord", ids = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 }, seconds = 30 },
	-- The mage's and the warlock's own: the family knows them all
	{ key = "barrier", ids = { 11426, 13031, 13032, 13033 }, seconds = 60 }, -- Ice Barrier
	{ key = "manaShield", ids = { 1463, 8494, 8495, 10191, 10192, 10193 }, seconds = 60 },
	{ key = "fireWard", ids = { 543, 8457, 8458, 10223, 10225 }, seconds = 30 },
	{ key = "frostWard", ids = { 6143, 8461, 8462, 10177, 28609 }, seconds = 30 },
	{ key = "ward", ids = { 6229, 11739, 11740, 28610 }, seconds = 30 }, -- Shadow Ward
	{ key = "sacrifice", ids = { 7812, 19438, 19440, 19441, 19442, 19443 }, seconds = 30 }, -- a Voidwalker's
}
ns.ABSORB_SHIELDS = SHIELDS
local UNKNOWN_TIME = 60 -- a shield the addon can't tell: a minute until the game says otherwise
local DEFAULT_POINT = { "CENTER", "CENTER", 0, -134 } -- over the mana bar
local shieldById, shieldByName = {}, {}
for _, shield in ipairs(SHIELDS) do
	for _, id in ipairs(shield.ids) do shieldById[id] = shield end
end

local db, bar
local ends = 0 -- GetTime() when the shield runs out
local full -- what it absorbed at the start: may be hidden
local current -- the shield the bar shows: its colour

local function Absorbs()
	return UnitGetTotalAbsorbs and UnitGetTotalAbsorbs("player")
end

local function AurasHidden()
	return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
end

local function LearnNames()
	wipe(shieldByName)
	for _, shield in ipairs(SHIELDS) do
		local name = not shield.potion and ns.SpellName(shield.ids[1])
		if name then shieldByName[name] = shield end
	end
end

local function Paint()
	local c = current and db.colors[current.key] or db.colors.powerWord
	bar.status:SetStatusBarColor(c.r, c.g, c.b)
end

-- How long the shield has left, from your buffs when the game shows them
local function Left(id, name)
	if AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) or ns.IsSecret(aura.name) then return end
		if aura.spellId == id or aura.name == name then
			local expires = aura.expirationTime
			if type(expires) == "number" and not ns.IsSecret(expires) and expires > 0 then return expires - GetTime() end
			return
		end
	end
end

local function Start(id, name, shield)
	local amount = Absorbs()
	if not ns.IsSecret(amount) and amount == nil then return end
	current = shield
	full = amount
	ends = GetTime() + (Left(id, name) or shield.seconds)
	bar.icon:SetTexture(ns.SpellIcon(id))
	bar.status:SetMinMaxValues(0, amount)
	Paint()
	ns.UpdateAbsorb()
end

-- A potion drunk (or a shield cast): the bar starts a moment later, once the game has put it on you
local function Cast(spellID)
	local name = ns.SpellName(spellID)
	local shield = shieldById[spellID] or name and shieldByName[name]
	if not shield then return end
	C_Timer.After(0.2, function() Start(spellID, name, shield) end)
end

-- A shield the addon didn't see go on (a priest's): which one, when the game shows your buffs
local function Identify()
	if AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) or ns.IsSecret(aura.name) or ns.IsSecret(aura.spellId) then return end
		local shield = shieldById[aura.spellId] or shieldByName[aura.name]
		if shield then
			current = shield
			bar.icon:SetTexture(ns.SpellIcon(aura.spellId or shield.ids[1]))
			local expires = aura.expirationTime
			if type(expires) == "number" and not ns.IsSecret(expires) and expires > 0 then ends = expires end
			Paint()
			return shield
		end
	end
end

function ns.StyleAbsorb()
	if not bar then return end
	bar:SetSize(db.width, db.height)
	local px = ns.OnePixel(bar)
	bar.edge:ClearAllPoints()
	bar.edge:SetPoint("TOPLEFT", -px, px)
	bar.edge:SetPoint("BOTTOMRIGHT", px, -px)
	-- The shield's icon on its own square tag against the bar's left end, as MP5 sits by the mana
	-- bar: their black edges one line between them
	bar.tag:SetSize(db.height, db.height)
	bar.tag:ClearAllPoints()
	bar.tag:SetPoint("RIGHT", bar, "LEFT", -px, 0)
	bar.tagEdge:ClearAllPoints()
	bar.tagEdge:SetPoint("TOPLEFT", -px, px)
	bar.tagEdge:SetPoint("BOTTOMRIGHT", px, -px)
	bar.tag:SetShown(db.icon)
	Paint()
	local size = max(floor(db.height * 0.9), 10)
	ns.ThinFont(bar.text, size)
	ns.ThinFont(bar.time, size)
end

function ns.UpdateAbsorb()
	if not bar then return end
	if ns.unlocked and ns.IsShaman() then
		-- A sample to drag and size: a fire potion
		current = SHIELDS[1]
		Paint()
		bar.icon:SetTexture(ns.SpellIcon(SHIELDS[1].ids[2]))
		bar.status:SetMinMaxValues(0, 1950)
		bar.status:SetValue(1300)
		bar.text:SetText(db.text and "1300" or "")
		bar.time:SetText(db.time and "1:42" or "")
		bar:SetShown(db.enabled)
		return
	end
	local now = GetTime()
	local amount = Absorbs()
	-- A hidden value can't even be compared with nil: ask first
	local hidden = ns.IsSecret(amount)
	local on = db.enabled and ns.IsShaman() and (hidden or amount ~= nil) and now < ends
	-- When the game lets the addon read it: gone at nothing, and a shield it didn't see go on (a
	-- priest's) shows too
	if not hidden and amount ~= nil then
		if amount <= 0 then
			on, ends = false, 0
		elseif db.enabled and ns.IsShaman() then
			if now >= ends then
				current = nil
				Identify()
				-- The time its buff gives, else a minute
				if ends <= now then ends = now + UNKNOWN_TIME end
				full = amount
				bar.status:SetMinMaxValues(0, amount)
				Paint()
			elseif not ns.IsSecret(full) and full and amount > full then
				full = amount
				bar.status:SetMinMaxValues(0, amount)
			end
			on = true
		end
	end
	if not on then
		bar:Hide()
		return
	end
	bar.status:SetValue(amount)
	if db.text then bar.text:SetFormattedText("%d", amount) else bar.text:SetText("") end
	-- A potion's two minutes as 2:00, the rest in seconds
	local left = ceil(ends - now)
	bar.time:SetText(db.time and (left >= 100 and ns.Clock(left) or format("%d", left)) or "")
	bar:Show()
end

-- For the tests
function ns.AbsorbState()
	return { bar = bar, current = current, ends = ends }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.absorb
		bar = CreateFrame("Frame", "ShamanGodAbsorb", UIParent)
		bar:SetSize(db.width, db.height)
		bar:Hide()
		-- Flat and square, like the mana bar: a plain fill on a dark back, a black edge one screen
		-- pixel thin, and thin letters with a shadow
		bar.edge = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		bar.edge:SetColorTexture(0, 0, 0, 1)
		bar.status = CreateFrame("StatusBar", nil, bar)
		bar.status:SetAllPoints()
		bar.status:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		local back = bar.status:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0.02, 0.04, 0.09, 0.8)
		bar.text = bar.status:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.text:SetPoint("CENTER")
		bar.time = bar.status:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.time:SetPoint("RIGHT", -3, 0)
		bar.time:SetTextColor(0.8, 0.92, 1)
		for _, text in ipairs({ bar.text, bar.time }) do
			text:SetShadowOffset(1, -1)
			text:SetShadowColor(0, 0, 0, 1)
		end
		bar.tag = CreateFrame("Frame", nil, bar)
		bar.tagEdge = bar.tag:CreateTexture(nil, "BACKGROUND", nil, -1)
		bar.tagEdge:SetColorTexture(0, 0, 0, 1)
		bar.icon = bar.tag:CreateTexture(nil, "ARTWORK")
		bar.icon:SetAllPoints()
		bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		bar.icon:SetTexture(ns.SpellIcon(SHIELDS[1].ids[2]))
		LearnNames()
		ns.StyleAbsorb()
		ns.Movable(bar, "absorb", DEFAULT_POINT, L.ABSORB_NAME)
		table.insert(ns.refreshers, function() ns.StyleAbsorb() ns.UpdateAbsorb() end)
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		pcall(self.RegisterUnitEvent, self, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
		self:RegisterEvent("SPELLS_CHANGED")
		pcall(self.RegisterEvent, self, "UI_SCALE_CHANGED")
		pcall(self.RegisterEvent, self, "DISPLAY_SIZE_CHANGED")
		-- The seconds tick on their own
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.25 then return end
			since = 0
			ns.UpdateAbsorb()
		end)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		Cast(spellID)
	elseif event == "SPELLS_CHANGED" then
		LearnNames()
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		ns.StyleAbsorb() -- a screen pixel is another size now
	else
		ns.UpdateAbsorb()
	end
end)
