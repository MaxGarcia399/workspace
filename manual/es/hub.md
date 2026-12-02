# El hub y sus teclas

El **hub** es lo que ves al escribir `workspace`. Abre en **Inicio**: arriba, **Buscar**,
**Compañero** (en la Mac y en Windows), **Guía** y ✕; en medio, la tarjeta del agente elegido (su monito, su nombre y su
motor) con **Abrir** y **Sesiones**; abajo, una fila con las secciones. La primera vez que lo
abres sale una guía corta; la vuelves a ver con `?` o con **Guía**.

Cada agente se abre en su programa oficial (Claude Code, Codex…): **Abrir** te enseña sus sesiones
para empezar una nueva o seguir una de antes, con el motor que elegiste. El chat dentro del hub
quedó en pausa; lo que platicaste ahí sigue guardado (con Claude Code y OpenCode lo retomas en su
lista de sesiones).

Si todavía no tienes agentes, el hub abre con la tarjeta para agregar el primero.

<!-- Secciones y teclas verificadas contra hub_inicio.py (SECCIONES, SUBS) y
hub_secciones_r2.py (TECLAS). La prueba tests/test_manual_compat.py falla si cambian. -->

## Agregar un agente

**+ Agregar** abre la tarjeta para agregar un agente: uno nuevo, o uno que ya tienes («Ya tengo
un agente»). Está en Inicio, al pie de la lista de agentes, y en **Agentes**.
`workspace onboarding` abre el hub con esa tarjeta.

## Secciones

Desde Inicio, Tab llega a la fila de secciones; ← → cambia de sección, ↓ muestra sus partes y
Enter la abre. También las encuentras escribiendo su nombre.

| Sección | Qué hay |
|---|---|
| Agentes | Apariencia (la cara y el color de cada agente), Tono, Quién lo usa, Tablero y **+ Agregar** |
| Motores | cada motor de agentes y si está listo. «Iniciar sesión», «Instalar» y «Reparar» abren el programa oficial de ese motor en la terminal; al terminar vuelves a Motores |
| Skills | las skills de tus agentes |
| Calendario | tu agenda: agregas, cambias, marcas o quitas eventos |
| Ajustes | General (el idioma, entre otros), Apariencia (tema y fondo), Permisos, Usuarios, Uso, Actualizaciones (revisar, reparar o actualizar Workspace, con los pasos en vivo) y Conexiones (lo que Workspace conecta en cada motor) |
| Ayuda | Teclas, Comandos (lo que escribes en la terminal), Documentación (este manual) y Novedades |

Desde la terminal llegas directo: `workspace agentes` abre Agentes; `workspace tono`, Agentes ›
Tono; `workspace calendario`, Calendario; `workspace conexiones`, Ajustes › Conexiones; y
`workspace comandos`, Ayuda › Comandos. Con argumentos, esos comandos siguen en texto
([Comandos](comandos.md)).

## Teclas

La lista completa, según dónde estás, está en **Ayuda › Teclas** (o F1). Las de siempre:

| Tecla | Qué hace |
|---|---|
| Tab | otra área (Shift-Tab: la de antes) |
| ↑ ↓ ← → | moverte dentro del área |
| Enter | hacer lo enfocado |
| Esc | regresar un nivel |
| `q` | salir (fuera de la caja de escribir) |

En Inicio, ← → traen al agente de al lado y ↑ ↓ cambian su motor (se guarda solo). Enter abre
sus sesiones de su programa oficial, o hace lo que necesite su motor (por ejemplo, iniciar sesión).
La tecla `s` también abre sus sesiones. Las demás letras buscan un agente o una sección; `/` busca aunque
escribas `s` o `q`.

## Las cifras

Las cifras `1` … `9` abren directo las sesiones de ese agente, en el orden de tus agentes: el primero es `1`,
el segundo `2`, y así. Del décimo en adelante, usa las flechas o la búsqueda. `q` sale a tu
terminal.

## Tu Compañero

**Workspace Compañero** es la app de escritorio de Workspace, en la Mac y en Windows: un monito en
una esquina de tu pantalla con el que le pides cosas a tus agentes sin dejar lo que haces. Lleva sus
propias conversaciones (su historial, sus borradores, su motor y sus encargos), aparte de las de la
terminal: lo que le pides nunca entra a tu conversación de la terminal.

Arriba en Inicio, **Compañero · visible**, **· oculto** o **· apagado** dice cómo está. Un clic (o
Enter con el foco ahí) lo esconde si se ve, lo enseña si está escondido y, si está apagado, lo abre.
Lo mismo desde una terminal: `python3 escritorio/abrir.py mostrar`, `ocultar` o `estado` (en
Windows, `python`).

- **Fichas.** Los permisos de su motor y lo que te pregunta salen como fichas junto a él, del color
  de su agente y con un medidor de qué tan delicado es cada pedido. Se contestan con un clic;
  «Ver comando» enseña el comando entero. Nada se abre solo: el chat se abre cuando tú lo abres.
- **Encargos.** Cuando le pides un entregable, el agente te lo propone en una tarjeta y solo se
  encarga con tu clic. Mientras trabaja ves su avance; al terminar, la entrega se abre, se copia o
  se muestra en su carpeta. Si le pides un cambio, la versión nueva sale junto a la anterior.
- **Minichat y ventana grande.** ⤢ abre la ventana grande: tus agentes a la izquierda, la plática
  al centro y, a la derecha, lo que te espera, lo que está en proceso y tus entregas. Tus
  borradores pasan de una a otra.
- **Pizarra.** Para explicarte una idea (pasos, una lista, una comparación), el agente te la dibuja
  en una pizarra que puedes mover.
- **Voz, en la Mac.** Mantén ⌥ ⌘ (o el clic sobre el monito), habla y suelta: se manda, con 1.5 s
  para cancelar con Esc. Lo que dices se transcribe en tu Mac. ⌥ ⌘ necesita el permiso de
  Accesibilidad; sin él, mantén el clic sobre el monito. Para dictar sin mandar, usa el micrófono
  de la caja.
- **No mira tu pantalla.** Por ahora no mira ni señala lo que tienes enfrente, así que no te pide
  Grabación de pantalla.

| | Mac | Windows |
|---|---|---|
| Llamarlo | ⌥ Espacio | Ctrl+Alt+Espacio |
| Fichas, encargos, entregas, ventana grande y pizarra | ✅ | ✅ |
| Hablarle | ✅ con ⌥ ⌘ | ❌ todavía no |
| Vista rápida, «Mandar a…» y arrastrar una entrega | ✅ | ❌ todavía no |
| Qué necesita | macOS 14 o más nuevo y las herramientas de línea de comandos de Apple (`xcode-select --install`); la primera vez se arma y tarda un par de minutos | el WebView2 de Microsoft (lo trae Windows 11; en Windows 10 llega con Edge) |

En Linux todavía no hay Compañero. Workspace ya no tiene una versión en el navegador: lo usas aquí,
en el hub, y en tu Compañero.

## Revisión de skills visible

Viene apagada. En los ajustes de revisión de skills puedes elegir cuándo revisa el agente: al abrir la siguiente sesión, al cerrar o con botón. También eliges el motor: el de la sesión o uno fijo instalado. El booleano antiguo encendido conserva «al abrir» mientras no elijas otro modo. Hermes y OpenClaw solo usan el botón.

Antes de empezar ves una estimación de tokens; es aproximada, no una factura ni un tope de consumo del motor. Cada tanda tiene como máximo tres revisiones. Las sesiones pendientes de una misma pestaña se leen juntas; lo de más de siete días vence.

Con herdr se abre una pestaña sin quitarte el foco: el chat real a la izquierda y los pasos a la derecha. **Parar** deja pendiente lo que falta. El reporte del agente no cuenta como comprobación: el cierre debe comprobar la escritura en la sesión receptora. La pestaña cierra al acabar. Deshacer solo restaura archivos cuya escritura aparece en esa sesión y se niega si ya cambiaron después; los archivos nuevos se archivan. Si el motor no registra autoría suficiente, no se ofrece deshacer esos archivos.

Sin herdr, las revisiones usan la misma ventana, una tras otra. Ves el costo antes y puedes dejarlas para después. Ctrl+C para la tanda. También puedes usar `workspace revision ahora`; `workspace revision ver <tanda> [índice]` muestra el cambio y `workspace revision deshacer <tanda> [índice]` lo restaura (el índice empieza en 0).

La función debe seguir apagada para clientes hasta completar la prueba en vivo de los nueve motores.

Deshacer exige además reconstruir el contenido posterior a la escritura de la receptora; si no hay evidencia suficiente, no restaura y explica el motivo.
