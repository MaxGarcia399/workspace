# Compatibilidad: motor × sistema operativo

Qué funciona hoy, con qué motor y en qué sistema. Si algo no está aquí como "funciona",
no lo prometemos.

<!-- Fuente: capabilities.py (estados y reglas por OS) + CAPABILITIES de engines/*.py.
Tablas verificadas contra el código; tests/test_manual_compat.py recalcula cada celda desde
capabilities.py y falla si la tabla queda desactualizada (aquí o en ../en/compatibility.md). -->

## Cómo verlo en tu máquina

Las tablas de abajo son generales. Lo que vale **en tu equipo**, con lo que tienes instalado:

- **Motores:** la sección **Motores** del hub dice si cada uno está instalado y con
  sesión. Además, `workspace doctor` avisa si falta el programa del motor que usa alguno de
  tus agentes.
- **Dictado por voz:** `workspace voice --check` dice qué falta; `workspace voice --setup`
  lo instala.

El dictado es opcional: el doctor no lo revisa.

## Por motor

Vale para macOS, Linux y Windows, salvo donde se indica.

| Función | Claude Code | Codex | Antigravity | OpenCode | OpenClaw | Hermes | Kiro | GitHub Copilot | Cursor |
|---|---|---|---|---|---|---|---|---|---|
| Abrir el agente desde el hub | ✅ | ✅ (envuelto) | ✅ (envuelto) | ✅ (envuelto) | ✅ (envuelto, con gateway: varias pestañas) | ✅ (envuelto) | ✅ (envuelto) | ✅ (envuelto) | ✅ (envuelto) |
| El agente arranca con su memoria | ✅ automático | ✅ vía un `AGENTS.md` que Workspace genera en el cerebro | ✅ vía un `GEMINI.md` que Workspace genera en el cerebro | ✅ vía un `AGENTS.md` que Workspace genera en el cerebro | ✅ vía el mismo `AGENTS.md` (perfil propio de OpenClaw, sin archivos extra) y, en cada mensaje, `STATE/MEMORY.md` del cerebro | ✅ vía el mismo `AGENTS.md` (perfil propio de Hermes, identidad neutral) y, con tu primer mensaje (también al retomar una pestaña), la memoria de la pestaña al día y `STATE/MEMORY.md` del cerebro | ✅ vía el mismo `AGENTS.md` que Workspace genera en el cerebro | ✅ vía el mismo `AGENTS.md` y su propio `CLAUDE.md` (que trae `BRAIN.md`); los vuelve a leer al retomar | ✅ vía el mismo `AGENTS.md` (Cursor también lee el `CLAUDE.md` del cerebro) |
| Conectores MCP | ✅ | ✅ (configuración del propio Codex) | ✅ | ✅ (configuración del propio OpenCode) | ✅ (configuración del propio OpenClaw) | ✅ (configuración del propio Hermes) | ✅ (configuración del propio Kiro) | ✅ (configuración del propio Copilot) | ✅ (configuración del propio Cursor) |
| Avisos de sesión (*hooks*: guardar memoria al cerrar, etc.) | ✅ | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace), más tu tono en cada mensaje y la memoria de la pestaña al retomar | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace) | ✅ solo al abrir y al cerrar (los emite Workspace) |
| Retomar sesiones desde las pestañas de Workspace | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Estado en vivo del agente en el hub | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Tareas sin ventana (evals) | ✅ | ✅ evals con herramientas¹ | ❌ | ✅ evals con herramientas¹ | ✅ solo turnos sueltos¹ | ✅ solo turnos sueltos¹ | ✅ solo turnos sueltos, aún sin probar con una cuenta¹ | ✅ solo turnos sueltos¹ | ✅ solo turnos sueltos, sin probar aún con una cuenta¹ |

✅ funciona · ❌ no disponible · ❔ sin verificar

¹ Los evals que corren sin herramientas necesitan un motor que pueda apagar las suyas: hoy solo
Claude Code. Codex y OpenCode corren los evals que usan herramientas dentro del sandbox del
sistema. OpenClaw, Hermes, Kiro, GitHub Copilot y Cursor todavía no pueden apagar sus
herramientas ni correr dentro de ese sandbox: Workspace no los usa para evals (sí responden
turnos sueltos sin ventana; los de Kiro y Cursor aún no se probaron con una cuenta).

Si el programa del motor no está instalado (o no está en el PATH), nada de esto funciona con
él: `workspace doctor` te dice que instales su programa oficial ([Motores](motores.md)).

Codex, Antigravity, OpenCode, OpenClaw, Hermes, Kiro y Cursor también traen *hooks* propios, pero Workspace no los activa: los
avisos de abrir y cerrar ya los emite Workspace alrededor del programa, y activarlos los
duplicaría. Las excepciones: uno de Hermes, por mensaje, que añade tu tono y, al empezar o
retomar una conversación, la memoria de la pestaña y la del cerebro (Hermes lo aprueba solo si
es el único hook del perfil; si agregaste hooks
tuyos, te pide aprobarlo una vez), y el oficial de OpenClaw que carga la
memoria del cerebro. Por eso con esos motores no hay avisos por herramienta ni estado en vivo. Con
OpenCode, OpenClaw, Hermes, Kiro y Cursor, el modelo es el que elijas en su propia configuración: Workspace no lo cambia.

GitHub Copilot también trae *hooks* propios y tampoco se activan. Lee a la vez el `AGENTS.md`,
el `CLAUDE.md` y el `GEMINI.md` del cerebro (y sigue el `@BRAIN.md` del `CLAUDE.md`), así que tu
agente llega con su identidad aunque el `AGENTS.md` sea tuyo. El modelo es el de tu cuenta de
Copilot (o el que elijas con `/model`): Workspace no lo cambia. La primera vez en cada cerebro,
Copilot pregunta si confías en esa carpeta; contesta «Yes, and remember this folder».

Cursor, además, corre por su cuenta los *hooks* de Claude Code que encuentre (los del cerebro y los
de tu `~/.claude/settings.json`). Los de Workspace no hacen nada dentro de Cursor, para no
duplicar los avisos; los tuyos corren como Cursor lo decida.

Hermes corre en un perfil propio de Workspace (tu Hermes personal no cambia). En ese perfil su
memoria propia está apagada, porque la comparten todos tus agentes: la memoria de cada agente vive
en su cerebro y le llega por `AGENTS.md` y, al retomar, por su hook. Usa las skills del cerebro de
cada agente (`skills/`) además de las suyas de fábrica, y las que aprende las guarda en ese mismo
cerebro (`skills/aprendidas/`), no en el perfil compartido: al cerrar la sesión, Workspace las
anota en el catálogo del cerebro y tus otros motores también las ven. Sus tareas programadas
siguen como en tu Hermes.

OpenClaw también corre en un perfil propio. Su memoria propia está apagada y lee la del cerebro
(`STATE/MEMORY.md`) en cada mensaje con su hook oficial, cuando corre con el gateway (lo normal);
en el modo de una sola ventana abre sin ella. Su búsqueda de memoria sigue encendida, pero solo
busca en sus propios archivos de memoria, que el cerebro no usa; Workspace no la apunta al
cerebro: para indexarlo mandaría tus notas a un servicio externo. Sus skills son las del cerebro
(`skills/`).

## Permisos por motor

Cada agente tiene una **autonomía** (`"autonomy"` en su `.workspace/agent.json`). Si no dice
nada, es **cerebro**. Workspace la traduce a lo que entiende cada motor y nunca usa los modos
que se saltan todos los permisos.

| | Cerebro (por defecto) | Pregunta (`"ask"`) |
|---|---|---|
| En los tres motores | lee, crea y edita dentro de su cerebro sin preguntar; la terminal, los archivos fuera del cerebro y la red piden permiso | pregunta antes de crear o editar, también dentro de su cerebro |
| Claude Code | lectura y edición permitidas solo en la carpeta del cerebro | sin reglas de Workspace: pide permiso para editar |
| Codex | `-s workspace-write -a on-request`, con la red apagada | `-s read-only -a on-request`: pide aprobación para editar o correr algo |
| Antigravity | `--mode accept-edits` y la regla `write_file(<cerebro>)` | sin `--mode`; la regla queda en `read_file(<cerebro>)` |

Se cambia en el hub, en **Ajustes › Permisos** (ver [Permisos](motores.md#permisos)).

- En una tarea sin ventana, lo que pediría permiso se niega.
- **Codex:** con *cerebro*, sus comandos corren sin preguntar **dentro de su caja**: solo pueden
  escribir en su cerebro y en las carpetas temporales del sistema, y sin red. Lo que necesite
  salir de la caja te lo pide. Con *pregunta*, la caja es de solo lectura y pide aprobación antes
  de editar o correr algo.
- **Antigravity:** la regla `write_file(<cerebro>)` vive en la configuración general de
  Antigravity, así que cualquier sesión de Antigravity puede editar ese cerebro sin preguntar.
- Correr comandos sin preguntar ya no existe. Un agente que lo traía de una versión anterior
  (`"full"` en su `agent.json`) pasa a *cerebro* al actualizar.
- Si al abrir el motor pasas tus propias opciones (`-a` en Codex; `--mode` o `--project` en
  Antigravity), ganan las tuyas.

## Tus llaves: qué motor puede leerlas

Workspace guarda las llaves que le das en su bóveda,
fuera de tu cerebro (ver [Privacidad](privacidad.md#credenciales)). Ningún motor la recibe por
entorno. Además, a los motores que tienen reglas para eso, Workspace les niega **leer la
bóveda** (el archivo `~/.claude/workspace/secrets.local` y la carpeta
`~/.claude/workspace/boveda/`) y, donde se puede, **pedirle una llave al llavero** (los
programas `security` y `secret-tool` enteros, con cualquier subcomando: también `security -i`).
Va con cualquier autonomía.

| Motor | Leer la bóveda | Pedirle una llave al llavero | Cómo |
|---|---|---|---|
| Claude Code | negado ❔ | negado ❔ | `permissions.deny` con `Read(…)` y `Bash(security …)` en el `--settings` de cada pestaña y, con autonomía *cerebro*, también en el `settings.local.json` del cerebro. Según su doc cubre sus herramientas de leer y `cat`/`head`/`tail`, no un script |
| GitHub Copilot | negado ❔ | negado ❔ (macOS y Linux) | `--deny-tool=read(…)` y `--deny-tool=shell(security …)` en cada corrida |
| Cursor | negado ❔ | negado ❔ | `Read(**/…)` y `Shell(security:…)` en el `.cursor/cli.json` del cerebro; su `Read` no frena un `cat` de su terminal |
| Kiro | negado ❔ | ❌ | una regla `fs_read` de negar aparte (V3) y `fs_read.deniedPaths` (2.x) en su agente |
| Antigravity | negado ❔ | negado ❔ | `read_file(…)` y `command(security …)` en el `--settings` de la corrida |
| Codex | ❌ | ❌ | su caja deja leer todo el disco; sus perfiles de permisos, que lo permitirían, están en beta y chocan con la caja que usa Workspace |
| Gemini | ❌ | ❌ | no tiene una regla de lectura por ruta |
| OpenCode | ❌ | ❌ | tiene regla de lectura, pero Workspace no escribe su configuración |
| OpenClaw | ❌ | ❌ | su política filtra herramientas por nombre, no por ruta |
| Hermes | ❌ | ❌ | su lista de lectura negada es fija |

❔ La regla sigue la documentación oficial de cada motor, pero no se probó con el programa.

**Lo que esto no hace.** Un programa o un script que corre con tu mismo usuario (por ejemplo,
`python -c …` en la terminal del agente) aún puede pedirle la llave al llavero o leer el archivo:
las reglas frenan las herramientas de archivos del agente y esos dos programas, no todo. Lo que el llavero sí protege es el disco, los respaldos (Time Machine, Historial de
archivos), la sincronización y a los demás usuarios de la máquina.

## Barra de estado y tema por motor

| | Claude Code | Codex | Antigravity |
|---|---|---|---|
| Barra de estado | la de Workspace | la de Codex: modelo, contexto, límites de 5 h y semanal, y el proyecto si el cerebro es un repositorio git | la de Antigravity y, debajo, la de Workspace: agente, modelo, contexto, modo y cuotas |
| Nombre del agente | en la barra | en el título de la ventana | en la barra y en el título de la ventana |
| Tema del hub | un tema de Claude Code generado con la paleta | un tema `.tmTheme` en `~/.codex/themes/` que colorea la barra, el código y los cambios | recolorea los colores básicos de la terminal mientras corre y los devuelve al salir |
| Si ya elegiste los tuyos | se respetan | se respetan (`tui.theme`, `tui.status_line` o `tui.terminal_title` en tu `config.toml`) | se respetan (tu `colorScheme` o tu propia `statusLine`) |

- **Codex muestra una sola barra.** Workspace tiene además un pie propio de dos líneas, con los
  reinicios de las cuotas y el tiempo activo; está apagado y se activa con
  `WORKSPACE_CODEX_LIVE_BAR=1`. Necesita tmux (macOS y Linux). Cuando aparece, la barra de
  Codex se oculta para no duplicar.
- **Antigravity:** si tu configuración tenía una barra de Workspace vieja o con una ruta que ya
  no existe, se repara sola al abrir un agente. La nueva apunta a
  `~/.local/bin/workspace-agy-statusline`, que encuentra Workspace aunque lo muevas.
- **Antigravity** pinta con los colores básicos de tu terminal solo con su esquema
  `"terminal"` (el de fábrica). Si elegiste otro esquema, Workspace no lo cambia.

## Por sistema (funciones de Workspace)

| Función | macOS | Linux | Windows |
|---|---|---|---|
| Dictado por voz (local) | ✅ si instalas whisper.cpp, su modelo y ffmpeg o sox | ❌ por ahora | ❌ por ahora |

Workspace Compañero, la app de escritorio, tiene su propia tabla (Mac y Windows; en Linux todavía
no hay) en [El hub › Tu Compañero](hub.md#tu-compañero).

## Límites actuales

- **"Tú eliges el motor" es verdad a medias hoy.** Todos los motores abren agentes con la
  misma memoria de pestaña, pero Claude Code tiene más integración, y parte de la configuración local todavía
  vive en `~/.claude/workspace/` aunque no uses Claude Code.
- **Cambiar de motor no traslada la conversación del proveedor**, pero sí la pestaña: su memoria
  (resumen, lo vigente, las notas y la maleta con lo último del otro motor) es de Workspace y
  entra igual en cualquier motor. Ver [Motores · La memoria de cada pestaña](motores.md).
