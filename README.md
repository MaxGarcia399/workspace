<!-- markdownlint-disable MD033 MD041 -->
<div align="center">

# Workspace

Choose your AI engine. Keep your agents and their memory.

Elige tu motor de IA. Conserva tus agentes y su memoria.

[Español](#español) · [English](#english) · [Manual](manual/README.md) · [MIT](LICENSE)

macOS · Windows · Linux | Python 3.9+ | En desarrollo activo

</div>

<a id="español"></a>

## Español

### Elige tu motor. Conserva tu agente.

Workspace configura y abre tus motores oficiales desde un mismo menú: Claude Code, Codex, Antigravity, OpenCode, OpenClaw, Hermes, Kiro, GitHub Copilot o Cursor. Puedes cambiar de motor conservando la identidad, las skills y la memoria guardada de tu agente.

![Mapa 1: motores disponibles](assets/readme/motores-es.svg)

Conservas el cerebro y eliges qué programa lo usa. Cada motor necesita su propia instalación y tu cuenta o configuración. No todos ofrecen las mismas funciones: consulta la [compatibilidad por motor y sistema](manual/es/compatibilidad.md).

Workspace organiza el trabajo. Las respuestas las produce el modelo que usa tu motor, y sus límites, herramientas y costos siguen dependiendo de ese proveedor.

> Workspace es independiente: no está afiliado a Anthropic, OpenAI, Google, Anomaly (OpenCode), la OpenClaw Foundation, Nous Research (Hermes), Amazon Web Services (Kiro), GitHub ni Anysphere (Cursor), ni cuenta con su respaldo. Las marcas son de sus dueños. Cada motor se usa con tu propia cuenta y bajo sus propios términos.

### ¿Para qué sirve?

Imagina que tienes un asistente para investigar y otro para trabajar en tus proyectos. Quieres que cada uno conserve sus instrucciones, lo que aprende y los pendientes de cada conversación. También quieres poder cambiar de herramienta de IA sin empezar a definirlos desde cero.

Workspace reúne esas piezas en un menú de terminal, el hub. Desde ahí creas tus agentes, eliges con qué motor trabajan y abres sus sesiones en el programa oficial de ese motor. La terminal es la ventana de texto donde escribes comandos y hablas con ellos.

![Mapa 2: agentes y cerebros](assets/readme/agentes-es.svg)

Los agentes del mapa son ejemplos. Tú decides cuántos crear y para qué usarlos.

### Cuatro ideas para entenderlo

| Pieza | Qué significa | Ejemplo |
|---|---|---|
| Agente | Tu asistente con nombre, propósito e instrucciones | Un asistente que te ayuda a investigar |
| Cerebro | La carpeta donde guarda su identidad, conocimientos y procedimientos | Archivos legibles que conservas en tu computadora |
| Motor | El programa de IA que ejecuta al agente y le da sus herramientas | Claude Code o Codex |
| Pestaña | Un espacio de conversación con sus propios pendientes y memoria | Una investigación concreta que retomas mañana |

Una skill es un procedimiento reutilizable: por ejemplo, cómo preparar un informe siguiendo tus criterios. Vive en el cerebro, junto con la memoria.

### ¿Qué pasa cuando trabajas?

![Mapa 3: continuidad entre sesiones](assets/readme/continuidad-es.svg)

Por ejemplo: investigas un tema, eliges una opción y dejas dos pendientes. Cuando vuelves a esa pestaña, el agente recibe lo que quedó registrado para continuar. Puedes abrirla con otro motor.

Esto comparte la memoria guardada. El historial completo del chat y las herramientas disponibles dependen de cada motor. No significa que recuerde cada palabra ni garantiza recuperar una sesión tras un cierre forzado.

### Lo que puedes hacer desde el menú

| Sección | Para qué la abres |
|---|---|
| Inicio | Ver a tu agente, elegir su motor, abrir sus sesiones y mostrar u ocultar tu Compañero |
| Agentes | Agregar, archivar o quitar un agente, y cambiar su cara, su tono y quién lo usa |
| Motores | Comprobar cuáles tienes instalados y con sesión iniciada, y entrar a su cuenta |
| Skills | Ver los procedimientos de tu agente y arrancarlos en una sesión nueva |
| Calendario | Ver tus eventos y tareas |
| Ajustes | Apariencia, permisos, usuarios, uso, actualizaciones y conexiones |
| Ayuda | Las teclas, los comandos, el manual y lo nuevo |

«? Guía» te enseña en cinco pasos dónde está cada cosa. Para empezar, basta con crear un agente y abrir una pestaña.

### Tu Compañero de escritorio

Workspace Compañero es una app pequeña que vive en una esquina de tu pantalla, en la Mac y en Windows. Le escribes a tus agentes sin dejar lo que haces. Te avisa con fichas que contestas con un clic, y cuando le pides un entregable te lo propone y solo lo encarga con tu clic. Lleva sus propias conversaciones, aparte de las de la terminal. Por ahora no mira ni señala tu pantalla.

Lo abres en el hub, arriba en Inicio («Compañero»). En la Mac lo llamas con ⌥ Espacio y le hablas manteniendo ⌥ ⌘; en Windows lo llamas con Ctrl+Alt+Espacio y la voz todavía no está. Lo que trae en cada sistema: [Tu Compañero](manual/es/hub.md#tu-compañero).

### Tus archivos, permisos y costos

El cerebro vive en una carpeta separada de Workspace. Puedes abrir sus archivos, respaldarlos y llevártelos. Reinstalar el programa no exige reconstruir a tus agentes. Llevar un cerebro a otra computadora requiere copiarlo o sincronizarlo y configurar allí el motor.

Los permisos dependen del motor y de las opciones del agente. Workspace conserva las protecciones del motor: no asumas que todos ofrecen el mismo aislamiento. La [guía de motores](manual/es/motores.md#permisos) explica las diferencias.

Tus solicitudes y los archivos que el agente use pueden enviarse al proveedor de IA elegido. Que el cerebro sea local no convierte en local al modelo. Revisa la [guía de privacidad](manual/es/privacidad.md) antes de trabajar con información sensible.


Las llaves de tu cuenta de Google y la contraseña del correo se guardan en el llavero de tu sistema (en Windows, cifradas con tu cuenta; si no hay llavero, en un archivo que solo tú puedes leer) y tus agentes no las reciben.

Workspace se distribuye con licencia MIT. El acceso a los motores y modelos puede requerir suscripciones o consumo de API, que pagas a sus proveedores. La revisión opcional de skills también usa tu motor y puede consumir cuota.

### Instalar y empezar

Necesitas Python 3.9 o superior, Git y al menos un motor instalado con tu cuenta configurada. No necesitas instalar paquetes de Python con pip para el núcleo de Workspace.

El Compañero es opcional. En la Mac necesita macOS 14 o más nuevo y las herramientas de línea de comandos de Apple (`xcode-select --install`; no hace falta Xcode): la primera vez se arma en tu Mac y tarda un par de minutos. En Windows usa el WebView2 de Microsoft, que trae Windows 11 (en Windows 10 llega con Edge). En Linux todavía no hay Compañero.

<details>
<summary>macOS o Linux</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/MaxGarcia399/workspace/main/setup.sh | bash
```

Se instala en `~/Workspace`, fuera de Escritorio y Documentos, para que macOS no pida permisos de carpeta. Si ya lo tenías en otro lado, lo actualiza ahí.

</details>

<details>
<summary>Windows, desde PowerShell</summary>

```powershell
irm https://workspacecli.ai/install.ps1 | iex
```

Corre el `setup.ps1` de este repo en tu misma ventana y, al terminar, abre Workspace ahí mismo. Instala fuera de OneDrive. La ubicación por defecto es `%LOCALAPPDATA%\Workspace`.

</details>

Después, escribe `workspace`, crea o carga un agente y abre una pestaña. Si algo falla, `workspace doctor` revisa la instalación. La [guía de instalación](manual/es/instalar.md) incluye el procedimiento manual y el [primer arranque](manual/es/primer-arranque.md) explica los siguientes pasos.

Las actualizaciones son automáticas por defecto. Puedes cambiarlas a solo avisar o apagarlas desde Actualizaciones. `workspace update` actualiza cuando tú quieras y `workspace update --rollback` vuelve a la anterior. Los ajustes que una actualización deba hacer en el cerebro llevan respaldo. [Cómo funcionan las actualizaciones](manual/es/actualizaciones.md).

### Novedades de la v0.11.0

- **Si ya usabas Workspace:** el chat del hub queda en pausa. «Abrir» te lleva a las sesiones de tu agente en su programa oficial (Claude Code, Codex…), con el motor que elegiste; lo que platicaste sigue guardado.
- **La página del navegador se quitó:** Workspace se usa en la terminal y en el Compañero.
- **Workspace Compañero se abre desde el hub, en la Mac y ahora en Windows:** fichas claras que contestas con un clic, encargos que solo salen con tu clic, ventana grande, minichat y pizarra.
- **En la Mac, para hablarle mantienes ⌥ ⌘** (ya no ⌥ Espacio) y lo que dices se manda. En Windows la voz todavía no está.
- Encargos y permisos más seguros, y en el Compañero cada mensaje sale una vez.

### Historial resumido

Lo que fuimos añadiendo y corrigiendo, de lo más reciente al inicio del proyecto. Estos son cambios de cada versión, no instrucciones de uso actuales.

| Versión | Lo que se añadió o cambió | Lo que se corrigió |
|---|---|---|
| 0.11.0 | El hub abre las sesiones de cada agente en su programa oficial (el chat del hub en pausa, la página del navegador fuera); Workspace Compañero desde el hub, también en Windows; hablar con ⌥ ⌘ | Mensajes repetidos en el Compañero; encargos y permisos más seguros |
| 0.10.0 | Hub nuevo, pestañas, Agregar agente en una tarjeta, archivar agentes, permisos en tres niveles y Workspace en el navegador | El mouse y las ventanas en Windows; Conexiones dice la verdad y arregla |
| 0.9.1 | Revisiones de skills pendientes visibles y lectura comprobada de avisos en Conversaciones | Reparación del hook tras reinstalar; menos CPU y avisos de Windows corregidos |
| 0.9.0 | Conversaciones y llavero del sistema | Menos avisos y mejor soporte de ventanas chicas |
| 0.8.1 | Mejoras de Memoria y revisión | Se corrige la reapertura de conversaciones bifurcadas |
| 0.8.0 | Permisos privados para la bóveda en Windows | Ctrl+C vuelve al menú |
| 0.7.0 | Registro local de cómo trabajan tus agentes (números de cada sesión, nunca la conversación) y `workspace metricas` | En Windows: la sesión de GitHub Copilot, rutas con acentos o «ñ», barras vacías y cierres simultáneos; Copilot ya no repite el inicio y el cierre |
| 0.6.0 | Tres motores nuevos (GitHub Copilot, Cursor y Kiro), pestañas iguales en todas tus máquinas y archivar pestañas | Retomar Codex y Hermes 0.22.5, la maleta de Claude Code tras un cierre de golpe e instalar motores en Windows con Defender |
| 0.5.1 | El mapa de memoria pasa a Documentación; las skills que aprende Hermes se guardan en el cerebro | Memoria entre pestañas, integración con Hermes y OpenClaw, y el cursor de la portada sin agentes |
| 0.5.0 | Pantalla «Cargando…», mapa de memoria y mejor integración con Hermes y OpenClaw | Textos oscuros en los chats y avisos sobre instrucciones antiguas |
| 0.4.1 | Mantenimiento de Usuarios | Dejaron de aparecer usuarios de ejemplo como personas reales |
| 0.4.0 | Memoria por pestaña entre motores, Usuarios y Documentación; revisión de skills en la sesión visible | Identificación de usuarios entre máquinas y apertura simultánea de agentes con OpenClaw |
| 0.3.3 | Ajuste del primer arranque | Se eliminó el aviso de configuración incompleta que podía quedarse tras terminar |
| 0.3.2 | Corrección inicial del aviso del primer arranque | Entrar solo a mirar ya no debía dejar la configuración como pendiente |
| 0.3.1 | Secciones más sencillas, ayudas con mapas y verificación de sesión de motores | Motores dejó de perder el teclado durante la verificación |
| 0.3.0 | Permisos por agente, revisión opcional de skills y diagnóstico centrado en lo esencial | Se retiraron permisos generales para ejecutar comandos sin preguntar |
| 0.2.0 | Lanzador con búsqueda, opciones de actualización y regreso a la versión anterior | La actualización comprueba el arranque y vuelve atrás si la nueva versión falla |
| 0.1.0 | Primera versión: menú de terminal, cerebros propios, motores intercambiables, instalación guiada y doctor | Punto de partida |

Historial completo, con todos los detalles: [CHANGELOG](CHANGELOG.md).


### Para seguir explorando

[Manual en español](manual/es/README.md) · [Compatibilidad](manual/es/compatibilidad.md) · [Privacidad](manual/es/privacidad.md) · [Principios del proyecto](manual/MANIFESTO.md)

Workspace está en desarrollo activo. Las funciones y su integración varían por motor y sistema. Para reportar una vulnerabilidad, sigue [SECURITY.md](SECURITY.md) y evita publicar datos sensibles en una incidencia.

---

<a id="english"></a>

## English

### Choose your engine. Keep your agent.

Workspace sets up and opens your official engines from one menu: Claude Code, Codex, Antigravity, OpenCode, OpenClaw, Hermes, Kiro, GitHub Copilot or Cursor. Switch engines while keeping your agent’s identity, skills and saved memory.

![Mapa 1: available engines](assets/readme/motores-en.svg)

Keep the brain and choose which program uses it. Each engine needs its own installation and your account or configuration. Features vary: see [compatibility by engine and operating system](manual/en/compatibility.md).

Workspace organizes the work. Your engine's model generates the responses. Its provider still determines the limits, tools and costs.

> Workspace is independent. It is not affiliated with or endorsed by Anthropic, OpenAI, Google, Anomaly (OpenCode), the OpenClaw Foundation, Nous Research (Hermes), Amazon Web Services (Kiro), GitHub or Anysphere (Cursor). All trademarks belong to their owners. Each engine runs with your own account and under its own terms.

### What is it for?

Imagine having one assistant for research and another for your projects. Each needs its own instructions, knowledge and pending work. You also want to change AI tools without defining those assistants all over again.

Workspace brings those pieces together in a terminal menu, the hub. Create your agents, choose which engine runs them and open their sessions in that engine's official program. The terminal is the text window where you enter commands and talk to your agents.

![Mapa 2: agents and brains](assets/readme/agentes-en.svg)

These agents are examples. You choose how many to create and what they do.

### Four ideas to understand it

| Piece | Meaning | Example |
|---|---|---|
| Agent | Your assistant with a name, purpose and instructions | A research assistant |
| Brain | The folder holding its identity, knowledge and procedures | Readable files you keep on your computer |
| Engine | The AI program that runs the agent and provides its tools | Claude Code or Codex |
| Tab | A conversation space with its own memory and pending work | Research you return to tomorrow |

A skill is a reusable procedure, such as how to prepare a report using your criteria. It lives in the brain alongside the memory.

### What happens while you work?

![Mapa 3: session continuity](assets/readme/continuidad-en.svg)

For example, you research a topic, choose an option and leave two things to do. When you return to that tab, the agent receives the recorded information to continue. You can open it with another engine.

This shares saved memory. The full chat history and available tools depend on each engine. It does not mean remembering every word or guarantee recovery after a forced shutdown.

### What you can do from the menu

| Section | Why you open it |
|---|---|
| Home | See your agent, choose its engine, open its sessions and show or hide your Companion |
| Agents | Add, archive or remove an agent, and change its face, its tone and who uses it |
| Engines | Check which ones are installed and signed in, and open their account |
| Skills | See your agent's procedures and start them in a new session |
| Calendar | See your events and tasks |
| Settings | Appearance, permissions, users, usage, updates and connections |
| Help | Keys, commands, the manual and what's new |

"? Guide" shows you in five steps where everything is. To get started, create an agent and open a tab. For now the hub and the Companion show their screens in Spanish.

### Your desktop Companion

Workspace Companion is a small app that lives in a corner of your screen, on Mac and Windows. You write to your agents without leaving what you're doing. It lets you know with cards you answer in one click, and when you ask for a deliverable it proposes it and only hands it off with your click. It keeps its own conversations, separate from the terminal's. For now it doesn't look at or point at your screen.

Open it from the hub, at the top of Home («Compañero»). On a Mac you call it with ⌥ Space and talk to it by holding ⌥ ⌘; on Windows you call it with Ctrl+Alt+Space, and voice isn't there yet. What it brings on each system: [Your Companion](manual/en/hub.md#your-companion).

### Your files, permissions and costs

The brain lives in a folder outside Workspace. You can read its files, back them up and take them with you. Reinstalling the program does not require rebuilding your agents. Moving a brain to another computer requires copying or syncing it and setting up the engine there.

Permissions depend on the engine and agent settings. Workspace keeps the engine's protections in place. Do not assume every engine provides the same isolation. The [engine guide](manual/en/engines.md) explains the differences.

Your requests and files used by the agent may be sent to your chosen AI provider. A local brain does not make the model local. Read the [privacy guide](manual/en/privacy.md) before using sensitive information.


Your Google account keys and your mail password are kept in your system keychain (on Windows, encrypted with your account; with no keychain, in a file only you can read) and your agents don't receive them.

Workspace is distributed under the MIT license. Engines and models may require subscriptions or API usage paid to their providers. Optional skill review also uses your engine and may consume quota.

### Install and get started

You need Python 3.9+, Git and at least one engine installed with your account configured. Workspace's core needs no Python packages installed through pip.

The Companion is optional. On a Mac it needs macOS 14 or newer and Apple's command line tools (`xcode-select --install`; no Xcode needed): the first time it is built on your Mac and takes a couple of minutes. On Windows it uses Microsoft's WebView2, which comes with Windows 11 (on Windows 10 it arrives with Edge). There is no Companion on Linux yet.

<details>
<summary>macOS or Linux</summary>

```bash
curl -fsSL https://raw.githubusercontent.com/MaxGarcia399/workspace/main/setup.sh | bash
```

It installs into `~/Workspace`, outside Desktop and Documents, so macOS doesn't ask for folder permissions. If you already had it somewhere else, it updates it there.

</details>

<details>
<summary>Windows, from PowerShell</summary>

```powershell
irm https://workspacecli.ai/install.ps1 | iex
```

It runs this repo's `setup.ps1` in your same window and, when it finishes, opens Workspace right there. Install outside OneDrive. The default location is `%LOCALAPPDATA%\Workspace`.

</details>

Then enter `workspace`, create or load an agent and open a tab. If something fails, `workspace doctor` checks the installation. See [installation](manual/en/install.md) for the manual method and [first run](manual/en/first-run.md) for the next steps.

Updates are automatic by default. Choose notify-only or turn them off in Updates. `workspace update` updates on demand and `workspace update --rollback` returns to the previous version. Changes an update needs to make inside a brain are backed up first. [How updates work](manual/en/updates.md).

### What's new in v0.11.0

- **If you already used Workspace:** the hub chat is on pause. «Open» takes you to your agent's sessions in its official program (Claude Code, Codex…), with the engine you picked; what you talked about is still saved.
- **The browser page is gone:** you use Workspace in the terminal and in the Companion.
- **Workspace Companion opens from the hub, on Mac and now on Windows:** clear cards you answer in one click, tasks that only start with your click, a big window, a mini chat and a whiteboard.
- **On a Mac, to talk to it you hold ⌥ ⌘** (no longer ⌥ Space) and what you say gets sent. On Windows, voice isn't there yet.
- Safer tasks and permissions, and in the Companion each message shows up once.

### Release history at a glance

What we added and fixed, from recent releases back to the start. These describe changes in each release, not current usage instructions.

| Version | Added or changed | Fixed |
|---|---|---|
| 0.11.0 | The hub opens each agent's sessions in its official program (hub chat on pause, browser page gone); Workspace Companion from the hub, now on Windows too; talk with ⌥ ⌘ | Repeated messages in the Companion; safer tasks and permissions |
| 0.10.0 | New hub, tabs, add an agent in one card, archive agents, three permission levels and Workspace in your browser | Mouse and windows on Windows; Connections tells the truth and fixes |
| 0.9.1 | Visible pending skill reviews and verified notices in Conversations | Hook repair after reinstall; lower CPU and fixed Windows notices |
| 0.9.0 | Conversations and system keychain | Fewer notices and better small-window support |
| 0.8.1 | Memory and review improvements | Fixed reopening of forked conversations |
| 0.8.0 | Private vault permissions on Windows | Ctrl+C returns to the menu |
| 0.7.0 | A local record of how your agents work (numbers for each session, never the conversation) and `workspace metrics` | On Windows: the GitHub Copilot session, paths with accents or «ñ», empty bars and simultaneous closes; Copilot no longer repeats session start and end |
| 0.6.0 | Three new engines (GitHub Copilot, Cursor and Kiro), the same tabs on every machine and archiving tabs | Resuming Codex and Hermes 0.22.5, the Claude Code handoff after an abrupt close and installing engines on Windows with Defender |
| 0.5.1 | The memory map moves to Documentation; skills Hermes learns are saved in the brain | Memory across tabs, Hermes and OpenClaw integration, and the front-page cursor with no agents |
| 0.5.0 | A loading screen, a memory map, and better integration with Hermes and OpenClaw | Dark chat text and notices about old template instructions |
| 0.4.1 | Maintenance of the Users section | Example users stopped appearing as real people |
| 0.4.0 | Tab memory across engines, Users and Documentation; skill review inside the visible session | User identification across computers and opening multiple OpenClaw agents at once |
| 0.3.3 | First-run adjustment | Removed the unfinished-setup notice that could remain after setup was complete |
| 0.3.2 | Initial fix for the first-run notice | Looking at setup should no longer leave it marked as unfinished |
| 0.3.1 | Simpler sections, help with maps and engine sign-in checks | The Engines section no longer lost keyboard input while checking |
| 0.3.0 | Per-agent permissions, optional skill review and diagnosis focused on essentials | Removed blanket permission to run commands without asking |
| 0.2.0 | A searchable launcher, update preferences and rollback | Updates check startup and revert if the new version fails |
| 0.1.0 | First release: terminal menu, owned brains, swappable engines, guided setup and doctor | Starting point |

Full release history: [CHANGELOG.en.md](CHANGELOG.en.md).


### Keep exploring

[English manual](manual/en/README.md) · [Compatibility](manual/en/compatibility.md) · [Privacy](manual/en/privacy.md) · [Project principles](manual/MANIFESTO.md)

Workspace is in active development. Features and integration vary by engine and operating system. To report a vulnerability, follow [SECURITY.md](SECURITY.md) and keep sensitive information out of public issues.

---

[MIT License](LICENSE). Copyright (c) 2026 The Workspace Authors.
