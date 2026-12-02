# The hub and its keys

The **hub** is what you see when you type `workspace`. It opens on **Inicio** (home): at the top,
**Buscar** (search), **Compañero** (on Mac and Windows), **Guía** (guide) and ✕; in the middle, the card of
the chosen agent (its little character, its name and its engine) with **Abrir** (open) and
**Sesiones** (sessions); at the bottom, a row with the sections. The first time you open it a
short guide shows up; see it again with `?` or with **Guía**.

Each agent opens in its official program (Claude Code, Codex…): **Abrir** shows its sessions so
you start a new one or pick up an earlier one, with the engine you chose. The chat inside the hub
is on pause; what you talked about there is still saved (with Claude Code and OpenCode you pick it
up in their session list).

If you have no agents yet, the hub opens with the card to add the first one.

The hub's screens are in Spanish for now; this chapter gives each label as it appears, with its
meaning.

<!-- Sections and keys verified against hub_inicio.py (SECCIONES, SUBS) and
hub_secciones_r2.py (TECLAS). tests/test_manual_compat.py fails if they change. -->

## Adding an agent

**+ Agregar** (add) opens the card to add an agent: a new one, or one you already have («Ya tengo
un agente», I already have an agent). It is in Inicio, at the foot of the agents list, and in
**Agentes**. `workspace onboarding` opens the hub with that card.

## Sections

From Inicio, Tab reaches the row of sections; ← → changes section, ↓ shows its parts and Enter
opens it. You can also find them by typing their name.

| Section | What's there |
|---|---|
| Agentes | agents: Apariencia (each agent's face and color), Tono (tone), Quién lo usa (who uses it), Tablero (board) and **+ Agregar** |
| Motores | engines: each agent engine and whether it's ready. «Iniciar sesión» (sign in), «Instalar» (install) and «Reparar» (repair) open that engine's official program in the terminal; when it finishes you're back in Motores |
| Skills | your agents' skills |
| Calendario | calendar: your agenda; you add, change, mark or remove events |
| Ajustes | settings: General (the language, among others), Apariencia (theme and background), Permisos (permissions), Usuarios (users), Uso (usage), Actualizaciones (check, repair or update Workspace, with the steps live) and Conexiones (what Workspace connects in each engine) |
| Ayuda | help: Teclas (keys), Comandos (what you type in the terminal), Documentación (this manual) and Novedades (what's new) |

From the terminal you get there directly: `workspace agents` opens Agentes; `workspace tone`,
Agentes › Tono; `workspace calendar`, Calendario; `workspace connections`, Ajustes › Conexiones;
and `workspace commands`, Ayuda › Comandos. With arguments, those commands stay as text
([Commands](commands.md)).

## Keys

The full list, depending on where you are, is in **Ayuda › Teclas** (or F1). The everyday ones:

| Key | What it does |
|---|---|
| Tab | another area (Shift-Tab: the previous one) |
| ↑ ↓ ← → | move inside the area |
| Enter | do what has the focus |
| Esc | go back one level |
| `q` | quit (outside the typing box) |

In Inicio, ← → bring in the next agent and ↑ ↓ change its engine (saved by itself). Enter opens
its sessions in its official program, or does what its engine needs (for example, signing in).
The `s` key opens its sessions too. Other letters search for an agent or a section; `/` searches even if you
type `s` or `q`.

## The digits

The digits `1` … `9` open that agent's sessions directly, in the order of your agents: the first one is
`1`, the second `2`, and so on. From the tenth on, use the arrows or the search. `q` drops you
to your terminal.

## Your Companion

**Workspace Compañero** (Companion) is Workspace's desktop app, on Mac and Windows: a little
character in a corner of your screen that you ask your agents things through without leaving what
you're doing. It keeps its own conversations (its history, drafts, engine and tasks), separate from
the terminal's: nothing you ask it ever lands in your terminal conversation. Its screens are in
Spanish for now.

At the top of Inicio, **Compañero · visible**, **· oculto** (hidden) or **· apagado** (off) tells
you how it is doing. A click (or Enter with the focus there) hides it if it shows, shows it if it
is hidden and, if it is off, opens it. The same from a terminal: `python3 escritorio/abrir.py
mostrar`, `ocultar` or `estado` (on Windows, `python`).

- **Cards.** Its engine's permission requests and its questions show up as cards next to it, in
  the agent's color and with a meter showing how risky each request is. You answer with one click;
  «Ver comando» (show command) shows the full command. Nothing opens on its own: the chat opens
  when you open it.
- **Tasks.** When you ask for a deliverable, the agent proposes it in a card and it is only handed
  off with your click. While it works you see its progress; when it's done, the delivery opens,
  copies or shows in its folder. If you ask for a change, the new version lands next to the old one.
- **Mini chat and big window.** ⤢ opens the big window: your agents on the left, the chat in the
  middle and, on the right, what is waiting for you, what is in progress and your deliveries. Your
  drafts carry over between them.
- **Whiteboard.** To explain an idea (steps, a list, a comparison), the agent draws it on a
  whiteboard you can move around.
- **Voice, on the Mac.** Hold ⌥ ⌘ (or keep clicking the character), speak and let go: it gets sent,
  with 1.5 s to cancel with Esc. What you say is transcribed on your Mac. ⌥ ⌘ needs the
  Accessibility permission; without it, hold a click on the character. To dictate without sending,
  use the microphone in the box.
- **It doesn't look at your screen.** For now it doesn't look at or point at what is in front of
  you, so it doesn't ask for Screen Recording.

| | Mac | Windows |
|---|---|---|
| Call it | ⌥ Space | Ctrl+Alt+Space |
| Cards, tasks, deliveries, big window and whiteboard | ✅ | ✅ |
| Talk to it | ✅ with ⌥ ⌘ | ❌ not yet |
| Quick Look, «Send to…» and dragging a delivery | ✅ | ❌ not yet |
| What it needs | macOS 14 or newer and Apple's command line tools (`xcode-select --install`); the first time it is built and takes a couple of minutes | Microsoft's WebView2 (Windows 11 has it; on Windows 10 it arrives with Edge) |

There is no Companion on Linux yet. Workspace no longer has a browser version: you use it here, in
the hub, and in your Companion.

## Visible skill review

Off by default. In the skill review settings, choose when the agent reviews: on the next session opening, on close, or with a button. Choose the session engine or a fixed installed engine. The old enabled boolean keeps “on open” until an explicit mode is selected. Hermes and OpenClaw only use the button.

See an estimated token cost before starting. It is approximate, not a bill or an engine spending cap. Each batch contains at most three reviews. Pending sessions from the same tab are read together; reviews older than seven days expire.

With herdr, a tab opens without taking focus: the real chat on the left and observed steps on the right. **Stop** keeps unfinished work pending. An agent report is not proof: the close hook must verify the receiving session's write. The tab closes when finished. Undo only restores files whose writes appear in that session and refuses later edits; new files are archived. Files without sufficient authorship evidence cannot be undone here.

Without herdr, reviews run in the same window, one after another. See the cost first and choose to defer. Ctrl+C stops the batch. You can also use `workspace revision ahora`; `workspace revision ver <batch> [index]` shows changes and `workspace revision deshacer <batch> [index]` restores them (index starts at 0).

Keep this feature off for customers until all nine engines pass the live test.

Undo also requires reconstructing the content after the receiving session wrote it; when that evidence is unavailable, it refuses to restore and explains why.
