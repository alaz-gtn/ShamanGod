local _, ns = ...
local L = ns.L

-- The shaman's procs, drawn around you, small and faint as HunterGod's. Each one only for the build
-- that has its talent:
-- - Clearcasting (Elemental Focus, Elemental: your next damage spell is free): three orbs of light
--   going round a ring at your feet, like Lightning Shield's. The ring comes down onto you with a
--   flash as it procs, then the orbs turn slowly while it lasts
-- - Maelstrom Weapon (Enhancement: each stack takes 20% off your next Lightning Bolt's cast time and
--   mana, up to five): five diamonds above your head that light up with the stacks, and a glow that
--   breathes behind them at five
-- - Improved Stormstrike (Enhancement: half your mana regen while casting for 15 sec after a
--   Stormstrike): mana rising on both sides of you, HunterGod's wind
-- - Flurry (Enhancement: faster swings after a melee crit): a swoosh behind you. It comes often, so
--   it's the faintest and has no number
-- - Elemental Devastation (Elemental: more melee crit after a spell crit): a glint over your shoulder
-- - Lightning Mastery, Rage of the Farseer and Nature's Swiftness (the three trees' cooldowns): a soft
--   glow behind you while they're up, each in its colour
-- Not drawn, as they leave no buff on you: Lightning Overload, Windfury, Stormstrike on the target and
-- Ancestral Healing on whoever you heal
-- Forever keeps your buffs from addons in combat, so the game shows them itself, as HunterGod's procs
-- and MageGod's lightning do: an aura container watches your buffs for each proc, the drawing goes
-- inside its button, and the game plays the animations it's given and fills the diamonds with the
-- stacks. Nothing in there can be touched in combat; the addon only builds it, and fits it to your
-- settings out of combat
local MEDIA = "Interface\\AddOns\\ShamanGod\\media\\"
local WIDTH, HEIGHT = 380, 580
local RING_Y = -150 -- the ring, on the ground at your feet
local PIPS_Y = 270 -- the diamonds, above your head (at 40%, a hand over it)
local PIPS_W, PIPS_H = 200, 50
local STACKS = 5
local TURN = 2.2 -- the orbs going a third of the way round
local SPIN = 0.3 -- and as it comes, fast: five rounds, the first coming in and the last fading out
local LAND = 0.25 -- the ring coming down onto you
local BREATH = 1.1 -- each half of a glow's breath
local STREAM_X = 140 -- the mana rising on each side
local RUSH = { 0.6, 0.7 } -- one round of each column while it lasts: apart, so they don't move as one
local GUST = 0.4 -- one round as it comes: it plays three, the last one fading out
local ARC_Y = 10 -- the swoosh, behind you
local GLINT_X, GLINT_Y = 110, 150 -- the glint, over your right shoulder
local AURA_Y = 40 -- the glow behind you
local AURA_TIMER_Y = 215 -- its seconds, under the diamonds
local TEST_SECONDS = 5
local DEFAULT_POINT = { "CENTER", "CENTER", 0, -20 } -- a little under the middle, around your character

-- spells: the buff it leaves on you; talent: what you need for it; seconds: how long the buff lasts,
-- for the sample's countdown (0: until you use it)
local EFFECTS = {
	{ key = "clearcasting", spells = { 16246 }, talent = 16164, seconds = 15, draw = "orbs" }, -- Elemental Focus
	{ key = "maelstrom", spells = { 408505 }, talent = 408498, seconds = 30, draw = "pips" }, -- 409946 is the passive
	{ key = "stormstrike", spells = { 1238931 }, talent = 1223031, seconds = 15, draw = "streams" }, -- Improved Stormstrike
	{ key = "flurry", spells = { 16257 }, talent = 16256, seconds = 15, draw = "arc" },
	{ key = "devastation", spells = { 30165 }, talent = 30160, seconds = 10, draw = "glint" }, -- Elemental Devastation
	{ key = "mastery", spells = { 16166 }, talent = 16166, seconds = 15, draw = "aura" }, -- Lightning Mastery
	{ key = "farseer", spells = { 425336 }, talent = 425336, seconds = 25, draw = "aura" }, -- Rage of the Farseer
	{ key = "swiftness", spells = { 16188 }, talent = 16188, seconds = 0, draw = "aura" }, -- Nature's Swiftness
}
local byKey = {}
for _, e in ipairs(EFFECTS) do
	byKey[e.key] = e
	e.default = {}
	for _, id in ipairs(e.spells) do e.default[id] = true end
end
ns.PROC_SPELLS = {}
ns.PROC_ORDER = {}
for _, e in ipairs(EFFECTS) do
	ns.PROC_SPELLS[e.key] = e.spells
	ns.PROC_ORDER[#ns.PROC_ORDER + 1] = e.key
end

local db
local place, spot -- where it all goes (the box you drag), and the samples you see while moving it or trying it
local pending -- something to do once the fight is over
local formatter -- how the game writes the seconds left: a plain number, rounded up
local arts = {} -- every drawing, to fit them to your settings

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if not ns.IsSecret(name) and name then return name end
end

-- "Clearcasting", "Maelstrom Weapon": as the game writes it
function ns.ProcName(key)
	return SpellName(byKey[key].spells[1]) or key
end

-- Does your build have it: the talent learnt (or the spell, for the cooldowns)
local function Talented(e)
	return ns.HasTalent(e.talent)
end
function ns.ProcTalented(key)
	return Talented(byKey[key])
end

-- A colour taken toward white: the core of a light is nearly white whatever its colour
local function Mix(c, toWhite)
	return c.r + (1 - c.r) * toWhite, c.g + (1 - c.g) * toWhite, c.b + (1 - c.b) * toWhite
end

-- Your colour and the strength of each layer
local function Fit(art)
	local color = db[art.key].color
	for _, entry in ipairs(art.tinted) do
		pcall(entry[1].SetVertexColor, entry[1], Mix(color, entry[2]))
	end
	for _, entry in ipairs(art.bars) do
		pcall(entry[1].SetStatusBarColor, entry[1], Mix(color, entry[2]))
	end
	pcall(art.calm.SetAlpha, art.calm, db.calm / 100)
	pcall(art.strike.SetAlpha, art.strike, db.alpha / 100)
	-- The seconds left: the range's font, outlined, in a lighter shade of the colour
	local size = art.key == "maelstrom" and max(floor(db.timerSize * 0.8), 10) or db.timerSize
	pcall(ns.UseFont, art.timer, ns.FONTS and ns.FONTS[ns.db.range.font], size, "OUTLINE")
	pcall(art.timer.SetTextColor, art.timer, Mix(color, 0.55))
	pcall(art.timer.SetShown, art.timer, db.timer and not art.noTimer)
end

-- 12, 11 ... 1: whole seconds rounded up, as a countdown goes. Without it the game writes "12 s"
local function Formatter()
	if formatter == nil then
		formatter = false
		local rounding = Enum and Enum.NumericRuleFormatRounding
		if rounding and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
			local ok, made = pcall(C_StringUtil.CreateNumericRuleFormatter)
			if ok and made and pcall(made.SetBreakpoints, made, {
				{ threshold = 0, format = "" },
				{ threshold = 0.000001, format = "%d", step = 1, rounding = rounding.Up },
			}) then
				formatter = made
			end
		end
	end
	return formatter or nil
end

-- Drawing pieces. The textures of the effects rest invisible and only a playing animation shows
-- them, so if the game doesn't play them nothing shows, not a still picture
local function Tex(art, layer, file, drawLayer, sublevel, x, y, w, h, toWhite, visible)
	local t = layer:CreateTexture(nil, drawLayer, nil, sublevel)
	t:SetTexture(MEDIA .. file)
	t:SetBlendMode("ADD")
	t:SetSize(w, h)
	t:SetPoint("CENTER", art.parent, "CENTER", x, y)
	t:SetAlpha(visible and 1 or 0)
	art.tinted[#art.tinted + 1] = { t, toWhite }
	return t
end

-- Animations go to two lists: shown (they loop while the buff is on) and assigned (once, as it comes)
local function Group(art, list, loop)
	local group = art.parent:CreateAnimationGroup()
	if loop then group:SetLooping("REPEAT") end
	list[#list + 1] = group
	return group
end

local function Fade(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Alpha")
	a:SetTarget(target)
	a:SetFromAlpha(from)
	a:SetToAlpha(to)
	a:SetOrder(order)
	a:SetDuration(seconds)
end

local function Grow(group, target, from, to, order, seconds)
	local a = group:CreateAnimation("Scale")
	a:SetTarget(target)
	a:SetOrigin("CENTER", 0, 0)
	a:SetOrder(order)
	a:SetDuration(seconds)
	if a.SetScaleFrom then
		a:SetScaleFrom(from, from)
		a:SetScaleTo(to, to)
	else
		a:SetScale(to / from, to / from)
	end
end

-- The sixteen pictures of a sheet in turn
local function Flip(group, target, order, seconds)
	local a = group:CreateAnimation("FlipBook")
	a:SetTarget(target)
	a:SetOrder(order)
	a:SetDuration(seconds)
	a:SetFlipBookRows(4)
	a:SetFlipBookColumns(4)
	a:SetFlipBookFrames(16)
	a:SetFlipBookFrameWidth(0)
	a:SetFlipBookFrameHeight(0)
end

-- Clearcasting: three orbs going round a ring at your feet
local function Orbs(art)
	local function Ring(layer)
		return Tex(art, layer, "proc_spot", "BACKGROUND", 0, 0, RING_Y, 280, 110, 0),
			Tex(art, layer, "ring_base", "ARTWORK", 0, 0, RING_Y, 256, 128, 0.3),
			Tex(art, layer, "orbs_glow", "ARTWORK", 1, 0, RING_Y, 256, 128, 0),
			Tex(art, layer, "orbs_core", "ARTWORK", 2, 0, RING_Y, 256, 128, 0.65)
	end
	-- While it lasts: the orbs going slowly round, the ring still, its glow breathing
	local glow, base, orbGlow, orbCore = Ring(art.calm)
	local turn = Group(art, art.shown, true)
	for _, orb in ipairs({ orbGlow, orbCore }) do
		Flip(turn, orb, 1, TURN)
		Fade(turn, orb, 1, 1, 1, TURN)
	end
	Fade(turn, base, 1, 1, 1, TURN)
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.3, 0.75, 1, BREATH)
	Fade(breath, glow, 0.75, 0.3, 2, BREATH)
	-- As it comes: the ring comes down onto you from big, its orbs spinning fast, a flash as it
	-- lands, and then it fades into the calm
	local landGlow, landBase, spinGlow, spinCore = Ring(art.strike)
	local flash = Tex(art, art.strike, "proc_spot", "OVERLAY", 0, 0, RING_Y, 320, 130, 0.35)
	local land = Group(art, art.assigned)
	Grow(land, landBase, 2.2, 1, 1, LAND)
	Fade(land, landBase, 0, 1, 1, LAND)
	Fade(land, landBase, 1, 1, 2, 0.7)
	Fade(land, landBase, 1, 0, 3, 0.5)
	local spin = Group(art, art.assigned)
	for order = 1, 5 do
		for _, orb in ipairs({ spinGlow, spinCore }) do
			Flip(spin, orb, order, SPIN)
			Fade(spin, orb, order == 1 and 0 or 1, order < 5 and 1 or 0, order, SPIN)
			if order == 1 then Grow(spin, orb, 2.2, 1, 1, SPIN) end
		end
	end
	local glows = Group(art, art.assigned)
	Fade(glows, landGlow, 0, 0.9, 1, LAND)
	Fade(glows, landGlow, 0.9, 0.9, 2, 0.7)
	Fade(glows, landGlow, 0.9, 0, 3, 0.5)
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 0, 1, LAND) -- waits for the ring to land
	Fade(flashes, flash, 0, 1, 2, 0.07)
	Grow(flashes, flash, 0.5, 1, 2, 0.07)
	Fade(flashes, flash, 1, 0, 3, 0.45)
	Grow(flashes, flash, 1, 1.6, 3, 0.45)
	-- The seconds it has left, in the middle of the ring
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("CENTER", art.parent, "CENTER", 0, RING_Y)
end

-- A strip the stacks fill from the left: min and max as the game counts them
local function Strip(art, layer, file, w, h, low, high, toWhite)
	local bar = CreateFrame("StatusBar", nil, layer)
	bar:SetSize(w, h)
	bar:SetPoint("CENTER", art.parent, "CENTER", 0, PIPS_Y)
	bar:SetStatusBarTexture(MEDIA .. file)
	local fill = bar:GetStatusBarTexture()
	if fill then fill:SetBlendMode("ADD") end
	bar:SetMinMaxValues(low, high)
	bar:SetValue(low)
	art.bars[#art.bars + 1] = { bar, toWhite }
	return bar
end

-- Maelstrom Weapon: five diamonds above your head, lit with the stacks. They don't wait for an
-- animation: the button only shows while the buff is on, and the game fills them
local function Pips(art)
	local layer = art.base
	-- At five, a glow behind them, breathing: a strip that is empty up to four stacks and full at five
	art.full = Strip(art, layer, "pips_glow", PIPS_W * 1.4, PIPS_H * 2.2, STACKS - 1, STACKS, 0)
	art.empty = Tex(art, layer, "pips_empty", "ARTWORK", 0, 0, PIPS_Y, PIPS_W, PIPS_H, 0.2, true)
	art.lit = Strip(art, layer, "pips_full", PIPS_W, PIPS_H, 0, STACKS, 0.35)
	art.lit:SetFrameLevel(art.full:GetFrameLevel() + 2)
	local breath = Group(art, art.shown, true)
	Fade(breath, art.full, 0.45, 1, 1, BREATH)
	Fade(breath, art.full, 1, 0.45, 2, BREATH)
	-- As it comes: the diamonds flash once
	local flash = Tex(art, art.strike, "pips_glow", "OVERLAY", 0, 0, PIPS_Y, PIPS_W * 1.6, PIPS_H * 2.6, 0.4)
	local flashes = Group(art, art.assigned)
	Fade(flashes, flash, 0, 1, 1, 0.08)
	Fade(flashes, flash, 1, 0, 2, 0.5)
	-- The seconds it has left, to the right of them
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("LEFT", art.parent, "CENTER", PIPS_W / 2 + 8, PIPS_Y)
	-- Should the game not fill the diamonds, the stacks as a number, in the middle
	art.count = art.parent:CreateFontString(nil, "OVERLAY")
	art.count:SetPoint("CENTER", art.parent, "CENTER", 0, PIPS_Y)
	art.count:Hide()
end

-- Improved Stormstrike: mana rising on both sides of you
local function Streams(art)
	local function Column(layer, side)
		local x = side * STREAM_X
		return Tex(art, layer, "aura", "BACKGROUND", 0, x, 0, 80, 300, 0),
			Tex(art, layer, "wind_glow", "ARTWORK", 0, x, 0, 64, 256, 0),
			Tex(art, layer, "wind_core", "ARTWORK", 1, x, 0, 64, 256, 0.6)
	end
	-- While it lasts: the mana rising and its glow breathing slowly
	local breath = Group(art, art.shown, true)
	for i, side in ipairs({ -1, 1 }) do
		local glow, windGlow, windCore = Column(art.calm, side)
		local rush = Group(art, art.shown, true)
		for _, wind in ipairs({ windGlow, windCore }) do
			Flip(rush, wind, 1, RUSH[i])
			Fade(rush, wind, 1, 1, 1, RUSH[i]) -- what shows it
		end
		Fade(breath, glow, 0.3, 0.7, 1, BREATH)
		Fade(breath, glow, 0.7, 0.3, 2, BREATH)
	end
	-- As it comes: a flash and a rush of it, then the calm
	local gusts, flashes = Group(art, art.assigned), Group(art, art.assigned)
	for _, side in ipairs({ -1, 1 }) do
		local _, windGlow, windCore = Column(art.strike, side)
		local flash = Tex(art, art.strike, "aura", "OVERLAY", 0, side * STREAM_X, 0, 110, 360, 0.35)
		for order = 1, 3 do
			for _, wind in ipairs({ windGlow, windCore }) do
				Flip(gusts, wind, order, GUST)
				Fade(gusts, wind, 1, order < 3 and 1 or 0, order, GUST)
			end
		end
		Fade(flashes, flash, 0, 1, 1, 0.07)
		Grow(flashes, flash, 0.5, 1, 1, 0.07)
		Fade(flashes, flash, 1, 0, 2, 0.45)
	end
	-- The seconds it has left, under the right one
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("TOP", art.parent, "CENTER", STREAM_X, -150)
end

-- Flurry: a swoosh behind you. No number: three swings use it up
local function Arc(art)
	local calm = Tex(art, art.calm, "arc", "ARTWORK", 0, 0, ARC_Y, 240, 120, 0.2)
	local breath = Group(art, art.shown, true)
	Fade(breath, calm, 0.5, 1, 1, BREATH * 0.6)
	Fade(breath, calm, 1, 0.5, 2, BREATH * 0.6)
	local swoosh = Tex(art, art.strike, "arc", "OVERLAY", 0, 0, ARC_Y, 240, 120, 0.45)
	local burst = Group(art, art.assigned)
	Fade(burst, swoosh, 0, 1, 1, 0.08)
	Grow(burst, swoosh, 0.7, 1.05, 1, 0.08)
	Fade(burst, swoosh, 1, 0, 2, 0.4)
	Grow(burst, swoosh, 1.05, 1.25, 2, 0.4)
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("BOTTOM", art.parent, "CENTER", 0, ARC_Y + 50)
	art.noTimer = true
end

-- Elemental Devastation: a glint over your shoulder, twinkling
local function Glint(art)
	local halo = Tex(art, art.calm, "proc_spot", "BACKGROUND", 0, GLINT_X, GLINT_Y, 110, 110, 0)
	local star = Tex(art, art.calm, "glint", "ARTWORK", 0, GLINT_X, GLINT_Y, 90, 90, 0.3)
	local twinkle = Group(art, art.shown, true)
	Fade(twinkle, star, 0.55, 1, 1, 0.8)
	Fade(twinkle, star, 1, 0.55, 2, 0.8)
	Fade(twinkle, halo, 0.3, 0.6, 1, 0.8)
	Fade(twinkle, halo, 0.6, 0.3, 2, 0.8)
	local burst = Tex(art, art.strike, "glint", "OVERLAY", 0, GLINT_X, GLINT_Y, 90, 90, 0.5)
	local flash = Group(art, art.assigned)
	Fade(flash, burst, 0, 1, 1, 0.08)
	Grow(flash, burst, 0.4, 1.6, 1, 0.08)
	Fade(flash, burst, 1, 0, 2, 0.5)
	Grow(flash, burst, 1.6, 1, 2, 0.5)
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("TOP", art.parent, "CENTER", GLINT_X, GLINT_Y - 48)
end

-- The cooldowns: a soft glow behind you, breathing
local function Aura(art)
	local glow = Tex(art, art.calm, "aura", "BACKGROUND", 0, 0, AURA_Y, 200, 400, 0)
	local breath = Group(art, art.shown, true)
	Fade(breath, glow, 0.5, 1, 1, BREATH)
	Fade(breath, glow, 1, 0.5, 2, BREATH)
	local rise = Tex(art, art.strike, "aura", "BACKGROUND", 1, 0, AURA_Y, 200, 400, 0.3)
	local flash = Group(art, art.assigned)
	Fade(flash, rise, 0, 1, 1, 0.15)
	Grow(flash, rise, 0.6, 1.1, 1, 0.15)
	Fade(flash, rise, 1, 0, 2, 0.7)
	Grow(flash, rise, 1.1, 1.3, 2, 0.7)
	art.timer = art.parent:CreateFontString(nil, "OVERLAY")
	art.timer:SetPoint("CENTER", art.parent, "CENTER", 0, AURA_TIMER_Y)
end

local DRAW = { orbs = Orbs, pips = Pips, streams = Streams, arc = Arc, glint = Glint, aura = Aura }

-- A proc's drawing inside parent, centred on it, in layers: the strike, the calm and the base
local function Draw(parent, key)
	local art = { parent = parent, key = key, shown = {}, assigned = {}, tinted = {}, bars = {} }
	local draw = DRAW[byKey[key].draw]
	-- base: what shows as it is (the diamonds), at full strength
	for _, layer in ipairs({ "calm", "strike", "base" }) do
		local frame = CreateFrame("Frame", nil, parent)
		frame:SetAllPoints(parent)
		art[layer] = frame
	end
	draw(art)
	arts[#arts + 1] = art
	if db then Fit(art) end
	return art
end

-- The container's button: the drawing goes in, and its animations to the game
local function Dress(button, box, e)
	button:SetAllPoints(box)
	button:EnableMouse(false)
	local art = Draw(button, e.key)
	art.live = true
	art.ready = pcall(function()
		for _, group in ipairs(art.shown) do button:AddAuraShownAnimation(group) end
		for _, group in ipairs(art.assigned) do button:AddAuraAssignedAnimation(group) end
	end)
	-- The time left is secret in combat: the game fills the text in itself
	local options = Formatter() and { textFormatter = Formatter() }
	if art.noTimer then
		art.timer:Hide()
	elseif not (pcall(button.SetDurationText, button, art.timer, options)
		or options and pcall(button.SetDurationText, button, art.timer)) then
		art.noTimer = true
		art.timer:Hide()
	end
	-- And the stacks: the diamonds, or at least the number
	if art.lit then
		art.stacks = button.SetApplicationBar and pcall(button.SetApplicationBar, button, art.lit, { maxApplications = STACKS })
		if art.stacks then
			art.five = pcall(button.SetApplicationBar, button, art.full,
				{ minApplications = STACKS - 1, maxApplications = STACKS })
		else
			art.lit:Hide()
			art.full:Hide()
			-- Its font first: the game fills in a text bound to it, and can't without one
			pcall(ns.UseFont, art.count, ns.FONTS and ns.FONTS[ns.db.range.font], 22, "OUTLINE")
			if button.SetApplicationCount and pcall(button.SetApplicationCount, button, art.count) then
				art.count:Show()
			end
		end
		if not art.five then art.full:Hide() end
	end
	e.dressed = art
end

local function Passive(id)
	if not (C_Spell and C_Spell.IsSpellPassive) then return false end
	local passive = C_Spell.IsSpellPassive(id)
	if ns.IsSecret(passive) then return false end
	return passive == true
end

-- The spells a proc watches: Forever's, and any other the addon saw by those names, less the ones it
-- saw always on (a passive, not the proc)
local function WatchList(e)
	local spells, ids = {}, {}
	local function Add(id)
		if spells[id] or db.ignored[id] or Passive(id) then return end
		spells[id] = true
		ids[#ids + 1] = id
	end
	for _, id in ipairs(e.spells) do Add(id) end
	for id, key in pairs(db.learned) do
		if key == e.key then Add(id) end
	end
	table.sort(ids)
	return spells, table.concat(ids, ", ")
end

-- The samples: while you move the displays (the procs you have on) and for a few seconds when you
-- try one
local function ShowSample(e, show)
	if show == e.sampleShown then return end
	e.sampleShown = show
	if show then e.sampleStart = GetTime() end
	e.sampleFrame:SetShown(show)
	for _, list in ipairs({ e.sample.shown, e.sample.assigned }) do
		for _, group in ipairs(list) do
			if show then group:Play() else group:Stop() end
		end
	end
end

function ns.UpdateProcsSample()
	if not spot then return end
	local any = false
	for _, e in ipairs(EFFECTS) do
		local show = (ns.unlocked and db[e.key].enabled and ns.IsShaman() and Talented(e)) or GetTime() < (e.testUntil or 0)
		ShowSample(e, show and true or false)
		any = any or show
	end
	spot:SetShown(any and true or false)
end

-- Shows a proc's sample a moment (or both's), as you change how it looks
function ns.PeekProcs(key)
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then e.testUntil = max(e.testUntil or 0, GetTime() + TEST_SECONDS) end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

-- And its burst again, as if the buff had just come
function ns.TestProcs(key)
	for _, e in ipairs(EFFECTS) do
		if not key or key == e.key then
			if e.sampleShown then
				e.sampleStart = GetTime()
				for _, group in ipairs(e.sample.assigned) do
					group:Stop()
					group:Play()
				end
			end
			e.testUntil = GetTime() + TEST_SECONDS
		end
	end
	ns.UpdateProcsSample()
	C_Timer.After(TEST_SECONDS + 0.1, ns.UpdateProcsSample)
end

function ns.StyleProcs()
	if not place then return end
	local scale = db.size / 100
	local fight = InCombatLockdown()
	spot:SetScale(scale)
	spot:SetSize(WIDTH, HEIGHT)
	for _, art in ipairs(arts) do
		if art.live and fight then pending = true else Fit(art) end
	end
	-- What the game shows, and the box it hangs from, can't be touched in a fight
	if fight then
		pending = true
	else
		place:SetSize(WIDTH * scale, HEIGHT * scale)
		ns.PlaceFrame(place)
		if place.mover then place.mover:SetSize(WIDTH * scale + 16, HEIGHT * scale + 16) end
		for _, e in ipairs(EFFECTS) do
			if e.holder then
				e.holder:SetScale(scale)
				e.holder:SetSize(WIDTH, HEIGHT)
				e.holder:SetShown(db[e.key].enabled and true or false)
			end
		end
	end
	ns.UpdateProcsSample()
end

function ns.SetProcsSize(size)
	db.size = size
	ns.StyleProcs()
end

-- Where it is, from the middle of the screen. A place saved by dragging may hang from another
-- corner: then it's measured
local function Measure()
	local x, y = place:GetCenter()
	local cx, cy = UIParent:GetCenter()
	if not (x and cx) or ns.IsSecret(x) or ns.IsSecret(y) then return end
	return floor(x - cx + 0.5), floor(y - cy + 0.5)
end

function ns.ProcsOffset()
	local p = ns.db.positions.procs
	if p and p[1] == "CENTER" and p[2] == "CENTER" then return p[3], p[4] end
	if p and place then
		local x, y = Measure()
		if x then return x, y end
	end
	return DEFAULT_POINT[3], DEFAULT_POINT[4]
end

function ns.MoveProcs(x, y)
	ns.db.positions.procs = { "CENTER", "CENTER", x, y }
	ns.StyleProcs()
end

-- Built out of combat. A list that changes builds a new one; containers can't be thrown away, so
-- the old one is switched off
local function Build(e)
	if InCombatLockdown() then
		pending = true
		return
	end
	if e.broken or not (ns.IsShaman() and CustomAuraContainerAuraProcessingPolicy and C_UnitAuras) then return end
	local spells, list = WatchList(e)
	if not Talented(e) then list = "" end -- not your build: nothing to watch
	if list == e.watching then return end
	if e.container then
		pcall(e.container.SetEnabled, e.container, false)
		e.holder:Hide()
		e.holder, e.container, e.dressed = nil, nil, nil
	end
	e.watching = list
	if list == "" then return end
	local box = CreateFrame("Frame", nil, UIParent)
	box:SetSize(WIDTH, HEIGHT)
	box:SetFrameStrata("BACKGROUND")
	box:SetPoint("CENTER", place, "CENTER")
	local ok, aurasBox = pcall(CreateFrame, "AuraContainer", nil, box, "CustomAuraContainerTemplate")
	if not ok or not aurasBox then
		e.broken = true
		return
	end
	aurasBox:SetAllPoints(box)
	aurasBox:SetEnabled(false)
	aurasBox:SetAuraProcessingPolicy(CustomAuraContainerAuraProcessingPolicy.None)
	if not pcall(aurasBox.AddAuraSlot, aurasBox, "ShamanGodProc" .. e.key, "HELPFUL", {
		candidateFilters = { includeSpellIDs = spells },
		initializeFrame = function(button) Dress(button, box, e) end,
	}) then
		e.broken = true
		return
	end
	aurasBox:SetUnit("player")
	aurasBox:SetEnabled(true)
	e.holder, e.container, e.watching = box, aurasBox, list
	ns.StyleProcs()
end

local function BuildAll()
	for _, e in ipairs(EFFECTS) do Build(e) end
end

-- Out of combat the addon can read your buffs: one of these procs with another number joins its
-- list, and one that never ends (a passive) leaves it
local function Learn()
	if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
	local byName = {}
	for _, e in ipairs(EFFECTS) do
		for _, id in ipairs(e.spells) do
			local name = SpellName(id)
			if name then byName[name] = e end
		end
	end
	local changed = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura or ns.IsSecret(aura) then break end
		local name, id, duration = aura.name, aura.spellId, aura.duration
		local e = not (ns.IsSecret(name) or ns.IsSecret(id) or ns.IsSecret(duration)) and byName[name]
		if e and type(id) == "number" then
			if type(duration) == "number" and duration > 0 then
				if db.ignored[id] then
					db.ignored[id] = nil
					changed[e] = true
				end
				if not e.default[id] and db.learned[id] ~= e.key then
					db.learned[id] = e.key
					changed[e] = true
				end
			elseif not e.default[id] and not db.ignored[id] then
				-- No end: a passive by that name. Not the proc's own number: Nature's Swiftness has no
				-- end either, it lasts until you use it
				db.ignored[id] = true
				changed[e] = true
			end
		end
	end
	for e in pairs(changed) do Build(e) end
end

-- /shamangod procs: shows them and says what each watches
local function Report()
	if not ns.IsShaman() then return end
	-- The ones your build has, or all of them if it has none yet
	local any = false
	for _, e in ipairs(EFFECTS) do
		if Talented(e) then
			ns.TestProcs(e.key)
			any = true
		end
	end
	if not any then ns.TestProcs() end
	for _, e in ipairs(EFFECTS) do
		local name = ns.ProcName(e.key)
		if not Talented(e) then
			ns.Print(format(L.PROCS_NO_TALENT, name))
		elseif not e.container then
			ns.Print(format(L.PROCS_NOT_READY, name))
		elseif e.dressed and not e.dressed.ready then
			ns.Print(format(L.PROCS_REFUSED, name))
		else
			ns.Print(format(L.PROCS_WATCHING, name, e.watching))
			if e.dressed and e.dressed.lit and not e.dressed.stacks then ns.Print(format(L.PROCS_NO_STACKS, name)) end
		end
	end
end
ns.commands.procs = Report

-- For the tests
function ns.ProcsState(key)
	local e = byKey[key]
	return { holder = e.holder, container = e.container, dressed = e.dressed, sample = e.sample,
		sampleFrame = e.sampleFrame, place = place, spot = spot }
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.procs
		place = CreateFrame("Frame", "ShamanGodProcs", UIParent)
		place:SetSize(WIDTH, HEIGHT)
		spot = CreateFrame("Frame", nil, place)
		spot:SetPoint("CENTER")
		spot:SetFrameStrata("BACKGROUND")
		spot:Hide()
		for _, e in ipairs(EFFECTS) do
			e.sampleFrame = CreateFrame("Frame", nil, spot)
			e.sampleFrame:SetAllPoints(spot)
			e.sampleFrame:Hide()
			e.sample = Draw(e.sampleFrame, e.key)
		end
		-- Their countdowns as the real ones would go, from the moment each sample shows; the
		-- diamonds lighting up one a second, all five, and again
		spot:SetScript("OnUpdate", function()
			local now = GetTime()
			for _, e in ipairs(EFFECTS) do
				if e.sampleShown then
					local since = now - e.sampleStart
					e.sample.timer:SetText(e.seconds > 0 and format("%d", max(ceil(e.seconds - since), 1)) or "")
					if e.sample.lit then
						local stacks = floor(since / 0.8) % (STACKS + 2) + 1
						stacks = min(stacks, STACKS)
						e.sample.lit:SetValue(stacks)
						e.sample.full:SetValue(stacks)
					end
				end
			end
		end)
		ns.Movable(place, "procs", DEFAULT_POINT, L.PROCS_NAME)
		-- Dragged: kept as an offset from the middle, as the options set it
		place.mover:HookScript("OnDragStop", function()
			local x, y = Measure()
			if x then ns.MoveProcs(x, y) end
			if ns.RefreshOptionsPage then ns.RefreshOptionsPage("procs") end
		end)
		table.insert(ns.refreshers, ns.StyleProcs)
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		-- Talents learnt or reset: each proc is watched or left according to your build
		for _, name in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED" }) do
			pcall(self.RegisterEvent, self, name)
		end
		Learn()
		BuildAll()
		ns.StyleProcs()
	elseif event == "UNIT_AURA" then
		Learn()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" or event == "CHARACTER_POINTS_CHANGED" then
		BuildAll()
		ns.UpdateProcsSample()
	elseif event == "PLAYER_REGEN_ENABLED" then
		Learn()
		if pending then
			pending = false
			BuildAll()
			ns.StyleProcs()
		end
	end
end)
