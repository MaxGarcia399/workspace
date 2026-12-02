#!/usr/bin/env python3
"""WORKSPACE · escritorio/visible — si la bolita de Workspace Compañero se ve o no (contrato C3).

Un solo archivo, <estado>/escritorio/visible.json (la misma carpeta de app.pid, grande.json, lugar.json…):

    {"cambio": "2026-11-28T12:34:56-06:00", "visible": true}

  · `visible`: true = la bolita se ve; false = escondida (la app sigue abierta, su atajo la trae: ⌥ Espacio en la Mac,
    Ctrl+Alt+Espacio en Windows).
  · `cambio`: cuándo se escribió (ISO-8601, hora local con su zona).
Lo escriben `abrir.py mostrar|ocultar`, el botón del hub y la app (cuando su atajo la vuelve a mostrar); gana la
última escritura. Lo vigilan la app de la Mac y la cáscara de Windows (escritorio/win/companero_win.py). La app lo vigila y lo aplica. Se escribe de un golpe (un temporal en la misma carpeta y
`os.replace`; en Windows, con reintentos si alguien lo tiene abierto), con permisos 0600.

El estado que se dice: «visible», «oculto» o «apagado» (la app no corre: su app.pid no vive, igual que lo mira
`abrir.py cerrar`). Sin archivo y con la app abierta, «visible» (así abre la app).

Aquí NO hay nada de la pantalla: ni captura, ni Accesibilidad, ni procesos. Solo un archivo y un pid (lo cuida una
prueba). Abrir la app cuando está apagada lo hace quien llama (abrir.abrir), por `abrir_fn`. Stdlib."""
import datetime
import json
import os
import sys
import tempfile
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
import paths  # noqa: E402

ARCHIVO = "visible.json"
#: El pid que anota la app al arrancar (el mismo que leen abrir.pid_abierto y `abrir.py cerrar`).
ARCHIVO_PID = "app.pid"
VISIBLE, OCULTO, APAGADO = "visible", "oculto", "apagado"
ESTADOS = (VISIBLE, OCULTO, APAGADO)
#: En un sistema sin la app de escritorio (Linux): lo que se dice, y la CLI sale con error.
NO_DISPONIBLE = ("Workspace Compañero todavía no está disponible en este sistema: por ahora es para la Mac y Windows. "
                 "Mientras, tu agente está en el hub.")
#: Su atajo en cada sistema (en Windows, Alt+Espacio es del sistema: el suyo es Ctrl+Alt+Espacio).
ATAJO_MAC, ATAJO_WINDOWS = "⌥ Espacio", "Ctrl+Alt+Espacio"
#: Cuántas veces (y cada cuánto, s) se reintenta en Windows si visible.json está abierto por otro programa.
REINTENTOS, ESPERA_S = 8, 0.05


def _es_windows():
    return os.name == "nt"


def _webview2():
    """(¿puede?, detalle) de la cáscara de Windows: el WebView2 que trae Windows (escritorio/win/abrir_win.puede)."""
    try:
        from escritorio.win import abrir_win
        return abrir_win.puede()
    except Exception as e:               # (un registro raro no tumba el hub)
        return False, str(e)


def disponible():
    """¿Hay app de escritorio en este sistema? En la Mac, sí; en Windows, si trae el WebView2 de Microsoft (Windows 11
    lo trae; en Windows 10 llega con Edge)."""
    if sys.platform == "darwin":
        return True
    return _es_windows() and bool(_webview2()[0])


def texto_no_disponible():
    """Por qué no hay Compañero aquí, en una línea."""
    if _es_windows():
        ok, detalle = _webview2()
        if not ok:
            return detalle
    return NO_DISPONIBLE


def atajo():
    """El atajo que lo llama en ESTE sistema."""
    return ATAJO_WINDOWS if _es_windows() else ATAJO_MAC


def carpeta():
    """<estado>/escritorio: donde vive todo lo del monito (= abrir.carpeta())."""
    return os.path.join(paths.state_dir(), "escritorio")


def ruta(base=None):
    return os.path.join(base or carpeta(), ARCHIVO)


def ahora_iso():
    return datetime.datetime.now().astimezone().isoformat(timespec="seconds")


def leer(base=None):
    """→ {"visible": bool, "cambio": str} o None (no hay archivo, o no se entiende)."""
    try:
        with open(ruta(base), encoding="utf-8") as fh:
            d = json.load(fh)
    except (OSError, ValueError):
        return None
    if not isinstance(d, dict) or not isinstance(d.get("visible"), bool):
        return None
    return {"visible": d["visible"], "cambio": str(d.get("cambio") or "")}


def escribir(visible, base=None, cambio=None):
    """visible.json de un golpe: un temporal en la MISMA carpeta (0600) y os.replace. En Windows, si el archivo está
    abierto por otro (la app leyéndolo), os.replace falla con PermissionError: se reintenta unas veces. → lo escrito.
    Si no se pudo, OSError (y el temporal no se queda)."""
    base = base or carpeta()
    d = {"visible": bool(visible), "cambio": cambio or ahora_iso()}
    datos = json.dumps(d, ensure_ascii=False, sort_keys=True).encode("utf-8")
    os.makedirs(base, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".visible.", suffix=".tmp", dir=base)      # (mkstemp: ya es 0600)
    try:
        with os.fdopen(fd, "wb") as fh:
            fh.write(datos)
        for i in range(REINTENTOS):
            try:
                os.replace(tmp, ruta(base))
                break
            except PermissionError:
                if not _es_windows() or i == REINTENTOS - 1:
                    raise
                time.sleep(ESPERA_S)
    except BaseException:
        try:
            os.remove(tmp)
        except OSError:
            pass
        raise
    return d


def _vivo(pid):
    """Por control/hijos.vivo (en Windows nunca os.kill(pid, 0): ahí es un Ctrl+C a la consola)."""
    try:
        from control import hijos
    except ImportError:
        return False
    return bool(hijos.vivo(pid))


def pid_abierto(base=None):
    """El pid de la app que corre (su app.pid, si vive), o 0. Lo mismo que abrir.pid_abierto."""
    try:
        with open(os.path.join(base or carpeta(), ARCHIVO_PID), encoding="utf-8") as fh:
            pid = int(fh.read().strip() or 0)
    except (OSError, ValueError):
        return 0
    return pid if pid > 0 and _vivo(pid) else 0


def _corre(base, pid_fn):
    """¿La app corre? `pid_fn()` (sin argumentos: abrir.pid_abierto, o el de una prueba) o pid_abierto(base). En
    Windows, sin `pid_fn` ni otra carpeta, el de su cáscara (que además mira que su ventana exista)."""
    if pid_fn is None and base is None and _es_windows():
        try:
            from escritorio.win import abrir_win
            pid_fn = abrir_win.pid_abierto
        except Exception:
            pid_fn = None
    return bool(pid_fn() if pid_fn else pid_abierto(base))


def estado(base=None, pid_fn=None):
    """«visible», «oculto» o «apagado»; None si en este sistema no hay app de escritorio. `pid_fn`: cómo se sabe si
    la app corre (por omisión, pid_abierto)."""
    if not disponible():
        return None
    if not _corre(base, pid_fn):
        return APAGADO
    d = leer(base)
    return OCULTO if d is not None and d["visible"] is False else VISIBLE


def _no_disponible():
    return {"rc": 2, "estado": None, "texto": texto_no_disponible()}


def mostrar(abrir_fn=None, base=None, pid_fn=None):
    """La bolita, a la vista: visible.json = true y, si la app no corre, `abrir_fn()` la abre (abrir.abrir: compila
    si hace falta; → su código). → {"rc", "estado", "texto"} (y "abrio": True si llamó a `abrir_fn`)."""
    if not disponible():
        return _no_disponible()
    try:
        escribir(True, base)
    except OSError as e:
        return {"rc": 1, "estado": estado(base, pid_fn), "texto": "No pude anotar que se vea (%s)." % e}
    if _corre(base, pid_fn):
        return {"rc": 0, "estado": VISIBLE, "texto": "Listo: tu Compañero ya se ve (%s también lo guarda)." % atajo()}
    if abrir_fn is None:
        return {"rc": 1, "estado": APAGADO, "texto": "Workspace Compañero no está abierto."}
    rc = abrir_fn()
    return {"rc": rc, "estado": estado(base, pid_fn) if rc == 0 else APAGADO, "abrio": True,
            "texto": "Abrí tu Compañero: está en la esquina." if rc == 0 else "No pude abrir Workspace Compañero."}


def ocultar(base=None, pid_fn=None):
    """La bolita, escondida: visible.json = false. No cierra la app (para eso, `abrir.py cerrar`).
    → {"rc", "estado", "texto"}."""
    if not disponible():
        return _no_disponible()
    try:
        escribir(False, base)
    except OSError as e:
        return {"rc": 1, "estado": estado(base, pid_fn), "texto": "No pude anotar que se esconda (%s)." % e}
    if _corre(base, pid_fn):
        return {"rc": 0, "estado": OCULTO, "texto": "Listo: escondí tu Compañero. Sigue abierto: %s lo trae." % atajo()}
    return {"rc": 0, "estado": APAGADO,
            "texto": "Workspace Compañero no está abierto: quedó anotado que su bolita no se vea."}


def alternar(abrir_fn=None, base=None, pid_fn=None, actual=None):
    """El botón del hub: visible → se esconde; oculto o apagado → se ve (apagado: además se abre, con `abrir_fn`).
    `actual`: el estado que viste (si no, se mira). → {"rc", "estado", "texto"}."""
    actual = actual or estado(base, pid_fn)
    if actual is None:
        return _no_disponible()
    if actual == VISIBLE:
        return ocultar(base, pid_fn)
    return mostrar(abrir_fn, base, pid_fn)
