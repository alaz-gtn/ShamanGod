# ShamanGod

Addon de mejoras para chamanes en WoW Forever, hermano de HunterGod y MageGod, con la misma ventana de opciones en azul de chamán (#0070DD). La 1.0.0 hace esto:

- **Tótems con su tiempo**: tierra, fuego, agua y aire, uno al lado de otro bajo tu personaje, cada uno con su icono, el barrido y los segundos que le quedan (los últimos 5 en rojo), y una raya fina del color de su elemento. Si uno se acaba o lo matan, se queda un momento por si pones otro en su sitio y luego se pone gris y rojo y se desvanece en 1,2 s. Retirada totémica, morir y las pantallas de carga no lo ponen en rojo. En combate Forever esconde a los addons el tiempo de los tótems, pero sigue diciendo qué tótem hay en cada hueco (lo averiguó ForeverAuras) y da un objeto de duración que cuenta el propio juego: de él salen el barrido (`SetCooldownFromDurationObject`) y los segundos (`EvaluateRemainingDuration` con una curva que redondea hacia arriba y `SetFormattedText`). Si el juego llegara a esconder hasta si hay tótem, se da por puesto el que lanzas (por su nombre o por el hueco donde el juego lo puso antes). `/shamangod totems` dice lo que da el juego de cada hueco y enciende un registro de cada cambio en el chat.
- **Escudo y arma**: un icono encima de ti, como la fila de avisos de HunterGod (40 px, borde negro de un píxel), gris mientras te falta el Escudo de relámpagos (o el de agua) o el encantamiento del arma, y en color con su tiempo en sus últimos minutos. Con un clic se lanza, fuera de combate. Por defecto, el último que lanzaste; si aún no lanzaste ninguno, el mejor que sabes (Viento furioso, Lengua de fuego, Muerdepiedras). En Forever los encantamientos de arma duran una hora. El número de encantamiento de cada uno lo aprende al lanzarlo; uno que no vio lanzar (una piedra de afilar, por ejemplo) no se toca. No sale montado, en Lobo fantasmal ni muerto, ni en combate salvo que lo pidas.
- **Rastreo de recolección**: con Herboristería o Minería, un icono más en la fila si no llevas Buscar hierbas ni Buscar minerales en el mundo abierto (no en mazmorras, bandas, campos de batalla ni en vuelo, ni en combate). Pone el último que llevaste. Es `Gathering.lua`, el mismo archivo en toda la familia.
- **Componentes bajos**: Ankh (Reencarnación), escamas de pez brillantes (Respiración acuática) y aceite de pescado (Caminar sobre el agua), solo de los hechizos que sabes. Salen en la fila de avisos con el icono del objeto y cuántos quedan (gris si ninguno), fuera de combate y sin clic; el tooltip dice para qué son. Con el talento de legado Reagent Economy no avisa de los que vende un vendedor, y un vendedor que tenga uno que te falta lo dice en el chat. Es `Reagents.lua`, el mismo archivo en toda la familia.
- **Equipo y bolsas** (`Repair.lua`, común): en la fila, fuera de combate, un yunque con el % de tu pieza más gastada si baja del 25 % y una bolsa con los huecos libres si quedan 2 o menos (los dos se cambian en las opciones). Un vendedor que repara dice en el chat cómo está tu equipo.
- **Bufos de grupo** (`GroupBuffs.lua`, común): el chamán no tiene bufos de grupo en Forever, así que no sale; está conectado con su opción como en el resto de la familia (con clic sobre el primero al alcance al que le falte).
- **Procs**, pequeños y tenues como los de HunterGod 1.5.1 (40 %, 60 % al saltar y 20 % mientras duran). Cada uno solo se vigila si tienes su talento (`ns.HasTalent`: el hechizo, o su nombre en los árboles con rango):
  - **Clearcasting** (Elemental Focus, Elemental): tres orbes de luz girando en un anillo a tus pies. Al saltar, el anillo baja sobre ti con un destello.
  - **Maelstrom Weapon** (Mejora): cinco rombos encima de tu cabeza que se encienden con las cargas, y a las cinco un brillo que respira detrás. El juego llena los rombos él mismo con `SetApplicationBar` del botón del contenedor de auras (una barra de 0 a 5 y otra de 4 a 5 para el brillo, como hace ForeverAuras). Si no la acepta, enseña el número de cargas.
  - **Improved Stormstrike** (Mejora, bufo 1238931): maná que sube a tus dos lados, el viento de HunterGod.
  - **Flurry** (Mejora, bufo 16257): un tajo en media luna detrás de ti, el más tenue y sin número, porque sale a menudo.
  - **Elemental Devastation** (Elemental, bufo 30165): un destello sobre tu hombro.
  - **Lightning Mastery**, **Rage of the Farseer** y **Nature's Swiftness** (los cooldowns de las tres ramas): un brillo suave detrás de ti, cada uno de su color.
  - No se pueden dibujar porque no dejan bufo en ti: Lightning Overload, Viento furioso, el Golpe de tormenta sobre el objetivo y Ancestral Healing.
- **Cooldowns que vuelven** (`Pulse.lua`, el de Traslación de MageGod, ampliado a una lista): Golpe de tormenta, Nature's Swiftness, Lightning Mastery, Rage of the Farseer, Tótem de marea de maná y Reencarnación, cada uno con su opción y solo si lo sabes. Su icono en grande en el centro cada vez que vuelve; si vuelven dos a la vez, uno detrás de otro. Nunca por el cooldown global. Golpe de tormenta puede salir solo cuando vuelve antes de 7 s (al esquivar o parar con Improved Stormstrike).
- **Tus choques en tus enemigos** (`Debuffs.lua`): Choque de llamas, Choque de escarcha y Golpe de tormenta, iconos pequeños con el marquito negro a la izquierda de la placa de cada enemigo, con los segundos que les quedan. Los dibuja el juego con un `AuraContainer` por placa y efecto ("HARMFUL|PLAYER": solo los tuyos), como el contador de Trampa congelante de HunterGod. Hacen falta las placas de enemigos.
- **Interrupción lista** (`Interrupt.lua`): si tu objetivo lanza algo y Choque de tierra está listo y al alcance, su icono a la derecha de la placa con "¡Córtalo!". En combate `UnitCastingInfo` da secretos, pero el número de la barra de lanzamiento nunca lo es; si no se sabe si se puede cortar, el juego enseña o esconde el aviso con `SetAlphaFromBoolean`. El chamán no tiene posturas: el aviso de postura equivocada no aplica.
- **Pociones de protección** (`Absorb.lua`, la barra de MageGod): lo que absorbe todavía la poción, del color de su escuela, el Palabra de poder: escudo de un sacerdote y cualquier otro escudo de la familia que te caiga (la tabla de MageGod y WarlockGod). El chamán no tiene escudo de absorción en Forever.
- **Barra de golpe**: la de HunterGod, solo cuerpo a cuerpo (en Forever el chamán no lleva dos armas; la de la mano izquierda queda por si acaso). Esconde las del juego mientras está activa.
- **Regla de los 5 segundos**: la barra MP5 de MageGod.
- **Distancia al objetivo**: rojo a melee (5 yd), amarillo al alcance de los choques (lo dice Choque de tierra; antes de aprenderlo, el paso de 20 yd), verde a tiro de Descarga de relámpagos y azul brillante en sus últimas 5 yardas (30, o 36 con Elemental Reach).
- **Aviso de agro** en grupo y **precio de reiniciar talentos** en el instructor (`Respec.lua`, el mismo archivo que HunterGod y MageGod, con la clase y el color por el nombre del addon).

## Carpetas

- `ShamanGod/`: el addon tal como se instala en `_forever_\Interface\AddOns`. En este PC esa carpeta es una unión (junction) a esta, así que los cambios llegan al juego sin copiar nada: con `/reload` basta, salvo los archivos nuevos, que piden reiniciar el juego.
- `tools/`: `test_addon.py` (pruebas con lupa), `make_procs.py` (las texturas de los procs; necesita pillow), `build_zip.py` (el zip) y `publish.py` (la subida a CurseForge). El logo y el icono los dibuja `ClassGods\make_logos.py`.
- `curseforge/`: el logo, la descripción de la página y las notas de cada versión.
- `release/`: los zips, que no van al repositorio.

## Probar

`python -I tools/test_addon.py ShamanGod enUS` y lo mismo con `esES`.

## Sacar una versión nueva

1. Cambia `## Version:` en `ShamanGod/ShamanGod.toc` y añade su entrada en `curseforge/changelog.md`. El TOC lleva `## X-Curse-Project-ID: 1832590`, el proyecto de CurseForge.
2. Pasa las pruebas en los dos idiomas.
3. Haz commit, crea la etiqueta `v<versión>` y súbela (`git push origin main v<versión>`). GitHub Actions (`.github/workflows/release.yml`) prueba el addon y lo sube a CurseForge con su nota de cambios (`tools/publish.py`, con la clave de CurseForge en el secreto `CF_API_KEY` del repositorio). Para ver el zip sin subirlo: `python -I tools/build_zip.py` o `python -I tools/publish.py --dry-run`.

La descripción de la página de CurseForge (`curseforge/description.md`) no la sube `publish.py`: se pega a mano.

## Falta comprobar en el juego

- Que en combate el juego dé el nombre del tótem y el objeto de duración, y que el barrido y los segundos salgan con él.
- Que `SetApplicationBar` llene los rombos de Maelstrom Weapon y que el brillo salga solo con cinco.
- Que `IsPlayerSpell` (o `GetTalentInfo`) reconozca los talentos pasivos, porque sin eso los procs no se vigilan.
- Los IDs de los bufos nuevos: 1238931, 16257 y 30165.
- Que el filtro "HARMFUL|PLAYER" funcione en el contenedor y que los iconos se coloquen junto a las placas en combate.
- Que `SetAlphaFromBoolean` use la escala 0-255 (se le pasa 0 y 255, que valen también si fuera 0-1) y que `castBarID` llegue con el objetivo lanzando.
- Que el número del encantamiento de arma se lea con `GetWeaponEnchantInfo` fuera de combate.
- Los IDs de los bufos: Clearcasting 16246 y Maelstrom Weapon 408505 (409946 es el pasivo). Fuera de combate aprende otro con el mismo nombre.
