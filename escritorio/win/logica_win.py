#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/logica_win — lo de la cáscara de Windows que es pura cuenta (corre y se prueba en la Mac).

  · el saludo a la página (WSM.app): {version: 3, capacidades, sistema: "windows", atajo: "Ctrl+Alt+Espacio"}. La página
    distingue por `sistema` (no por capacidades nuevas de la app de la Mac);
  · qué hace la cáscara con cada op de la burbuja: la atiende ella, va al puente o se ignora sin error;
  · la dirección de la página: un nombre de host virtual (SetVirtualHostNameToFolderMapping) en vez de file:///…, así una
    carpeta con «ñ» o acentos no deja la burbuja en blanco; y la comparación, ya normalizada, de lo que reporta WebView2;
  · visible.json (contrato C3, escritorio/visible.py): qué aplicar de lo que se lee;
  · el icono junto al reloj con su contador: los píxeles (un círculo lavanda con ojos y, si algo te espera, su punto o su
    número), sin archivos .ico ni Pillow.
Stdlib."""
import unicodedata
from urllib.parse import quote, unquote, urlsplit

#: El contrato app↔burbuja (escritorio/mac: Contrato.version).
CONTRATO_VERSION = 3
#: Lo que sabe hacer esta cáscara, con los nombres de la Mac: los permisos de su motor salen como fichas junto al nido
#: (las pinta la página, no la burbuja de chat) y cada botón de una entrega contesta (WSMEntregas.hecho).
CAPACIDADES = ("fichas", "resultados")
SISTEMA = "windows"
#: Alt+Espacio es de Windows (el menú de la ventana): el nuestro es Ctrl+Alt+Espacio.
ATAJO = "Ctrl+Alt+Espacio"
#: RegisterHotKey: MOD_ALT | MOD_CONTROL | MOD_NOREPEAT, y la barra espaciadora.
MOD_ATAJO, VK_ATAJO = 0x0001 | 0x0002 | 0x4000, 0x20
#: Otro programa ya tiene esa combinación (ERROR_HOTKEY_ALREADY_REGISTERED).
YA_REGISTRADO = 1409
AVISO_ATAJO = ("Otro programa ya usa Ctrl+Alt+Espacio, así que ese atajo no me llega. Llámame con un clic en mí o desde "
               "mi icono junto al reloj.")
#: El host virtual de la página (un dominio reservado: nunca es uno de verdad).
HOST = "companero.example"


def saludo(guion=False):
    """Lo que la cáscara le dice a la página al presentarse (WSM.app)."""
    return {"version": CONTRATO_VERSION, "capacidades": list(CAPACIDADES) + (["guion"] if guion else []),
            "sistema": SISTEMA, "atajo": ATAJO}


def js_saludo(guion=False):
    import json
    return "typeof WSM!=='undefined'&&typeof WSM.app==='function'&&WSM.app(%s)" % json.dumps(
        saludo(guion), ensure_ascii=False, sort_keys=True)


# ── qué se hace con cada op de la burbuja ──
#: Las atiende la cáscara (no van al puente).
DE_LA_CASCARA = ("listo", "zonas", "llamar", "barra", "arrastrar", "mudanza", "guardar", "pide", "toques", "copiar_texto",
                 "abrir_enlace", "grande", "grande_estado", "borrador", "entrega_abrir", "entrega_copiar",
                 "encargo_proponer", "encargo_decidir", "encargo_recado")
#: Las manos de la pantalla, la voz y lo de la Mac que en Windows todavía no está: se ignoran sin error (y si esperan
#: respuesta, se les dice que no está). (La pizarra y encargar del agente no pasan por aquí: llegan por el puerto de las
#: manos, escritorio/win/servidor_win.py.) El asa de la ventana grande tampoco: en Windows lleva el marco del sistema.
IGNORADAS = ("volver", "medir", "guion_log", "guion_foto", "zonas_arrastre", "grande_asa",
             "frente_adjuntar", "pasar_frente")
PREFIJOS_IGNORADOS = ("voz_", "actuar_", "manos_", "recorrido_")
#: Botones de una entrega que en Windows todavía no están (la página los esconde): si llegan, «todavía no».
ENTREGA_NO = ("entrega_vista", "entrega_compartir", "entrega_correo", "entrega_guardar")
NO_EN_WINDOWS = "Eso todavía no está en Windows: usa «Abrir» o «Copiar el archivo»."


def que_hago(op):
    """→ 'cascara' | 'ficha' | 'no_disponible' | 'ignorar' | 'puente'."""
    if not isinstance(op, str) or not op:
        return "ignorar"
    if op.startswith("ficha_"):
        return "ficha"
    if op in DE_LA_CASCARA:
        return "cascara"
    if op in ENTREGA_NO:
        return "no_disponible"
    if op in IGNORADAS or op.startswith(PREFIJOS_IGNORADOS):
        return "ignorar"
    return "puente"


# ── la región de la ventana: cada pieza con el redondeo de CADA esquina (lo de fuera no existe; lo transparente de
#    adentro se vería negro: por eso la región es justo lo que se pinta) ──
def _num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and v == v and abs(v) != float("inf")


def piezas_region(zonas, radios, escala):
    """Las zonas de la página ([x, y, ancho, alto] en píxeles de CSS) y sus redondeos ([arriba-izq, arriba-der,
    abajo-der, abajo-izq] cada una; o un número para las cuatro, como antes) → [(izq, arriba, der, abajo, [4 radios])]
    en píxeles de verdad. Un redondeo nunca pasa de la mitad de su pieza; lo que viene mal no recorta nada."""
    out = []
    for i, z in enumerate(zonas or []):
        if not (isinstance(z, (list, tuple)) and len(z) == 4 and all(_num(v) for v in z)):
            continue
        x, y, w, h = [int(round(float(v) * escala)) for v in z]
        rr = radios[i] if isinstance(radios, (list, tuple)) and i < len(radios) else 0
        esq = list(rr) if isinstance(rr, (list, tuple)) and len(rr) == 4 else [rr] * 4
        tope = max(0, min(w, h) // 2)
        esq = [min(tope, max(0, int(round(float(r) * escala)))) if _num(r) else 0 for r in esq]
        out.append((x, y, x + w, y + h, esq))
    return out


def esquinas(x0, y0, x1, y1, esq):
    """Lo que se le quita a una pieza en cada esquina redondeada: (el cuadro de la esquina, la elipse de su curva). En
    la región se quita «el cuadro menos la elipse». Orden: arriba-izq, arriba-der, abajo-der, abajo-izq."""
    out = []
    for k, r in enumerate(esq):
        if r <= 0:
            continue
        izq, arriba = k in (0, 3), k in (0, 1)
        cx = x0 if izq else x1 - r
        cy = y0 if arriba else y1 - r
        ex = x0 if izq else x1 - 2 * r
        ey = y0 if arriba else y1 - 2 * r
        out.append(((cx, cy, cx + r, cy + r), (ex, ey, ex + 2 * r, ey + 2 * r)))
    return out


# ── la mudanza de lado (Agarre.seMuda en la Mac) ──
def se_muda(lado_antes, lado_despues, tam_antes, tam_despues):
    """¿Al soltarlo cambia hacia dónde abre o el tamaño de la ventana? Entonces el nido cambia de lugar DENTRO de la
    ventana: se muda (una foto lo tapa mientras), para que no brinque."""
    return tuple(lado_antes) != tuple(lado_despues) or tuple(tam_antes) != tuple(tam_despues)


# ── F2 · las entregas: la ruta de verdad de cada una ──
class Entregas:
    """Lo que la página ya dio por bueno (/api/v2/entrega: solo dentro del cerebro de ese agente) llega del puente como
    {"t": "entrega", agente, ruta, actual, abs}. La cáscara se queda con la ruta de verdad (`abs`), por la ruta que pidió
    la tarjeta y por la de la página, y a la burbuja le llega la línea SIN ella (como la Mac: Entregas.filtrarLinea)."""
    TOPE = 400

    def __init__(self):
        self.conocidas = {}

    def filtrar(self, d):
        """Aprende de una línea del puente ya leída (`d`, un dict) y le quita `abs`. → True si la cambió."""
        if not isinstance(d, dict) or d.get("t") != "entrega" or "abs" not in d:
            return False
        a, r, abs_ = d.get("agente"), d.get("ruta"), d.pop("abs")
        if isinstance(a, str) and a and isinstance(r, str) and r and isinstance(abs_, str) and _absoluta(abs_):
            for k in (r, d.get("actual")):
                if isinstance(k, str) and k:
                    self.conocidas.pop((a, k), None)
                    self.conocidas[(a, k)] = abs_
            while len(self.conocidas) > self.TOPE:                   # (lo más viejo se va)
                self.conocidas.pop(next(iter(self.conocidas)))
        return True

    def ruta(self, agente, ruta):
        """La ruta de verdad de esa entrega, o None si la página todavía no la dio por buena."""
        return self.conocidas.get((agente, ruta))


def _absoluta(p):
    """¿Una ruta absoluta de Windows (C:\\… o \\\\servidor\\…)? (también se revisa en la Mac, sin ntpath de por medio)"""
    return (len(p) > 2 and p[0].isalpha() and p[1] == ":" and p[2] in "\\/") or p.startswith("\\\\")


def dropfiles(rutas):
    """Lo que va al portapapeles como CF_HDROP: DROPFILES (pFiles = 20, pt = (0, 0), fNC = 0, fWide = 1) y las rutas en
    UTF-16, cada una con su \\0 y otro \\0 al final (así lo pega el Explorador, Outlook o Teams)."""
    import struct
    return struct.pack("<IiiII", 20, 0, 0, 0, 1) + ("".join(str(r) + "\0" for r in rutas) + "\0").encode("utf-16-le")


# ── la dirección de la página ──
def url_pagina(html, host=HOST):
    """La página por su host virtual: https://companero.example/monito.html (solo ASCII, pase lo que pase en la ruta)."""
    nombre = str(html).replace("\\", "/").rsplit("/", 1)[-1]
    return "https://%s/%s" % (host, quote(nombre))


def carpeta_de(html):
    """La carpeta que se le da al host virtual (la de la página)."""
    s = str(html)
    i = max(s.rfind("\\"), s.rfind("/"))
    return s[:i] if i > 0 else s


def url_archivo(html):
    """Si el WebView2 no tuviera host virtual: file:///C:/Users/Jos%C3%A9/… (UTF-8, por partes, como lo arma Windows)."""
    s = str(html).replace("\\", "/")
    if len(s) > 1 and s[1] == ":":
        return "file:///" + s[:2] + quote(s[2:], safe="/")
    return "file://" + quote(s, safe="/")


def normalizada(u):
    """Una dirección para comparar: sin %XX, en NFC, sin mayúsculas, sin «?…» ni «#…», con «/» y sin «/» final."""
    s = str(u or "").strip()
    try:
        p = urlsplit(s)
        s = "%s://%s%s" % (p.scheme, p.netloc, p.path)
    except ValueError:
        pass
    s = unicodedata.normalize("NFC", unquote(s)).replace("\\", "/").casefold()
    return s.rstrip("/")


def misma_pagina(uri, propia):
    """¿Esa dirección (la que reporta WebView2 al navegar o al mandar un mensaje) es la página propia?"""
    return bool(uri) and normalizada(uri) == normalizada(propia)


# ── visible.json ──
def aplicar(leido, ultima):
    """¿Hay algo que aplicar de visible.json? Solo si lo leído es otra marca que la última que se vio (o que escribió la
    cáscara): lo que escribe la cáscara no se le vuelve a aplicar y lo que escribe el hub se aplica una vez. → bool o None."""
    if not leido or leido == ultima:
        return None
    return bool(leido["visible"])


# ── el pid de app.pid: ¿sigue siendo la cáscara? (Windows reusa los pid: se verifica antes de cerrar o terminar) ──
#: De 1601-01-01 (FILETIME, en centenas de nanosegundos) a 1970-01-01, en segundos.
EPOCA_FILETIME_S = 11644473600
#: La cáscara anota su pid DESPUÉS de arrancar; esto se le perdona al reloj del archivo.
HOLGURA_PID_S = 1.0


def filetime_a_epoch(ft):
    return ft / 1e7 - EPOCA_FILETIME_S


def es_python(programa):
    """¿Ese programa (su ruta o su nombre) es Python? python.exe, pythonw.exe, python3.12.exe, py.exe o pyw.exe."""
    if not isinstance(programa, str):
        return False
    n = programa.replace("\\", "/").rsplit("/", 1)[-1].lower()
    return (n.startswith("python") and n.endswith(".exe")) or n in ("py.exe", "pyw.exe")


def es_la_cascara(inicio, de_python, anotado_en):
    """¿El proceso de ese pid es la cáscara que anotó app.pid? `inicio`: su hora de inicio (FILETIME); `de_python`: si su
    programa es Python; `anotado_en`: cuándo se escribió app.pid. Arrancó ANTES de anotarse (un pid que Windows reusó es
    de un proceso que nació después) y es Python. Sin datos, no: no se arriesga."""
    if not _num(inicio) or inicio <= 0 or not _num(anotado_en) or de_python is not True:
        return False
    return filetime_a_epoch(inicio) <= anotado_en + HOLGURA_PID_S


# ── el icono junto al reloj ──
#: Los números del contador, en una rejilla de 3×5 (lo que cabe en un icono de 32).
DIGITOS = {"0": ("111", "101", "101", "101", "111"), "1": ("010", "110", "010", "010", "111"),
           "2": ("111", "001", "111", "100", "111"), "3": ("111", "001", "111", "001", "111"),
           "4": ("101", "101", "111", "001", "001"), "5": ("111", "100", "111", "001", "111"),
           "6": ("111", "100", "111", "101", "111"), "7": ("111", "001", "010", "010", "010"),
           "8": ("111", "101", "111", "101", "111"), "9": ("111", "101", "111", "001", "111"),
           "+": ("000", "010", "111", "010", "000")}
LAVANDA, OJOS, AVISO, TINTA = (0xB7, 0xA6, 0xFF), (0x15, 0x15, 0x18), (0xF0, 0xBC, 0x61), (0x1B, 0x15, 0x30)


def _mezcla(px, i, rgb, a):
    """Encima de lo que había, con su alfa (BGRA, premultiplicado)."""
    b0, g0, r0, a0 = px[i], px[i + 1], px[i + 2], px[i + 3]
    px[i] = int(rgb[2] * a + b0 * (1 - a))
    px[i + 1] = int(rgb[1] * a + g0 * (1 - a))
    px[i + 2] = int(rgb[0] * a + r0 * (1 - a))
    px[i + 3] = int(255 * a + a0 * (1 - a))


def icono(lado=32, texto=""):
    """Los píxeles del icono (BGRA premultiplicado, filas de arriba abajo): el monito lavanda con ojos y, con `texto`
    (lo de fichas_win.insignia), su marca abajo a la derecha: un punto ámbar o el número en un globito ámbar."""
    px = bytearray(lado * lado * 4)
    c, r = (lado - 1) / 2.0, lado / 2.0 - 1
    for y in range(lado):
        for x in range(lado):
            a = max(0.0, min(1.0, r - ((x - c) ** 2 + (y - c) ** 2) ** 0.5 + 0.5))
            if a <= 0:
                continue
            ojo = abs(y - lado * 0.45) < lado * 0.13 and (abs(x - lado * 0.36) < lado * 0.06 or abs(x - lado * 0.64) < lado * 0.06)
            _mezcla(px, (y * lado + x) * 4, OJOS if ojo else LAVANDA, a)
    if not texto:
        return bytes(px)
    numero = texto not in ("•", "●")
    rb = lado * (0.30 if numero else 0.20)                 # el globito: más grande si lleva número
    cx, cy = lado - 1 - rb, lado - 1 - rb
    for y in range(lado):
        for x in range(lado):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            borde = max(0.0, min(1.0, rb + 1.5 - d + 0.5))  # un filo oscuro alrededor, para que se lea sobre el monito
            if borde > 0:
                _mezcla(px, (y * lado + x) * 4, TINTA, borde)
            a = max(0.0, min(1.0, rb - d + 0.5))
            if a > 0:
                _mezcla(px, (y * lado + x) * 4, AVISO, a)
    if numero:
        celdas = [DIGITOS[ch] for ch in texto if ch in DIGITOS][:2]
        esc = max(1, int(lado // 16))                      # 2 a 32 px: cada celda de la rejilla, 2×2
        ancho = len(celdas) * 3 * esc + (len(celdas) - 1) * esc
        x0, y0 = int(round(cx - ancho / 2.0 + 0.5)), int(round(cy - 5 * esc / 2.0 + 0.5))
        for k, d in enumerate(celdas):
            for fy, fila in enumerate(d):
                for fx, on in enumerate(fila):
                    if on != "1":
                        continue
                    for dy in range(esc):
                        for dx in range(esc):
                            x, y = x0 + k * 4 * esc + fx * esc + dx, y0 + fy * esc + dy
                            if 0 <= x < lado and 0 <= y < lado:
                                _mezcla(px, (y * lado + x) * 4, TINTA, 1.0)
    return bytes(px)


def color_en(px, lado, x, y):
    """(r, g, b, a) de un píxel del icono (para las pruebas)."""
    i = (y * lado + x) * 4
    return px[i + 2], px[i + 1], px[i], px[i + 3]
