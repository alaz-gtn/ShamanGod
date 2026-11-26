local _, ns = ...
local L = ns.L

-- Interrupt now: when your target is casting and Earth Shock is ready and in reach, its icon beside
-- the target's nameplate, with the word under it. In combat Forever hides what the target casts
-- (UnitCastingInfo gives secrets), but not that it's casting: the cast bar's number never is. Whether
-- the cast can be interrupted may be hidden too: then the game itself shows or hides the warning
-- (SetAlphaFromBoolean). Earth Shock's cooldown is shared with your other shocks; whether it's
-- running can be read in combat
local EARTH_SHOCK = { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 175 }
local SIZE = 30 -- as the family's (MageGod, WarlockGod): 36 was too big
local POLL = 0.1

local db, frame, spot, spell, spellName

local function Resolve()
	spell, spellName = nil, nil
	for _, id in ipairs(EARTH_SHOCK) do
		local known = IsPlayerSpell and IsPlayerSpell(id)
		if not ns.IsSecret(known) and known then spell = id end
	end
	if not spell and ns.Knows({ EARTH_SHOCK[1] }) then spell = EARTH_SHOCK[1] end
	spellName = spell and ns.SpellName(spell)
end

-- Is the target casting? And may it be interrupted: true, false, or the game's secret
local function Casting()
	for _, read in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		if read then
			local name, _, _, _, _, _, a, b, c, d, e = read("target")
			-- notInterruptible and the cast bar's number sit in different places for the two
			local notInterruptible, castBarID
			if read == UnitCastingInfo then notInterruptible, castBarID = b, d else notInterruptible, castBarID = a, e end
			local secret = ns.IsSecret(name)
			if secret or name ~= nil or castBarID ~= nil then
				if ns.IsSecret(notInterruptible) then return true, notInterruptible end
				return true, not notInterruptible
			end
		end
	end
	return false
end

-- Earth Shock ready: not cooling down, or only for the global cooldown. nil when the game won't say
local function Ready()
	local info = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spell)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if ns.IsSecret(active) then return nil end
	if active == nil then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 1.6
	end
	if not active then return true end
	local gcd = info.isOnGCD
	if gcd ~= nil and not ns.IsSecret(gcd) then return gcd and true or false end
	local duration = info.duration
	if duration ~= nil and not ns.IsSecret(duration) then return duration <= 1.6 end
	return false
end

-- In reach of Earth Shock: false only when the game says so
local function InReach()
	local hit
	if C_Spell and C_Spell.IsSpellInRange then hit = C_Spell.IsSpellInRange(spellName, "target")
	elseif IsSpellInRange then hit = IsSpellInRange(spellName, "target") end
	if ns.IsSecret(hit) then return true end
	return not (hit == false or hit == 0)
end

local function Anchor()
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
	if ns.unlocked then plate = nil end
	if frame.plate == plate and frame.placed then return end
	frame.plate, frame.placed = plate, true
	frame:ClearAllPoints()
	if plate and not plate:IsForbidden() then
		frame:SetPoint("LEFT", ns.PlateBar(plate), "RIGHT", 8, 0)
	else
		frame:SetPoint("CENTER", spot)
	end
end

-- interruptible: true or false, or the game's secret "not interruptible"
local function Show(interruptible)
	Anchor()
	frame.icon:SetTexture(ns.SpellIcon(spell or EARTH_SHOCK[1]))
	-- Whether it can be interrupted: as the game says, even when it keeps it from the addon
	if ns.IsSecret(interruptible) then
		frame.inner:SetAlpha(1)
		pcall(frame.inner.SetAlphaFromBoolean, frame.inner, interruptible, 0, 255)
	else
		frame.inner:SetAlpha(interruptible and 1 or 0)
	end
	frame:Show()
end

function ns.UpdateInterrupt()
	if not frame then return end
	if ns.unlocked and ns.IsShaman() then
		frame.placed = nil
		Show(db.enabled)
		if not db.enabled then frame:Hide() end
		return
	end
	if not (db.enabled and ns.IsShaman() and spell and UnitExists("target")) then
		frame:Hide()
		return
	end
	local hostile, dead = UnitCanAttack("player", "target"), UnitIsDead("target")
	if ns.IsSecret(hostile) then hostile = true end
	if ns.IsSecret(dead) then dead = false end
	if not hostile or dead then
		frame:Hide()
		return
	end
	local casting, interruptible = Casting()
	-- A secret can't be compared: ask first
	local cannot = not ns.IsSecret(interruptible) and interruptible == false
	if not casting or cannot or Ready() == false or not InReach() then
		frame:Hide()
		return
	end
	Show(interruptible)
end

function ns.StyleInterrupt()
	if not frame then return end
	ns.Edges(frame)
	ns.FancyFont(frame.text, 12, "THICKOUTLINE")
	frame.text:SetTextColor(1, 0.82, 0.1)
	frame.text:SetText(L.INTERRUPT)
end

-- For the tests
function ns.InterruptState()
	return { frame = frame, spell = spell }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.interrupt
		spot = CreateFrame("Frame", "ShamanGodInterruptSpot", UIParent)
		spot:SetSize(SIZE, SIZE)
		frame = CreateFrame("Frame", "ShamanGodInterrupt", UIParent)
		frame:SetFrameStrata("HIGH")
		frame:Hide()
		-- The family's icon: the thin black edge; what the game may hide goes on an inner frame
		frame.inner = CreateFrame("Frame", nil, frame)
		frame.inner:SetAllPoints(frame)
		ns.StyleReminder(frame, SIZE)
		frame.icon:SetParent(frame.inner)
		for _, line in ipairs(frame.lines) do line:SetParent(frame.inner) end
		frame.text = frame.inner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		frame.text:SetPoint("TOP", frame, "BOTTOM", 0, -2)
		ns.Movable(spot, "interrupt", DEFAULT_POINT, L.INTERRUPT_NAME)
		table.insert(ns.refreshers, function()
			ns.StyleInterrupt()
			frame.placed = nil
			ns.UpdateInterrupt()
		end)
		Resolve()
		ns.StyleInterrupt()
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_TARGET_CHANGED")
		for _, name in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
			"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
			"UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
			pcall(self.RegisterUnitEvent, self, name, "target")
		end
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		-- While a cast runs, the cooldown and the reach change on their own
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < POLL then return end
			since = 0
			ns.UpdateInterrupt()
		end)
		return
	elseif event == "SPELLS_CHANGED" then
		Resolve()
	elseif event == "PLAYER_TARGET_CHANGED" then
		frame.placed = nil
	end
	ns.UpdateInterrupt()
end)
