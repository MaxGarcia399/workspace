#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/pizarra_win — la pizarra de explicaciones de Workspace Compañero en Windows (F3).

Lo mismo que la app de la Mac (escritorio/mac/…/Pizarra.swift y LogicaPizarra.swift) para la cáscara de Windows
(escritorio/win/companero_win.py):

  · El agente la pide con la herramienta `pizarra` (escritorio/manos_mcp.py → el puerto local de la cáscara,
    escritorio/win/servidor_win.py): solo la plantilla y el contenido. La cáscara no le cree: revisa la FORMA del pedido
    (`leer`), le pone el nombre, el color y la forma del agente DEL TURNO (los de sus fichas, nunca los que diga él) y lo
    manda a su página (escritorio/web/pizarra.html, la MISMA de la Mac), que valida con sus reglas, acomoda, mide y
    contesta cuánto mide. Con eso se le contesta al agente qué hizo («la partí en 3», «recorté…»), o que lo mande como
    texto al chat.
  · Es su propia ventana con su WebView2: siempre encima, sin marco, fuera de la barra de tareas, y NUNCA toma el foco
    (se pone sin activarse; sus botones se tocan igual). La página habla por window.webkit.messageHandlers.pizarra (como
    en la Mac): aquí se lo damos sobre el postMessage de WebView2. Fuera de la pizarra la ventana no existe (región
    redondeada, como la burbuja).
  · Sale cerca del monito, en un lugar libre (`elegir`: sin tapar el nido, la columna de sus globos, lo que la burbuja
    tiene a la vista ni sus fichas), del tamaño de su contenido (de 360 a 520 de ancho). Sin temporizador: «Sigue»,
    «Atrás», «Listo» y ✕ son de la página. Se arrastra de su cabecera (la página avisa; aquí se sigue al ratón).
  · «Retoma la pizarra»: la misma otra vez (o retomar=true) reaparece en el paso donde iba y donde la dejaste, mientras la
    plática siga (`Recuerdo`): solo en memoria.
  · Sigue el modo de Workspace (claro, oscuro o el del sistema; lo dice el puente con {"t": "tema"}); ☀/☾ lo cambia
    solo en esa pizarra.
  · No sale (y la que está se quita) con el Compañero escondido o en una llamada (el micrófono o la cámara en uso:
    `silencio`, lo que Windows anota para su aviso de privacidad). Sin permisos: solo explica.

Lo de arriba de `Pizarra` es pura cuenta: corre y se prueba también en la Mac (tests/test_escritorio_win_pizarra.py).
`Pizarra` y `silencio`, solo en Windows. Stdlib."""
import json
import os
import time

from escritorio.win import logica_win as LW
from escritorio.win import lugar as L

# ── el pedido (PedidoPizarra) ──
PLANTILLAS = ("pasos", "lista", "comparar", "antes_despues", "nota")
LLAVES = ("plantilla", "titulo", "pasos", "items", "izq", "der", "antes", "despues", "texto", "retomar")
#: Lo más que se acepta (una idea por pizarra; lo de más, la página lo recorta igual).
TOPE = 16000
#: Lo más que se espera a que la página la arme y la mida.
TOPE_MEDIDA = 8.0

NO_LLEGO = "No llegó una pizarra: falta la plantilla y su contenido. Mándalo como texto en el chat."
LARGA = "La pizarra es demasiado larga para mandarla: una idea por pizarra, con textos cortos."
NO_ENTENDI = "No entendí la pizarra. Mándalo como texto en el chat."
SIN_RETOMAR = "No hay una pizarra que retomar en esta plática: mándala otra vez con su plantilla y su contenido."
SIN_AGENTE = "No sé de qué agente es este turno: explícalo como texto en el chat."
TARDE = "La pizarra no se pudo armar a tiempo: explícalo como texto en el chat."
REEMPLAZADA = "Otra pizarra reemplazó a esta antes de salir."
NO_DIBUJADA = "No la pude dibujar. Mándalo como texto en el chat."
ESCONDIDA = "Compañero está escondido: no le puse la pizarra. Explícalo como texto en el chat."
EN_LLAMADA = "El socio está en una llamada: no le puse la pizarra. Explícalo como texto en el chat."
QUITADA_ESCONDER = "El socio escondió al Compañero: quité la pizarra. Si hace falta, explícalo como texto en el chat."
QUITADA_LLAMADA = ("El socio está en una llamada: quité la pizarra para que no salga en lo que comparte. Explícalo como "
                   "texto en el chat.")


def leer(args):
    """→ (lo que va a la página, ¿es «retomar»?, o la frase de por qué no)."""
    if not isinstance(args, dict):
        return None, False, NO_LLEGO
    if args.get("retomar") is True and len(args) == 1:
        return None, True, None
    if not args:
        return None, False, NO_LLEGO
    spec = {k: v for k, v in args.items() if k != "retomar"}
    extra = sorted(k for k in spec if k not in LLAVES)
    if extra:
        if spec.get("plantilla") not in PLANTILLAS:
            # una plantilla que no existe: la página dice que va como texto al chat (lo de más ni viaja)
            return {k: spec[k] for k in ("plantilla", "titulo") if k in spec}, False, None
        return None, False, ("pizarra solo lleva plantilla, titulo y su contenido: «%s» no (la app acomoda, mide y "
                             "colorea)." % extra[0])
    try:
        if len(json.dumps(spec, ensure_ascii=False).encode("utf-8")) > TOPE:
            return None, False, LARGA
    except (TypeError, ValueError):
        return None, False, NO_ENTENDI
    return spec, False, None


def llave(spec):
    """Su llave: el JSON con las llaves en orden (la misma pizarra, la misma llave: así «Retoma la pizarra» la halla).
    Sirve también para volver a armarla (de_llave): nada se guarda aparte."""
    try:
        return json.dumps(spec, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    except (TypeError, ValueError):
        return ""


def de_llave(s):
    try:
        d = json.loads(s)
    except (TypeError, ValueError):
        return None
    return d if isinstance(d, dict) else None


def modo(s):
    """El modo de Workspace como lo dice el puente: «claro», «oscuro» o, si no se sabe, «sistema»."""
    return s if s in ("claro", "oscuro") else "sistema"


# ── su tamaño (TamPizarra), en píxeles de CSS ──
#: El margen de su sombra, alrededor de la pizarra (#wsp en pizarra.css · MARGEN en 30_pizarra.js).
MARGEN = 16
ANCHO_MIN, ANCHO_MAX = 360, 520
#: El redondeo de la pizarra (.pz en pizarra.css): la región de la ventana es justo eso.
RADIO = 18


def _num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and v == v and abs(v) != float("inf")


def ajustar(w, h, alto_visible):
    """Lo que pide la página (con su margen) → lo que mide la ventanita: de 360 a 520 de ancho (más su margen) y del
    alto de su contenido sin pasarse de la pantalla."""
    w = w if _num(w) else 0
    h = h if _num(h) else 0
    w = min(max(w, ANCHO_MIN + 2 * MARGEN), ANCHO_MAX + 2 * MARGEN)
    h = min(max(h, 120), max(120, alto_visible - 8))
    return int(-(-w // 1)), int(-(-h // 1))


def region(w, h, escala=1.0):
    """La región de la ventana (lo que existe): la pizarra, sin el margen de su sombra, con su redondeo. → las piezas de
    logica_win.piezas_region (en píxeles de verdad)."""
    return LW.piezas_region([[MARGEN, MARGEN, w - 2 * MARGEN, h - 2 * MARGEN]], [[RADIO] * 4], escala)


# ── dónde sale (LugarPizarra), con las coordenadas de Windows: (izquierda, arriba, derecha, abajo), la «y» hacia abajo,
#    en píxeles de verdad ──
SEPARA = 10
ORILLA = 6
#: Lo ancho del globo más ancho que le sale al nido (el de la respuesta: .wsm-globo en 10_escritorio.css).
ANCHO_GLOBO = 356


def _area(a, b):
    return L.encimado(a, b)


def _vale(r):
    return r[2] > r[0] and r[3] > r[1]


def meter(r, v, orilla=ORILLA):
    """Dentro de `v` (corriéndolo lo necesario)."""
    w, h = L.ancho(r), L.alto(r)
    a = (v[0] + orilla, v[1] + orilla, v[2] - orilla, v[3] - orilla)
    x = min(max(r[0], a[0]), max(a[0], a[2] - w))
    y = min(max(r[1], a[1]), max(a[1], a[3] - h))
    return (x, y, x + w, y + h)


def columna_globos(nido, panel, escala=1.0):
    """La columna donde le salen los globos al nido (la respuesta del agente, la barra): del ancho del globo (con su
    aire), del lado del nido que da a la burbuja, y del nido hasta el borde de la burbuja. Aunque ahora esté vacía, la
    respuesta sale ahí en cuanto el agente cierra su turno: la pizarra no se pone ahí."""
    w = L.esc(ANCHO_GLOBO + SEPARA, escala)
    cx_n, cx_p = (nido[0] + nido[2]) / 2.0, (panel[0] + panel[2]) / 2.0
    x = nido[2] - w if cx_n >= cx_p else nido[0]
    cy_n, cy_p = (nido[1] + nido[3]) / 2.0, (panel[1] + panel[3]) / 2.0
    y0, y1 = (min(panel[1], nido[1]), nido[3]) if cy_n >= cy_p else (nido[1], max(nido[3], panel[3]))
    return (int(x), int(y0), int(x + w), int(y1))


def junto(c, t, s):
    """Los cuatro lugares junto a `c`: a su izquierda (alineada abajo), arriba, a su derecha, abajo."""
    w, h = t
    return [(c[0] - s - w, c[3] - h, c[0] - s, c[3]),
            (c[2] - w, c[1] - s - h, c[2], c[1] - s),
            (c[2] + s, c[3] - h, c[2] + s + w, c[3]),
            (c[2] - w, c[3] + s, c[2], c[3] + s + h)]


def _union(a, b):
    return (min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3]))


def elegir(tam, cerca, evitar, ventana, visible, escala=1.0):
    """`cerca`: lo que se ve del monito (el nido, o la burbuja abierta); `evitar`: lo que nunca tapa (el nido, la
    columna de sus globos, lo que la burbuja tiene a la vista, sus fichas, la ventana grande); `ventana`: la ventana
    activa (la que explica), que no tapa si cabe; `visible`: la parte libre de esa pantalla. Primero junto al monito
    (y a lo suyo), luego junto a la ventana activa; el primero libre de todo; si no, libre de lo suyo (encima de la
    ventana, dentro de la pantalla); si nada está libre, el que menos tapa. Mismo caso, mismo lugar."""
    s = L.esc(SEPARA, escala)
    vale = [tuple(r) for r in evitar if r and _vale(r)]
    grupo = tuple(cerca)
    for r in vale:
        if _area((r[0] - 2 * s, r[1] - 2 * s, r[2] + 2 * s, r[3] + 2 * s), cerca) > 0:
            grupo = _union(grupo, r)
    lugares = junto(cerca, tam, s) + ([] if grupo == tuple(cerca) else junto(grupo, tam, s))
    w, h = tam
    if ventana and _vale(ventana):
        v = ventana
        lugares += [(v[2] + s, cerca[3] - h, v[2] + s + w, cerca[3]),
                    (v[0] - s - w, cerca[3] - h, v[0] - s, cerca[3]),
                    (cerca[2] - w, v[1] - s - h, cerca[2], v[1] - s),
                    (cerca[2] - w, v[3] + s, cerca[2], v[3] + s + h)]
    o = L.esc(ORILLA, escala)
    dentro = [meter(r, visible, o) for r in lugares]

    def libre(r, cosas):
        return not any(_area(r, x) > 0 for x in cosas)
    if ventana and _vale(ventana):
        for r in dentro:
            if libre(r, vale + [tuple(ventana)]):
                return r
    for r in dentro:
        if libre(r, vale):
            return r
    tapa = lambda r: sum(_area(r, x) for x in vale)                      # noqa: E731
    mejor = dentro[0]
    for r in dentro[1:]:
        if tapa(r) < tapa(mejor):
            mejor = r
    return mejor


def donde(origen, tam, visibles):
    """Donde la dejaste (la arrastraste): si se sigue viendo, ahí (metida a su pantalla); si esa pantalla ya no está, None."""
    if not origen or not visibles:
        return None
    r = (origen[0], origen[1], origen[0] + tam[0], origen[1] + tam[1])
    v = max(visibles, key=lambda t: _area(r, t))
    if _area(r, v) < 0.25 * tam[0] * tam[1]:
        return None
    return meter(r, v)


# ── lo que recuerda (RecuerdoPizarra): el paso donde iba cada una, SOLO en memoria ──
class Recuerdo:
    """«Mientras la plática siga abierta»: 2 horas desde la última vez que se vio o se tocó; a lo más 8."""
    VIGENCIA = 2 * 3600
    TOPE = 8

    def __init__(self):
        self.lista = []

    def _vale(self, u, ahora):
        return ahora - u["cuando"] < self.VIGENCIA

    def guardar(self, u):
        self.lista = [x for x in self.lista if not (x["agente"] == u["agente"] and x["llave"] == u["llave"])]
        self.lista.append(dict(u))
        self.lista = [x for x in self.lista if self._vale(x, u["cuando"])][-self.TOPE:]

    def buscar(self, agente, llave, ahora):
        for u in reversed(self.lista):
            if u["agente"] == agente and u["llave"] == llave and self._vale(u, ahora):
                return dict(u)
        return None

    def ultima(self, agente, ahora):
        for u in reversed(self.lista):
            if u["agente"] == agente and self._vale(u, ahora):
                return dict(u)
        return None

    def _cambiar(self, agente, llave, ahora, f):
        for u in reversed(self.lista):
            if u["agente"] == agente and u["llave"] == llave:
                f(u)
                u["cuando"] = ahora
                return

    def paso(self, i, agente, llave, ahora):
        self._cambiar(agente, llave, ahora, lambda u: u.update(paso=max(0, min(int(i), u["partes"] - 1))))

    def modo(self, m, agente, llave, ahora):
        self._cambiar(agente, llave, ahora, lambda u: u.update(modo=m if m in ("claro", "oscuro") else None))

    def lugar(self, origen, agente, llave, ahora):
        self._cambiar(agente, llave, ahora, lambda u: u.update(origen=(int(origen[0]), int(origen[1]))))

    def olvidar(self, agente):
        self.lista = [u for u in self.lista if u["agente"] != agente]


# ── lo que se le contesta al agente (RespuestaPizarra) ──
def puesta(titulo, partes, paso, avisos, retomada):
    cual = "la pizarra «%s»" % titulo if titulo else "la pizarra"
    if retomada:
        t = "Listo: volví a ponerle %s donde iba: %d de %d." % (cual, paso + 1, max(1, partes))
    else:
        t = "Listo: le puse %s junto al monito" % cual + (", en %d pizarras con «Sigue»." % partes if partes > 1 else ".")
    if avisos:
        t += " Lo que hizo la app: " + " ".join(avisos)
    return (t + " No caduca: él la avanza con «Sigue» y la quita con «Cerrar»; no hace nada en su PC. No le repitas en "
            "el chat lo que ya dice la pizarra.")


def de_medida(d):
    """Lo que dice su página al medirla ({op: 'medida', …}) → {ok, motivo, partes, paso, avisos, titulo, w, h}, limpio."""
    num = lambda k: float(d.get(k)) if _num(d.get(k)) else 0.0           # noqa: E731
    avisos = [str(a)[:240] for a in (d.get("avisos") if isinstance(d.get("avisos"), list) else []) if isinstance(a, str)][:8]
    return {"ok": d.get("ok") is True, "motivo": str(d.get("motivo") or NO_DIBUJADA)[:400],
            "partes": max(1, int(num("partes"))), "paso": max(0, int(num("paso"))), "avisos": avisos,
            "titulo": str(d.get("titulo") or "")[:120], "w": num("w"), "h": num("h")}


# ── la ventana (solo en Windows) ──
#: El canal de la Mac (window.webkit.messageHandlers.pizarra) sobre el de WebView2 y, en su cabecera (sin sus botones),
#: el aviso de que la tomaste para moverla (aquí se sigue al ratón: la región no deja que Windows la tome solo).
GUION = ("(function(){if(!window.chrome||!window.chrome.webview)return;"
         "window.webkit=window.webkit||{};window.webkit.messageHandlers=window.webkit.messageHandlers||{};"
         "window.webkit.messageHandlers.pizarra={postMessage:function(o){window.chrome.webview.postMessage(o);}};"
         "document.addEventListener('pointerdown',function(e){var t=e.target;"
         "if(e.button!==0||!t||!t.closest||!t.closest('.pzc')||t.closest('button'))return;"
         "e.preventDefault();window.chrome.webview.postMessage({op:'arrastrar'});},true);})();")
#: Las que se le contestan a la cáscara (lo que dice su página).
OPS = ("listo", "medida", "paso", "cerrar", "modo", "arrastrar")
TITULO = "Workspace Compañero · pizarra"


class Pizarra:
    """La pizarra. `c`: la cáscara (escritorio/win/companero_win.Companero)."""
    CLASE = "WorkspaceCompaneroPizarra"

    def __init__(self, c, html=None):
        self.c = c
        self.html = html or os.path.join(os.path.dirname(c.op["html"]), "pizarra.html")
        self.url = LW.url_pagina(self.html)
        self.hwnd = self.ctrl = self.web = None
        self.lista = False
        self.cola = []
        self.modo_ws = "sistema"
        self.recuerdo = Recuerdo()
        self.puesta_ = None                  # la que está a la vista: (agente, llave, id)
        self.espera = None                   # la que espera que su página la mida: {id, agente, llave, retomada, fin, hasta}
        self.n = 0
        self.arr = None                      # el arrastre: (ratón al empezar, la ventana al empezar)
        self.escala = 1.0
        self.marco_ = None                   # donde está (píxeles de verdad)
        self.ev = []                         # para las pruebas: lo que dijo su página

    # ── lo que se ve ──
    @property
    def visible(self):
        if not self.hwnd:
            return False
        from escritorio.win.w32 import u32
        return bool(u32.IsWindowVisible(self.hwnd))

    @property
    def ocupada(self):
        return bool(self.puesta_ or self.espera or self.visible)

    def marco(self):
        """Donde está la que está puesta (o None)."""
        return self.marco_ if self.puesta_ else None

    # ── armar (la primera vez que el agente la pide) ──
    def armar(self):
        import ctypes as C
        from escritorio.win import w32
        from escritorio.win.w32 import u32, g32, k32
        hinst = k32.GetModuleHandleW(None)
        self._proc = w32.WNDPROC(self.wndproc)
        cls = w32.WNDCLASSEX(cbSize=C.sizeof(w32.WNDCLASSEX), lpfnWndProc=self._proc, hInstance=hinst,
                             lpszClassName=self.CLASE, hbrBackground=g32.CreateSolidBrush(0x00241C1B),
                             hCursor=u32.LoadCursorW(None, C.c_void_p(32512)))       # IDC_ARROW
        if not u32.RegisterClassExW(C.byref(cls)):
            raise OSError("RegisterClassExW (pizarra): %d" % C.get_last_error())
        ex = w32.WS_EX_TOPMOST | w32.WS_EX_TOOLWINDOW | w32.WS_EX_NOACTIVATE
        w, h = L.esc(ANCHO_MAX + 2 * MARGEN, self.escala), L.esc(480, self.escala)
        x, y = self._lejos()
        self.hwnd = u32.CreateWindowExW(ex, self.CLASE, TITULO, w32.WS_POPUP, x, y, w, h, self.c.hwnd, None, hinst, None)
        if not self.hwnd:
            raise OSError("CreateWindowExW (pizarra): %d" % C.get_last_error())
        h_ = w32.Oido(w32.IID_CtrlHecho, [w32.HRESULT, C.c_void_p], self.al_controlador, "controlador (pizarra)")
        w32.com(self.c.env, 3, C.c_void_p, C.c_void_p)(self.hwnd, h_.ptr)   # CreateCoreWebView2Controller
        self.c.paso("pizarra_armada", hwnd=int(self.hwnd))

    def _lejos(self):
        """Mientras se arma (escondida), en su pantalla: donde nadie la ve hasta medirla."""
        ps = self.c.pantallas()
        t = ps[self.c.col["pantalla"]]["trabajo"] if ps else (0, 0, 800, 600)
        return t[0], t[1]

    def al_controlador(self, hr, ctrl):
        import ctypes as C
        from escritorio.win import w32
        if hr != 0 or not ctrl:
            w32.anotar("✗ el controlador de la pizarra no se creó: 0x%08X" % (hr & 0xFFFFFFFF))
            self._soltar(TARDE)
            return
        self.ctrl = w32.retener(ctrl)
        web = C.c_void_p()
        w32.com(self.ctrl, 25, C.POINTER(C.c_void_p))(C.byref(web))       # get_CoreWebView2
        self.web = web.value
        w32.com(self.ctrl, 6, w32.RECT)(w32.RECT(0, 0, *self._tam_ventana()))   # put_Bounds
        w32.com(self.ctrl, 4, C.c_int)(1)                                 # put_IsVisible
        self.rasterizar()
        c2 = C.c_void_p()
        try:                                                              # el fondo de la página, transparente
            w32.com(self.ctrl, 0, C.POINTER(w32.GUID), C.POINTER(C.c_void_p))(C.byref(w32.guid(w32.IID_Controller2)), C.byref(c2))
            w32.com(c2.value, 27, w32.COLOR)(w32.COLOR(0, 0, 0, 0))        # put_DefaultBackgroundColor
        except OSError:
            pass
        self.c.paso("pizarra_ajustes", **w32.ajustar_webview2(self.web))
        ficha = C.c_int64()
        self._oido_msg = w32.Oido(w32.IID_Mensaje, [C.c_void_p, C.c_void_p], self.al_mensaje, "mensaje (pizarra)")
        w32.com(self.web, 34, C.c_void_p, C.POINTER(C.c_int64))(self._oido_msg.ptr, C.byref(ficha))
        self._oido_nav = w32.Oido(w32.IID_NavInicio, [C.c_void_p, C.c_void_p], self.al_navegar, "navegar (pizarra)")
        w32.com(self.web, 7, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nav.ptr, C.byref(ficha))
        self._oido_nueva = w32.Oido(w32.IID_VentanaNueva, [C.c_void_p, C.c_void_p], self.al_pedir_ventana,
                                    "ventana nueva (pizarra)")
        w32.com(self.web, 44, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nueva.ptr, C.byref(ficha))
        if not w32.host_virtual(self.web, LW.HOST, LW.carpeta_de(self.html)):
            self.url = LW.url_archivo(self.html)
        w32.com(self.web, 27, C.c_wchar_p, C.c_void_p)(GUION, None)        # AddScriptToExecuteOnDocumentCreated
        w32.com(self.web, 5, C.c_wchar_p)(self.url)                       # Navigate: SU página

    def _tam_ventana(self):
        from escritorio.win.w32 import RECT, u32
        import ctypes as C
        r = RECT()
        u32.GetWindowRect(self.hwnd, C.byref(r))
        return r.right - r.left, r.bottom - r.top

    def rasterizar(self):
        """Con pantallas de mentira (pruebas), la página se pinta a la escala de SU pantalla de mentira (como la burbuja)."""
        if not self.ctrl or not self.c.op["pantallas"]:
            return
        import ctypes as C
        from escritorio.win import w32
        c3 = C.c_void_p()
        try:
            w32.com(self.ctrl, 0, C.POINTER(w32.GUID), C.POINTER(C.c_void_p))(C.byref(w32.guid(w32.IID_Controller3)), C.byref(c3))
            w32.com(c3.value, 31, C.c_int)(0)                              # put_ShouldDetectMonitorScaleChanges(false)
            w32.com(c3.value, 29, C.c_double)(float(self.escala))         # put_RasterizationScale
        except OSError as e:
            w32.anotar("✗ escala de prueba (pizarra): %s" % e)

    def al_navegar(self, _web, args):
        import ctypes as C
        from escritorio.win import w32
        uri = w32.texto_com(w32.com(args, 3, C.POINTER(C.c_void_p)))
        if not LW.misma_pagina(uri, self.url):                             # M-3: solo SU página
            w32.com(args, 8, C.c_int)(1)
            w32.anotar("✗ navegación negada (pizarra): %s" % uri[:80])

    def al_pedir_ventana(self, _web, args):
        """Nada de ventanas nuevas desde la pizarra (no trae enlaces: lo del agente es texto)."""
        import ctypes as C
        from escritorio.win import w32
        w32.com(args, 6, C.c_int)(1)                                       # put_Handled

    def al_mensaje(self, _web, args):
        import ctypes as C
        from escritorio.win import w32
        origen = w32.texto_com(w32.com(args, 3, C.POINTER(C.c_void_p)))
        if not LW.misma_pagina(origen, self.url):
            w32.anotar("✗ mensaje de otra página (pizarra): %s" % origen[:80])
            return
        p = C.c_void_p()
        w32.com(args, 4, C.POINTER(C.c_void_p))(C.byref(p))                # get_WebMessageAsJson
        texto = C.wstring_at(p.value) if p.value else ""
        C.windll.ole32.CoTaskMemFree(p)
        try:
            d = json.loads(texto)
        except ValueError:
            return
        if isinstance(d, dict) and d.get("op") in OPS:
            self.mensaje(d)

    def correr(self, codigo, al_volver=None):
        if not self.lista or not self.web:
            if al_volver is None:
                self.cola = (self.cola + [codigo])[-50:]
            return
        import ctypes as C
        from escritorio.win import w32
        h = w32.Oido(w32.IID_ScriptHecho, [w32.HRESULT, C.c_wchar_p], lambda hr, r: al_volver(r), "script (pizarra)").ptr \
            if al_volver else None
        w32.com(self.web, 29, C.c_wchar_p, C.c_void_p)(codigo, h)         # ExecuteScript

    # ── lo que pide el agente (el candado del turno ya pasó: companero_win) ──
    def atender(self, args, agente, fin):
        if not agente:
            fin(200, {"ok": False, "texto": SIN_AGENTE})
            return
        porque = self.callada()
        if porque:
            fin(200, {"ok": False, "texto": porque})
            return
        spec, retomar, error = leer(args)
        if error:
            fin(200, {"ok": False, "error": error})
            return
        ahora = time.monotonic()
        if retomar:
            u = self.recuerdo.ultima(agente, ahora)
            if not u:
                fin(200, {"ok": False, "texto": SIN_RETOMAR})
                return
            k = u["llave"]
        else:
            k = llave(spec or {})
        previo = self.recuerdo.buscar(agente, k, ahora)
        datos = de_llave(k)
        if datos is None:
            fin(200, {"ok": False, "error": NO_ENTENDI})
            return
        self.mostrar(datos, agente, k, previo, fin)

    def callada(self):
        """Escondido o en una llamada: no se pone (→ lo que se le dice al agente); si no, None."""
        if self.c.escondida:
            return ESCONDIDA
        if self.c.silencio():
            return EN_LLAMADA
        return None

    def mostrar(self, datos, agente, k, previo, fin):
        if self.espera:                                                   # otra que esperaba su medida: esta la reemplaza
            e, self.espera = self.espera, None
            e["fin"](200, {"ok": False, "texto": REEMPLAZADA})
        if not self.c.env:
            fin(200, {"ok": False, "texto": TARDE})
            return
        if not self.hwnd:
            self.escala = float(self.c.escala)
            try:
                self.armar()
            except OSError as e:
                from escritorio.win import w32
                w32.anotar("✗ pizarra: %s" % e)
                fin(200, {"ok": False, "texto": TARDE})
                return
        self.n += 1
        i = self.n
        fw = self.c.fichas
        ag = {"n": fw.nombre(agente), "c": fw.color(agente), "f": fw.forma(agente)}
        d = {"id": i, "spec": datos, "agente": ag, "modo": self.modo_ws, "paso": (previo or {}).get("paso", 0)}
        if previo and previo.get("modo"):
            d["propio"] = previo["modo"]
        self.espera = {"id": i, "agente": agente, "llave": k, "retomada": previo is not None, "fin": fin,
                       "hasta": time.monotonic() + TOPE_MEDIDA}
        from escritorio.win.w32 import u32
        u32.SetTimer(self.hwnd, 1, 250, None)                              # su tope (TOPE_MEDIDA)
        self.correr("WSP.mostrar(%s)" % json.dumps(d, ensure_ascii=False))

    def _soltar(self, texto):
        if self.espera:
            e, self.espera = self.espera, None
            e["fin"](200, {"ok": False, "texto": texto})

    def tic(self):
        """Su tope: la que no se midió a tiempo se le dice al agente."""
        e = self.espera
        if e and time.monotonic() > e["hasta"]:
            self.espera = None
            self.c.paso("pizarra", resultado="tarde")
            e["fin"](200, {"ok": False, "texto": TARDE})
        if not self.espera and not self.arr and self.hwnd:
            from escritorio.win.w32 import u32
            u32.KillTimer(self.hwnd, 1)

    # ── lo que dice su página ──
    def mensaje(self, d):
        op = d.get("op")
        i = d.get("id") if isinstance(d.get("id"), int) and not isinstance(d.get("id"), bool) else -1
        if len(self.ev) < 60 and op != "listo":
            self.ev.append({k: d[k] for k in ("op", "id", "i", "como", "m", "ok", "partes", "paso") if k in d})
        pu = self.puesta_
        if op == "listo":
            self.lista = True
            cola, self.cola = self.cola, []
            for x in cola:
                self.correr(x)
        elif op == "medida":
            self.medida(d, i)
        elif op == "paso":
            if pu and pu[2] == i and _num(d.get("i")):
                self.recuerdo.paso(d["i"], pu[0], pu[1], time.monotonic())
        elif op == "cerrar":
            if pu and pu[2] == i:
                if _num(d.get("i")):
                    self.recuerdo.paso(d["i"], pu[0], pu[1], time.monotonic())
                self.c.paso("pizarra", cerrada="listo" if d.get("como") == "listo" else "cerrar")
                self.esconder()
        elif op == "modo":
            if pu and pu[2] == i:
                self.recuerdo.modo(d.get("m"), pu[0], pu[1], time.monotonic())
        elif op == "arrastrar":
            self.empezar_arrastre()

    def medida(self, d, i):
        e = self.espera
        if not e or e["id"] != i:
            return
        self.espera = None
        m = de_medida(d)
        if not m["ok"]:
            # no se dibujó: la que está a la vista (si hay) se queda como está
            self.c.paso("pizarra", resultado="no", agente=e["agente"])
            e["fin"](200, {"ok": False, "texto": m["motivo"]})
            return
        porque = self.callada()                    # mientras se medía se escondió el Compañero o empezó una llamada
        if porque:
            self.c.paso("pizarra", resultado="callada", agente=e["agente"])
            self.esconder()
            e["fin"](200, {"ok": False, "texto": porque})
            return
        z = self.zonas()
        w, h = ajustar(m["w"], m["h"], L.alto(z["visible"]) / float(z["escala"]))
        self.escala = z["escala"]
        tam = (L.esc(w, self.escala), L.esc(h, self.escala))
        previo = self.recuerdo.buscar(e["agente"], e["llave"], time.monotonic())
        r = donde(previo.get("origen"), tam, [p["trabajo"] for p in self.c.pantallas()]) if previo else None
        r = r or elegir(tam, z["cerca"], z["evitar"], z["ventana"], z["visible"], self.escala)
        self.poner(r)
        self.puesta_ = (e["agente"], e["llave"], e["id"])
        self.recuerdo.guardar({"agente": e["agente"], "llave": e["llave"], "paso": m["paso"], "partes": m["partes"],
                               "modo": (previo or {}).get("modo"), "origen": (previo or {}).get("origen"),
                               "cuando": time.monotonic()})
        self.c.paso("pizarra", resultado="puesta", agente=e["agente"], partes=m["partes"], paso=m["paso"],
                    retomada=e["retomada"], avisos=len(m["avisos"]), marco=list(r), css=[w, h])
        e["fin"](200, {"ok": True, "texto": puesta(m["titulo"], m["partes"], m["paso"], m["avisos"], e["retomada"])})

    def poner(self, r):
        """A la vista en `r` (píxeles de verdad), encima de todo y SIN activarse: no le quita el teclado a nadie."""
        import ctypes as C
        from escritorio.win import w32
        from escritorio.win.w32 import u32, g32
        w, h = L.ancho(r), L.alto(r)
        self.marco_ = tuple(r)
        self.rasterizar()
        u32.SetWindowPos(self.hwnd, C.c_void_p(-1), r[0], r[1], w, h, 0x0010)          # HWND_TOPMOST · SWP_NOACTIVATE
        if self.ctrl:
            w32.com(self.ctrl, 6, w32.RECT)(w32.RECT(0, 0, w, h))                     # put_Bounds
            w32.com(self.ctrl, 23)()                                                   # NotifyParentWindowPositionChanged
        css_w, css_h = w / float(self.escala), h / float(self.escala)
        total = g32.CreateRectRgn(0, 0, 0, 0)
        for x0, y0, x1, y1, esq in region(css_w, css_h, self.escala):
            pieza = g32.CreateRectRgn(x0, y0, x1, y1)
            for cuadro, elipse in LW.esquinas(x0, y0, x1, y1, esq):
                cc, el = g32.CreateRectRgn(*cuadro), g32.CreateEllipticRgn(*elipse)
                g32.CombineRgn(cc, cc, el, 4)                                          # RGN_DIFF
                g32.CombineRgn(pieza, pieza, cc, 4)
                g32.DeleteObject(cc)
                g32.DeleteObject(el)
            g32.CombineRgn(total, total, pieza, 2)                                     # RGN_OR
            g32.DeleteObject(pieza)
        u32.SetWindowRgn(self.hwnd, total, 1)                                          # (la región pasa a ser de la ventana)
        u32.ShowWindow(self.hwnd, w32.SW_SHOWNOACTIVATE)

    def zonas(self):
        """Lo que no tapa y de dónde sale (píxeles de verdad, la «y» hacia abajo): el nido (o la burbuja abierta), la
        columna de sus globos, lo que la burbuja tiene pintado (su barra, sus globos, sus fichas: sus zonas), la ventana
        grande si está a la vista y la ventana activa (la que explica), en la pantalla del monito."""
        c = self.c
        e = float(c.escala)
        v = tuple(c.marco())
        nido = L.nido_en_panel(v, c.lado, e)
        pintado = [(int(v[0] + z[0] * e), int(v[1] + z[1] * e), int(v[0] + (z[0] + z[2]) * e), int(v[1] + (z[1] + z[3]) * e))
                   for z in (c.zonas or []) if isinstance(z, (list, tuple)) and len(z) == 4 and all(_num(x) for x in z)]
        cerca = nido
        if c.barra_abierta and pintado:
            for r in pintado:
                cerca = _union(cerca, r)
        evitar = [cerca, nido, columna_globos(nido, v, e)] + pintado
        if c.grande.visible:
            evitar.append(tuple(c.grande.rect()))
        ps = c.pantallas()
        visible = ps[c.col["pantalla"]]["trabajo"] if ps else (v[0], v[1], v[2], v[3])
        return {"cerca": cerca, "evitar": evitar, "ventana": c.ventana_activa, "visible": tuple(visible), "escala": e}

    # ── moverla: su página avisa que la tomaste de su cabecera; aquí se sigue al ratón hasta que lo sueltas ──
    def empezar_arrastre(self):
        if self.arr or not self.puesta_ or not self.marco_:
            return
        from escritorio.win.w32 import u32
        self.arr = (tuple(self.c.raton()), tuple(self.marco_))
        u32.SetTimer(self.hwnd, 2, 15, None)

    def tic_arrastre(self):
        from escritorio.win.w32 import u32
        if not self.arr:
            u32.KillTimer(self.hwnd, 2)
            return
        (rx, ry), m = self.arr
        x, y = self.c.raton()
        r = (m[0] + x - rx, m[1] + y - ry, m[2] + x - rx, m[3] + y - ry)
        if r != self.marco_:
            self.marco_ = r
            u32.SetWindowPos(self.hwnd, None, r[0], r[1], 0, 0, 0x0001 | 0x0004 | 0x0010)   # solo se mueve
        if self.c.boton():
            return
        u32.KillTimer(self.hwnd, 2)
        self.arr = None
        pu = self.puesta_
        if pu and r != m:
            # la arrastraste: la próxima vez que salga (si la retomas), sale donde la dejaste
            self.recuerdo.lugar((r[0], r[1]), pu[0], pu[1], time.monotonic())
            self.c.paso("pizarra", movida=list(r))

    # ── quitarla ──
    def quitar(self, porque):
        """Se escondió el Compañero o empezó una llamada: la que está a la vista se quita (lo que se recuerda se queda: se
        puede retomar) y la que esperaba su medida ya no sale. Al agente que esperaba se le dice `porque`."""
        self._soltar(porque)
        if not self.puesta_ and not self.visible:
            return
        self.c.paso("pizarra", quitada=porque[:60])
        self.esconder()

    def esconder(self):
        """Se quita (la página ya la quitó o la va a quitar); lo que se recuerda se queda."""
        self.puesta_ = None
        self.arr = None
        if self.hwnd:
            from escritorio.win.w32 import u32, SW_HIDE
            u32.ShowWindow(self.hwnd, SW_HIDE)
        self.correr("WSP.cerrar()")

    def tema(self, m):
        """El modo de Workspace (lo dice el puente): claro, oscuro o el del sistema."""
        nuevo = modo(m)
        if nuevo == self.modo_ws:
            return
        self.modo_ws = nuevo
        if self.hwnd:
            self.correr("WSP.tema(%s)" % json.dumps(nuevo))

    # ── Windows le habla ──
    def wndproc(self, hwnd, msg, wp, lp):
        from escritorio.win import w32
        from escritorio.win.w32 import u32
        try:
            if msg == w32.WM_TIMER:
                if wp == 2:
                    self.tic_arrastre()
                else:
                    self.tic()
                return 0
            if msg == 0x0021:                                              # WM_MOUSEACTIVATE: nunca la activa un clic
                return 3                                                   # MA_NOACTIVATE
            if msg == w32.WM_CLOSE:
                self.esconder()
                return 0
        except Exception as e:
            w32.anotar("✗ wndproc (pizarra): %s: %s" % (type(e).__name__, e))
        return u32.DefWindowProcW(hwnd, msg, wp, lp)

    # ── pruebas: lo que pinta SU página, a un PNG ──
    def foto(self, nombre, luego=None):
        import base64
        import ctypes as C
        from escritorio.win import w32

        def hecho(hr, r):
            try:
                datos = base64.b64decode(json.loads(r)["data"])
                if self.c.op["evidencia"]:
                    with open(os.path.join(self.c.op["evidencia"], nombre + ".png"), "wb") as fh:
                        fh.write(datos)
                self.c.paso("foto_" + nombre, **w32.png_info(datos))
            except Exception as e:
                self.c.paso("foto_" + nombre, error="%s: %s" % (type(e).__name__, e))
            if luego:
                luego()
        if not self.web:
            if luego:
                luego()
            return
        h = w32.Oido(w32.IID_CDPHecho, [w32.HRESULT, C.c_wchar_p], hecho, "foto (pizarra)")
        w32.com(self.web, 36, C.c_wchar_p, C.c_wchar_p, C.c_void_p)("Page.captureScreenshot", '{"format":"png"}', h.ptr)

    # ── al salir ──
    def cerrar(self):
        self._soltar("Workspace Compañero se cerró: explícalo como texto en el chat.")
        if not self.hwnd:
            return
        from escritorio.win import w32
        from escritorio.win.w32 import u32
        if self.ctrl:
            try:
                w32.com(self.ctrl, 24)()                                   # Close
            except OSError:
                pass
        u32.DestroyWindow(self.hwnd)
        self.hwnd = None


# ── ¿en una llamada? (SilencioApp en la Mac) ──
CONSENTIMIENTO = r"Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore"


def en_uso(inicio, fin):
    """Lo que Windows anota de cada app que usa el micrófono o la cámara (para su aviso de privacidad): empezó y todavía
    no termina."""
    return _num(inicio) and inicio > 0 and _num(fin) and fin == 0


def silencio(winreg=None):
    """«llamada» si alguna app tiene el micrófono o la cámara en uso ahora (lo que Windows anota en el registro del
    usuario para su aviso de privacidad; no pide permisos y no se guarda nada), o None. Ante la duda, None."""
    try:
        if winreg is None:
            import winreg
    except ImportError:
        return None

    def recorrer(clave, profundo):
        i = 0
        while True:
            try:
                sub = winreg.EnumKey(clave, i)
            except OSError:
                return False
            i += 1
            try:
                with winreg.OpenKey(clave, sub) as k:
                    if profundo and sub == "NonPackaged" and recorrer(k, False):
                        return True
                    try:
                        ini = winreg.QueryValueEx(k, "LastUsedTimeStart")[0]
                        fin = winreg.QueryValueEx(k, "LastUsedTimeStop")[0]
                    except OSError:
                        continue
                    if en_uso(ini, fin):
                        return True
            except OSError:
                continue
    for cosa in ("microphone", "webcam"):
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, CONSENTIMIENTO + "\\" + cosa) as k:
                if recorrer(k, True):
                    return "llamada"
        except OSError:
            continue
    return None
