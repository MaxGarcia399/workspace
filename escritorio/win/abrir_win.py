#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/abrir_win — abrir, cerrar y prender o apagar Workspace Compañero en Windows.

Viaja con Workspace (son archivos de Python: no se instala nada) y viene APAGADO: no se abre solo ni hace nada hasta
que lo prendes. El interruptor es un archivo en la carpeta de estado (<estado>/escritorio/encendido.json). Tu clic en
su botón del hub (Inicio › Compañero) cuenta como prenderlo: escritorio/abrir.abrir lo abre con `consentido`.

    python escritorio/abrir.py                 lo abre (si está prendido; si no, dice cómo prenderlo)
    python escritorio/abrir.py encender        lo prende y lo abre
    python escritorio/abrir.py apagar          lo cierra y lo apaga
    python escritorio/abrir.py cerrar          lo cierra (sigue prendido: se puede volver a abrir)
    python escritorio/abrir.py mostrar         su bolita a la vista (si no está abierto, lo prende y lo abre)
    python escritorio/abrir.py ocultar         su bolita escondida (sigue abierto: Ctrl+Alt+Espacio la trae)
    python escritorio/abrir.py estado          prendido o apagado, abierto o cerrado, y si esta PC puede (WebView2)

Para el hub y la página (el interruptor que verá el socio): `estado()` da todo en un dict; `encender()` y `apagar()`
hacen lo demás. `abrir_si_encendido()` es para llamarlo al prender la página: sin interruptor prendido no hace nada.
La lógica del interruptor corre en cualquier sistema (sus pruebas, en la Mac); abrir y cerrar, solo en Windows.
Stdlib."""
import os
import subprocess
import sys
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
ESCRITORIO = os.path.dirname(AQUI)
RAIZ = os.path.dirname(ESCRITORIO)
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
import paths  # noqa: E402
from escritorio.win import estado_win as EST  # noqa: E402
from escritorio.win import logica_win as LW  # noqa: E402

CASCARA = os.path.join(AQUI, "companero_win.py")
CLASE = "WorkspaceCompanero"
APAGADO = ("Workspace Compañero está apagado. Para prenderlo: python \"%s\" encender"
           % os.path.join(ESCRITORIO, "abrir.py"))
SIN_WEBVIEW2 = ("Esta PC no trae el WebView2 de Microsoft (Windows 11 lo trae; en Windows 10 llega con Edge). "
                "Sin él, Workspace Compañero no puede pintar su burbuja.")
SOLO_WINDOWS = "Esto es para Windows. En la Mac: python3 escritorio/abrir.py"


def carpeta():
    return os.path.join(paths.state_dir(), "escritorio")


def ruta_interruptor():
    return os.path.join(carpeta(), "encendido.json")


def ruta_pid():
    return os.path.join(carpeta(), "app.pid")


def _es_windows():
    return os.name == "nt"


# ── el interruptor (apagado de fábrica; se lee y se guarda con escritorio/win/estado_win) ──
def encendido(ruta=None):
    """Solo `{"encendido": true}` es prendido. Uno dañado se aparta, se avisa y cuenta como apagado."""
    d = EST.leer(ruta or ruta_interruptor())[0]
    return isinstance(d, dict) and d.get("encendido") is True


def poner_interruptor(si, ruta=None):
    """Lo prende o lo apaga (atomico.escribir; si no se pudo, OSError)."""
    EST.guardar(ruta or ruta_interruptor(), {"encendido": bool(si), "desde": time.strftime("%Y-%m-%dT%H:%M:%S")})
    return bool(si)


# ── abrir y cerrar (Windows) ──
def _w32():
    from escritorio.win import w32
    return w32


def pid_abierto():
    """El pid del Compañero que ya corre (con su ventana), o 0."""
    if not _es_windows():
        return 0
    w = _w32()
    pid = w.pid_de_archivo(ruta_pid())
    return pid if pid and w.ventana_de(pid, CLASE) else 0


def puede():
    """¿Esta PC puede? → (True, versión de WebView2) o (False, por qué)."""
    if not _es_windows():
        return False, SOLO_WINDOWS
    pv, dll = _w32().motor_webview2()
    return (True, pv) if pv else (False, SIN_WEBVIEW2)


def _python_sin_consola():
    return _w32().python_sin_consola()


def _a_la_vista():
    """Abrirlo «normal» lo trae a la vista aunque lo hayas escondido antes de cerrarlo (como en la Mac): visible.json."""
    try:
        from escritorio import visible as V
        V.escribir(True, carpeta())
    except OSError:
        pass


def abrir(extra=(), popen=subprocess.Popen, salida=sys.stdout, espera=8.0, consentido=False):
    """Abre la cáscara sin consola y suelta. `consentido`: lo pidió el socio con su clic (el botón del hub, `mostrar`):
    eso lo prende. → 0 abierto (o ya lo estaba), 1 no se pudo, 2 apagado o no es Windows."""
    if not _es_windows():
        salida.write(SOLO_WINDOWS + "\n")
        return 2
    if not consentido and not encendido():
        salida.write(APAGADO + "\n")
        return 2
    ok, detalle = puede()
    if not ok:
        salida.write(detalle + "\n")
        return 1
    if consentido and not encendido():
        poner_interruptor(True)
    if pid_abierto():
        salida.write("Workspace Compañero ya está abierto.\n")
        return 0
    _a_la_vista()
    # sin consola (pythonw) y suelto de quien lo abre, como todo proceso de fondo de Workspace (localhost_fondo):
    # CREATE_NO_WINDOW (si cae en python.exe, su consola va escondida y la heredan sus hijos) | CREATE_NEW_PROCESS_GROUP
    # (un Ctrl+C de quien lo abrió no lo apaga). Sin DETACHED_PROCESS: con él, Windows ignora CREATE_NO_WINDOW
    from localhost_fondo import LANZAR_FLAGS_WINDOWS
    popen([_python_sin_consola(), CASCARA] + list(extra), cwd=RAIZ, stdin=subprocess.DEVNULL,
          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=LANZAR_FLAGS_WINDOWS, close_fds=True)
    fin = time.monotonic() + espera
    while time.monotonic() < fin:
        if pid_abierto():
            salida.write("Workspace Compañero abierto (Ctrl+Alt+Espacio para llamarlo).\n")
            return 0
        time.sleep(0.2)
    salida.write("No pude abrir Workspace Compañero (mira %s).\n" % os.path.join(carpeta(), "cascara.log"))
    return 1


def _huella(pid):
    """(hora de inicio en FILETIME, ¿su programa es Python?) del proceso `pid`, o None si ya no vive. Si vive pero no se
    puede ver (o no se sabe), (None, False): no es la cáscara que se puede tocar, pero tampoco cuenta como cerrada. Si
    no se pudo leer su programa, (hora, None). La hora, con la función común (openclaw_gateway._identity); el programa,
    con localhost_fondo._es_python_windows."""
    import localhost_fondo
    import openclaw_gateway
    vivo, inicio = openclaw_gateway._identity(pid)
    if vivo is False:
        return None
    if not inicio:
        return None, False
    return inicio, localhost_fondo._es_python_windows(pid)


def _terminar(pid, inicio):
    """TerminateProcess sobre el MISMO handle en que se comprueba su hora de inicio (localhost_fondo._terminar_windows):
    un pid que Windows reusó entre medias no se toca. → True si Windows lo aceptó."""
    import localhost_fondo
    return localhost_fondo._terminar_windows(pid, inicio)


#: Revisión r2 de 3.6: lo que dice `cerrar()` cuando el proceso de app.pid vive pero no se puede comprobar si es ella.
NO_COMPROBADO = ("No pude comprobar si Workspace Compañero sigue abierto (pid %d): Windows no me deja ver ese proceso. "
                 "No lo toqué ni borré su registro; vuelve a intentarlo en un momento.\n")


def _cascara_de(pid, anotado_en):
    """→ (hora de inicio, "") si el proceso `pid` ES la cáscara que anotó app.pid (logica_win.es_la_cascara); (None, "")
    si NO lo es (ya no vive, no es Python o nació después de anotarse: Windows reusó el pid); (None, "no_se") si vive
    pero no se pudo comprobar (su hora o su programa no se dejan ver, o no se sabe cuándo se anotó): eso no es «no está
    abierto» (revisión r2 de 3.6)."""
    h = _huella(pid)
    if h is None:
        return None, ""
    inicio, de_python = h
    if not inicio:
        return None, "no_se"
    if de_python is False:
        return None, ""
    if de_python is None or anotado_en is None:
        return None, "no_se"
    return (inicio, "") if LW.es_la_cascara(inicio, de_python, anotado_en) else (None, "")


def _quitar_pid(w, pid):
    try:
        if w.pid_de_archivo(ruta_pid(), vivo=False) == pid:
            os.remove(ruta_pid())
    except OSError:
        pass


def cerrar(salida=sys.stdout, espera=6.0):
    """Le pide a la cáscara que se cierre (WM_CLOSE: apaga su puente y su WebView2); si no contesta, la termina.
    Antes comprueba que el pid de app.pid ES la cáscara (arrancó antes de anotarse y es Python): Windows reusa los pid, y
    un programa ajeno no se toca (su registro viejo se quita). Si vive pero no se puede comprobar, lo dice y sale con 1
    sin tocar nada (app.pid se queda). «Cerrado» solo si ya no vive; si sigue vivo (Windows no
    dejó terminarlo), app.pid se queda para las órdenes de después y sale con 1."""
    if not _es_windows():
        salida.write(SOLO_WINDOWS + "\n")
        return 2
    w = _w32()
    pid = w.pid_de_archivo(ruta_pid())
    if not pid:
        salida.write("Workspace Compañero no está abierto.\n")
        return 0
    try:
        anotado_en = os.path.getmtime(ruta_pid())
    except OSError:
        anotado_en = None
    inicio, duda = _cascara_de(pid, anotado_en)
    if not inicio:
        if duda:                                         # vive y no se pudo comprobar: ni se toca ni se borra su pid
            salida.write(NO_COMPROBADO % pid)
            return 1
        _quitar_pid(w, pid)
        salida.write("Workspace Compañero no está abierto.\n")
        return 0

    def sigue():                                         # (si no se sabe, sigue: nada de «cerrado» sin comprobarlo)
        h = _huella(pid)
        return h is not None and (h[0] is None or h[0] == inicio)

    h = w.ventana_de(pid, CLASE)
    if h:
        w.u32.PostMessageW(h, w.WM_CLOSE, 0, 0)
    fin = time.monotonic() + espera
    while time.monotonic() < fin and sigue():
        time.sleep(0.1)
    limpio = not sigue()
    if not limpio:
        _terminar(pid, inicio)
        fin = time.monotonic() + max(1.0, espera / 2.0)
        while time.monotonic() < fin and sigue():
            time.sleep(0.1)
        if sigue():
            salida.write("No pude cerrar Workspace Compañero: no contestó y Windows no dejó terminarlo "
                         "(sigue abierto, pid %d).\n" % pid)
            return 1
    _quitar_pid(w, pid)
    salida.write("Workspace Compañero cerrado.\n" if limpio else "Workspace Compañero no contestó: lo terminé.\n")
    return 0


def estado():
    ok, detalle = puede()
    return {"sistema": "windows" if _es_windows() else sys.platform, "encendido": encendido(),
            "abierto": bool(pid_abierto()), "puede": ok, "detalle": detalle}


def linea_estado(e=None):
    """«Workspace Compañero: prendido · abierto · visible · WebView2 158…» (una línea, sin signos que cp1252 no tenga)."""
    e = e or estado()
    from escritorio import visible as V
    vis = ""
    if e["abierto"]:
        d = V.leer(carpeta())
        vis = " · " + ("oculto" if d is not None and d["visible"] is False else "visible")
    return "Workspace Compañero: %s · %s%s · %s" % ("prendido" if e["encendido"] else "apagado",
                                                  "abierto" if e["abierto"] else "cerrado", vis,
                                                  ("WebView2 " + e["detalle"]) if e["puede"] else e["detalle"])


def decir_estado(salida=None):
    salida = salida or sys.stdout
    salida.write(linea_estado() + "\n")
    return 0


def mostrar(salida=None):
    """Su bolita a la vista (visible.json = true); si no está abierto, lo prende y lo abre (lo pediste tú)."""
    from escritorio import visible as V
    salida = salida or sys.stdout
    r = V.mostrar(abrir_fn=lambda: abrir(salida=salida, consentido=True), base=carpeta(), pid_fn=pid_abierto)
    if not r.get("abrio"):
        salida.write(r["texto"] + "\n")
    return r["rc"]


def ocultar(salida=None):
    """Su bolita escondida (visible.json = false). No lo cierra (eso es `cerrar`)."""
    from escritorio import visible as V
    salida = salida or sys.stdout
    r = V.ocultar(base=carpeta(), pid_fn=pid_abierto)
    salida.write(r["texto"] + "\n")
    return r["rc"]


def encender(salida=sys.stdout, **kw):
    poner_interruptor(True)
    return abrir(salida=salida, **kw)


def apagar(salida=sys.stdout):
    r = cerrar(salida=salida) if _es_windows() else 0
    poner_interruptor(False)
    salida.write("Workspace Compañero apagado.\n" if r == 0 else
                 "Workspace Compañero apagado (ya no se abre solo), pero sigue abierto.\n")
    return r


def abrir_si_encendido(**kw):
    """Para el arranque de la página o del hub: apagado (de fábrica) no hace nada ni dice nada."""
    if not _es_windows() or not encendido():
        return None
    import io
    return abrir(salida=io.StringIO(), **kw)


def main(argv):
    argv = list(argv)
    try:                                                             # (un tubo en cp1252 no revienta con lo que diga)
        import _utf8
        _utf8.harden()
    except ImportError:
        pass
    if argv[:1] in (["-h"], ["--help"], ["ayuda"]):
        print(__doc__)
        return 0
    if argv[:1] == ["encender"]:
        return encender()
    if argv[:1] == ["apagar"]:
        return apagar()
    if argv[:1] == ["cerrar"]:
        return cerrar()
    if argv[:1] == ["mostrar"]:
        return mostrar()
    if argv[:1] == ["ocultar"]:
        return ocultar()
    if argv[:1] == ["estado"]:
        return decir_estado()
    return abrir(extra=argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
