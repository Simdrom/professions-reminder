# Professions Reminder

Addon para **WoW Forever** (cliente Classic 1.60, `## Interface: 16001`) que detecta tus profesiones y sigue los **cooldowns largos** de todos tus personajes: Tela lunar (sastrería), transmutaciones (alquimia), Salero (peletería) y cualquier receta con reutilización larga que encuentre al abrir la ventana de una profesión.

## Qué hace

- **Profesiones**: las lee de la hoja de habilidades, en cualquier idioma (compara con el nombre localizado del hechizo de cada profesión).
- **Cooldowns**: los lee de tres fuentes, de más a menos fiable:
  1. la ventana de la profesión (`GetTradeSkillCooldown`), que además **descubre** recetas con cooldown > 1 h que no estén en `Data.lua`;
  2. el cooldown del objeto (Salero);
  3. `GetSpellCooldown` del hechizo de la receta, y si este cliente no lo devuelve, la duración conocida desde el momento de lanzarla.
- **Alters**: todo se guarda por cuenta (`ProfessionsReminderDB`) en tiempo absoluto, así que ves cuánto le queda a cada alter sin conectarlo.
- **Avisos**: cuando un cooldown de **cualquier** personaje queda listo sale una tostada (con sonido y mensaje en el chat). Al entrar, un resumen con todo lo disponible.
- **Ventana** (`/pr` o botón del minimapa): un bloque por personaje con color de clase, sus profesiones con nivel, y una fila por cooldown con barra de progreso y tiempo restante. Los listos se resaltan en verde con un brillo.

## Instalación

Ejecuta `link-addon.ps1` (crea un enlace desde la carpeta `AddOns` del juego a este repo; ajusta la ruta si tu instalación es otra) y haz `/reload`.

## Comandos

| Comando | Acción |
|---|---|
| `/pr` | Abrir / cerrar la ventana |
| `/pr lista` | Cooldowns de todos los personajes en el chat |
| `/pr notif` · `sonido` · `chat` · `resumen` | Activar / desactivar avisos |
| `/pr config` | Panel de opciones (también en Opciones → AddOns, o clic derecho en el botón del minimapa) |
| `/pr minimapa` | Mostrar / ocultar el botón del minimapa |
| `/pr borrar Nombre-Reino` | Olvidar un personaje (o Mayús + clic derecho en su cabecera) |
| `/pr test` | Tostada de prueba (arrástrala para moverla) |
| `/pr debug` | Comprueba qué API ofrece el cliente |

## Opciones

En **Opciones → AddOns → Professions Reminder**: mostrar u ocultar el icono del minimapa, avisos en pantalla, sonido, mensaje en el chat y resumen al entrar.

## Icono

`Media/Icon.tga` (64×64) se genera con `python tools/make_icon.py Media/Icon.tga`. Se usa en el botón del minimapa, la ventana, el panel de opciones y la lista de addons.

## Primera vez con cada personaje

Conecta el personaje y **abre una vez la ventana de cada profesión**. Eso confirma qué recetas conoce y su cooldown exacto. Después ya no hace falta.

## Pendiente de verificar en el cliente

- Si `GetSpellCooldown` devuelve los cooldowns de recetas en esta build (`/pr debug` lo indica tras usar una). El addon funciona igual sin ello gracias a la ventana de la profesión.
- Las duraciones de respaldo de `Data.lua` (Tela lunar 4 d, transmutación 2 d, Salero 3 d) solo se usan hasta leer la real del juego.
