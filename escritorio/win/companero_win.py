#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/companero_win — la cáscara de Workspace Compañero en Windows.

La burbuja de la Mac (escritorio/web/monito.html, SIN cambiarla) en una ventana sin marco, siempre encima y que no
roba el foco, pintada por el WebView2 que ya trae Windows; conversa con la página local por el mismo puente de la Mac
(escritorio/puente.py → /api/v2, canal «escritorio»).

Cero instalaciones y cero programas propios: solo la biblioteca estándar de Python (ctypes; escritorio/win/w32.py).
Corre python.exe (firmado) y los procesos de WebView2 de Microsoft.

Lo que hace:
  · El nido vive donde lo dejaste (lugar.json, por cada arreglo de pantallas y a la escala de cada una: escritorio/win/lugar.py).
  · Un clic en el nido (o Ctrl+Alt+Espacio, o el icono junto al reloj) abre la barra; solo entonces toma el teclado, y
    lo devuelve al cerrarla. Nunca toma el foco por su cuenta. Si otro programa ya tiene Ctrl+Alt+Espacio, lo dice una
    vez en la burbuja.
  · Se arrastra a cualquier pantalla; al soltarlo cae dentro de ella y abre hacia donde hay espacio.
  · Fuera de la burbuja la ventana no existe: se ve y se toca lo de abajo (región redondeada).
  · F1 · Las fichas: los permisos de su motor y las preguntas con el chat cerrado salen como fichas junto al nido (las
    arma esta cáscara con escritorio/win/fichas_win.py, como la app de la Mac; la página las pinta con su espejo). Lo
    que aprueba algo cuenta a los 0.6 s de verse y solo con el clic de una persona sobre ese botón (Raw Input: un clic
    inyectado no cuenta). El chat nunca se abre solo.
  · F1 · El icono junto al reloj lleva su contador (un punto o un número: lo que te espera y no está a la vista) y su
    texto de ayuda. Nada de notificaciones.
  · F1 · visible.json (C3): el hub (Inicio › Compañero) lo esconde o lo enseña sin activar la ventana; el atajo lo trae
    y lo vuelve a escribir.
  · F1 · WebView2 sin menú del clic derecho, sin DevTools, sin teclas del navegador ni zoom; un enlace que pide otra
    ventana va al navegador del sistema (con tu clic) o no va; la página por un host virtual (una carpeta con «ñ» o
    acentos ya no la deja en blanco).
  · Icono junto al reloj con su menú (llamar, esconder, traerlo a su esquina, salir). Se cierra limpio (también con
    `escritorio/win/abrir_win.py cerrar`): apaga su puente y los procesos de WebView2.

  · F2 · Las entregas: «Abrir», «Copiar el archivo» (CF_HDROP) y «Mostrar en el Explorador».
  · F2 · La propuesta de encargo (escritorio/win/encargo_win.py, como Entregas.swift de la Mac): la arma esta cáscara con
    lo que TÚ escribiste; con el chat cerrado sale como ficha junto al nido («Encargar», «Ahora no», «Verla en el
    chat») y «Encargar» solo vale con el clic de una persona: entonces va al puente con el origen de su plática.
  · F2 · La ventana grande (⤢; escritorio/win/grande_win.py, como ChatGrande.swift): otra ventana con su WebView2, con el
    marco de Windows, que carga la misma página en grande; recuerda su tamaño y su lugar (grande.json) y nunca se abre
    sola. Guardar y llamar tienen UN modelo (grande_win.paso): el atajo, un clic en el nido, Esc, «─» y su ✕ la guardan
    con todo; al llamarlo vuelve como lo dejaste.

  · F3 · Las manos del agente (lo que la Mac atiende en su puerto): su puerto local en 127.0.0.1 con su ficha en
    manos.json, el candado del turno (turno.json: lo abre el puente con {"t": "turno"}) y quien llama comprobado en la
    tabla TCP (escritorio/win/servidor_win.py). Solo dos: `pizarra` (escritorio/win/pizarra_win.py: su ventana con la
    página de la Mac, del color del agente, junto al nido sin tapar lo suyo y sin tomar el foco; se quita al esconderlo
    o en una llamada) y `encargar` (la propuesta del agente, como ficha: solo se encarga con el clic de una persona; su
    herramienta espera tu decisión).

Lo que NO hace en esta versión: ver la pantalla, señalar ni recorridos, mover el ratón ni tocar, abrir tus documentos ni
el borrador de correo desde el agente, Vista rápida, compartir ni arrastrar una entrega, la voz.

    python escritorio/win/companero_win.py            (lo abre escritorio/win/abrir_win.py, sin consola)
Solo para pruebas (escritorio/win/probar_win.py): --fantasma (sin icono, sin atajo, jamás toma el teclado) ·
  --pantallas <json> (pantallas de mentira, lejos de las de verdad) ·
  --guion conversacion|arrastre|reposo|bandeja|telon|fichas|visible|encargo|grande|grande_reabre|pizarra|encargar_agente ·
  --evidencia <dir> ·
  --agente <id> · --texto "…" ·
  --estado <dir> · --datos <dir> · --tamano w,h · --capa · --sin-region · --segundos N · --destino x,y · --html <ruta>
Stdlib."""
import base64
import ctypes as C
import json
import os
import queue
import subprocess
import sys
import threading
import time
from ctypes import wintypes as W

AQUI = os.path.dirname(os.path.abspath(__file__))
ESCRITORIO = os.path.dirname(AQUI)
RAIZ = os.path.dirname(ESCRITORIO)
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
import atomico  # noqa: E402
from escritorio import visible as V  # noqa: E402
from escritorio.win import encargo_win as EW  # noqa: E402
from escritorio.win import estado_win as EST  # noqa: E402
from escritorio.win import fichas_win as FW  # noqa: E402
from escritorio.win import grande_win as GW  # noqa: E402
from escritorio.win import logica_win as LW  # noqa: E402
from escritorio.win import lugar as L  # noqa: E402
from escritorio.win import pizarra_win as PW  # noqa: E402
from escritorio.win import servidor_win as SW  # noqa: E402
from escritorio.win.w32 import *  # noqa: E402,F401,F403  (ctypes de Windows: u32, g32, com, Oido, monitores…)
from escritorio.win import w32  # noqa: E402

#: El contrato app↔burbuja (escritorio/mac: Contrato.version) y lo que dice al presentarse: escritorio/win/logica_win.
CONTRATO_VERSION = LW.CONTRATO_VERSION
CLASE = "WorkspaceCompanero"
ATAJO = LW.ATAJO
YA_HAY = 3                                   # salida: ya hay un Compañero abierto
WM_MANOS = w32.WM_APP + 3                    # F3: un pedido de las manos llegó a su puerto (lo atiende el hilo de la ventana)
#: F3 · cada cuánto se mira si empezó una llamada mientras hay una pizarra (el registro del usuario: barato).
CADA_SILENCIO = 2.0


def carpeta_estado():
    import paths
    return os.path.join(paths.state_dir(), "escritorio")


class Companero:
    def __init__(self, op):
        self.op = op
        self.hwnd = None
        self.env = self.ctrl = self.web = None
        self.listo = False
        self.pendientes = []
        self.cola = queue.Queue()
        self.puente = None
        self.zonas, self.radios = [], None
        # F1 · la página por su host virtual (https://companero.example/monito.html): solo ASCII aunque la carpeta del
        # usuario lleve «ñ» o acentos; si este WebView2 no lo tuviera, su file:/// bien armado (logica_win)
        self.url = LW.url_pagina(op["html"])
        self.ev = {"pasos": [], "eventos_puente": [], "ops_burbuja": [], "ok": False, "guion": op["guion"],
                   "al_puente": [], "fichas": [], "rechazos": []}
        self.fase, self.t0, self.t_fase = "arranque", time.monotonic(), time.monotonic()
        self.fotos = {}
        self.ruta_lugar = os.path.join(op["estado"], "lugar.json")
        self.ruta_pid = os.path.join(op["estado"], "app.pid")
        self.arr = None                      # el arrastre en curso (lugar.Arrastre)
        self.acomodo_ = None                 # al soltarlo: el nido llega a su lugar (lugar.acomodo)
        self.mudanza, self.mudanzas, self.foto_mudanza = None, 0, None   # la mudanza de lado (y la foto que tapa el nido)
        self.gesto = None                    # cuándo fue tu último gesto (clic en el nido, atajo, icono)
        self.barra_abierta = False
        self.foco_previo = None
        self.telon = None
        self.icono = None
        self.icono_fuera = False
        self.cerrando = False
        self.raton, self.boton = w32.raton, w32.boton_apretado       # las pruebas ponen los suyos (nunca mueven el de verdad)
        # F1 · las fichas (fichas_win: la lógica de la Mac), el clic de una persona (Raw Input) y lo que ya se pintó
        self.fichas = FW.FichasWin(atajo=ATAJO)
        self.clics = FW.Clics()
        self.pintado = ""
        self.oyendo = False                  # ¿Raw Input del ratón prendido? (solo con una ficha a la vista o la barra)
        self.icono_n = 0                     # lo que dice el contador del icono
        # F1 · visible.json (C3): escondida, la ventana no está; lo último que se vio de él (o que escribió la cáscara)
        self.escondida = False
        self.marca_visible = None
        self.t_visible = 0.0
        self.atajo_mal = 0                   # el error de RegisterHotKey (1409: otro programa ya lo tiene): se dice UNA vez
        self.atajo_dicho = False
        # F2 · la ruta de verdad de cada entrega (la que la página ya dio por buena; la burbuja no la ve)
        self.entregas = LW.Entregas()
        # F2 · las propuestas de encargo (las arma la cáscara con lo que TÚ escribiste: encargo_win)
        self.encargos = EW.Encargos()
        # F2 · la ventana grande (grande_win) y lo que su página necesita al cargar: lo último que dijo el puente de los
        # agentes, lo que no repite (encargos, botones), el elegido, los borradores y las fichas que esperan
        self.ultimos_agentes, self.dichas, self.elegido, self.fichas_js = None, {}, "", ""
        self.borradores = GW.Borradores()
        # un archivo de su carpeta de estado que estaba dañado (lugar.json, grande.json) se apartó: se anota y se dice en
        # la burbuja, una vez (estado_win). Antes de la ventana grande, que lee grande.json
        self.avisos_estado = []
        EST.al_avisar = self.aviso_estado
        EST.entregar_pendientes(op["estado"])   # (los que dejó otro proceso: el hub al abrirla; r2 de 3.4)
        self.grande = GW.VentanaGrande(self)
        self.candado = None                  # una sola cáscara por carpeta de estado (correr)
        # F3 · las manos del agente: su puerto (servidor_win), el turno abierto (lo abre el puente), la ventana que tenías
        # enfrente al abrirse el turno (la pizarra no la tapa si cabe), la pizarra y las propuestas del agente que esperan
        self.servidor = None
        self.manos_cola = queue.Queue()
        self.turno = None
        self.ventana_activa = None
        self.pizarra = PW.Pizarra(self)
        self.esperan = {}                    # id de propuesta → {"fin", "hasta"}: su herramienta espera tu decisión
        self.t_silencio = 0.0
        self.silencio_de_prueba = None       # (los guiones fijan «llamada»; nunca se lee de un archivo)

    def aviso_estado(self, texto):
        """Lo que avisa estado_win (un archivo dañado que se apartó, uno que no se pudo guardar): al registro y, en
        cuanto la burbuja esté lista, a ella (como el aviso del atajo)."""
        anotar("⚠ " + texto)
        if self.listo:
            self.js("WSM.recibir(%s)" % json.dumps(json.dumps({"t": "aviso", "texto": texto}, ensure_ascii=False)))
        elif len(self.avisos_estado) < 10:
            self.avisos_estado.append(texto)

    # ── evidencia ──
    def paso(self, nombre, **mas):
        d = dict({"paso": nombre, "s": round(time.monotonic() - self.t0, 2)}, **mas)
        self.ev["pasos"].append(d)
        anotar("· %s %s" % (nombre, json.dumps(mas, ensure_ascii=False) if mas else ""))

    def pantallas(self):
        return self.op["pantallas"] or monitores()

    # ── la ventana ──
    def crear_ventana(self):
        try:
            u32.SetProcessDpiAwarenessContext.argtypes = [C.c_void_p]
            u32.SetProcessDpiAwarenessContext(C.c_void_p(-4))          # por pantalla, v2
        except (AttributeError, OSError):
            pass
        if self.op["tamano"]:
            L.PANEL, L.JUNTO = tuple(self.op["tamano"]), 0
        self._proc = WNDPROC(self.wndproc)
        hinst = k32.GetModuleHandleW(None)
        cls = WNDCLASSEX(cbSize=C.sizeof(WNDCLASSEX), lpfnWndProc=self._proc, hInstance=hinst, lpszClassName=CLASE,
                         hbrBackground=g32.CreateSolidBrush(LLAVE if self.op["capa"] else 0))
        if not u32.RegisterClassExW(C.byref(cls)):
            raise OSError("RegisterClassExW: %d" % C.get_last_error())
        ps = self.pantallas()
        self.ev["pantallas"] = ps
        self.col = L.colocar(L.nido_guardado(self.ruta_lugar, ps), ps)
        self.lado, self.escala = self.col["lado"], self.col["escala"]
        v = self.col["ventana"]
        ex = WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | (WS_EX_LAYERED if self.op["capa"] else 0)
        self.hwnd = u32.CreateWindowExW(ex, CLASE, "Workspace Compañero", WS_POPUP, v[0], v[1], L.ancho(v), L.alto(v),
                                        None, None, hinst, None)
        if not self.hwnd:
            raise OSError("CreateWindowExW: %d" % C.get_last_error())
        self.foco_antes = u32.GetForegroundWindow()
        if self.op["guion"] == "telon":                                 # un telón PROPIO, justo debajo: lo único que se fotografía
            self._proc_telon = WNDPROC(lambda h, m, w, l: u32.DefWindowProcW(h, m, w, l))
            ct = WNDCLASSEX(cbSize=C.sizeof(WNDCLASSEX), lpfnWndProc=self._proc_telon, hInstance=hinst,
                            lpszClassName=CLASE + "Telon", hbrBackground=g32.CreateSolidBrush(VERDE))
            u32.RegisterClassExW(C.byref(ct))
            self.telon = u32.CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, CLASE + "Telon",
                                             "Workspace Compañero · telón de prueba", WS_POPUP, v[0], v[1], L.ancho(v),
                                             L.alto(v), None, None, hinst, None)
            u32.ShowWindow(self.telon, SW_SHOWNOACTIVATE)
            u32.UpdateWindow(self.telon)
        if self.op["capa"]:
            u32.SetLayeredWindowAttributes(self.hwnd, LLAVE, 255, 1)    # LWA_COLORKEY
        # C3 · si lo escondiste antes de cerrarlo (y nadie lo abrió «normal», que lo trae), abre escondido
        self.marca_visible = V.leer(self.op["estado"])
        if self.marca_visible is not None and self.marca_visible["visible"] is False:
            self.escondida = self.fichas.escondida = True
            self.paso("abre_escondido")
        else:
            u32.ShowWindow(self.hwnd, SW_SHOWNOACTIVATE)
        if self.telon:
            u32.SetWindowPos(self.telon, self.hwnd, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010)
        self.paso("ventana", hwnd=int(self.hwnd), ventana=list(v), nido=list(self.col["nido"]), lado=list(self.lado),
                  escala=self.escala, pantalla=self.col["pantalla"], hora=time.strftime("%H:%M:%S"),
                  foco_intacto=(u32.GetForegroundWindow() == self.foco_antes))
        if not self.op["fantasma"]:
            # Alt+Espacio es de Windows (el menú de la ventana): el nuestro es Ctrl+Alt+Espacio (MOD_NOREPEAT: mantenerlo
            # apretado no lo repite). Si otro programa ya lo tiene (1409), se dice una vez en la burbuja.
            ok = bool(u32.RegisterHotKey(self.hwnd, 1, LW.MOD_ATAJO, LW.VK_ATAJO))
            self.atajo_mal = 0 if ok else (C.get_last_error() or LW.YA_REGISTRADO)
            self.paso("atajo", combinacion=ATAJO, registrado=ok, error=self.atajo_mal)
        if not self.op["fantasma"] or self.op["guion"] == "bandeja":
            self.poner_icono()
        self.msg_barra_tareas = u32.RegisterWindowMessageW("TaskbarCreated")   # el Explorador se reinició: el icono otra vez
        u32.SetTimer(self.hwnd, 1, 250, None)

    def poner_icono(self):
        self.icono = self.icono or w32.icono_de_pixeles(LW.icono(w32.lado_icono(), FW.insignia(self.icono_n)),
                                                       w32.lado_icono())
        ok = bandeja(self.hwnd, 0, self.icono, FW.ayuda(self.icono_n, ATAJO))
        self.paso("icono", puesto=ok, hora=time.strftime("%H:%M:%S"))
        return ok

    def contador(self):
        """F1 · lo que te espera y no está a la vista (fichas dobladas o escondido, y los toques que no has visto): un
        punto o un número en el icono junto al reloj (NIM_MODIFY) y su texto de ayuda. Nada de notificaciones."""
        n = self.fichas.punto()
        if n == self.icono_n:
            return
        self.icono_n = n
        if len(self.ev["pasos"]) < 400:
            self.paso("contador", n=n, insignia=FW.insignia(n))
        if not self.icono or self.icono_fuera:
            return
        lado = w32.lado_icono()
        nuevo = w32.icono_de_pixeles(LW.icono(lado, FW.insignia(n)), lado)
        if w32.bandeja_cambiar(self.hwnd, nuevo, FW.ayuda(n, ATAJO)):
            viejo, self.icono = self.icono, nuevo
            u32.DestroyIcon(viejo)
        else:
            u32.DestroyIcon(nuevo)

    def poner(self, col, guardar=False):
        """Deja el nido donde dice `col` (lugar.colocar): mueve la ventana, ajusta la página y le dice de qué lado abre."""
        cambia_escala = col["escala"] != self.escala
        self.col, self.lado, self.escala = col, col["lado"], col["escala"]
        v = col["ventana"]
        u32.SetWindowPos(self.hwnd, None, v[0], v[1], L.ancho(v), L.alto(v), 0x0010 | 0x0004)   # sin activar ni reordenar
        if self.ctrl:
            com(self.ctrl, 6, RECT)(RECT(0, 0, L.ancho(v), L.alto(v)))  # put_Bounds
            com(self.ctrl, 23)()                                        # NotifyParentWindowPositionChanged
            if cambia_escala and self.op["pantallas"]:
                self.escala_de_prueba()
        self.js("WSM.lado(%s,%s)" % (json.dumps(self.lado[0]), json.dumps(self.lado[1])))
        if guardar:
            g = L.guardar(self.ruta_lugar, col["nido"], self.pantallas())
            self.paso("lugar_guardado", **(g or {"error": True}))
        if self.zonas:
            self.poner_zonas(self.zonas, self.radios)

    def recolocar(self):
        """Cambiaron las pantallas (otra, otra escala, la barra de tareas): el nido vuelve a donde lo dejaste en ESTE arreglo."""
        if self.arr or self.cerrando:
            return
        self.cancelar_movimiento()
        ps = self.pantallas()
        self.poner(L.colocar(L.nido_guardado(self.ruta_lugar, ps), ps))
        self.grande.recolocar()

    def wndproc(self, hwnd, msg, wp, lp):
        try:
            if msg == WM_PUENTE:
                self.vaciar_cola()
                return 0
            if msg == WM_MANOS:
                self.vaciar_manos()
                return 0
            if msg == WM_TIMER:
                if wp == 2:
                    self.tic_arrastre()
                elif wp == 3:
                    self.mudanza_por_tiempo()
                elif wp == 4:
                    self.tic_acomodo()
                else:
                    self.tic()
                return 0
            if msg == w32.WM_INPUT:
                self.al_raton(lp)                                       # (y DefWindowProc lo suelta)
            elif msg == WM_HOTKEY:
                self.atajo()
                return 0
            elif msg == w32.WM_BANDEJA:
                if lp == w32.WM_LBUTTONUP:
                    self.atajo()                                        # lo mismo que Ctrl+Alt+Espacio
                elif lp == w32.WM_RBUTTONUP:
                    self.menu_icono()
                return 0
            if msg in (w32.WM_DISPLAYCHANGE, w32.WM_DPICHANGED) or (msg == w32.WM_SETTINGCHANGE and wp == 0x002F):
                self.recolocar()                                        # 0x2F: SPI_SETWORKAREA (la barra de tareas)
                return 0
            if msg == w32.WM_CLOSE:
                self.cerrar()
                return 0
            if msg == WM_DESTROY:
                u32.PostQuitMessage(0)
                return 0
            if self.icono and not self.icono_fuera and msg == getattr(self, "msg_barra_tareas", -1):
                self.poner_icono()
                return 0
        except Exception as e:
            anotar("✗ wndproc: %s: %s" % (type(e).__name__, e))
        return u32.DefWindowProcW(hwnd, msg, wp, lp)

    # ── tus gestos: el clic en el nido, el atajo, el icono (guardar y llamar: UN modelo, grande_win.paso) ──
    def abierto(self):
        """Abierto: la burbuja con su barra (chico) o la ventana grande."""
        return bool(self.barra_abierta or self.grande.visible)

    def gesto_compa(self, g, ver=None):
        """Lo que hace un gesto (Monito.gesto en la Mac): abierto, el atajo, un clic en el nido, «─», Esc o la ✕ lo
        guardan TODO; guardado, lo trae como lo dejaste (en grande o en chico). ⤢ y «⤡ Chico» cambian de tamaño y nunca
        guardan. `ver`: [agente, encargo] que la ventana grande enseña al abrirse."""
        p = GW.paso(g, self.grande.visible, self.barra_abierta, self.grande.modo)
        if self.op["guion"] and len(self.ev["pasos"]) < 400:
            self.paso("gesto", g=g, hace=p)
        if p in ("grande", "chico"):
            self.traer("un gesto")                                        # C3: escondida, lo que la abre también la trae
            self.gesto = time.monotonic()                                 # (tu clic o tu atajo: puede tomar el teclado)
        if p == "guardar":
            self.guardar_todo()
        elif p == "grande":
            self.grande.abrir(ver)
        elif p == "chico":
            self.grande.esconder("chico")                                 # (la burbuja sabe que vuelve en chico)
            self.js("WSM.barra(true)")

    def atajo(self):
        """Ctrl+Alt+Espacio (como ⌥ Espacio en la Mac): escondido, lo trae (y lo anota en visible.json); guardado, lo
        pendiente sale a la vista y se abre como lo dejaste; abierto, lo guarda todo."""
        self.traer("el atajo")
        if not self.abierto() and self.fichas.clic_en_monito():
            self.publicar()
        self.gesto = time.monotonic()
        self.gesto_compa("atajo")

    def guardar_todo(self):
        """GUARDAR (Esc, «─», la ✕ de la ventana grande, el atajo o un clic con todo abierto): la ventana grande se
        esconde (y queda anotado cómo vuelve), la burbuja con su barra se guarda y las fichas se doblan en su cabecita
        (no se pierden: un clic en el monito las vuelve a enseñar)."""
        self.grande.esconder(GW.modo_al_guardar(self.grande.visible, self.barra_abierta, self.grande.modo))
        self.js("WSM.guardar(true)")
        if self.fichas.plegar():
            self.publicar()

    def menu_icono(self):
        r = menu(self.hwnd, [(1, ("Guardar" if self.abierto() else "Llamar") + " a tu Compañero  (%s)" % ATAJO),
                             (3, "Mostrarlo" if self.escondida else "Esconderlo"),
                             (2, "Traerlo a su esquina"), (0, ""), (9, "Salir")])
        if r == 1:
            self.traer("el menú")
            self.gesto = time.monotonic()
            self.gesto_compa("menu")
        elif r == 3:
            if self.escondida:
                self.traer("el menú")
            else:
                self.anotar_visible(False)
                self.esconder("el menú")
        elif r == 2:
            self.traer("el menú")
            ps = self.pantallas()
            self.llegar(L.colocar(L.de_fabrica(ps[L.principal(ps)]), ps))
        elif r == 9:
            self.cerrar()

    # ── C3 · visible.json: escondida o a la vista (lo escriben el hub y `abrir.py mostrar|ocultar`) ──
    def mirar_visible(self):
        """Cada segundo: lo que cambió en visible.json desde la última vez (y que no escribió esta cáscara), se aplica."""
        leido = V.leer(self.op["estado"])
        v = LW.aplicar(leido, self.marca_visible)
        if v is None:
            return
        self.marca_visible = leido
        if v:
            self.mostrar("visible.json")
        else:
            self.esconder("visible.json")

    def anotar_visible(self, si):
        try:
            self.marca_visible = V.escribir(si, self.op["estado"])
        except OSError as e:
            anotar("✗ no pude escribir visible.json: %s" % e)

    def esconder(self, quien):
        """Fuera de la pantalla, sin activar nada: primero se guarda todo (la barra, las fichas dobladas)."""
        if self.escondida:
            return
        self.guardar_todo()
        self.escondida = self.fichas.escondida = True
        self.pizarra.quitar(PW.QUITADA_ESCONDER)                         # F3: la pizarra no se queda (se puede retomar)
        u32.ShowWindow(self.hwnd, w32.SW_HIDE)
        self.paso("escondida", por=quien, visible=bool(u32.IsWindowVisible(self.hwnd)))
        self.publicar()

    def mostrar(self, quien):
        """Otra vez en su nido (guardado, como lo dejaste), sin tomar el foco."""
        if not self.escondida:
            return
        self.escondida = self.fichas.escondida = False
        u32.ShowWindow(self.hwnd, SW_SHOWNOACTIVATE)
        self.paso("a_la_vista", por=quien, visible=bool(u32.IsWindowVisible(self.hwnd)),
                  foco_intacto=(u32.GetForegroundWindow() != self.hwnd))
        self.publicar()

    def traer(self, quien):
        """El atajo, el icono o «Llamar» con la bolita escondida: se vuelve a ver y queda escrito (el hub dice «visible»)."""
        if not self.escondida:
            return
        self.mostrar(quien)
        self.anotar_visible(True)

    def al_abrir_barra(self, abierta):
        """La barra se abrió o se cerró. El teclado solo se toma si TÚ la llamaste; al cerrarla vuelve a donde estaba."""
        self.barra_abierta = abierta
        if abierta:
            if L.puede_tomar_teclado(time.monotonic(), self.gesto, self.op["fantasma"]):
                self.foco_previo = u32.GetForegroundWindow()
                u32.SetForegroundWindow(self.hwnd)
                if self.ctrl:
                    com(self.ctrl, 12, C.c_int)(0)                      # MoveFocus: el teclado, a la página
                self.paso("teclado_tomado")
        elif self.foco_previo:
            previo, self.foco_previo = self.foco_previo, None
            if u32.IsWindow(previo) and u32.GetAncestor(u32.GetForegroundWindow(), 2) == self.hwnd:
                u32.SetForegroundWindow(previo)

    # ── el arrastre (la burbuja avisa que empezó; aquí se sigue al ratón hasta que lo sueltas) ──
    def empezar_arrastre(self):
        if self.arr:
            return
        self.cancelar_movimiento()                                       # (si lo tomas a medio acomodo, de ahí lo tomas)
        self.arr = L.Arrastre(L.nido_en_panel(self.marco(), self.lado, self.escala), self.raton())
        self.js("WSM.agarrar ? WSM.agarrar(true) : WSM.arrastre(true)")
        u32.SetTimer(self.hwnd, 2, 15, None)

    def tic_arrastre(self):
        if not self.arr:
            u32.KillTimer(self.hwnd, 2)
            return
        if self.boton():
            self.arr.mover(self.raton())
            v = self.arr.ventana(self.lado, self.escala, (L.ancho(self.col["ventana"]), L.alto(self.col["ventana"])))
            u32.SetWindowPos(self.hwnd, None, v[0], v[1], 0, 0, 0x0001 | 0x0010 | 0x0004)     # solo se mueve
            return
        u32.KillTimer(self.hwnd, 2)
        arr, self.arr = self.arr, None
        arr.mover(self.raton())
        self.js("WSM.agarrar ? WSM.agarrar(false) : null;WSM.arrastre(false)")    # baja con su rebote
        col = arr.soltar(self.pantallas())
        self.paso("soltado", nido=list(col["nido"]), lado=list(col["lado"]), pantalla=col["pantalla"],
                  escala=col["escala"], ventana=list(col["ventana"]))
        self.llegar(col)

    # ── al soltarlo: el acomodo (a su lugar dentro de la pantalla) y, si cambia de lado o de tamaño, la mudanza ──
    def llegar(self, col, guardar=True):
        """El nido llega a su lugar con un acomodo corto (no de un brinco); luego, si cambia hacia dónde abre o el
        tamaño de la ventana, se muda (Monito.llegar en la Mac)."""
        self.cancelar_movimiento()
        self.t_soltado = time.monotonic()
        v = tuple(self.marco())
        hasta = L.Arrastre(col["nido"], (0, 0)).ventana(self.lado, self.escala, (L.ancho(v), L.alto(v)))
        if hasta == v or not w32.animaciones():
            self.tras_llegar(col, guardar)
            return
        self.acomodo_ = {"desde": v, "hasta": hasta, "t0": time.monotonic(), "col": col, "guardar": guardar}
        u32.SetTimer(self.hwnd, 4, 15, None)

    def tic_acomodo(self):
        a = self.acomodo_
        if not a:
            u32.KillTimer(self.hwnd, 4)
            return
        t = time.monotonic() - a["t0"]
        r = L.acomodo(a["desde"], a["hasta"], t)
        u32.SetWindowPos(self.hwnd, None, r[0], r[1], 0, 0, 0x0001 | 0x0010 | 0x0004)       # solo se mueve
        if t >= L.ACOMODO_S:
            u32.KillTimer(self.hwnd, 4)
            self.acomodo_ = None
            self.tras_llegar(a["col"], a["guardar"])

    def tras_llegar(self, col, guardar):
        v = self.marco()
        if col["escala"] != self.escala or LW.se_muda(self.lado, col["lado"], (L.ancho(v), L.alto(v)),
                                                       (L.ancho(col["ventana"]), L.alto(col["ventana"]))):
            self.mudarse(col, guardar)
        else:
            self.poner(col, guardar=guardar)

    def mudarse(self, col, guardar):
        """Cambia hacia dónde abre (o su tamaño) sin que el nido brinque: una foto del nido (una ventanita encima,
        idéntica) lo tapa; la página esconde su nido y lo que tiene abierto (1); la ventana se pone del lado nuevo y la
        página se acomoda y lo vuelve a enseñar (2); la foto se va. Cada fase la contesta la página cuando ya se pintó;
        si no contesta en 0.4 s, sigue sola (nunca se queda a medias). Espera a que el nido baje de su rebote."""
        espera = 0.36 - (time.monotonic() - getattr(self, "t_soltado", 0.0))
        self.mudanzas += 1
        n = self.mudanzas
        self.mudanza = {"n": n, "col": col, "guardar": guardar, "fase": 0, "contesto": []}
        if espera > 0.02:
            u32.SetTimer(self.hwnd, 3, int(espera * 1000), None)        # (el timer 3 la arranca: fase 0)
            return
        self.mudanza_fase_1()

    def mudanza_fase_1(self):
        m = self.mudanza
        v = self.marco()
        nd, a = L.nido_en_panel(v, self.lado, self.escala), L.esc(L.ADENTRO, self.escala)
        self.foto_mudanza = w32.foto_nido((nd[0] - a, nd[1] - a, nd[2] + a, nd[3] + a))
        m["fase"] = 1
        self.paso("mudanza", n=m["n"], foto=bool(self.foto_mudanza), lado=list(m["col"]["lado"]))
        self.js("WSM.mudanza ? WSM.mudanza(1, %d) : null" % m["n"])
        u32.SetTimer(self.hwnd, 3, 400, None)

    def mudanza_por_tiempo(self):
        u32.KillTimer(self.hwnd, 3)
        m = self.mudanza
        if not m:
            return
        if m["fase"] == 0:
            self.mudanza_fase_1()
            return
        m.setdefault("sin_contestar", []).append(m["fase"])
        self.mudanza_sigue(m["fase"], m["n"], de_la_pagina=False)

    def mudanza_sigue(self, fase, n, de_la_pagina=True):
        """La página contestó una fase (o se le acabó el tiempo)."""
        m = self.mudanza
        if not m or m["n"] != n or fase != m["fase"]:
            return
        u32.KillTimer(self.hwnd, 3)
        if de_la_pagina:
            m["contesto"].append(fase)
        if fase == 1:
            m["fase"] = 2                                                # escondido: la ventana, del lado nuevo
            self.poner(m["col"], guardar=m["guardar"])
            self.js("WSM.mudanza ? WSM.mudanza(2, %d) : null" % n)
            u32.SetTimer(self.hwnd, 3, 400, None)
        else:
            self.terminar_mudanza()

    def terminar_mudanza(self):
        m, self.mudanza = self.mudanza, None
        if not m:
            return
        u32.KillTimer(self.hwnd, 3)
        if m["fase"] < 2:                                                # se cortó antes: que quede donde va
            self.poner(m["col"], guardar=m["guardar"])
        self.js("WSM.mudanza ? WSM.mudanza(0, %d) : null" % m["n"])      # (por si se cortó: todo a la vista)
        foto, self.foto_mudanza = self.foto_mudanza, None
        if foto:
            u32.DestroyWindow(foto)
        self.paso("mudanza_lista", n=m["n"], contesto=m["contesto"], sin_contestar=m.get("sin_contestar", []),
                  foto_quitada=bool(foto) and not u32.IsWindow(foto))

    def cancelar_movimiento(self):
        """Otro arrastre, un cambio de pantallas o «Traerlo a su esquina»: el acomodo se queda donde iba y una mudanza a
        medias se termina."""
        if self.acomodo_:
            u32.KillTimer(self.hwnd, 4)
            self.acomodo_ = None
        if self.mudanza:
            self.terminar_mudanza()

    # ── WebView2, por COM a mano ──
    def crear_webview(self):
        pv, dll = motor_webview2()
        if not pv:
            raise OSError(dll)
        self.paso("motor", version=pv)
        C.oledll.ole32.CoInitializeEx(None, 2)                          # un hilo, con su bomba de mensajes
        self._dll = C.WinDLL(dll, winmode=0x8)
        crear = self._dll.CreateWebViewEnvironmentWithOptionsInternal
        crear.argtypes = [C.c_bool, C.c_int, C.c_wchar_p, C.c_void_p, C.c_void_p]
        crear.restype = HRESULT
        os.makedirs(self.op["datos"], exist_ok=True)
        h = Oido(IID_EnvHecho, [HRESULT, C.c_void_p], self.al_entorno, "entorno")
        r = crear(True, 0, self.op["datos"], None, h.ptr)
        if r != 0:
            raise OSError("CreateWebViewEnvironmentWithOptionsInternal: 0x%08X" % (r & 0xFFFFFFFF))

    def al_entorno(self, hr, env):
        if hr != 0 or not env:
            self.fallo("el entorno de WebView2 no se creó: 0x%08X" % (hr & 0xFFFFFFFF))
            return
        self.env = retener(env)
        h = Oido(IID_CtrlHecho, [HRESULT, C.c_void_p], self.al_controlador, "controlador")
        com(self.env, 3, W.HWND, C.c_void_p)(self.hwnd, h.ptr)          # CreateCoreWebView2Controller

    def escala_de_prueba(self):
        """Con pantallas de mentira (--pantallas) la página se pinta a la escala de SU pantalla de mentira
        (ICoreWebView2Controller3): así se prueba el 125 % y el 150 % en una PC que solo tiene 100 %."""
        c3 = C.c_void_p()
        try:
            com(self.ctrl, 0, C.POINTER(GUID), C.POINTER(C.c_void_p))(C.byref(guid(w32.IID_Controller3)), C.byref(c3))
            com(c3.value, 31, C.c_int)(0)                               # put_ShouldDetectMonitorScaleChanges(false)
            com(c3.value, 29, C.c_double)(float(self.escala))           # put_RasterizationScale
        except OSError as e:
            anotar("✗ escala de prueba: %s" % e)

    def al_controlador(self, hr, ctrl):
        if hr != 0 or not ctrl:
            self.fallo("el controlador de WebView2 no se creó: 0x%08X" % (hr & 0xFFFFFFFF))
            return
        self.ctrl = retener(ctrl)
        web = C.c_void_p()
        com(self.ctrl, 25, C.POINTER(C.c_void_p))(C.byref(web))         # get_CoreWebView2
        self.web = web.value
        v = self.col["ventana"]
        com(self.ctrl, 6, RECT)(RECT(0, 0, L.ancho(v), L.alto(v)))      # put_Bounds
        com(self.ctrl, 4, C.c_int)(1)                                   # put_IsVisible
        if self.op["pantallas"]:
            self.escala_de_prueba()
        c2 = C.c_void_p()                                               # el fondo de la página, transparente
        try:
            com(self.ctrl, 0, C.POINTER(GUID), C.POINTER(C.c_void_p))(C.byref(guid(IID_Controller2)), C.byref(c2))
            com(c2.value, 27, COLOR)(COLOR(0, 0, 0, 0))                 # put_DefaultBackgroundColor
        except OSError as e:
            self.paso("fondo_transparente", ok=False, error=str(e))
        # F1 · sin menú del clic derecho, DevTools, teclas del navegador (F5, Ctrl+P…), zoom (Ctrl+rueda) ni autollenado
        self.paso("ajustes", **w32.ajustar_webview2(self.web))
        ficha = C.c_int64()
        self._oido_msg = Oido(IID_Mensaje, [C.c_void_p, C.c_void_p], self.al_mensaje, "mensaje")
        com(self.web, 34, C.c_void_p, C.POINTER(C.c_int64))(self._oido_msg.ptr, C.byref(ficha))
        # M-3 de la Mac: la burbuja solo carga SU página
        self._oido_nav = Oido(IID_NavInicio, [C.c_void_p, C.c_void_p], self.al_navegar, "navegar")
        com(self.web, 7, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nav.ptr, C.byref(ficha))
        # F1 · un enlace que pide otra ventana (target=_blank, window.open): nunca un navegador suelto
        self._oido_nueva = Oido(w32.IID_VentanaNueva, [C.c_void_p, C.c_void_p], self.al_pedir_ventana, "ventana nueva")
        com(self.web, 44, C.c_void_p, C.POINTER(C.c_int64))(self._oido_nueva.ptr, C.byref(ficha))
        # F1 · la página por su host virtual (ASCII aunque la carpeta lleve «ñ» o acentos); si no se pudo, su file:///
        if not w32.host_virtual(self.web, LW.HOST, LW.carpeta_de(self.op["html"])):
            self.url = LW.url_archivo(self.op["html"])
        self.paso("direccion", url=self.url, virtual=self.url.startswith("https://"))
        # la burbuja llama a window.webkit.messageHandlers.ws (la Mac): aquí se lo damos sobre chrome.webview
        puente_js = ("(function(){if(!window.chrome||!window.chrome.webview)return;"
                     "window.webkit=window.webkit||{};window.webkit.messageHandlers=window.webkit.messageHandlers||{};"
                     "window.webkit.messageHandlers.ws={postMessage:function(o){window.chrome.webview.postMessage(o);}};})();")
        com(self.web, 27, C.c_wchar_p, C.c_void_p)(puente_js, None)     # AddScriptToExecuteOnDocumentCreated
        com(self.web, 5, C.c_wchar_p)(self.url)                         # Navigate
        self.paso("navegar")

    def al_navegar(self, _web, args):
        uri = w32.texto_com(com(args, 3, C.POINTER(C.c_void_p)))       # get_Uri
        if not LW.misma_pagina(uri, self.url):                          # (comparada ya normalizada: acentos, %XX, NFC)
            com(args, 8, C.c_int)(1)                                    # put_Cancel
            anotar("✗ navegación negada: %s" % uri[:80])

    def al_pedir_ventana(self, _web, args):
        """Un enlace que pide otra ventana: nunca se abre un navegador suelto (Handled). Si fue tu clic en un enlace
        http(s), va a tu navegador (lo mismo que «Abrir» de un enlace); si no, se ignora."""
        uri = w32.texto_com(com(args, 3, C.POINTER(C.c_void_p)))       # get_Uri
        tuyo = C.c_int(0)
        try:
            com(args, 8, C.POINTER(C.c_int))(C.byref(tuyo))             # get_IsUserInitiated
        except OSError:
            pass
        com(args, 6, C.c_int)(1)                                        # put_Handled: ninguna ventana nueva
        self.paso("ventana_pedida", tuyo=bool(tuyo.value), sitio=FW.host(uri) or "")
        if tuyo.value:
            self.abrir_enlace({"url": uri, "agente": ""}, persona=self.clic_reciente())

    def al_mensaje(self, _web, args):
        origen = w32.texto_com(com(args, 3, C.POINTER(C.c_void_p)))    # get_Source
        if not LW.misma_pagina(origen, self.url):
            anotar("✗ mensaje de otra página: %s" % origen[:80])
            return
        p = C.c_void_p()
        com(args, 4, C.POINTER(C.c_void_p))(C.byref(p))                 # get_WebMessageAsJson
        texto = C.wstring_at(p.value) if p.value else ""
        C.windll.ole32.CoTaskMemFree(p)
        try:
            d = json.loads(texto)
        except ValueError:
            return
        if isinstance(d, dict) and isinstance(d.get("op"), str):
            self.mensaje(d)

    def js(self, codigo, al_volver=None):
        if not self.web or self.cerrando:
            return
        h = Oido(IID_ScriptHecho, [HRESULT, C.c_wchar_p], lambda hr, r: al_volver(r), "script").ptr if al_volver else None
        com(self.web, 29, C.c_wchar_p, C.c_void_p)(codigo, h)           # ExecuteScript

    def foto(self, nombre, luego=None):
        """Una foto de lo que pinta SU página (no de la pantalla): Page.captureScreenshot, por el propio WebView2."""
        def hecho(hr, r):
            try:
                datos = base64.b64decode(json.loads(r)["data"])
                info = png_info(datos)
                if self.op["evidencia"]:
                    with open(os.path.join(self.op["evidencia"], nombre + ".png"), "wb") as fh:
                        fh.write(datos)
                # (con la región de la ventana en ese momento: lo que de verdad se ve; probar_win lo compone)
                self.fotos[nombre] = dict(info, zonas=self.zonas, radios=self.radios, escala=self.escala)
                self.paso("foto_" + nombre, **info)
            except Exception as e:
                self.paso("foto_" + nombre, error="%s: %s (hr 0x%08X)" % (type(e).__name__, e, hr & 0xFFFFFFFF))
            if luego:
                luego()
        h = Oido(IID_CDPHecho, [HRESULT, C.c_wchar_p], hecho, "foto")
        com(self.web, 36, C.c_wchar_p, C.c_wchar_p, C.c_void_p)("Page.captureScreenshot", '{"format":"png"}', h.ptr)

    def js2(self, codigo):
        """A la burbuja y, si existe, a la ventana grande (las dos pintan las mismas tarjetas)."""
        self.js(codigo)
        self.grande.js(codigo)

    # ── lo que pide la burbuja (como Monito.mensaje en la Mac); `desde_grande`: lo pidió la ventana grande ──
    def mensaje(self, d, desde_grande=False):
        k = d["op"]
        if k != "zonas" and not desde_grande and len(self.ev["ops_burbuja"]) < 200:
            self.ev["ops_burbuja"].append(k)
        que = LW.que_hago(k)
        if k in ("mandar", "responder"):
            self.encargos.observar(d)                                     # F2: el recado de un encargo es tuyo
        if k == "elegir" and isinstance(d.get("agente"), str) and d["agente"]:
            # cambiaste de agente en una de las dos páginas: la otra lo sigue (el puente solo habla del elegido)
            self.elegido = d["agente"]
            (self.js if desde_grande else self.grande.js)("WSM.elegir(%s,false)" % json.dumps(d["agente"]))
        if k == "listo":
            self.listo = True
            self.paso("burbuja_lista")
            self.js("WSM.lado(%s,%s)" % (json.dumps(self.lado[0]), json.dumps(self.lado[1])))
            self.js(LW.js_saludo(guion=bool(self.op["guion"])))          # F1: {version, capacidades, sistema, atajo}
            self.pintado = ""
            self.publicar()
            if self.atajo_mal and not self.atajo_dicho:                   # otro programa tiene el atajo: una vez
                self.atajo_dicho = True
                self.js("WSM.recibir(%s)" % json.dumps(json.dumps({"t": "aviso", "texto": LW.AVISO_ATAJO}, ensure_ascii=False)))
            p, self.avisos_estado = self.avisos_estado, []
            for texto in p:
                self.aviso_estado(texto)
            if self.puente is None:
                self.arrancar_puente()
            p, self.pendientes = self.pendientes, []
            for linea in p:
                self.al_monito(linea)
        elif k == "zonas":
            # la página ya manda el redondeo de cada esquina (29_windows.js); una de antes, sin él: se le pregunta
            self.poner_zonas(d.get("zonas") or [], d.get("radios") if isinstance(d.get("radios"), list) else None)
            if self.mudanza and self.mudanza["fase"] == 1 and len(self.ev.setdefault("zonas_mudando", [])) < 20:
                self.ev["zonas_mudando"].append(d.get("zonas") or [])
        elif k == "mudanza":
            try:
                self.mudanza_sigue(int(d.get("fase") or 0), int(d.get("n") or -1))
            except (TypeError, ValueError):
                pass
        elif k == "llamar":
            # un clic tuyo en el nido: guardado y con fichas dobladas, las ENSEÑA; abierto, lo guarda todo; si no, lo
            # trae como lo dejaste (la barra o la ventana grande)
            self.gesto = time.monotonic()
            if not self.abierto() and self.fichas.clic_en_monito():
                self.publicar()
            else:
                self.gesto_compa("clic_monito")
        elif k == "barra":
            self.al_abrir_barra(bool(d.get("abierta")))
            self.oir()
        elif k == "arrastrar":
            self.empezar_arrastre()
        elif k == "guardar":
            # la burbuja ya se guardó sola (Esc o su «×»): que se guarde TODO lo demás (la ventana grande, las fichas)
            if self.abierto():
                self.gesto_compa("esc")
            elif self.fichas.plegar():
                self.publicar()
        elif k == "pide":
            # una pregunta o una propuesta de encargo con su chat cerrado: su ficha junto al nido, UNA vez
            a = d.get("agente") if isinstance(d.get("agente"), str) else ""
            if a and d.get("que") == "pregunta" and self.fichas.pregunta(a, d.get("hay") is True, d.get("ya") is True):
                self.publicar()
            elif d.get("que") == "propuesta":
                self.pide_propuesta(d)
        elif k == "encargo_proponer":
            self.proponer(d)
        elif k == "encargo_recado":
            self.recado_encargo(d)
        elif k == "encargo_decidir":
            # su tarjeta en el chat (de la burbuja o de la ventana grande): «Encargar» lanza el trabajo, así que pide lo
            # mismo que su ficha: el clic de una persona sobre ESE botón en ESA ventana (Raw Input, con el marco `r`)
            persona = (self.grande.clics if desde_grande else self.clics).gastar(d.get("r"), time.time())
            self.decidir_encargo(d.get("id"), d.get("decision"), d, persona=persona)
        elif k == "toques":
            try:
                self.fichas.toques = max(0, min(99, int(d.get("n") or 0)))
            except (TypeError, ValueError):
                self.fichas.toques = 0
            self.contador()
        elif k == "copiar_texto":
            self.copiar_texto(d)
        elif k == "abrir_enlace":
            self.abrir_enlace(d, persona=(self.grande.clics if desde_grande else self.clics).gastar(d.get("r"), time.time()))
        elif k == "grande":
            # ⤢ (o «Ver» de un toque) en la burbuja: la ventana grande. Sus botones («─», «⤡ Chico») llegan por su lado.
            self.gesto_compa(GW.gesto_de(d), ver=GW.ver_de(d))
        elif k == "grande_estado":
            # la burbuja (al cargar) pregunta cómo lo dejaste; si la ventana grande está a la vista, se le dice
            self.js("WSM.modo(%s)" % json.dumps(self.grande.modo))
            if self.grande.visible:
                self.js("typeof WSMEntregas!=='undefined'&&WSMEntregas.grandeFuera&&WSMEntregas.grandeFuera(true,'grande')")
        elif k == "borrador":
            # C4: lo que escribes en una página pasa a la otra (gana el más nuevo; nunca va al puente)
            b = self.borradores.poner(d)
            if b:
                (self.js if desde_grande else self.grande.js)(GW.Borradores.js(b))
        elif k == "entrega_abrir":
            # «Abrir» y «Mostrar en el Explorador» de una entrega: por la página (/api/front/abrir: solo lo de su
            # cerebro; «revelar» es explorer /select), que contesta sola
            self.al_puente({"op": "abrir", "agente": str(d.get("agente") or ""), "ruta": str(d.get("ruta") or ""),
                            "modo": "revelar" if d.get("modo") == "revelar" else "abrir"})
        elif k == "entrega_copiar":
            self.copiar_archivo(d)
        elif que == "ficha":
            self.ficha_de_la_burbuja(d, desde_grande)
        elif que == "no_disponible":
            self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.hecho(%s)" % json.dumps(
                {"que": "no_" + k.split("_", 1)[-1], "ok": False, "texto": LW.NO_EN_WINDOWS,
                 "agente": str(d.get("agente") or ""), "ruta": str(d.get("ruta") or "")}, ensure_ascii=False))
        elif que == "ignorar":
            if not k.startswith(("guion_", "zonas_")) and k not in ("volver", "mudanza", "medir", "grande_asa", "manos_listo"):
                anotar("⇠ %s (en Windows todavía no)" % k)
        else:
            self.al_puente(d)

    # ── F1 · las fichas junto al nido (fichas_win arma; la página pinta; un botón solo vale con tu clic) ──
    def publicar(self):
        """Lo que la página pinta junto al nido (WSMWin.fichas) y el número del nido (WSMActuar.fichas), si cambió; el
        contador del icono; y el oído del ratón (solo con una ficha a la vista o la barra abierta)."""
        e = self.fichas.para_pagina(visible=not self.escondida)
        k = json.dumps(e, ensure_ascii=False, sort_keys=True)
        if k != self.pintado and self.listo:
            self.pintado = k
            self.js("typeof WSMWin!=='undefined'&&WSMWin.fichas(%s)" % k)
            self.fichas_js = "typeof WSMActuar!=='undefined'&&WSMActuar.fichas(%s)" % json.dumps(
                {"n": e["n"], "plegada": e["plegada"], "fichas": e["fichas"]}, ensure_ascii=False)
            self.js2(self.fichas_js)                                      # (y la columna «Te esperan» del grande)
            if self.op["guion"] and len(self.ev["fichas"]) < 60:
                self.ev["fichas"].append({"s": round(time.monotonic() - self.t0, 2), "n": e["n"], "plegada": e["plegada"],
                                          "abierta": (e["abierta"] or {}).get("id"), "posicion": e["posicion"],
                                          "cabezas": [c["id"] for c in e["cabezas"]], "mas": e["mas"]})
        if self.fichas.llegaron and self.listo:
            self.fichas.llegaron = 0
            self.js("typeof WSMActuar!=='undefined'&&WSMActuar.fichaLlego()")    # el brinco de «te necesita»
        self.contador()
        self.oir()

    def ficha_de_la_burbuja(self, d, desde_grande=False):
        k = d["op"]
        if k == "ficha_ver":
            if self.fichas.ver(d):
                self.publicar()
            return
        if k != "ficha_tocar":
            return
        antes = len(self.fichas.rechazos)
        if desde_grande:                                                  # «Te esperan» de la ventana grande: SU clic
            persona = self.grande.clics.gastar(d.get("r"), time.time())
            ops, efecto = self.fichas.tocar_desde_ventana(d, persona)
        else:
            persona = self.clics.gastar(d.get("r"), time.time())
            ops, efecto = self.fichas.tocar(d, persona)
        if len(self.fichas.rechazos) > antes:
            self.ev["rechazos"].append(list(self.fichas.rechazos[-1]))
        for o in ops:
            self.al_puente(o)
        if efecto and efecto[0] == "contestar":                          # «Contestar» de una pregunta: su chat, por ti
            self.gesto = time.monotonic()
            self.js("try{WSM.elegir(%s,true)}catch(e){}" % json.dumps(efecto[1]))
            if not self.barra_abierta:
                self.js("WSM.barra(true)")
        elif efecto and efecto[0] == "encargo":                          # F2 · un botón de la ficha de una propuesta
            pid, que = efecto[1], efecto[2]
            if que == "encargar":                                         # (con un motor sin acotar, ya con su casilla)
                # (fichas_win.tocar ya exigió el clic de una persona y la ficha armada)
                self.decidir_encargo(pid, "encargar", {"como_pagina": True} if efecto[3] else {}, persona=True)
            elif que == "chat":                                           # su tarjeta, en el chat de ese agente: tu clic
                self.gesto = time.monotonic()
                j = json.dumps(pid)
                self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.enFicha(%s,false)" % j)
                # (con la ventana grande a la vista, ahí: la burbuja está callada)
                (self.grande.js if self.grande.visible else self.js)(
                    "typeof WSMEntregas!=='undefined'&&WSMEntregas.verPropuesta(%s)" % j)
            else:
                self.decidir_encargo(pid, "no", {})
        self.publicar()

    # ── F2 · la propuesta de encargo (la arma la cáscara: escritorio/win/encargo_win.py; su ficha: fichas_win) ──
    def proponer(self, d):
        """«Hazme un entregable ▾» (encargo_proponer): la tarjeta, con lo que TÚ pediste. Si su chat está cerrado, la
        página pide su ficha (op «pide», que «propuesta»)."""
        t = self.encargos.proponer(d.get("agente"), d.get("pedido"), d.get("titulo"), d.get("plantilla"), d.get("archivo"),
                                   origen=d.get("origen_conv"))
        self.paso("propuesta", hay=bool(t), id=(t or {}).get("id", ""), casilla=bool(t and not t["nivel"]["acotado"]))
        if t:
            self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.propuesta(%s)" % json.dumps(t, ensure_ascii=False))

    def recado_encargo(self, d):
        """Greptile 1.3 · el pedido que corregiste en su tarjeta del chat, al pasar a su ficha (op «encargo_recado»): se
        guarda en la propuesta (lo que «Encargar» de su ficha manda) y su ficha se repinta con él."""
        pid = d.get("id") if isinstance(d.get("id"), str) else ""
        if self.encargos.recado(pid, d.get("pedido")) and self.fichas.cambiar_propuesta(pid, self.encargos.ficha(pid)):
            self.publicar()

    def pide_propuesta(self, d):
        """Su ficha junto al nido (UNA vez, y la página deja de enseñarla), o se quita. Sin propuesta viva, nada."""
        pid = d.get("id") if isinstance(d.get("id"), str) else ""
        hay = d.get("hay") is True
        datos = self.encargos.ficha(pid) if hay else None
        if self.fichas.propuesta(pid, hay, d.get("ya") is True, datos):
            self.publicar()
        if hay and datos:
            self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.enFicha(%s,true)" % json.dumps(pid))

    def decidir_encargo(self, pid, decision, d, persona=False):
        """«Encargar», «Mejor aquí, corto» o «No» (de su ficha o de su tarjeta en el chat). «Encargar» manda el encargo
        al puente con el origen de su plática, solo con `persona` (el clic de una persona, ya comprobado); su ficha se va
        y la página lo sabe. Sin ese clic no sale nada: queda anotado y la tarjeta vuelve a esperar."""
        base = self.encargos.base_nombre(pid)
        r = self.encargos.decidir(pid, decision, d if isinstance(d, dict) else {}, persona=persona)
        if r is None:
            return
        op, dec = r
        if dec.get("sin_clic"):
            self.ev["rechazos"].append([pid, decision, "sin clic de una persona"])
            del self.ev["rechazos"][:-40]
            self.paso("encargo_sin_clic", id=pid)
            self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.decidido(%s)" % json.dumps(dec, ensure_ascii=False))
            return
        self.paso("encargo_decidido", decision=decision, manda=bool(op), esperaba=bool(dec.get("esperaba")))
        if op:
            self.al_puente(op)
        if self.fichas.propuesta(pid, False):
            self.publicar()
        self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.decidido(%s)" % json.dumps(dec, ensure_ascii=False))
        e = self.esperan.pop(pid, None)                                   # F3: la herramienta del agente que esperaba
        if e:
            e["fin"](200, {"ok": True, "texto": EW.decision_texto(decision, base)})

    # ── F3 · la propuesta que pide el AGENTE (su herramienta `encargar`, por el puerto de las manos) ──
    def encargar_del_agente(self, args, fin):
        """La misma tarjeta (con lo que TÚ escribiste, nunca lo que dice el agente) y, con el chat cerrado, su ficha. Su
        herramienta espera tu decisión (EW.ESPERA); nada se encarga sin el clic de una persona."""
        agente = self.turno.agente if self.turno else ""
        if not agente:
            fin(200, {"ok": False, "texto": EW.SIN_TURNO})
            return
        args = args if isinstance(args, dict) else {}
        t = self.encargos.proponer(agente, "", args.get("titulo"), args.get("plantilla"), "",
                                   origen=EW.origen_del_agente(agente), base=EW.base_de(args), del_agente=True)
        self.paso("propuesta", hay=bool(t), id=(t or {}).get("id", ""), de="agente", cambio=bool(t and t.get("base")))
        if not t:
            fin(200, {"ok": False, "texto": EW.SIN_RECADO})
            return
        self.esperan[t["id"]] = {"fin": fin, "hasta": time.monotonic() + self.op.get("espera_encargo", EW.ESPERA)}
        self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.propuesta(%s)" % json.dumps(t, ensure_ascii=False))

    def vencer_encargos(self, ahora):
        """Lo que su herramienta esperaba ya pasó: se le dice que quedó ahí; la ficha (y la tarjeta) lo dicen."""
        for pid in [p for p, e in self.esperan.items() if ahora > e["hasta"]]:
            e = self.esperan.pop(pid)
            e["fin"](200, {"ok": True, "texto": EW.decision_texto("tiempo")})
            if self.encargos.vencer(pid):
                self.paso("encargo_vencido", id=pid)
                if self.fichas.cambiar_propuesta(pid, self.encargos.ficha(pid)):
                    self.publicar()
                self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.vencio&&WSMEntregas.vencio(%s)" % json.dumps(pid))

    def oir(self):
        """Raw Input del ratón: solo mientras hay una ficha a la vista o la barra abierta (lo que se puede aprobar con
        un clic). Lo demás del tiempo, ni se oye."""
        quiere = bool(self.hwnd and not self.escondida and (self.barra_abierta or self.fichas.bandeja.la_abierta
                                                            or self.grande.visible))
        if quiere != self.oyendo:
            self.oyendo = quiere and w32.oir_raton(self.hwnd, True)
            if not quiere:
                w32.oir_raton(self.hwnd, False)

    def al_raton(self, lp):
        """Un botón del ratón apretado o soltado. Solo cuenta el de un ratón de verdad (lo inyectado no trae aparato),
        y solo si fue sobre ESTA ventana: se anota dónde (en la página) para gastarlo en ESE botón, una vez."""
        quien = w32.boton_raw(lp)
        if quien != "persona":
            return
        x, y = self.raton()
        raiz = u32.GetAncestor(u32.WindowFromPoint(W.POINT(x, y)), 2)
        if raiz and self.grande.hwnd and raiz == self.grande.hwnd:
            self.grande.anotar_clic(x, y)                                 # F2: en la ventana grande, SU clic
            return
        if raiz != self.hwnd:
            return
        m = self.marco()
        self.clics.anotar((x - m[0]) / float(self.escala), (y - m[1]) / float(self.escala), time.time())

    def clic_reciente(self):
        """¿Hubo un clic de una persona en esta ventana hace un instante? (para lo que no trae el marco de su botón)"""
        c = self.clics.ultimo
        if not c or not (0 <= time.time() - c["t"] < FW.VIGENCIA):
            return False
        self.clics.ultimo = None
        return True

    # ── F1 · copiar su respuesta y abrir un enlace ──
    def copiar_texto(self, d):
        t = str(d.get("texto") or "")[:200000]
        if self.op["fantasma"]:                                           # pruebas: el portapapeles de nadie se toca
            ok, ensayo = True, True
        else:
            ok, ensayo = w32.copiar(self.hwnd, t), False
        self.paso("copiado", letras=len(t), ok=ok, ensayo=ensayo)
        self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.hecho(%s)" % json.dumps(
            {"que": "copiado_texto", "ok": ok, "agente": str(d.get("agente") or ""), "ruta": "", "ensayo": ensayo}))

    def hecho(self, que, ok, agente="", ruta="", **mas):
        """Lo que pasó con un botón de una entrega (WSMEntregas.hecho), a las dos páginas."""
        self.js2("typeof WSMEntregas!=='undefined'&&WSMEntregas.hecho(%s)" % json.dumps(
            dict({"que": que, "ok": bool(ok), "agente": str(agente or ""), "ruta": str(ruta or "")}, **mas),
            ensure_ascii=False))

    def copiar_archivo(self, d):
        """F2 · «Copiar el archivo» de una entrega: el archivo de verdad (el que la página dio por bueno) al portapapeles,
        como CF_HDROP. Si la cáscara todavía no lo conoce, lo dice y la burbuja lo pide (como la Mac: «sin_ruta»)."""
        a, r = str(d.get("agente") or ""), str(d.get("ruta") or "")
        ruta = self.entregas.ruta(a, r)
        if not ruta:
            self.paso("copiado_archivo", ok=False, por="sin_ruta")
            self.hecho("sin_ruta", False, a, r)
            return
        if not os.path.isfile(ruta):
            ok, ensayo = False, False
        elif self.op["fantasma"]:                                         # pruebas: el portapapeles de nadie se toca
            ok, ensayo = True, True
        else:
            ok, ensayo = w32.copiar_archivo(self.hwnd, ruta), False
        self.paso("copiado_archivo", ok=ok, ensayo=ensayo, archivo=os.path.basename(ruta))
        self.hecho("copiado", ok, a, r, ensayo=ensayo)

    def abrir_enlace(self, d, persona):
        """«Abrir» de un enlace del chat: solo con tu clic en ESE botón, y solo http o https; va a tu navegador. Lo que
        pasó vuelve en una línea ({t: 'enlace'})."""
        url = str(d.get("url") or "").strip()[:2000]
        try:
            from urllib.parse import urlsplit
            p = urlsplit(url)
            bien = p.scheme.lower() in ("http", "https") and bool(p.hostname) and not p.username and not p.password
        except ValueError:
            bien = False
        sitio = FW.host(url) or "esa dirección"
        if not persona:
            ok, texto = False, "No la abrí: ábrela con un clic tuyo en «Abrir»."
        elif not bien:
            ok, texto = False, "No la abrí: solo abro direcciones http y https."
        elif self.op["fantasma"] or os.environ.get("BROWSER", "").strip().lower() in ("true", "false", "none", ":"):
            ok, texto = True, "La abriría en tu navegador: %s (ensayo)." % sitio
        else:
            try:
                os.startfile(url)                                         # el navegador del sistema (no uno suelto)
                ok, texto = True, "Abrí %s en tu navegador." % sitio
            except OSError:
                ok, texto = False, "No pude abrir %s." % sitio
        self.paso("enlace", ok=ok, persona=bool(persona), sitio=sitio)
        self.js2("WSM.recibir(%s)" % json.dumps(json.dumps({"t": "enlace", "ok": ok, "texto": texto}, ensure_ascii=False)))

    def poner_zonas(self, zonas, radios=None):
        """Donde la burbuja tiene algo, la ventana existe; lo demás no (ni se pinta ni toma clics: pasan a lo de abajo).
        La Mac hace lo mismo con ignoresMouseEvents y la posición del ratón; aquí, con la región de la ventana.
        Cada pieza con el redondeo de CADA esquina (`radios`: los manda la página con sus zonas): la esquina de fuera
        del redondeo deja ver (y tocar) lo de abajo; lo transparente de adentro se vería negro. Una página de antes no
        los manda: se recorta en rectángulos y enseguida se le pregunta el redondeo (uno para las cuatro esquinas)."""
        total = g32.CreateRectRgn(0, 0, 0, 0)
        n = 0
        for x0, y0, x1, y1, esq in LW.piezas_region(zonas, radios, self.escala):
            r = g32.CreateRectRgn(x0, y0, x1, y1)
            for cuadro, elipse in LW.esquinas(x0, y0, x1, y1, esq):     # cada esquina con SU redondeo
                c, el = g32.CreateRectRgn(*cuadro), g32.CreateEllipticRgn(*elipse)
                g32.CombineRgn(c, c, el, 4)                             # RGN_DIFF: lo de la esquina fuera de la curva
                g32.CombineRgn(r, r, c, 4)
                g32.DeleteObject(c)
                g32.DeleteObject(el)
            g32.CombineRgn(total, total, r, 2)                          # RGN_OR
            g32.DeleteObject(r)
            n += 1
        self.zonas = zonas
        if radios is not None:
            self.radios = radios
        if self.op["sin_region"]:
            g32.DeleteObject(total)
        else:
            u32.SetWindowRgn(self.hwnd, total, 1)                       # la región pasa a ser de la ventana
        if n and not any(p["paso"] == "zonas" for p in self.ev["pasos"]):
            self.paso("zonas", n=n, primera=zonas[0])
        if radios is None and n and not self.op["sin_region"]:
            pedido = json.dumps(zonas)

            def con_radios(r):
                try:
                    rr = json.loads(json.loads(r))
                except (ValueError, TypeError):
                    return
                if json.dumps(self.zonas) == pedido:                    # siguen siendo esas
                    self.radios = rr
                    self.poner_zonas(zonas, rr)
            self.radios = None
            self.js("JSON.stringify(%s.map(function(z){var m=0,e=document.querySelectorAll('body *');for(var i=0;i<e.length;i++){"
                    "var b=e[i].getBoundingClientRect();if(Math.abs(b.left-z[0])<1.5&&Math.abs(b.top-z[1])<1.5&&"
                    "Math.abs(b.width-z[2])<1.5&&Math.abs(b.height-z[3])<1.5)m=Math.max(m,parseFloat(getComputedStyle(e[i])."
                    "borderTopLeftRadius)||0);}return m;}))" % pedido, al_volver=con_radios)

    def region(self):
        r = g32.CreateRectRgn(0, 0, 0, 0)
        tipo = u32.GetWindowRgn(self.hwnd, r)
        caja = RECT()
        g32.GetRgnBox(r, C.byref(caja))
        g32.DeleteObject(r)
        return {"tipo": {0: "error", 1: "vacía", 2: "un rectángulo", 3: "varios rectángulos"}.get(tipo, str(tipo)),
                "caja": [caja.left, caja.top, caja.right, caja.bottom]}

    def marco(self):
        r = RECT()
        u32.GetWindowRect(self.hwnd, C.byref(r))
        return [r.left, r.top, r.right, r.bottom]

    # ── el puente de la Mac, tal cual (escritorio/puente.py como proceso hijo, líneas de JSON) ──
    def arrancar_puente(self):
        self.puente = subprocess.Popen([w32.python_con_consola(), os.path.join(ESCRITORIO, "puente.py")], cwd=RAIZ,
                                       stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                       creationflags=0x08000000, env=dict(os.environ, PYTHONUTF8="1"))
        self.paso("puente", pid=self.puente.pid)

        def leer():
            for cruda in self.puente.stdout:
                linea = cruda.decode("utf-8", "replace").strip()
                if linea:
                    self.cola.put(linea)
                    u32.PostMessageW(self.hwnd, WM_PUENTE, 0, 0)
        threading.Thread(target=leer, name="puente", daemon=True).start()

    def al_puente(self, op):
        k = op.get("op")
        if self.op["guion"] and len(self.ev["al_puente"]) < 100 and k not in ("zonas",):
            self.ev["al_puente"].append(dict({x: op[x] for x in ("op", "agente", "id", "ids", "decision", "modo", "ref",
                                                                  "plantilla", "como_pagina") if x in op},
                                             **({"origen": bool(op.get("origen_conv"))} if k == "encargar" else {})))
        if self.op["guion"] in ("fichas", "encargo", "grande") and k in ("permiso", "permiso_despues") or \
                self.op["guion"] in ("fichas", "encargo", "encargar_agente") and k == "mandar":
            return                                                        # (la prueba solo mira qué saldría; el encargo sí va)
        if self.puente and self.puente.poll() is None:
            try:
                self.puente.stdin.write((json.dumps(op, ensure_ascii=False) + "\n").encode("utf-8"))
                self.puente.stdin.flush()
            except OSError:
                pass

    def vaciar_cola(self):
        while True:
            try:
                linea = self.cola.get_nowait()
            except queue.Empty:
                return
            if self.listo:
                self.al_monito(linea)
            else:
                self.pendientes.append(linea)

    # ── F3 · las manos del agente: su puerto (servidor_win), con su ficha, el turno y quien llama ──
    def arrancar_manos(self):
        """Su puerto en 127.0.0.1 y su ficha en manos.json (lo lee escritorio/manos_mcp.py). Un turno de antes no vale."""
        SW.borrar_turno(self.op["estado"])
        self.servidor = SW.Servidor(self.al_pedido_manos)
        puerto = self.servidor.arrancar()
        if not puerto:
            anotar("✗ no pude abrir el puerto local de las manos: la pizarra y encargar no estarán")
            self.servidor = None
            return
        try:
            SW.anotar_manos(self.op["estado"], puerto, self.servidor.token)
        except OSError as e:
            anotar("✗ no pude escribir manos.json: %s" % e)
        self.paso("manos", puerto=bool(puerto))

    def al_pedido_manos(self, nombre, args, quien, responder):
        """(En el hilo de la conexión) a la cola, y el hilo de la ventana lo atiende."""
        self.manos_cola.put((nombre, args, quien, responder))
        u32.PostMessageW(self.hwnd, WM_MANOS, 0, 0)

    def vaciar_manos(self):
        while True:
            try:
                nombre, args, quien, fin = self.manos_cola.get_nowait()
            except queue.Empty:
                return
            try:
                self.atender_manos(nombre, args, quien, fin)
            except Exception as e:
                anotar("✗ manos %s: %s: %s" % (nombre, type(e).__name__, e))
                fin(500, {"ok": False, "error": "el monito no pudo atenderlo"})

    def atender_manos(self, nombre, args, quien, fin):
        """Lo que pide el agente (Manos.atender en la Mac), ya con Host, Origin y la ficha revisados: el candado del turno
        y de quien llama (servidor_win.candado), y solo lo que esta cáscara sabe hacer."""
        porque = SW.candado(nombre, self.turno, quien, time.monotonic())
        if self.op["guion"] and len(self.ev.setdefault("manos", [])) < 60:
            self.ev["manos"].append({"herramienta": nombre, "negado": porque or "", "pid": quien.pid is not None,
                                     "de_las_manos": "manos_mcp" in (quien.comando or "")})
        if porque:
            anotar("✗ manos: %s negado (%s) · %s" % (nombre, porque[:40], json.dumps(quien.json(), ensure_ascii=False)))
            fin(200, {"ok": False, "error": porque, "sin_turno": True})
            return
        args = {k: v for k, v in (args or {}).items() if not str(k).startswith("_")}   # las «_…» solo las pone la app
        if nombre == "salud":
            fin(200, {"ok": True, "version": 3, "pid": os.getpid(), "turno": self.turno is not None,
                      "herramientas": list(SW.HERRAMIENTAS), "sistema": "windows"})
        elif nombre == "pizarra":
            self.pizarra.atender(args, self.turno.agente, fin)
        elif nombre == "encargar":
            self.encargar_del_agente(args, fin)
        else:
            fin(404, {"ok": False, "error": "No conozco la herramienta «%s»." % nombre[:60]})

    def al_turno(self, d):
        """{"t": "turno"} del puente: se abre (mandaste o contestaste desde la burbuja) o se cierra (terminó)."""
        if d.get("abierto") is True and isinstance(d.get("id"), str):
            self.abrir_turno(d["id"], str(d.get("agente") or "")[:200])
        else:
            self.cerrar_turno(d.get("id") if isinstance(d.get("id"), str) else None)

    def abrir_turno(self, id, agente):
        if not 16 <= len(id) <= 128:
            return
        self.turno = SW.Turno(id, agente, time.monotonic())
        self.ventana_activa = self.ventana_del_frente() or self.ventana_activa
        try:
            SW.anotar_turno(self.op["estado"], id, agente)
        except OSError as e:
            anotar("✗ no pude escribir turno.json: %s" % e)
        self.paso("turno", abierto=True, agente=agente)

    def cerrar_turno(self, id=None):
        if id and self.turno and self.turno.id != id:
            return                                                        # uno viejo: el abierto es otro
        if self.turno:
            self.paso("turno", abierto=False)
        self.turno = None
        SW.borrar_turno(self.op["estado"], pid=os.getpid())

    def ventana_del_frente(self):
        """La ventana que tienes enfrente al abrirse el turno (la que explica): solo su marco, nada de lo que tiene. No
        las del Compañero."""
        if self.op["fantasma"]:
            return None
        nuestras = (self.hwnd, self.grande.hwnd, self.pizarra.hwnd)
        h = u32.GetForegroundWindow()
        if h and u32.GetAncestor(h, 2) in nuestras:
            h = self.foco_previo                                          # (le escribiste en la burbuja: la de antes)
        if not h or not u32.IsWindow(h) or u32.GetAncestor(h, 2) in nuestras or not u32.IsWindowVisible(h) \
                or u32.IsIconic(h):
            return None
        r = RECT()
        u32.GetWindowRect(h, C.byref(r))
        return (r.left, r.top, r.right, r.bottom) if r.right > r.left and r.bottom > r.top else None

    def silencio(self):
        """¿En una llamada? (el micrófono o la cámara en uso: pizarra_win.silencio). En las pruebas, lo que fije el guion."""
        if self.op["fantasma"] or self.op["guion"]:
            return self.silencio_de_prueba
        return PW.silencio()

    def al_monito(self, linea):
        d = None
        if '"t"' in linea:
            try:
                d = json.loads(linea)
            except ValueError:
                d = None
        t = d.get("t") if isinstance(d, dict) else None
        if t == "fichas":
            # ronda 2 · los permisos de su motor (de todos los agentes) son fichas de la cáscara, no de la burbuja
            self.fichas.de_motor(d)
            if len(self.ev["eventos_puente"]) < 200:
                self.ev["eventos_puente"].append({"t": "fichas", "agente": d.get("agente")})
            self.publicar()
            return
        if t == "turno":                                                  # F3: el candado de las manos (no va a la burbuja)
            self.al_turno(d)
            return
        if t == "tema":                                                   # F3: el modo de Workspace, para la pizarra
            self.pizarra.tema(d.get("modo"))
            return
        if t == "agentes":
            self.fichas.agentes_llegaron(d.get("agentes"))
            self.encargos.agentes(d.get("agentes"))
            if isinstance(d.get("elegido"), str) and d["elegido"]:
                self.elegido = d["elegido"]
        if t == "entrega" and self.entregas.filtrar(d):                  # F2: su ruta de verdad se queda aquí
            linea = json.dumps(d, ensure_ascii=False)
        # F2 · la ventana grande se abre después y necesita lo que el puente dice UNA vez y no repite
        if t == "agentes":
            self.ultimos_agentes = linea
        elif t in ("encargos", "botones") and len(self.dichas) < 100:
            self.dichas["encargos|" + str(d.get("agente") or "") if t == "encargos" else "botones"] = linea
        if self.op["guion"] and isinstance(d, dict):
            resumen = {"t": t}
            for k in ("agente", "estado", "elegido"):
                if d.get(k):
                    resumen[k] = d[k]
            if t == "agentes":
                resumen["ids"] = [a.get("id") for a in d.get("agentes") or []]
            if t in ("respuesta", "parcial", "aviso") and d.get("texto"):
                resumen["texto"] = str(d["texto"])[:120]
            if t == "encargo":                                            # F2: lo que contestó la página al encargo
                resumen.update(ref=str(d.get("ref") or ""), ok=d.get("ok") is True, con_id=bool(d.get("id")),
                               error=str(d.get("error") or "")[:40])
            if len(self.ev["eventos_puente"]) < 200:
                self.ev["eventos_puente"].append(resumen)
        self.js("WSM.recibir(%s)" % json.dumps(linea))                  # como texto: nada se interpreta de más
        self.grande.recibir(linea)                                        # (y a la ventana grande, si existe)

    # ── los guiones de prueba (sin nadie mirando; nunca mueven tu ratón ni escriben con tu teclado) ──
    def tic(self):
        ahora = time.monotonic()
        if self.op["segundos"] and ahora - self.t0 > self.op["segundos"]:
            self.cerrar()
            return
        if ahora - self.t_visible >= 1.0:                               # C3: visible.json, cada segundo
            self.t_visible = ahora
            self.mirar_visible()
        if self.esperan:                                                  # F3: lo que la herramienta del agente esperaba
            self.vencer_encargos(ahora)
        if self.pizarra.ocupada and ahora - self.t_silencio >= CADA_SILENCIO:
            self.t_silencio = ahora                                       # F3: empezó una llamada: la pizarra se quita
            if self.silencio():
                self.pizarra.quitar(PW.QUITADA_LLAMADA)
        if self.listo:
            # las fichas: lo hecho se va solo y, ~20 s sin tocarlas, se doblan (con el ratón encima, no: la usas)
            encima = not self.op["fantasma"] and not self.escondida and \
                u32.GetAncestor(u32.WindowFromPoint(W.POINT(*self.raton())), 2) == self.hwnd
            if self.fichas.tic(encima=encima):
                self.publicar()
        g = self.op["guion"]
        if not g or self.fase == "fin":
            return
        if ahora - self.t0 > (170 if g in ("pizarra", "encargar_agente") else 110 if g in ("fichas", "grande") else 75):
            self.fallo("se acabó el tiempo en la fase «%s»" % self.fase)
            return
        if g == "fichas":
            self.guion_fichas(ahora)
            return
        if g == "visible":
            self.guion_visible(ahora)
            return
        if g == "encargo":
            self.guion_encargo(ahora)
            return
        if g == "grande":
            self.guion_grande(ahora)
            return
        if g == "grande_reabre":
            self.guion_grande_reabre(ahora)
            return
        if g == "aspecto":
            self.guion_aspecto(ahora)
            return
        if g in ("pizarra", "encargar_agente"):
            self.guion_f3(ahora)
            return
        vistos = self.ev["eventos_puente"]
        if g == "telon":
            if self.fase == "arranque" and self.listo and self.zonas and self.radios is not None and ahora - self.t_fase > 1.5:
                self.fase = "midiendo"
                self.medir_telon()
        elif g == "reposo":
            if self.fase == "arranque" and self.listo and self.zonas and ahora - self.t_fase > 1.5:
                self.fase = "midiendo"

                def con_dom(r):
                    try:
                        self.ev["dom"] = json.loads(json.loads(r))
                    except (ValueError, TypeError):
                        self.ev["dom"] = {}
                    self.ev["ventana_al_abrir"] = self.marco()
                    self.ev["ok"] = abs(float(self.ev["dom"].get("dpr") or 0) - self.escala) < 0.01
                    self.foto("reposo", luego=self.acabar)
                self.js("JSON.stringify({lado:WSM.s.lado,dpr:devicePixelRatio,ancho:innerWidth,alto:innerHeight})", al_volver=con_dom)
        elif g == "bandeja":
            if self.fase == "arranque" and self.listo and ahora - self.t_fase > 1.5:
                self.fase = "midiendo"
                puesto = any(p["paso"] == "icono" and p.get("puesto") for p in self.ev["pasos"])
                quitado = bandeja(self.hwnd, 2)
                self.icono_fuera = True
                self.paso("icono_quitado", ok=quitado, hora=time.strftime("%H:%M:%S"))
                self.ev["icono"] = {"puesto": puesto, "quitado": quitado}
                self.ev["ok"] = bool(puesto and quitado)
                self.acabar()
        elif g == "arrastre":
            if self.fase == "arranque" and self.listo and self.zonas and ahora - self.t_fase > 1.2:
                self.fase = "arrastrando"
                self.guion_arrastre()
            elif self.fase == "arrastrando" and not self.arr and any(p["paso"] == "soltado" for p in self.ev["pasos"]) \
                    and not self.acomodo_ and not self.mudanza and ahora - self.t_fase > 1.5:
                self.fase = "midiendo"
                self.js("JSON.stringify({lado:WSM.s.lado,dpr:devicePixelRatio,ancho:innerWidth,alto:innerHeight,"
                        "arrastra:!!WSM.s.arrastra,agarrado:!!WSM.s.agarrado})", al_volver=self.al_dom_arrastre)
        elif g == "conversacion":
            if self.fase == "arranque" and self.listo and any(e["t"] == "agentes" for e in vistos) and ahora - self.t_fase > 1:
                ids = next(e["ids"] for e in vistos if e["t"] == "agentes")
                ag = self.op["agente"] or (ids[-1] if ids else "")
                self.agente = ag
                self.fase, self.t_fase = "reposo", ahora
                self.foto("1_reposo", luego=lambda: self.escribir(ag))
            elif self.fase == "escrito" and any(e["t"] == "respuesta" and e.get("agente") == self.agente for e in vistos):
                self.fase, self.t_fase = "contestado", ahora
            elif self.fase == "contestado" and ahora - self.t_fase > 2.0:
                self.fase = "midiendo"
                self.js("JSON.stringify({texto:(document.querySelector('.wsm')||document.body).innerText,"
                        "ancho:innerWidth,alto:innerHeight,dpr:devicePixelRatio,"
                        "fondo:getComputedStyle(document.body).backgroundColor,agente:WSM.s.elegido})", al_volver=self.al_dom)

    # ── F3 · guiones «pizarra» y «encargar_agente»: el servidor de las manos DE VERDAD (escritorio/manos_mcp.py, como
    #    proceso) le pide a esta cáscara por su puerto, con su ficha, su turno y su pid. Sin motor: el guion hace de
    #    agente. Se escriben como una lista de pasos (un generador): cada paso espera algo (una respuesta, el DOM, un
    #    rato) y el siguiente sigue en el tic. Nunca se mueve ni se aprieta el ratón de nadie ──
    def guion_f3(self, ahora):
        if self.fase == "arranque":
            if not (self.listo and any(x["t"] == "agentes" for x in self.ev["eventos_puente"]) and ahora - self.t_fase > 1.0):
                return
            ids = next(x["ids"] for x in self.ev["eventos_puente"] if x["t"] == "agentes")
            self.agente = self.op["agente"] or (ids[-1] if ids else "lumen")
            self.fase, self.cond = "corriendo", None
            self.gen = self.pasos_pizarra() if self.op["guion"] == "pizarra" else self.pasos_encargar()
        if self.fase != "corriendo":
            return
        for _ in range(20):                                               # (varios pasos que no esperan, en un tic)
            v = None
            if self.cond is not None:
                v = self.cond()
                if v is None:
                    return
            try:
                self.cond = self.gen.send(v)
            except StopIteration:
                self.fase = "midiendo"
                return

    def esperar(self, s):
        hasta = time.monotonic() + s
        return lambda: [True] if time.monotonic() >= hasta else None

    def hasta_que(self, f, tope=10.0):
        fin = time.monotonic() + tope
        return lambda: [True] if f() else ([False] if time.monotonic() > fin else None)

    def js_de(self, codigo, en="pizarra"):
        """Lo que contesta un JS (en la pizarra o en la burbuja), ya leído como JSON."""
        caja = []

        def con(r):
            try:
                caja.append(json.loads(json.loads(r)))
            except (ValueError, TypeError):
                caja.append({"crudo": str(r)[:200]})
        (self.pizarra.correr if en == "pizarra" else self.js)(codigo, al_volver=con)
        return lambda: [caja[0]] if caja else None

    def intruso(self, nombre, args, turno, ficha=None):
        """Un pedido al puerto desde ESTE proceso (no es el servidor de las manos): con la ficha y el turno, igual no pasa."""
        caja = []

        def ir():
            import http.client
            try:
                con = http.client.HTTPConnection("127.0.0.1", self.servidor.puerto, timeout=20)
                con.request("POST", "/v1/" + nombre, body=json.dumps(args).encode("utf-8"),
                            headers={"Authorization": "Bearer " + (ficha or self.servidor.token),
                                     "Content-Type": "application/json", "X-Workspace-Turno": turno,
                                     "X-Workspace-Pid": str(os.getpid())})
                r = con.getresponse()
                caja.append({"status": r.status, "cuerpo": json.loads(r.read().decode("utf-8") or "{}")})
                con.close()
            except Exception as e:
                caja.append({"status": 0, "error": "%s: %s" % (type(e).__name__, e)})
        threading.Thread(target=ir, daemon=True).start()
        return lambda: [caja[0]] if caja else None

    @staticmethod
    def texto_mcp(r):
        res = (r or {}).get("result") or {}
        return {"texto": " ".join(c.get("text", "") for c in res.get("content") or [] if isinstance(c, dict))[:600],
                "error": bool(res.get("isError")), "rpc": ((r or {}).get("error") or {}).get("code")}

    def abrir_turno_de_prueba(self):
        """Lo que hace el puente cuando le escribes desde la burbuja: {"t": "turno", "abierto": true, "id", "agente"}."""
        import secrets
        tid = secrets.token_hex(16)
        self.al_monito(json.dumps({"t": "turno", "abierto": True, "id": tid, "agente": self.agente}))
        return tid

    #: La pizarra que pide el «agente» de prueba: 6 pasos (la página la parte en 2 con «Sigue»).
    PIZ_PASOS = {"plantilla": "pasos", "titulo": "Cómo sale un encargo", "pasos": [
        {"t": "Le pides", "d": "Escribes lo que quieres en la burbuja"},
        {"t": "Te propone", "d": "Sale su ficha junto al nido"},
        {"t": "Tú decides", "d": "Se encarga solo con tu clic"},
        {"t": "Trabaja", "d": "Su conversación de trabajo lo hace"},
        {"t": "Te avisa", "d": "El monito te toca al terminar"},
        {"t": "Lo abres", "d": "La entrega sale en su tarjeta"}]}
    PIZ_OTRAS = (("lista", {"plantilla": "lista", "titulo": "Lo que lleva", "items": ["Tu pedido", "<img src=x onerror=alert(1)>",
                                                                                     "Dónde queda"]}),
                 ("comparar", {"plantilla": "comparar", "titulo": "Aquí o encargado", "izq": {"t": "Aquí", "items": ["Corto", "Ya"]},
                               "der": {"t": "Encargo", "items": ["Largo", "Con archivo"]}}),
                 ("antes_despues", {"plantilla": "antes_despues", "titulo": "La minuta",
                                    "antes": {"t": "Antes", "d": "Notas sueltas"}, "despues": {"t": "Después", "d": "Minuta con pendientes"}}),
                 ("nota", {"plantilla": "nota", "titulo": "Ojo", "texto": "Nada se encarga **sin tu clic**."}))
    DOM_PIZARRA = ("(function(){var z=document.querySelector('#wsp .pz');if(!z)return JSON.stringify({hay:false});"
                   "function t(s){var x=z.querySelector(s);return x?x.textContent:''}"
                   "function h(s){return !!z.querySelector(s)}"
                   "return JSON.stringify({hay:true,k:z.style.getPropertyValue('--k'),cl:z.classList.contains('cl'),"
                   "os:z.classList.contains('os'),quien:t('.quien'),cuenta:t('.cuenta'),sg:t('.sg'),atras_no:h('.at.no'),"
                   "titulo:t('.lz h5'),ls:h('.lz .ls'),cols:h('.lz .cols'),fila:h('.lz .fila'),pila:h('.lz .pila'),"
                   "nt:h('.lz .nt'),resal:h('.lz .resal'),img:z.querySelectorAll('img,script').length,"
                   "lista:t('.lz .ls'),ancho:z.offsetWidth,dpr:devicePixelRatio})})()")

    def info_pizarra(self):
        """La ventana de la pizarra: a la vista, dónde, su región y sus estilos (no activa, siempre encima)."""
        p = self.pizarra
        if not p.hwnd:
            return {"hay": False}
        ex = u32.GetWindowLongPtrW(p.hwnd, -20)                          # GWL_EXSTYLE
        r = RECT()
        u32.GetWindowRect(p.hwnd, C.byref(r))
        rg = g32.CreateRectRgn(0, 0, 0, 0)
        tipo = u32.GetWindowRgn(p.hwnd, rg)
        caja = RECT()
        g32.GetRgnBox(rg, C.byref(caja))
        g32.DeleteObject(rg)
        return {"hay": True, "visible": p.visible, "marco": [r.left, r.top, r.right, r.bottom],
                "no_activa": bool(ex & WS_EX_NOACTIVATE), "encima": bool(ex & WS_EX_TOPMOST),
                "sin_barra_de_tareas": bool(ex & WS_EX_TOOLWINDOW), "region": tipo,
                "region_caja": [caja.left, caja.top, caja.right, caja.bottom]}

    def lo_del_monito(self):
        """Lo que la pizarra no debe tapar: el nido y lo que la burbuja tiene pintado (sus zonas), en la pantalla."""
        v, e = self.marco(), float(self.escala)
        out = [tuple(L.nido_en_panel(v, self.lado, e))]
        for z in self.zonas or []:
            if isinstance(z, (list, tuple)) and len(z) == 4:
                out.append((int(v[0] + z[0] * e), int(v[1] + z[1] * e), int(v[0] + (z[0] + z[2]) * e),
                            int(v[1] + (z[1] + z[3]) * e)))
        return out

    def foco(self, donde):
        """(Guion) ¿Sigue enfrente lo que estaba al abrir? Se anota en qué paso dejó de estarlo."""
        f = u32.GetForegroundWindow()
        self.ev.setdefault("foco", []).append([donde, f == self.foco_antes, bool(f) and u32.GetAncestor(f, 2) in (
            self.hwnd, self.grande.hwnd, self.pizarra.hwnd)])

    def pasos_pizarra(self):
        e, ag = self.ev, self.agente
        m = self.manos_prueba = ManosDePrueba()
        ini, = yield m.pedir("initialize", {"protocolVersion": "2025-06-18"})
        lis, = yield m.pedir("tools/list")
        e["manos_lista"] = [t.get("name") for t in ((lis or {}).get("result") or {}).get("tools") or []]
        e["manos_guia"] = str(((ini or {}).get("result") or {}).get("instructions") or "")[:600]
        r, = yield m.pedir("tools/call", {"name": "abrir", "arguments": {"archivo": "x"}})
        e["abrir_no_existe"] = self.texto_mcp(r)
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": self.PIZ_PASOS})
        e["sin_turno"] = self.texto_mcp(r)
        tid = self.abrir_turno_de_prueba()
        x, = yield self.intruso("pizarra", self.PIZ_PASOS, tid)
        e["intruso"] = x
        x, = yield self.intruso("pizarra", self.PIZ_PASOS, tid, ficha="0" * 64)
        e["sin_ficha"] = x
        foco = u32.GetForegroundWindow()
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": self.PIZ_PASOS})
        e["pz_pasos"] = dict(self.texto_mcp(r), foco_intacto=(u32.GetForegroundWindow() == foco), **self.info_pizarra())
        e["no_tapa"] = [list(z) for z in self.lo_del_monito() if L.encimado(tuple(e["pz_pasos"].get("marco") or (0, 0, 0, 0)), z) > 0]
        e["color_del_agente"] = self.fichas.color(ag)
        self.foco('salio')
        yield self.esperar(0.7)
        d, = yield self.js_de(self.DOM_PIZARRA)
        e["dom_1"] = d
        hecho = []
        self.pizarra.foto("pizarra_1", luego=lambda: hecho.append(1))
        yield self.hasta_que(lambda: hecho)
        # «Sigue»: la segunda parte
        yield self.js_de("(function(){var b=document.querySelector('#wsp .pz .sg');if(b)b.click();return '1'})()")
        yield self.esperar(0.4)
        d, = yield self.js_de(self.DOM_PIZARRA)
        e["dom_2"] = d
        # ☀/☾: solo en esta pizarra
        d0 = d
        yield self.js_de("(function(){var b=document.querySelector('#wsp .pz .md');if(b)b.click();return '1'})()")
        yield self.esperar(0.3)
        d, = yield self.js_de(self.DOM_PIZARRA)
        e["dom_3"] = d
        e["modo_cambio"] = bool(d0.get("cl")) != bool(d.get("cl"))
        self.foco('sol_y_luna')
        # moverla: la tomas de su cabecera (la página avisa) y un ratón DE MENTIRA se mueve 60 a la derecha y 40 arriba
        antes = list(self.pizarra.marco_ or (0, 0, 0, 0))
        puntos = [(1000 + 60 * i // 8, 1000 - 40 * i // 8) for i in range(9)]
        est = {"i": 0}
        raton0, boton0 = self.raton, self.boton
        self.raton = lambda: puntos[min(est["i"], len(puntos) - 1)]

        def boton():
            est["i"] += 1
            return est["i"] <= len(puntos)
        self.boton = boton
        yield self.js_de("(function(){var q=document.querySelector('#wsp .pz .quien');if(q)q.dispatchEvent(new PointerEvent("
                         "'pointerdown',{bubbles:true,cancelable:true,button:0}));return '1'})()")
        yield self.hasta_que(lambda: est["i"] > len(puntos) and not self.pizarra.arr, tope=5)
        self.raton, self.boton = raton0, boton0
        despues = list(self.pizarra.marco_ or (0, 0, 0, 0))
        e["arrastre"] = {"antes": antes, "despues": despues, "ventana": self.info_pizarra().get("marco")}
        self.foco('arrastre')
        # «Listo» (la última parte): se quita
        yield self.js_de("(function(){var b=document.querySelector('#wsp .pz .sg');if(b)b.click();return '1'})()")
        yield self.hasta_que(lambda: not self.pizarra.visible, tope=3)
        e["listo_la_quita"] = not self.pizarra.visible
        self.foco('listo')
        # «Retoma la pizarra»: donde iba y donde la dejaste
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": {"retomar": True}})
        e["retomada"] = dict(self.texto_mcp(r), **self.info_pizarra())
        yield self.esperar(0.4)
        d, = yield self.js_de(self.DOM_PIZARRA)
        e["dom_retomada"] = d
        self.foco('retomada')
        # las otras plantillas (y una que no existe: va como texto al chat)
        e["plantillas"] = {}
        for nombre, spec in self.PIZ_OTRAS:
            r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": spec})
            yield self.esperar(0.5)
            d, = yield self.js_de(self.DOM_PIZARRA)
            hecho = []
            self.pizarra.foto("pizarra_" + nombre, luego=lambda: hecho.append(1))
            yield self.hasta_que(lambda: hecho)
            e["plantillas"][nombre] = dict(self.texto_mcp(r), dom=d, visible=self.pizarra.visible)
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": {"plantilla": "mapa", "titulo": "x", "nodos": [1]}})
        e["plantilla_rara"] = self.texto_mcp(r)
        self.foco('plantillas')
        # el modo de Workspace (lo dice el puente): la que está a la vista lo sigue
        self.al_monito(json.dumps({"t": "tema", "modo": "claro"}))
        yield self.esperar(0.3)
        d1, = yield self.js_de(self.DOM_PIZARRA)
        self.al_monito(json.dumps({"t": "tema", "modo": "oscuro"}))
        yield self.esperar(0.3)
        d2, = yield self.js_de(self.DOM_PIZARRA)
        e["tema"] = {"claro": bool(d1.get("cl")), "oscuro": bool(d2.get("os"))}
        self.foco('tema')
        # escondido: se quita y no sale
        self.esconder("guion")
        e["escondida_la_quita"] = not self.pizarra.visible
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": self.PIZ_PASOS})
        e["escondida"] = self.texto_mcp(r)
        self.mostrar("guion")
        self.foco("escondida_y_mostrada")
        # en una llamada: la que está se quita y no sale otra
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": dict(self.PIZ_OTRAS[3][1])})
        e["antes_de_la_llamada"] = self.pizarra.visible
        self.silencio_de_prueba = "llamada"
        yield self.hasta_que(lambda: not self.pizarra.visible, tope=CADA_SILENCIO + 2)
        e["llamada_la_quita"] = not self.pizarra.visible
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": self.PIZ_PASOS})
        e["en_llamada"] = self.texto_mcp(r)
        self.foco('llamada')
        self.silencio_de_prueba = None
        # el turno se cerró: ya no
        self.al_monito(json.dumps({"t": "turno", "abierto": False, "id": tid}))
        r, = yield m.pedir("tools/call", {"name": "pizarra", "arguments": self.PIZ_PASOS})
        e["turno_cerrado"] = self.texto_mcp(r)
        e["manos_json"] = self.manos_json()
        self.foco('fin')
        self.revisar_pizarra()

    def manos_json(self):
        """Lo que quedó en manos.json de ESTA prueba (su carpeta de estado temporal): sin la ficha."""
        try:
            with open(os.path.join(self.op["estado"], "manos.json"), encoding="utf-8") as fh:
                d = json.load(fh)
        except (OSError, ValueError):
            return {}
        return {"puerto": d.get("puerto") == (self.servidor.puerto if self.servidor else -1),
                "ficha": isinstance(d.get("token"), str) and len(d["token"]) >= 32, "host": d.get("host"),
                "actuar": "actuar" in d, "pid": d.get("pid") == os.getpid()}

    def revisar_pizarra(self):
        e = self.ev
        p, d1, d2, d3, dr = (e.get(k) or {} for k in ("pz_pasos", "dom_1", "dom_2", "dom_3", "dom_retomada"))
        pl, ar, rt = e.get("plantillas") or {}, e.get("arrastre") or {}, e.get("retomada") or {}
        mueve = ar.get("antes") and ar.get("despues") and [ar["despues"][0] - ar["antes"][0], ar["despues"][1] - ar["antes"][1]]
        chequeo = {
            "solo_encargar_y_pizarra": e.get("manos_lista") == ["encargar", "pizarra"],
            "su_guia_dice_lo_que_hay": e.get("manos_guia", "").startswith("Tus herramientas del Compañero: encargar, pizarra.")
            and "Windows" in e.get("manos_guia", ""),
            "abrir_no_existe": (e.get("abrir_no_existe") or {}).get("rpc") == -32602,
            "sin_turno_no": (e.get("sin_turno") or {}).get("error") is True and "Nadie me llamó" in e["sin_turno"]["texto"],
            "otro_proceso_no": (e.get("intruso") or {}).get("cuerpo", {}).get("error") == SW.SOLO_MANOS,
            "sin_ficha_no": (e.get("sin_ficha") or {}).get("status") == 401,
            "sale": p.get("error") is False and "en 2 pizarras" in p.get("texto", "") and bool(p.get("visible")),
            "no_toma_el_foco": bool(p.get("foco_intacto")) and bool(p.get("no_activa")),
            "encima_y_sin_barra": bool(p.get("encima")) and bool(p.get("sin_barra_de_tareas")),
            "region_redonda": p.get("region") in (2, 3),
            "no_tapa_lo_del_monito": e.get("no_tapa") == [],
            "del_color_del_agente": (d1.get("k") or "").lower() == str(e.get("color_del_agente") or "").lower() != "",
            "su_cabecera": "te explica" in d1.get("quien", "") and "1 de 2" in d1.get("cuenta", "")
            and d1.get("sg") == "Sigue" and bool(d1.get("atras_no")),
            "sigue": "2 de 2" in d2.get("cuenta", "") and d2.get("sg") == "Listo" and not d2.get("atras_no"),
            "sol_y_luna": bool(e.get("modo_cambio")),
            "se_mueve": mueve == [60, -40] and ar.get("ventana") == ar.get("despues"),
            "listo_la_quita": bool(e.get("listo_la_quita")),
            "retoma_donde_iba": rt.get("error") is False and "2 de 2" in rt.get("texto", "") and bool(rt.get("visible"))
            and rt.get("marco") == ar.get("despues") and "2 de 2" in dr.get("cuenta", "") and dr.get("cl") == d3.get("cl"),
            "plantillas": all(not (pl.get(k) or {}).get("error") and (pl.get(k) or {}).get("visible") for k in
                              ("lista", "comparar", "antes_despues", "nota"))
            and ((pl.get("lista") or {}).get("dom") or {}).get("ls") is True
            and ((pl.get("comparar") or {}).get("dom") or {}).get("cols") is True
            and bool(((pl.get("antes_despues") or {}).get("dom") or {}).get("fila")
                     or ((pl.get("antes_despues") or {}).get("dom") or {}).get("pila"))
            and ((pl.get("nota") or {}).get("dom") or {}).get("resal") is True,
            "lo_del_agente_es_texto": ((pl.get("lista") or {}).get("dom") or {}).get("img") == 0
            and "<img" in ((pl.get("lista") or {}).get("dom") or {}).get("lista", ""),
            "plantilla_rara_al_chat": (e.get("plantilla_rara") or {}).get("error") is True
            and "chat" in (e.get("plantilla_rara") or {}).get("texto", ""),
            "sigue_el_modo_de_workspace": (e.get("tema") or {}) == {"claro": True, "oscuro": True},
            "escondido_se_quita": bool(e.get("escondida_la_quita")) and (e.get("escondida") or {}).get("error") is True
            and "escondido" in (e.get("escondida") or {}).get("texto", ""),
            "llamada_se_quita": bool(e.get("antes_de_la_llamada")) and bool(e.get("llamada_la_quita"))
            and "llamada" in (e.get("en_llamada") or {}).get("texto", ""),
            "turno_cerrado_no": "Nadie me llamó" in (e.get("turno_cerrado") or {}).get("texto", ""),
            "manos_json": e.get("manos_json") == {"puerto": True, "ficha": True, "host": "127.0.0.1", "actuar": False,
                                                  "pid": True},
        }
        e["chequeo"] = chequeo
        e["ok"] = all(chequeo.values())
        self.acabar()

    #: Lo que pide la propuesta del «agente» de prueba (su título solo nombra la carpeta: la ficha dice lo que TÚ pediste).
    ENC = {"titulo": "Minuta de la junta", "plantilla": "minuta"}
    RECADO = "Hazme la minuta de la junta de hoy con sus pendientes"

    def ficha_enc(self):
        return self.js_de(self.DOM_ENCARGO, en="burbuja")

    def ficha_enc_abierta(self):
        """La ficha de una propuesta de encargo que está abierta junto al nido (o None)."""
        f = self.fichas.bandeja.la_abierta
        return f if f is not None and f.id.startswith("enc:") else None

    def encargar_y_decidir(self, m, boton, persona, casilla_tambien=True):
        """encargar() del agente (espera) y, con su ficha a la vista y armada, un clic en `boton` (0: Encargar, 1: Ahora
        no). → (lo que contestó la herramienta, la ficha recién salida)."""
        BT = ".wsmw-fichas .wsf .wsf-bt button"
        espera = m.pedir("tools/call", {"name": "encargar", "arguments": self.ENC})
        yield self.hasta_que(lambda: self.ficha_enc_abierta() is not None, tope=10)
        yield self.esperar(0.9)                                           # (armada: 0.6 s a la vista)
        d, = yield self.ficha_enc()
        f = self.ficha_enc_abierta()
        d["detalle_de_verdad"], d["pie_de_verdad"] = (f.detalle, f.pie) if f else ("", "")
        if casilla_tambien and d.get("casilla") and boton == 0:
            self.js("(function(){var c=document.querySelector('.wsmw-fichas .wsf .wsf-casilla');if(c)c.click()})()")
            yield self.esperar(0.3)
        self.clic_en((d.get("bt") or [None, None])[boton], BT, boton, persona=persona)
        return espera, d

    def pasos_encargar(self):
        e, ag = self.ev, self.agente
        m = self.manos_prueba = ManosDePrueba()
        yield m.pedir("initialize", {"protocolVersion": "2025-06-18"})
        r, = yield m.pedir("tools/call", {"name": "encargar", "arguments": self.ENC})
        e["sin_turno"] = self.texto_mcp(r)
        self.abrir_turno_de_prueba()
        r, = yield m.pedir("tools/call", {"name": "encargar", "arguments": self.ENC})
        e["sin_recado"] = self.texto_mcp(r)
        self.mensaje({"op": "mandar", "agente": ag, "texto": self.RECADO})      # lo que TÚ le escribiste
        # 1 · Encargar: sin el clic de una persona no sale; con tu clic, sí
        antes = sum(1 for x in e["al_puente"] if x.get("op") == "encargar")
        espera, d = yield from self.encargar_y_decidir(m, 0, persona=False)
        e["ficha_1"] = d
        yield self.esperar(1.0)
        e["sin_clic_sigue_esperando"] = espera() is None and sum(1 for x in e["al_puente"] if x.get("op") == "encargar") == antes
        yield self.esperar(0.3)
        d2, = yield self.ficha_enc()
        e["ficha_1b"] = d2
        self.clic_en((d2.get("bt") or [None])[0], ".wsmw-fichas .wsf .wsf-bt button", 0, persona=True)
        r, = yield espera
        e["encargado"] = self.texto_mcp(r)
        enc = [x for x in e["al_puente"] if x.get("op") == "encargar"]
        e["op_encargar"] = enc[-1] if len(enc) > antes else {}
        yield self.hasta_que(lambda: any(x["t"] == "encargo" for x in e["eventos_puente"]), tope=12)
        e["el_puente_lo_lanzo"] = [x for x in e["eventos_puente"] if x["t"] == "encargo"][-1:]
        # 2 · «Ahora no»: no se encarga nada y se le dice que no (lo encargado vació tu recado: le escribes otra vez)
        self.mensaje({"op": "mandar", "agente": ag, "texto": self.RECADO})
        antes = sum(1 for x in e["al_puente"] if x.get("op") == "encargar")
        espera, d = yield from self.encargar_y_decidir(m, 1, persona=False)
        r, = yield espera
        e["ahora_no"] = dict(self.texto_mcp(r), mando=sum(1 for x in e["al_puente"] if x.get("op") == "encargar") - antes)
        # 3 · no decides: su herramienta deja de esperar; la ficha se queda y lo dice; tu clic después igual encarga
        self.op["espera_encargo"] = 3.0
        self.mensaje({"op": "mandar", "agente": ag, "texto": self.RECADO})
        espera = m.pedir("tools/call", {"name": "encargar", "arguments": self.ENC})
        r, = yield espera
        e["vencida"] = self.texto_mcp(r)
        yield self.hasta_que(lambda: self.ficha_enc_abierta() is not None, tope=5)
        yield self.esperar(0.9)
        d, = yield self.ficha_enc()
        f = self.ficha_enc_abierta()
        d["pie_de_verdad"] = f.pie if f else ""
        e["ficha_vencida"] = d
        antes = sum(1 for x in e["al_puente"] if x.get("op") == "encargar")
        if d.get("casilla"):
            self.js("(function(){var c=document.querySelector('.wsmw-fichas .wsf .wsf-casilla');if(c)c.click()})()")
            yield self.esperar(0.3)
        self.clic_en((d.get("bt") or [None])[0], ".wsmw-fichas .wsf .wsf-bt button", 0, persona=True)
        yield self.esperar(1.0)
        e["vencida_y_encargada"] = sum(1 for x in e["al_puente"] if x.get("op") == "encargar") - antes
        self.revisar_encargar()

    def revisar_encargar(self):
        e = self.ev
        f1, op, ven = e.get("ficha_1") or {}, e.get("op_encargar") or {}, e.get("ficha_vencida") or {}
        partes = f1.get("partes") or []
        chequeo = {
            "sin_turno_no": "Nadie me llamó" in (e.get("sin_turno") or {}).get("texto", ""),
            "sin_tu_pedido_no": EW.SIN_RECADO in (e.get("sin_recado") or {}).get("texto", ""),
            "sale_como_ficha": f1.get("titulo", "").endswith("propone encargarlo en segundo plano") and not f1.get("barra"),
            "con_lo_que_tu_pediste": "Pediste" in partes and f1.get("detalle_de_verdad") == self.RECADO,
            "sin_clic_no_encarga": bool(e.get("sin_clic_sigue_esperando"))
            and any(r[2] == "sin clic de una persona" for r in e["rechazos"]),
            "con_tu_clic_encarga": (e.get("encargado") or {}).get("error") is False
            and "lo encargó" in (e.get("encargado") or {}).get("texto", "") and op.get("origen") is True
            and op.get("plantilla") == "minuta",
            "el_puente_lo_lanzo": bool(e.get("el_puente_lo_lanzo")) and e["el_puente_lo_lanzo"][0].get("ok") is True,
            "ahora_no": "dijo que no" in (e.get("ahora_no") or {}).get("texto", "") and (e.get("ahora_no") or {}).get("mando") == 0,
            "si_no_decides": "ya no esperé" in (e.get("vencida") or {}).get("texto", "") and bool(ven.get("hay"))
            and ven.get("pie_de_verdad", "").startswith("Ya no te espera"),
            "vencida_y_despues_encargada": e.get("vencida_y_encargada") == 1,
            "el_chat_no_se_abre_solo": not f1.get("barra") and not ven.get("barra"),
        }
        e["chequeo"] = chequeo
        e["ok"] = all(chequeo.values())
        self.acabar()

    # ── F1 · guion «fichas»: las fichas junto al nido, su armado, el clic de una persona, «2 de 2», la pregunta y el
    #    doblado a los 20 s. El clic de una persona se simula AQUÍ (nunca se mueve ni se aprieta el ratón de nadie) ──
    DOM_FICHAS = ("(function(){var C=document.querySelector('.wsmw-fichas'),f=C&&C.querySelector('.wsf'),n=document.querySelector('.wsm-nido');"
                  "function r(x){if(!x)return null;var b=x.getBoundingClientRect();return [b.left,b.top,b.width,b.height]}"
                  "function t(s){var x=f&&f.querySelector(s);return x?x.textContent:''}"
                  "var bs=f?[].map.call(f.querySelectorAll('.wsf-bt button'),function(b){return {t:b.textContent,r:r(b)}}):[];"
                  "return JSON.stringify({hay:!!f,id:f?f.getAttribute('data-ficha'):'',titulo:t('.wsf-hd'),ver:t('.wsf-ver'),"
                  "riesgo:t('.wsf-rg .pal'),pos:t('.wsmw-pos'),botones:bs,ficha:r(f),nido:r(n),"
                  "cabezas:C?C.querySelectorAll('.wsmw-cab').length:0,armando:!!(f&&f.classList.contains('armando')),"
                  "dato_oculto:!!(f&&f.querySelector('.wsf-det')&&f.querySelector('.wsf-det').hidden),"
                  "barra:!!WSM.s.barra,elegido:WSM.s.elegido,win:document.documentElement.classList.contains('wsm-win'),"
                  "tarjeta_vieja:!!document.querySelector('.wsm-tarjeta.perm')})})()")

    def dom_fichas(self, nombre, luego=None):
        def con(r):
            try:
                d = json.loads(json.loads(r))
            except (ValueError, TypeError):
                d = {"crudo": str(r)[:200]}
            d["zonas"] = [list(z) for z in self.zonas]                 # (la región de ese momento)
            self.ev.setdefault("dom_fichas", {})[nombre] = d
            if luego:
                luego(d)
        self.js(self.DOM_FICHAS, al_volver=con)

    def clic_de_mentira(self, d, cual=0, persona=True):
        """Aprieta el botón `cual` de la ficha a la vista con un clic de la PÁGINA (element.click: sintético) y, si
        `persona`, anota antes un clic de persona justo en su centro (lo que haría Raw Input con un ratón de verdad)."""
        b = (d.get("botones") or [None] * (cual + 1))[cual]
        if not b or not b.get("r"):
            self.paso("sin_boton", cual=cual)
            return
        x, y, w, h = b["r"]
        if persona:
            self.clics.anotar(x + w / 2.0, y + h / 2.0, time.time())
        self.js("(function(){var b=document.querySelectorAll('.wsmw-fichas .wsf .wsf-bt button')[%d];if(b)b.click()})()" % cual)

    def guion_fichas(self, ahora):
        e = self.ev
        # las de prueba, DESPUÉS de la primera foto de fichas del puente (la foto manda: si llegaba después, las borraba;
        # pasó en la corrida completa de probar_win, con la PC ocupada)
        if self.fase == "arranque" and self.listo and any(x["t"] == "agentes" for x in e["eventos_puente"]) \
                and ahora - self.t_fase > 1.0 and (any(x["t"] == "fichas" for x in e["eventos_puente"])
                                                   or ahora - self.t_fase > 8.0):
            ids = next(x["ids"] for x in e["eventos_puente"] if x["t"] == "agentes")
            self.agente = self.op["agente"] or (ids[-1] if ids else "lumen")
            self.al_monito(json.dumps({"t": "fichas", "agente": self.agente, "motor": "Claude Code", "esperan": [
                {"id": "prueba-1", "clase": "comando", "dato": "echo hola desde Windows"},
                {"id": "prueba-2", "clase": "crear", "dato": "C:\\Datos\\Prueba\\notas.txt"}], "despues": []}))
            self.fase, self.t_fase = "pintada", ahora
        elif self.fase == "pintada" and ahora - self.t_fase > 0.25:
            # antes de los 0.6 s: aunque sea el clic de una persona, no cuenta
            self.fase, self.t_fase = "temprano", ahora
            self.dom_fichas("1_recien", luego=lambda d: self.clic_de_mentira(d, 0, persona=True))
        elif self.fase == "temprano" and ahora - self.t_fase > 0.9:
            # ya armada, pero sin el clic de una persona: no cuenta
            self.fase, self.t_fase = "sin_persona", ahora
            self.foto("fichas")                                        # (quieta: ya armada, antes de contestarla)
            self.dom_fichas("2_armada", luego=lambda d: self.clic_de_mentira(d, 0, persona=False))
        elif self.fase == "sin_persona" and ahora - self.t_fase > 0.5:
            self.fase, self.t_fase = "con_persona", ahora
            self.dom_fichas("3_antes_de_si", luego=lambda d: self.clic_de_mentira(d, 0, persona=True))
        elif self.fase == "con_persona" and ahora - self.t_fase > 0.9:
            # «2 de 2»: la que sigue se abrió sola; su «No» no aprueba nada (no pide el clic de una persona)
            self.fase, self.t_fase = "no", ahora
            self.dom_fichas("4_la_que_sigue", luego=lambda d: self.clic_de_mentira(d, 1, persona=False))
        elif self.fase == "no" and ahora - self.t_fase > 0.6:
            self.fase, self.t_fase = "pregunta", ahora
            self.mensaje({"op": "pide", "que": "pregunta", "agente": self.agente, "hay": True})
        elif self.fase == "pregunta" and ahora - self.t_fase > 0.5:
            self.fase, self.t_fase = "doblando", ahora
            self.dom_fichas("5_pregunta")
        elif self.fase == "doblando" and ahora - self.t_fase > FW.PLEGAR_A + 1.0:
            self.fase, self.t_fase = "doblada", ahora
            e["contador_doblada"] = self.icono_n
            self.dom_fichas("6_doblada", luego=lambda d: self.mensaje({"op": "llamar"}))   # un clic en el nido
        elif self.fase == "doblada" and ahora - self.t_fase > 0.7:
            self.fase, self.t_fase = "contestar", ahora
            self.dom_fichas("7_desplegada", luego=lambda d: self.clic_de_mentira(d, 0, persona=True))
        elif self.fase == "contestar" and ahora - self.t_fase > 0.8:
            self.fase = "midiendo"
            self.dom_fichas("8_contestada", luego=self.al_dom_fichas)

    def al_dom_fichas(self, _d):
        e, D = self.ev, self.ev.get("dom_fichas", {})
        sale = [x for x in e["al_puente"] if x.get("op") == "permiso"]
        d1, d3, d4, d5, d6, d7, d8 = (D.get(k) or {} for k in ("1_recien", "3_antes_de_si", "4_la_que_sigue", "5_pregunta",
                                                               "6_doblada", "7_desplegada", "8_contestada"))
        nido, ficha = d3.get("nido") or [0, 0, 0, 0], d3.get("ficha") or [0, 0, 0, 0]
        en_zonas = any(abs(z[0] - ficha[0]) < 2 and abs(z[1] - ficha[1]) < 2 and abs(z[2] - ficha[2]) < 2
                       for z in d3.get("zonas") or [] if isinstance(z, list) and len(z) == 4)
        chequeo = {
            # al lado del nido (hacia el centro de la pantalla: a su izquierda o a su derecha), sin encimarse
            "pinta_la_ficha_junto_al_nido": bool(d3.get("hay") and (ficha[0] + ficha[2] <= nido[0] + 1 or
                                                                    ficha[0] >= nido[0] + nido[2] - 1)),
            "es_la_pagina_de_windows": bool(d3.get("win")) and not d3.get("tarjeta_vieja"),
            "texto_de_la_cascara": d3.get("titulo", "").endswith("quiere correr un comando"),
            "ver_comando_y_dato_escondido": d3.get("ver") == "Ver comando" and bool(d3.get("dato_oculto")),
            "medidor": d3.get("riesgo") == "Delicado",
            "botones_grandes": [b["t"] for b in d3.get("botones") or []] == ["Sí", "No"]
            and all((b.get("r") or [0, 0, 0, 0])[3] >= 34 for b in d3.get("botones") or []),
            "dos_de_dos": d1.get("pos") == "1 de 2" and d4.get("pos") == "2 de 2",
            "se_arma_en_la_pagina": bool(d1.get("armando")) and not d3.get("armando"),
            "rechazos": [r[2] for r in e["rechazos"][:2]] == ["sin armar", "sin clic de una persona"],
            "si_con_tu_clic": [(x.get("id"), x.get("decision")) for x in sale[:2]] == [("prueba-1", "permitir"),
                                                                                      ("prueba-2", "negar")],
            "en_la_region": en_zonas,
            "pregunta": d5.get("titulo", "").endswith("te pregunta") and not d5.get("barra"),
            "doblada_y_contador": not d6.get("hay") and d6.get("cabezas") == 1 and e.get("contador_doblada") == 1,
            "el_nido_la_despliega": bool(d7.get("hay")) and not d7.get("barra"),
            "contestar_abre_su_chat": bool(d8.get("barra")) and d8.get("elegido") == self.agente and not d8.get("hay"),
        }
        e["chequeo"] = chequeo
        e["ok"] = all(chequeo.values())
        self.acabar()

    # ── F2 · guion «encargo»: la propuesta de encargo, en su ficha junto al nido. La propone la PÁGINA (el mismo
    #    encargo_proponer de «Hazme un entregable»); el clic de una persona se simula aquí, como en «fichas» ──
    DOM_ENCARGO = ("(function(){var C=document.querySelector('.wsmw-fichas'),f=C&&C.querySelector('.wsf');"
                   "function r(x){if(!x)return null;var b=x.getBoundingClientRect();return [b.left,b.top,b.width,b.height]}"
                   "function t(s){var x=f&&f.querySelector(s);return x?x.textContent:''}"
                   "function bs(s){return f?[].map.call(f.querySelectorAll(s),function(b){return {t:b.textContent,r:r(b)}}):[]}"
                   "var cas=f&&f.querySelector('.wsf-casilla'),p=document.querySelector('.wsm-enc.prop');"
                   "return JSON.stringify({hay:!!f,id:f?f.getAttribute('data-ficha'):'',titulo:t('.wsf-hd'),"
                   "partes:f?[].map.call(f.querySelectorAll('.wsf-parte small'),function(x){return x.textContent}):[],"
                   "bt:bs('.wsf-bt button'),otros:bs('.wsf-otros button'),"
                   "casilla:cas?{t:cas.textContent,c:cas.className}:null,armando:!!(f&&f.classList.contains('armando')),"
                   "barra:!!WSM.s.barra,elegido:WSM.s.elegido,tarjeta:!!(p&&p.offsetParent),"
                   "win:document.documentElement.classList.contains('wsm-win')})})()")

    def dom_encargo(self, nombre, luego=None):
        def con(r):
            try:
                d = json.loads(json.loads(r))
            except (ValueError, TypeError):
                d = {"crudo": str(r)[:200]}
            self.ev.setdefault("dom_encargo", {})[nombre] = d
            if luego:
                luego(d)
        self.js(self.DOM_ENCARGO, al_volver=con)

    def clic_en(self, b, selector, cual, persona=True):
        """Aprieta `selector`[cual] con un clic de la PÁGINA (sintético) y, si `persona`, anota antes un clic de persona
        en el centro de ese botón (`b`: {t, r}), como lo haría Raw Input con un ratón de verdad."""
        if not b or not b.get("r"):
            self.paso("sin_boton", selector=selector, cual=cual)
            return
        x, y, w, h = b["r"]
        if persona:
            self.clics.anotar(x + w / 2.0, y + h / 2.0, time.time())
        self.js("(function(){var b=document.querySelectorAll(%s)[%d];if(b)b.click()})()" % (json.dumps(selector), cual))

    def proponer_de_la_pagina(self):
        """Lo mismo que «Hazme un entregable ▾ › Minuta con pendientes», desde la página (con el origen de su plática)."""
        ag = json.dumps(self.agente)
        self.js("WSM.host({op:'encargo_proponer',agente:%s,plantilla:'minuta',pedido:'La minuta de la junta de hoy',"
                "origen_conv:WSM.origenAqui(%s)})" % (ag, ag))

    def guion_encargo(self, ahora):
        e = self.ev
        BT, OTROS = ".wsmw-fichas .wsf .wsf-bt button", ".wsmw-fichas .wsf .wsf-otros button"
        uno = lambda d, i: (d.get("bt") or [None, None])[i]                       # noqa: E731
        if self.fase == "arranque" and self.listo and any(x["t"] == "agentes" for x in e["eventos_puente"]) \
                and ahora - self.t_fase > 1.0:
            ids = next(x["ids"] for x in e["eventos_puente"] if x["t"] == "agentes")
            self.agente = self.op["agente"] or (ids[-1] if ids else "lumen")
            self.proponer_de_la_pagina()
            self.fase, self.t_fase = "propuesta", ahora
        elif self.fase == "propuesta" and ahora - self.t_fase > 0.3:
            # recién salida: aunque sea el clic de una persona, no cuenta
            self.fase, self.t_fase = "temprano", ahora
            self.dom_encargo("1_recien", luego=lambda d: self.clic_en(uno(d, 0), BT, 0, persona=True))
        elif self.fase == "temprano" and ahora - self.t_fase > 0.9:
            # ya armada, pero sin el clic de una persona: no cuenta
            self.fase, self.t_fase = "sin_persona", ahora
            self.foto("encargo")
            self.dom_encargo("2_armada", luego=lambda d: self.clic_en(uno(d, 0), BT, 0, persona=False))
        elif self.fase == "sin_persona" and ahora - self.t_fase > 0.5:
            # con tu clic; si su motor no se acota, primero sin marcar su casilla (se resalta y no pasa nada)
            def luego(d):
                self.fase, self.t_fase = ("resaltando" if d.get("casilla") else "encargado"), time.monotonic()
                self.clic_en(uno(d, 0), BT, 0, persona=True)
            self.fase = "esperando"
            self.dom_encargo("3_antes", luego=luego)
        elif self.fase == "resaltando" and ahora - self.t_fase > 0.6:
            def marcar(d):
                self.js("(function(){var c=document.querySelector('.wsmw-fichas .wsf .wsf-casilla');if(c)c.click()})()")
                self.clic_en(uno(d, 0), BT, 0, persona=True)
            self.fase, self.t_fase = "encargado", ahora
            self.dom_encargo("4_resaltada", luego=marcar)
        elif self.fase == "encargado" and ahora - self.t_fase > 0.8 and (ahora - self.t_fase > 12 or any(
                x["t"] == "encargo" for x in e["eventos_puente"])):
            # decidida: su ficha se va y el encargo llegó a la página (por el puente). Otra propuesta, para «Ahora no»
            self.fase, self.t_fase = "otra", ahora
            self.dom_encargo("5_decidida", luego=lambda d: self.proponer_de_la_pagina())
        elif self.fase == "otra" and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "ahora_no", ahora
            self.dom_encargo("6_otra", luego=lambda d: self.clic_en(uno(d, 1), BT, 1, persona=False))
        elif self.fase == "ahora_no" and ahora - self.t_fase > 0.6:
            # y una tercera, para «Verla en el chat» (abre su chat: con tu clic)
            self.fase, self.t_fase = "tercera", ahora
            self.dom_encargo("7_sin_ficha", luego=lambda d: self.proponer_de_la_pagina())
        elif self.fase == "tercera" and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "chat", ahora
            self.dom_encargo("8_tercera", luego=lambda d: self.clic_en((d.get("otros") or [None])[0], OTROS, 0, persona=True))
        elif self.fase == "chat" and ahora - self.t_fase > 1.2:
            # Greptile 3.3 · ya en su tarjeta del chat: «Encargar» sin el clic de una persona no sale (y la tarjeta vuelve
            # a esperar tu clic); con tu clic, sí. Lo de antes se cuenta aquí (lo de la tarjeta se suma después)
            def luego(_d):
                e["antes_de_la_tarjeta"] = {"enc": sum(1 for x in e["al_puente"] if x.get("op") == "encargar"),
                                            "dichos": sum(1 for x in e["eventos_puente"] if x["t"] == "encargo")}
                self.tarjeta_clic("10_tarjeta_antes", persona=False)
            self.fase, self.t_fase = "tarjeta_sin_clic", ahora
            self.dom_encargo("9_en_el_chat", luego=luego)
        elif self.fase == "tarjeta_sin_clic" and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "tarjeta_con_clic", ahora
            self.tarjeta_clic("11_tarjeta_sin_clic", persona=True)
        elif self.fase == "tarjeta_con_clic" and ahora - self.t_fase > 0.8 and (ahora - self.t_fase > 12 or sum(
                1 for x in e["eventos_puente"] if x["t"] == "encargo") > e.get("antes_de_la_tarjeta", {}).get("dichos", 0)):
            self.fase = "midiendo"
            self.dom_tarjeta("12_tarjeta_con_clic", luego=self.al_dom_encargo)

    #: Su tarjeta en el chat (la burbuja): sus botones con su marco y lo que dice. Con `marcar`, antes marca su casilla si
    #: «Encargar» espera que la elijas (un motor que Workspace no acota: lo eliges tú en la tarjeta).
    DOM_TARJETA = ("(function(marcar){var p=document.querySelector('.wsm-enc.prop');"
                   "function r(x){if(!x)return null;var b=x.getBoundingClientRect();return [b.left,b.top,b.width,b.height]}"
                   "var b0=p&&p.querySelector('.chips .chip'),c0=p&&p.querySelector('.wsm-nivel .casilla');"
                   "if(marcar&&b0&&b0.disabled&&c0&&c0.getAttribute('aria-pressed')!=='true'){c0.click();"
                   "p=document.querySelector('.wsm-enc.prop')}"
                   "var mal=p&&p.querySelector('.wsm-mal');"
                   "return JSON.stringify({hay:!!(p&&p.offsetParent),barra:!!WSM.s.barra,mal:mal?mal.textContent:'',"
                   "bt:p?[].map.call(p.querySelectorAll('.chips .chip'),function(b){return {t:b.textContent,r:r(b),"
                   "off:!!b.disabled}}):[]})})(%s)")

    def dom_tarjeta(self, nombre, luego=None, marcar=False):
        def con(r):
            try:
                d = json.loads(json.loads(r))
            except (ValueError, TypeError):
                d = {"crudo": str(r)[:200]}
            self.ev.setdefault("dom_encargo", {})[nombre] = d
            if luego:
                luego(d)
        self.js(self.DOM_TARJETA % ("true" if marcar else "false"), al_volver=con)

    def tarjeta_clic(self, nombre, persona):
        """«Encargar» de su tarjeta en el chat, con un clic de la PÁGINA (sintético) y, si `persona`, antes uno de persona
        en su centro (lo que anotaría Raw Input con un ratón de verdad)."""
        self.dom_tarjeta(nombre, luego=lambda d: self.clic_en((d.get("bt") or [None])[0], ".wsm-enc.prop .chips .chip", 0,
                                                              persona=persona), marcar=True)

    def al_dom_encargo(self, _d):
        e, D = self.ev, self.ev.get("dom_encargo", {})
        d1, d2, d3, d4, d5, d6, d7, d8, d9 = (D.get(k) or {} for k in (
            "1_recien", "2_armada", "3_antes", "4_resaltada", "5_decidida", "6_otra", "7_sin_ficha", "8_tercera",
            "9_en_el_chat"))
        t0, t1, t2 = (D.get(k) or {} for k in ("10_tarjeta_antes", "11_tarjeta_sin_clic", "12_tarjeta_con_clic"))
        props = [p.get("id") for p in e["pasos"] if p["paso"] == "propuesta" and p.get("hay")]
        todos = [x for x in e["al_puente"] if x.get("op") == "encargar"]
        antes = e.get("antes_de_la_tarjeta") or {}
        enc, de_la_tarjeta = todos[:antes.get("enc", 0)], todos[antes.get("enc", 0):]
        casilla = bool(d3.get("casilla"))
        rech = [r[2] for r in e["rechazos"] if str(r[0]).startswith("enc:")]
        rech_tarjeta = [r for r in e["rechazos"] if r[0] == (props[2] if len(props) > 2 else None)]
        dichos = [x for x in e["eventos_puente"] if x["t"] == "encargo"][:antes.get("dichos", 0)]
        chequeo = {
            "tres_propuestas": len(props) == 3,
            "la_arma_la_cascara": d2.get("titulo", "").endswith("propone encargarlo en segundo plano")
            and "Pediste" in (d2.get("partes") or []),
            "es_la_pagina_de_windows": bool(d2.get("win")),
            "sus_botones": [b["t"] for b in d2.get("bt") or []] == ["Encargar", "Ahora no"]
            and [b["t"] for b in d2.get("otros") or []] == ["Verla en el chat"],
            "se_arma_en_la_pagina": bool(d1.get("armando")) and not d2.get("armando"),
            "rechazos": rech[:2] == ["sin armar", "sin clic de una persona"],
            "su_casilla": (not casilla) or "resaltar" in ((d4.get("casilla") or {}).get("c") or ""),
            "encargar_con_tu_clic": len(enc) == 1 and enc[0].get("ref") == (props[0] if props else None)
            and bool(enc[0].get("origen")) and bool(enc[0].get("como_pagina")) == casilla,
            "el_puente_lo_lanzo": len(dichos) == 1 and dichos[0].get("ref") == (props[0] if props else None)
            and dichos[0].get("ok") is True and dichos[0].get("con_id") is True,
            "decidida_se_va": bool(d3.get("hay")) and not d5.get("hay"),
            "ahora_no_no_manda_nada": bool(d6.get("hay")) and not d7.get("hay") and len(enc) == 1,
            "verla_en_el_chat": bool(d8.get("hay")) and not d9.get("hay") and bool(d9.get("barra"))
            and bool(d9.get("tarjeta")),
            "el_chat_no_se_abre_solo": not d2.get("barra") and not d6.get("barra") and not d8.get("barra"),
            # Greptile 3.3 · su tarjeta en el chat pide lo mismo que su ficha: el clic de una persona sobre «Encargar»
            "tarjeta_sin_clic_no_encarga": [b["t"] for b in t0.get("bt") or []][:1] == ["Encargar"]
            and bool(t1.get("hay")) and not ((t1.get("bt") or [{}])[0]).get("off", True) and bool(t1.get("mal"))
            and [r[2] for r in rech_tarjeta] == ["sin clic de una persona"],
            "tarjeta_con_tu_clic_encarga": len(de_la_tarjeta) == 1 and len(props) > 2
            and de_la_tarjeta[0].get("ref") == props[2] and not t2.get("hay"),
        }
        e["chequeo"] = chequeo
        e["casilla"] = casilla
        e["ok"] = all(chequeo.values())
        self.acabar()

    # ── guion «aspecto»: cómo se ve (para compararlo con la Mac). En cada momento, una foto de SU página y la región de
    #    la ventana en ese momento (zonas y redondeos): probar_win compone lo que de verdad se ve ──
    DOM_ASPECTO = ("(function(){function r(s){var x=document.querySelector(s);if(!x||x.hidden||!x.offsetParent)return null;"
                   "var b=x.getBoundingClientRect(),c=getComputedStyle(x);return {r:[Math.round(b.left),Math.round(b.top),"
                   "Math.round(b.width),Math.round(b.height)],radio:[c.borderTopLeftRadius,c.borderTopRightRadius,"
                   "c.borderBottomRightRadius,c.borderBottomLeftRadius].join(' ')}}"
                   "var f=getComputedStyle(document.body).fontFamily,t=document.querySelector('.wsm');"
                   "return JSON.stringify({fuente:getComputedStyle(t||document.body).fontFamily,"
                   "segoe:document.fonts.check('14px \"Segoe UI\"'),variable:document.fonts.check('14px \"Segoe UI Variable Text\"'),"
                   "dpr:devicePixelRatio,ancho:innerWidth,alto:innerHeight,mini:!!(t&&t.classList.contains('mini')),"
                   "globo:r('.wsm>.wsm-globo'),barra:r('.wsm>.wsm-barra'),caja:r('.wsm-caja'),nido:r('.wsm-nido'),"
                   "ficha:r('.wsmw-fichas .wsf'),body:f})})()")

    def aspecto(self, nombre, luego=None):
        """Una foto y lo que mide la página en ese momento."""
        def con(r):
            try:
                self.ev.setdefault("aspecto", {})[nombre] = json.loads(json.loads(r))
            except (ValueError, TypeError):
                self.ev.setdefault("aspecto", {})[nombre] = {"crudo": str(r)[:200]}
            self.foto(nombre, luego=luego)
        self.js(self.DOM_ASPECTO, al_volver=con)

    def guion_aspecto(self, ahora):
        e = self.ev
        if self.fase == "arranque" and self.listo and any(x["t"] == "agentes" for x in e["eventos_puente"]) \
                and self.zonas and ahora - self.t_fase > 1.5:
            ids = next(x["ids"] for x in e["eventos_puente"] if x["t"] == "agentes")
            self.agente = self.op["agente"] or (ids[-1] if ids else "lumen")
            self.fase = "a1"
            self.aspecto("a1_reposo", luego=lambda: self._siguiente("a2_abrir"))
        elif self.fase == "a2_abrir":
            self.js("WSM.elegir(%s,true);WSM.barra(true)" % json.dumps(self.agente))
            self.fase, self.t_fase = "a2", ahora
        elif self.fase == "a2" and ahora - self.t_fase > 1.4:
            self.fase = "a2_foto"
            self.aspecto("a2_minichat", luego=lambda: self._siguiente("a3_escribir"))
        elif self.fase == "a3_escribir":
            e["respuestas_antes"] = sum(1 for x in e["eventos_puente"] if x["t"] == "respuesta")
            self.js("(function(){var R=WSM.piezas();R.ta.value=%s;R.ta.dispatchEvent(new Event('input',{bubbles:true}));"
                    "R.send.click()})()" % json.dumps(self.op["texto"]))
            self.fase, self.t_fase = "a3", ahora
        elif self.fase == "a3" and ahora - self.t_fase > 1.5 and (ahora - self.t_fase > 20 or sum(
                1 for x in e["eventos_puente"] if x["t"] == "respuesta") > e["respuestas_antes"]):
            self.fase, self.t_fase = "a3_espera", ahora
        elif self.fase == "a3_espera" and ahora - self.t_fase > 1.5:
            self.fase = "a3_foto"
            self.aspecto("a3_respuesta", luego=lambda: self._siguiente("a4_abrir"))
        elif self.fase == "a4_abrir":
            self.js("WSM.barra(true)")
            self.fase, self.t_fase = "a4", ahora
        elif self.fase == "a4" and ahora - self.t_fase > 1.4:
            self.fase = "a4_foto"
            self.aspecto("a4_minichat_con_platica", luego=lambda: self._siguiente("a5_ficha"))
        elif self.fase == "a5_ficha":
            self.js("WSM.guardar(true)")
            self.al_monito(json.dumps({"t": "fichas", "agente": self.agente,
                                       "esperan": [{"id": "x-1", "clase": "comando", "dato": "echo hola"}]}))
            self.fase, self.t_fase = "a5", ahora
        elif self.fase == "a5" and ahora - self.t_fase > 1.6:
            self.fase = "a5_foto"

            def fin():
                e["ok"] = all(k in self.fotos for k in ("a1_reposo", "a2_minichat", "a3_respuesta",
                                                        "a4_minichat_con_platica", "a5_ficha"))
                self.acabar()
            self.aspecto("a5_ficha", luego=fin)

    def _siguiente(self, fase):
        self.fase, self.t_fase = fase, time.monotonic()

    # ── F2 · guion «grande»: la ventana grande, con marco, en las pantallas de mentira (nadie la ve). ⤢ en la burbuja la
    #    abre; se platica ahí; se le cambia el tamaño (lo que hace Windows al soltar su borde); «─» la guarda con todo; el
    #    atajo la trae donde estaba; «⤡ Chico» la regresa a la burbuja; su ✕ la guarda. Nunca toma el foco (fantasma) ──
    DOM_GRANDE = ("(function(){var h=document.documentElement,G=document.querySelector('.wsm-grande'),"
                  "b=G&&!G.hidden?G.getBoundingClientRect():null,riel=document.querySelector('.wsm-grande .riel');"
                  "return JSON.stringify({ventana:h.classList.contains('wsm-ventana'),win:h.classList.contains('wsm-win'),"
                  "grande:!!WSM.s.grande,elegido:WSM.s.elegido||'',caja:b?[Math.round(b.width),Math.round(b.height)]:null,"
                  "ancho:innerWidth,alto:innerHeight,dpr:devicePixelRatio,riel:riel?riel.children.length:0,"
                  "texto:((G||document.body).innerText||'').slice(-800),modo:WSM.modo()})})()")
    DOM_CHICA = ("(function(){var g=document.querySelector('.wsm-gr');"
                 "return JSON.stringify({gr:!!g,gr_se_ve:!!(g&&g.offsetParent&&getComputedStyle(g).display!=='none'),"
                 "fuera:!!WSM.s.fuera,barra:!!WSM.s.barra,modo:WSM.modo(),"
                 "win:document.documentElement.classList.contains('wsm-win')})})()")
    TEXTO_GRANDE = "hola desde la ventana grande"
    DOM_FICHA_GRANDE = ("(function(){var f=document.querySelector('.wsm-grande .wsf'),b=f&&f.querySelector('.wsf-btn');"
                        "function r(x){var c=x.getBoundingClientRect();return [c.left,c.top,c.width,c.height]}"
                        "return JSON.stringify({hay:!!f,id:f?f.getAttribute('data-ficha'):'',si:b?{t:b.textContent,r:r(b)}:null})})()")

    def ficha_en_grande(self, nombre, luego):
        """La primera ficha de «Te esperan» en la ventana grande y su botón principal."""
        def con(r):
            try:
                d = json.loads(json.loads(r))
            except (ValueError, TypeError):
                d = {"crudo": str(r)[:200]}
            self.ev.setdefault("dom_grande", {})[nombre] = d
            luego(d)
        self.grande.correr(self.DOM_FICHA_GRANDE, al_volver=con)

    def clic_en_grande(self, b, persona):
        """Aprieta el botón principal de esa ficha con un clic de la PÁGINA y, si `persona`, anota antes un clic de
        persona en ESA ventana sobre ese botón (lo que haría Raw Input con un ratón de verdad)."""
        if not b or not b.get("r"):
            self.paso("sin_boton_en_grande")
            return
        x, y, w, h = b["r"]
        if persona:
            self.grande.clics.anotar(x + w / 2.0, y + h / 2.0, time.time())
        self.grande.correr("(function(){var b=document.querySelector('.wsm-grande .wsf .wsf-btn');if(b)b.click()})()")

    def dom_de(self, donde, nombre, luego=None):
        """Lo que se ve en una de las dos páginas (`donde`: «chica» o «grande»), a la evidencia."""
        def con(r):
            try:
                d = json.loads(json.loads(r))
            except (ValueError, TypeError):
                d = {"crudo": str(r)[:200]}
            self.ev.setdefault("dom_grande", {})[nombre] = d
            if luego:
                luego(d)
        if donde == "grande":
            self.grande.correr(self.DOM_GRANDE, al_volver=con)
        else:
            self.js(self.DOM_CHICA, al_volver=con)

    def hechos_grande(self):
        """La ventana grande de verdad: si existe, si se ve, su marco, su estilo, de quién es y si tiene el foco."""
        g = self.grande
        if not g.hwnd:
            return {"existe": False, "visible": False, "modo": g.modo, "json": GW.leer_archivo(g.ruta)}
        estilo = u32.GetWindowLongPtrW(g.hwnd, -16) & 0xFFFFFFFF
        ex = u32.GetWindowLongPtrW(g.hwnd, -20) & 0xFFFFFFFF
        return {"existe": bool(u32.IsWindow(g.hwnd)), "visible": g.visible, "marco": list(g.rect()),
                "con_marco": (estilo & GW.WS_CAPTION) == GW.WS_CAPTION and bool(estilo & GW.WS_THICKFRAME),
                "encima": bool(ex & WS_EX_TOPMOST), "de_la_burbuja": u32.GetWindow(g.hwnd, 4) == self.hwnd,
                "en_la_barra_de_tareas": bool(ex & 0x00040000), "foco": u32.GetForegroundWindow() == g.hwnd,
                "modo": g.modo, "json": GW.leer_archivo(g.ruta)}

    def clic_al_boton_grande(self):
        """⤢ en la burbuja (un clic de la página: abrirla no aprueba nada)."""
        self.js("(function(){var g=document.querySelector('.wsm-gr');if(g)g.click()})()")

    def guion_grande(self, ahora):
        e = self.ev
        g = self.grande
        if self.fase == "arranque" and self.listo and any(x["t"] == "agentes" for x in e["eventos_puente"]) \
                and ahora - self.t_fase > 1.5:
            ids = next(x["ids"] for x in e["eventos_puente"] if x["t"] == "agentes")
            self.agente = self.op["agente"] or (ids[-1] if ids else "lumen")
            e["g0"] = self.hechos_grande()
            self.js("WSM.elegir(%s,true);WSM.barra(true)" % json.dumps(self.agente))
            self.fase, self.t_fase = "barra", ahora
        elif self.fase == "barra" and ahora - self.t_fase > 1.0:
            self.fase, self.t_fase = "abriendo", ahora
            self.dom_de("chica", "1_chica", luego=lambda d: self.clic_al_boton_grande())
        elif self.fase == "abriendo" and g.lista and ahora - self.t_fase > 2.5:
            self.fase, self.t_fase = "abierta", ahora
            e["g1"] = self.hechos_grande()
            e["respuestas_antes"] = sum(1 for x in e["eventos_puente"] if x["t"] == "respuesta")
            self.dom_de("chica", "3_chica_callada")

            def escribir(_d):
                g.foto("grande_abierta")
                g.correr("(function(){try{var R=WSM.piezas();R.ta.value=%s;R.ta.dispatchEvent(new Event('input',"
                         "{bubbles:true}));R.send.click();return 'ok'}catch(x){return String(x)}})()"
                         % json.dumps(self.TEXTO_GRANDE), al_volver=lambda r: self.paso("escribir_grande", js=r))
                self.fase, self.t_fase = "escrito", time.monotonic()
            self.dom_de("grande", "2_grande", luego=escribir)
        elif self.fase == "abriendo" and ahora - self.t_fase > 25:
            self.fallo("la ventana grande no cargó su página")
        elif self.fase == "escrito" and ahora - self.t_fase > 1.5 and (ahora - self.t_fase > 20 or sum(
                1 for x in e["eventos_puente"] if x["t"] == "respuesta") > e["respuestas_antes"]):
            self.fase, self.t_fase = "contestado", ahora
            self.dom_de("grande", "4_respuesta")
            # un permiso de su motor: sale en «Te esperan» de la ventana grande
            self.al_monito(json.dumps({"t": "fichas", "agente": self.agente,
                                       "esperan": [{"id": "g-1", "clase": "leer", "dato": "notas.txt"}]}))
        elif self.fase == "contestado" and ahora - self.t_fase > 1.2:
            self.fase = "ficha_1"

            def sin_persona(d):
                self.clic_en_grande(d.get("si"), persona=False)           # un clic que no es de una persona: no cuenta
                self.fase, self.t_fase = "ficha_2", time.monotonic()
            self.ficha_en_grande("f1_en_grande", sin_persona)
        elif self.fase == "ficha_2" and ahora - self.t_fase > 0.8:
            self.fase = "ficha_3"

            def con_persona(d):
                self.clic_en_grande(d.get("si"), persona=True)            # tu clic, en ESA ventana y sobre ese botón
                self.fase, self.t_fase = "ficha_hecha", time.monotonic()
            self.ficha_en_grande("f2_sigue", con_persona)
        elif self.fase == "ficha_hecha" and ahora - self.t_fase > 0.8:
            self.fase = "midiendo_ficha"

            def redimensionar(_d):
                r = g.rect()
                nuevo = (r[0] + 40, r[1] + 30, r[0] + 40 + 900, r[1] + 30 + 600)
                e["nuevo"] = list(nuevo)
                u32.SetWindowPos(g.hwnd, None, nuevo[0], nuevo[1], 900, 600, 0x0004 | 0x0010)
                u32.SendMessageW(g.hwnd, GW.WM_EXITSIZEMOVE, 0, 0)         # lo que manda Windows al soltar su borde
                self.fase, self.t_fase = "redimensionada", time.monotonic()
            self.ficha_en_grande("f3_contestada", redimensionar)
        elif self.fase == "redimensionada" and ahora - self.t_fase > 1.0:
            self.fase, self.t_fase = "midiendo_tam", ahora

            def minimizar(_d):
                e["g2"] = self.hechos_grande()
                g.correr("WSMEntregas.minimizar()")                         # «─ Minimizar» (y Esc): todo se guarda
                self.fase, self.t_fase = "minimizada", time.monotonic()
            self.dom_de("grande", "5_redimensionada", luego=minimizar)
        elif self.fase == "minimizada" and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "midiendo_min", ahora

            def llamar(_d):
                e["g3"] = self.hechos_grande()
                self.atajo()                                                # Ctrl+Alt+Espacio (lo que llega con WM_HOTKEY)
                self.fase, self.t_fase = "llamada", time.monotonic()
            self.dom_de("chica", "6_chica_minimizada", luego=llamar)
        elif self.fase == "llamada" and ahora - self.t_fase > 1.2:
            e["g4"] = self.hechos_grande()
            g.correr("WSMEntregas.achicar()")                               # «⤡ Chico»: a la burbuja
            self.fase, self.t_fase = "achicada", ahora
        elif self.fase == "achicada" and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "midiendo_chico", ahora

            def otra_vez(_d):
                e["g5"] = self.hechos_grande()
                self.clic_al_boton_grande()                                 # ⤢ otra vez (la barra está abierta)
                self.fase, self.t_fase = "otra_vez", time.monotonic()
            self.dom_de("chica", "7_chica_en_chico", luego=otra_vez)
        elif self.fase == "otra_vez" and ahora - self.t_fase > 1.5:
            e["g6"] = self.hechos_grande()
            u32.PostMessageW(g.hwnd, w32.WM_CLOSE, 0, 0)                    # su ✕ (o Alt+F4)
            self.fase, self.t_fase = "cerrada", ahora
        elif self.fase == "cerrada" and ahora - self.t_fase > 1.2:
            self.fase = "midiendo"
            e["g7"] = self.hechos_grande()
            self.dom_de("chica", "8_chica_final", luego=self.al_grande)

    def al_grande(self, _d):
        e, D = self.ev, self.ev.get("dom_grande", {})
        g0, g1, g2, g3, g4, g5, g6, g7 = (e.get("g%d" % i) or {} for i in range(8))
        d1, d2, d3, d4, d5, d6, d7, d8 = (D.get(k) or {} for k in (
            "1_chica", "2_grande", "3_chica_callada", "4_respuesta", "5_redimensionada", "6_chica_minimizada",
            "7_chica_en_chico", "8_chica_final"))
        nuevo = e.get("nuevo") or [0, 0, 0, 0]
        guardado = (g2.get("json") or {}).get("marcos", {}).get(L.firma(self.pantallas()))
        resp = [x for x in e["eventos_puente"] if x["t"] == "respuesta" and x.get("agente") == self.agente]
        f1, f2, f3 = (D.get(k) or {} for k in ("f1_en_grande", "f2_sigue", "f3_contestada"))
        permisos = [x for x in e["al_puente"] if x.get("op") == "permiso" and x.get("id") == "g-1"]
        rech = [r[2] for r in e["rechazos"] if str(r[0]).endswith(":g-1")]
        caja2, caja5 = d2.get("caja") or [0, 0], d5.get("caja") or [0, 0]
        chequeo = {
            "nunca_se_abre_sola": not g0.get("existe"),
            "se_ve_su_boton": bool(d1.get("gr_se_ve")) and bool(d1.get("win")),
            "abre_con_su_boton": bool(g1.get("visible")),
            "con_marco_encima_y_sin_barra_de_tareas": bool(g1.get("con_marco")) and bool(g1.get("encima"))
            and bool(g1.get("de_la_burbuja")) and not g1.get("en_la_barra_de_tareas"),
            "la_misma_pagina_en_grande": bool(d2.get("ventana")) and bool(d2.get("win")) and bool(d2.get("grande"))
            and abs(caja2[0] - (d2.get("ancho") or -9)) <= 2 and d2.get("elegido") == self.agente,
            "la_burbuja_se_calla": bool(d3.get("fuera")) and not d3.get("barra"),
            "se_platica_ahi": self.TEXTO_GRANDE in (d4.get("texto") or "") and len(resp) > 0,
            "te_esperan_solo_con_tu_clic": bool(f1.get("hay")) and bool(f1.get("si")) and bool(f2.get("hay"))
            and rech == ["sin clic de una persona"] and not f3.get("hay")
            and [x.get("decision") for x in permisos] == ["permitir"],
            "cambia_de_tamano": (g2.get("marco") == nuevo) and (d5.get("ancho") or 0) < (d2.get("ancho") or 0)
            and abs(caja5[0] - (d5.get("ancho") or -9)) <= 2,
            "recuerda_tamano_y_lugar": guardado == [nuevo[0], nuevo[1], nuevo[2] - nuevo[0], nuevo[3] - nuevo[1]]
            and (g2.get("json") or {}).get("modo") == "grande",
            "minimizar_la_guarda_con_todo": bool(g3.get("existe")) and not g3.get("visible") and g3.get("modo") == "grande"
            and not d6.get("fuera") and d6.get("modo") == "grande" and not d6.get("barra"),
            "el_atajo_la_trae_donde_estaba": bool(g4.get("visible")) and g4.get("marco") == nuevo,
            "chico_vuelve_a_la_burbuja": not g5.get("visible") and g5.get("modo") == "chico" and bool(d7.get("barra"))
            and not d7.get("fuera") and (g5.get("json") or {}).get("modo") == "chico",
            "su_x_la_guarda": bool(g6.get("visible")) and bool(g7.get("existe")) and not g7.get("visible")
            and g7.get("modo") == "grande" and not d8.get("barra"),
            "sin_tomar_el_foco": not any(x.get("foco") for x in (g1, g2, g4, g6)),
        }
        e["chequeo"] = chequeo
        e["ok"] = all(chequeo.values())
        self.acabar()

    # ── F2 · guion «grande_reabre»: otra vez la cáscara (ya con grande.json de antes): no se abre sola aunque la
    #    dejaste en grande; el atajo la trae donde la dejaste ──
    def guion_grande_reabre(self, ahora):
        e, g = self.ev, self.grande
        if self.fase == "arranque" and self.listo and any(x["t"] == "agentes" for x in e["eventos_puente"]) \
                and ahora - self.t_fase > 2.5:
            e["g0"] = self.hechos_grande()
            ps = self.pantallas()
            e["esperado"] = list(GW.valido(GW.leer(e["g0"]["json"], L.firma(ps))[1], ps) or GW.de_fabrica(ps[L.principal(ps)]))
            self.atajo()
            self.fase, self.t_fase = "llamada", ahora
        elif self.fase == "llamada" and g.lista and ahora - self.t_fase > 2.5:
            self.fase, self.t_fase = "midiendo_1", ahora

            def guardar(_d):
                e["g1"] = self.hechos_grande()
                g.foto("grande_reabierta")
                g.correr("WSMEntregas.minimizar()")
                self.fase, self.t_fase = "guardada", time.monotonic()
            self.dom_de("grande", "1_grande", luego=guardar)
        elif self.fase == "llamada" and ahora - self.t_fase > 25:
            self.fallo("la ventana grande no cargó su página")
        elif self.fase == "guardada" and ahora - self.t_fase > 1.2:
            self.fase = "midiendo"
            g0, g1, g2 = e["g0"], e["g1"], self.hechos_grande()
            e["g2"] = g2
            d1 = e.get("dom_grande", {}).get("1_grande") or {}
            e["chequeo"] = {
                "nunca_se_abre_sola": not g0.get("existe"),
                "la_habias_dejado_en_grande": (g0.get("json") or {}).get("modo") == "grande",
                "el_atajo_la_trae_donde_la_dejaste": bool(g1.get("visible")) and g1.get("marco") == e["esperado"],
                "la_misma_pagina_en_grande": bool(d1.get("ventana")) and bool(d1.get("grande")),
                "minimizar_la_guarda": not g2.get("visible") and g2.get("modo") == "grande",
                "sin_tomar_el_foco": not g1.get("foco"),
            }
            e["ok"] = all(e["chequeo"].values())
            self.acabar()

    # ── F1 · guion «visible»: el hub lo esconde y lo enseña (visible.json); el atajo lo trae y lo anota ──
    def guion_visible(self, ahora):
        e, est = self.ev, self.op["estado"]
        if self.fase == "arranque" and self.listo and ahora - self.t_fase > 1.2:
            self.fase, self.t_fase = "escondiendo", ahora
            e["v0"] = bool(u32.IsWindowVisible(self.hwnd))
            V.escribir(False, est)                                     # lo que hace el botón del hub
        elif self.fase == "escondiendo" and ahora - self.t_fase > 1.6:
            self.fase, self.t_fase = "escondida", ahora
            e["v1"] = {"visible": bool(u32.IsWindowVisible(self.hwnd)), "escondida": self.escondida}
            e["contador_antes"] = self.icono_n                          # (lo que ya esperaba: un toque de antes, p. ej.)
            self.al_monito(json.dumps({"t": "fichas", "agente": "lumen", "esperan": [{"id": "v-1", "clase": "leer", "dato": "a.txt"}]}))
            e["contador_escondida"] = self.icono_n
            antes = V.leer(est)
            self.atajo()                                                # Ctrl+Alt+Espacio (lo que llega con WM_HOTKEY)
            e["v2"] = {"visible": bool(u32.IsWindowVisible(self.hwnd)), "escondida": self.escondida,
                       "archivo": V.leer(est), "antes": antes, "foco_intacto": u32.GetForegroundWindow() != self.hwnd}
        elif self.fase == "escondida" and ahora - self.t_fase > 1.0:
            self.fase, self.t_fase = "otra_vez", ahora
            V.escribir(False, est)
        elif self.fase == "otra_vez" and ahora - self.t_fase > 1.6:
            self.fase, self.t_fase = "enseñando", ahora
            e["v3"] = {"visible": bool(u32.IsWindowVisible(self.hwnd)), "escondida": self.escondida}
            V.escribir(True, est)                                      # el hub la enseña
        elif self.fase == "enseñando" and ahora - self.t_fase > 1.6:
            e["v4"] = {"visible": bool(u32.IsWindowVisible(self.hwnd)), "escondida": self.escondida}
            v2 = e["v2"]
            e["chequeo"] = {
                "el_hub_la_esconde": e["v0"] and not e["v1"]["visible"] and e["v1"]["escondida"],
                "escondida_cuenta_en_el_icono": e["contador_escondida"] == e["contador_antes"] + 1,
                "el_atajo_la_trae_y_lo_anota": v2["visible"] and not v2["escondida"] and bool(v2["archivo"])
                and v2["archivo"]["visible"] is True and v2["archivo"] != v2["antes"],
                "otra_vez_escondida": not e["v3"]["visible"],
                "el_hub_la_ensena": e["v4"]["visible"] and not e["v4"]["escondida"],
                "sin_tomar_el_foco": v2["foco_intacto"],
            }
            e["ok"] = all(e["chequeo"].values())
            self.fase = "midiendo"
            self.acabar()

    def guion_arrastre(self):
        """Arrastra el nido con un ratón DE MENTIRA (una lista de puntos): del nido a `--destino`, en 14 pasos, y suelta.
        El ratón de verdad no se toca ni se lee; la ventana sí se mueve de verdad."""
        n = self.col["nido"]
        x0, y0 = (n[0] + n[2]) // 2, (n[1] + n[3]) // 2
        x1, y1 = self.op["destino"]
        puntos = [(x0 + (x1 - x0) * i // 14, y0 + (y1 - y0) * i // 14) for i in range(15)]
        self.ev["arrastre"] = {"de": [x0, y0], "a": [x1, y1], "ventana_antes": self.marco(), "nido_antes": list(n),
                               "lado_antes": list(self.lado), "escala_antes": self.escala, "marcos": []}
        estado = {"i": 0}

        def raton():
            return puntos[min(estado["i"], len(puntos) - 1)]

        def boton():
            estado["i"] += 1
            if 1 < estado["i"] <= len(puntos):
                self.ev["arrastre"]["marcos"].append(self.marco()[:2])
            return estado["i"] <= len(puntos)
        self.raton, self.boton = raton, boton
        self.t_fase = time.monotonic()
        self.mensaje({"op": "arrastrar", "fase": "empieza"})          # lo que manda la burbuja al pasar su umbral

    def al_dom_arrastre(self, r):
        try:
            d = json.loads(json.loads(r))
        except (ValueError, TypeError):
            d = {"crudo": str(r)[:300]}
        a = self.ev["arrastre"]
        a.update(pagina=d, ventana_despues=self.marco(), nido_despues=list(self.col["nido"]), lado_despues=list(self.lado),
                 escala_despues=self.escala, pantalla_despues=self.col["pantalla"], lugar_json=L.leer(self.ruta_lugar),
                 se_movio=len(set(map(tuple, a["marcos"]))) > 3)
        p = self.pantallas()[self.col["pantalla"]]
        n, t = self.col["nido"], p["trabajo"]
        a["nido_dentro"] = bool(t[0] <= n[0] and t[1] <= n[1] and n[2] <= t[2] and n[3] <= t[3])
        a["ventana_donde_debe"] = (a["ventana_despues"] == list(self.col["ventana"]))
        # la mudanza (si cambió de lado o de escala): la página contestó sus dos fases, la foto se fue y mientras se mudaba
        # la región no tuvo nada (ni el nido, que tapaba la foto: nada negro)
        mud = [p for p in self.ev["pasos"] if p["paso"] in ("mudanza", "mudanza_lista")]
        lista = next((p for p in mud if p["paso"] == "mudanza_lista"), None)
        a["mudanza"] = {"hubo": bool(mud), "contesto": (lista or {}).get("contesto"), "sin_contestar": (lista or {}).get(
            "sin_contestar"), "foto": any(p.get("foto") for p in mud if p["paso"] == "mudanza"),
            "foto_quitada": (lista or {}).get("foto_quitada"), "zonas_mudando": self.ev.get("zonas_mudando", [])[:4]}
        m = a["mudanza"]
        a["mudanza_bien"] = (not m["hubo"]) or (m["contesto"] == [1, 2] and bool(m["foto_quitada"])
                                                and [] in m["zonas_mudando"])
        self.ev["ok"] = bool(a["se_movio"] and a["nido_dentro"] and a["lugar_json"] and a["ventana_donde_debe"] and
                             a["mudanza_bien"] and
                             d.get("lado") == {"h": self.lado[0], "v": self.lado[1]} and not d.get("arrastra") and
                             abs(float(d.get("dpr") or 0) - self.escala) < 0.01)
        self.foto("arrastre_despues", luego=self.acabar)

    def medir_telon(self):
        """Qué se ve de verdad en la pantalla, SOLO dentro del telón propio, y a qué ventana le llegaría un clic."""
        x0, y0, x1, y1 = self.marco()
        w, h = x1 - x0, y1 - y0
        ok, px = capturar(x0, y0, w, h)
        with open(os.path.join(self.op["evidencia"], "telon_pantalla.png"), "wb") as fh:
            fh.write(a_png(px, w, h))

        def color(x, y):
            i = (y * w + x) * 4
            return "#%02x%02x%02x" % (px[i + 2], px[i + 1], px[i])

        def de_quien(x, y):
            raiz = u32.GetAncestor(u32.WindowFromPoint(W.POINT(x0 + x, y0 + y)), 2)
            return "burbuja" if raiz == self.hwnd else "telón (lo de abajo)" if raiz == self.telon else "otra"
        e = self.escala
        nido = next((z for z in self.zonas if z[2] == 100), self.zonas[0])
        nx, ny, nw, nh = [int(round(v * e)) for v in nido]
        puntos = {"centro_del_nido": (nx + nw // 2, ny + nh // 2), "esquina_redonda_del_nido": (nx + 2, ny + 2),
                  "borde_del_nido": (nx + nw // 2, ny + 3), "fuera_de_la_burbuja": (8, 8)}
        verdes = sum(1 for i in range(0, len(px), 4) if px[i] == 0 and px[i + 1] == 255 and px[i + 2] == 0)
        medido = {"captura_ok": ok, "tamano": [w, h], "nido": [nx, ny, nw, nh], "por_capas": self.op["capa"],
                  "con_region": not self.op["sin_region"], "radios": self.radios,
                  "verde_del_telon_%": round(100.0 * verdes / (w * h), 1), "hora": time.strftime("%H:%M:%S"),
                  "puntos": {k: {"xy": list(v), "color": color(*v), "clic_para": de_quien(*v)} for k, v in puntos.items()}}
        self.ev["telon"] = medido
        self.paso("telon", **medido)
        p = medido["puntos"]
        self.ev["ok"] = bool(ok and p["centro_del_nido"]["clic_para"] == "burbuja" and
                             p["esquina_redonda_del_nido"]["color"] == "#00ff00" and
                             p["esquina_redonda_del_nido"]["clic_para"] != "burbuja")
        self.acabar()

    def escribir(self, ag):
        self.al_puente({"op": "elegir", "agente": ag})
        texto = self.op["texto"]
        self.js("(function(){try{WSM.elegir(%s,true);WSM.barra(true);var R=WSM.piezas();R.ta.value=%s;"
                "R.ta.dispatchEvent(new Event('input',{bubbles:true}));R.send.click();return 'ok'}catch(e){return String(e)}})()"
                % (json.dumps(ag), json.dumps(texto)), al_volver=lambda r: self.paso("escribir", agente=ag, js=r))
        self.fase, self.t_fase = "escrito", time.monotonic()

    def al_dom(self, r):
        try:
            d = json.loads(json.loads(r))
        except (ValueError, TypeError):
            d = {"crudo": str(r)[:300]}
        self.ev["dom"] = d
        texto = d.get("texto") or ""
        self.ev["ok"] = bool(self.listo and self.op["texto"] in texto and
                             any(e["t"] == "respuesta" for e in self.ev["eventos_puente"]) and
                             not any(p["paso"] == "teclado_tomado" for p in self.ev["pasos"]))
        self.foto("2_conversacion", luego=self.acabar)

    def acabar(self):
        self.ev["ventanas"] = mis_ventanas()
        self.ev["foco_intacto_al_final"] = (u32.GetForegroundWindow() == self.foco_antes)
        self.ev["region"] = self.region()
        self.ev["zonas"], self.ev["radios"] = self.zonas, self.radios
        self.ev["fotos"] = self.fotos
        self.ev["ok"] = bool(self.ev["ok"] and self.ev["foco_intacto_al_final"])
        self.fase = "fin"
        self.cerrar()

    def fallo(self, motivo):
        self.ev["fallo"] = motivo
        self.ev["ok"] = False
        anotar("✗ " + motivo)
        self.ev["ventanas"] = mis_ventanas()
        self.fase = "fin"
        self.cerrar()

    # ── abrir y cerrar ──
    def cerrar(self):
        if self.cerrando:
            return
        self.cerrando = True
        if self.op["evidencia"]:
            with open(os.path.join(self.op["evidencia"], "evidencia.json"), "w", encoding="utf-8") as fh:
                json.dump(self.ev, fh, ensure_ascii=False, indent=1)
        try:
            if self.puente and self.puente.poll() is None:
                self.puente.stdin.close()
                self.puente.wait(timeout=3)
        except (OSError, subprocess.SubprocessError):
            try:
                self.puente.kill()
            except OSError:
                pass
        if self.foto_mudanza:
            u32.DestroyWindow(self.foto_mudanza)
        try:
            self.grande.cerrar()                                        # (guarda dónde estaba, si estaba a la vista)
        except OSError:
            pass
        # F3 · las manos: lo que esperaba se contesta, el puerto se cierra y su ficha y su turno se van
        for pid in list(self.esperan):
            self.esperan.pop(pid)["fin"](200, {"ok": False, "texto": "Workspace Compañero se cerró: su propuesta no quedó."})
        if getattr(self, "manos_prueba", None):
            self.manos_prueba.cerrar()
        try:
            self.pizarra.cerrar()
        except OSError:
            pass
        if self.servidor:
            self.servidor.parar()
            SW.borrar_manos(self.op["estado"])
        SW.borrar_turno(self.op["estado"], pid=os.getpid())
        if self.ctrl:
            try:
                com(self.ctrl, 24)()                                    # Close: apaga los procesos del WebView2
            except OSError:
                pass
        if self.icono and not self.icono_fuera:
            bandeja(self.hwnd, 2)
        if self.icono:
            u32.DestroyIcon(self.icono)
        if self.telon:
            u32.DestroyWindow(self.telon)
        u32.UnregisterHotKey(self.hwnd, 1)
        self.quitar_pid()
        anotar("cerrado")
        u32.DestroyWindow(self.hwnd)

    def quitar_pid(self):
        """app.pid se va solo si todavía es el de esta cáscara."""
        try:
            if w32.pid_de_archivo(self.ruta_pid, vivo=False) == os.getpid():
                os.remove(self.ruta_pid)
        except OSError:
            pass

    def correr(self):
        os.makedirs(self.op["estado"], exist_ok=True)
        # UNA cáscara por carpeta de estado: su candado entre procesos, toda su vida (estado_win.una_sola; si el proceso
        # muere, el sistema lo suelta). Dos aperturas a la vez: la segunda lo ve tomado y se va, sin tocar app.pid
        self.candado = EST.una_sola(self.ruta_pid)
        if self.candado is None:
            anotar("ya hay un Workspace Compañero abierto (su candado está tomado): este se va")
            return YA_HAY
        try:
            atomico.escribir(self.ruta_pid, str(os.getpid()))
            self.crear_ventana()
            self.arrancar_manos()                                        # F3: su puerto (después de la ventana: le avisa)
            self.crear_webview()
            msg = W.MSG()
            while u32.GetMessageW(C.byref(msg), None, 0, 0) > 0:
                u32.TranslateMessage(C.byref(msg))
                u32.DispatchMessageW(C.byref(msg))
        finally:
            self.quitar_pid()
            SW.borrar_manos(self.op["estado"])                           # (F3: si es la nuestra)
            EST.soltar(self.candado)
        return 0 if (self.ev["ok"] or not self.op["guion"]) else 1


class ManosDePrueba:
    """(Solo los guiones F3) El servidor de las manos DE VERDAD (escritorio/manos_mcp.py) como proceso, como lo arranca el
    motor del agente: se le habla por su entrada (JSON-RPC) y contesta por su salida. Su línea de comando nombra
    manos_mcp: así la cáscara lo reconoce en la tabla TCP, como al de verdad."""

    def __init__(self):
        self.p = subprocess.Popen([w32.python_con_consola(), os.path.join(ESCRITORIO, "manos_mcp.py")], cwd=RAIZ,
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                  creationflags=0x08000000, env=dict(os.environ, PYTHONUTF8="1"))
        self.llegaron, self.n = {}, 0
        threading.Thread(target=self._leer, name="manos-de-prueba", daemon=True).start()

    def _leer(self):
        for cruda in self.p.stdout:
            try:
                d = json.loads(cruda.decode("utf-8", "replace"))
            except ValueError:
                continue
            if isinstance(d, dict) and "id" in d:
                self.llegaron[d["id"]] = d

    def pedir(self, metodo, params=None):
        """Manda el pedido; → lo que espera el guion: su respuesta (en una lista) cuando llegue."""
        self.n += 1
        n = self.n
        self.p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": n, "method": metodo, "params": params or {}},
                                       ensure_ascii=False) + "\n").encode("utf-8"))
        self.p.stdin.flush()
        return lambda: [self.llegaron[n]] if n in self.llegaron else None

    def cerrar(self):
        try:
            self.p.stdin.close()
            self.p.wait(timeout=5)
        except (OSError, subprocess.SubprocessError):
            try:
                self.p.kill()
            except OSError:
                pass


GUIONES = ("conversacion", "arrastre", "reposo", "bandeja", "telon", "fichas", "visible", "encargo", "grande", "grande_reabre",
           "aspecto", "pizarra", "encargar_agente")


def opciones(argv):
    op = {"html": os.path.join(ESCRITORIO, "web", "monito.html"), "evidencia": "", "agente": "", "capa": False,
          "texto": "hola desde Windows", "segundos": 0, "sin_region": False, "tamano": None, "guion": "",
          "fantasma": False, "pantallas": None, "destino": None, "estado": "", "datos": ""}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("--capa", "--fantasma"):
            op[a[2:]] = True
        elif a == "--sin-region":
            op["sin_region"] = True
        elif a in ("--html", "--evidencia", "--agente", "--texto", "--datos", "--estado", "--guion") and i + 1 < len(argv):
            i += 1
            op[a[2:]] = argv[i]
        elif a == "--segundos" and i + 1 < len(argv):
            i += 1
            op["segundos"] = float(argv[i])
        elif a in ("--tamano", "--destino") and i + 1 < len(argv):
            i += 1
            op[a[2:]] = tuple(int(v) for v in argv[i].split(","))
        elif a == "--pantallas" and i + 1 < len(argv):
            i += 1
            with open(argv[i], encoding="utf-8") as fh:
                op["pantallas"] = json.load(fh)
        else:
            sys.stderr.write(__doc__ + "\n")
            return None
        i += 1
    if op["guion"] and (op["guion"] not in GUIONES or not op["evidencia"]):
        sys.stderr.write("--guion (%s) pide --evidencia <dir>\n" % "|".join(GUIONES))
        return None
    if op["guion"] == "arrastre" and not op["destino"]:
        sys.stderr.write("--guion arrastre pide --destino x,y\n")
        return None
    op["estado"] = op["estado"] or carpeta_estado()
    op["datos"] = op["datos"] or os.path.join(op["estado"], "webview2")
    return op


def main(argv=None):
    try:
        import _utf8
        _utf8.harden()
    except ImportError:
        pass
    if os.name != "nt":
        sys.stderr.write("Esta es la cáscara de Windows. En la Mac: escritorio/abrir.py\n")
        return 2
    op = opciones(sys.argv[1:] if argv is None else argv)
    if op is None:
        return 2
    os.makedirs(op["evidencia"] or op["estado"], exist_ok=True)
    w32.abrir_log(os.path.join(op["evidencia"] or op["estado"], "cascara.log"))
    anotar("cáscara arriba · pid %d · copia %s%s" % (os.getpid(), RAIZ, " · guion " + op["guion"] if op["guion"] else ""))
    try:
        return Companero(op).correr()
    except OSError as e:
        anotar("✗ no arrancó: %s" % e)
        return 1


if __name__ == "__main__":
    sys.exit(main())
