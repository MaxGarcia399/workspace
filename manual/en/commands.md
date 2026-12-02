# Workspace commands

Everything you can type in the terminal. Every command accepts its Spanish and its English name.

## your agents

### `workspace`

Opens the hub: your agents and its sections; type to search.

**When:** To start working.

### `<agent>   (e.g. your agent's name)`

Opens that agent directly, skipping the hub.

**When:** When you already know who you want to talk to.

### `workspace agents [descubrir | reubicar | estado]`

With nothing else, opens the hub in Agents; estado lists them, descubrir finds brains, reubicar fixes a path.

**When:** If an agent is missing or says its brain cannot be found.

_also: `agentes`_

**Examples:**

    workspace agents descubrir
    workspace agents estado

### `workspace tone`

How your agents talk to you (dials from 1 to 5). With nothing else, opens the hub in Agents › Tone; with arguments, as text.

**When:** If you want shorter, warmer, more technical answers…

_also: `tono`, `personalidad`_

### `workspace onboarding`

Opens the hub with the card to add your first agent.

**When:** If you do not have an agent yet.

_also: `bienvenida`_

## your day

### `workspace agenda [add | rm]`

Your local agenda: events with date and time.

**When:** To jot something down without opening the calendar.

### `workspace calendar`

Opens the hub in Calendar, with your agenda.

**When:** To plan the week or the month.

_also: `calendario`, `cal`_

### `workspace mail --to <email> --subject <subject> [--dry-run]`

Sends an email from the terminal; --dry-run shows it without sending.

**When:** To send a quick notice or summary.

_also: `correo`_

## work

### `workspace eval <agent>`

Tests an agent against its reference question set.

**When:** After changing something important in an agent.

_also: `evaluar`, `evals`_

## this machine

### `workspace connections [--counts]`

Opens the hub in Settings › Connections: what Workspace connects in each engine; --counts, the counts as JSON.

**When:** To see what Workspace connects in each engine.

_also: `conexiones`_

### `workspace web`

Starts Workspace's local server (the one the hub and the Companion use), without opening a browser.

**When:** Rarely needed: the hub and the Companion start it by themselves. Ctrl+C shuts it down.

### `workspace update [--check | --rollback | --force | --auto auto|notify|off]`

Updates Workspace and your brains, and repairs what is needed.

**When:** When there is a new version or something stopped working.

_also: `actualizar`, `up`_

**Examples:**

    workspace update --rollback
    workspace update --auto notify

> It changes things on this machine.

### `workspace version`

Shows your version, your last update and what's new.

**When:** To know what you have, or when asking for help.

### `workspace migrate [--run | --pending | --offer <id> | --decline <id>]`

Shows and applies the adjustments each update brings.

**When:** If the doctor says an adjustment is pending or failed.

_also: `migrar`_

**Examples:**

    workspace migrate --run

### `workspace new-system [on | off]`

Turns the new system on or off: Workspace hooks, MCP and skills per session in your engines.

**When:** If you want your engines to open as before, or to go back to the new system.

_also: `sistema-nuevo`_

**Examples:**

    workspace new-system off
    workspace new-system on

### `workspace doctor [--check | --remote | --bundle]`

Checks that everything is fine; without --check it also repairs. --bundle builds a diagnostic ZIP without personal data to ask for help.

**When:** If something looks off. --check only looks, changes nothing.

_also: `doc`_

**Examples:**

    workspace doctor --check
    workspace doctor --bundle

### `workspace repair`

Re-prepares the connections of each brain.

**When:** If an agent opens but does not remember or save.

_also: `reparar`, `fix`_

### `workspace metrics [status | health | import | export --json <file> | delete --mine | off | on]`

Local log of your agents' performance: status, health, import the history, export aggregates, delete yours or turn it off.

**When:** To see what is recorded, or to share only totals without your conversation.

_also: `metricas`_

**Examples:**

    workspace metrics importar
    workspace metrics borrar --mio

### `workspace keys [status | audit] [--json]`

Your Workspace keys: where each one comes from (your system, the keychain or the file) and an audit for plain-text leftovers. Never shows a value.

**When:** To know where a key ended up, or to check that none is left in the open.

_also: `llaves`, `secretos`, `secrets`_

**Examples:**

    workspace keys auditar

### `workspace dev-setup`

Checks whether this machine is ready to contribute to Workspace.

**When:** If you are going to code on Workspace.

_also: `configurar-desarrollo`_

### `workspace migrate-legacy [--apply | --retire | --rollback <backup>]`

Migrates or retires the previous Workspace install, with a backup.

**When:** Only if you came from the previous version (under the old name).

_also: `migrar-legado`_

### `workspace uninstall [--dry-run | --no-backup | --keep-folder | --clean-all]`

Uninstalls Workspace from this machine (your brains stay).

**When:** If you will no longer use it here.

_also: `desinstalar`, `remove`_

> It changes things on this machine.

### `workspace commands [--json | --markdown | --check]`

With nothing else, opens the hub in Help › Commands; --json for agents, --markdown for the manual.

**When:** When you want to see or export every command.

_also: `comandos`_

**Examples:**

    workspace commands --json

### `workspace help`

Shows the list of commands in the terminal.

**When:** When you do not remember a command.

_also: `ayuda`, `--help`, `-h`_

### `workspace --banner`

Prints the hub without animation (static, non-interactive view).

**When:** For screenshots or keyboard-less terminals.
