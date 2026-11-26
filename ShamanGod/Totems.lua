local _, ns = ...
local L = ns.L

-- Your totems side by side under your character, each with the time it has left. In combat
-- Forever hides a totem's times from addons, but still says that a slot holds a totem and what it's
-- called (ForeverAuras found that out), and hands over a duration object the game itself counts
-- down: the swipe and the seconds come from it. A totem that ends or is killed turns red and fades
-- out in its place, so you see which one to put down again
local FIRE, EARTH, WATER, AIR = FIRE_TOTEM_SLOT or 1, EARTH_TOTEM_SLOT or 2, WATER_TOTEM_SLOT or 3, AIR_TOTEM_SLOT or 4
local ORDER = { EARTH, FIRE, WATER, AIR } -- as the game's totem bar lays them out
local ELEMENT = { [FIRE] = "fire", [EARTH] = "earth", [WATER] = "water", [AIR] = "air" }
local COLORS = {
	fire = { 1, 0.42, 0.12 }, earth = { 0.72, 0.52, 0.26 }, water = { 0.22, 0.58, 1 }, air = { 0.72, 0.86, 1 },
}
-- The first rank of each totem, by its slot: for a cast in combat should the game hide the slots
local TOTEMS = {
	[EARTH] = { 8071, 2484, 5730, 8075, 8143 }, -- Stoneskin, Earthbind, Stoneclaw, Strength of Earth, Tremor
	[FIRE] = { 3599, 1535, 8181, 8190, 8227 }, -- Searing, Fire Nova, Frost Resistance, Magma, Flametongue
	[WATER] = { 5394, 5675, 8166, 8184, 8170, 16190 }, -- Healing Stream, Mana Spring, Poison Cleansing, Fire Resistance, Disease Cleansing, Mana Tide
	[AIR] = { 8177, 10595, 8512, 6495, 15107, 8835, 25908 }, -- Grounding, Nature Resistance, Windfury, Sentry, Windwall, Grace of Air, Tranquil Air
}
ns.TOTEM_SPELLS = TOTEMS
local RECALL = 36936 -- Totemic Recall takes them back on purpose: no red
local SAMPLES = { [EARTH] = { 8075, 102 }, [FIRE] = { 3599, 23 }, [WATER] = { 5675, 48 }, [AIR] = { 8512, 115 } }
local FADE = 1.2 -- the red fade of one that went
local SETTLE = 0.25 -- a slot emptied this long before it counts: a new totem in its place isn't a loss
local GUESS = 120 -- how long a totem lasts until the game says
local GAP = 6
local DEFAULT_POINT = { "CENTER", "CENTER", 0, -225 } -- under the swing timers

local db, holder
local slots = {} -- by slot: what's in it { name, icon, start, duration, hidden (times), guessed } or nil
local tiles = {} -- by slot: its icon
local bySpellName = {} -- totem spell name -> slot
local lastCast = {} -- by slot: GetTime() of your last totem there
local recalled, quietUntil = 0, 0
local roundCurve -- the time left, so "%d" writes it rounded up
local logging = false

local function Now() return GetTime() end

local function LearnNames()
	wipe(bySpellName)
	for slot, ids in pairs(TOTEMS) do
		for _, id in ipairs(ids) do
			local name = ns.SpellName(id)
			if name then bySpellName[name] = slot end
		end
	end
end

-- The slot a spell's totem goes to: what the game showed before, or the list
local function SlotOf(spellID)
	local slot = db.slots[spellID]
	if slot then return slot end
	return bySpellName[ns.SpellName(spellID) or ""]
end

-- What the game says of a slot: a table for a totem, false for none, nil when it hides even that
local function Read(slot)
	if not GetTotemInfo then return nil end
	local have, name, start, duration, icon, _, spellID = GetTotemInfo(slot)
	if ns.IsSecret(have) or have == nil then return nil end
	if not have then return false end
	-- A slot can say it has one with nothing in it: without a name it's not taken as a totem (as
	-- ForeverAuras does), and what was known stays
	if ns.IsSecret(name) then return nil end
	if type(name) ~= "string" or name == "" then return false end
	local t = { name = name }
	if not ns.IsSecret(spellID) and type(spellID) == "number" and spellID > 0 then t.spellID = spellID end
	if not ns.IsSecret(icon) and icon and icon ~= "" then
		t.icon = icon
	else
		-- The totem is named as its spell: the spell's icon
		t.icon = ns.SpellIcon(t.spellID or name)
	end
	if ns.IsSecret(start) or ns.IsSecret(duration) or type(start) ~= "number" then
		t.hidden = true
	else
		if start <= 0 then return false end
		t.start, t.duration = start, duration
		if t.name and type(duration) == "number" and duration > 0 then db.lasts[t.name] = duration end
		if t.spellID then db.slots[t.spellID] = slot end
	end
	return t
end

local function Fade(slot, old)
	local tile = tiles[slot]
	if not (db.fade and old) or Now() < quietUntil or Now() - recalled < 1 then return end
	local dead = UnitIsDeadOrGhost("player")
	if not ns.IsSecret(dead) and dead then return end
	tile.fadeStart, tile.fadeIcon = Now(), old.icon
end

-- A slot's news: a new totem, the same one, or gone
local function Update(slot)
	local now = Now()
	local t = Read(slot)
	local old = slots[slot]
	if t == nil then
		-- Hidden: what was there stays until its time is up, or the cast says what came
		return
	end
	if t then
		-- The same totem, its times hidden: keep the ones read before
		if t.hidden and old and old.name == t.name and old.start then
			t.start, t.duration = old.start, old.duration
		end
		slots[slot] = t
		tiles[slot].emptySince, tiles[slot].fadeStart = nil, nil
		return
	end
	if old then
		slots[slot] = nil
		-- Gone: red, once it's clear no new totem took its place
		tiles[slot].emptySince, tiles[slot].lost = now, old
	end
end

local function UpdateAll()
	for _, slot in ipairs(ORDER) do Update(slot) end
end

-- A totem cast: when the game hides the slot, what you cast is taken as being there
local function Cast(spellID)
	if spellID == RECALL then
		recalled = Now()
		return
	end
	local slot = SlotOf(spellID)
	if not slot then return end
	lastCast[slot] = Now()
	if Read(slot) == nil then
		local name = ns.SpellName(spellID)
		slots[slot] = { name = name, icon = ns.SpellIcon(spellID), start = Now(),
			duration = name and db.lasts[name] or GUESS, guessed = true }
		tiles[slot].emptySince, tiles[slot].fadeStart = nil, nil
	end
end

-- The seconds left, as a whole number rounded up
local function Seconds(left)
	return format("%d", ceil(max(left, 0)))
end

-- The time from the game's own duration object, when the numbers are hidden
local function HiddenTime(tile, slot)
	if not (GetTotemDuration and roundCurve) then return false end
	local ok = pcall(function()
		local d = GetTotemDuration(slot)
		tile.text:SetFormattedText("%d", d:EvaluateRemainingDuration(roundCurve))
	end)
	return ok
end

-- Once for each reading of the slot
local function Swipe(tile, t, slot)
	if tile.swiped == t then return end
	tile.swiped = t
	if t.start and t.duration and t.duration > 0 then
		tile.cooldown:SetCooldown(t.start, t.duration)
	elseif GetTotemDuration and tile.cooldown.SetCooldownFromDurationObject then
		pcall(function() tile.cooldown:SetCooldownFromDurationObject(GetTotemDuration(slot), true) end)
	else
		tile.cooldown:Clear()
	end
end

local function Paint(slot, now)
	local tile = tiles[slot]
	local t = slots[slot]
	local color = COLORS[ELEMENT[slot]]
	tile.stripe:SetColorTexture(color[1], color[2], color[3], 1)
	if tile.fadeStart then
		local p = (now - tile.fadeStart) / FADE
		if p >= 1 then
			tile.fadeStart, tile.fadeIcon = nil, nil
			return false
		end
		tile.icon:SetTexture(tile.fadeIcon)
		tile.icon:SetDesaturated(true)
		tile.icon:SetVertexColor(1, 0.25, 0.2)
		tile.cooldown:Hide()
		tile.text:SetText("")
		tile:SetAlpha(1 - p)
		return true
	end
	-- Just emptied: it stays as it was a moment, in case a new totem takes its place. Then, if none
	-- did and you didn't put one down there, it turns red
	if not t and tile.emptySince then
		if now - tile.emptySince < SETTLE then
			t = tile.lost
		else
			local lost = tile.lost
			tile.emptySince, tile.lost = nil, nil
			if now - (lastCast[slot] or -100) > SETTLE + 0.5 then Fade(slot, lost) end
			return Paint(slot, now)
		end
	end
	if not t then return false end
	-- Past its time with no word from the game (it hid the slot, or the totem was a guess): over
	if t.start and t.duration and t.duration > 0 and now > t.start + t.duration + 0.5 then
		slots[slot] = nil
		Fade(slot, t)
		return Paint(slot, now)
	end
	tile:SetAlpha(1)
	tile.icon:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
	tile.icon:SetDesaturated(false)
	tile.icon:SetVertexColor(1, 1, 1)
	tile.cooldown:Show()
	Swipe(tile, t, slot)
	if not db.time then
		tile.text:SetText("")
	elseif t.start and t.duration then
		local left = t.start + t.duration - now
		tile.text:SetText(t.duration > 0 and Seconds(left) or "")
		if left <= 5 then tile.text:SetTextColor(1, 0.35, 0.3) else tile.text:SetTextColor(1, 1, 1) end
	elseif not HiddenTime(tile, slot) then
		tile.text:SetText("")
	end
	return true
end

function ns.UpdateTotems()
	if not holder then return end
	local now = Now()
	local shown = {}
	if ns.unlocked and ns.IsShaman() then
		for _, slot in ipairs(ORDER) do
			local tile, sample = tiles[slot], SAMPLES[slot]
			local color = COLORS[ELEMENT[slot]]
			tile.stripe:SetColorTexture(color[1], color[2], color[3], 1)
			tile.icon:SetTexture(ns.SpellIcon(sample[1]))
			tile.icon:SetDesaturated(false)
			tile.icon:SetVertexColor(1, 1, 1)
			tile:SetAlpha(1)
			tile.cooldown:Hide()
			tile.text:SetTextColor(1, 1, 1)
			tile.text:SetText(db.time and tostring(sample[2]) or "")
			if db.enabled then shown[#shown + 1] = slot end
		end
	elseif db.enabled and ns.IsShaman() and (not db.onlyCombat or InCombatLockdown()) then
		for _, slot in ipairs(ORDER) do
			if Paint(slot, now) then shown[#shown + 1] = slot end
		end
	end
	-- Side by side, centred
	local size = db.size
	local total = #shown * size + max(#shown - 1, 0) * GAP
	local x = (size - total) / 2
	local on = {}
	for _, slot in ipairs(shown) do
		local tile = tiles[slot]
		on[slot] = true
		if tile.x ~= x then
			tile:ClearAllPoints()
			tile:SetPoint("CENTER", holder, "CENTER", x, 0)
			tile.x = x
		end
		tile:Show()
		x = x + size + GAP
	end
	for _, slot in ipairs(ORDER) do
		if not on[slot] then tiles[slot]:Hide() end
	end
	holder:SetSize(max(total, size), size)
	holder:SetShown(#shown > 0)
end

function ns.StyleTotems()
	if not holder then return end
	for _, slot in ipairs(ORDER) do
		local tile = tiles[slot]
		tile:SetSize(db.size, db.size)
		tile.x = nil
		ns.Edges(tile)
		tile.stripe:SetHeight(max(floor(db.size / 14), 2))
		ns.FancyFont(tile.text, max(floor(db.size * 0.42), 10), "THICKOUTLINE")
		tile.text:SetShown(db.time)
	end
	ns.UpdateTotems()
end

local function Tile(slot)
	local tile = CreateFrame("Frame", "ShamanGodTotem" .. ELEMENT[slot], holder)
	ns.StyleReminder(tile, db.size)
	tile.cooldown = CreateFrame("Cooldown", nil, tile, "CooldownFrameTemplate")
	tile.cooldown:SetAllPoints(tile.icon)
	tile.cooldown:SetReverse(true)
	tile.cooldown:SetDrawEdge(false)
	tile.cooldown:SetHideCountdownNumbers(true) -- the addon writes the seconds
	tile.cooldown:SetSwipeColor(0, 0, 0, 0.65)
	-- Its element's colour, in a thin line along the bottom
	tile.stripe = tile:CreateTexture(nil, "OVERLAY")
	tile.stripe:SetPoint("BOTTOMLEFT")
	tile.stripe:SetPoint("BOTTOMRIGHT")
	-- Under the icon, on the tile itself: the swipe hides with the totem, the seconds of a sample don't
	tile.text = tile:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	tile.text:SetPoint("TOP", tile, "BOTTOM", 0, -2)
	tile.text:SetTextColor(1, 1, 1)
	tile:Hide()
	tiles[slot] = tile
end

-- /shamangod totems: what the game hands over for each slot, to see what Forever hides
local function Describe(v)
	if ns.IsSecret(v) then return "secret" end
	return tostring(v)
end

local function Report()
	if not GetTotemInfo then return end
	for _, slot in ipairs(ORDER) do
		local have, name, start, duration = GetTotemInfo(slot)
		ns.Print(format(L.TOTEMS_REPORT, L.ELEMENTS[ELEMENT[slot]], Describe(have), Describe(name), Describe(start),
			Describe(duration)))
	end
	logging = not logging
	ns.Print(logging and L.TOTEMS_LOG_ON or L.TOTEMS_LOG_OFF)
end
ns.commands.totems = Report
ns.commands.totem = Report
ns.commands["tótems"] = Report

-- For the tests
function ns.TotemsState()
	return { holder = holder, tiles = tiles, slots = slots }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN")
		db = ns.db.totems
		holder = CreateFrame("Frame", "ShamanGodTotems", UIParent)
		holder:SetSize(db.size, db.size)
		holder:Hide()
		for _, slot in ipairs(ORDER) do Tile(slot) end
		if C_CurveUtil and C_CurveUtil.CreateCurve then
			roundCurve = C_CurveUtil.CreateCurve()
			if Enum and Enum.LuaCurveType then roundCurve:SetType(Enum.LuaCurveType.Linear) end
			roundCurve:AddPoint(0, 0.999)
			roundCurve:AddPoint(3600, 3600.999)
		end
		LearnNames()
		ns.Movable(holder, "totems", DEFAULT_POINT, L.TOTEMS_NAME)
		table.insert(ns.refreshers, ns.StyleTotems)
		pcall(self.RegisterEvent, self, "PLAYER_TOTEM_UPDATE")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.1 then return end
			since = 0
			ns.UpdateTotems()
		end)
		quietUntil = Now() + 2 -- logging in puts no totem down
		UpdateAll()
		ns.StyleTotems()
		return
	elseif event == "PLAYER_TOTEM_UPDATE" then
		if logging then
			local have, name, start, duration = GetTotemInfo and GetTotemInfo(arg1)
			ns.Print(format("PLAYER_TOTEM_UPDATE slot=%s have=%s name=%s start=%s duration=%s", Describe(arg1),
				Describe(have), Describe(name), Describe(start), Describe(duration)))
		end
		if type(arg1) == "number" and not ns.IsSecret(arg1) and tiles[arg1] then
			Update(arg1)
		else
			UpdateAll()
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- A loading screen takes your totems: not a loss to flash
		quietUntil = Now() + 2
		UpdateAll()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if arg1 ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		Cast(spellID)
	elseif event == "SPELLS_CHANGED" then
		LearnNames()
		return
	else
		UpdateAll()
	end
	ns.UpdateTotems()
end)
