"""Escritorio · las fichas de los permisos de SU MOTOR (Monito ronda 2 · P5-a y P2-b), del lado del puente.

De la foto de la página (`fichas`: control/ausente.para_la_foto) al evento que la app del monito convierte en fichas:

    {"t": "fichas", "agente", "motor": "Claude Code",
     "esperan": [{"id", "clase", "dato", "opciones", "nota"}],     ← su motor espera tu clic (todos, no solo el primero)
     "despues": [{"id", "clase", "dato", "pedido"}],               ← quedaron para después (no estabas)
                                                                    (y "resto" en las que pasaban el tope)
     "interrumpidos": 2}                                           ← sin contestar por un reinicio de la página (E9)

`clase` y `dato` salen de lo ESTRUCTURADO del pedido (la herramienta y su entrada: control/base.que_permiso); el texto
de la ficha lo arma la app con su catálogo por clase. De aquí nunca sale una frase escrita por el agente: `dato` es el
dato del pedido (el comando, el archivo, la dirección), que la ficha enseña como dato, ENTERO hasta TOPE_DATO (el mismo
de la app); si traía más, `resto` dice cuántos caracteres más (la cajita lo dice y se puede aprobar igual).

Y lo que haces en una ficha que quedó para después: {"op": "permiso_despues", "agente", "ids", "decision"} →
/api/v2/permiso_despues (un pase de un solo uso para exactamente ese pedido y un mensaje nuevo). Stdlib."""
from urllib.parse import urlsplit

from control.base import TOPE_DATO

#: Las clases que la app conoce (su catálogo de frases). Lo que no reconoce es «otra».
CLASES = ("comando", "crear", "cambiar", "borrar", "leer", "buscar", "pagina", "internet", "otra")


def clase_y_dato(pm):
    """(clase, dato) de un pedido de la foto: {herramienta, detalle, archivo, que: {clase, comando, ruta, dato}}."""
    c, dato, _ = clase_dato_resto(pm)
    return c, dato


def _esquema(dato):
    """El esquema de una dirección («http», «https»…), en minúsculas; '' si no se puede leer como dirección."""
    try:
        return urlsplit(dato.strip()).scheme.lower()
    except ValueError:
        return ""


def clase_dato_resto(pm):
    """(clase, dato, resto): el dato que enseña su ficha (el comando, el archivo o, de lo demás, el `dato` de
    que_permiso: lo que busca, la dirección, y de una herramienta que la app no conoce su nombre Y lo que manda), en un
    renglón y hasta TOPE_DATO; `resto`, cuántos caracteres más traía (0 si cupo entero). Una dirección (http, https) es
    «pagina»; lo demás de internet, «internet»: también una dirección mal formada (Greptile 2.1: `http://[::1` hace que
    urlsplit lance ValueError, que terminaba el hilo del puente que escucha las novedades de todos los agentes)."""
    pm = pm if isinstance(pm, dict) else {}
    que = pm.get("que") if isinstance(pm.get("que"), dict) else {}
    c = str(que.get("clase") or "otra")
    if c == "comando":
        dato = str(que.get("comando") or "")
    elif c in ("crear", "cambiar", "borrar", "leer"):
        dato = str(que.get("ruta") or pm.get("archivo") or "")
    else:
        dato = str(que.get("dato") or "")
    if c == "web":
        c = "pagina" if _esquema(dato) in ("http", "https") else "internet"
    if c not in CLASES:
        c = "otra"
    plano = " ".join(dato.split())
    try:
        resto = max(0, int(que.get("resto") or 0))
    except (TypeError, ValueError):
        resto = 0
    return c, plano[:TOPE_DATO], resto + max(0, len(plano) - TOPE_DATO)


def evento(aid, fichas, motor="", decididos=None, palabras=None):
    """El evento «fichas» de un agente. `palabras(pm)`: cliente.evento_permiso (sus opciones del monito y su nota de
    grupo); `decididos`: los que ya contestaste aquí (la foto tarda en enterarse)."""
    fichas = fichas if isinstance(fichas, dict) else {}
    ya = decididos or {}
    esperan = []
    for pm in fichas.get("esperan") or []:
        if not isinstance(pm, dict) or not pm.get("id") or pm["id"] in ya:
            continue
        c, dato, resto = clase_dato_resto(pm)
        ops, nota = ["permitir", "negar"], ""
        if palabras is not None:
            try:
                ev = palabras(pm)
                ops = [o for o in ev.get("opciones") or [] if o in ("permitir", "permitir_turno", "negar")] or ops
                nota = str((ev.get("grupo") or {}).get("nota") or "")[:240]
            except Exception:
                pass
        esperan.append({"id": str(pm["id"]), "clase": c, "dato": dato, "opciones": ops, "nota": nota})
        if resto:
            esperan[-1]["resto"] = resto
    despues = []
    for pm in fichas.get("despues") or []:
        if not isinstance(pm, dict) or not pm.get("id"):
            continue
        c, dato, resto = clase_dato_resto(pm)
        despues.append({"id": str(pm["id"]), "clase": c, "dato": dato, "pedido": float(pm.get("pedido") or 0)})
        if resto:
            despues[-1]["resto"] = resto
    try:
        cortados = max(0, min(99, int(fichas.get("interrumpidos") or 0)))
    except (TypeError, ValueError):
        cortados = 0
    return {"t": "fichas", "agente": aid, "motor": str(motor or ""), "esperan": esperan, "despues": despues,
            "interrumpidos": cortados}


def op_despues(puente, aid, op):
    """«Permitir y seguir» (o «No») de fichas que quedaron para después. → True si salió."""
    ids = [str(i) for i in (op.get("ids") or []) if isinstance(i, str) and i][:40]
    d = str(op.get("decision") or "")
    if not ids or d not in ("permitir", "negar"):
        return False
    marca = puente._marca(aid) if d == "permitir" else None
    puente.srv.post("/api/v2/permiso_despues", {"agente": aid, "ids": ids, "decision": d})
    if d == "permitir":                     # salió un mensaje nuevo a su conversación del monito: es un turno
        puente.turnos[aid] = {"marca": marca, "visto": False, "t": puente.reloj()}
        puente.dicho.setdefault(aid, {}).pop("parcial", None)
        puente._abrir_manos(aid)
    return True
