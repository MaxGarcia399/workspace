#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/grande_win — la ventana grande de Workspace Compañero en Windows (⤢).

Lo mismo que el chat grande de la Mac (escritorio/mac/…/ChatGrande.swift y LogicaGrande.swift):
  · Una segunda ventana con su propio WebView2, CON el marco de Windows (se mueve de su barra de título y cambia de
    tamaño de sus bordes), que carga la MISMA página de la burbuja (monito.html) con la clase «wsm-ventana»: esa
    página acomoda en grande sus mismas piezas (la plática, la caja de escribir, las tarjetas). No es otro chat.
  · Lo que ahí pides va por el mismo camino que lo de la burbuja (Companero.mensaje → el puente); lo que llega del
    puente va a las dos páginas. Mientras está a la vista, la burbuja chica se calla (WSMEntregas.grandeFuera).
  · Recuerda su tamaño y su lugar (por arreglo de pantallas) y si la dejaste en grande o en chico:
    <estado>/escritorio/grande.json, con la forma de la Mac. Nunca se abre sola (ni al arrancar, ni porque llegue
    algo): solo con ⤢, o al llamarlo si la dejaste en grande. Tampoco se cierra sola.
  · Guardar y llamar tienen UN modelo (`paso`, Compa en la Mac): «─ Minimizar», Esc, su ✕ (y Alt+F4), el atajo y un
    clic en el nido la guardan con TODO lo demás; al llamarlo vuelve en grande, donde estaba. «⤡ Chico» es otra cosa:
    el mismo chat, de regreso en la burbuja. Guardarla la esconde, no la destruye.
  · Siempre encima (como el panel flotante de la Mac), sin botón en la barra de tareas (es de la burbuja: su dueña) y
    toma el teclado solo cuando TÚ la abres.
  · Un botón de «Te esperan» (su columna) solo aprueba con el clic de una persona sobre ESE botón, en ESTA ventana
    (Raw Input; el de la burbuja no cuenta aquí, ni al revés).

Lo de arriba de VentanaGrande es pura cuenta: corre y se prueba también en la Mac (tests/test_escritorio_win_f2.py).
VentanaGrande, solo en Windows (ctypes de escritorio/win/w32.py). Stdlib."""
import json
import math
import os
import time

from escritorio.win import estado_win as EST
from escritorio.win import fichas_win as FW
from escritorio.win import logica_win as LW
from escritorio.win import lugar as L

#: grande.json, junto a lugar.json (<estado>/escritorio).
ARCHIVO = "grande.json"
#: Lo más chica que se deja (caben la tira, la plática y la caja de escribir), la primera vez (como el boceto) y lo que
#: debe quedar a la vista de su encabezado para poder tomarla. En píxeles de CSS (LugarGrande de la Mac).
MINIMO = (560, 420)
FABRICA = (980, 660)
ASOMO = (140, 40)
#: Cuántos arreglos de pantallas se recuerdan.
TOPE_MARCOS = 12
TITULO = "Workspace · chat"


def _numero(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


# ── dónde va ──
def de_fabrica(pantalla):
    """La primera vez (o si donde la dejaste ya no se ve): al centro de la parte libre de esa pantalla, sin pasarse de
    ella ni bajar de lo mínimo. → (izquierda, arriba, derecha, abajo) en píxeles de verdad."""
    e, t = pantalla.get("escala", 1.0), pantalla["trabajo"]
    mw, mh = L.esc(MINIMO[0], e), L.esc(MINIMO[1], e)
    w = max(mw, min(L.esc(FABRICA[0], e), L.ancho(t) - L.esc(80, e)))
    h = max(mh, min(L.esc(FABRICA[1], e), L.alto(t) - L.esc(80, e)))
    x, y = t[0] + (L.ancho(t) - w) // 2, t[1] + (L.alto(t) - h) // 2
    return (x, y, x + w, y + h)


def valido(r, pantallas):
    """El marco guardado, si todavía sirve en estas pantallas: su tamaño entre lo mínimo y la parte libre más grande,
    su borde de arriba donde estaba y su encabezado (la franja de arriba, de donde se toma) a la vista en alguna
    pantalla. Si no (se desconectó esa pantalla, cambió la resolución), None: vuelve al centro, nunca se queda perdida."""
    if not pantallas or not isinstance(r, (list, tuple)) or len(r) != 4 or not all(_numero(v) for v in r):
        return None
    x0, y0, x1, y1 = (int(round(v)) for v in r)
    if x1 <= x0 or y1 <= y0:
        return None
    e = pantallas[L.pantalla_de((x0, y0, x1, y0 + 1), pantallas)].get("escala", 1.0)
    grande = max((p["trabajo"] for p in pantallas), key=lambda t: L.ancho(t) * L.alto(t))
    mw, mh = L.esc(MINIMO[0], e), L.esc(MINIMO[1], e)
    w = max(mw, min(x1 - x0, max(mw, L.ancho(grande))))
    h = max(mh, min(y1 - y0, max(mh, L.alto(grande))))
    aw, ah = L.esc(ASOMO[0], e), L.esc(ASOMO[1], e)
    for p in pantallas:
        t = p["trabajo"]
        if min(x0 + w, t[2]) - max(x0, t[0]) >= aw and min(y0 + ah, t[3]) - max(y0, t[1]) >= ah - 1:
            return (x0, y0, x0 + w, y0 + h)
    return None


# ── lo que recuerda (grande.json: {"modo", "marcos": {firma: [x, y, ancho, alto]}}, como la Mac) ──
def leer(o, firma):
    """→ (modo «grande» o «chico», el marco de ESTE arreglo de pantallas o None)."""
    o = o if isinstance(o, dict) else {}
    modo = "grande" if o.get("modo") == "grande" else "chico"
    ms = o.get("marcos")
    m = ms.get(firma) if isinstance(ms, dict) else None
    if not (isinstance(m, list) and len(m) == 4 and all(_numero(v) for v in m)) or m[2] <= 0 or m[3] <= 0:
        return modo, None
    x, y, w, h = (int(round(v)) for v in m)
    return modo, (x, y, x + w, y + h)


def guardar(modo, marco, firma, anterior):
    """Lo que se guarda: el modo y el marco de este arreglo, sin perder los de otros (a lo más TOPE_MARCOS)."""
    ms = anterior.get("marcos") if isinstance(anterior, dict) else None
    marcos = dict(ms) if isinstance(ms, dict) else {}
    if isinstance(marco, (list, tuple)) and len(marco) == 4 and all(_numero(v) for v in marco):
        x0, y0, x1, y1 = (int(round(v)) for v in marco)
        if x1 > x0 and y1 > y0:
            marcos[firma] = [x0, y0, x1 - x0, y1 - y0]
    if len(marcos) > TOPE_MARCOS:
        for k in sorted(marcos)[:len(marcos) - TOPE_MARCOS]:
            if k != firma:
                del marcos[k]
    return {"modo": "grande" if modo == "grande" else "chico", "marcos": marcos}


def leer_archivo(ruta):
    """grande.json, o None (no hay, o estaba dañado: se apartó y se avisó; escritorio/win/estado_win)."""
    return EST.leer(ruta)[0]


def escribir_archivo(ruta, d):
    """grande.json de un golpe (estado_win.guardar: atomico.escribir). → True si quedó."""
    try:
        EST.guardar(ruta, d)
        return True
    except (OSError, TypeError, ValueError):
        return False


# ── a quién le toca lo que pide su página (OpsGrande en la Mac) ──
#: Es de la ventana misma (su tamaño, su asa, sus pruebas).
PROPIAS = ("listo", "grande", "grande_asa", "grande_estado", "zonas_arrastre", "guion_log", "guion_foto", "guion_tamano")
#: No viene al caso en la ventana (el nido, la barra, las manos, actuar; y las fichas las pide solo la burbuja).
AJENAS = ("zonas", "barra", "llamar", "arrastrar", "mudanza", "medir", "volver", "pide", "toques")


def destino(op):
    """→ 'ventana' | 'app' (lo mismo que si lo pidiera la burbuja) | 'nada'."""
    if not isinstance(op, str) or not op:
        return "nada"
    if op in PROPIAS:
        return "ventana"
    if op in AJENAS or op.startswith(("manos_", "actuar_")):
        return "nada"
    return "app"


# ── guardar y llamar: UN modelo (Compa en la Mac) ──
#: Lo que llama (o guarda, si ya está abierto): el atajo, un clic en el nido, «Llamar» del menú del icono.
LLAMAN = ("atajo", "clic_monito", "menu")
#: Lo que solo guarda: «─ Minimizar», Esc (y «×» de la burbuja), su ✕ o Alt+F4.
GUARDAN = ("minimizar", "esc", "cerrar_ventana")


def paso(g, grande_visible, barra_abierta, modo):
    """Qué hace un gesto: 'guardar' (todo, y queda solo el nido), 'grande' o 'chico' (se abre así) o 'nada'.
    «agrandar» (⤢) y «achicar» (⤡ Chico) cambian de tamaño y nunca guardan."""
    hay = bool(grande_visible or barra_abierta)
    if g in LLAMAN:
        return "guardar" if hay else ("grande" if modo == "grande" else "chico")
    if g in GUARDAN:
        return "guardar" if hay else "nada"
    if g == "agrandar":
        return "grande"
    if g == "achicar":
        return "chico"
    return "nada"


def modo_al_guardar(grande_visible, barra_abierta, modo):
    """Cómo vuelve al llamarlo: como estaba al guardarlo (si ya estaba guardado, como ya estaba anotado)."""
    if grande_visible:
        return "grande"
    if barra_abierta:
        return "chico"
    return "grande" if modo == "grande" else "chico"


def gesto_de(d):
    """El op «grande» de una página: ⤢ (abierto), «⤡ Chico» (como chico) o «─ Minimizar» y Esc (lo demás)."""
    if d.get("abierto") is True:
        return "agrandar"
    if d.get("como") == "chico":
        return "achicar"
    return "minimizar"


def ver_de(d):
    """«Ver» de un toque con el grande en su ventana: [agente, encargo] que hay que enseñar adentro, o None."""
    v = d.get("ver")
    if isinstance(v, list) and len(v) == 2 and all(isinstance(x, str) and 0 < len(x) <= 120 for x in v):
        return list(v)
    return None


# ── C4 · los borradores, de una página a la otra (Borradores en la Mac; aquí en memoria: nunca van al puente) ──
class Borradores:
    """Uno por (agente, canal, conversación), con su versión: gana el más nuevo. Lo que escribes en una página (op
    «borrador») pasa a la otra (WSM.borrador) y una página que acaba de cargar recibe todos (WSM.borradores)."""
    MAX_TEXTO = 20000
    MAX_CUANTOS = 200

    def __init__(self):
        self.todos_ = {}

    @staticmethod
    def _texto(x, tope):
        if x is None:
            return ""
        return x[:tope] if isinstance(x, str) else None

    def de(self, d):
        """Lo que manda una página → el borrador ({agente, canal, conv, texto, v}), o None si viene mal."""
        if not isinstance(d, dict):
            return None
        a, c, k = self._texto(d.get("agente"), 80), self._texto(d.get("canal"), 40), self._texto(d.get("conv"), 120)
        t, v = self._texto(d.get("texto"), self.MAX_TEXTO), d.get("v")
        if not a or c is None or k is None or t is None or not _numero(v) or v <= 0:
            return None
        return {"agente": a, "canal": c or "escritorio", "conv": k, "texto": t, "v": v}

    def poner(self, d):
        """→ el borrador si ganó (hay que dárselo a la otra página), o None."""
        b = self.de(d)
        if not b:
            return None
        k = "|".join((b["agente"], b["canal"], b["conv"]))
        antes = self.todos_.get(k)
        if antes and antes["v"] >= b["v"]:
            return None
        self.todos_[k] = b
        if len(self.todos_) > self.MAX_CUANTOS * 2:
            for x in sorted(self.todos_, key=lambda x: self.todos_[x]["v"])[:len(self.todos_) - self.MAX_CUANTOS]:
                del self.todos_[x]
        return b

    def todos(self):
        """Los que tienen texto (uno vacío ya no dice nada), lo más nuevo primero."""
        return sorted((b for b in self.todos_.values() if b["texto"]), key=lambda b: -b["v"])[:self.MAX_CUANTOS]

    @staticmethod
    def js(b):
        return "typeof WSM!=='undefined'&&WSM.borrador&&WSM.borrador(%s)" % json.dumps(b, ensure_ascii=False, sort_keys=True)

    def js_todos(self):
        l = self.todos()
        return ("typeof WSM!=='undefined'&&WSM.borradores&&WSM.borradores(%s)" % json.dumps(l, ensure_ascii=False, sort_keys=True)
                if l else None)


# ── la ventana (solo en Windows) ──
#: La página sabe que es la ventana: la clase wsm-ventana (la Mac la pone al empezar el documento). En WebView2 este
#: guion corre antes que el documento tenga su <html>: la pone en cuanto existe (antes de cualquier guion de la página).
MARCA_VENTANA = ("(function(){function m(){var h=document.documentElement;if(!h)return false;h.classList.add('wsm-ventana');"
                 "return true}if(!m()){var o=new MutationObserver(function(){if(m())o.disconnect()});"
                 "o.observe(document,{childList:true,subtree:true})}})();")
#: El canal de la Mac (window.webkit.messageHandlers.ws) sobre el de WebView2, como en la burbuja.
CANAL = ("(function(){if(!window.chrome||!window.chrome.webview)return;"
         "window.webkit=window.webkit||{};window.webkit.messageHandlers=window.webkit.messageHandlers||{};"
         "window.webkit.messageHandlers.ws={postMessage:function(o){window.chrome.webview.postMessage(o);}};})();")
#: Con marco: barra de título, sus bordes para cambiar de tamaño, ✕ y maximizar (minimizar no: «─» la guarda con todo).
WS_CAPTION, WS_SYSMENU, WS_THICKFRAME, WS_MAXIMIZEBOX, WS_CLIPCHILDREN = 0x00C00000, 0x00080000, 0x00040000, 0x00010000, 0x02000000
ESTILO = WS_CAPTION | WS_SYSMENU | WS_THICKFRAME | WS_MAXIMIZEBOX | WS_CLIPCHILDREN
WM_MOVE, WM_SIZE, WM_SETFOCUS, WM_GETMINMAXINFO, WM_SETICON = 0x0003, 0x0005, 0x0007, 0x0024, 0x0080
WM_EXITSIZEMOVE = 0x0232
SW_SHOW = 5
FONDO = 0x00242020                   # COLORREF de #202024 (--card): nada de blanco mientras carga


class VentanaGrande:
    """La ventana del chat grande. `c`: la cáscara (escritorio/win/companero_win.Companero)."""
    CLASE = "WorkspaceCompaneroGrande"

    def __init__(self, c):
        self.c = c
        self.hwnd = None
        self.ctrl = self.web = None
        self.lista = False                   # su página ya dijo «listo»
        self.cola = []                       # lo que hay que decirle en cuanto esté lista
        self.clics = FW.Clics()              # el clic de una persona en ESTA ventana (Raw Input)
        self.foco_previo = None
        self.icono = None
        self.ruta = os.path.join(c.op["estado"], ARCHIVO)
        self.modo, self.marco = leer(leer_archivo(self.ruta), L.firma(c.pantallas()))

    @property
    def visible(self):
        if not self.hwnd:
            return False
        from escritorio.win.w32 import u32
        return bool(u32.IsWindowVisible(self.hwnd))

    # ── armar (la primera vez que la abres) ──
    def armar(self):
        import ctypes as C
        from escritorio.win import w32
        from escritorio.win.w32 import u32, g32, k32
        hinst = k32.GetModuleHandleW(None)
        self._proc = w32.WNDPROC(self.wndproc)
        cls = w32.WNDCLASSEX(cbSize=C.sizeof(w32.WNDCLASSEX), lpfnWndProc=self._proc, hInstance=hinst,
                             lpszClassName=self.CLASE, hbrBackground=g32.CreateSolidBrush(FONDO),
                             hCursor=u32.LoadCursorW(None, C.c_void_p(32512)))       # IDC_ARROW
        if not u32.RegisterClassExW(C.byref(cls)):
            raise OSError("RegisterClassExW (grande): %d" % C.get_last_error())
        r = self.donde()
        self.hwnd = u32.CreateWindowExW(w32.WS_EX_TOPMOST, self.CLASE, TITULO, ESTILO, r[0], r[1], L.ancho(r), L.alto(r),
                                        self.c.hwnd, None, hinst, None)
        if not self.hwnd:
            raise OSError("CreateWindowExW (grande): %d" % C.get_last_error())
        try:                                                            # la barra de título, oscura como la página
            si = C.c_int(1)
            C.WinDLL("dwmapi").DwmSetWindowAttribute(self.hwnd, 20, C.byref(si), C.sizeof(si))
        except (OSError, AttributeError):
            pass
        try:
            lado = w32.lado_icono()
            self.icono = w32.icono_de_pixeles(LW.icono(lado), lado)
            for t in (0, 1):                                            # ICON_SMALL, ICON_BIG
                u32.SendMessageW(self.hwnd, WM_SETICON, t, self.icono)
        except (OSError, AttributeError, TypeError, C.ArgumentError):
            pass
        self.c.paso("grande_armada", hwnd=int(self.hwnd), marco=list(r))
        h = w32.Oido(w32.IID_CtrlHecho, [w32.HRESULT, C.c_void_p], self.al_controlador, "controlador (grande)")
        w32.com(self.c.env, 3, C.c_void_p, C.c_void_p)(self.hwnd, h.ptr)   # CreateCoreWebView2Controller

    def donde(self):
        """Donde la dejaste (si todavía se ve en estas pantallas) o al centro de la principal."""
        ps = self.c.pantallas()
        return valido(self.marco, ps) or de_fabrica(ps[L.principal(ps)])

    def escala(self):
        """Su escala: la de su pantalla de mentira (pruebas) o la de Windows para esta ventana."""
        if self.c.op["pantallas"]:
            ps = self.c.op["pantallas"]
            return ps[L.pantalla_de(self.rect(), ps)].get("escala", 1.0)
        from escritorio.win.w32 import u32
        return (u32.GetDpiForWindow(self.hwnd) or 96) / 96.0

    def rect(self):
        import ctypes as C
        from escritorio.win.w32 import u32, RECT
        r = RECT()
        u32.GetWindowRect(self.hwnd, C.byref(r))
        return (r.left, r.top, r.right, r.bottom)

    def cliente(self):
        """Su parte de adentro (sin el marco): (x, y en la pantalla, ancho, alto)."""
        import ctypes as C
        from ctypes import wintypes as W
        from escritorio.win.w32 import u32, RECT
        r, p = RECT(), W.POINT(0, 0)
        u32.GetClientRect(self.hwnd, C.byref(r))
        u32.ClientToScreen(self.hwnd, C.byref(p))
        return (p.x, p.y, r.right - r.left, r.bottom - r.top)

    def al_controlador(self, hr, ctrl):
        import ctypes as C
        from escritorio.win import w32
        if hr != 0 or not ctrl:
            self.c.paso("grande_sin_webview2", hr="0x%08X" % (hr & 0xFFFFFFFF))
            w32.anotar("✗ el controlador de la ventana grande no se creó: 0x%08X" % (hr & 0xFFFFFFFF))
            return
        self.ctrl = w32.retener(ctrl)
        web = C.c_void_p()
        w32.com(self.ctrl, 25, C.POINTER(C.c_void_p))(C.byref(web))       # get_CoreWebView2
        self.web = web.value
        self.ajustar()
        w32.com(self.ctrl, 4, C.c_int)(1)                                 # put_IsVisible
        if self.c.op["pantallas"]:
            self.escala_de_prueba()
        c2 = C.c_void_p()
        try:                                                              # el fondo mientras carga: el de la página
            w32.com(self.ctrl, 0, C.POINTER(w32.GUID), C.POINTER(C.c_void_p))(C.byref(w32.guid(w32.IID_Controller2)), C.byref(c2))
            w32.com(c2.value, 27, w32.COLOR)(w32.COLOR(255, 0x20, 0x20, 0x24))
        except OSError:
            pass
        self.c.paso("grande_ajustes", **w32.ajustar_webview2(self.web))
        ficha = C.c_int64()
        self._oido_msg = w32.Oido(w32.IID_Mensaje, [C.c_void_p, C.c_void_p], self.al_mensaje, "mensaje (grande)")
        w32.com(self.web, 34, C.c_void_p, C.POINTER(C.c_int64))(self._oido_msg.ptr, C.byref(ficha))
        self._oido_nav = w32.Oido(w32.IID_NavInicio, [C.c_void_p, C.c_void_p], self.al_navegar, "navegar (grande)")
        w32.com(self.web, 7, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nav.ptr, C.byref(ficha))
        self._oido_nueva = w32.Oido(w32.IID_VentanaNueva, [C.c_void_p, C.c_void_p], self.al_pedir_ventana,
                                    "ventana nueva (grande)")
        w32.com(self.web, 44, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nueva.ptr, C.byref(ficha))
        if self.c.url.startswith("https://"):
            w32.host_virtual(self.web, LW.HOST, LW.carpeta_de(self.c.op["html"]))
        for guion in (CANAL, MARCA_VENTANA):
            w32.com(self.web, 27, C.c_wchar_p, C.c_void_p)(guion, None)    # AddScriptToExecuteOnDocumentCreated
        w32.com(self.web, 5, C.c_wchar_p)(self.c.url)                      # Navigate: la MISMA página de la burbuja

    def ajustar(self):
        """El WebView2 llena su parte de adentro."""
        if not self.ctrl:
            return
        from escritorio.win import w32
        _x, _y, w, h = self.cliente()
        w32.com(self.ctrl, 6, w32.RECT)(w32.RECT(0, 0, w, h))             # put_Bounds

    def escala_de_prueba(self):
        """Con pantallas de mentira, la página se pinta a la escala de SU pantalla de mentira (como la burbuja)."""
        import ctypes as C
        from escritorio.win import w32
        c3 = C.c_void_p()
        try:
            w32.com(self.ctrl, 0, C.POINTER(w32.GUID), C.POINTER(C.c_void_p))(C.byref(w32.guid(w32.IID_Controller3)), C.byref(c3))
            w32.com(c3.value, 31, C.c_int)(0)                              # put_ShouldDetectMonitorScaleChanges(false)
            w32.com(c3.value, 29, C.c_double)(float(self.escala()))       # put_RasterizationScale
        except OSError as e:
            w32.anotar("✗ escala de prueba (grande): %s" % e)

    def al_navegar(self, _web, args):
        import ctypes as C
        from escritorio.win import w32
        uri = w32.texto_com(w32.com(args, 3, C.POINTER(C.c_void_p)))
        if not LW.misma_pagina(uri, self.c.url):                           # M-3: solo SU página
            w32.com(args, 8, C.c_int)(1)
            w32.anotar("✗ navegación negada (grande): %s" % uri[:80])

    def al_pedir_ventana(self, _web, args):
        """Un enlace que pide otra ventana: nunca un navegador suelto. Con tu clic en esta ventana, a tu navegador."""
        import ctypes as C
        from escritorio.win import w32
        uri = w32.texto_com(w32.com(args, 3, C.POINTER(C.c_void_p)))
        tuyo = C.c_int(0)
        try:
            w32.com(args, 8, C.POINTER(C.c_int))(C.byref(tuyo))
        except OSError:
            pass
        w32.com(args, 6, C.c_int)(1)                                       # put_Handled
        if tuyo.value:
            self.c.abrir_enlace({"url": uri, "agente": ""}, persona=self.clic_reciente())

    def al_mensaje(self, _web, args):
        import ctypes as C
        from escritorio.win import w32
        origen = w32.texto_com(w32.com(args, 3, C.POINTER(C.c_void_p)))
        if not LW.misma_pagina(origen, self.c.url):
            w32.anotar("✗ mensaje de otra página (grande): %s" % origen[:80])
            return
        p = C.c_void_p()
        w32.com(args, 4, C.POINTER(C.c_void_p))(C.byref(p))                # get_WebMessageAsJson
        texto = C.wstring_at(p.value) if p.value else ""
        C.windll.ole32.CoTaskMemFree(p)
        try:
            d = json.loads(texto)
        except ValueError:
            return
        if isinstance(d, dict) and isinstance(d.get("op"), str):
            self.mensaje(d)

    # ── lo que pide su página ──
    def mensaje(self, d):
        k = d["op"]
        que = destino(k)
        if self.c.op["guion"] and k not in ("zonas", "zonas_arrastre", "grande_asa", "borrador") \
                and len(self.c.ev.setdefault("ops_grande", [])) < 200:
            self.c.ev["ops_grande"].append(k)
        if que == "nada":
            return
        if que == "app":
            self.c.mensaje(d, desde_grande=True)
            return
        if k == "listo":
            self.al_listo()
        elif k == "grande":
            self.c.gesto_compa(gesto_de(d), ver=ver_de(d))
        elif k == "grande_estado":
            self.correr("WSM.modo(%s)" % json.dumps(self.modo))

    def al_listo(self):
        """Su página cargó: el saludo, sus agentes (lo último que dijo el puente) y el elegido, lo que el puente no
        repite (encargos, botones), lo pendiente, los borradores y las fichas que esperan (su columna «Te esperan»)."""
        self.lista, c = True, self.c
        self.correr(LW.js_saludo(guion=bool(c.op["guion"])))
        if c.ultimos_agentes:
            self.recibir(c.ultimos_agentes)
        for k in sorted(c.dichas):
            self.recibir(c.dichas[k])
        if c.elegido:
            self.correr("WSM.elegir(%s,false)" % json.dumps(c.elegido))
            c.al_puente({"op": "elegir", "agente": c.elegido})
        cola, self.cola = self.cola, []
        for x in cola:
            self.correr(x)
        b = c.borradores.js_todos()
        if b:
            self.correr(b)
        if c.fichas_js:
            self.correr(c.fichas_js)
        c.paso("grande_lista")

    # ── lo que va a su página ──
    def correr(self, codigo, al_volver=None):
        if not self.lista or not self.web:
            if al_volver is None:
                self.cola = (self.cola + [codigo])[-400:]
            return
        import ctypes as C
        from escritorio.win import w32
        h = w32.Oido(w32.IID_ScriptHecho, [w32.HRESULT, C.c_wchar_p], lambda hr, r: al_volver(r), "script (grande)").ptr \
            if al_volver else None
        w32.com(self.web, 29, C.c_wchar_p, C.c_void_p)(codigo, h)         # ExecuteScript

    def js(self, codigo):
        """Lo que la cáscara le dice a la burbuja (una tarjeta, lo que pasó con un botón): también aquí, si existe."""
        if self.hwnd:
            self.correr(codigo)

    def recibir(self, linea):
        """Una línea del puente (la misma que va a la burbuja)."""
        if self.hwnd:
            self.correr("WSM.recibir(%s)" % json.dumps(linea))

    # ── abrir y guardar ──
    def abrir(self, ver=None):
        """Al frente, donde la dejaste; con el teclado si TÚ la llamaste (un gesto de hace un instante). `ver`:
        [agente, encargo] que hay que enseñar adentro (el «Ver» de un toque)."""
        from escritorio.win.w32 import u32, SW_SHOWNOACTIVATE
        if not self.hwnd:
            if not self.c.env:
                self.c.paso("grande_sin_entorno")
                return False
            self.armar()
        ya = self.visible
        self.modo = "grande"
        if not ya:
            r = self.donde()
            if r != self.rect():
                u32.SetWindowPos(self.hwnd, None, r[0], r[1], L.ancho(r), L.alto(r), 0x0004 | 0x0010)
        self.c.js("typeof WSMEntregas!=='undefined'&&WSMEntregas.grandeFuera&&WSMEntregas.grandeFuera(true,'grande')")
        if ver:
            self.correr("typeof WSMEntregas!=='undefined'&&WSMEntregas.ver(%s,%s)" % (json.dumps(ver[0]), json.dumps(ver[1])))
        teclado = L.puede_tomar_teclado(time.monotonic(), self.c.gesto, self.c.op["fantasma"])
        if teclado:
            if not ya:
                self.foco_previo = u32.GetForegroundWindow()
            u32.ShowWindow(self.hwnd, SW_SHOW)
            u32.SetForegroundWindow(self.hwnd)
            self.enfocar()
        else:
            u32.ShowWindow(self.hwnd, SW_SHOWNOACTIVATE)
        self.guardar_estado()
        if not ya:
            self.c.paso("grande_abierta", marco=list(self.rect()), teclado=teclado)
        self.c.oir()
        return True

    def enfocar(self):
        if self.ctrl:
            from escritorio.win import w32
            import ctypes as C
            w32.com(self.ctrl, 12, C.c_int)(0)                             # MoveFocus: el teclado, a la página

    def esconder(self, vuelve):
        """Se esconde (no se destruye: al volver está como la dejaste) y queda anotado cómo vuelve al llamarlo. Solo la
        llama la cáscara (guardar todo y «⤡ Chico»): ningún otro camino la quita."""
        from escritorio.win.w32 import u32, SW_HIDE
        antes, self.modo = self.modo, ("chico" if vuelve == "chico" else "grande")
        estaba = self.visible
        if estaba or self.modo != antes:
            self.guardar_estado()
        if not estaba:
            if self.modo != antes:
                self.c.js("typeof WSM!=='undefined'&&WSM.modo(%s)" % json.dumps(self.modo))     # la burbuja, al día
            return
        tenia_foco = u32.GetForegroundWindow() == self.hwnd
        u32.ShowWindow(self.hwnd, SW_HIDE)
        self.c.js("typeof WSMEntregas!=='undefined'&&WSMEntregas.grandeFuera&&WSMEntregas.grandeFuera(false,%s)"
                  % json.dumps(self.modo))
        previo, self.foco_previo = self.foco_previo, None
        if tenia_foco and previo and u32.IsWindow(previo) and self.modo == "grande":
            u32.SetForegroundWindow(previo)                                # el teclado, de vuelta a lo que hacías
        self.c.paso("grande_guardada", vuelve=self.modo)
        self.c.oir()

    def guardar_estado(self):
        """El modo y el marco de ahora a grande.json (maximizada no cuenta: se queda el de antes)."""
        if self.hwnd:
            from escritorio.win.w32 import u32
            if not u32.IsZoomed(self.hwnd) and not u32.IsIconic(self.hwnd):
                self.marco = self.rect()
        anterior, como = EST.leer(self.ruta)
        if como == EST.NO_SE_PUDO:                       # (no se pudo leer: se perderían los marcos de otras pantallas)
            EST.avisar("no pude leer grande.json (otro programa lo tiene abierto): esta vez no guardo dónde quedó")
            return
        d = guardar(self.modo, self.marco, L.firma(self.c.pantallas()), anterior)
        if not escribir_archivo(self.ruta, d):
            EST.avisar("no pude guardar grande.json")

    def recolocar(self):
        """Cambiaron las pantallas: si donde está ya no se ve, al centro de la principal."""
        if not self.visible:
            return
        from escritorio.win.w32 import u32
        r = self.rect()
        ps = self.c.pantallas()
        v = valido(r, ps) or de_fabrica(ps[L.principal(ps)])
        if v != r and not u32.IsZoomed(self.hwnd):
            u32.SetWindowPos(self.hwnd, None, v[0], v[1], L.ancho(v), L.alto(v), 0x0004 | 0x0010)
            self.guardar_estado()

    # ── el clic de una persona en ESTA ventana ──
    def anotar_clic(self, x, y):
        """Un botón del ratón de verdad sobre esta ventana (Raw Input, en la pantalla) → en puntos de su página."""
        cx, cy, _w, _h = self.cliente()
        e = float(self.escala())
        self.clics.anotar((x - cx) / e, (y - cy) / e, time.time())

    def clic_reciente(self):
        c = self.clics.ultimo
        if not c or not (0 <= time.time() - c["t"] < FW.VIGENCIA):
            return False
        self.clics.ultimo = None
        return True

    # ── Windows le habla ──
    def wndproc(self, hwnd, msg, wp, lp):
        import ctypes as C
        from escritorio.win import w32
        from escritorio.win.w32 import u32
        try:
            if msg == WM_SIZE:
                self.ajustar()
                return 0
            if msg == WM_MOVE:
                if self.ctrl:
                    w32.com(self.ctrl, 23)()                               # NotifyParentWindowPositionChanged
                return 0
            if msg == WM_EXITSIZEMOVE:
                self.guardar_estado()                                      # la moviste o le cambiaste el tamaño
                return 0
            if msg == WM_SETFOCUS:
                self.enfocar()                                             # (al activarla, el teclado a su página)
            if msg == WM_GETMINMAXINFO and self.hwnd:
                e = (u32.GetDpiForWindow(self.hwnd) or 96) / 96.0
                mm = C.cast(lp, C.POINTER(C.c_long * 10)).contents          # MINMAXINFO: el 4.º punto es el mínimo
                mm[6], mm[7] = L.esc(MINIMO[0], e), L.esc(MINIMO[1], e)
                return 0
            if msg == w32.WM_DPICHANGED:
                r = C.cast(lp, C.POINTER(w32.RECT)).contents               # el marco que sugiere Windows
                u32.SetWindowPos(hwnd, None, r.left, r.top, r.right - r.left, r.bottom - r.top, 0x0004 | 0x0010)
                return 0
            if msg == w32.WM_CLOSE:
                self.c.gesto_compa("cerrar_ventana")                       # ✕ o Alt+F4: se guarda con todo lo demás
                return 0
        except Exception as e:
            w32.anotar("✗ wndproc (grande): %s: %s" % (type(e).__name__, e))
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
        h = w32.Oido(w32.IID_CDPHecho, [w32.HRESULT, C.c_wchar_p], hecho, "foto (grande)")
        w32.com(self.web, 36, C.c_wchar_p, C.c_wchar_p, C.c_void_p)("Page.captureScreenshot", '{"format":"png"}', h.ptr)

    # ── al salir ──
    def cerrar(self):
        if not self.hwnd:
            return
        from escritorio.win import w32
        from escritorio.win.w32 import u32
        if self.visible:
            self.guardar_estado()
        if self.ctrl:
            try:
                w32.com(self.ctrl, 24)()                                   # Close
            except OSError:
                pass
        u32.DestroyWindow(self.hwnd)
        if self.icono:
            u32.DestroyIcon(self.icono)
        self.hwnd = None
