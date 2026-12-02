# Contrato del puente del Compañero (C0–C2, plan v3)

El puente (`escritorio/puente.py` → `escritorio/cliente.Puente`) habla con la app por líneas de JSON. Por stdin llegan las **ops** (`{"op": …}`) y por stdout salen los **eventos** (`{"t": …}`). El puente reenvía cada op a `/api/v2` siempre con `canal: "escritorio"`. Este documento cubre las ops de entregas, encargos y motor, y los cambios de esta ronda. Las de la plática (`mandar`, `elegir`, `contexto`, `abrir`, `adjuntar`) siguen como se describen en `puente.py`.

## Canales (C0)

| canal | qué es | quién lo nombra |
|---|---|---|
| `navegador` | la conversación directa del CLI (hub, ACP) | **nunca** el Compañero |
| `escritorio` | la plática del Compañero | el puente, en cada petición |
| `escritorio-trabajo` | donde corren los encargos del Compañero (pestaña oculta, sin manos) | solo dentro de un `origen_conv`, y en `historial` para leerla |

- Un canal fuera de esta tabla es un error y nunca se toma por `navegador`:
  - como `canal` de una ruta da **400**;
  - dentro de un `origen_conv` da **409 sin_origen**.
- **Nada del Compañero entra a `navegador`.** Se quitaron la op `seguir`, la op `ver_pagina`, la ruta `/api/v2/seguir` y `prefs["del_escritorio"]`. Las dos ops ya no hacen nada y devuelven `false`.

## `origen_conv` (C1)

```json
{"canal": "escritorio" | "escritorio-trabajo" | "navegador", "agente": "<id>", "conv": "<wid>" | ""}
```

- **Lo pone la tarjeta, no el puente.** Si la UI no lo manda, el puente no lo inventa.
- **De dónde sale:**
  - el encargo: `encargo.origen_conv`;
  - la plática: `historial.origen_conv`, o el evento `origen`;
  - una entrega de un encargo: `entregas.lista[i].origen_conv`.
- **Cómo se valida:** `conv` es opcional, pero si viene tiene que ser el wid actual de esa conversación. Si no lo es, da `sin_origen`.
- **`heredado: true`:** marca un encargo de antes de 0.10.x que corre en `navegador`. La UI lo devuelve tal cual; el servidor vuelve a calcularlo.

**Adónde va lo nuevo que pides:**

| desde | va a |
|---|---|
| un encargo nuevo, reintentar, o «Pedir cambios» de cualquier tarjeta (también de una nacida en la plática) | `escritorio-trabajo`. Lo largo nunca corre en la plática: ahí están las manos de la pantalla |
| algo de antes (`navegador`) pedido desde el Compañero | `escritorio-trabajo` |
| `pasar` | `escritorio-trabajo` del agente destino; el origen pasa a ser el suyo |

El evento `encargo` y la tarjeta nueva traen el `origen_conv` del lugar donde **corre** el encargo. Su feedback vuelve ahí.

En `escritorio-trabajo`, cada turno va acotado al nivel de un encargo. Lo que le contestas a un encargo sale con el nivel de ese encargo, nunca con el de la página. Si no hay un encargo abierto, no sale.

Ahí pueden estar abiertos varios encargos del mismo agente (uno espera tu respuesta mientras otro trabaja):

- **Cada pregunta es de su encargo.** La instrucción de otro encargo no la contesta: la tarjeta sigue en `necesita` con su `pregunta` hasta que le contestas.
- **Tu respuesta lleva el id del encargo dueño de la pregunta.** Sale con el nivel de ESE encargo, nunca con el del más nuevo, y solo a él deja de esperarlo. Si espera su turno detrás de otro encargo, su tarjeta queda `en_cola` (no se da por terminada) y termina con el turno de tu respuesta.
- **«Parar» un encargo** saca de la cola su instrucción o su respuesta; lo del otro encargo no se toca.
- **Si el dueño ya terminó, o no se sabe de cuál encargo es** (un mensaje suelto con varios abiertos), no sale.

## Ops

| op | campos | origen | qué hace | evento |
|---|---|---|---|---|
| `encargar` | `agente`, `pedido`, `ref`, `titulo?`, `plantilla?`, `archivo?`, `base?`, `base_platica?` (solo `true` y con `base`: la propuso el agente en la plática; la página solo acepta una entrega de las conversaciones del Compañero, si no 403 `base_ajena`), `archivo_nombre?`, `archivo_datos?`, `comandos?`, `internet?`, `como_pagina?`, **`origen_conv`** (la propuesta que arma la app manda el de la plática de ese agente) | obligatorio | POST `/api/v2/encargar` | `encargo` `{agente, ref, ok, id, en_cola, carpeta, destino, origen_conv}` (dónde corre) o `{ok:false, texto, error?}` |
| `encargo` | `agente`, `id`, `accion`: `visto`\|`parar`\|`reintentar`, `origen_conv` | **solo para `reintentar`** | POST `/api/v2/encargo` | si sale bien, ninguno (lo cuenta la foto); si falla, `aviso` `{agente, id, accion, ok:false, texto, error?}` |
| `encargo_permiso` | `agente`, `id`, `decision`, **`origen_conv`** | obligatorio | POST `/api/v2/permiso`, solo a la conversación de ese encargo | si falla, `aviso` `{agente, id, ok:false, texto, error?}` |
| `encargo_responder` | `agente`, `id`, `texto`, **`origen_conv`** | obligatorio | POST `/api/v2/responder`, solo a la conversación de ese encargo. Un encargo que pregunta y termina su turno queda en `necesita` con su `pregunta` (no en `listo`) hasta que le contestas | igual que `encargo_permiso` |
| `pasar` | `agente` (de), `a`, `ref`, `ruta?`, `nota?`, `archivo_nombre?`, `archivo_datos?`, `comandos?`, `internet?`, **`origen_conv`** | obligatorio | POST `/api/v2/pasar` | `pasado` `{agente, a, ref, ok, id}` o `{ok:false, texto, error?}` |
| `motor` | `agente`, `motor` | — | POST `/api/v2/motor` con `canal: escritorio`. Cambia el motor del Compañero (su plática y su trabajo); el del CLI no cambia. Si el Compañero nunca eligió motor, usa el último de **su** plática o, si no hay, el del agente; nunca el que se eligió en el CLI | `motor` `{agente, motor, ok:true}` o `{agente, motor, ok:false, texto, error?}` |
| `historial` | `agente`, `canal?` (`escritorio-trabajo` para leer lo que hacen sus encargos) | — | GET `/api/v2/conversacion` | `historial` `{agente, turnos, origen_conv, conv}` en la plática (cada turno con `id`; los tuyos, con `cid`); `{…, canal: "escritorio-trabajo", origen_conv}` en su trabajo |
| `terminal` | `agente` | — | POST `/api/v2/terminal` con `canal: escritorio`. Enfoca la terminal abierta de **su** conversación; no abre ninguna y no toca la del CLI | si no hay una abierta, `aviso` `{grave:true, texto}` (409 `terminal_companero`) |

Las ops `permiso`, `responder` y `parar` de la plática van a `escritorio` con el canal del puente. No necesitan origen y lo ignoran si viene.

**Eventos que suma esta ronda:**

- `origen` `{agente, origen_conv}`: el origen de la plática. Sale cuando cambia.
- `respuesta.origen_conv`: va en las respuestas que traen archivos.
- `agentes[i].motor`: es el motor **del Compañero** (`motor_escritorio`) cuando la página lo dice.

## Un id por mensaje (1-dic)

Cada mensaje de la plática tiene un id. Con él la burbuja sabe qué ya pintó y no repite nada cuando vuelve a leer el
historial: al reconectarse, al cambiar de agente, al abrir o cerrar la ventana grande, al reabrir la app. Antes se empataba
por el texto de tu mensaje, y por eso salían mensajes y respuestas repetidos.

- **`mandar` y `responder` llevan `cid`.** Es el id que pone la burbuja (solo `A-Z a-z 0-9 - _`, de 4 a 64). Si no viene
  o no sirve, el puente pone uno suyo. En `mandar` viaja a la página local como el `cid` de `/api/v2/mandar`, y ella lo
  guarda como el `envio_id` de tu mensaje. En `responder`, la página local le pone el suyo (`rq-…`) y el puente lo empata
  por orden.
- **`historial`:** cada turno trae `id` (el de su evento en la página local). Tu mensaje trae además `cid`, su
  `envio_id`. Solo en la plática del Compañero: `/api/v2/conversacion` con canal `escritorio` trae `id` en cada turno y
  `envio_id` en los tuyos.
- **`respuesta`:** sale **una por mensaje**. Lo que mandas mientras trabaja va en fila y trae la suya, entera, cuando
  sale. Antes la de lo segundo se perdía o salía cortada. Cada respuesta dice de qué mensaje es:
  - `cid`: el id con que salió tu mensaje;
  - `tu`: lo que dijiste, como lo guardó la página local;
  - `yo`: el id de tu mensaje en la conversación;
  - `ids`: los ids de lo que contestó.
- **`parcial` lleva `cid`** cuando lo que va escribiendo contesta un mensaje que salió de este puente. La foto del
  Compañero (`/api/v2/vivo`, canal `escritorio`) dice `cid`: el mensaje que contesta ahora. Así lo nuevo de la fila no
  se escribe en el turno de antes. Si ya contesta lo que iba en fila, el puente da antes la respuesta de lo anterior.
- **`historial` trae la hora:** cada turno trae su `t`, sacada del `ts` de la página local.
- **La burbuja empata por esos ids.** Lo que el historial ya trae no se vuelve a pintar ni se vuelve a archivar. La
  respuesta a un mensaje que no salió de esa página (de la otra ventana, de antes de reabrir) trae tu mensaje (`tu`).
- **Un turno que ya corría al arrancar el puente** (la app se reabrió, o se reconectó, a media respuesta): el puente lo
  sigue desde tu último mensaje. Su `respuesta` llega igual, con el `cid` de ese mensaje, y sin el candado de las manos.

## Errores

| código (`error` en el evento) | HTTP | cuándo | qué hace la UI |
|---|---|---|---|
| `sin_origen` | 409 | Falta el origen, no tiene forma, es de otro agente, su `conv` ya no es la actual o su canal no se conoce. Con `datos.motivo = "de_antes"`, es una respuesta o un permiso desde el Compañero a un encargo de antes que corre en el CLI: se contesta en el CLI | Nada salió y nada se escribió. Muestra el `texto` y **conserva lo que escribiste** |
| `trabajando` | 409 | Cambiar el motor o el modelo mientras **esa** conversación está a medio turno. Es por canal: que el CLI trabaje no frena al Compañero, ni al revés. Si su trabajo está ocupado, toma el motor nuevo al quedar libre | Repetir después |
| (sin código) | 400 | Un `canal` desconocido, o campos sin forma | Muestra el `texto` |

`sin_origen` también sale sin pasar por la página: el puente emite el evento de la op con `ok:false`, `error:"sin_origen"` y no manda nada.
