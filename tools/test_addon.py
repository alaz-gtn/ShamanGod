"""Loads the addon against a mocked WoW API (LuaJIT = Lua 5.1) and checks its behaviour.

Usage: python -I test_addon.py <ShamanGod folder> [enUS|esES]
Needs: pip install lupa
"""
import re
import sys
from pathlib import Path

from lupa.luajit21 import LuaRuntime

ADDON = Path(sys.argv[1])
LOCALE = sys.argv[2] if len(sys.argv) > 2 else "enUS"
lua = LuaRuntime(unpack_returned_tuples=True)

printed = []
lua.globals().py_print = lambda *a: printed.append(" ".join(str(x) for x in a))
lua.globals().LOCALE = LOCALE

# The mocked game, kept to start a second one (another class logging in)
MOCK = r'''
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end py_print(table.concat(t, " ")) end
format = string.format; strlower = string.lower; strupper = string.upper; max = math.max; min = math.min; abs = math.abs; floor = math.floor; ceil = math.ceil
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
unpack = unpack or table.unpack
GetLocale = function() return LOCALE end
-- A value the game hides from addons
SECRET = {}
-- A hidden value that still carries what it hides, for the game's own setters to use
function Hidden(v) return { hidden = v } end
local function Unwrap(v) if type(v) == "table" and v.hidden ~= nil then return v.hidden end return v end
issecretvalue = function(v) return v == SECRET or (type(v) == "table" and v.hidden ~= nil) end

SPELLS = {
  [324] = "Lightning Shield", [325] = "Lightning Shield", [10432] = "Lightning Shield", [408510] = "Water Shield",
  [8017] = "Rockbiter Weapon", [8018] = "Rockbiter Weapon", [8024] = "Flametongue Weapon", [8033] = "Frostbrand Weapon",
  [8232] = "Windfury Weapon",
  [8042] = "Earth Shock", [403] = "Lightning Bolt", [6603] = "Attack",
  [8071] = "Stoneskin Totem", [2484] = "Earthbind Totem", [5730] = "Stoneclaw Totem", [8075] = "Strength of Earth Totem",
  [8143] = "Tremor Totem", [3599] = "Searing Totem", [1535] = "Fire Nova Totem", [8181] = "Frost Resistance Totem",
  [8190] = "Magma Totem", [8227] = "Flametongue Totem", [5394] = "Healing Stream Totem", [5675] = "Mana Spring Totem",
  [8166] = "Poison Cleansing Totem", [8184] = "Fire Resistance Totem", [8170] = "Disease Cleansing Totem",
  [16190] = "Mana Tide Totem", [8177] = "Grounding Totem", [10595] = "Nature Resistance Totem", [8512] = "Windfury Totem",
  [6495] = "Sentry Totem", [15107] = "Windwall Totem", [8835] = "Grace of Air Totem", [25908] = "Tranquil Air Totem",
  [36936] = "Totemic Recall",
  [16246] = "Clearcasting", [408505] = "Maelstrom Weapon", [409946] = "Maelstrom Weapon", [17364] = "Stormstrike",
  [16164] = "Elemental Focus", [408498] = "Maelstrom Weapon", [1223031] = "Improved Stormstrike",
  [1238931] = "Improved Stormstrike", [16256] = "Flurry", [16257] = "Flurry", [30160] = "Elemental Devastation",
  [30165] = "Elemental Devastation", [16166] = "Lightning Mastery", [425336] = "Rage of the Farseer",
  [16188] = "Nature's Swiftness",
  [19705] = "Well Fed", [2383] = "Find Herbs", [2580] = "Find Minerals",
  [7233] = "Fire Protection", [17543] = "Fire Protection", [17544] = "Frost Protection", [17548] = "Shadow Protection",
  [10901] = "Power Word: Shield", [6229] = "Shadow Ward", [11426] = "Ice Barrier",
  [20608] = "Reincarnation", [16190] = "Mana Tide Totem", [17354] = "Mana Tide Totem",
  [8050] = "Flame Shock", [8052] = "Flame Shock", [8056] = "Frost Shock", [131] = "Water Breathing", [546] = "Water Walking", [1225503] = "Reagent Economy",
}
-- How far each spell reaches
REACH = { ["Lightning Bolt"] = 30, ["Earth Shock"] = 20 }

-- Game state the tests change
G = { class = "SHAMAN", level = 20, known = {}, auras = {}, auraTimes = {}, auraIDs = {}, secret = false, combat = false,
      now = 100, timers = {}, target = nil, dist = 27, secretRange = false, uncached = {}, items = {},
      group = false, threat = nil, plate = nil, speed = {}, cursor = { 0, 100 }, dead = false,
      epoch = 1000000, mainHand = 900, offHand = nil, enchant = nil, secretEnchant = false, form = 0, mounted = false,
      mana = 1000, manaMax = 1000, secretMana = false, mhSpeed = 3.4, ohSpeed = nil,
      secretTotems = false, hiddenTotems = false }
-- What each spell costs (Attack: nothing)
MANA_COSTS = { [403] = 30, [8042] = 25, [6603] = 0 }
UnitPower = function() if G.secretMana then return Hidden(G.mana) end return G.mana end
UnitPowerMax = function() return G.manaMax end
-- A screen pixel is half a UI unit here
PixelUtil = { GetPixelToUIUnitFactor = function() return 0.5 end }
C_CurveUtil = { CreateCurve = function()
  local c = { points = {} }
  function c:SetType() end
  function c:AddPoint(x, y) table.insert(self.points, { x, y }) end
  return c
end }
function EvalCurve(c, x)
  local p = c.points
  if x <= p[1][1] then return p[1][2] end
  for i = 2, #p do if x <= p[i][1] then local a, b = p[i - 1], p[i] return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) end end
  return p[#p][2]
end
UnitPowerPercent = function(_, _, _, curve)
  local share = G.mana / G.manaMax
  local v = curve and EvalCurve(curve, share) or share
  if G.secretMana then return Hidden(v) end
  return v
end
time = function() return G.epoch end
-- Weapons: what's in each hand, and the imbue on the main one { ms left, enchant id }
ITEM_TEXTURES = { [16] = 135300, [17] = 135310 }
GetInventoryItemID = function(_, slot) if slot == 16 then return G.mainHand end if slot == 17 then return G.offHand end end
GetInventoryItemTexture = function(_, slot) if GetInventoryItemID(nil, slot) then return ITEM_TEXTURES[slot] end end
GetWeaponEnchantInfo = function()
  if G.secretEnchant then return SECRET, SECRET, SECRET, SECRET end
  local e = G.enchant
  if not e then return false end
  return true, e[1], 0, e[2]
end
GetShapeshiftForm = function() return G.form end
IsMounted = function() return G.mounted end
UnitAttackSpeed = function() return G.mhSpeed, G.ohSpeed end
SWING_RANGE, SWING_CHECKS = {}, {}
C_SwingTimer = { EnableRangeCheck = function(t, on) SWING_CHECKS[t] = on end,
  IsTargetWithinSwingRange = function(t) return SWING_RANGE[t] end }
CVARS = { showSwingTimer = "1" }
C_CVar = { GetCVar = function(n) return CVARS[n] end, SetCVar = function(n, v) CVARS[n] = v end }

-- Totems, by slot: { name, start, duration, icon, spell id }. secretTotems hides their times (as
-- Forever does in combat), hiddenTotems even whether there's one
TOTEMS = {}
GetTotemInfo = function(slot)
  if G.hiddenTotems then return SECRET, SECRET, SECRET, SECRET, SECRET, SECRET, SECRET end
  local t = TOTEMS[slot]
  if not t then return false, "", 0, 0, "", 1, 0 end
  if G.secretTotems then return true, t[1], SECRET, SECRET, t[4], SECRET, t[5] end
  return true, t[1], t[2], t[3], t[4], 1, t[5]
end
GetTotemDuration = function(slot)
  return { slot = slot, EvaluateRemainingDuration = function(_, curve)
    local t = TOTEMS[slot]
    local left = t and math.max(t[2] + t[3] - G.now, 0) or 0
    return Hidden(EvalCurve(curve, left))
  end }
end

UnitClass = function() return "Class", G.class end
UnitLevel = function() return G.level end
GetMaxPlayerLevel = function() return 60 end
UnitRace = function() return "Orc", "Orc" end
GetTime = function() return G.now end
IsPlayerSpell = function(id) return G.known[id] or false end
local function KnownByName(name) for id in pairs(G.known) do if G.known[id] and SPELLS[id] == name then return true end end end
PASSIVE = { [409946] = true, [408498] = true }
C_Spell = {
  GetSpellName = function(id) return SPELLS[id] end,
  IsSpellPassive = function(id) return PASSIVE[id] or false end,
  GetSpellTexture = function(id) return id end,
  GetSpellInfo = function(name) if KnownByName(name) then return { name = name, maxRange = REACH[name] } end end,
  GetSpellPowerCost = function(id) local c = MANA_COSTS[id] if c then return { { type = 0, cost = c, costPerSec = 0 } } end return {} end,
  IsSpellInRange = function(spell)
    if G.secretRange then return SECRET end
    if REACH[spell] and KnownByName(spell) then return G.dist <= REACH[spell] end
  end,
}
C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
  if G.secret then return SECRET end
  if unit ~= "player" then
    local names = G.unitAuras and G.unitAuras[unit]
    local name = names and names[i]
    if name then return { name = name, expirationTime = 0, duration = 0 } end
    return
  end
  local name = G.auras[i] if not name then return end
  local t = G.auraTimes[name]
  return { name = name, expirationTime = t and t[1] or 0, duration = t and t[2] or 0,
           spellId = G.auraIDs and G.auraIDs[name] or (t and t[3]) } end }
C_Secrets = { ShouldAurasBeSecret = function() return G.secret end }
-- Spell cooldowns, by spell: what C_Spell.GetSpellCooldown hands over
COOLDOWNS = {}
C_Spell.GetSpellCooldown = function(id) return COOLDOWNS[id] end
-- Silenced or stunned: how many losses of control the game has on you now
C_LossOfControl = { GetActiveLossOfControlDataCount = function() return G.LOC or 0 end }
C_Spell.GetSpellCooldownDuration = function(id)
  local cd = COOLDOWNS[id]
  return { IsZero = function() if cd and cd.secretZero then return SECRET end return not (cd and cd.isActive and not cd.gcd) end }
end
UnitGetTotalAbsorbs = function() return G.absorb end
-- What the target casts: { name, notInterruptible, castBarID } or nil; channel the same
UnitCastingInfo = function(u)
  local c = u == "target" and G.cast
  if not c then return end
  return c[1], c[1], 136000, 0, 1000, false, "cast-guid", c[2], 133, c[3], 0
end
UnitChannelInfo = function(u)
  local c = u == "target" and G.channel
  if not c then return end
  return c[1], c[1], 136000, 0, 1000, false, c[2], 5143, false, 0, c[3]
end
C_NamePlate = { GetNamePlateForUnit = function() return G.plate end }
UnitExists = function(u)
  if u == "target" then return G.target ~= nil end
  if u:find("^party") then return G.party ~= nil and G.party[tonumber(u:match("%d+"))] ~= nil end
  if u:find("^raid") then return false end
  return true
end
IsInRaid = function() return false end
UnitIsUnit = function(a, b) return a == b end
UnitIsConnected = function() return true end
UnitName = function(u) if G.party and u:find("^party") then return G.party[tonumber(u:match("%d+"))] end return "Me" end
-- Your gear: by slot, { now, max }; free slots by bag; a vendor that repairs
GetInventoryItemDurability = function(slot) local d = G.durability and G.durability[slot] if d then return d[1], d[2] end end
CanMerchantRepair = function() return G.repairs end
C_Container = { GetContainerNumFreeSlots = function(bag) return G.free and G.free[bag] or 10, 0 end }
UnitCanAttack = function() return G.target and G.target.hostile end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return G.dead end
UnitOnTaxi = function() return G.taxi end
-- The minimap's tracking list, and where you are
TRACKING = {}
C_Minimap = { GetNumTrackingTypes = function() return #TRACKING end, GetTrackingInfo = function(i) return TRACKING[i] end }
IsInInstance = function() return G.instance ~= nil, G.instance or "none" end
UnitAffectingCombat = function() return G.combat end
InCombatLockdown = function() return G.combat end
CheckInteractDistance = function(_, i) if G.secretRange then return SECRET end return G.dist <= (i == 3 and 8 or 28) end
GetUnitSpeed = function(u) return G.speed[u] or 0 end
IsInGroup = function() return G.group end
UnitDetailedThreatSituation = function() if G.threat then return G.threat[1], G.threat[2], G.threat[3], G.threat[4] end end
C_Item = {
  GetItemInfo = function(id) if ITEM_YARDS[id] then return "range item" end end,
  IsItemDataCachedByID = function(id) return not G.uncached[id] end,
  IsItemInRange = function(id)
    if G.secretRange then return SECRET end
    if G.uncached[id] or not ITEM_YARDS[id] then return nil end
    return G.dist <= ITEM_YARDS[id]
  end,
  RequestLoadItemDataByID = function() end,
  GetItemCount = function(id) return G.items[id] or 0 end,
  GetItemIconByID = function(id) return id * 10 end,
  GetItemNameByID = function(id) return ITEM_NAMES[id] or ("item " .. id) end,
}
ITEM_NAMES = { [17030] = "Ankh", [17057] = "Shiny Fish Scales", [17058] = "Fish Oil" }
-- A merchant's wares
MERCHANT = {}
GetMerchantNumItems = function() return #MERCHANT end
GetMerchantItemID = function(i) return MERCHANT[i] end
ITEM_YARDS = {}
function BuildItemYards(ns) for _, step in ipairs(ns.RANGE_ITEMS) do for _, id in ipairs(step[2]) do ITEM_YARDS[id] = step[1] end end end
function Uncache(ns, yards) for _, step in ipairs(ns.RANGE_ITEMS) do if step[1] == yards then for _, id in ipairs(step[2]) do G.uncached[id] = true end end end end
C_Timer = { After = function(t, f) table.insert(G.timers, f) end, NewTicker = function() return { Cancel = function() end } end }
function RunTimers() local t = G.timers G.timers = {} for _, f in ipairs(t) do f() end end
GetCursorPosition = function() return G.cursor[1], G.cursor[2] end

-- Frames and textures: the methods the tests look at keep their state, the rest do nothing
function Texture() local t = { shown = true } setmetatable(t, { __index = function(_, k) return function(self, ...)
  if k == "SetShown" then self.shown = (...) and true or false
  elseif k == "Hide" then self.shown = false elseif k == "Show" then self.shown = true
  elseif k == "IsShown" then return self.shown
  elseif k == "SetTexture" then self.tex = ... elseif k == "SetDesaturated" then self.desat = ...
  elseif k == "SetColorTexture" or k == "SetTextColor" then self.color = { ... }
  elseif k == "SetVertexColor" then self.vertex = { ... }
  elseif k == "SetText" then
    -- As in the game: a text with no font can't be written
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetText(): Font not set", 2) end
    self.text = ... self.hiddenText = false
  elseif k == "GetStringWidth" then return #tostring(self.text or "") * 6
  elseif k == "SetWidth" then self.width = ... elseif k == "SetHeight" then self.height = ...
  elseif k == "SetSize" then local w, h = ... self.width, self.height = w, h
  elseif k == "SetAlpha" then self.alpha = ...
  elseif k == "SetFormattedText" then
    if rawget(self, "isFont") and not rawget(self, "font") then error("FontString:SetFormattedText(): Font not set", 2) end
    local args = { ... }
    self.hiddenText = false
    for i = 2, #args do if issecretvalue(args[i]) then self.hiddenText = true end args[i] = Unwrap(args[i]) end
    self.text = format(unpack(args))
  elseif k == "SetFont" then self.font = { ... }
  elseif k == "SetFontObject" then local o = ... self.fontObject = o self.font = o and o.font self.color = nil
  elseif k == "GetTextColor" then if rawget(self, "color") then return unpack(self.color) end
  elseif k == "SetPoint" then self.points = rawget(self, "points") or {} table.insert(self.points, { ... })
  elseif k == "ClearAllPoints" then self.points = {}
  elseif k == "GetText" then return self.text
  elseif k == "CreateAnimationGroup" then return CreateFrame("Frame") end
end end }) return t end
NAMED = {}
-- Secure frames, and what an addon tried to do to them in a fight
SECURE, BLOCKED = {}, {}
function Protected(frame)
  for _, s in ipairs(SECURE) do
    local p = s
    while p do
      if rawequal(p, frame) then return true end
      p = rawget(p, "parent")
    end
  end
  return false
end

function CreateFrame(kind, name, parent, template)
  local f = { scripts = {}, events = {}, kind = kind, parent = parent, template = template, shown = true, attrs = {}, width = 100 }
  setmetatable(f, { __index = function(_, k)
    if k:match("^Create") then return function() return CreateFrame("Frame") end end
    if k:match("^%u") then return function() end end
  end })
  function f:SetScript(n, fn) self.scripts[n] = fn end
  function f:GetScript(n) return self.scripts[n] end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:RegisterUnitEvent(e) self.events[e] = true end
  function f:UnregisterEvent(e) self.events[e] = nil end
  function f:CreateTexture() return Texture() end
  -- A text made without a template has no font until it's given one
  function f:CreateFontString(_, _, template) local t = Texture() t.isFont = true if template then t.font = { template } end return t end
  function f:SetAlpha(a) self.alpha = Unwrap(a) self.hiddenAlpha = issecretvalue(a) end
  -- The game picks the alpha from a boolean it may keep from the addon
  function f:SetAlphaFromBoolean(v, yes, no) self.alpha = (Unwrap(v) and yes or no) / 255 self.hiddenAlpha = issecretvalue(v) end
  function f:SetStatusBarColor(...) self.barColor = { ... } end
  function f:SetStatusBarTexture(t) self.barTexture = t end
  function f:GetStatusBarTexture() self.fill = self.fill or Texture() return self.fill end
  function f:SetShown(v) self.shown = v and true or false end
  function f:Hide() self.shown = false end function f:Show() self.shown = true end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetChecked(v) self.checked = v and true or false end
  function f:GetChecked() return self.checked end
  function f:GetFrameLevel() return self.level or 1 end
  function f:SetFrameLevel(l) self.level = l end
  function f:GetParent() return self.parent end
  function f:SetPoint(...) self.point = { ... } end
  function f:GetPoint() local p = self.point return p[1], p[2], p[3], p[4], p[5] end
  function f:SetSize(w, h) self.width, self.height = w, h end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:HookScript(n, fn) self.hooks = self.hooks or {} self.hooks[n] = fn end
  function f:GetWidth() return self.width end
  function f:GetHeight() return self.height end
  function f:GetCenter() return 0, 0 end
  function f:GetEffectiveScale() return 1 end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text end
  function f:SetValue(v) self.value = Unwrap(v) self.hiddenValue = issecretvalue(v) end
  function f:SetMinMaxValues(a, b) self.minmax = { Unwrap(a), Unwrap(b) } end
  function f:SetAttribute(k, v) self.attrs[k] = v end
  function f:GetAttribute(k) return self.attrs[k] end
  function f:GetLeft() return 300 end
  function f:GetBottom() return 500 end
  function f:SetScale(s) self.scale = s end
  function f:Play() self.playing = true end
  function f:Stop() self.playing = false end
  function f:IsPlaying() return self.playing end
  -- A cooldown swipe: from a start and a duration, or from the game's duration object
  function f:SetCooldown(s, d) self.cooldown = { s, d } self.cooldownObject = nil end
  function f:SetCooldownFromDurationObject(o) self.cooldownObject = o self.cooldown = nil end
  -- Forever's aura container: one slot, whose button the addon dresses; the game plays what it's given
  if kind == "AuraContainer" then
    function f:AddAuraSlot(key, filter, opts)
      self.slot = { key = key, filter = filter, opts = opts }
      local button = CreateFrame("Button", nil, self)
      button.shownAnims, button.assignedAnims, button.appBars = {}, {}, {}
      function button:AddAuraShownAnimation(g) table.insert(self.shownAnims, g) end
      function button:AddAuraAssignedAnimation(g) table.insert(self.assignedAnims, g) end
      function button:SetDurationText(text, o) self.durationText = { text = text, options = o } end
      function button:SetApplicationBar(bar, o)
        if NO_APPLICATION_BAR then error("the game refuses it") end
        table.insert(self.appBars, { bar = bar, options = o })
      end
      function button:SetApplicationCount(text, o) self.appCount = { text = text, options = o } end
      function button:SetIcon(t) self.iconTexture = t end
      function button:SetDurationCooldown(c) self.durationCooldown = c end
      self.button = button
      if opts.initializeFrame then opts.initializeFrame(button) end
    end
    function f:SetUnit(u) self.unit = u end
    function f:SetEnabled(on) self.enabled = on end
    function f:UpdateAllAuras() self.updates = (self.updates or 0) + 1 end
  end
  FRAMES = FRAMES or {} table.insert(FRAMES, f)
  if name then NAMED[name] = f end
  -- As in the game: in a fight a secure button, and any frame holding one, can't be shown, hidden,
  -- moved or changed by an addon (the game blocks it). Recorded in BLOCKED, the tests fail on it
  if type(template) == "string" and template:find("Secure") then SECURE[#SECURE + 1] = f end
  for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAttribute", "SetPoint", "ClearAllPoints", "SetParent", "SetSize" }) do
    local orig = rawget(f, method)
    if orig then
      f[method] = function(self, ...)
        if InCombatLockdown() and not ENTERING_COMBAT and Protected(self) then
          local info = debug.getinfo(2, "Sl")
          if info and info.source:sub(1, 1) == "@" then
            BLOCKED[#BLOCKED + 1] = info.source:sub(2) .. ":" .. tostring(info.currentline) .. " " .. method .. " on " .. tostring(name or "a secure frame")
          end
        end
        return orig(self, ...)
      end
    end
  end
  return f
end
-- Font objects: one per name, the last font set on it counts
FONT_OBJECTS = {}
function CreateFont(name)
  local f = { name = name }
  function f:SetFont(...) self.font = { ... } end
  function f:GetFont() return unpack(self.font) end
  FONT_OBJECTS[name] = f
  return f
end
UIParent = CreateFrame("Frame")
Minimap = CreateFrame("Frame")
Minimap.width = 140
GameFontNormal = { GetFont = function() return "font" end }
UISpecialFrames = {}
CustomAuraContainerAuraProcessingPolicy = { None = 0 }
Enum = { NumericRuleFormatRounding = { Up = 2 }, LuaCurveType = { Linear = 0 } }
C_StringUtil = { CreateNumericRuleFormatter = function()
  return { SetBreakpoints = function(self, rules) self.rules = rules end }
end }
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) COLOR_INFO = info end, GetColorRGB = function() return 0, 0, 1 end }
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
PlaySound = function() end
TOOLTIP = {}
GameTooltip = { SetOwner = function() TOOLTIP = {} end, AddLine = function(_, s) table.insert(TOOLTIP, s) end, Show = function() end,
  SetItemByID = function(_, id) table.insert(TOOLTIP, "item " .. id) end }
GameTooltip_Hide = function() end
SlashCmdList = {}
-- Talent reset: the trainer's options, the game's price dialog, the gold and the server's clock
GOSSIP_OPTIONS = {}
C_GossipInfo = { GetOptions = function() return GOSSIP_OPTIONS end, SelectOption = function() end }
GossipFrame = CreateFrame("Frame")
POPUPS = {}
StaticPopup_FindVisible = function(which) return POPUPS[which] end
GetMoney = function() return G.money or 0 end
GetServerTime = function() return G.server or 0 end
date = os.date
ConfirmTalentWipe = function() end
hooksecurefunc = function(a, b, c)
  local t, key, fn = _G, a, b
  if type(a) == "table" then t, key, fn = a, b, c end
  local orig = t[key]
  t[key] = function(...) local r = { orig(...) } fn(...) return unpack(r) end
end

function Same(a, b) return rawequal(a, b) end
function Fire(event, ...) for _, f in ipairs(FRAMES) do if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end end end
'''
lua.execute(MOCK)

GUARDS = '''
-- PLAYER_REGEN_DISABLED is the last moment the game lets an addon change its secure buttons
ENTERING_COMBAT = false
local fire = Fire
Fire = function(event, ...)
  ENTERING_COMBAT = event == "PLAYER_REGEN_DISABLED"
  fire(event, ...)
  ENTERING_COMBAT = false
end
-- Globals an addon file leaves behind: only its own name's, SLASH_ and BINDING_ are fine
LEAKS = {}
setmetatable(_G, { __newindex = function(t, k, v)
  local info = debug.getinfo(2, "Sl")
  if info and info.source:sub(1, 1) == "@" and type(k) == "string" and not k:find("^ShamanGod")
    and not k:find("^SLASH_") and not k:find("^BINDING_") then
    LEAKS[#LEAKS + 1] = info.source:sub(2) .. ":" .. tostring(info.currentline) .. " " .. k
  end
  rawset(t, k, v)
end })
'''
lua.execute(GUARDS)

load = lua.eval('function(src, name) return assert(loadstring(src, "@" .. name)) end')
ns = lua.table()
toc = Path(ADDON, "ShamanGod.toc").read_text(encoding="utf-8")
files = re.findall(r"^(\w+\.lua)$", toc, re.M)
for fname in files:
    load(Path(ADDON, fname).read_text(encoding="utf-8"), fname)("ShamanGod", ns)

G = lua.globals()
S = G.G  # the game state
G.BuildItemYards(ns)
L = ns.L
es = LOCALE in ("esES", "esMX")
fails = []


def check(cond, msg):
    print(("OK   " if cond else "FAIL ") + msg)
    if not cond:
        fails.append(msg)


def slash(arg):
    printed.clear()
    G.SlashCmdList.SHAMANGOD(arg)
    return list(printed)


def know(*ids, on=True):
    for i in ids:
        S.known[i] = on
    G.Fire("SPELLS_CHANGED")


def auras(**times):
    """auras(name=(seconds left, duration[, spell id])) puts those buffs on you"""
    S.auras = lua.table(*[n.replace("_", " ") for n in times])
    S.auraTimes = lua.table()
    S.auraIDs = lua.table()
    for n, (left, *rest) in times.items():
        S.auraTimes[n.replace("_", " ")] = lua.table(S.now + left if left else 0, *rest)
    G.Fire("UNIT_AURA", "player")


def vals(t):
    return list(t.values()) if t is not None else None


# ---------------------------------------------------------------- Loading
check(files == ["Locales.lua", "Init.lua", "Reminders.lua", "Gathering.lua", "Reagents.lua", "ReagentVendors.lua",
                "ReagentMap.lua", "GroupBuffs.lua", "Repair.lua", "GroupNeeds.lua",
                "Buffs.lua", "Totems.lua", "Mana.lua", "Absorb.lua",
                "Swing.lua", "Procs.lua", "Pulse.lua", "Respec.lua", "Range.lua", "Debuffs.lua", "Interrupt.lua",
                "MinimapButton.lua", "Options.lua"],
      f"the TOC loads every file: {files}")
for f in files:
    check(Path(ADDON, f).exists(), f"{f} is there")
toc_head = dict(re.findall(r"^## ([\w-]+): (.*)$", toc, re.M))
check(toc_head["Interface"] == "16001" and re.fullmatch(r"\d+\.\d+\.\d+", toc_head["Version"] or "") and toc_head["Author"] == "wowforeverplus"
      and toc_head["SavedVariables"] == "ShamanGodDB" and toc_head["SavedVariablesPerCharacter"] == "ShamanGodCharDB",
      "the TOC: Forever's interface, a version, the family's author and saved settings")
check(toc_head.get("X-Curse-Project-ID") == "1832590" and toc_head["X-License"] == "GPL-3.0-or-later",
      "and its CurseForge project and licence")
for f in ("icon.tga", "glow.tga", "FredokaOne-Regular.ttf", "Changa-Bold.ttf", "orbs_glow.tga", "orbs_core.tga",
          "ring_base.tga", "pips_empty.tga", "pips_full.tga", "pips_glow.tga", "proc_spot.tga"):
    check(Path(ADDON, "media", f).exists(), f"media/{f} is there")

# ---------------------------------------------------------------- Login: a level 20 shaman
S.known = lua.table()
for i in (324, 8017, 8024, 8042, 403, 8071, 8075, 3599, 5675, 8512, 5394):
    S.known[i] = True
G.Fire("ADDON_LOADED", "ShamanGod")
G.Fire("PLAYER_LOGIN")
G.Fire("PLAYER_ENTERING_WORLD")
db = G.ShamanGodDB
check(db.buffs.enabled and db.totems.enabled and db.range.enabled and db.swing.enabled and db.procs.maelstrom.enabled
      and db.version == 2, "settings filled in from the defaults")
check(tuple(ns.ACCENT.values()) == (0, 0.44, 0.87), "the shaman's colour, #0070DD")
group, members = ns.RemindersState()
shield_icon, weapon_icon = G.NAMED["ShamanGodShield"], G.NAMED["ShamanGodWeapon"]
shield_click, weapon_click = G.NAMED["ShamanGodReminderClickshield"], G.NAMED["ShamanGodReminderClickweapon"]


def reminders():
    out = []
    for f in (shield_icon, weapon_icon):
        if f.shown:
            out.append((f.icon.tex, bool(f.icon.desat), f.text.text))
    return out


check(reminders() == [(324, True, ""), (8024, True, "")],
      f"no shield, no imbue: Lightning Shield and Flametongue (the best you know), grey: {reminders()}")
check(shield_icon.point[4] == -25 and weapon_icon.point[4] == 25 and G.Same(shield_icon.point[2], group),
      "side by side, centred above you")
check(shield_icon.width == 40 and vals(shield_icon.lines[1].color) == [0, 0, 0, 1], "HunterGod's look: 40 px, a thin black edge")
check(shield_click.shown and shield_click.attrs["spell1"] == "Lightning Shield" and shield_click.attrs["type1"] == "spell"
      and weapon_click.attrs["spell1"] == "Flametongue Weapon", "a click casts them")
check(G.NAMED["ShamanGodReminders"].point[5] == 200, "the row sits above your character")
out = slash("")
check(G.NAMED["ShamanGodOptions"] is not None and G.NAMED["ShamanGodOptions"].shown, "/shamangod opens the options")
slash("")
check(G.SLASH_SHAMANGOD1 == "/shamangod" and G.SLASH_SHAMANGOD2 == "/chaman", "/shamangod and /chaman")

# ---------------------------------------------------------------- Shield and weapon
auras(Lightning_Shield=(600, 600))
check(reminders() == [(8024, True, "")] and weapon_icon.point[4] == 0, "Lightning Shield on: only the weapon, in the middle")
S.enchant = lua.table(3600 * 1000, 1)
G.Fire("UNIT_INVENTORY_CHANGED", "player")
check(reminders() == [] and not shield_click.shown and not weapon_click.shown, "and an imbue on: nothing")
S.now = S.now + 520  # the shield has 80 s left
S.enchant = lua.table(90 * 1000, 1)
G.Fire("UNIT_INVENTORY_CHANGED", "player")
auras(Lightning_Shield=(80, 600))
check(reminders() == [(324, False, "1:20"), (8024, False, "1:30")],
      f"both about to end: in colour with their time: {reminders()}")
db.buffs.warnMinutes = 1
ns.UpdateBuffs()
check(reminders() == [], "warning only in the last minute: not yet")
db.buffs.warnMinutes = 2
# Rockbiter cast: the imbue's number is learnt once the game puts it on
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8017)
S.enchant = lua.table(3600 * 1000, 3021)
G.RunTimers()
check(db.lastWeapon == "rockbiter" and db.imbueIDs[3021] == "rockbiter", "Rockbiter cast: remembered, and its enchant number")
check(ns.BuffState("weapon")[0] > S.now + 3500, "its hour counted from the game")
db.buffs.weaponChoice = "flametongue"
ns.UpdateBuffs()
check(reminders() == [(324, False, "1:20"), (8024, True, "")], f"Flametongue chosen, Rockbiter on: Flametongue, grey: {reminders()}")
S.enchant = lua.table(3600 * 1000, 777)
G.Fire("UNIT_INVENTORY_CHANGED", "player")
check(reminders() == [(324, False, "1:20")], "an imbue it never saw you cast (a stone?): left alone")
db.buffs.weaponChoice = "auto"
S.enchant = None
G.Fire("UNIT_INVENTORY_CHANGED", "player")
check(reminders()[1] == (8017, True, ""), "it wears off: Rockbiter, the last one you cast")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 324)
auras(Lightning_Shield=(600, 600))
check(db.lastShield == "lightning", "Lightning Shield cast: remembered")
S.enchant = lua.table(3600 * 1000, 3021)
G.Fire("UNIT_INVENTORY_CHANGED", "player")
check(reminders() == [], "all on: nothing")

# In combat Forever hides your buffs
S.combat, S.secret = True, True
G.Fire("PLAYER_REGEN_DISABLED")
G.Fire("UNIT_AURA", "player")
check(reminders() == [], "in combat, buffs hidden: still known to be on")
S.now = S.now + 560  # 40 s of shield left
ns.UpdateBuffs()
check(reminders() == [], "in combat nothing shows by default")
db.buffs.combat = True
ns.UpdateBuffs()
check(reminders() == [(324, False, "0:40")], f"with 'also in combat', the shield's time counted from what was seen: {reminders()}")
check(not shield_click.shown, "but no click in a fight")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 324)
check(reminders() == [], "Lightning Shield cast in combat: taken as on, for its 10 minutes")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
check(reminders() == [], "a hidden spell id is left alone")
db.buffs.combat = False
S.combat, S.secret = False, False
auras()  # the charges went in the fight
G.Fire("PLAYER_REGEN_ENABLED")
check(reminders() == [(324, True, "")] and shield_click.shown, "the fight over: the shield is gone, and clickable again")

# Water Shield, and no weapon, Ghost Wolf, mounted, dead
know(408510)
db.buffs.shieldChoice = "water"
ns.UpdateBuffs()
check(reminders()[0] == (408510, True, "") and shield_click.attrs["spell1"] == "Water Shield", "Water Shield chosen: that one")
auras(Lightning_Shield=(600, 600))
check(reminders()[0] == (408510, True, ""), "Lightning Shield on doesn't do for it")
db.buffs.shieldChoice = "auto"
ns.UpdateBuffs()
check(reminders() == [], "any shield does when you leave it to the addon")
auras()
S.mainHand = None
G.Fire("PLAYER_EQUIPMENT_CHANGED", 16)
check(reminders() == [(324, True, "")], "no weapon in your hand: no imbue reminder")
S.mainHand = 900
G.Fire("PLAYER_EQUIPMENT_CHANGED", 16)
for state, label in (("form", "in Ghost Wolf"), ("mounted", "mounted"), ("dead", "dead")):
    S[state] = 1 if state == "form" else True
    ns.UpdateBuffs()
    check(reminders() == [], f"{label}: no reminders")
    S[state] = 0 if state == "form" else False
ns.UpdateBuffs()
db.buffs.shield = False
ns.UpdateBuffs()
check(reminders() == [], "the shield reminder can be turned off")
db.buffs.shield = True
out = slash("bufos" if es else "buffs")
print("     /shamangod buffs:", out)
check(len(out) == 2 and "Rockbiter Weapon" in out[0] and L.BUFF_NONE in out[0], "/shamangod buffs says what it sees")
S.secret = True
out = slash("buffs")
check(len(out) == 2 and out[1] == L.PREFIX + L.BUFFS_HIDDEN, "and that the game hides them in combat")
S.secret = False
auras(Lightning_Shield=(600, 600))
check(reminders() == [], "shield back on")

# ---------------------------------------------------------------- Herbalism or Mining: its tracking
gather_icon, gather_click = G.NAMED["ShamanGodGather"], G.NAMED["ShamanGodReminderClickgather"]


def tracking(herbs=None, minerals=None):
    """None: not in the list (you don't have it); False: there but off; True: on"""
    rows = []
    if herbs is not None:
        rows.append(lua.table_from({"name": "Find Herbs", "spellID": 2383, "active": herbs, "type": "spell"}))
    if minerals is not None:
        rows.append(lua.table_from({"name": "Find Minerals", "spellID": 2580, "active": minerals, "type": "spell"}))
    G.TRACKING = lua.table_from(rows)
    G.Fire("MINIMAP_UPDATE_TRACKING")


check(not gather_icon.shown, "no gathering profession: no tracking reminder")
know(2383)
tracking(herbs=False)
check(gather_icon.shown and gather_icon.icon.tex == 2383 and gather_icon.icon.desat and gather_icon.point[4] == 0,
      "Herbalism and Find Herbs off out in the world: its icon in the row, grey like what's missing")
check(gather_click.shown and gather_click.attrs["spell1"] == "Find Herbs", "a click puts it on")
tracking(herbs=True)
check(not gather_icon.shown and db.gather.last == "herbs", "on: nothing, and it's remembered")
know(2580)
tracking(herbs=False, minerals=True)
check(not gather_icon.shown and db.gather.last == "minerals", "both professions: either of the two will do")
tracking(herbs=False, minerals=False)
check(gather_icon.shown and gather_icon.icon.tex == 2580, "neither on: the one you had on last, Find Minerals")
S.mounted = True
ns.UpdateBuffs()
check(gather_icon.shown, "mounted, riding between veins: it still shows")
S.mounted = False
S.instance = "party"
G.Fire("PLAYER_ENTERING_WORLD")
check(not gather_icon.shown, "in a dungeon: nothing")
S.instance = None
S.taxi = True
G.Fire("ZONE_CHANGED_NEW_AREA")
check(not gather_icon.shown, "on a flight: nothing")
S.taxi = False
G.Fire("PLAYER_REGEN_DISABLED")
check(not gather_icon.shown and not gather_click.shown, "in combat: nothing")
G.Fire("PLAYER_REGEN_ENABLED")
check(gather_icon.shown and gather_click.shown, "back after it")
db.gather.enabled = False
ns.UpdateBuffs()
check(not gather_icon.shown, "it can be turned off")
db.gather.enabled = True
tracking(herbs=True, minerals=False)

# ---------------------------------------------------------------- Gear and bags (Repair.lua)
repair1, repair2 = G.NAMED["ShamanGodrepair1"], G.NAMED["ShamanGodrepair2"]


def repair_row():
    return [(f.icon.tex, f.text.text) for f in (repair1, repair2) if f.shown]


check(repair_row() == [], "new gear, room in the bags: nothing")
S.durability = lua.table_from({5: lua.table(20, 100), 16: lua.table(60, 100)})
G.Fire("UPDATE_INVENTORY_DURABILITY")
check(repair_row() == [("Interface\\Icons\\Trade_BlackSmithing", "20%")], f"your chest at 20%: the anvil, with it: {repair_row()}")
S.free = lua.table_from({0: 1, 1: 1, 2: 0, 3: 0, 4: 0})
G.Fire("BAG_UPDATE_DELAYED")
check(repair_row() == [("Interface\\Icons\\Trade_BlackSmithing", "20%"), ("Interface\\Icons\\INV_Misc_Bag_08", "2")],
      f"two free slots: the bag too: {repair_row()}")
repair2.scripts.OnEnter(repair2)
check(list(G.TOOLTIP.values()) == [ns.REPAIR_TEXT.BAGS % 2], "its tooltip says it in words")
S.repairs = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(any("20%" in line for line in printed), f"a vendor who repairs says how worn it is: {printed}")
S.repairs = None
G.Fire("PLAYER_REGEN_DISABLED")
check(repair_row() == [], "in combat: nothing")
G.Fire("PLAYER_REGEN_ENABLED")
db.repair.low = 10
ns.RefreshRepair()
check(repair_row() == [("Interface\\Icons\\INV_Misc_Bag_08", "2")], "the line at 10%: only the bags")
db.repair.low = 25
db.repair.enabled = False
ns.RefreshRepair()
check(repair_row() == [], "it can be turned off")
db.repair.enabled = True
S.durability = None
S.free = None
G.Fire("BAG_UPDATE_DELAYED")
G.Fire("UPDATE_INVENTORY_DURABILITY")
check(repair_row() == [], "repaired and emptied: nothing")

# ---------------------------------------------------------------- Group buffs (GroupBuffs.lua)
group1 = G.NAMED["ShamanGodgroup1"]
S.group = True
S.party = lua.table("Thrall")
S.unitAuras = lua.table_from({"party1": lua.table("Arcane Intellect")})
G.Fire("GROUP_ROSTER_UPDATE")
check(not group1.shown, "in a group: the shaman has no group buff to give")
# Should the shared file give the shaman one: its icon, how many lack it, and a click on the first
ns.GROUP_BUFFS.SHAMAN = lua.table(lua.table_from({"key": "test", "cast": lua.table(324), "also": lua.table()}))
G.Fire("GROUP_ROSTER_UPDATE")
gclick = G.NAMED["ShamanGodReminderClickgroup1"]
check(group1.shown and group1.icon.tex == 324 and group1.text.text == "1", "one in the group lacks it: its icon and 1")
check(gclick.shown and gclick.attrs["spell1"] == "Lightning Shield" and gclick.attrs["unit1"] == "party1",
      "a click casts it on them")
check(shield_click.attrs["unit1"] is None, "the other reminders still cast on whoever the game picks")
ns.GROUP_BUFFS.SHAMAN = None
S.group = False
S.party = None
G.Fire("GROUP_ROSTER_UPDATE")
check(not group1.shown and not gclick.shown, "out of the group: nothing")

# ---------------------------------------------------------------- Reagents running low (Reagents.lua)
reagent1, reagent2 = G.NAMED["ShamanGodReagent1"], G.NAMED["ShamanGodReagent2"]


def bags(**counts):
    for item, n in counts.items():
        S["items"][int(item[1:])] = n
    G.Fire("BAG_UPDATE_DELAYED")


def reagent_row():
    return [(f.icon.tex, bool(f.icon.desat), f.text.text) for f in (reagent1, reagent2, G.NAMED["ShamanGodReagent3"]) if f.shown]


check(reagent_row() == [], "no Reincarnation yet: no Ankh to remind you of")
know(20608)
check(reagent_row() == [(170300, True, "0")] and reagent1.point[4] == 0, f"Reincarnation and no Ankh: its icon, grey, 0: {reagent_row()}")
check(not G.NAMED["ShamanGodReminderClickreagent1"], "nothing to click: a reagent isn't cast")
reagent1.scripts.OnEnter(reagent1)
check("item 17030" in list(G.TOOLTIP.values()) and any("Reincarnation" in line for line in G.TOOLTIP.values()),
      f"its tooltip: the item, and what spends it: {list(G.TOOLTIP.values())}")
know(131)
bags(i17030=1, i17057=1)
check(reagent_row() == [(170570, False, "1")], f"an Ankh in the bags; one Shiny Fish Scale, under 3: in colour with its count: {reagent_row()}")
G.MERCHANT = lua.table(17057, 159)
printed.clear()
G.Fire("MERCHANT_SHOW")
check(len(printed) == 1 and "Shiny Fish Scales" in printed[0], f"a vendor that sells them says so: {printed}")
G.MERCHANT = lua.table()
G.Fire("PLAYER_REGEN_DISABLED")
check(reagent_row() == [], "in combat: nothing")
G.Fire("PLAYER_REGEN_ENABLED")
know(1225503)
check(reagent_row() == [], "with Reagent Economy: vendor reagents aren't needed")
know(1225503, on=False)
db.reagents.enabled = False
ns.RefreshReagents()
check(reagent_row() == [], "it can be turned off")
db.reagents.enabled = True
bags(i17057=5)
check(reagent_row() == [], "stocked up: nothing")

# ---------------------------------------------------------------- Totems
ts = ns.TotemsState()
holder, tiles = ts.holder, ts.tiles
EARTH, FIRE, WATER, AIR = 2, 1, 3, 4


def totem(slot, name=None, duration=120, spell=0):
    if name is None:
        G.TOTEMS[slot] = None
    else:
        G.TOTEMS[slot] = lua.table(name, S.now, duration, spell, spell)
    G.Fire("PLAYER_TOTEM_UPDATE", slot)


def later(seconds):
    S.now = S.now + seconds
    ns.UpdateTotems()


def shown_totems():
    return [(s, tiles[s].icon.tex, tiles[s].text.text) for s in (EARTH, FIRE, WATER, AIR) if tiles[s].shown] if holder.shown else []


S.now = S.now + 5  # past the login's quiet
check(not holder.shown, "no totems: nothing")
totem(EARTH, "Strength of Earth Totem", 120, 8075)
check(shown_totems() == [(EARTH, 8075, "120")] and tiles[EARTH].point[4] == 0, f"Strength of Earth: its icon and 120 s: {shown_totems()}")
check(vals(tiles[EARTH].cooldown.cooldown) == [S.now, 120], "its swipe from the game's times")
check(vals(tiles[EARTH].stripe.color)[:3] == [0.72, 0.52, 0.26], "an earth-coloured line along the bottom")
check(G.NAMED["ShamanGodTotems"].point[5] == -225, "under your character")
totem(FIRE, "Searing Totem", 55, 3599)
check([s for s, *_ in shown_totems()] == [EARTH, FIRE] and tiles[EARTH].point[4] == -21 and tiles[FIRE].point[4] == 21,
      "Searing too: earth then fire, centred")
later(30.4)
check(shown_totems() == [(EARTH, 8075, "90"), (FIRE, 3599, "25")], f"30 s on: {shown_totems()}")
later(22)
check(tiles[FIRE].text.text == "3" and tuple(tiles[FIRE].text.color.values())[:2] == (1, 0.35), "the last seconds in red")
# It ends: red, fading out in its place
totem(FIRE)
later(0.1)
check(tiles[FIRE].shown and not tiles[FIRE].icon.desat, "just emptied: kept a moment, in case another takes its place")
later(0.3)
later(0.3)
check(tiles[FIRE].shown and tiles[FIRE].icon.desat and vals(tiles[FIRE].icon.vertex)[:2] == [1, 0.25]
      and 0.6 < tiles[FIRE].alpha < 1, f"then it's gone: grey and red, fading ({tiles[FIRE].alpha})")
later(1.3)
check(shown_totems() == [(EARTH, 8075, "66")] and tiles[EARTH].point[4] == 0, f"and gone: the earth one back in the middle {shown_totems()}")
# A new one in its place: no red
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8075)
totem(EARTH)
later(0.1)
totem(EARTH, "Strength of Earth Totem", 120, 8075)
later(0.5)
check(shown_totems() == [(EARTH, 8075, "120")] and not tiles[EARTH].icon.desat, "put down again: no red, a fresh 120")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 3599)
later(0.1)
totem(EARTH)
later(1)
check(tiles[EARTH].shown and tiles[EARTH].icon.desat, "a cast for another element doesn't hide a loss")
later(2)
# Totemic Recall: taken back, no red
totem(EARTH, "Strength of Earth Totem", 120, 8075)
totem(WATER, "Mana Spring Totem", 60, 5675)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 36936)
totem(EARTH)
totem(WATER)
later(0.5)
check(shown_totems() == [], "Totemic Recall: they go without red")
# Dying takes them too
totem(EARTH, "Strength of Earth Totem", 120, 8075)
later(2)
S.dead = True
totem(EARTH)
later(0.5)
check(shown_totems() == [], "dead: no red")
S.dead = False
# In combat Forever hides their times: the game counts them down itself
S.combat, S.secretTotems = True, True
G.Fire("PLAYER_REGEN_DISABLED")
totem(WATER, "Mana Spring Totem", 60, 5675)
later(0)
wt = tiles[WATER]
check(wt.shown and wt.icon.tex == 5675 and wt.cooldown.cooldownObject is not None and wt.cooldown.cooldownObject.slot == WATER,
      "times hidden: the swipe from the game's duration object")
check(wt.text.hiddenText and wt.text.text == "60", f"and the seconds written by the game, rounded up: {wt.text.text}")
later(10.3)
check(wt.text.text == "50", f"10.3 s on: {wt.text.text}")
totem(WATER)
later(0.5)
check(wt.shown and wt.icon.desat, "killed in combat: red")
later(2)
# Not even whether there's one: what you cast is taken as being there
S.hiddenTotems = True
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8512)
G.Fire("PLAYER_TOTEM_UPDATE", AIR)
later(0)
check(shown_totems() == [(AIR, 8512, "120")], f"the game hides the slot: Windfury Totem taken from the cast: {shown_totems()}")
later(121)
check(tiles[AIR].shown and tiles[AIR].icon.desat, "past its time: red")
later(2)
check(shown_totems() == [], "and gone")
S.hiddenTotems, S.secretTotems, S.combat = False, False, False
G.Fire("PLAYER_REGEN_ENABLED")
check(db.totems.lasts["Mana Spring Totem"] == 60 and db.totems.slots[5675] == WATER, "how long each lasts and its slot, learnt")
# A loading screen takes them: no red
totem(EARTH, "Strength of Earth Totem", 120, 8075)
G.TOTEMS[EARTH] = None
G.Fire("PLAYER_ENTERING_WORLD")
later(0.5)
check(shown_totems() == [], "a loading screen: no red")
later(3)
# Options
totem(EARTH, "Strength of Earth Totem", 120, 8075)
db.totems.time = False
ns.StyleTotems()
check(tiles[EARTH].text.text == "" and not tiles[EARTH].text.shown, "the seconds can go")
db.totems.time = True
db.totems.size = 48
ns.StyleTotems()
check(tiles[EARTH].width == 48 and holder.width == 48, "and the size is yours")
db.totems.size = 36
ns.StyleTotems()
db.totems.onlyCombat = True
later(0)
check(not holder.shown, "only in combat: hidden out of it")
db.totems.onlyCombat = False
S["class"] = "WARRIOR"
later(0)
check(not holder.shown, "not a shaman: nothing")
S["class"] = "SHAMAN"
out = slash("totems")
check(len(out) == 5 and out[0].startswith(L.PREFIX) and "have=" in out[0], f"/shamangod totems says what the game hands over: {out[:2]}")
printed.clear()
totem(FIRE, "Searing Totem", 55, 3599)
check(any("PLAYER_TOTEM_UPDATE slot=1" in p for p in printed), "and logs each change")
slash("totems")
totem(FIRE)
later(3)
totem(EARTH)
later(3)

# ---------------------------------------------------------------- The five-second rule
mana = G.NAMED["ShamanGodMana"]


def tick(seconds):
    S.now = S.now + seconds
    ns.UpdateMana()


def mana_to(value):
    S.mana = value
    G.Fire("UNIT_POWER_UPDATE", "player", "MANA")


def bar_color():
    return tuple(round(c, 2) for c in mana.barColor.values())


ns.UpdateMana()
check(not mana.shown, "full mana: no bar")
S.manaMax = 2000
S.mana = 900
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 403)
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(not mana.shown, "out of combat it stays out of the way")
G.Fire("PLAYER_REGEN_DISABLED")
check(mana.shown, "in a fight it shows")
G.Fire("PLAYER_REGEN_ENABLED")
db.mana.onlyCombat = False
ns.UpdateMana()
check(mana.shown and bar_color() == (0.45, 0.5, 0.62) and mana.value == 1 and mana.text.text == "5.0",
      f"a Lightning Bolt: grey, five seconds to wait ({mana.text.text})")
tick(2)
check(abs(mana.value - 0.6) < 1e-9 and mana.text.text == "3.0", "two seconds on: three to go")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 6603)
check(mana.text.text == "3.0", "a free spell doesn't start them again")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 8042)
check(mana.text.text == "5.0", "an Earth Shock does")
tick(5)
check(bar_color() == (0.2, 0.5, 0.85) and mana.text.text == "", f"after them: the shaman's blue, the mana comes back ({bar_color()})")
mana_to(915)
check(mana.value == 0 and mana.text.text == "+15", "a tick: what it gave, and the bar starts again")
tick(1)
check(abs(mana.value - 0.5) < 1e-9, "filling up to the next one")
mana_to(2000)
check(not mana.shown, "full again: the bar goes")
S.combat, S.secretMana = True, True
G.Fire("PLAYER_REGEN_DISABLED")
S.mana = 1500
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 403)
G.Fire("UNIT_POWER_UPDATE", "player", "MANA")
check(mana.shown and mana.hiddenAlpha and mana.alpha == 1 and mana.text.text == "5.0", "hidden mana: the wait still shows")
S.mana = 2000
tick(6)
check(mana.hiddenAlpha and mana.alpha == 0, "and at full mana the game makes it see-through")
S.combat, S.secretMana = False, False
G.Fire("PLAYER_REGEN_ENABLED")
check(mana.point[5] == -152, "under your character, over the swing timer")
db.mana.enabled = False
mana_to(1500)
check(not mana.shown, "it can be turned off")
db.mana.enabled = True
db.mana.onlyCombat = True
S.manaMax = 1000
mana_to(1000)

# ---------------------------------------------------------------- Range
rng = G.NAMED["ShamanGodRange"]
S.target = lua.table(hostile=True)
yd = L.YARDS
db.range.display = "bracket"


def range_at(dist):
    S.dist = dist
    ns.UpdateRange()
    return f"{rng.text.text} {rng.unit.text}" if rng.shown else None


def colour():
    return tuple(round(c, 2) for c in rng.text.color.values())[:3]


check(range_at(3) == f"0-5 {yd}" and colour() == (1, 0.2, 0.2), f"3 yd: on you, red ({rng.text.text})")
check(range_at(12) == f"10-15 {yd}" and colour() == (1, 0.82, 0), f"12 yd: shock range, yellow ({rng.text.text})")
check(range_at(22) == f"20-25 {yd}" and colour() == (0.3, 1, 0.3) and not rng.glow.shown, f"22 yd: Lightning Bolt range, green ({rng.text.text})")
check(range_at(27) == f"25-28 {yd}" and colour() == (0.45, 0.8, 1) and rng.glow.shown,
      f"27 yd: the last 5 yards of Lightning Bolt's 30, glowing ({rng.text.text})")
check(range_at(33) == f"30-35 {yd}" and colour() == (0.6, 0.6, 0.6) and not rng.glow.shown, f"33 yd: out of range, grey ({rng.text.text})")
G.REACH["Lightning Bolt"] = 36
check(range_at(33) == f"30-35 {yd}" and colour() == (0.45, 0.8, 1), "with Elemental Reach: 36 yards, so 33 is in")
G.REACH["Lightning Bolt"] = 30
know(8042, on=False)
check(range_at(18) is not None and colour() == (1, 0.82, 0), "Earth Shock not learnt: the 20 yard step says it")
know(8042)
G.Uncache(ns, 5)
G.Fire("PLAYER_LOGIN")
check(range_at(7) is not None and colour() == (1, 0.82, 0), "without the 5 yard items, still shock range")
S.uncached = lua.table()
G.Fire("PLAYER_LOGIN")
S.secretRange = True
check(range_at(20) is None, "the game hides the range: nothing shown")
S.secretRange = False
db.range.display = "number"
check(range_at(22) is not None and rng.text.text.isdigit(), f"one number: {rng.text.text}")
db.range.onlyCombat = True
check(range_at(22) is None, "only in combat: nothing out of it")
db.range.onlyCombat = False
out = slash("rango" if es else "range")
check(len(out) == 2 and "Lightning Bolt" in out[0] and "30" in out[0], f"/shamangod range: {out}")
out = slash("metros" if es else "meters")
check(db.range.units == "meters" and range_at(22) is not None and rng.unit.text == L.METERS, "metres")
slash("yards")

# ---------------------------------------------------------------- Aggro
thr = G.NAMED["ShamanGodThreat"]
S.threat = lua.table(False, 1, 95, 95)
ns.UpdateThreat()
check(not thr.shown, "solo: you always have the aggro, nothing to say")
S.group = True
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT % 95, f"in a group at 95%: {thr.text.text}")
S.threat = lua.table(False, 1, 80, 80)
ns.UpdateThreat()
check(not thr.shown, "80%: below the 90% line")
S.threat = lua.table(True, 3, 100, 130)
ns.UpdateThreat()
check(thr.shown and thr.text.text == L.THREAT_PULLED, "you pulled it")
S.threat = lua.table(G.SECRET, G.SECRET, G.SECRET, G.SECRET)
ns.UpdateThreat()
check(not thr.shown, "hidden threat: nothing")
S.threat = None
S.group = False

# ---------------------------------------------------------------- Swing timer
sw = ns.SwingState()
sholder, sbars = sw.holder, sw.bars
check(G.CVARS.showSwingTimer == "0" and db.swing.restoreBlizzard, "Blizzard's swing timers off at login: this does the job")
check(G.SWING_CHECKS[0] and G.SWING_CHECKS[1] and not G.SWING_CHECKS[2], "the game asked to report range for each hand")
check(not sholder.shown, "no swing yet: no bar")
G.Fire("PLAYER_SWING", 3.4, 0)
mb, ob = sbars[0], sbars[1]
check(sholder.shown and mb.shown and not ob.shown and mb.tag.tex == 135300 and mb.point[5] == 0,
      "a swing: the main hand's bar, with the weapon's icon")
col = db.swing.colors.main
check(mb.flash.alpha > 0.5 and abs(mb.fill.color[1] - col.r * 0.45) < 1e-6 and mb.time.text == "3.4",
      f"it just went: a flash, the bar dim, 3.4 s to the next: {mb.time.text}")
S.now = S.now + 1.7
ns.UpdateSwing()
check(mb.flash.alpha == 0 and abs(mb.fill.width - 90) < 1e-6 and mb.time.text == "1.7", f"halfway: half full ({mb.fill.width})")
S.now = S.now + 1.75
ns.UpdateSwing()
check(mb.fill.width == 180 and mb.time.text == "", "ready: full")
S.now = S.now + 2.1
ns.UpdateSwing()
check(not sholder.shown, "and goes once you stop swinging")
G.Fire("PLAYER_SWING", 3.4, 0)
G.Fire("PLAYER_SWING_RANGE_UPDATE", 0, False, True)
ns.UpdateSwing()
check(mb.alpha == 0.55, "out of reach: grey and faint")
G.Fire("PLAYER_SWING_RANGE_UPDATE", 0, True, True)
ns.UpdateSwing()
check(mb.alpha == 1, "back in reach")
S.offHand = 901
G.Fire("PLAYER_EQUIPMENT_CHANGED", 17)
G.Fire("PLAYER_SWING", 2.6, 1)
check(ob.shown and ob.point[5] == -(14 + 3) and ob.tag.tex == 135310, "an off hand, should you get one: its bar under")
S.offHand = None
G.Fire("PLAYER_EQUIPMENT_CHANGED", 17)
check(not ob.shown, "taken off: its bar goes")
G.Fire("PLAYER_SWING", G.SECRET, 0)
check(mb.shown, "a hidden swing is left alone")
db.swing.width, db.swing.height, db.swing.icon, db.swing.time = 240, 20, False, False
ns.StyleSwing()
check(mb.width == 240 and mb.height == 20 and not mb.tag.shown and not mb.time.shown, "wider, taller, no icon and no seconds")
db.swing.width, db.swing.height, db.swing.icon, db.swing.time = 180, 14, True, True
ns.StyleSwing()
S.now = S.now + 10
ns.UpdateSwing()
out = slash("golpes" if es else "swing")
check(sholder.shown and mb.shown and not ob.shown, "/shamangod swing: the bar swinging")
S.now = S.now + 7
G.RunTimers()
ns.UpdateSwing()
check(not sholder.shown, "and it goes after a few seconds")
G.Fire("PLAYER_REGEN_DISABLED")
S.combat = True
db.swing.hideBlizzard = False
ns.SwingBlizzard()
check(G.CVARS.showSwingTimer == "0", "in a fight the game's setting waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(G.CVARS.showSwingTimer == "1" and not db.swing.restoreBlizzard, "and after it Blizzard's are back, as they were")
db.swing.hideBlizzard = True
ns.SwingBlizzard()

# ---------------------------------------------------------------- Procs: orbs and diamonds
MEDIA = "Interface\\AddOns\\ShamanGod\\media\\"


def pboxes():
    return [f for f in G.FRAMES.values() if f.kind == "AuraContainer"]


def pwatched(b):
    return sorted(b.slot.opts.candidateFilters.includeSpellIDs.keys())


def files_of(art):
    return [e[1].tex for e in art.tinted.values()]


check(len(pboxes()) == 0 and ns.ProcsState("clearcasting").container is None, "no talents yet: no proc watched")
know(16164, 408498)  # Elemental Focus and Maelstrom Weapon
cc, ms = ns.ProcsState("clearcasting"), ns.ProcsState("maelstrom")
check(len(pboxes()) == 2 and all(b.slot.filter == "HELPFUL" and b.enabled and b.unit == "player" for b in pboxes()),
      "their talents learnt: an aura container for each, on your buffs")
check(pwatched(cc.container) == [16246] and pwatched(ms.container) == [408505],
      f"Clearcasting and Maelstrom Weapon's buff, not its passive: {pwatched(cc.container)}, {pwatched(ms.container)}")
cb, mbtn = cc.container.button, ms.container.button
orbs, pips = cc.dressed, ms.dressed
check(len(cb.shownAnims) == 2 and len(cb.assignedAnims) == 4 and orbs.ready, "the orbs: their turn and breath, and their landing")
check(files_of(orbs).count(MEDIA + "orbs_glow") == 2 and files_of(orbs).count(MEDIA + "ring_base") == 2,
      "a ring of orbs on the ground, calm and burst")
check(orbs.calm.alpha == 0.2 and orbs.strike.alpha == 0.6, "small and faint as HunterGod's: the burst at 60%, the calm at 20%")
check(vals(orbs.tinted[1][1].vertex) == [0.3, 0.75, 1], f"light blue: {vals(orbs.tinted[1][1].vertex)}")
bars = [(e.bar, vals(e.options)) for e in mbtn.appBars.values()]
check(len(bars) == 2 and G.Same(bars[0][0], pips.lit) and bars[0][1] == [5] and G.Same(bars[1][0], pips.full),
      "the diamonds: the game fills them with the stacks, up to five")
opts = mbtn.appBars[2].options
check(opts.minApplications == 4 and opts.maxApplications == 5, "and the glow behind them only at five")
check(pips.lit.barTexture == MEDIA + "pips_full" and pips.full.barTexture == MEDIA + "pips_glow" and pips.empty.tex == MEDIA + "pips_empty"
      and pips.empty.alpha == 1, "full diamonds over empty ones, which show as they are")
check(pips.lit.shown and pips.full.shown and not pips.count.shown and pips.stacks and pips.five, "no number needed")
check(len(mbtn.shownAnims) == 1 and len(mbtn.assignedAnims) == 1, "the glow breathes, and they flash as it comes")
check(pips.lit.point[5] == 270 and orbs.timer.points[1][5] == -150, "the diamonds above your head, the orbs at your feet")
timer = cb.durationText
rules = timer and timer.options and timer.options.textFormatter.rules
check(timer is not None and G.Same(timer.text, orbs.timer) and rules[2].format == "%d" and rules[2].rounding == 2,
      "the seconds it has left: the game writes them, whole and rounded up")
check(G.Same(mbtn.durationText.text, pips.timer), "Maelstrom's too, beside the diamonds")
place = cc.place
check(place.point[1] == "CENTER" and place.point[5] == -20 and cc.holder.scale == 0.4 and ms.holder.scale == 0.4,
      "around you: a bit under the middle, small (40%)")
for saved, fresh, want in ((dict(size=60, alpha=70, calm=35), False, (40, 60, 20)),
                           (dict(size=80, alpha=70, calm=10), False, (80, 60, 10)),
                           (dict(size=60, alpha=70, calm=35, v=2), False, (60, 70, 35))):
    old = lua.table(procs=lua.table(size=saved["size"], alpha=saved["alpha"], calm=saved["calm"]), version=saved.get("v"))
    ns.MigrateSettings(old, fresh)
    got = (old.procs.size, old.procs.alpha, old.procs.calm)
    check(got == want and old.version == 2, f"settings from the first build {saved}: what was left as it came gets smaller {got}")
# Should the game not take the bar: the stacks as a number
G.NO_APPLICATION_BAR = True
auras(Lightning_Shield=(600, 600), Maelstrom_Weapon=(20, 30, 999001))
m2 = ns.ProcsState("maelstrom")
check(not G.Same(m2.container, ms.container) and pwatched(m2.container) == [408505, 999001] and not ms.container.enabled,
      "a Maelstrom Weapon with another number: a new container watches it too, the old one is off")
check(db.procs.learned[999001] == "maelstrom" and not m2.dressed.lit.shown and m2.dressed.count.shown
      and G.Same(m2.container.button.appCount.text, m2.dressed.count), "without the diamonds, the number of stacks")
G.NO_APPLICATION_BAR = None
auras(Lightning_Shield=(600, 600), Clearcasting=(0, 0, 999002))
check(db.procs.ignored[999002] and pwatched(ns.ProcsState("clearcasting").container) == [16246], "one that never ends: a passive, left out")
built = len(pboxes())
S.combat = True
auras(Lightning_Shield=(600, 600), Clearcasting=(10, 15, 999003))
check(len(pboxes()) == built, "in combat it waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(len(pboxes()) == built + 1 and 999003 in pwatched(ns.ProcsState("clearcasting").container), "and builds it after the fight")
S.secret = True
auras(Clearcasting=(10, 15, 999004))
check(not db.procs.learned[999004], "with your buffs hidden it learns nothing")
S.secret = False
auras(Lightning_Shield=(600, 600))

cc, ms = ns.ProcsState("clearcasting"), ns.ProcsState("maelstrom")
out = slash("procs")
spot = cc.spot
others = [ns.ProcsState(k) for k in ("stormstrike", "flurry", "devastation", "mastery", "farseer", "swiftness")]
check(spot.shown and cc.sampleFrame.shown and ms.sampleFrame.shown and all(g.playing for g in cc.sample.shown.values())
      and not any(o.sampleFrame.shown for o in others), "trying them shows the samples of your build, playing")
check(len(out) == 9 and "16246, 999003" in out[0] and "408505, 999001" in out[1]
      and out[2] == L.PREFIX + L.PROCS_NO_STACKS % "Maelstrom Weapon"
      and out[3] == L.PREFIX + L.PROCS_NO_TALENT % "Improved Stormstrike",
      f"and says what each watches, that the diamonds went, and which aren't in your talents: {out}")
spot.scripts.OnUpdate(spot, 0.1)
S.now = S.now + 3.3
spot.scripts.OnUpdate(spot, 0.1)
check(cc.sample.timer.text == "12" and ms.sample.timer.text == "27" and ms.sample.lit.value == 5 and ms.sample.full.value == 5,
      f"the samples count down, and the diamonds fill up: {cc.sample.timer.text}, {ms.sample.lit.value}")
S.now = S.now + 5
G.RunTimers()
check(not spot.shown, "a few seconds later they're gone")

# The rest of the trees: each with its own drawing, once its talent is learnt
know(1223031, 16256, 30160, 16166, 425336, 16188)
st = {k: ns.ProcsState(k) for k in ("stormstrike", "flurry", "devastation", "mastery", "farseer", "swiftness")}
check(all(st[k].container is not None and st[k].container.enabled for k in st)
      and pwatched(st["stormstrike"].container) == [1238931] and pwatched(st["flurry"].container) == [16257]
      and pwatched(st["devastation"].container) == [30165] and pwatched(st["mastery"].container) == [16166]
      and pwatched(st["farseer"].container) == [425336] and pwatched(st["swiftness"].container) == [16188],
      "talents learnt: Improved Stormstrike, Flurry, Elemental Devastation and the three cooldowns are watched")
check(files_of(st["stormstrike"].dressed).count(MEDIA + "wind_core") == 4, "Improved Stormstrike: mana rising at both sides")
fl = st["flurry"]
check(files_of(fl.dressed) == [MEDIA + "arc", MEDIA + "arc"] and fl.dressed.noTimer and fl.container.button.durationText is None
      and not fl.dressed.timer.shown, "Flurry: a swoosh, and no number")
check(files_of(st["devastation"].dressed).count(MEDIA + "glint") == 2, "Elemental Devastation: a glint")
check(all(files_of(st[k].dressed)[0] == MEDIA + "aura" for k in ("mastery", "farseer", "swiftness")), "the cooldowns: a glow behind you")
tints = {k: tuple(round(c, 2) for c in st[k].dressed.tinted[1][1].vertex.values()) for k in ("mastery", "farseer", "swiftness")}
check(len(set(tints.values())) == 3, f"each in its own colour: {tints}")
check(all(len(st[k].container.button.assignedAnims) >= 1 and st[k].dressed.ready for k in st), "each with its burst as it comes")
know(16256, on=False)
check(not fl.container.enabled and not fl.holder.shown and ns.ProcsState("flurry").container is None,
      "Flurry unlearnt (a reset): no longer watched")
know(16256)
out = slash("procs")
check(len(out) == 9 and not any(L.PROCS_NO_TALENT.split(":")[1] in line for line in out), f"every tree's proc watched: {out[3:]}")
S.now = S.now + 6
G.RunTimers()

ns.ToggleOptions("procs")
win, pages = ns.OptionsWindow()
page = {p.key: p for p in pages.values()}
pcontrols = {c.setting: c for c in page["procs"].controls.values()}
size = pcontrols[L.OPT_PROCS_SIZE]
size.scripts.OnValueChanged(size, 100)
check(db.procs.size == 100 and cc.holder.scale == 1 and ms.holder.scale == 1 and place.width == 380, "size: 100%")
check(spot.shown, "changing it shows the samples a moment")
x, y = pcontrols[L.OPT_PROCS_X], pcontrols[L.OPT_PROCS_Y]
x.scripts.OnValueChanged(x, -120)
y.scripts.OnValueChanged(y, -60)
check(tuple(db.positions.procs.values()) == ("CENTER", "CENTER", -120, -60) and place.point[4] == -120, "moved from the options")
calm = pcontrols[L.OPT_PROCS_CALM]
calm.scripts.OnValueChanged(calm, 15)
check(cc.dressed.calm.alpha == 0.15 and cc.sample.calm.alpha == 0.15, "the calm's strength")
S.combat = True
calm.scripts.OnValueChanged(calm, 50)
check(cc.dressed.calm.alpha == 0.15 and cc.sample.calm.alpha == 0.5, "in a fight the game's drawing can't be touched, the sample can")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(cc.dressed.calm.alpha == 0.5, "the fight over, it's fitted")
switch = pcontrols[L.OPT_PROC_MAELSTROM.replace("%s", "Maelstrom Weapon")]
switch.checked = False
switch.scripts.OnClick(switch)
check(not db.procs.maelstrom.enabled and not ms.holder.shown and cc.holder.shown, "Maelstrom switched off: the game shows nothing of it")
switch.checked = True
switch.scripts.OnClick(switch)
colours = [c for c in page["procs"].controls.values() if c.setting == L.OPT_PROC_COLOR]
check(len(colours) == 8, "a colour for each")
colours[1].scripts.OnClick(colours[1])
G.COLOR_INFO.swatchFunc()
check(vals(ms.dressed.lit.barColor)[2] == 1 and vals(ms.dressed.lit.barColor)[0] > 0 and vals(cc.dressed.tinted[1][1].vertex) == [0.3, 0.75, 1],
      "Maelstrom's colour is yours to pick, the orbs keep theirs")
G.COLOR_INFO.cancelFunc()
tries = [c for c in page["procs"].controls.values() if c.setting == L.OPT_PROC_TEST]
check(len(tries) == 9, "and a button to try each, and the pulse")
win.Hide(win)
S.now = S.now + 6
G.RunTimers()

# ---------------------------------------------------------------- Stormstrike ready: a pulse in the middle
pst = ns.PulseState()
pulse_place, part, poller = pst.place, pst.art, pst.poller
check(pst.spell is None and not pulse_place.shown, "no Stormstrike learnt: nothing to watch")
know(17364)
check(ns.PulseState().spell == 17364, "Stormstrike learnt: watched")


def cooldown(**kw):
    G.COOLDOWNS[17364] = lua.table(**kw)


def poll(seconds=0.2):
    poller.scripts.OnUpdate(poller, seconds)


def pulse_frame(t):
    S.now = S.now + t
    pulse_place.scripts.OnUpdate(pulse_place, t)


cooldown(isActive=False, duration=0, startTime=0, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
check(not poller.shown and not pulse_place.shown, "ready from the start: no pulse, nothing polled")
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17364)
cooldown(isActive=True, duration=8, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
check(poller.shown and ns.PulseState().own, "Stormstrike cast: its cooldown is watched")
S.now = S.now + 8
cooldown(isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 17364 and part.box.alpha == 0, "ready again: its icon comes up")
pulse_frame(0.2)
check(abs(part.box.alpha - 0.9) < 1e-9 and part.box.width == 80, f"held at its size and strength: {part.box.alpha}")
pulse_frame(2)
check(not pulse_place.shown, "gone in under a second")
# Only when it comes back early
db.pulse.early = True
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17364)
cooldown(isActive=True, duration=8, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 8
cooldown(isActive=False, duration=0)
poll()
check(not pulse_place.shown, "only early: its full 8 seconds, no pulse")
S.combat = True
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
cooldown(isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(2):
    S.now = S.now + 1.5
    poll()
S.now = S.now + 0.5
cooldown(isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
poll()
check(pulse_place.shown, "in combat, a parry brings it back after 3.5 s: longer than a global cooldown, early: pulse")
pulse_frame(2)
cooldown(isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.4
cooldown(isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET, secretZero=True)
poll()
check(not pulse_place.shown, "a hidden global cooldown: no pulse")
db.pulse.early = False
# In combat, instant spells one after another: the global cooldown never stops, and the game
# won't say whose cooldown it is (its timer may even count the global one). As MageGod 1.5.1


def gcd(active):
    G.COOLDOWNS[61304] = lua.table(isActive=active, duration=G.SECRET, startTime=G.SECRET)


def hidden_gcd():
    cooldown(isActive=True, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)


for _ in range(5):
    gcd(True)
    hidden_gcd()
    G.Fire("SPELL_UPDATE_COOLDOWN")
    for _ in range(7):
        S.now = S.now + 0.2
        poll()
gcd(False)
cooldown(isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pulse_place.shown, "in combat, five global cooldowns in a row: no pulse")
# Stormstrike cast in a fight, unseen: once the global cooldown is over it still cools down, so it's
# its own; back after its 8 seconds even with other global cooldowns going on
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
gcd(True)
hidden_gcd()
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 1.5
gcd(False)
poll()
for i in range(4):
    gcd(i % 2 == 0)
    S.now = S.now + 1.5
    poll()
S.now = S.now + 0.5
cooldown(isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
gcd(True)
poll()
check(pulse_place.shown and part.icon.tex == 17364, "in combat, Stormstrike back after 8 s, even under other global cooldowns: pulse")
pulse_frame(2)
G.COOLDOWNS[61304] = None
# A mob silences you: every spell shows cooling down for 4 s, and none of them was (as MageGod 1.5.2)
S.LOC = 1
for _ in range(20):
    hidden_gcd()
    S.now = S.now + 0.2
    poll()
S.LOC = 0
cooldown(isActive=False, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)
poll()
check(not pulse_place.shown, "a silence ending: no pulse")
S.LOC = 1
cooldown(isActive=True, duration=4, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
for _ in range(20):
    S.now = S.now + 0.2
    poll()
S.LOC = 0  # the game says it's over a moment before the spells
S.now = S.now + 0.2
poll()
cooldown(isActive=False, duration=0, startTime=0, isOnGCD=False)
S.now = S.now + 0.1
poll()
check(not pulse_place.shown, "a silence ending, its time showing: no pulse")
# Stormstrike already cooling down when the silence comes: it still pulses when it's back
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17364)
cooldown(isActive=True, duration=8, startTime=S.now, isOnGCD=False)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.LOC = 1
S.now = S.now + 4
poll()
S.LOC = 0
S.now = S.now + 4
cooldown(isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 17364, "cooling down before a silence: its pulse still comes")
pulse_frame(2)
# In combat, Stormstrike and Lightning Bolt (no cooldown of its own) known: the global cooldown shows
# both cooling down, and the game may not say a thing about it (no 61304, every time hidden). As MageGod 1.5.5
check(S.known[403], "Lightning Bolt known, from level 1")
SHARED = (17364, 403)


def all_cooling(active, only=SHARED):
    for i in only:
        G.COOLDOWNS[i] = lua.table(isActive=active, duration=G.SECRET, startTime=G.SECRET, isOnGCD=G.SECRET)


def gcd_chain(times=4):
    for _ in range(times):
        all_cooling(True)
        G.Fire("SPELL_UPDATE_COOLDOWN")
        for _ in range(7):
            S.now = S.now + 0.2
            poll()
    all_cooling(False)
    G.Fire("SPELL_UPDATE_COOLDOWN")


G.COOLDOWNS[61304] = None
gcd_chain()
check(not pulse_place.shown, "in combat, four global cooldowns in a row, the game saying nothing of them: no pulse")
# The global one never running, as the game says: still both at once, so not Stormstrike's
G.COOLDOWNS[61304] = lua.table(isActive=False, duration=0, startTime=0)
gcd_chain()
check(not pulse_place.shown, "the game says the global cooldown isn't running, and both cool down together: no pulse")
G.COOLDOWNS[61304] = None
# Stormstrike cast in the fight, unseen: once Lightning Bolt is ready it still cools down


def unseen_stormstrike(back):
    G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", G.SECRET)
    all_cooling(True)
    G.Fire("SPELL_UPDATE_COOLDOWN")
    for _ in range(7):  # its global cooldown, looked at all along
        S.now = S.now + 0.2
        poll()
    S.now = S.now + 0.1
    all_cooling(False, (403,))
    poll()
    own = ns.PulseState().own
    for _ in range(int(round((back - 1.5) / 0.5))):
        S.now = S.now + 0.5
        poll()
    all_cooling(False, (17364,))
    poll()
    return own


check(unseen_stormstrike(8), "Stormstrike cooling down with Lightning Bolt ready: its own")
check(pulse_place.shown and part.icon.tex == 17364, "Stormstrike back after its 8 s: its pulse")
pulse_frame(2)
# Only when it comes back early: a full one isn't early, though its wait only showed after the global one
db.pulse.early = True
unseen_stormstrike(8)
check(not pulse_place.shown, "only early, in combat: Stormstrike back after its full 8 s, no pulse")
unseen_stormstrike(3.5)
check(pulse_place.shown and part.icon.tex == 17364, "only early, in combat: a parry brings it back after 3.5 s, pulse")
pulse_frame(2)
db.pulse.early = False
for i in SHARED:
    G.COOLDOWNS[i] = None
S.combat = False
out = slash("tormenta" if es else "stormstrike")
check(pulse_place.shown, "/shamangod stormstrike shows it")
pulse_frame(2)
ns.SetUnlocked(True)
check(pulse_place.shown and part.box.alpha == 0.9, "moving the displays shows it to drag")
ns.SetUnlocked(False)
check(not pulse_place.shown, "locked: hidden")
db.pulse.enabled = False
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17364)
cooldown(isActive=True, duration=8, startTime=S.now)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 8
cooldown(isActive=False, duration=0)
poll()
check(not pulse_place.shown, "turned off: no pulse")
db.pulse.enabled = True

# More cooldowns: each its own, one after the other
know(17354)
check(ns.PulseState("manaTide").spell == 17354 and ns.PulseState("swiftness").spell == 16188
      and ns.PulseState("reincarnation").spell == 20608, "Mana Tide Totem (the rank you know), Nature's Swiftness, Reincarnation: watched")
check(ns.PulseState("farseer").spell == 425336, "and the trees' cooldowns you learnt")
for sid in (16188, 17354):
    G.COOLDOWNS[sid] = lua.table(isActive=True, duration=180, startTime=S.now, isOnGCD=False)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 16188)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17354)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 180
for sid in (16188, 17354):
    G.COOLDOWNS[sid] = lua.table(isActive=False, duration=0, startTime=0, isOnGCD=False)
poll()
check(pulse_place.shown and part.icon.tex == 16188 and len(ns.PulseState().queue) == 1,
      "two back at once: Nature's Swiftness now, Mana Tide Totem waiting")
pulse_frame(1.1)
check(pulse_place.shown and part.icon.tex == 17354, "and then Mana Tide Totem")
pulse_frame(2)
check(not pulse_place.shown, "both shown: gone")
db.pulse.spells.swiftness = False
G.COOLDOWNS[16188] = lua.table(isActive=True, duration=180, startTime=S.now, isOnGCD=False)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 16188)
G.Fire("SPELL_UPDATE_COOLDOWN")
S.now = S.now + 180
G.COOLDOWNS[16188] = lua.table(isActive=False, duration=0)
poll()
check(not pulse_place.shown, "Nature's Swiftness switched off: no pulse for it")
db.pulse.spells.swiftness = True
for sid in (16188, 17354):
    G.COOLDOWNS[sid] = None
out = slash("enfriamientos" if es else "cooldowns")
check(pulse_place.shown, "/shamangod cooldowns shows one of yours")
pulse_frame(2)

# ---------------------------------------------------------------- Your shocks on your enemies
ds = ns.DebuffsState()
check(ds.built == "stormstrike", f"only Stormstrike known so far: only it watched ({ds.built})")
know(8050, 8056)
ds = ns.DebuffsState()
check(ds.built == "flame,frost,stormstrike", f"Flame Shock and Frost Shock learnt: watched too ({ds.built})")
slot3 = ds.slots[3]
flame, frost, ss = slot3["flame"], slot3["frost"], slot3["stormstrike"]
fc = flame.container
check(fc.unit == "nameplate3" and fc.enabled and fc.slot.filter == "HARMFUL|PLAYER"
      and sorted(fc.slot.opts.candidateFilters.includeSpellIDs.keys()) == [8050, 8052, 8053, 10447, 10448, 29228],
      "a container per enemy nameplate, only your Flame Shock, every rank")
check(sorted(frost.container.slot.opts.candidateFilters.includeSpellIDs.keys()) == [8056, 8058, 10472, 10473]
      and list(ss.container.slot.opts.candidateFilters.includeSpellIDs.keys()) == [17364], "Frost Shock's and Stormstrike's")
fb = fc.button
check(fb.iconTexture is not None and fb.durationCooldown is not None and vals(fb.lines[1].color) == [0, 0, 0, 1],
      "the game puts in the aura's icon and its countdown, in the thin black edge")
plate = G.CreateFrame("Frame")
plate.UnitFrame = lua.table()  # a nameplate's unit frame, without the health bar the game would have
S.plate = plate
G.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
fp, rp, sp = list(flame.holder.point.values()), list(frost.holder.point.values()), list(ss.holder.point.values())
check(flame.holder.shown and fp[0] == "RIGHT" and G.Same(fp[1], plate) and fp[2] == "LEFT" and fp[3] == -6
      and rp[3] == -31 and sp[3] == -56 and flame.holder.width == 22, f"beside the plate, to its left, side by side: {fp[3]}, {rp[3]}, {sp[3]}")
check(fc.updates and fc.updates >= 1, "a new mob on that plate: its auras read again")
db.debuffs.frost = False
ns.RefreshAll()
ds = ns.DebuffsState()
check(ds.built == "flame,stormstrike" and not frost.container.enabled and ds.slots[3]["frost"] is None,
      "Frost Shock switched off: no longer watched")
db.debuffs.frost = True
ns.RefreshAll()
G.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
S.combat = True
db.debuffs.size = 30
ns.RefreshAll()
box = ns.DebuffsState().slots[3]["flame"]
check(box.holder.width == 22 and ns.DebuffsState().slots[3].pending, "a new size in a fight waits")
S.combat = False
G.Fire("PLAYER_REGEN_ENABLED")
check(box.holder.width == 30, "and comes after it")
db.debuffs.size = 22
ns.RefreshAll()
S.plate = None

# ---------------------------------------------------------------- Interrupt with Earth Shock
it = ns.InterruptState()
iframe = it.frame
check(it.spell == 8042, "Earth Shock known: it can interrupt")
S.dist = 15
G.COOLDOWNS[8042] = lua.table(isActive=False, duration=0, isOnGCD=False)
ns.UpdateInterrupt()
check(not iframe.shown, "the target isn't casting: nothing")
S.cast = lua.table("Fireball", False, 7)
G.Fire("UNIT_SPELLCAST_START", "target")
check(iframe.shown and iframe.icon.tex == 8042 and iframe.inner.alpha == 1 and iframe.text.text == L.INTERRUPT,
      "it casts, Earth Shock ready and in reach: its icon and the word")
check(iframe.width == 30 and iframe.height == 30 and iframe.text.font[2] == 12, "small, as the family's: 30 px")
ievents = next(f for f in G.FRAMES.values() if f.events["UNIT_SPELLCAST_NOT_INTERRUPTIBLE"])
check(ievents.events["UNIT_SPELLCAST_INTERRUPTIBLE"] and ievents.events["UNIT_SPELLCAST_CHANNEL_START"],
      "it hears when a cast becomes interruptible, and when it stops being")
S.plate = G.CreateFrame("Frame")
S.plate.UnitFrame = lua.table()
G.Fire("PLAYER_TARGET_CHANGED")
ipt = list(iframe.point.values())
check(ipt[0] == "LEFT" and G.Same(ipt[1], S.plate) and ipt[2] == "RIGHT", "beside the target's nameplate, to its right")
S.plate = None
G.Fire("PLAYER_TARGET_CHANGED")
check(G.Same(iframe.point[2], G.NAMED["ShamanGodInterruptSpot"]), "without a nameplate, where you put it")
S.cast = lua.table("Fireball", True, 7)
ns.UpdateInterrupt()
check(not iframe.shown, "a cast that can't be interrupted: nothing")
S.cast = lua.table("Fireball", False, 7)
G.COOLDOWNS[8042] = lua.table(isActive=True, duration=6, isOnGCD=False)
ns.UpdateInterrupt()
check(not iframe.shown, "Earth Shock cooling down: nothing")
G.COOLDOWNS[8042] = lua.table(isActive=True, duration=1.5, isOnGCD=True)
ns.UpdateInterrupt()
check(iframe.shown, "only the global cooldown: it's there")
G.COOLDOWNS[8042] = lua.table(isActive=False, duration=0, isOnGCD=False)
S.dist = 25
ns.UpdateInterrupt()
check(not iframe.shown, "out of Earth Shock's 20 yards: nothing")
S.dist = 15
# In combat Forever hides what it casts, and maybe whether it can be stopped
S.cast = lua.table(G.SECRET, G.Hidden(False), 7)
ns.UpdateInterrupt()
check(iframe.shown and iframe.inner.hiddenAlpha and iframe.inner.alpha == 1, "hidden cast that can be stopped: the game shows it")
S.cast = lua.table(G.SECRET, G.Hidden(True), 7)
ns.UpdateInterrupt()
check(iframe.shown and iframe.inner.hiddenAlpha and iframe.inner.alpha == 0, "one that can't: the game hides it")
S.cast = None
S.channel = lua.table("Arcane Missiles", False, 8)
G.Fire("UNIT_SPELLCAST_CHANNEL_START", "target")
check(iframe.shown and iframe.inner.alpha == 1, "a channel too")
db.interrupt.enabled = False
ns.UpdateInterrupt()
check(not iframe.shown, "it can be turned off")
db.interrupt.enabled = True
S.channel = None
ns.UpdateInterrupt()
check(not iframe.shown, "the cast over: gone")

# ---------------------------------------------------------------- Protection potions
ab = ns.AbsorbState().bar
astatus = next(f for f in G.FRAMES.values() if f.kind == "StatusBar" and G.Same(f.parent, ab))
S.absorb = 0
ns.UpdateAbsorb()
check(not ab.shown, "no shield: no bar")
S.absorb = 1950
auras(Lightning_Shield=(600, 600), Fire_Protection=(120, 120, 17543))
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17543)
G.RunTimers()
check(ab.shown and list(astatus.minmax.values()) == [0, 1950] and astatus.value == 1950 and ab.text.text == "1950"
      and ab.time.text == "2:00", f"a Greater Fire Protection Potion: a full bar, and its two minutes ({ab.text.text}, {ab.time.text})")
check(ab.icon.tex == 17543 and tuple(round(c, 2) for c in astatus.barColor.values()) == (1, 0.42, 0.1),
      "with its icon, in fire's orange")
S.absorb = 700
S.now = S.now + 30
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(astatus.value == 700 and ab.text.text == "700" and ab.time.text == "90", f"fire taken: 700 left, 90 s ({ab.time.text})")
S.absorb = 0
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(not ab.shown, "used up: the bar goes")
# In combat Forever hides how much it absorbs: the game fills the bar in itself
S.combat, S.secret = True, True
S.absorb = G.Hidden(1950)
G.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 17544)
G.RunTimers()
check(ab.shown and astatus.hiddenValue and ab.text.hiddenText and ab.text.text == "1950" and ab.time.text == "2:00"
      and tuple(round(c, 2) for c in astatus.barColor.values()) == (0.45, 0.75, 1),
      "in combat, a frost potion, hidden: the bar and its number still show it, in frost's blue")
S.now = S.now + 121
ns.UpdateAbsorb()
check(not ab.shown, "after its two minutes it goes")
S.combat, S.secret = False, False
S.absorb = 300
auras(Lightning_Shield=(600, 600), Power_Word__Shield=(25, 30, 10901))
G.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(ab.shown and list(astatus.minmax.values()) == [0, 300] and ns.AbsorbState().current.key == "powerWord",
      "a priest's Power Word: Shield, readable: it shows too")
S.absorb = 400
auras(Lightning_Shield=(600, 600), Shadow_Ward=(28, 30, 6229))
S.now = S.now + 31
ns.UpdateAbsorb()
check(ab.shown and ns.AbsorbState().current.key == "ward"
      and tuple(round(c, 2) for c in astatus.barColor.values()) == (0.62, 0.4, 1),
      "another class's shield (a warlock's Shadow Ward): known, in its colour")
db.absorb.width, db.absorb.height = 250, 20
ns.RefreshAll()
check(ab.width == 250 and ab.height == 20 and ab.tag.width == 20, "its size is yours to set")
db.absorb.width, db.absorb.height = 160, 14
db.absorb.enabled = False
ns.UpdateAbsorb()
check(not ab.shown, "it can be turned off")
db.absorb.enabled = True
S.absorb = 0
auras(Lightning_Shield=(600, 600))
ns.UpdateAbsorb()

# ---------------------------------------------------------------- Options
ns.ToggleOptions("buffs")
check(set(page.keys()) == {"buffs", "totems", "procs", "swing", "range", "target", "threat"}, f"pages: {list(page.keys())}")
controls = {c.setting: c for c in page["buffs"].controls.values()}
shield_choice = controls[L.OPT_SHIELD_CHOICE]
check(shield_choice.text == L.CHOICE_AUTO, f"shield choice: {shield_choice.text}")
shield_choice.scripts.OnClick(shield_choice)
check(db.buffs.shieldChoice == "lightning" and shield_choice.text == "Lightning Shield", f"next: {shield_choice.text}")
shield_choice.scripts.OnClick(shield_choice)
shield_choice.scripts.OnClick(shield_choice)
check(db.buffs.shieldChoice == "auto", "and round again")
weapon_choice = controls[L.OPT_WEAPON_CHOICE]
weapon_choice.scripts.OnClick(weapon_choice)
check(db.buffs.weaponChoice == "rockbiter" and weapon_choice.text == "Rockbiter Weapon", f"imbue choice: {weapon_choice.text}")
db.buffs.weaponChoice = "auto"
for key in (L.OPT_CLICK, L.OPT_IN_COMBAT, L.OPT_GATHER % ("Find Herbs", "Find Minerals"), L.OPT_REAGENTS % "Reagent Economy", L.OPT_ABSORB, L.OPT_ABSORB_ICON, L.OPT_MANA, L.OPT_MANA_TICKS, L.OPT_MANA_REGEN_COLOR, L.OPT_RESPEC):
    check(key in controls, f"the reminders page has: {key}")
ns.ShowOptionsPage("totems")
tcontrols = {c.setting: c for c in page["totems"].controls.values()}
fade = tcontrols[L.OPT_TOTEMS_FADE]
fade.checked = False
fade.scripts.OnClick(fade)
check(not db.totems.fade, "the totems' red can be turned off")
fade.checked = True
fade.scripts.OnClick(fade)
ns.ShowOptionsPage("swing")
scontrols = {c.setting: c for c in page["swing"].controls.values()}
check(L.OPT_SWING_BLIZZARD in scontrols and L.OPT_SWING_MAIN_COLOR in scontrols, "the swing page")
ns.ShowOptionsPage("range")
rcontrols = {c.setting: c for c in page["range"].controls.values()}
check(all(L.RANGE[s] in rcontrols for s in ("melee", "shock", "ranged", "far", "out")), "a preview sample for each range state")
ns.ShowOptionsPage("target")
tgcontrols = {c.setting: c for c in page["target"].controls.values()}
check(L.OPT_DEBUFFS in tgcontrols and "Flame Shock" in tgcontrols and L.OPT_INTERRUPT % "Earth Shock" in tgcontrols,
      "the Target page: your shocks' timers and the interrupt")
ns.ShowOptionsPage("procs")
pc2 = {c.setting: c for c in page["procs"].controls.values()}
check(L.OPT_PULSE in pc2 and "Mana Tide Totem" in pc2 and "Reincarnation" in pc2, "a switch for each cooldown")
ns.ShowOptionsPage("threat")
check(any(c.setting == L.OPT_THREAT for c in page["threat"].controls.values()), "the aggro page")
check(G.NAMED["ShamanGodOptions"] is not None and win.unlockButton is not None, "a button to move the displays")
win.Hide(win)

# ---------------------------------------------------------------- Moving the displays
auras()
ns.SetUnlocked(True)
check(reminders() == [(324, True, ""), (8024, False, "1:35")], f"unlocked: samples of the reminders: {reminders()}")
check(not shield_click.shown, "the cast buttons stay out of the way")
check(gather_icon.shown and gather_icon.icon.tex == 2383, "and the gathering one")
check([s for s, *_ in shown_totems()] == [EARTH, FIRE, WATER, AIR], "the four totems")
check(reagent1.shown and reagent1.icon.tex == 170300, "a reagent sample too")
check(iframe.shown and G.NAMED["ShamanGodInterruptSpot"].mover.shown, "and the interrupt warning, to drag")
check(rng.shown and thr.shown and mana.shown and sholder.shown and spot.shown and ab.shown and ab.text.text == "1300",
      "and everything else, the potion bar too")
check(all(f.mover.shown for f in ns.movers.values()), "each with its handle")
ns.SetUnlocked(False)
check(reminders() == [(324, True, "")] and not holder.shown and not thr.shown and not mana.shown, "locked: back to what's real")
S.combat = True
out = slash("unlock")
check(not ns.unlocked and out[0] == L.PREFIX + L.NOT_IN_COMBAT, "not in combat")
S.combat = False

# ---------------------------------------------------------------- Not a shaman
S["class"] = "WARRIOR"
auras()
ns.RefreshAll()
S.mana = 500
ns.UpdateMana()
check(reminders() == [] and range_at(22) is None and not mana.shown and not holder.shown, "a warrior sees none of it")
S.mana = 1000
S["class"] = "SHAMAN"

out = slash("ayuda" if es else "help")
check(len(out) == len(list(L.HELP.values())), "help lists the commands")
slash("boton" if es else "button")
check(db.minimapButton.hide and not G.NAMED["ShamanGodMinimapButton"].shown, "the minimap button can be hidden")
slash("button")

# ---------------------------------------------------------------- Talent reset price at the trainer
rs = ns.RespecState()
rnote, recs = rs.note, rs.records
DAY = 86400
T0 = 1795600000
S.server, S.money = T0, 500000
popup = G.CreateFrame("Frame")
TRAINER = lua.eval('{ { gossipOptionID = 101, name = "I am here for training." }, { gossipOptionID = 102, name = "I wish to unlearn my class or legacy talents." } }')
G.GOSSIP_OPTIONS = TRAINER
G.Fire("GOSSIP_SHOW")
check(rnote.shown and G.Same(rnote.anchor, G.GossipFrame), "your class trainer: a note under its window")
check((L.RESPEC_UNKNOWN % "ShamanGod") in rnote.body.text and rnote.title.text == L.RESPEC_TITLE, "no reset written down yet: it says so")
check(tuple(round(c, 2) for c in rnote.title.color.values())[:3] == (0, 0.44, 0.87), "in the shaman's colour")
G.Fire("GOSSIP_CLOSED")
G.C_GossipInfo.SelectOption(102)
G.POPUPS.CONFIRM_TALENT_WIPE = popup
G.Fire("CONFIRM_TALENT_WIPE", 10000, 0)
G.RunTimers()
check(rnote.shown and G.Same(rnote.anchor, popup), "the price dialog: the note under it")
G.ConfirmTalentWipe()
S.money = 490000
G.Fire("PLAYER_MONEY")
r = recs["0"]
check(r.reset == T0 and r.paid == 10000, "paid: the reset written down, with its price")
out = slash("talentos" if es else "respec")
check(any(L.RESPEC_TITLE in line for line in out), "and in the chat")
popup.shown = False
rnote.scripts.OnUpdate(rnote, 0.3)
check(not rnote.shown, "the dialog gone: the note too")
S["class"] = "MAGE"
G.Fire("GOSSIP_SHOW")
check(not rnote.shown, "another class: not this addon's trainer")
S["class"] = "SHAMAN"


# ---------------------------------------------------------------- Another class: nothing on screen
# Every ...God addon is installed and the game loads them all: on a mage, ShamanGod shows nothing,
# however many of its reasons to show something hold. Only its options and the minimap button stay.
# A second game, logging in as a mage
other = LuaRuntime(unpack_returned_tuples=True)
other_printed = []
other.globals().py_print = lambda *a: other_printed.append(" ".join(str(x) for x in a))
other.globals().LOCALE = LOCALE
other.execute(MOCK)
other.execute(GUARDS)
OG = other.globals()
OS = OG.G
OS["class"] = "MAGE"
for sid, name in ((1459, "Arcane Intellect"), (23028, "Arcane Brilliance"), (3561, "Teleport: Stormwind")):
    OG.SPELLS[sid] = name
OS.known = other.table_from({1459: True, 2383: True, 3561: True, 324: True, 8042: True, 403: True, 16164: True})
OS["items"] = other.table_from({17031: 0})  # no Rune of Teleportation
OS.free = other.table_from({0: 2, 1: 0, 2: 0, 3: 0, 4: 0})  # two free slots
OS.durability = other.table_from({5: other.table(10, 100)})  # worn out
OS.group = True
OS.party = other.table("Thrall")
OS.unitAuras = other.table_from({"party1": other.table()})  # without Arcane Intellect
OG.TRACKING = other.table(other.table_from({"name": "Find Herbs", "spellID": 2383, "active": False, "type": "spell"}))
OS.target = other.table_from({"hostile": True})
OS.cast = other.table("Fireball", False, 7)
OS.dist = 15
OG.TOTEMS[2] = other.table("Strength of Earth Totem", OS.now, 120, 8075, 8075)
OS.absorb = 500
OS.mana, OS.manaMax = 500, 1000
OG.MERCHANT = other.table(17031)
OS.repairs = True
ons = other.table()
oload = other.eval('function(src, name) return assert(loadstring(src, "@" .. name)) end')
for fname in files:
    oload(Path(ADDON, fname).read_text(encoding="utf-8"), fname)("ShamanGod", ons)
OG.BuildItemYards(ons)
OG.NS = ons
other.execute("""
-- Every reason to show something, as the game would send it
function EverythingHappens()
  for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED",
      "UPDATE_INVENTORY_DURABILITY", "GROUP_ROSTER_UPDATE", "MINIMAP_UPDATE_TRACKING", "PLAYER_TARGET_CHANGED",
      "UNIT_AURA", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_SPELLCAST_START", "PLAYER_TOTEM_UPDATE", "PLAYER_SWING" }) do
    if event == "ADDON_LOADED" then Fire(event, "ShamanGod")
    elseif event == "PLAYER_TOTEM_UPDATE" then Fire(event, 2)
    elseif event == "PLAYER_SWING" then Fire(event, 2.6, 0)
    elseif event == "UNIT_AURA" or event == "UNIT_ABSORB_AMOUNT_CHANGED" then Fire(event, "player")
    elseif event == "UNIT_SPELLCAST_START" then Fire(event, "target")
    else Fire(event) end
  end
  NS.RefreshAll()
  local errors = {}
  for _, f in ipairs(FRAMES) do
    if f.scripts.OnUpdate then
      local ok, err = pcall(f.scripts.OnUpdate, f, 1)
      if not ok then errors[#errors + 1] = tostring(err) end
    end
  end
  return errors
end
-- The addon's frames that show, and the handles to drag them
local EMPTY = { ShamanGodMinimapButton = true, ShamanGodOptions = true, ShamanGodRangeSpot = true,
  ShamanGodThreatSpot = true, ShamanGodInterruptSpot = true, ShamanGodReminders = true, ShamanGodProcs = true }
function OnScreen()
  local out = {}
  for name, f in pairs(NAMED) do
    if name:find("^ShamanGod") and not EMPTY[name] and f.shown then out[#out + 1] = name end
  end
  for key, f in pairs(NS.movers) do
    if f.mover and f.mover.shown then out[#out + 1] = "handle " .. key end
  end
  local procs = NS.ProcsState("clearcasting")
  if procs.spot and procs.spot.shown then out[#out + 1] = "procs sample" end
  if next(NS.DebuffsState().slots) then out[#out + 1] = "shock timers" end
  table.sort(out)
  return out
end
""")


def on_screen():
    return list(OG.OnScreen().values())


errors = list(OG.EverythingHappens().values())
check(not errors, f"a mage logs in with every reason for a reminder: no errors {errors}")
check(on_screen() == [], f"a mage: none of ShamanGod's displays show {on_screen()}")
check(OG.NAMED["ShamanGodMinimapButton"].shown, "only its minimap button")
OS.combat = True
OG.Fire("PLAYER_REGEN_DISABLED")
errors = list(OG.EverythingHappens().values())
check(not errors and on_screen() == [], f"and nothing in a fight either {on_screen()} {errors}")
OS.combat = False
OG.Fire("PLAYER_REGEN_ENABLED")
other_printed.clear()
OG.Fire("MERCHANT_SHOW")
check(not any("ShamanGod" in line for line in other_printed), f"at a vendor, no word in the chat: {other_printed}")
other_printed.clear()
ons.SetUnlocked(True)
errors = list(OG.EverythingHappens().values())
check(not ons.unlocked and on_screen() == [] and not errors, f"moving the displays: nothing to move {on_screen()}")
check(len(other_printed) == 1 and ons.L.OTHER_CLASS in other_printed[0], f"and it says why: {other_printed}")
other_printed.clear()
OG.SlashCmdList.SHAMANGOD("")
check(OG.NAMED["ShamanGodOptions"] is not None and OG.NAMED["ShamanGodOptions"].shown, "its options still open")
OG.SlashCmdList.SHAMANGOD("")
check(OS.durability is not None and OG.CVARS.showSwingTimer == "1", "and the game's own swing timer is left as it was")
# Should moving ever get through on a mage, the samples still keep to a shaman
other.execute("NS.unlocked = true")
errors = list(OG.EverythingHappens().values())
check(on_screen() == [] and not errors, f"even with the displays unlocked, no sample on a mage {on_screen()}")
other.execute("NS.unlocked = false")
OG.EverythingHappens()
# The control: the same character taken for a shaman shows plenty, so the reasons above are real ones
# and the checks above can fail. Everything it shows is what the class filter keeps off a mage
other.execute("NS.IsShaman = function() return true end")
other_printed.clear()
OG.EverythingHappens()
shown_as_shaman = on_screen()  # out of a fight: the row's reminders
OS.combat = True
OG.Fire("PLAYER_REGEN_DISABLED")
OG.EverythingHappens()
shown_as_shaman += on_screen()  # in one: the bars
OS.combat = False
OG.Fire("PLAYER_REGEN_ENABLED")
OG.Fire("MERCHANT_SHOW")
check(all(name in shown_as_shaman for name in ("ShamanGodReagent1", "ShamanGodrepair1", "ShamanGodrepair2", "ShamanGodGather",
                                               "ShamanGodTotems", "ShamanGodAbsorb", "ShamanGodInterrupt", "ShamanGodMana"))
      and any("ShamanGod" in line for line in other_printed),
      f"control: taken for a shaman, the same reasons show reminders, bars and vendor lines ({len(set(shown_as_shaman))} displays)")

print()
blocked = sorted(set(G.BLOCKED.values()))
# ---------------------------------------------------------------- At a merchant: repair and buy reagents (shared files)
# (ClassGods/test_vendor_block.py: the same block in every ...God harness)
lua.execute('''
G.bought = {}
G.prices = {}
GetMerchantNumItems = function() return #G.merchant end
GetMerchantItemID = function(i) return G.merchant[i] end
GetMerchantItemInfo = function(i) local id = G.merchant[i] return "item " .. id, 0, G.prices[id] or 100, 1, -1, true end
GetMerchantItemMaxStack = function() return 20 end
BuyMerchantItem = function(i, n)
  local id = G.merchant[i]
  table.insert(G.bought, n)
  G.items[id] = (G.items[id] or 0) + n
  G.money = G.money - (G.prices[id] or 100) * n
end
GetMoney = function() return G.money or 0 end
GetRepairAllCost = function() return G.repairCost or 0, (G.repairCost or 0) > 0 end
RepairAllItems = function() G.repaired = (G.repaired or 0) + 1 G.money = G.money - G.repairCost G.repairCost = 0 end
CanMerchantRepair = function() return G.repairs end
GetCoinTextureString = nil
''')
if S["items"] is None:
    S["items"] = lua.table()
S.merchant = lua.table()
VT = ns.REPAIR_TEXT
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
S["class"] = me
other = "PRIEST" if me != "PRIEST" else "MAGE"
check(db.repair.auto is False and VT.OPT_AUTO, "repairing at a merchant: an option, off by default")
S.repairs, S.repairCost, S.money, S.repaired = True, 12345, 100000, 0
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 0, "off: it doesn't repair")
db.repair.auto = True
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and S.money == 100000 - 12345 and len(printed) == 1 and VT.REPAIRED % "1g 23s 45c" in printed[0],
      f"on: it repairs everything and says what it cost: {list(printed)}")
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1, "nothing worn: it doesn't repair again")
S.repairCost, S.money = 50000, 1000
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and len(printed) == 1 and VT.SHORT % "5g 0s 0c" in printed[0],
      f"not enough money: says so and doesn't repair: {list(printed)}")
S.money = 100000
S.repairs = False
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "a merchant who doesn't repair: nothing")
S.repairs = True
S["class"] = other
printed.clear()
G.Fire("MERCHANT_SHOW")
check(S.repaired == 1 and not printed, "another class: this addon doesn't repair (that class's own does)")
S["class"] = me
S.repairs, S.repairCost = False, 0
db.repair.auto = False

own = ns.REAGENTS[me] if ns.REAGENTS else None
r = None
if own:
    for i in range(1, len(own) + 1):
        if own[i].vendor and own[i].stock and G.C_Spell.GetSpellName(own[i].spells[1]):
            r = own[i]
            break
if r:
    RT2 = ns.REAGENT_TEXT
    check(db.reagents.buy is False and RT2.OPT_BUY, "buying reagents: an option, off by default")
    # Only its spell known: a better rank would take over
    for i in range(1, len(own) + 1):
        for j in range(1, len(own[i].spells) + 1):
            S.known[own[i].spells[j]] = None
    know(r.spells[1])
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 2
    S.merchant = lua.table(159, r.item)
    S.money = 1000000
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == 0, "off: it doesn't buy")
    db.reagents.buy = True
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    want = r.stock - 2
    check(S["items"][r.item] == r.stock and sum(S.bought[i] for i in range(1, len(S.bought) + 1)) == want
          and all(S.bought[i] <= 20 for i in range(1, len(S.bought) + 1)),
          f"on: it buys up to {r.stock}, at most a stack at a time: {S['items'][r.item]}")
    money = f"{want * 100 // 10000}g {want * 100 // 100 % 100}s 0c"
    check(len(printed) == 1 and RT2.BOUGHT.split("%d")[0] in printed[0] and money in printed[0],
          f"and says what it bought and spent: {list(printed)}")
    bought = len(S.bought)
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(len(S.bought) == bought and not printed, "enough already: nothing")
    S["items"][r.item] = 0
    S.money = 250
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 2, f"only what the money pays for: {S['items'][r.item]}")
    S.money = 0
    S["items"][r.item] = 0
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0 and len(printed) == 1 and RT2.SHORT.split("%s")[0] in printed[0],
          f"no money: says so: {list(printed)}")
    S.money = 1000000
    S["class"] = other
    printed.clear()
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == 0, "another class: this addon doesn't buy")
    S["class"] = me
    db.reagents.enabled = False
    G.Fire("MERCHANT_SHOW")
    check(S["items"][r.item] == r.stock, "it buys with the low reagent reminder off too")
    db.reagents.enabled = True
    db.reagents.buy = False
    know(r.spells[1], on=False)
    G.Fire("SPELLS_CHANGED")
    S["items"][r.item] = 0
    S.merchant = lua.table()
    G.Fire("BAG_UPDATE_DELAYED")

# ---------------------------------------------------------------- Reagent vendors on the world map (shared files)
# (ClassGods/test_reagentmap_block.py: the same block in every ...God harness that spends reagents)
lua.execute('''
HBD_PINS_WORLDMAP_SHOW_PARENT = 1
local pinsLib = {
  AddWorldMapIconMap = function(_, ref, pin, m, x, y) G.mapPins = (G.mapPins or 0) + 1 G.lastPin = pin end,
  RemoveAllWorldMapIcons = function() G.mapPins = 0 end,
}
LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return pinsLib end end })
UnitFactionGroup = function() return G.faction or "Alliance" end
''')
MT = ns.REAGENT_MAP_TEXT
me = {"MageGod": "MAGE", "PriestGod": "PRIEST", "DruidGod": "DRUID", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK"}[Path(ADDON).resolve().name]
S["class"] = me
own = ns.REAGENTS[me]
r = None
for i in range(1, len(own) + 1):
    if own[i].vendor and G.C_Spell.GetSpellName(own[i].spells[1]):
        r = own[i]
        break
check(db.reagents.map is True and MT.OPT_MAP, "reagent vendors on the map: an option, on by default")
for i in range(1, len(own) + 1):
    for j in range(1, len(own[i].spells) + 1):
        S.known[own[i].spells[j]] = None
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, f"none of its spells known: no vendors on the map ({S.mapPins})")
know(r.spells[1])
G.Fire("SPELLS_CHANGED")
vendors = ns.REAGENT_VENDORS


def expected(side):
    n = 0
    for _, v in vendors.items():
        sells = any(v["items"][k] == r.item for k in range(1, len(v["items"]) + 1))
        if sells and v.side in (side, "B"):
            n += 1
    return n


S.faction = "Alliance"
ns.RefreshReagentMap()
check(S.mapPins == expected("A") and S.mapPins > 0, f"its spell known: the Alliance vendors of {r.item} ({S.mapPins})")
pin = S.lastPin
check(pin["items"][1] == r.item, "the pin is that reagent")
S.faction = "Horde"
ns.RefreshReagentMap()
check(S.mapPins == expected("H") and S.mapPins > 0, f"a Horde character: the Horde ones ({S.mapPins})")
S.faction = None
db.reagents.map = False
ns.RefreshReagentMap()
check(S.mapPins == 0, "turned off: none")
db.reagents.map = True
S["class"] = "HUNTER"
ns.RefreshReagentMap()
check(S.mapPins == 0, "another class: this addon draws none")
S["class"] = me
S.known[1225503] = True
G.Fire("SPELLS_CHANGED")
ns.RefreshReagentMap()
check(S.mapPins == 0, "with Reagent Economy: none")
S.known[1225503] = None
know(r.spells[1], on=False)
G.Fire("SPELLS_CHANGED")
lua.execute("LibStub = nil")

# ---------------------------------------------------------------- The tracking reminder, left to FarmGod (shared file)
# (ClassGods/test_gather_block.py: the same block in every ...God harness)
lua.execute('''
G.gatherSaved = { minimap = C_Minimap, know = IsPlayerSpell, inside = IsInInstance, taxi = UnitOnTaxi, blocked = false }
C_Minimap = { GetNumTrackingTypes = function() return 1 end,
  GetTrackingInfo = function(i) return { name = "Find Herbs", spellID = 2383, active = false } end }
IsPlayerSpell = function(id) return id == 2383 end
IsInInstance = function() return false, "none" end
UnitOnTaxi = function() return false end
''')
gather_db = ns.db.gather
gather_was = gather_db.enabled
gather_db.enabled = True
gather_blocked = ns.GatherBlocked
ns.GatherBlocked = None
check(ns.GatherReminder() is not None, "Find Herbs off out in the world: the tracking reminder")
lua.execute("FarmGod_ShowsGather = function() return true end")
check(ns.GatherReminder() is None, "FarmGod shows that reminder itself: this addon leaves it, never two")
lua.execute("FarmGod_ShowsGather = function() return false end")
check(ns.GatherReminder() is not None, "FarmGod's turned off: the reminder is back here")
lua.execute('''
FarmGod_ShowsGather = nil
C_Minimap, IsPlayerSpell, IsInInstance, UnitOnTaxi = G.gatherSaved.minimap, G.gatherSaved.know, G.gatherSaved.inside, G.gatherSaved.taxi
''')
ns.GatherBlocked = gather_blocked
gather_db.enabled = gather_was

# ---------------------------------------------------------------- Missing buffs your group can give (shared file)
# (ClassGods/test_groupneeds_block.py: the same block in every ...God harness)
me = {"HunterGod": "HUNTER", "MageGod": "MAGE", "WarriorGod": "WARRIOR", "PaladinGod": "PALADIN", "RogueGod": "ROGUE",
      "PriestGod": "PRIEST", "ShamanGod": "SHAMAN", "WarlockGod": "WARLOCK", "DruidGod": "DRUID"}[Path(ADDON).resolve().name]
party = [c if c != me else "WARRIOR" for c in ("MAGE", "PRIEST", "DRUID", "PALADIN")]
lua.execute('''
local saved = { IsInInstance = IsInInstance, IsInGroup = IsInGroup, IsInRaid = IsInRaid, UnitExists = UnitExists,
  UnitIsUnit = UnitIsUnit, UnitClass = UnitClass, aura = C_UnitAuras.GetAuraDataByIndex, SendChatMessage = SendChatMessage,
  UnitIsDeadOrGhost = UnitIsDeadOrGhost, InCombatLockdown = InCombatLockdown, name = C_Spell.GetSpellName }
G.needs = { party = {}, buffs = {}, inside = false, sent = {} }
IsInInstance = function() return G.needs.inside, G.needs.inside and "party" or "none" end
IsInGroup = function() return #G.needs.party > 0 end
IsInRaid = function() return false end
UnitExists = function(u) local i = type(u) == "string" and u:match("^party(%d)$") if i then return G.needs.party[tonumber(i)] ~= nil end return saved.UnitExists(u) end
UnitIsUnit = function(a, b) return a == b end
UnitClass = function(u)
  if u == "player" then return "X", G.needs.class end
  local i = type(u) == "string" and u:match("^party(%d)$")
  if i then return "X", G.needs.party[tonumber(i)] end
  return saved.UnitClass(u)
end
C_UnitAuras.GetAuraDataByIndex = function(u, i, f)
  if u ~= "player" then return saved.aura(u, i, f) end
  local n = G.needs.buffs[i]
  if n then return { name = n } end
end
C_Spell.GetSpellName = function(id) return saved.name(id) or ("spell " .. id) end
SendChatMessage = function(msg, channel) table.insert(G.needs.sent, msg .. "|" .. channel) end
UnitIsDeadOrGhost = function() return false end
InCombatLockdown = function() return G.needs.combat end
function G.RestoreNeeds()
  IsInInstance, IsInGroup, IsInRaid, UnitExists = saved.IsInInstance, saved.IsInGroup, saved.IsInRaid, saved.UnitExists
  UnitIsUnit, UnitClass, C_UnitAuras.GetAuraDataByIndex = saved.UnitIsUnit, saved.UnitClass, saved.aura
  SendChatMessage, UnitIsDeadOrGhost, InCombatLockdown, C_Spell.GetSpellName = saved.SendChatMessage, saved.UnitIsDeadOrGhost, saved.InCombatLockdown, saved.name
end
''')
N = S.needs
N["class"] = me
NT = ns.GROUP_NEEDS_TEXT
check(db.groupNeeds.enabled is True and NT.OPT and NT.OPT_ANYWHERE, "the missing buffs row: an option, on by default")
st = ns.GroupNeedsState()
gbar = st.bar


def shown():
    ns.UpdateGroupNeeds()
    bs = st.buttons
    return [bs[i].entry.key for i in range(1, len(bs) + 1) if bs[i].shown] if gbar.shown else []


def name_of(i):
    return G.C_Spell.GetSpellName(i)


want = [k for k, c in (("intellect", "MAGE"), ("fortitude", "PRIEST"), ("mark", "DRUID"), ("blessing", "PALADIN"))
        if c in party and c != me and not (k == "intellect" and me in ("WARRIOR", "ROGUE"))]
N.party = lua.table(*party)
check(shown() == [], "in a group, out in the world: nothing")
N.inside = True
check(shown() == want, f"in a dungeon with {party}: what they can give you ({shown()})")
N.buffs = lua.table(name_of(21562))
check("fortitude" not in shown(), "Prayer of Fortitude on you: Fortitude isn't missing")
N.buffs = lua.table()
first = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key != "blessing"][0]
first.scripts.OnClick(first)
check(list(N.sent.values()) == [NT.ASK % first.entry.name + "|PARTY"], f"a click asks for it in the party chat: {list(N.sent.values())}")
first.scripts.OnClick(first)
check(len(N.sent) == 1, "a second click right away: not asked again")
S.now = S.now + 11
first.scripts.OnClick(first)
check(len(N.sent) == 2, "after a while: asked again")
if "blessing" in want:
    pal = [b for b in (st.buttons[i] for i in range(1, len(st.buttons) + 1)) if b.shown and b.entry.key == "blessing"][0]
    pal.scripts.OnClick(pal)
    check(st.menu.shown, "the blessing: a click opens the blessings")
    kings = st.menu.rows[3]
    kings.scripts.OnClick(kings)
    check(not st.menu.shown and db.groupNeeds.blessing == "kings" and list(N.sent.values())[-1] == NT.ASK % name_of(20217) + "|PARTY",
          f"picking Kings asks for it and remembers it: {list(N.sent.values())[-1]}")
    N.buffs = lua.table(name_of(25898))
    check("blessing" not in shown(), "Greater Blessing of Kings on you, one paladin: no blessing missing")
    N.buffs = lua.table()
    db.groupNeeds.blessing = "wisdom"
N.combat = True
check(shown() == [], "in a fight: nothing")
N.combat = None
db.groupNeeds.enabled = False
check(shown() == [], "turned off: nothing")
db.groupNeeds.enabled = True
N.inside = False
db.groupNeeds.anywhere = True
check(shown() == want, "with 'also outside': out in the world too")
db.groupNeeds.anywhere = False
N.inside = True
N["class"] = "HUNTER" if me != "HUNTER" else "MAGE"
check(shown() == [], "another class's character: this addon draws nothing")
N["class"] = me
N.party = lua.table()
check(shown() == [], "alone: nothing")
S.RestoreNeeds()
ns.UpdateGroupNeeds()

check(not blocked, f"nothing secure touched in a fight (the game blocks it): {blocked}")
leaks = sorted(set(G.LEAKS.values()))
check(not leaks, f"no globals left behind: {leaks}")

print("FAILURES:" if fails else f"All good ({LOCALE}).", fails if fails else "")
sys.exit(1 if fails else 0)
