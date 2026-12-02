"""AUTOMÁTICA: el chat del hub queda en pausa (30-nov): cada agente se abre con su CLI oficial, por sesiones.

El hub ya no le habla a los agentes por la capa de control (ACP, `claude -p --resume`, `codex app-server`,
`opencode serve`): Enter (y las demás puertas) abre sus sesiones (S-1) con su programa oficial y el motor elegido. El
servidor local contesta 409 a las escrituras de esa conversación (canal «navegador») y su foto ya no abre conectores.
Workspace Compañero (sus canales escritorio y escritorio-trabajo) sigue igual.

Qué hace, una vez y solo en una máquina que usó el chat (una conversación del hub guardada en alguno de sus cerebros:
STATE/sessions/<socio>/historial/navegador.eventos.jsonl, o el navegador.json de antes):

  1. Deja <estado>/hub/chat_en_pausa.json para que el hub lo diga UNA vez, en una línea (hub_directo
     .aviso_chat_en_pausa): lo platicado sigue guardado; con Claude Code y OpenCode se retoma en su lista de sesiones.
  2. Cierra lo que el chat dejó abierto. Lo que le habla a los motores vive en el servidor local (un proceso aparte):
     si el de esta instalación sigue con el código de antes y está ocupado POR EL CHAT (un turno a medias, un permiso
     esperándote), ya nadie lo podría terminar desde el hub de hoy, y el relevo de siempre (localhost_fondo.renovar)
     esperaría para siempre. Entonces se le pide «Apagar» (/api/apagar): ese servidor, con su pagina_v2.apagar_todo,
     guarda lo que esperaba tu permiso (guardar_interrumpidos: el agente lo sabrá al volver) y cierra sus conectores y
     los servidores que prendió (cerrar_servidores). El siguiente hub (o el Compañero) prende el de hoy.
     No se toca si está libre (lo renuevan `workspace update` y el hub, con el mismo «Apagar»), si el Compañero está a
     media respuesta o tiene un encargo sin terminar (su conversación de trabajo: los `encargos` de su foto,
     localhost_fondo._foto_ocupada), si lo ocupa otra cosa (crear un agente) o si no se puede saber.
     «Éxito comprobado»: si tras la espera sigue respondiendo (localhost_fondo._apagar → False), no se dice que se
     apagó. Tampoco se falla (revisión r2: un fallo «conocido» frenaba las migraciones siguientes): queda «apagado
     pendiente» (<estado>/hub/chat_apagado_pendiente.json, con la huella de ese servidor) y lo reintentan solos el hub
     al abrir y el siguiente servidor al nacer (localhost_fondo.reintentar_apagado_pendiente: solo si sigue siendo ese
     servidor, de antes y ocupado solo por el chat; si se fue o quedó libre, se olvida).

Idempotente: el aviso se deja una vez (si ya está, no se reescribe) y un servidor ya renovado no se toca. Nada de tus
conversaciones se borra ni se mueve. Deshacer: no hace falta (el chat solo se prende en una copia de desarrollo:
WORKSPACE_HUB_CHAT=1).
"""
import glob
import os
import time

TITLE = {"es": "El chat del hub queda en pausa: cada agente se abre en su programa oficial (lo platicado sigue guardado)",
         "en": "The hub chat is on pause: each agent opens in its official program (what you talked about is kept)"}
KIND = "auto"
MID = "202611301200_chat_del_hub_en_pausa"

#: Dónde el hub lo lee (hub_directo.ARCHIVO_CHAT_EN_PAUSA, en <estado>/hub).
ARCHIVO = "chat_en_pausa.json"
#: Los historiales de la conversación del chat (localhost_web._eventos_path y el de antes, _historial_path).
HISTORIALES = ("navegador.eventos.jsonl", "navegador.json")
#: (las pruebas: uno de mentira con vivo, _de_aqui, _pedir_json, ocupada_en, _foto_ocupada y _apagar)
FONDO = None


def _fondo():
    if FONDO is not None:
        return FONDO
    import localhost_fondo
    return localhost_fondo


def _platico(ctx):
    """¿Algún cerebro de esta máquina guarda una conversación del chat del hub?"""
    for _nombre, brain in ctx.brains():
        for h in HISTORIALES:
            for ruta in glob.glob(os.path.join(brain, "STATE", "sessions", "*", "historial", h)):
                try:
                    if os.path.getsize(ruta) > 0:
                        return True
                except OSError:
                    continue
    return False


def needed(ctx):
    return _platico(ctx)


def _ruta(ctx):
    return os.path.join(ctx.state_dir, "hub", ARCHIVO)


def _dejar_aviso(ctx):
    """La marca para el hub. «Archivos compartidos» (Greptile 1.4): bajo el candado entre procesos con que el hub la
    lee y la marca vista (hub_directo.aviso_chat_en_pausa) y con el guardado común (estado_json.escribir: un temporal
    único, nunca uno fijo). Una que ya está y se entiende (también con BOM) no se reescribe; una dañada no cuenta como
    dejada (Greptile 1.5, «Ilegible no es vacío»): se aparta (`chat_en_pausa.json.corrupt-…`, sin borrarla), se dice y
    se deja una nueva. → True si la dejó."""
    from arquitectura import estado_json
    from olock import file_lock
    ruta = _ruta(ctx)
    with file_lock(ruta):
        if os.path.exists(ruta):
            try:
                estado_json.leer(ruta, apartar=True)
                return False
            except ValueError as e:                     # ya quedó aparte (y lo dijo en stderr)
                ctx.log(str(e))
        estado_json.escribir(ruta, {"desde": time.strftime("%Y-%m-%dT%H:%M:%S"), "visto": False})
    return True


def ocupado_por_el_chat(F, d):
    """¿El servidor anotado `d` está ocupado SOLO por el chat del hub? (localhost_fondo.ocupado_por_el_chat, con las
    preguntas de `F`) → True · False · None."""
    import localhost_fondo
    return localhost_fondo.ocupado_por_el_chat(d, F)


def _ruta_pendiente(ctx):
    import localhost_fondo
    return os.path.join(ctx.state_dir, "hub", localhost_fondo.APAGADO_PENDIENTE)


def _cerrar_el_de_antes(ctx):
    F = _fondo()
    try:
        d, como = F.vivo()
    except Exception:
        return ""
    if como != "viejo" or not d or not F._de_aqui(d):
        return ""
    if ocupado_por_el_chat(F, d) is not True:
        return ""
    if ctx.dry_run:
        return "apagaría el servidor local de antes"
    if not F._apagar(d):
        # «Éxito comprobado» (Greptile 1.6): sigue respondiendo, y no se anuncia un apagado que no pasó. Revisión r2
        # (P1-2): tampoco se falla (frenaría las migraciones siguientes hasta `workspace doctor`): queda «apagado
        # pendiente» y lo reintentan solos el hub al abrir y el siguiente servidor al nacer
        # (localhost_fondo.reintentar_apagado_pendiente).
        import localhost_fondo
        localhost_fondo.dejar_apagado_pendiente(d, _ruta_pendiente(ctx))
        return ("el servidor local de antes no se apagó todavía (sigue respondiendo): Workspace lo reintenta solo al "
                "abrir el hub")
    try:
        os.remove(_ruta_pendiente(ctx))         # (uno que había quedado pendiente ya no lo está)
    except OSError:
        pass
    return "apagué el servidor local de antes (guardó lo que esperaba tu permiso y cerró sus conectores)"


def run(ctx):
    if not ctx.dry_run and _dejar_aviso(ctx):
        ctx.log("el hub lo dirá una vez")
    hecho = _cerrar_el_de_antes(ctx)
    if hecho:
        ctx.log(hecho)
