local _, ns = ...
local L = ns.L

-- Your shocks and Stormstrike on your enemies, beside their nameplates: small icons with the thin
-- black edge and the seconds they have left. Forever keeps auras from addons in combat, so the game
-- draws these itself, as HunterGod's Freezing Trap counter (tried in combat): an aura container on
-- each nameplate token watches one of your effects, with its icon and countdown. Only yours (the
-- PLAYER filter) and only of the spells you know. On every enemy with a nameplate, so the Flame
-- Shocks you spread show on each. Needs enemy nameplates on
local EFFECTS = {
	{ key = "flame", spells = { 8050, 8052, 8053, 10447, 10448, 29228 } }, -- Flame Shock: its burn
	{ key = "frost", spells = { 8056, 8058, 10472, 10473 } }, -- Frost Shock: its slow
	{ key = "stormstrike", spells = { 17364 } }, -- Stormstrike: your next nature spell hits harder
}
ns.DEBUFF_EFFECTS = EFFECTS
local PLATES = 40 -- nameplate1 to nameplate40
local GAP = 3

local db
local slots = {} -- by nameplate number: { [effect key] = { holder, container }, plate }
local built = "" -- the effects the containers watch now

-- Do you know any rank of it
local function Known(e)
	return ns.Knows(e.spells)
end

-- The effects to watch: on, and yours
local function Wanted()
	local list, keys = {}, {}
	if not (db and db.enabled and ns.IsShaman()) then return list, "" end
	for _, e in ipairs(EFFECTS) do
		if db[e.key] and Known(e) then
			list[#list + 1] = e
			keys[#keys + 1] = e.key
		end
	end
	return list, table.concat(keys, ",")
end

-- Beside the plate's health bar, to its left, side by side in their fixed order
local function Place(i)
	local slot = slots[i]
	if not slot then return end
	local unit = "nameplate" .. i
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
	for n, e in ipairs(EFFECTS) do
		local box = slot[e.key]
		if box then
			-- A frame the game protects can't be moved in combat: it waits for the end of the fight
			if InCombatLockdown() and box.holder:IsProtected() then
				slot.pending = true
			elseif not plate or plate:IsForbidden() then
				box.holder:Hide()
			else
				if box.size ~= db.size and InCombatLockdown() then
					slot.pending = true -- a new size waits for the end of the fight
				elseif box.plate ~= plate or box.size ~= db.size then
					box.holder:SetParent(plate)
					box.holder:ClearAllPoints()
					box.holder:SetSize(db.size, db.size)
					local x = -6 - (n - 1) * (db.size + GAP)
					if pcall(box.holder.SetPoint, box.holder, "RIGHT", ns.PlateBar(plate), "LEFT", x, 0) then
						box.plate, box.size = plate, db.size
					end
				end
				box.holder:Show()
				-- The token may name another mob now
				pcall(box.container.UpdateAllAuras, box.container)
			end
		end
	end
end

local function PlaceAll()
	for i in pairs(slots) do Place(i) end
end
ns.UpdateDebuffs = PlaceAll

-- The game's own drawing: the aura's icon, a swipe and its seconds, in the family's thin black edge
local function Style(button, container)
	button:SetAllPoints(container)
	button:EnableMouse(false)
	button.lines = {}
	for k = 1, 4 do
		button.lines[k] = button:CreateTexture(nil, "BORDER")
		button.lines[k]:SetColorTexture(0, 0, 0, 1)
	end
	ns.Edges(button)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pcall(button.SetIcon, button, icon)
	-- The game counts down a time the addon can't read
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(button)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetReverse(true)
	cooldown:SetHideCountdownNumbers(not db.time)
	cooldown:SetUseAuraDisplayTime(true)
	if cooldown.SetMinimumCountdownDuration then cooldown:SetMinimumCountdownDuration(0) end
	pcall(button.SetDurationCooldown, button, cooldown)
	local numbers = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()
	if numbers then
		ns.UseFont(numbers, ns.FONTS and ns.FONTS[ns.db.range.font], max(floor(db.size * 0.55), 9), "THICKOUTLINE")
		numbers:ClearAllPoints()
		numbers:SetPoint("CENTER", button, "CENTER", 0, 0)
		numbers:SetTextColor(1, 1, 1)
	end
	button.cooldown, button.numbers = cooldown, numbers
	container.buttons = container.buttons or {}
	container.buttons[#container.buttons + 1] = button
end

-- The seconds on or off, and their size, on what's built (in a fight the game may refuse: then after it)
local function Restyle()
	for _, slot in pairs(slots) do
		for _, e in ipairs(EFFECTS) do
			local box = slot[e.key]
			for _, button in ipairs(box and box.container.buttons or {}) do
				pcall(button.cooldown.SetHideCountdownNumbers, button.cooldown, not db.time)
				if button.numbers then
					pcall(ns.UseFont, button.numbers, ns.FONTS and ns.FONTS[ns.db.range.font], max(floor(db.size * 0.55), 9), "THICKOUTLINE")
				end
			end
		end
	end
end

-- One container for one effect on one nameplate
local function Container(i, e)
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetSize(db.size, db.size)
	holder:Hide()
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	if not ok or not container then return end
	container:SetAllPoints(holder)
	container:SetEnabled(false)
	container:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	local spells = {}
	for _, id in ipairs(e.spells) do spells[id] = true end
	local options = {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = function(button) Style(button, container) end,
	}
	-- Only yours; a client without that filter shows everyone's
	if not pcall(container.AddAuraSlot, container, "ShamanGodDebuff" .. e.key, "HARMFUL|PLAYER", options)
		and not pcall(container.AddAuraSlot, container, "ShamanGodDebuff" .. e.key, "HARMFUL", options) then
		return
	end
	container:SetUnit("nameplate" .. i)
	container:SetEnabled(true)
	return { holder = holder, container = container }
end

-- Built out of combat. What's watched changes (an option, a spell learnt): the old containers are
-- switched off, as the game doesn't let them go
local function Build()
	if not (CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local list, keys = Wanted()
	if keys == built then return end
	-- Not in a fight: the end of it builds what changed
	if InCombatLockdown() then return end
	for _, slot in pairs(slots) do
		for _, e in ipairs(EFFECTS) do
			local box = slot[e.key]
			if box then
				pcall(box.container.SetEnabled, box.container, false)
				box.holder:Hide()
				slot[e.key] = nil
			end
		end
	end
	built = keys
	if #list == 0 then return end
	for i = 1, PLATES do
		slots[i] = slots[i] or {}
		for _, e in ipairs(list) do
			slots[i][e.key] = Container(i, e)
		end
	end
	PlaceAll()
end
ns.BuildDebuffs = Build

-- For the tests
function ns.DebuffsState()
	return { slots = slots, built = built }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.debuffs
		pcall(self.RegisterEvent, self, "NAME_PLATE_UNIT_ADDED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		table.insert(ns.refreshers, function()
			Build()
			PlaceAll()
			Restyle()
		end)
		Build()
	elseif event == "PLAYER_REGEN_ENABLED" or event == "SPELLS_CHANGED" then
		Build()
		if event == "PLAYER_REGEN_ENABLED" then Restyle() end
		for i, slot in pairs(slots) do
			if slot.pending then
				slot.pending = nil
				Place(i)
			end
		end
	elseif event == "NAME_PLATE_UNIT_ADDED" and not ns.IsSecret(unit) and type(unit) == "string" then
		local i = tonumber(unit:match("^nameplate(%d+)$") or "")
		if i then Place(i) end
	end
end)
