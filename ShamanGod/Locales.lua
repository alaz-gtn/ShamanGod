local _, ns = ...

-- English first; the Spanish client overwrites what it has
local L = {
	PREFIX = "|cff0070ddShamanGod:|r ",
	SUBTITLE = "Quality of life for shamans",
	YARDS = "yd",
	METERS = "m",
	NOT_IN_COMBAT = "not in combat: try again when the fight is over.",
	UNLOCKED = "displays unlocked: drag them where you want them. /shamangod lock when you're done.",
	LOCKED = "displays locked.",
	OTHER_CLASS = "this character isn't a shaman: ShamanGod shows nothing on it.",

	-- Reminders
	REMINDERS = "Reminders",
	CLICK_CAST = "Click: cast %s",
	TIME_LEFT = "%s left",
	BUFFS_REPORT = "shield: %s; weapon: %s.",
	BUFFS_SEEN = "buffs on you: %s",
	BUFFS_HIDDEN = "the game hides your buffs in combat: try again out of it.",
	BUFF_LEFT = "%s, %s left",
	BUFF_ON = "%s, no end",
	BUFF_NONE = "none",
	BUFF_UNKNOWN = "not seen yet",
	IMBUE_OTHER = "an imbue",
	NO_WEAPON = "no weapon in your main hand",
	GATHER_OFF = "Not on out here: herbs and veins don't show on your minimap",

	-- Totems
	TOTEMS_NAME = "Totems",
	ELEMENTS = { fire = "Fire", earth = "Earth", water = "Water", air = "Air" },
	TOTEMS_REPORT = "%s: have=%s name=%s start=%s duration=%s",
	TOTEMS_LOG_ON = "each totem change will show in the chat; /shamangod totems again to stop.",
	TOTEMS_LOG_OFF = "totem log off.",

	-- Mana, potions and swings
	ABSORB_NAME = "Protection potion",
	PULSE_NAME = "Cooldown ready",
	INTERRUPT_NAME = "Interrupt",
	INTERRUPT = "Interrupt!",
	MANA_NAME = "Mana regen",
	MANA_LABEL = "MP5",
	SWING_NAME = "Swing timer",

	-- Procs
	PROCS_NAME = "Procs",
	PROCS_WATCHING = "%s: watching spells %s.",
	PROCS_NOT_READY = "%s isn't set up yet: the addon builds it out of combat.",
	PROCS_REFUSED = "the game didn't take the animations for %s, so it won't show.",
	PROCS_NO_STACKS = "the game didn't take the diamonds for %s: it shows the stacks as a number.",
	PROCS_NO_TALENT = "%s: not in your talents, so not watched.",

	-- Range
	RANGE = {
		melee = "Melee",
		shock = "Shock range",
		ranged = "In range",
		far = "Max range",
		out = "Out of range",
	},
	RANGE_NO_TARGET = "no target.",
	RANGE_REPORT = "%s at %d-%d yd; %s reaches %d yd and says %s.",
	RANGE_STEPS = "range checks: ",
	RANGE_LOADING = "(some range items not loaded yet)",
	RANGE_YES = "yes",
	RANGE_NO = "no",
	UNITS_SET = "range in %s.",
	THREAT = "AGGRO %d%%",
	THREAT_PULLED = "YOU HAVE AGGRO!",
	THREAT_NAME = "Aggro",

	-- Talent reset price, under the class trainer's window
	SEC_RESPEC = "Class trainer",
	OPT_RESPEC = "When the talent reset price drops, under your trainer's window",
	RESPEC_HINT = "Blizzard doesn't publish it: players report a step up with each reset (1, 5, 10, then 5 g more up to 50 g) and a step down for each week since the last one. The price the trainer asks is the real one.",
	RESPEC_TITLE = "Talent reset",
	RESPEC_CLASS = "Class talents",
	RESPEC_LEGACY = "Legacy talents",
	RESPEC_LAST = "Last one %s ago, for %s",
	RESPEC_NOW = "Now: %s",
	RESPEC_NOW_ABOUT = "Now: about %s",
	RESPEC_DROPS = "Drops to %s %s (in %s)",
	RESPEC_LOWEST = "It's at its lowest",
	RESPEC_ASKED = "The trainer asked %s, %s ago",
	RESPEC_UNKNOWN = "%s doesn't know when you last reset yet: it writes it down the next time you pay for one.",
	RESPEC_TODAY = "today at %s",
	RESPEC_TOMORROW = "tomorrow at %s",
	RESPEC_ON = "on %s at %s",
	RESPEC_WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" },
	RESPEC_MINUTES = "%d min",
	RESPEC_HOURS = "%d h",
	RESPEC_DAYS = "%d days",

	-- Options
	TAB_BUFFS = "Reminders",
	TAB_TOTEMS = "Totems",
	TAB_PROCS = "Procs",
	TAB_SWING = "Swings",
	TAB_RANGE = "Range",
	TAB_THREAT = "Aggro",
	SEC_BUFFS = "Shield and weapon",
	OPT_BUFFS_ON = "Remind me of my shield and my weapon's imbue",
	OPT_SHIELD = "Shield",
	OPT_SHIELD_CHOICE = "Which shield",
	OPT_WEAPON = "Weapon imbue",
	OPT_WEAPON_CHOICE = "Which imbue",
	CHOICE_AUTO = "The last one you cast",
	OPT_WARN_TIME = "Warn before it ends (minutes)",
	OPT_IN_COMBAT = "Also in combat",
	OPT_CLICK = "Click a reminder to cast it (out of combat)",
	SEC_REAGENTS = "Reagents",
	OPT_REAGENTS = "Remind me when my reagents run low (Ankh, Shiny Fish Scales, Fish Oil), unless I have %s",
	REAGENTS_HINT = "Only for the spells you know: Reincarnation, Water Breathing and Water Walking. Grey with none left. A vendor that sells one you're low on says so in the chat.",
	SEC_REPAIR = "Gear and bags",
	OPT_REPAIR = "Remind me when my gear wears out or my bags fill up",
	OPT_REPAIR_LOW = "Gear under (%)",
	OPT_REPAIR_BAGS = "Free bag slots, or fewer",
	REPAIR_HINT = "In the row, out of combat: the anvil with your worst piece's %, the bag with your free slots (quivers and soul bags don't count). A merchant who repairs says in the chat how worn your gear is.",
	SEC_GROUP_BUFFS = "Group buffs",
	OPT_GROUP_BUFFS = "Remind me of my class's buffs someone in my group lacks",
	GROUP_BUFFS_HINT = "The shaman has no group buff in Forever (your totems are on their own tab), so this won't show here; it's the same switch as in the rest of the family.",
	SEC_GATHER = "Gathering tracking",
	OPT_GATHER = "Herbalism or Mining: remind me to turn on %s or %s out in the world",
	BUFFS_HINT = "Grey above you while it's missing, in colour with its time when it's about to end. Forever's imbues last an hour. In combat the game hides your buffs, so a shield that runs out of charges in a fight shows once it's over.",
	SEC_MANA = "Mana regeneration",
	OPT_MANA = "A bar for the five-second rule: when your mana comes back",
	OPT_ONLY_COMBAT = "Only in combat",
	OPT_WIDTH = "Width",
	OPT_HEIGHT = "Height",
	OPT_MANA_TEXT = "Show the seconds left, and what each tick gives",
	OPT_MANA_TICKS = "Then fill it up to each tick (every 2 seconds)",
	OPT_MANA_LABEL = "MP5 beside it: grey while waiting, green while it comes back",
	OPT_MANA_WAIT_COLOR = "Its colour while you wait",
	OPT_MANA_REGEN_COLOR = "Its colour while your mana comes back",
	MANA_HINT = "A spell that costs mana stops your Spirit regen for 5 seconds, and each one starts them again. Grey: waiting. Blue: your mana is coming back.",
	SEC_ABSORB = "Protection potions",
	OPT_ABSORB = "A bar with what your protection potion still absorbs",
	OPT_ABSORB_TEXT = "Show how much it still absorbs",
	OPT_ABSORB_TIME = "Show the time it has left",
	OPT_ABSORB_ICON = "The potion's icon beside it",
	ABSORB_HINT = "Fire, frost, nature, shadow, arcane and holy, each in its school's colour, for their two minutes. A priest's Power Word: Shield shows too, out of combat. Forever hides how much they absorb in combat, but the game fills the bar in itself. It only gives the total of every shield on you: with two at once the bar shows both. Move it with the Move displays button.",
	SEC_PULSE = "Cooldowns ready",
	OPT_PULSE = "Their icon big in the middle each time one is ready again",
	OPT_PULSE_EARLY = "Stormstrike only when it comes back early (a dodge or a parry, Improved Stormstrike)",
	OPT_PULSE_SIZE = "Size",
	OPT_PULSE_ALPHA = "Strength (%)",
	OPT_PULSE_COLOR = "Colour of the shine behind it",
	OPT_PULSE_TEST = "See how it looks",
	PULSE_HINT = "It pops up and fades in under a second; two at once go one after the other. Only the spells you know. Stormstrike's cooldown is 8 seconds, so in a fight it comes often: with the option above, only when it comes back before 7. In combat Forever hides how long a cooldown has left, but not whether it's running, so it works in fights too, and never for the global cooldown. You can drag it with the Move displays button.",
	TAB_TARGET = "Target",
	SEC_DEBUFFS = "Your shocks on your enemies",
	OPT_DEBUFFS = "Their icon and seconds beside each enemy's nameplate",
	OPT_DEBUFFS_TIME = "The seconds on them",
	DEBUFFS_HINT = "Only yours, and only of the spells you know: on every enemy with a nameplate, so the Flame Shocks you spread show on each. Forever hides auras from addons in combat, so the game draws them itself. Needs enemy nameplates on.",
	SEC_INTERRUPT = "Interrupt",
	OPT_INTERRUPT = "When my target casts and %s can stop it, its icon beside the target",
	INTERRUPT_HINT = "Only when it's ready and in reach. In combat Forever hides what your target casts, but not that it's casting; whether the cast can be stopped may be hidden too, and then the game itself shows or hides the warning. Without a nameplate it shows where you put it with Move displays.",
	SEC_TOTEMS = "Your totems",
	OPT_TOTEMS = "Show my totems with the time they have left",
	OPT_TOTEMS_TIME = "The seconds under each one",
	OPT_TOTEMS_FADE = "One that ends or is killed turns red and fades out",
	OPT_SIZE = "Size",
	TOTEMS_HINT = "Earth, fire, water and air, side by side under your character. In combat Forever hides a totem's time from addons, but the game counts it down itself on the icon. Totemic Recall, dying and loading screens don't turn them red. /shamangod totems says what the game hands over.",
	SEC_PROCS = "Around you",
	OPT_PROCS_SIZE = "Size (%)",
	OPT_PROCS_X = "Left or right",
	OPT_PROCS_Y = "Down or up",
	OPT_PROCS_ALPHA = "Strength as it procs (%)",
	OPT_PROCS_CALM = "Strength afterwards, while it lasts (%)",
	OPT_PROCS_TIMER = "The seconds it has left",
	OPT_PROCS_TIMER_SIZE = "Size of the number",
	OPT_PROC_CLEARCASTING = "Orbs at your feet while %s is up",
	OPT_PROC_MAELSTROM = "Diamonds above you for the stacks of %s",
	OPT_PROC_STORMSTRIKE = "Mana rising at your sides while %s is up",
	OPT_PROC_FLURRY = "A swoosh behind you on %s",
	OPT_PROC_DEVASTATION = "A glint over your shoulder while %s is up",
	OPT_PROC_COOLDOWN = "A glow behind you while %s is up",
	OPT_PROC_COLOR = "Colour",
	OPT_PROC_TEST = "See how it looks",
	TRY = "Try it",
	CLEARCASTING_HINT = "Elemental Focus: your next damage spell costs no mana. The ring comes down onto you with a flash, then its three orbs turn slowly while it lasts.",
	MAELSTROM_HINT = "Each stack takes 20% off your next Lightning Bolt's cast time and mana, up to five. One diamond lights up per stack; at five a glow breathes behind them.",
	STORMSTRIKE_HINT = "Enhancement: after a Stormstrike, half your mana regen keeps going while you cast, for 15 seconds.",
	FLURRY_HINT = "Enhancement: your next three swings are faster after a melee crit. It comes often, so it's the faintest, with no number.",
	DEVASTATION_HINT = "Elemental: after a spell crit, more melee crit for 10 seconds. Useful if you also fight in melee.",
	COOLDOWN_HINT = "Lightning Mastery (Elemental), Rage of the Farseer (Enhancement) and Nature's Swiftness (Restoration): your trees' cooldowns, while they're up.",
	PROCS_HINT = "Each one only shows if your talents give it. Lightning Overload, Windfury, Stormstrike on the target and Ancestral Healing leave no buff on you, so they can't be drawn. The game itself shows them, so they work in combat too; changes made in a fight wait until it's over. You can also drag them with the Move displays button.",
	SEC_SWING = "Swing timer",
	OPT_SWING = "A bar for my next swing",
	OPT_SWING_MAIN = "Main hand",
	OPT_SWING_OFF = "Off hand",
	OPT_SWING_ICON = "The weapon's icon beside it",
	OPT_SWING_TIME = "The seconds left",
	OPT_SWING_MAIN_COLOR = "Main hand colour",
	OPT_SWING_OFF_COLOR = "Off hand colour",
	OPT_SWING_BLIZZARD = "Hide the game's own swing timers",
	OPT_SWING_TEST = "See how they look",
	SWING_HINT = "It shows while you attack and a moment after, dim at first and lighting up as the swing comes, with a flash when it goes. Grey when your target is out of reach.",
	SEC_DISTANCE = "Distance",
	OPT_RANGE_ON = "Show the range to your target",
	OPT_SHOW_STATE = "Show the state under the number",
	OPT_FAR = "Glow in the last 5 yards of Lightning Bolt's reach",
	SEC_LOOK = "Look",
	OPT_DISPLAY = "Show",
	DISPLAY = { number = "One number (32 yd)", bracket = "Between two checks (30-35 yd)" },
	OPT_UNITS = "Units",
	UNITS = { yards = "Yards", meters = "Metres" },
	OPT_FONT = "Font",
	FONTS = { fredoka = "Fredoka", changa = "Changa", game = "The game's" },
	OPT_STYLE = "Style",
	STYLE = { text = "Number", icon = "Colour square", both = "Both" },
	OPT_POSITION = "Where",
	POSITION = { plate = "On the target's nameplate", free = "Where I put it" },
	OPT_PLATE_SIDE = "Side of the nameplate",
	PLATE_SIDE = { top = "Above", bottom = "Below", left = "Left", right = "Right" },
	OPT_PLATE_GAP = "Distance from the nameplate",
	PREVIEW_HINT = "Click a state to change its colour",
	SEC_THREAT = "Aggro in groups",
	OPT_THREAT = "Warn me before I pull aggro off the tank",
	OPT_THREAT_PCT = "From (% of the tank's threat)",
	THREAT_HINT = "Solo you always have the aggro, so this only shows in a group.",
	UNLOCK = "Move displays",
	LOCK = "Lock displays",
	OPT_MINIMAP_BUTTON = "Minimap button",

	-- Minimap button
	TIP_LEFT = "Left click: options",
	TIP_RIGHT_UNLOCK = "Right click: move the displays",
	TIP_RIGHT_LOCK = "Right click: lock the displays",
	TIP_DRAG = "Drag: move this button",

	HELP = {
		"|cff0070ddShamanGod|r commands (/shamangod or /chaman):",
		"  /shamangod  - options (or click the minimap button)",
		"  /shamangod unlock | lock  - move the displays",
		"  /shamangod meters | yards  - the range in metres or yards",
		"  /shamangod range  - what each range check says about your target",
		"  /shamangod buffs  - what the addon sees of your shield and imbue",
		"  Herbalism or Mining: a reminder in the row when Find Herbs or Find Minerals isn't on out in the world",
		"  Reagents: Ankh, Shiny Fish Scales and Fish Oil in the row when they run low",
		"  Gear and bags: an anvil in the row when your gear wears out, a bag when your bags fill up",
		"  /shamangod totems  - what the game says of each totem, and a log of their changes",
		"  /shamangod procs  - try your build's procs, and see what each watches",
		"  /shamangod stormstrike | cooldowns  - try the pulse for a cooldown ready",
		"  /shamangod swing  - try the swing timer (swinglog: each swing in the chat)",
		"  /shamangod respec  - when the talent reset price drops",
		"  /shamangod button  - show or hide the minimap button",
	},
}

if GetLocale() == "esES" or GetLocale() == "esMX" then
	L.SUBTITLE = "Mejoras para chamanes"
	L.NOT_IN_COMBAT = "no en combate: vuelve a probar cuando acabe la pelea."
	L.UNLOCKED = "avisos desbloqueados: arrástralos donde quieras. /shamangod bloquear cuando acabes."
	L.LOCKED = "avisos bloqueados."
	L.OTHER_CLASS = "este personaje no es chamán: ShamanGod no enseña nada en él."

	L.REMINDERS = "Recordatorios"
	L.CLICK_CAST = "Clic: lanzar %s"
	L.TIME_LEFT = "le quedan %s"
	L.BUFFS_REPORT = "escudo: %s; arma: %s."
	L.BUFFS_SEEN = "bufos que llevas: %s"
	L.BUFFS_HIDDEN = "el juego esconde tus bufos en combate: vuelve a probar fuera de él."
	L.BUFF_LEFT = "%s, le quedan %s"
	L.BUFF_ON = "%s, sin final"
	L.BUFF_NONE = "sin poner"
	L.BUFF_UNKNOWN = "aún sin ver"
	L.IMBUE_OTHER = "un encantamiento"
	L.NO_WEAPON = "no llevas arma en la mano derecha"
	L.GATHER_OFF = "Sin poner fuera de mazmorras: las hierbas y las vetas no salen en tu minimapa"

	L.TOTEMS_NAME = "Tótems"
	L.ELEMENTS = { fire = "Fuego", earth = "Tierra", water = "Agua", air = "Aire" }
	L.TOTEMS_LOG_ON = "cada cambio de tus tótems saldrá en el chat; /shamangod totems otra vez para pararlo."
	L.TOTEMS_LOG_OFF = "registro de tótems apagado."

	L.ABSORB_NAME = "Poción de protección"
	L.PULSE_NAME = "Cooldown listo"
	L.INTERRUPT_NAME = "Interrupción"
	L.INTERRUPT = "¡Córtalo!"
	L.MANA_NAME = "Regen. de maná"
	L.SWING_NAME = "Barra de golpe"

	L.PROCS_NAME = "Procs"
	L.PROCS_WATCHING = "%s: vigilando los hechizos %s."
	L.PROCS_NOT_READY = "%s aún no está montado: el addon lo monta fuera de combate."
	L.PROCS_REFUSED = "el juego no aceptó las animaciones de %s, así que no saldrá."
	L.PROCS_NO_STACKS = "el juego no aceptó los rombos de %s: enseña las cargas con un número."
	L.PROCS_NO_TALENT = "%s: no está en tus talentos, así que no se vigila."

	L.RANGE = {
		melee = "Cuerpo a cuerpo",
		shock = "Alcance de choque",
		ranged = "A distancia",
		far = "Al límite",
		out = "Fuera de alcance",
	}
	L.RANGE_NO_TARGET = "no tienes objetivo."
	L.RANGE_REPORT = "%s a %d-%d yd; %s llega a %d yd y dice %s."
	L.RANGE_STEPS = "comprobaciones: "
	L.RANGE_LOADING = "(faltan por cargar algunos objetos de distancia)"
	L.RANGE_YES = "sí"
	L.RANGE_NO = "no"
	L.UNITS_SET = "distancia en %s."
	L.THREAT = "AGRO %d%%"
	L.THREAT_PULLED = "¡TIENES EL AGRO!"
	L.THREAT_NAME = "Agro"

	L.SEC_RESPEC = "Instructor de clase"
	L.OPT_RESPEC = "Cuándo baja el precio de reiniciar talentos, bajo la ventana del instructor"
	L.RESPEC_HINT = "Blizzard no lo publica: los jugadores cuentan que sube un escalón con cada reinicio (1, 5, 10 y luego 5 g más hasta 50 g) y baja uno por cada semana desde el último. El precio que pide el instructor es el real."
	L.RESPEC_TITLE = "Reinicio de talentos"
	L.RESPEC_CLASS = "Talentos de clase"
	L.RESPEC_LEGACY = "Talentos de legado"
	L.RESPEC_LAST = "El último, hace %s, por %s"
	L.RESPEC_NOW = "Ahora: %s"
	L.RESPEC_NOW_ABOUT = "Ahora: unos %s"
	L.RESPEC_DROPS = "Baja a %s %s (en %s)"
	L.RESPEC_LOWEST = "Ya está en lo más bajo"
	L.RESPEC_ASKED = "El instructor te pidió %s hace %s"
	L.RESPEC_UNKNOWN = "%s aún no sabe cuándo reiniciaste por última vez: lo apunta la próxima vez que pagues uno."
	L.RESPEC_TODAY = "hoy a las %s"
	L.RESPEC_TOMORROW = "mañana a las %s"
	L.RESPEC_ON = "el %s a las %s"
	L.RESPEC_WEEKDAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
	L.RESPEC_MINUTES = "%d min"
	L.RESPEC_HOURS = "%d h"
	L.RESPEC_DAYS = "%d días"

	L.TAB_BUFFS = "Recordatorios"
	L.TAB_TOTEMS = "Tótems"
	L.TAB_PROCS = "Procs"
	L.TAB_SWING = "Golpes"
	L.TAB_RANGE = "Distancia"
	L.TAB_THREAT = "Agro"
	L.SEC_BUFFS = "Escudo y arma"
	L.OPT_BUFFS_ON = "Recordarme el escudo y el encantamiento del arma"
	L.OPT_SHIELD = "Escudo"
	L.OPT_SHIELD_CHOICE = "Qué escudo"
	L.OPT_WEAPON = "Encantamiento de arma"
	L.OPT_WEAPON_CHOICE = "Qué encantamiento"
	L.CHOICE_AUTO = "El último que lanzaste"
	L.OPT_WARN_TIME = "Avisar antes de que se acabe (minutos)"
	L.OPT_IN_COMBAT = "También en combate"
	L.OPT_CLICK = "Hacer clic en un recordatorio para lanzarlo (fuera de combate)"
	L.SEC_REAGENTS = "Componentes"
	L.OPT_REAGENTS = "Avisarme cuando me queden pocos componentes (Ankh, escamas de pez brillantes, aceite de pescado), salvo si tengo %s"
	L.REAGENTS_HINT = "Solo de los hechizos que sabes: Reencarnación, Respiración acuática y Caminar sobre el agua. En gris si no te queda ninguno. Un vendedor que tenga uno que te falta lo dice en el chat."
	L.SEC_REPAIR = "Equipo y bolsas"
	L.OPT_REPAIR = "Avisarme cuando mi equipo se gaste o mis bolsas se llenen"
	L.OPT_REPAIR_LOW = "Equipo por debajo del (%)"
	L.OPT_REPAIR_BAGS = "Huecos libres en las bolsas, o menos"
	L.REPAIR_HINT = "En la fila, fuera de combate: el yunque con el % de tu pieza más gastada y la bolsa con los huecos libres (las aljabas y las bolsas de almas no cuentan). Un vendedor que repara dice en el chat cómo está tu equipo."
	L.SEC_GROUP_BUFFS = "Bufos de grupo"
	L.OPT_GROUP_BUFFS = "Avisarme de los bufos de mi clase que le faltan a alguien del grupo"
	L.GROUP_BUFFS_HINT = "El chamán no tiene bufos de grupo en Forever (tus tótems están en su pestaña), así que aquí no saldrá; es la misma opción que en el resto de la familia."
	L.SEC_GATHER = "Rastreo de recolección"
	L.OPT_GATHER = "Herboristería o Minería: recordarme poner %s o %s fuera de mazmorras"
	L.BUFFS_HINT = "Gris encima de ti mientras falta, en color y con su tiempo cuando está por acabarse. En Forever los encantamientos de arma duran una hora. En combate el juego esconde tus bufos, así que un escudo que se gasta en una pelea sale al acabarla."
	L.SEC_MANA = "Regeneración de maná"
	L.OPT_MANA = "Una barra para la regla de los 5 segundos: cuándo vuelve tu maná"
	L.OPT_ONLY_COMBAT = "Solo en combate"
	L.OPT_WIDTH = "Ancho"
	L.OPT_HEIGHT = "Alto"
	L.OPT_MANA_TEXT = "Mostrar los segundos que faltan y lo que da cada tick"
	L.OPT_MANA_TICKS = "Después, llenarla hasta cada tick (cada 2 segundos)"
	L.OPT_MANA_LABEL = "MP5 al lado: gris mientras esperas, verde mientras vuelve"
	L.OPT_MANA_WAIT_COLOR = "Su color mientras esperas"
	L.OPT_MANA_REGEN_COLOR = "Su color mientras vuelve el maná"
	L.MANA_HINT = "Un hechizo que gasta maná corta la regeneración del Espíritu 5 segundos, y cada uno los vuelve a empezar. Gris: esperando. Azul: el maná vuelve."
	L.SEC_ABSORB = "Pociones de protección"
	L.OPT_ABSORB = "Una barra con lo que absorbe todavía tu poción de protección"
	L.OPT_ABSORB_TEXT = "Mostrar cuánto absorbe todavía"
	L.OPT_ABSORB_TIME = "Mostrar el tiempo que le queda"
	L.OPT_ABSORB_ICON = "El icono de la poción al lado"
	L.ABSORB_HINT = "Fuego, escarcha, naturaleza, sombras, arcano y sagrado, cada una del color de su escuela, durante sus dos minutos. El Palabra de poder: escudo de un sacerdote también sale, fuera de combate. En combate Forever esconde cuánto absorben, pero el propio juego rellena la barra. Solo da el total de todos los escudos que llevas: con dos a la vez la barra muestra los dos. Muévela con el botón Mover avisos."
	L.SEC_PULSE = "Cooldowns que vuelven"
	L.OPT_PULSE = "Su icono en grande en el centro cada vez que vuelve uno"
	L.OPT_PULSE_EARLY = "Golpe de tormenta solo cuando vuelve antes de tiempo (al esquivar o parar, Improved Stormstrike)"
	L.OPT_PULSE_SIZE = "Tamaño"
	L.OPT_PULSE_ALPHA = "Intensidad (%)"
	L.OPT_PULSE_COLOR = "Color del destello de detrás"
	L.OPT_PULSE_TEST = "Ver cómo queda"
	L.PULSE_HINT = "Aparece de golpe y se desvanece en menos de un segundo; si vuelven dos a la vez, uno detrás de otro. Solo de los hechizos que sabes. La reutilización de Golpe de tormenta es de 8 segundos, así que en una pelea sale a menudo: con la opción de arriba, solo cuando vuelve antes de 7. En combate Forever esconde cuánto le falta a un hechizo, pero no si está en reutilización, así que también sale en las peleas, y nunca por el cooldown global. Puedes arrastrarlo con el botón Mover avisos."
	L.TAB_TARGET = "Objetivo"
	L.SEC_DEBUFFS = "Tus choques en tus enemigos"
	L.OPT_DEBUFFS = "Su icono y sus segundos junto a la placa de cada enemigo"
	L.OPT_DEBUFFS_TIME = "Los segundos encima"
	L.DEBUFFS_HINT = "Solo los tuyos, y solo de los hechizos que sabes: en cada enemigo con placa, así los Choques de llamas que repartes salen en cada uno. Forever esconde las auras a los addons en combate, así que las dibuja el propio juego. Hacen falta las placas de enemigos encendidas."
	L.SEC_INTERRUPT = "Interrupción"
	L.OPT_INTERRUPT = "Cuando mi objetivo lanza algo y %s puede cortarlo, su icono junto al objetivo"
	L.INTERRUPT_HINT = "Solo cuando está listo y al alcance. En combate Forever esconde qué lanza tu objetivo, pero no que está lanzando; si se puede cortar también puede estar escondido, y entonces el propio juego enseña o esconde el aviso. Sin placa sale donde lo pongas con Mover avisos."
	L.SEC_TOTEMS = "Tus tótems"
	L.OPT_TOTEMS = "Mostrar mis tótems con el tiempo que les queda"
	L.OPT_TOTEMS_TIME = "Los segundos debajo de cada uno"
	L.OPT_TOTEMS_FADE = "Si uno se acaba o lo matan, se pone rojo y se desvanece"
	L.OPT_SIZE = "Tamaño"
	L.TOTEMS_HINT = "Tierra, fuego, agua y aire, uno al lado de otro bajo tu personaje. En combate Forever esconde a los addons el tiempo de los tótems, pero el propio juego lo descuenta en el icono. Retirada totémica, morir y las pantallas de carga no los ponen en rojo. /shamangod totems dice lo que da el juego."
	L.SEC_PROCS = "A tu alrededor"
	L.OPT_PROCS_SIZE = "Tamaño (%)"
	L.OPT_PROCS_X = "Izquierda o derecha"
	L.OPT_PROCS_Y = "Abajo o arriba"
	L.OPT_PROCS_ALPHA = "Intensidad al saltar (%)"
	L.OPT_PROCS_CALM = "Intensidad después, mientras dura (%)"
	L.OPT_PROCS_TIMER = "Los segundos que le quedan"
	L.OPT_PROCS_TIMER_SIZE = "Tamaño del número"
	L.OPT_PROC_CLEARCASTING = "Orbes a tus pies mientras dure %s"
	L.OPT_PROC_MAELSTROM = "Rombos encima de ti con las cargas de %s"
	L.OPT_PROC_STORMSTRIKE = "Maná que sube a tus lados mientras dure %s"
	L.OPT_PROC_FLURRY = "Un tajo detrás de ti con %s"
	L.OPT_PROC_DEVASTATION = "Un destello sobre tu hombro mientras dure %s"
	L.OPT_PROC_COOLDOWN = "Un brillo detrás de ti mientras dure %s"
	L.OPT_PROC_COLOR = "Color"
	L.OPT_PROC_TEST = "Ver cómo queda"
	L.TRY = "Probar"
	L.CLEARCASTING_HINT = "Elemental Focus: tu próximo hechizo de daño no gasta maná. El anillo baja sobre ti con un destello y luego sus tres orbes giran despacio mientras dura."
	L.MAELSTROM_HINT = "Cada carga quita un 20% al tiempo de lanzamiento y al maná de tu próxima Descarga de relámpagos, hasta cinco. Se enciende un rombo por carga; con cinco, un brillo respira detrás."
	L.STORMSTRIKE_HINT = "Mejora: tras un Golpe de tormenta, la mitad de tu regeneración de maná sigue mientras lanzas, durante 15 segundos."
	L.FLURRY_HINT = "Mejora: tus tres próximos golpes van más rápidos tras un crítico cuerpo a cuerpo. Sale a menudo, así que es el más tenue y no lleva número."
	L.DEVASTATION_HINT = "Elemental: tras un crítico con hechizo, más crítico cuerpo a cuerpo durante 10 segundos. Útil si también peleas cuerpo a cuerpo."
	L.COOLDOWN_HINT = "Lightning Mastery (Elemental), Rage of the Farseer (Mejora) y Nature's Swiftness (Restauración): los cooldowns de tus ramas, mientras duran."
	L.PROCS_HINT = "Cada uno solo sale si tus talentos lo dan. Lightning Overload, Viento furioso, el Golpe de tormenta sobre el objetivo y Ancestral Healing no dejan bufo en ti, así que no se pueden dibujar. Los muestra el propio juego, así que también salen en combate; lo que cambies en una pelea se aplica al acabar. También puedes arrastrarlos con el botón Mover avisos."
	L.SEC_SWING = "Barra de golpe"
	L.OPT_SWING = "Una barra para mi próximo golpe"
	L.OPT_SWING_MAIN = "Mano derecha"
	L.OPT_SWING_OFF = "Mano izquierda"
	L.OPT_SWING_ICON = "El icono del arma al lado"
	L.OPT_SWING_TIME = "Los segundos que faltan"
	L.OPT_SWING_MAIN_COLOR = "Color de la mano derecha"
	L.OPT_SWING_OFF_COLOR = "Color de la mano izquierda"
	L.OPT_SWING_BLIZZARD = "Ocultar las barras de golpe del juego"
	L.OPT_SWING_TEST = "Ver cómo quedan"
	L.SWING_HINT = "Sale mientras atacas y un momento después: apagada al principio, se enciende al acercarse el golpe y destella al salir. Gris si tu objetivo está fuera de alcance."
	L.SEC_DISTANCE = "Distancia"
	L.OPT_RANGE_ON = "Mostrar la distancia a tu objetivo"
	L.OPT_SHOW_STATE = "Mostrar el estado debajo del número"
	L.OPT_FAR = "Brillar en las últimas 5 yardas de la Descarga de relámpagos"
	L.SEC_LOOK = "Aspecto"
	L.OPT_DISPLAY = "Mostrar"
	L.DISPLAY = { number = "Un número (32 yd)", bracket = "Entre dos comprobaciones (30-35 yd)" }
	L.OPT_UNITS = "Unidades"
	L.UNITS = { yards = "Yardas", meters = "Metros" }
	L.OPT_FONT = "Letra"
	L.FONTS = { fredoka = "Fredoka", changa = "Changa", game = "La del juego" }
	L.OPT_STYLE = "Estilo"
	L.STYLE = { text = "Número", icon = "Cuadrado de color", both = "Los dos" }
	L.OPT_POSITION = "Dónde"
	L.POSITION = { plate = "En la placa del objetivo", free = "Donde yo la ponga" }
	L.OPT_PLATE_SIDE = "Lado de la placa"
	L.PLATE_SIDE = { top = "Encima", bottom = "Debajo", left = "Izquierda", right = "Derecha" }
	L.OPT_PLATE_GAP = "Separación de la placa"
	L.PREVIEW_HINT = "Haz clic en un estado para cambiar su color"
	L.SEC_THREAT = "Agro en grupo"
	L.OPT_THREAT = "Avisarme antes de quitarle el agro al tanque"
	L.OPT_THREAT_PCT = "Desde (% de la amenaza del tanque)"
	L.THREAT_HINT = "Solo siempre tienes tú el agro, así que esto solo sale en grupo."
	L.UNLOCK = "Mover avisos"
	L.LOCK = "Bloquear avisos"
	L.OPT_MINIMAP_BUTTON = "Botón del minimapa"

	L.TIP_LEFT = "Clic izquierdo: opciones"
	L.TIP_RIGHT_UNLOCK = "Clic derecho: mover los avisos"
	L.TIP_RIGHT_LOCK = "Clic derecho: bloquear los avisos"
	L.TIP_DRAG = "Arrastrar: mover este botón"

	L.HELP = {
		"Comandos de |cff0070ddShamanGod|r (/shamangod o /chaman):",
		"  /chaman  - opciones (o clic en el botón del minimapa)",
		"  /chaman desbloquear | bloquear  - mover los avisos",
		"  /chaman metros | yardas  - la distancia en metros o en yardas",
		"  /chaman rango  - qué dice cada comprobación de distancia de tu objetivo",
		"  /chaman bufos  - lo que el addon ve de tu escudo y tu encantamiento",
		"  Herboristería o Minería: un aviso en la fila si no llevas Buscar hierbas o Buscar minerales fuera de mazmorras",
		"  Componentes: Ankh, escamas de pez y aceite de pescado en la fila cuando te quedan pocos",
		"  Equipo y bolsas: un yunque en la fila si tu equipo se gasta, una bolsa si se llenan tus bolsas",
		"  /chaman totems  - lo que dice el juego de cada tótem, y un registro de sus cambios",
		"  /chaman procs  - probar los procs de tu build y ver qué vigila cada uno",
		"  /chaman tormenta | enfriamientos  - probar el aviso de un cooldown listo",
		"  /chaman golpes  - probar la barra de golpe (swinglog: cada golpe en el chat)",
		"  /chaman talentos  - cuándo baja el precio de reiniciar talentos",
		"  /chaman boton  - mostrar u ocultar el botón del minimapa",
	}
end

ns.L = L
