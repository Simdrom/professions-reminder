# Professions Reminder

**[English](#english) · [Español](#español)**

---

## English

An addon for **WoW Forever** (Classic 1.60 client, `## Interface: 16001`) that detects your professions and tracks **long profession cooldowns** across all your characters: Mooncloth (Tailoring), Transmutes (Alchemy), Salt Shaker (Leatherworking), and any recipe with a long cooldown it finds when you open a profession window.

### Features

- **Professions:** read from the skills sheet in any client language (they're matched against the localized name of each profession's spell).
- **Cooldowns:** read from three sources, from most to least reliable:
  1. the profession window (`C_TradeSkillUI.GetRecipeCooldown` on the modern professions UI, `GetTradeSkillCooldown` on the classic one), which also **discovers** recipes with a cooldown over 1 hour that aren't listed in `Data.lua`;
  2. the item cooldown (Salt Shaker);
  3. `GetSpellCooldown` on the recipe spell. If the client doesn't return it, the known duration is counted from the moment you cast the recipe.
- **Alts:** everything is saved account-wide (`ProfessionsReminderDB`) as absolute timestamps, so you can see what's left on every alt without logging in.
- **Shared cooldowns:** all transmutes share one cooldown and show up as a single row.
- **Notifications:** when a cooldown on **any** character becomes ready, a toast pops up with a sound and a chat message. On login you get one summary of everything that's already available. Toasts stack (up to 3 at once, the rest are queued). Hovering pauses a toast, clicking opens the window, and dragging moves it.
- **Main window** (`/pr` or the minimap button):
  - one block per character, in class color, with professions and skill levels (the logged-in character comes first);
  - one row per cooldown with a progress bar and the time left;
  - ready cooldowns are highlighted in green with a glow;
  - an "All / Ready only" filter;
  - movable and resizable, closes with Escape;
  - quick toggles in the footer.
- **Minimap button:** the addon's own icon, with a green counter showing how many cooldowns are ready. Left-click toggles the window, right-click opens the options, and you can drag it around the minimap. Its tooltip summarizes every character.
- **Options panel:** under **Options → AddOns → Professions Reminder**.

### Cooldowns tracked out of the box

| Profession | Cooldown | Fallback duration |
|---|---|---|
| Tailoring | Mooncloth | 4 days |
| Alchemy | Transmutes (Arcanite, Iron to Gold, Mithril to Truesilver, elementals…) | 2 days |
| Leatherworking | Salt Shaker (item) | 3 days |

The fallback durations are only used to draw the bar until the real duration has been read from the game. Any other recipe with a cooldown over 1 hour is learned automatically from the profession window.

### Installation

1. Clone this repository.
2. Create the local link script (it's git-ignored, see below) or copy the folder to `Interface\AddOns\ProfessionsReminder`.
3. In game, run `/reload`.

#### Developing with a link instead of copying

`link-addon.ps1` is a local script (excluded via `.gitignore`) that creates a junction from the game's `AddOns` folder to this repository, so the game loads the files straight from here:

```powershell
$addons = "C:\Juegos\World of Warcraft\_forever_\Interface\AddOns\ProfessionsReminder"
$repo   = $PSScriptRoot
if (Test-Path $addons) {
    if ((Get-Item $addons).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        cmd /c rmdir "$addons"
    } else {
        Remove-Item $addons -Recurse -Force
    }
}
New-Item -ItemType Junction -Path $addons -Target $repo
```

Change the path to match your install. If `AddOns\ProfessionsReminder` is a regular folder, the script **deletes it** before creating the link. The folder must be named `ProfessionsReminder`, because the icon path depends on it.

### First time on each character

Log in with the character and **open each profession window once**. That confirms which recipes it knows and their exact cooldowns. You won't need to do it again after that.

### Slash commands

| Command | Action |
|---|---|
| `/pr` | Toggle the window |
| `/pr config` | Open the options panel |
| `/pr lista` | Print every character's cooldowns to chat |
| `/pr notif` · `sonido` · `chat` · `resumen` | Toggle on-screen alerts · sound · chat messages · login summary |
| `/pr minimapa` | Show / hide the minimap button |
| `/pr borrar Name-Realm` | Forget a character (or Shift + right-click its header in the window) |
| `/pr test` | Show a test toast |
| `/pr debug` | Check which APIs the client provides |

`/profrem` works as an alias of `/pr`.

### Options

**Options → AddOns → Professions Reminder** (or `/pr config`, or right-click the minimap button):

- Show the minimap icon
- On-screen alerts
- Sound with alerts
- Chat message
- Summary on login

Plus buttons to open the window and to show a test alert.

### Files

| File | Purpose |
|---|---|
| `ProfessionsReminder.toc` | Metadata, SavedVariables and load order |
| `Data.lua` | Professions, tracked cooldowns, fallback durations, icon path |
| `Core.lua` | Database, scanning, cooldown reading, ready checks, slash commands, events |
| `Notify.lua` | Toasts, sound and chat messages |
| `UI.lua` | Main window |
| `Minimap.lua` | Minimap button (no libraries) |
| `Config.lua` | Options panel |
| `Media/Icon.tga`, `Media/IconSmall.tga` | Addon icon: 64×64 (window, options) and 32×32 (minimap, addon list) |
| `tools/make_icon.py` | Generates both icons: `python tools/make_icon.py` (`--preview` also writes enlarged PNGs) |

### Performance

- No libraries.
- A cheap 10-second check that only compares saved numbers.
- The window refreshes once per second, and only while it's open.
- Scans are throttled and only run on relevant events (cooldown updates, profession window, casts).

### To verify in the client

- Whether `GetSpellCooldown` returns recipe cooldowns on this build. Use one and run `/pr debug` to find out. The addon works without it thanks to the profession window.

---

## Español

Addon para **WoW Forever** (cliente Classic 1.60, `## Interface: 16001`) que detecta tus profesiones y sigue los **cooldowns largos de profesión** de todos tus personajes: Tela lunar (sastrería), transmutaciones (alquimia), Salero (peletería) y cualquier receta con reutilización larga que encuentre al abrir la ventana de una profesión.

### Funciones

- **Profesiones:** se leen de la hoja de habilidades, en cualquier idioma del cliente (se comparan con el nombre localizado del hechizo de cada profesión).
- **Cooldowns:** se leen de tres fuentes, de más a menos fiable:
  1. la ventana de la profesión (`C_TradeSkillUI.GetRecipeCooldown` con la interfaz de profesiones moderna, `GetTradeSkillCooldown` con la clásica), que además **descubre** recetas con más de 1 h de cooldown que no estén en `Data.lua`;
  2. el cooldown del objeto (Salero);
  3. `GetSpellCooldown` del hechizo de la receta. Si el cliente no lo devuelve, la duración conocida se cuenta desde el momento en que lanzas la receta.
- **Alters:** todo se guarda para toda la cuenta (`ProfessionsReminderDB`) en tiempo absoluto, así que ves cuánto le queda a cada alter sin conectarlo.
- **Cooldowns compartidos:** todas las transmutaciones comparten cooldown y salen en una sola fila.
- **Avisos:** cuando un cooldown de **cualquier** personaje queda listo, sale una alerta con sonido y mensaje en el chat. Al entrar al juego, un único resumen con todo lo que ya está disponible. Las alertas se apilan (hasta 3 a la vez; el resto espera en cola). Con el ratón encima se quedan quietas, con un clic se abre la ventana y se pueden arrastrar para moverlas.
- **Ventana principal** (`/pr` o el botón del minimapa):
  - un bloque por personaje, con su color de clase, sus profesiones y su nivel (el personaje conectado va primero);
  - una fila por cooldown con barra de progreso y tiempo restante;
  - los cooldowns listos se resaltan en verde con brillo;
  - filtro "Todos / Solo listos";
  - se puede mover y redimensionar, y se cierra con Escape;
  - opciones rápidas en el pie.
- **Botón del minimapa:** con el icono propio del addon y un contador verde de cooldowns listos. Clic izquierdo abre o cierra la ventana, clic derecho abre las opciones y se puede arrastrar alrededor del minimapa. Su tooltip resume todos los personajes.
- **Panel de opciones:** en **Opciones → AddOns → Professions Reminder**.

### Cooldowns incluidos de serie

| Profesión | Cooldown | Duración de respaldo |
|---|---|---|
| Sastrería | Tela lunar | 4 días |
| Alquimia | Transmutaciones (Arcanita, hierro a oro, mitril a veraplata, elementales…) | 2 días |
| Peletería | Salero (objeto) | 3 días |

Las duraciones de respaldo solo se usan para dibujar la barra hasta leer la real del juego. Cualquier otra receta con más de 1 h de cooldown se aprende sola al abrir la ventana de la profesión.

### Instalación

1. Clona este repositorio.
2. Crea el script de enlace local (Git lo ignora, ver abajo) o copia la carpeta a `Interface\AddOns\ProfessionsReminder`.
3. En el juego, haz `/reload`.

#### Desarrollar con un enlace en lugar de copiar

`link-addon.ps1` es un script local (excluido en `.gitignore`) que crea un enlace (junction) desde la carpeta `AddOns` del juego a este repositorio, así el juego carga los archivos directamente desde aquí:

```powershell
$addons = "C:\Juegos\World of Warcraft\_forever_\Interface\AddOns\ProfessionsReminder"
$repo   = $PSScriptRoot
if (Test-Path $addons) {
    if ((Get-Item $addons).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        cmd /c rmdir "$addons"
    } else {
        Remove-Item $addons -Recurse -Force
    }
}
New-Item -ItemType Junction -Path $addons -Target $repo
```

Ajusta la ruta a tu instalación. Si `AddOns\ProfessionsReminder` es una carpeta normal, el script **la borra** antes de crear el enlace. La carpeta tiene que llamarse `ProfessionsReminder`, porque la ruta del icono depende de ese nombre.

### Primera vez con cada personaje

Conecta el personaje y **abre una vez la ventana de cada profesión**. Así se confirma qué recetas conoce y su cooldown exacto. Después ya no hace falta.

### Comandos

| Comando | Acción |
|---|---|
| `/pr` | Abrir / cerrar la ventana |
| `/pr config` | Abrir el panel de opciones |
| `/pr lista` | Cooldowns de todos los personajes en el chat |
| `/pr notif` · `sonido` · `chat` · `resumen` | Activar / desactivar las alertas en pantalla · el sonido · los mensajes en el chat · el resumen al entrar |
| `/pr minimapa` | Mostrar / ocultar el botón del minimapa |
| `/pr borrar Nombre-Reino` | Olvidar un personaje (o Mayús + clic derecho en su cabecera de la ventana) |
| `/pr test` | Alerta de prueba |
| `/pr debug` | Comprobar qué API ofrece el cliente |

`/profrem` funciona igual que `/pr`.

### Opciones

**Opciones → AddOns → Professions Reminder** (o `/pr config`, o clic derecho en el botón del minimapa):

- Mostrar el icono en el minimapa
- Avisos en pantalla
- Sonido con los avisos
- Mensaje en el chat
- Resumen al entrar al juego

Además hay botones para abrir la ventana y para mostrar una alerta de prueba.

### Archivos

| Archivo | Función |
|---|---|
| `ProfessionsReminder.toc` | Metadatos, SavedVariables y orden de carga |
| `Data.lua` | Profesiones, cooldowns rastreados, duraciones de respaldo, ruta del icono |
| `Core.lua` | Base de datos, escaneo, lectura de cooldowns, comprobación de listos, comandos, eventos |
| `Notify.lua` | Alertas, sonido y mensajes en el chat |
| `UI.lua` | Ventana principal |
| `Minimap.lua` | Botón del minimapa (sin librerías) |
| `Config.lua` | Panel de opciones |
| `Media/Icon.tga`, `Media/IconSmall.tga` | Icono del addon: 64×64 (ventana, opciones) y 32×32 (minimapa, lista de addons) |
| `tools/make_icon.py` | Genera los dos iconos: `python tools/make_icon.py` (`--preview` además crea PNG ampliados) |

### Rendimiento

- Sin librerías.
- Una comprobación barata cada 10 segundos que solo compara números guardados.
- La ventana se refresca una vez por segundo, y solo mientras está abierta.
- Los escaneos se agrupan y solo se lanzan con eventos relevantes (cooldowns, ventana de profesión, lanzamientos).

### Pendiente de verificar en el cliente

- Si `GetSpellCooldown` devuelve los cooldowns de recetas en esta build. Usa una y ejecuta `/pr debug` para comprobarlo. El addon funciona igual sin ello gracias a la ventana de la profesión.
