local _, ns = ...
local L = ns.L

-- Your shield and your weapon's imbue: an icon above you while one is missing (grey) or about to run
-- out (in colour, with its time). A click casts it, out of combat. Every rank of each spell: the name
-- covers them all, the ids say which you know
local SHIELDS = {
	lightning = { 324, 325, 905, 945, 8134, 10431, 10432 }, -- Lightning Shield
	water = { 408510 }, -- Water Shield: a Restoration talent in Forever
}
local SHIELD_ORDER = { "lightning", "water" }
local IMBUES = {
	rockbiter = { 8017, 8018, 8019, 10399, 16314, 16315, 16316 }, -- Rockbiter Weapon
	flametongue = { 8024, 8027, 8030, 16339, 16341, 16342 }, -- Flametongue Weapon
	frostbrand = { 8033, 8038, 10456, 16355, 16356 }, -- Frostbrand Weapon
	windfury = { 8232, 8235, 10486, 16362 }, -- Windfury Weapon
}
local IMBUE_ORDER = { "rockbiter", "flametongue", "frostbrand", "windfury" }
local BEST_IMBUE = { "windfury", "flametongue", "rockbiter" } -- before you've cast one: the best you know
ns.SHIELDS, ns.SHIELD_ORDER, ns.IMBUES, ns.IMBUE_ORDER = SHIELDS, SHIELD_ORDER, IMBUES, IMBUE_ORDER
-- How long each lasts until the game says otherwise. Forever's imbues last an hour, not five minutes
local SHIELD_TIME, IMBUE_TIME = 600, 3600
local MAIN_HAND = INVSLOT_MAINHAND or 16

local db
local byName = {} -- spell name -> { kind = "shield" | "imbue", key }
local known = { shield = {}, imbue = {} }
-- By kind: GetTime() when it runs out (math.huge for no end), false when it isn't on, nil while the
-- addon hasn't seen it yet
local ends = {}
local wearing = {} -- by kind: the key of what's on
local lasts = {} -- by spell key: how long it lasts, as the game said last time
local inCombat = false
local frames = {} -- by kind: the icon in the row of reminders
local shownSpell = {} -- by kind: what a click casts now

local function Learn()
	wipe(byName)
	for key, ids in pairs(SHIELDS) do
		local name = ns.SpellName(ids[1])
		if name then byName[name] = { kind = "shield", key = key } end
		known.shield[key] = ns.Knows(ids)
	end
	for key, ids in pairs(IMBUES) do
		local name = ns.SpellName(ids[1])
		if name then byName[name] = { kind = "imbue", key = key } end
		known.imbue[key] = ns.Knows(ids)
	end
end

local function AurasHidden()
	return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
end

-- Reads your shield from your buffs; false when the game hides them (in combat, in Forever). Then
-- what you cast keeps the count
local function ScanShield()
	if AurasHidden() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
	local found
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		if ns.IsSecret(aura) or ns.IsSecret(aura.name) or ns.IsSecret(aura.expirationTime) then return false end
		local spell = byName[aura.name]
		if spell and spell.kind == "shield" and not found then
			local duration = aura.duration
			if type(duration) == "number" and not ns.IsSecret(duration) and duration > 0 then lasts[spell.key] = duration end
			local expires = aura.expirationTime
			found = { key = spell.key, ends = type(expires) == "number" and expires > 0 and expires or math.huge }
		end
	end
	ends.shield = found and found.ends or false
	wearing.shield = found and found.key
	return true
end

local function HasWeapon()
	return GetInventoryItemID("player", MAIN_HAND) ~= nil
end

-- Reads your main hand's imbue; false when the game hides it
local function ScanWeapon()
	if not GetWeaponEnchantInfo then return false end
	local has, expiration, _, enchantID = GetWeaponEnchantInfo()
	if ns.IsSecret(has) or ns.IsSecret(expiration) then return false end
	if not has then
		ends.weapon, wearing.weapon = false, nil
		return true
	end
	local id = not ns.IsSecret(enchantID) and enchantID or nil
	ends.weapon = type(expiration) == "number" and GetTime() + expiration / 1000 or math.huge
	wearing.weapon = id and ns.db.imbueIDs[id] or "other"
	return true, id
end

local function Scan()
	ScanShield()
	ScanWeapon()
end

-- The one to remind you of: the one you chose, or the last one you cast, or the best you know
local function Wanted(kind)
	local choice = kind == "shield" and db.shieldChoice or db.weaponChoice
	local last = kind == "shield" and ns.db.lastShield or ns.db.lastWeapon
	local pick = choice == "auto" and last or choice
	if pick and known[kind][pick] then return pick end
	for _, key in ipairs(kind == "shield" and SHIELD_ORDER or BEST_IMBUE) do
		if known[kind][key] then return key end
	end
end

-- Whether what's on will do: any one when you leave it to the addon, else the one you chose. An
-- imbue the addon hasn't seen you cast (another number, a sharpening stone) is left alone
local function Fits(kind, want)
	local on = wearing[kind]
	if not on then return false end
	local choice = kind == "shield" and db.shieldChoice or db.weaponChoice
	if choice == "auto" or on == "other" then return true end
	return on == want
end

local function Away()
	local dead = UnitIsDeadOrGhost("player")
	if ns.IsSecret(dead) then dead = false end
	if dead or (UnitOnTaxi and UnitOnTaxi("player")) then return true end
	local mounted = IsMounted and IsMounted()
	if not ns.IsSecret(mounted) and mounted then return true end
	-- In Ghost Wolf you can't cast them
	local form = GetShapeshiftForm and GetShapeshiftForm()
	return type(form) == "number" and not ns.IsSecret(form) and form > 0
end

local function SpellsOf(kind)
	return kind == "shield" and SHIELDS or IMBUES
end

-- What each reminder shows now: { icon, left (0 when it's missing), spell } or nil
local function Reminder(kind)
	local on = kind == "shield" and db.shield or kind == "weapon" and db.weapon
	if not (db.enabled and on) then return end
	if kind == "weapon" and not HasWeapon() then return end
	local e = ends[kind]
	local want = Wanted(kind == "weapon" and "imbue" or "shield")
	if e == nil or not want then return end -- not seen yet, or nothing learnt
	local fits = Fits(kind, want)
	local left = 0
	if e and fits then
		left = e - GetTime()
		if left > db.warnMinutes * 60 then return end
		left = max(left, 0)
	end
	local key = fits and wearing[kind] ~= "other" and wearing[kind] or want
	local ids = SpellsOf(kind == "weapon" and "imbue" or "shield")[key]
	return { icon = ns.SpellIcon(ids[1]), left = left, spell = ns.SpellName(ids[1]) }
end

local function Clock(seconds)
	seconds = floor(seconds)
	return format("%d:%02d", floor(seconds / 60), seconds % 60)
end
ns.Clock = Clock

-- Herbalism or Mining without its tracking on, out in the world and out of combat (Gathering.lua)
local function GatherReminder()
	if inCombat then return end
	local dead = UnitIsDeadOrGhost("player")
	if not ns.IsSecret(dead) and dead then return end
	local g = ns.GatherReminder and ns.GatherReminder()
	if g then return { icon = g.icon, left = 0, spell = g.spell } end
end

-- Reagents running low (Reagents.lua): the item's icon with how many are left, grey with none. No
-- click (a reagent isn't cast): the tooltip says what spends it. Out of combat, like the gathering one
local REAGENT_SLOTS = 4
local reagentShown = {} -- by slot: the reminder Reagents.lua gave

local function ItemIcon(item)
	return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item) or GetItemIcon and GetItemIcon(item)
end

local function Reagent_OnEnter(self)
	local r = reagentShown[self.slot]
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.item) end
	GameTooltip:AddLine(r.text, 1, 0.82, 0)
	GameTooltip:AddLine(r.uses, 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

local function PaintReagents(list)
	for i = 1, REAGENT_SLOTS do
		local f, r = frames["reagent" .. i], list[i]
		reagentShown[i] = r
		if r then
			f.icon:SetTexture(ItemIcon(r.item))
			f.icon:SetDesaturated(r.count == 0)
			f.text:SetText(tostring(r.count))
			f:Show()
		else
			f:Hide()
		end
	end
end

-- Your group's missing buffs (GroupBuffs.lua): the spell's icon with how many lack it; a click casts
-- it on the first in range. And worn gear and full bags (Repair.lua): their icon, with the % or the
-- free slots. Out of combat, like the reagents
local GROUP_SLOTS, REPAIR_SLOTS = 3, 2
local groupShown, repairShown = {}, {}

local function Text_OnEnter(self)
	local r = self.shownList[self.slot]
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(r.text, 1, 1, 1)
	GameTooltip:Show()
end

local function PaintList(prefix, slots, shownList, list, short)
	for i = 1, slots do
		local f, r = frames[prefix .. i], list[i]
		shownList[i] = r
		if r then
			f.icon:SetTexture(r.icon)
			f.icon:SetDesaturated(false)
			f.text:SetText(short(r))
			f:Show()
		else
			f:Hide()
		end
	end
end

-- Under the icon only the number: the gear's % or the free slots
local function RepairShort(r)
	if r.key == "repair" then
		local worst = ns.WorstDurability and ns.WorstDurability()
		return worst and format("%d%%", worst) or ""
	end
	return r.text:match("%d+") or "0"
end

local function GroupShort(r)
	return tostring(r.count)
end

local function Paint(kind, r)
	local f = frames[kind]
	if not r then
		shownSpell[kind] = nil
		f:Hide()
		return
	end
	f.icon:SetTexture(r.icon)
	-- Grey while it's missing, in colour with its time left while it runs out
	f.icon:SetDesaturated(r.left == 0)
	f.text:SetText(r.left > 0 and Clock(r.left) or "")
	shownSpell[kind] = r.spell
	f:Show()
end

function ns.UpdateBuffs()
	if not db then return end
	if ns.unlocked and ns.IsShaman() then
		-- Samples to drag around
		Paint("shield", db.enabled and db.shield and { icon = ns.SpellIcon(SHIELDS.lightning[1]), left = 0 } or nil)
		Paint("weapon", db.enabled and db.weapon and { icon = ns.SpellIcon(IMBUES.flametongue[1]), left = 95 } or nil)
		Paint("gather", ns.db.gather.enabled and { icon = ns.SpellIcon(ns.GATHER[1].spell), left = 0 } or nil)
		PaintReagents(ns.db.reagents.enabled and { { item = 17030, count = 0, text = "", uses = "" } } or {})
		PaintList("group", GROUP_SLOTS, groupShown, {}, GroupShort)
		PaintList("repair", REPAIR_SLOTS, repairShown, ns.db.repair.enabled
			and { { key = "repair", icon = "Interface\\Icons\\Trade_BlackSmithing", text = "" } } or {},
			function() return "18%" end)
		ns.LayoutReminders()
		return
	end
	local quiet = not ns.IsShaman() or Away() or (inCombat and not db.combat)
	for _, kind in ipairs({ "shield", "weapon" }) do
		Paint(kind, not quiet and Reminder(kind) or nil)
	end
	-- Mounted or in Ghost Wolf is when you ride between herbs and veins: it shows then too
	Paint("gather", ns.IsShaman() and GatherReminder() or nil)
	local dead = UnitIsDeadOrGhost("player")
	local reagents = ns.IsShaman() and not inCombat and not (not ns.IsSecret(dead) and dead) and ns.ReagentReminders
		and ns.ReagentReminders() or {}
	PaintReagents(reagents)
	local outside = ns.IsShaman() and not inCombat
	PaintList("group", GROUP_SLOTS, groupShown, outside and ns.GroupBuffReminders and ns.GroupBuffReminders() or {}, GroupShort)
	PaintList("repair", REPAIR_SLOTS, repairShown, outside and ns.RepairReminders and ns.RepairReminders() or {}, RepairShort)
	ns.LayoutReminders()
end

local function Tooltip(kind)
	return function(tip)
		local spell = shownSpell[kind]
		tip:AddLine(spell or "?", 1, 1, 1)
		if kind == "gather" then
			tip:AddLine(L.GATHER_OFF, 0.8, 0.8, 0.8)
			return
		end
		local e = ends[kind]
		if e and e ~= math.huge and Fits(kind, Wanted(kind == "weapon" and "imbue" or "shield")) then
			tip:AddLine(format(L.TIME_LEFT, Clock(max(e - GetTime(), 0))), 0.8, 0.8, 0.8)
		end
	end
end

-- /shamangod bufos: what the addon sees
local function Describe(kind)
	local e = ends[kind]
	if e == nil then return L.BUFF_UNKNOWN end
	if e == false then return L.BUFF_NONE end
	local key = wearing[kind]
	local ids = key and key ~= "other" and SpellsOf(kind == "weapon" and "imbue" or "shield")[key]
	local name = ids and ns.SpellName(ids[1]) or L.IMBUE_OTHER
	if e == math.huge then return format(L.BUFF_ON, name) end
	return format(L.BUFF_LEFT, name, Clock(max(e - GetTime(), 0)))
end

local function BuffsReport()
	Learn()
	local seen = ScanShield()
	ScanWeapon()
	local weapon = HasWeapon() and Describe("weapon") or L.NO_WEAPON
	ns.Print(format(L.BUFFS_REPORT, Describe("shield"), weapon))
	if not seen then
		ns.Print(L.BUFFS_HIDDEN)
		return
	end
	local names = {}
	for i = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
		if not aura then break end
		names[#names + 1] = aura.name
	end
	ns.Print(format(L.BUFFS_SEEN, #names > 0 and table.concat(names, ", ") or L.BUFF_NONE))
end
ns.commands.buffs = BuffsReport
ns.commands.bufos = BuffsReport

-- Gathering.lua says when your tracking changes or you go in or out of an instance, and
-- Reagents.lua when your bags or spells change
function ns.GatherChanged()
	if db then ns.UpdateBuffs() end
end
ns.ReagentsChanged = ns.GatherChanged
ns.GroupBuffsChanged = ns.GatherChanged
ns.RepairChanged = ns.GatherChanged

-- For the tests
function ns.BuffState(kind)
	return ends[kind], wearing[kind], frames[kind]
end

local function Cast(spellID)
	local spell = byName[ns.SpellName(spellID) or ""]
	if not spell then return end
	if spell.kind == "shield" then
		ns.db.lastShield = spell.key
		-- Out of combat your buffs say it went on; in combat they're hidden: taken as on
		if not ScanShield() then
			ends.shield = GetTime() + (lasts[spell.key] or SHIELD_TIME)
			wearing.shield = spell.key
		end
	else
		ns.db.lastWeapon = spell.key
		-- The game puts the imbue on a moment later: then its number is learnt
		C_Timer.After(0.3, function()
			local read, id = ScanWeapon()
			if read and id then
				ns.db.imbueIDs[id] = spell.key
				wearing.weapon = spell.key
			end
			ns.UpdateBuffs()
		end)
		if not ScanWeapon() then
			ends.weapon = GetTime() + IMBUE_TIME
			wearing.weapon = spell.key
		end
	end
	ns.UpdateBuffs()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, unit, _, spellID)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent("PLAYER_LOGIN") -- built once
		db = ns.db.buffs
		local group = ns.ReminderGroup()
		local names = { shield = "ShamanGodShield", weapon = "ShamanGodWeapon", gather = "ShamanGodGather" }
		for _, kind in ipairs({ "shield", "weapon", "gather" }) do
			local f = CreateFrame("Frame", names[kind], group)
			ns.StyleReminder(f)
			f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			f.text:SetPoint("TOP", f, "BOTTOM", 0, -3)
			f.text:SetTextColor(0.6, 0.85, 1)
			ns.FancyFont(f.text, 14, "THICKOUTLINE")
			f:Hide()
			frames[kind] = f
			ns.AddReminder(kind, f, function() return shownSpell[kind] end, Tooltip(kind))
		end
		for i = 1, REAGENT_SLOTS do
			local f = CreateFrame("Frame", "ShamanGodReagent" .. i, group)
			ns.StyleReminder(f)
			f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			f.text:SetPoint("TOP", f, "BOTTOM", 0, -3)
			f.text:SetTextColor(1, 0.82, 0.3)
			ns.FancyFont(f.text, 14, "THICKOUTLINE")
			f.slot = i
			f:EnableMouse(true)
			f:SetScript("OnEnter", Reagent_OnEnter)
			f:SetScript("OnLeave", GameTooltip_Hide)
			f:Hide()
			frames["reagent" .. i] = f
			ns.AddReminder("reagent" .. i, f)
		end
		-- The group's buffs (a click casts them on who lacks one) and the gear and bags (no click)
		local function Icon(prefix, i, shownList, color)
			local f = CreateFrame("Frame", "ShamanGod" .. prefix .. i, group)
			ns.StyleReminder(f)
			f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			f.text:SetPoint("TOP", f, "BOTTOM", 0, -3)
			f.text:SetTextColor(color[1], color[2], color[3])
			ns.FancyFont(f.text, 14, "THICKOUTLINE")
			f.slot, f.shownList = i, shownList
			f:Hide()
			frames[prefix .. i] = f
			return f
		end
		for i = 1, GROUP_SLOTS do
			local f = Icon("group", i, groupShown, { 0.6, 0.85, 1 })
			ns.AddReminder("group" .. i, f, function()
				local r = groupShown[i]
				return r and r.unit and r.spell or nil
			end, function(tip)
				local r = groupShown[i]
				if r then tip:AddLine(r.text, 1, 1, 1) end
			end, function()
				local r = groupShown[i]
				return r and r.unit
			end)
		end
		for i = 1, REPAIR_SLOTS do
			local f = Icon("repair", i, repairShown, { 1, 0.55, 0.35 })
			f:EnableMouse(true)
			f:SetScript("OnEnter", Text_OnEnter)
			f:SetScript("OnLeave", GameTooltip_Hide)
			ns.AddReminder("repair" .. i, f)
		end
		inCombat = InCombatLockdown() and true or false
		Learn()
		Scan()
		table.insert(ns.refreshers, function()
			for _, f in pairs(frames) do ns.FancyFont(f.text, 14, "THICKOUTLINE") end
			ns.UpdateBuffs()
		end)
		self:RegisterUnitEvent("UNIT_AURA", "player")
		self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		self:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
		self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_DEAD")
		self:RegisterEvent("PLAYER_UNGHOST")
		self:RegisterEvent("PLAYER_ALIVE")
		pcall(self.RegisterEvent, self, "UPDATE_SHAPESHIFT_FORM")
		pcall(self.RegisterEvent, self, "PLAYER_MOUNT_DISPLAY_CHANGED")
		-- The time left ticks on its own; an imbue's end isn't announced
		local since = 0
		self:SetScript("OnUpdate", function(_, dt)
			since = since + dt
			if since < 0.5 then return end
			since = 0
			if not inCombat then ScanWeapon() end
			ns.UpdateBuffs()
		end)
	elseif event == "UNIT_AURA" then
		ScanShield()
	elseif event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then
		ScanWeapon()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit ~= "player" or not spellID or ns.IsSecret(spellID) then return end
		Cast(spellID)
		return
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		Scan()
	elseif event == "SPELLS_CHANGED" then
		Learn()
	end
	ns.UpdateBuffs()
end)
