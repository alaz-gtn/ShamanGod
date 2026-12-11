# 1.3.6

- **Fixed**: Alaindia, the reagent vendor in Darnassus, was marked on the map in the Temple of the Moon; she stands by the bank.

# 1.3.5

- **One gathering reminder, not two**: with FarmGod installed and its tracking reminder on, this addon leaves that reminder to FarmGod, so Find Herbs or Find Minerals is never asked for twice. Without FarmGod, or with its reminder off, it shows here as before.

# 1.3.4

- **No false "cooldown ready" pulse from the global cooldown in combat.** In a fight Forever may not let addons read the global cooldown at all, so a chain of spells cast one after another, longer than any global cooldown, counted as Stormstrike's or Mana Tide Totem's own cooldown, and they pulsed without being cast. Now the addon also watches Lightning Bolt, which has no cooldown of its own: while it and the others all show cooling down, that's the global cooldown (or a silence) and the wait starts afresh; one still cooling down with Lightning Bolt ready is on its own cooldown, and still pulses when it's back.
- **Stormstrike "only when back early"** no longer takes a full cooldown for a reset in a fight: back early counts from the first moment it was seen cooling down.

# 1.3.3

- **No more Lua errors in a group** ("Auras cannot be accessed when secret"): when a party member was fighting and you weren't, the game hides their buffs, and asking for them is an error in Forever. Now the addon checks first and leaves that member out until the fight is over.

# 1.3.2

- **No false "cooldown ready" pulse after a silence or a stun.** While a mob silences or stuns you, or locks out a school, the game shows every spell cooling down; when it ended, spells that were never on cooldown pulsed. Now the addon knows when you've lost control (and gives it half a second more, as the game may say it's over a moment before the spells), and doesn't count that time. A spell that was already cooling down before the silence still pulses when it's back.

# 1.3.1

- **No more false "cooldown ready" pulses in combat.** Casting instant spells one after another keeps the global cooldown running non-stop, and in combat the game hides whose cooldown each one is: the wait counted up past the global cooldown's length and, when the chain ended, spells that were never on cooldown pulsed. Now the addon reads the global cooldown itself and only starts counting once a spell is seen cooling down with the global one over. A spell cast in a fight still pulses when its own cooldown ends, even under other global cooldowns.

# 1.3.0

- **Missing buffs row** in dungeons and raids: a small row with the buffs your group can give you and you don't have (Arcane Intellect with a mage in the group, Fortitude with a priest, Mark of the Wild with a druid, a blessing per paladin). Click one to ask for it in the group chat ("Missing Arcane Intellect"); the paladin's lets you pick the blessing to ask for, and remembers it. Your own class's buffs are left out, and nothing in combat. Drag it with Move displays; an option turns it off, another shows it outside dungeons too.

# 1.2.0

- **Reagent vendors on the world map**: the vendors who sell the reagents of the spells you know (Ankh, Shiny Fish Scales, Fish Oil), only your faction's, each pin with the reagent's icon. Hover one for what it has of yours and how many you carry; click it for a waypoint (TomTom's if you have it). None with Reagent Economy. An option in the reagents section turns it off. Data from QuestieDB. If you update with the game open, restart it: the addon brings a new Libs folder.

# 1.1.1

- **Repair at a merchant** (an option, off by default): talking to a merchant who repairs fixes everything you wear and carry with your money, and says in the chat what it cost; without enough money it says so. Only this class's addon does it, so with every ...God addon on you pay once.
- **Buy your reagents at a merchant** (an option, off by default): a merchant who sells one you spend tops you up to a handful (10 runes, 20 powders, candles or feathers, 5 seeds...), only for the spells you know and not with Reagent Economy; it buys only what your money pays for and says in the chat what it bought and spent. Works with the low reagent reminder off too.
- **Cooldown pulses**: casting several spells in a row (your buffs from the reminders, say) no longer makes spells that weren't cooling down pulse as if they had come back: a global cooldown's time no longer counts.

# 1.0.2

- The interrupt warning (Earth Shock's icon beside your target) is smaller: 30 px, as in the rest of the family.

# 1.0.1

- **Nothing on another class.** With every ...God addon installed, the game loads them all on every character: on a character that isn't a shaman, ShamanGod now shows nothing at all, no reminders, bars, procs or samples, and says nothing at vendors. Only its options and its minimap button stay. Move displays says this character isn't a shaman.
- The Maelstrom Weapon stack count (shown when the game won't take the diamonds) gets its font before the game writes in it.
- Group buffs updated to the family's latest.

# 1.0.0

First release, for the shaman in WoW Forever. English and Spanish.

- **Your totems and their time**: earth, fire, water and air side by side under your character, each with its countdown. In combat Forever hides a totem's time from addons, so the game counts it down itself on the icon. One that ends or is killed turns red and fades out, so you know which to put down again; Totemic Recall, dying and loading screens don't.
- **Clickable reminders above you**, small icons with a thin black edge: Lightning Shield or Water Shield, your weapon's imbue (an hour in Forever), Find Herbs or Find Minerals out in the world, reagents running low (Ankh, Shiny Fish Scales, Fish Oil; not with Reagent Economy), worn gear and full bags. Grey while missing, with their time or count. A click casts the spell, out of combat.
- **Procs for your build**, small and faint, drawn by the game so they work in combat: Clearcasting orbs at your feet, Maelstrom Weapon diamonds above your head that light up with the stacks, mana rising with Improved Stormstrike, a Flurry swoosh, an Elemental Devastation glint, and a glow while Lightning Mastery, Rage of the Farseer or Nature's Swiftness is up. Each only with its talent.
- **Cooldowns ready**: Stormstrike, Nature's Swiftness, Lightning Mastery, Rage of the Farseer, Mana Tide Totem and Reincarnation pop up big in the middle when they're back, each with its switch. Stormstrike can show only when a dodge or parry resets it.
- **Your shocks on your enemies**: Flame Shock, Frost Shock and Stormstrike beside each enemy's nameplate, with their seconds.
- **Interrupt now**: Earth Shock's icon beside your target when it casts and Earth Shock is ready and in reach.
- **Protection potions**: a bar with what your potion (or any shield cast on you) still absorbs, in its colour.
- **Swing timer**, **five-second rule bar (MP5)**, **range to your target** (melee, shocks, Lightning Bolt), **aggro warning** in groups, and the **talent reset price** at your trainer.
