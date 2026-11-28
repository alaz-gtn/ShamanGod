local _, ns = ...
local L = ns.L

-- When a big cooldown is back: its icon big in the middle of the screen, fading fast, as MageGod
-- does for Blink. In combat Forever hides how long a cooldown has left, but not whether it is
-- running: the pulse comes when the spell goes from cooling down to ready. Only the spells you
-- know, each with its own switch. With Improved Stormstrike a dodge or a parry brings Stormstrike
-- back early; you can have its pulse only then. Two at once go one after the other
local SPELLS = {
	{ key = "stormstrike", ids = { 17364 } }, -- 8 sec
	{ key = "swiftness", ids = { 16188 } }, -- Nature's Swiftness, 3 min
	{ key = "mastery", ids = { 16166 } }, -- Lightning Mastery, 3 min
	{ key = "farseer", ids = { 425336 } }, -- Rage of the Farseer, 3 min
	{ key = "manaTide", ids = { 16190, 17354, 17359, 1325256 } }, -- Mana Tide Totem, 5 min
	{ key = "reincarnation", ids = { 20608 } }, -- an hour (40 min with the talent)
}
ns.PULSE_SPELLS = SPELLS
local DEFAULT_POINT = { "CENTER", "CENTER", 0, 140 }
local GCD_MAX = 2.5 -- no global cooldown lasts this long: a longer wait was the spell's own
local EARLY = 7 -- Stormstrike's cooldown is 8 seconds: back before 7 is a reset
local POLL = 0.1
-- The pulse: it pops in, holds, and fades while it grows
local POP, HOLD, FADE = 0.12, 0.3, 0.55
local SHINE = 0.5
local STAR = "Interface\\Cooldown\\star4"

local db
local place, art
local byKey = {}
for _, s in ipairs(SPELLS) do byKey[s.key] = s end
local playing -- when the pulse started
local queue = {} -- icons waiting for the one showing to go

-- Stormstrike and Mana Tide Totem wait for the global cooldown, and so does Lightning Bolt, which
-- every shaman knows from level 1 and which has no cooldown of its own: when it shows cooling down,
-- that's the global cooldown or a silence. Nature's Swiftness, Lightning Mastery, Rage of the Farseer
-- and Reincarnation don't wait for it: they'd be ready during it, and take a global cooldown for their
-- own. Read once per look, for all of them (as MageGod 1.5.5)
local BOLT = { key = "bolt", ids = { 403 } }
local SHARED = { stormstrike = byKey.stormstrike, manaTide = byKey.manaTide, bolt = BOLT }
local coolingNow = {}

-- The rank you know, or the spell by its name in your spellbook if Forever gave it another number
local function Resolve(s)
	for _, id in ipairs(s.ids) do
		local known = IsPlayerSpell and IsPlayerSpell(id)
		if not ns.IsSecret(known) and known then return id end
	end
	local name = ns.SpellName(s.ids[1])
	local info = name and C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
	if type(info) == "table" and not ns.IsSecret(info) then
		local id = info.spellID
		if not ns.IsSecret(id) and id then return id end
	end
end

local function ResolveAll()
	for _, s in ipairs(SPELLS) do
		s.spell = Resolve(s)
		if not s.spell then s.since, s.own, s.real, s.lockedAt, s.from = nil, false, nil, nil, nil end
	end
	BOLT.spell = Resolve(BOLT)
end

-- Is it cooling down? nil when the game won't say
local function Cooling(s)
	local info = C_Spell.GetSpellCooldown(s.spell)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false, info
end

-- Is the global cooldown running? nil when the game won't say. While it runs, any spell shows as
-- cooling down: that alone says nothing about its own cooldown (as MageGod 1.5.1)
local GCD_SPELL = 61304
local function GlobalRunning()
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if type(info) ~= "table" or ns.IsSecret(info) then return nil end
	local active = info.isActive
	if active == nil or ns.IsSecret(active) then
		local duration = info.duration
		if duration == nil or ns.IsSecret(duration) then return nil end
		active = duration > 0
	end
	return active and true or false
end

-- Silenced, stunned, or your school locked out: the game shows every spell cooling down until it
-- ends, and that says nothing about their own cooldowns. nil when the game won't say (as MageGod 1.5.2)
local function Locked(spell)
	if C_Spell.GetSpellLossOfControlCooldown then
		local _, duration = C_Spell.GetSpellLossOfControlCooldown(spell)
		if type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then return true end
	end
	if C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount then
		local count = C_LossOfControl.GetActiveLossOfControlDataCount()
		if type(count) == "number" and not ns.IsSecret(count) then return count > 0 end
	end
end

-- Is it cooling down on its own? All of them cooling down at once may be the global cooldown, a
-- silence, anything; one of them ready says none of that is running. true: another one is ready.
-- false: all of them are cooling down, the others not on their own cooldowns either. nil when it
-- can't tell (the game won't say, or only one of them known)
local function Alone(key)
	if not SHARED[key] then return nil end
	local any = false
	for other, o in pairs(SHARED) do
		if other ~= key then
			local c = coolingNow[other]
			if c == false then return true end
			if c == true and not (o.real or o.own) then any = true end
		end
	end
	if any then return false end
end

-- Is that its own cooldown and not the global one? nil when the game won't say
local function Own(s, info)
	local duration = info.duration
	if not ns.IsSecret(duration) and duration then return duration > 1.6 end
	local gcd = info.isOnGCD
	if gcd ~= nil and not ns.IsSecret(gcd) then return not gcd end
	if C_Spell.GetSpellCooldownDuration then
		local timer = C_Spell.GetSpellCooldownDuration(s.spell, true)
		local zero = timer and timer.IsZero and timer:IsZero()
		-- While the global one runs this may count it too: it can't tell then
		if zero ~= nil and not ns.IsSecret(zero) then
			if not zero and GlobalRunning() ~= false then return nil end
			return not zero
		end
	end
end

local function Draw(parent)
	local a = {}
	a.shine = parent:CreateTexture(nil, "BACKGROUND")
	a.shine:SetPoint("CENTER")
	a.shine:SetTexture(STAR)
	a.shine:SetBlendMode("ADD")
	a.shine:SetAlpha(0)
	a.box = CreateFrame("Frame", nil, parent)
	a.box:SetPoint("CENTER")
	a.edge = a.box:CreateTexture(nil, "BACKGROUND")
	a.edge:SetColorTexture(0, 0, 0, 1)
	a.icon = a.box:CreateTexture(nil, "ARTWORK")
	a.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	a.edge:SetAllPoints(a.box)
	return a
end

-- How it looks t seconds in: its alpha, its size, and the shine's
local function Frame(t)
	local alpha, scale
	if t < POP then
		alpha, scale = t / POP, 0.6 + 0.4 * t / POP
	elseif t < POP + HOLD then
		alpha, scale = 1, 1
	else
		local f = min((t - POP - HOLD) / FADE, 1)
		alpha, scale = 1 - f, 1 + 0.3 * f
	end
	local shine = t < SHINE and (1 - t / SHINE) * 0.9 or 0
	return alpha, scale, shine, 0.8 + 1.2 * min(t / SHINE, 1)
end

local function Paint(alpha, scale, shine, shineScale)
	local size = db.size
	art.box:SetAlpha(alpha * db.alpha / 100)
	art.box:SetSize(size * scale, size * scale)
	local px = ns.OnePixel(place)
	art.icon:ClearAllPoints()
	art.icon:SetPoint("TOPLEFT", art.box, "TOPLEFT", px, -px)
	art.icon:SetPoint("BOTTOMRIGHT", art.box, "BOTTOMRIGHT", -px, px)
	art.shine:SetAlpha(shine * db.alpha / 100)
	art.shine:SetSize(size * 1.6 * shineScale, size * 1.6 * shineScale)
end

-- The first of your spells, for samples
local function Sample()
	for _, s in ipairs(SPELLS) do
		if s.spell then return s end
	end
end

-- While unlocked it stays up to be dragged
local function Rest()
	if playing then return end
	place:SetSize(db.size, db.size)
	local s = Sample()
	if ns.unlocked and db.enabled and ns.IsShaman() and s then
		art.icon:SetTexture(ns.SpellIcon(s.spell))
		place:Show()
		Paint(1, 1, 0, 1)
	else
		place:Hide()
	end
end

local function Play(icon)
	art.icon:SetTexture(icon)
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	playing = GetTime()
	place:SetSize(db.size, db.size)
	place:Show()
	Paint(Frame(0))
end

local function Animate()
	local t = GetTime() - playing
	if t >= POP + HOLD + FADE then
		playing = nil
		local nextIcon = table.remove(queue, 1)
		if nextIcon then
			Play(nextIcon)
			return
		end
		Rest()
		return
	end
	Paint(Frame(t))
end

-- A spell's pulse (the first of yours if none is named); one already showing goes first
function ns.PulseSpell(key)
	local s = key and byKey[key] or Sample() or SPELLS[1]
	local icon = ns.SpellIcon(s.spell or s.ids[1])
	if playing then
		queue[#queue + 1] = icon
		return
	end
	Play(icon)
end

function ns.PulseStormstrike()
	ns.PulseSpell("stormstrike")
end

function ns.StylePulse()
	if not place then return end
	art.shine:SetVertexColor(db.color.r, db.color.g, db.color.b)
	Rest()
end

-- Checks whether a spell is back
local function CheckOne(s)
	if not s.spell then return end
	local now = GetTime()
	local cooling, info = Cooling(s)
	if cooling == nil then
		s.blind = s.blind or now
		return
	end
	-- After a stretch where the game wouldn't say, what it says now may be old news
	local stale = s.blind and now - s.blind > 1
	s.blind = nil
	-- Half a second more: the game may say the silence is over a moment before the spells
	if cooling and not s.real and Locked(s.spell) then s.lockedAt = now end
	local alone
	if cooling and not s.real and not s.own then alone = Alone(s.key) end
	-- s.from: since when it has been seen cooling down, for Stormstrike back early. Its own cooldown
	-- started somewhere in there, maybe at a global cooldown's start; since may only start after it
	if cooling and not s.real and s.lockedAt and now - s.lockedAt < 0.5 then
		-- What it shows now may be the silence's: its wait starts again when that is over
		s.own, s.since, s.from = false, now, now
	elseif alone == false then
		-- All of them at once: the global cooldown or a silence. Its wait starts afresh
		s.since = now
		s.from = s.from or now
	elseif cooling then
		s.from = s.from or now
		if alone then s.own, s.real = true, true end
		local own = not s.own and Own(s, info)
		if own then s.own, s.real = true, true end
		-- Only the global cooldown, as the game says: its time doesn't count. Spells cast one after
		-- another chain them for longer than any one, and that isn't the spell's own coming back.
		-- In combat it may not say whose it is: while the global one runs, the wait doesn't start
		-- until the spell has been seen cooling down with the global one over (real)
		local global = not s.own and own == nil and GlobalRunning()
		if s.own then
			s.since = s.since or now
			s.real = true
		elseif own == false or global and not s.real then
			s.since = now -- the global one, or maybe: its wait starts afresh
		else
			s.since = s.since or now
			if global == false then s.real = true end -- the global one is over and it still cools down
		end
	elseif s.since then
		local span = now - s.since
		-- Back early counts from the first time it was seen cooling down: never shorter than its own
		-- cooldown, so a full one never looks like a reset
		local back = now - (s.from or s.since)
		local wanted = db.enabled and db.spells[s.key] and (s.key ~= "stormstrike" or not db.early or back < EARLY)
		local dead = UnitIsDeadOrGhost("player")
		if ns.IsSecret(dead) then dead = false end
		if not stale and (s.own or span > GCD_MAX) and wanted and ns.IsShaman() and not dead then
			ns.PulseSpell(s.key)
		end
		s.since, s.own, s.real, s.lockedAt, s.from = nil, false, nil, nil, nil
	elseif s.own and s.castAt and now - s.castAt > 1 then
		s.own, s.real = false, nil -- the cast never showed a cooldown
	end
end

local function Check()
	for key, o in pairs(SHARED) do
		local c = nil
		if o.spell then c = Cooling(o) end
		coolingNow[key] = c
	end
	for _, s in ipairs(SPELLS) do CheckOne(s) end
end

local function Busy()
	for _, s in ipairs(SPELLS) do
		if s.since or s.own then return true end
	end
	return false
end

-- Watched often only while one is cooling down, or just cast
local poller = CreateFrame("Frame")
poller:Hide()
local waited = 0
poller:SetScript("OnUpdate", function(self, elapsed)
	waited = waited + elapsed
	if waited < POLL then return end
	waited = 0
	Check()
	if not Busy() then self:Hide() end
end)

local function Watch()
	Check()
	if Busy() then poller:Show() end
end

-- /shamangod stormstrike: shows its pulse; /shamangod cooldowns: one of yours
local function Test()
	if not ns.IsShaman() then return end
	ns.PulseStormstrike()
end
ns.commands.stormstrike = Test
ns.commands.tormenta = Test
local function TestAny()
	if not ns.IsShaman() then return end
	ns.PulseSpell()
end
ns.commands.cooldowns = TestAny
ns.commands.cds = TestAny
ns.commands.enfriamientos = TestAny

-- For the tests: one spell's watch (Stormstrike's unless named)
function ns.PulseState(key)
	local s = byKey[key or "stormstrike"]
	return { place = place, art = art, spell = s.spell, since = s.since, own = s.own, poller = poller, queue = queue }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.pulse
		place = CreateFrame("Frame", "ShamanGodPulse", UIParent)
		place:SetFrameStrata("HIGH")
		place:SetSize(db.size, db.size)
		place:Hide()
		art = Draw(place)
		place:SetScript("OnUpdate", function()
			if playing then Animate() end
		end)
		ns.Movable(place, "pulse", DEFAULT_POINT, L.PULSE_NAME)
		table.insert(ns.refreshers, ns.StylePulse)
		ResolveAll()
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		ns.StylePulse()
		Watch()
	elseif event == "SPELLS_CHANGED" then
		ResolveAll()
		Watch()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		local name = ns.SpellName(spellID)
		for _, s in ipairs(SPELLS) do
			-- The same spell under another number counts too
			if s.spell and (spellID == s.spell or (not ns.IsSecret(name) and name and name == ns.SpellName(s.spell))) then
				s.own, s.castAt = true, GetTime()
			end
		end
		Watch()
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		Watch()
	end
end)
