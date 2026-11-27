local addonName, ns = ...
local L = ns.L

-- The shaman's colour (#0070DD), for the options, the handles and the notes
ns.ACCENT = { 0, 0.44, 0.87 }

-- Settings: whatever is missing from the saved ones is filled in from here
local defaults = {
	buffs = {
		enabled = true,
		shield = true,
		shieldChoice = "auto", -- auto (the last one you cast) | lightning | water
		weapon = true,
		weaponChoice = "auto", -- auto (the last one you cast) | rockbiter | flametongue | frostbrand | windfury
		warnMinutes = 2, -- a reminder shows this long before a buff ends
		combat = false, -- in a fight the game hides your buffs: the reminders would only guess
		click = true, -- clicking a reminder casts it, out of combat
	},
	lastShield = nil, -- the shield you cast last: lightning | water
	lastWeapon = nil, -- and the weapon imbue
	imbueIDs = {}, -- the game's enchant id of each imbue, learnt as you cast them: id -> imbue
	-- Herbalism or Mining: Find Herbs or Find Minerals on out in the world (Gathering.lua, the
	-- family's shared file). last: the one you had on last
	gather = { enabled = true },
	-- Ankh, Shiny Fish Scales and Fish Oil running low (Reagents.lua, the family's shared file), not
	-- with the legacy talent Reagent Economy
	reagents = { enabled = true, buy = false, map = true },
	-- Your class's buffs someone in your group lacks (GroupBuffs.lua, shared): the shaman has none in
	-- Forever, so this never shows here; the switch is there as in the rest of the family
	groupBuffs = { enabled = true },
	-- Gear under 25% and 2 free bag slots or fewer (Repair.lua, shared)
	repair = { enabled = true, low = 25, bags = 2, auto = false },
	groupNeeds = { enabled = true, anywhere = false, blessing = "wisdom" },
	-- Your totems side by side, each with the time it has left, and a red flash as one goes
	totems = {
		enabled = true,
		size = 36,
		time = true,
		fade = true, -- a totem that ends or is killed turns red and fades out in its place
		onlyCombat = false,
		lasts = {}, -- by totem name: how long it lasts, as the game said
		slots = {}, -- by spell id: which slot (element) the game put it in
	},
	-- The five-second rule: how long until your Spirit gives mana back, then each tick
	mana = {
		enabled = true, width = 160, height = 8, text = true, ticks = true, label = true,
		onlyCombat = true, -- out of a fight it only gets in the way
		colors = {
			wait = { r = 0.45, g = 0.5, b = 0.62 }, -- the five seconds without regen
			regen = { r = 0.2, g = 0.5, b = 0.85 }, -- your mana coming back: the shaman's blue
		},
	},
	-- What a protection potion (or a priest's Power Word: Shield) still absorbs, each in its colour
	absorb = {
		enabled = true, width = 160, height = 14, text = true, time = true,
		icon = true, -- the potion's icon on a tag at its left end, as the mana bar has MP5
		colors = {
			fire = { r = 1, g = 0.42, b = 0.1 },
			frost = { r = 0.45, g = 0.75, b = 1 },
			nature = { r = 0.4, g = 0.85, b = 0.3 },
			shadow = { r = 0.62, g = 0.38, b = 0.85 },
			arcane = { r = 0.85, g = 0.55, b = 1 },
			holy = { r = 1, g = 0.85, b = 0.35 },
			powerWord = { r = 1, g = 0.92, b = 0.6 }, -- and a shield the addon can't tell
			-- Every class's shield, should one land on you: as MageGod's and WarlockGod's bars
			barrier = { r = 0.52, g = 0.78, b = 0.92 },
			manaShield = { r = 0.6, g = 0.5, b = 1 },
			fireWard = { r = 1, g = 0.5, b = 0.15 },
			frostWard = { r = 0.75, g = 0.95, b = 1 },
			ward = { r = 0.62, g = 0.4, b = 1 },
			sacrifice = { r = 0.42, g = 0.3, b = 0.78 },
		},
	},
	-- A big cooldown's icon big in the middle each time it's ready again: each spell its switch
	pulse = {
		enabled = true,
		spells = {
			stormstrike = true, swiftness = true, mastery = true, farseer = true, manaTide = true, reincarnation = true,
		},
		early = false, -- Stormstrike only when a dodge or a parry brings it back (Improved Stormstrike)
		size = 80,
		alpha = 90, -- %
		color = { r = 0.35, g = 0.65, b = 1 }, -- the shine behind it
	},
	-- Your shocks and Stormstrike on your enemies, beside their nameplates, with their seconds
	debuffs = { enabled = true, flame = true, frost = true, stormstrike = true, size = 22, time = true },
	-- Earth Shock's icon beside your target when it casts and Earth Shock can stop it
	interrupt = { enabled = true },
	-- A bar for each weapon's next swing
	swing = {
		enabled = true, main = true, off = true,
		width = 180, height = 14, icon = true, time = true,
		hideBlizzard = true, -- the game's own swing timers, off while these show
		colors = {
			main = { r = 0.2, g = 0.55, b = 1 },
			off = { r = 0.45, g = 0.75, b = 1 },
		},
	},
	-- Clearcasting and Maelstrom Weapon, drawn around you by the game itself
	procs = {
		size = 40, -- %: small around your character, as HunterGod's
		alpha = 60, -- the burst as it comes, %
		calm = 20, -- while it lasts: faint, %
		timer = true, -- the seconds it has left
		timerSize = 20,
		clearcasting = { enabled = true, color = { r = 0.3, g = 0.75, b = 1 } },
		maelstrom = { enabled = true, color = { r = 0.55, g = 0.6, b = 1 } },
		stormstrike = { enabled = true, color = { r = 0.3, g = 0.85, b = 1 } }, -- mana: aqua
		flurry = { enabled = true, color = { r = 1, g = 0.82, b = 0.4 } },
		devastation = { enabled = true, color = { r = 1, g = 0.45, b = 0.25 } },
		mastery = { enabled = true, color = { r = 0.6, g = 0.55, b = 1 } },
		farseer = { enabled = true, color = { r = 1, g = 0.35, b = 0.2 } },
		swiftness = { enabled = true, color = { r = 0.45, g = 1, b = 0.5 } },
		learned = {}, -- other spells the addon saw by those names
		ignored = {}, -- ones it saw always on: a passive, not the proc
	},
	-- At the class trainer: when the talent reset price drops. The trainer options seen to lead to the reset
	respec = { enabled = true, options = {} },
	range = {
		enabled = true,
		threat = true,
		threatPct = 90, -- warn from this % of the tank's threat, as the game's tooltip shows it
		onlyCombat = false,
		style = "text", -- text | icon | both
		anchor = "plate", -- plate | free
		plateSide = "top", -- top | bottom | left | right
		plateGap = 2,
		units = "yards", -- yards | meters
		display = "number", -- number | bracket
		font = "fredoka", -- fredoka | changa | game
		showState = false,
		farGlow = true, -- glowing in the last 5 yards of your reach
		textSize = 26,
		colors = {
			melee = { r = 1, g = 0.2, b = 0.2 },
			shock = { r = 1, g = 0.82, b = 0 },
			ranged = { r = 0.3, g = 1, b = 0.3 },
			far = { r = 0.45, g = 0.8, b = 1 },
			out = { r = 0.6, g = 0.6, b = 0.6 },
		},
	},
	minimapButton = { hide = false, angle = 215 },
	positions = {},
}
ns.DEFAULTS = defaults

local function Fill(saved, default)
	for k, v in pairs(default) do
		if saved[k] == nil then
			saved[k] = type(v) == "table" and Fill({}, v) or v
		elseif type(v) == "table" and type(saved[k]) == "table" then
			Fill(saved[k], v)
		end
	end
	return saved
end

-- Every ...God addon is loaded on every character: on another class this one says nothing in the
-- chat (the shared files' vendor lines would repeat the right addon's), unless you typed its command
function ns.Print(msg)
	if not ns.IsShaman() and not ns.inCommand then return end
	print(L.PREFIX .. msg)
end

-- Fonts as shared font objects, one per file, size and outline, applied with SetFontObject.
-- Each text loading the font file itself (SetFont on the FontString) left some texts undrawn in
-- Forever: FarmGod's tabs, 23 Nov 2026, had their text, shown, at full alpha and with a width,
-- and nothing on screen. The game's font goes in first, so a font that can't load still shows
ns.THIN_FONT = "Fonts\\ARIALN.TTF" -- the game's narrow font, for small numbers that shouldn't weigh
local fontObjects, fontCount = {}, 0
function ns.UseFont(fontString, file, size, flags)
	local gameFont = GameFontNormal:GetFont()
	file, flags = file or gameFont, flags or ""
	local key = file .. "|" .. size .. "|" .. flags
	local font = fontObjects[key]
	if not font then
		fontCount = fontCount + 1
		font = CreateFont("ShamanGodFont" .. fontCount)
		font:SetFont(gameFont, size, flags)
		font:SetFont(file, size, flags)
		fontObjects[key] = font
	end
	-- The font object brings its own colour and shadow: the text keeps the ones it had
	local r, g, b, a = fontString:GetTextColor()
	local sx, sy = fontString:GetShadowOffset()
	local sr, sg, sb, sa = fontString:GetShadowColor()
	fontString:SetFontObject(font)
	if r then fontString:SetTextColor(r, g, b, a) end
	if sx then fontString:SetShadowOffset(sx, sy) end
	if sr then fontString:SetShadowColor(sr, sg, sb, sa) end
end

-- Forever hides some values from addons during combat
function ns.IsSecret(value)
	return issecretvalue and issecretvalue(value) or false
end

function ns.IsShaman()
	return select(2, UnitClass("player")) == "SHAMAN"
end

function ns.SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return (GetSpellInfo(id))
end

function ns.SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture(id)
end

-- Do you know any of these ranks? Forever may give a spell other ids: then the spellbook
-- answers for its name
function ns.Knows(ids)
	for _, id in ipairs(ids) do
		local known
		if IsPlayerSpell then known = IsPlayerSpell(id) elseif IsSpellKnown then known = IsSpellKnown(id) end
		if not ns.IsSecret(known) and known then return true end
	end
	local name = ns.SpellName(ids[1])
	if name and C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(name)
		return type(info) == "table" and not ns.IsSecret(info)
	end
	return false
end

-- Have you put points in this talent? The spell it gives you, or its name in your talent trees with
-- a rank (Forever's talents keep one number for every rank)
function ns.HasTalent(id)
	if ns.Knows({ id }) then return true end
	local name = ns.SpellName(id)
	if not (name and GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return false end
	for tab = 1, GetNumTalentTabs() or 0 do
		for i = 1, GetNumTalents(tab) or 0 do
			local talent, _, _, _, rank = GetTalentInfo(tab, i)
			if talent == name and type(rank) == "number" and not ns.IsSecret(rank) and rank > 0 then return true end
		end
	end
	return false
end

-- The addon's round font over the game's one, in case it can't load (a new file needs the
-- game restarted)
ns.FONTS = {
	fredoka = "Interface\\AddOns\\ShamanGod\\media\\FredokaOne-Regular.ttf",
	changa = "Interface\\AddOns\\ShamanGod\\media\\Changa-Bold.ttf",
}
function ns.FancyFont(fontString, size, flags)
	ns.UseFont(fontString, ns.FONTS[ns.db.range.font], size, flags)
end

-- The thin letters of the bars: the game's narrow Arial
function ns.ThinFont(fontString, size)
	ns.UseFont(fontString, ns.THIN_FONT, size, "")
end

-- One pixel of the screen in a frame's own units: an edge one UI unit wide comes out blurry, or
-- not at all, depending on your UI scale
function ns.OnePixel(frame)
	if not (PixelUtil and PixelUtil.GetPixelToUIUnitFactor) then return 1 end
	local scale = frame:GetEffectiveScale()
	if ns.IsSecret(scale) or not scale or scale <= 0 then return 1 end
	return PixelUtil.GetPixelToUIUnitFactor() / scale
end

-- Each module adds the function that redraws it; the options call them all
ns.refreshers = {}
function ns.RefreshAll()
	for _, refresh in ipairs(ns.refreshers) do
		refresh()
	end
end

-- Displays the player can drag around while they are unlocked
ns.movers = {}
ns.unlocked = false

function ns.PlaceFrame(frame)
	local p = ns.db.positions[frame.moverKey]
	-- Some displays sit next to something of the game's until you move them
	if not p and frame.placeDefault and frame:placeDefault() then return end
	p = p or frame.defaultPoint
	frame:ClearAllPoints()
	frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- While unlocked each display gets a box on top of it, big enough to grab
local function SizeHandle(frame)
	local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
	if ns.IsSecret(w) or ns.IsSecret(h) then w, h = 0, 0 end
	frame.mover:SetSize(max(w + 16, 140), max(h + 16, 44))
end

function ns.Movable(frame, key, defaultPoint, label)
	frame.moverKey = key
	frame.defaultPoint = defaultPoint
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("CENTER")
	handle:SetFrameLevel(frame:GetFrameLevel() + 20)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if not InCombatLockdown() then frame:StartMoving() end
	end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local point, _, relPoint, x, y = frame:GetPoint()
		if not ns.IsSecret(x) and x then
			ns.db.positions[key] = { point, relPoint, x, y }
		end
	end)
	local box = handle:CreateTexture(nil, "BACKGROUND")
	box:SetAllPoints()
	box:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.4)
	local name = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("CENTER")
	name:SetText(label)
	handle:Hide()
	frame.mover = handle
	ns.movers[key] = frame
	ns.PlaceFrame(frame)
end

function ns.SetUnlocked(on)
	-- On another class nothing of this addon shows, so there's nothing to move
	if on and not ns.IsShaman() then
		print(L.PREFIX .. L.OTHER_CLASS) -- always: you just asked (a command, the button, the minimap)
		return
	end
	if InCombatLockdown() then
		ns.Print(L.NOT_IN_COMBAT)
		return
	end
	ns.unlocked = on
	if not on then
		for _, frame in pairs(ns.movers) do ns.PlaceFrame(frame) end
	end
	ns.RefreshAll() -- while unlocked the displays show a sample, so the boxes fit them
	for _, frame in pairs(ns.movers) do
		SizeHandle(frame)
		frame.mover:SetShown(on)
	end
	ns.Print(on and L.UNLOCKED or L.LOCKED)
end

-- Slash command words: each module adds its own
ns.commands = {}

local function Help()
	for _, line in ipairs(L.HELP) do
		print(line)
	end
end

ns.commands.unlock = function() ns.SetUnlocked(true) end
ns.commands.desbloquear = ns.commands.unlock
ns.commands.lock = function() ns.SetUnlocked(false) end
ns.commands.bloquear = ns.commands.lock
ns.commands.help = Help
ns.commands.ayuda = Help

SLASH_SHAMANGOD1 = "/shamangod"
SLASH_SHAMANGOD2 = "/chaman"
SlashCmdList.SHAMANGOD = function(msg)
	local word = strlower(strtrim(msg or ""))
	if word == "" then
		if ns.ToggleOptions then ns.ToggleOptions() end
		return
	end
	local command = ns.commands[word]
	if command then
		ns.inCommand = true
		local ok, err = pcall(command, word)
		ns.inCommand = false
		if not ok then error(err, 0) end
	else
		Help()
	end
end

-- Settings saved by an older version, brought up to date
local SETTINGS_VERSION = 2
function ns.MigrateSettings(saved, fresh)
	-- The first build drew the procs bigger and stronger: what was left as it came gets the family's
	-- small, faint look (HunterGod 1.5.1)
	if not fresh and (saved.version or 1) < 2 and type(saved.procs) == "table" then
		local procs, new = saved.procs, defaults.procs
		if procs.size == 60 then procs.size = new.size end
		if procs.alpha == 70 then procs.alpha = new.alpha end
		if procs.calm == 35 then procs.calm = new.calm end
	end
	saved.version = SETTINGS_VERSION
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(self, event, name)
	if name ~= addonName then return end
	local fresh = ShamanGodDB == nil
	ShamanGodDB = Fill(ShamanGodDB or {}, defaults)
	ns.db = ShamanGodDB
	ns.MigrateSettings(ShamanGodDB, fresh)
	self:UnregisterEvent("ADDON_LOADED")
end)
