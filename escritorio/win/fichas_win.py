#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/fichas_win — las fichas de Workspace Compañero en Windows (pura lógica, sin Windows).

Lo mismo que la app de la Mac (escritorio/mac/…/LogicaBandeja.swift: TextoFicha, Bandeja, RiesgoFicha, ArmadoFicha,
VerDato, PuntoBarra; LogicaGrande.swift: ClicFicha) pasado a Python, para la cáscara de Windows
(escritorio/win/companero_win.py). La página las PINTA junto al nido (escritorio/web/src/29_windows.js, con el espejo
28_fichas.js); quien las arma y quien decide qué hace cada botón es la cáscara, con esta lógica:

  · una ficha por pedido, armada con DATOS: de un permiso de su motor (escritorio/fichas_motor.py → {"t": "fichas"})
    solo se leen `id`, `clase`, `dato`, `resto`, `opciones`, `nota` y `pedido`; el título sale del catálogo por clase
    («Luna quiere correr un comando»), nunca de una frase del agente. El dato va ENTERO hasta TOPE_DATO (20 000) y, si
    traía más, «… recortado: N caracteres más»;
  · el tono (lavanda · ámbar · coral · menta) y el medidor R2 (Solo mira · Cambia algo · Delicado · Terminó);
  · UNA ficha abierta a la vez; si hay varias, sus cabecitas (de más de 4, 3 y «+N») y al contestar una se abre sola
    la que sigue («2 de 5»); ~20 s sin tocarla se dobla en su cabecita; las del mismo tipo y bajo riesgo se juntan;
  · el armado: lo que aprueba algo cuenta a los 0.6 s de verse, y solo con el clic de una persona sobre ESE botón
    (ClicFicha: el clic de verdad lo ve la cáscara, por Raw Input; la página solo dice qué botón);
  · lo que cada botón le pide al puente: {"op": "permiso", …} o {"op": "permiso_despues", …} (como la Mac).

Corre igual en la Mac (sus pruebas: tests/test_escritorio_win_fichas.py). Stdlib."""
import os
import sys
import time
import unicodedata

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
try:
    from control.base import TOPE_DATO  # noqa: E402  (el MISMO tope del puente y de la app de la Mac)
except ImportError:                      # pragma: no cover
    TOPE_DATO = 20000

#: Las clases que se conocen (su catálogo de frases). Lo que no, «otra».
CLASES = ("comando", "crear", "cambiar", "borrar", "leer", "buscar", "pagina", "internet", "otra")
#: Lo que solo lee o busca: se junta cuando hay varias («Atlas quiere leer 4 páginas»).
BAJO_RIESGO = ("leer", "buscar", "pagina", "internet")
OPCIONES = ("permitir", "permitir_turno", "negar")
#: El armado (28-nov, igual para todas): lo que aprueba se activa a los 0.6 s de verse.
ARMA_MS = 600
#: Sin tocarla este rato, se dobla en su cabecita.
PLEGAR_A = 20.0
#: Hasta cuántas cabecitas se ven todas; de más, 3 y «+N».
CABEZAS = 4
#: «Abrí YouTube · [Cerrar]» se va sola; «Ya pasó · [Pedírselo otra vez]» a los 15 min.
HECHA_SE_VA = 12.0
CADUCADA_SE_VA = 900.0
PIE_MOTOR = "de su motor"
COLOR = "#8b5cf6"

FRASES = {"comando": "correr un comando", "crear": "crear un archivo", "cambiar": "cambiar un archivo",
          "borrar": "borrar un archivo", "leer": "leer un archivo", "buscar": "buscar en sus archivos",
          "pagina": "leer una página de internet", "internet": "buscar en internet",
          "otra": "usar una de sus herramientas"}
#: R2 · [palabra, barritas, color] (los de RiesgoFicha y de 28_fichas.js).
RIESGO = {"mira": ("Solo mira", 1, "#9db4ff"), "cambia": ("Cambia algo", 2, "#ffcf7a"),
          "delicado": ("Delicado", 3, "#ff8f86"), "termino": ("Terminó", 0, "#9fe3b0")}
VER = {"comando": "Ver comando", "ruta": "Ver archivo", "url": "Ver página"}
URGENCIA = {"esperando": 0, "despues": 1, "caducada": 2, "hecha": 3}


def limpio(s, tope=80):
    """Texto.limpio de la Mac: sin caracteres de control, los espacios juntos, hasta `tope` (con «…»). → str o None."""
    if not isinstance(s, str):
        return None
    # (Cc y Cf, como CharacterSet.controlCharacters: también los que voltean el texto, U+202E y compañía)
    sin = "".join(" " if unicodedata.category(c) in ("Cc", "Cf") else c for c in s)
    junto = " ".join(sin.split())
    if not junto:
        return None
    if len(junto) <= tope:
        return junto
    return junto[:max(1, tope - 1)] + "…"


def varias(clase, n):
    return {"leer": "leer %d archivos", "buscar": "hacer %d búsquedas en sus archivos",
            "pagina": "leer %d páginas de internet", "internet": "hacer %d búsquedas en internet"}.get(clase, "hacer %d cosas") % n


def tono(clase, despues):
    """Lo que solo lee: lavanda si ya nadie espera y ámbar si espera; crear y cambiar, ámbar; lo demás, coral."""
    if clase in BAJO_RIESGO:
        return "lavanda" if despues else "ambar"
    if clase in ("crear", "cambiar"):
        return "ambar"
    return "coral"


def tipo_de_dato(clase):
    if clase == "pagina":
        return "url"
    if clase == "comando":
        return "comando"
    if clase in ("crear", "cambiar", "borrar", "leer"):
        return "ruta"
    return "texto"


def ver_dato(tipo):
    """El enlace que abre su dato (escondido de fábrica): «Ver comando», «Ver archivo», «Ver página» o «Ver detalle»."""
    return VER.get(tipo, "Ver detalle")


def recortado(n):
    return "… recortado: %d %s más" % (n, "carácter" if n == 1 else "caracteres")


def nombre_limpio(n, aid):
    return limpio(n, 40) or limpio(aid, 40) or "Tu agente"


def host(url):
    """El sitio de una dirección (para resaltarlo en su dato)."""
    from urllib.parse import urlsplit
    try:
        h = urlsplit(str(url or "").strip()).hostname or ""
    except ValueError:
        return None
    return (h[4:] if h.startswith("www.") else h) or None


def armada(ms, arma_ms=ARMA_MS):
    return ms >= arma_ms


# ── un permiso de su motor, como lo da el puente ──
def permiso_de(o):
    """Un renglón del evento → {id, clase, dato, opciones, resto, nota, pedido}, o None. Solo esos campos: una frase
    que venga de más («texto», «titulo»…) no se usa."""
    if not isinstance(o, dict):
        return None
    pid = limpio(o.get("id") if isinstance(o.get("id"), str) else None, 200)
    if not pid:
        return None
    c = o.get("clase") if isinstance(o.get("clase"), str) else "otra"
    dato = limpio(o.get("dato") if isinstance(o.get("dato"), str) else None, 10 ** 9) or ""
    try:
        resto = max(0, int(o.get("resto") or 0))
    except (TypeError, ValueError):
        resto = 0
    ops = [x for x in (o.get("opciones") or []) if isinstance(x, str) and x in OPCIONES] \
        if isinstance(o.get("opciones"), list) else []
    try:
        pedido = float(o.get("pedido") or 0)
    except (TypeError, ValueError):
        pedido = 0.0
    return {"id": pid, "clase": c if c in CLASES else "otra", "dato": dato[:TOPE_DATO],
            "resto": resto + max(0, len(dato) - TOPE_DATO), "opciones": ops or ["permitir", "negar"],
            "nota": limpio(o.get("nota") if isinstance(o.get("nota"), str) else None, 240) or "",
            "pedido": pedido if pedido > 0 else None}


def evento(o):
    """El evento «fichas» de un agente → (agente, motor, esperan, despues, interrumpidos), o None."""
    if not isinstance(o, dict) or o.get("t") != "fichas":
        return None
    a = limpio(o.get("agente") if isinstance(o.get("agente"), str) else None, 80)
    if not a:
        return None

    def lista(k):
        v = o.get(k) if isinstance(o.get(k), list) else []
        return [p for p in (permiso_de(x) for x in v[:40]) if p]
    try:
        cortados = max(0, min(99, int(o.get("interrumpidos") or 0)))
    except (TypeError, ValueError):
        cortados = 0
    return a, limpio(o.get("motor") if isinstance(o.get("motor"), str) else None, 40) or "", lista("esperan"), \
        lista("despues"), cortados


# ── la ficha ──
class Ficha:
    """Una ficha (FichaBandeja de la Mac). `llego`: segundos (time.time)."""
    CAMPOS = ("id", "origen", "tono", "estado", "agente", "nombre", "color", "titulo", "detalle", "detalle_tipo",
              "sitio", "principal", "segundo", "tercero", "con_no", "no_titulo", "casilla", "pie", "arma_ms", "llego",
              "clase", "de_motor", "partes", "resaltar")

    def __init__(self, id, origen, tono, agente, nombre, titulo, principal, llego, estado="esperando", color=COLOR):
        self.id, self.origen, self.tono, self.estado = id, origen, tono, estado
        self.agente, self.nombre, self.color, self.titulo = agente, nombre, color, titulo
        self.detalle, self.detalle_tipo, self.sitio = "", "texto", None
        self.principal, self.segundo, self.tercero = principal, None, None     # (id, título)
        self.con_no, self.no_titulo, self.casilla, self.pie = True, "No", None, ""
        self.arma_ms, self.llego, self.clase, self.de_motor = ARMA_MS, float(llego), "", []
        self.partes = []                     # F2 · [(etiqueta, valor)]: lo que va a pasar, por partes (la propuesta)
        self.resaltar = False                # F2 · «Encargar» sin su casilla marcada: la casilla se resalta

    def clave(self):
        return tuple(tuple(getattr(self, k)) if k in ("de_motor", "partes") else getattr(self, k) for k in self.CAMPOS)

    def __eq__(self, otra):
        return isinstance(otra, Ficha) and self.clave() == otra.clave()

    def __ne__(self, otra):
        return not self == otra

    def copia(self, **cambios):
        x = Ficha.__new__(Ficha)
        x.__dict__.update(self.__dict__)
        x.de_motor, x.partes = list(self.de_motor), list(self.partes)
        x.__dict__.update(cambios)
        return x

    @property
    def riesgo(self):
        """R2: sale de su tono y, en un permiso de su motor, de su clase (lo que solo lee es «Solo mira»)."""
        if self.estado == "hecha" or self.tono == "menta":
            return "termino"
        if self.tono == "coral":
            return "delicado"
        if self.origen == "motor" and self.clase in BAJO_RIESGO:
            return "mira"
        return "cambia" if self.tono == "ambar" else "mira"

    @property
    def ver_dato(self):
        return ver_dato(self.detalle_tipo)

    def json(self):
        """Lo que la página necesita para pintarla (las llaves de FichaBandeja.json de la Mac): solo datos."""
        d = {"id": self.id, "origen": self.origen, "tono": self.tono, "estado": self.estado, "riesgo": self.riesgo,
             "agente": self.agente, "nombre": self.nombre, "color": self.color, "titulo": self.titulo,
             "detalle": self.detalle, "detalle_tipo": self.detalle_tipo, "boton": self.principal[1],
             "boton_id": self.principal[0], "con_no": self.con_no, "no": self.no_titulo, "pie": self.pie,
             "llego_s": self.llego, "arma_ms": self.arma_ms}
        if self.sitio:
            d["sitio"] = self.sitio
        if self.segundo:
            d["segundo"], d["segundo_id"] = self.segundo[1], self.segundo[0]
        if self.tercero:
            d["tercero"], d["tercero_id"] = self.tercero[1], self.tercero[0]
        if self.casilla:
            d["casilla"] = self.casilla
            if self.resaltar:
                d["resaltar"] = True
        if self.partes:
            d["partes"] = [{"e": e, "v": v} for e, v in self.partes]
        return d


def de_motor(p, agente, nombre, color, motor, despues, ahora):
    """La ficha de un permiso de su motor (espera) o de uno que quedó para después (TextoFicha.deMotor)."""
    n = nombre_limpio(nombre, agente)
    f = Ficha(("md:" if despues else "m:") + agente + ":" + p["id"], "motor", tono(p["clase"], despues), agente, n,
              "%s %s %s" % (n, "quería" if despues else "quiere", FRASES.get(p["clase"], FRASES["otra"])),
              ("despues" if despues else "permitir", "Sí"), p.get("pedido") or ahora,
              estado="despues" if despues else "esperando", color=color)
    f.detalle = ((p["dato"] + "\n") if p["dato"] else "") + recortado(p["resto"]) if p["resto"] > 0 else p["dato"]
    f.detalle_tipo = tipo_de_dato(p["clase"])
    if f.detalle_tipo == "url":
        f.sitio = host(p["dato"])
    f.clase = p["clase"]
    f.de_motor = [p["id"]]
    f.pie = PIE_MOTOR + ((" · " + motor) if motor else "") + (" · un solo uso" if despues else "")
    if not despues and "permitir_turno" in p["opciones"]:
        f.segundo = ("permitir_turno", "Sí, y lo demás de esa carpeta")
        if p["nota"]:
            f.pie += " · " + p["nota"]
    return f


def grupo(fs, clave):
    """Varias del mismo tipo y bajo riesgo, juntas: «Atlas quiere leer 4 páginas · [Sí] [Ver una por una]»."""
    p, n = fs[0], len(fs)
    despues = p.estado == "despues"
    g = Ficha("g:" + clave, "motor", p.tono, p.agente, p.nombre,
              "%s %s %s" % (p.nombre, "quería" if despues else "quiere", varias(p.clase, n)), ("todas", "Sí"),
              min(f.llego for f in fs), estado=p.estado, color=p.color)
    g.segundo = ("sueltas", "Ver una por una")
    g.con_no = False
    g.detalle = "\n".join(f.detalle for f in fs if f.detalle)
    g.detalle_tipo = "lista"
    g.clase = p.clase
    g.de_motor = [x for f in fs for x in f.de_motor]
    g.pie = p.pie
    return g


def interrumpida(n, agente, nombre, color, ahora):
    """Lo que cortó un reinicio de la página (E9): no fue un «no» tuyo; se le puede pedir otra vez."""
    q = nombre_limpio(nombre, agente)
    b = Ficha("mi:" + agente, "motor", "lavanda", agente, q,
              ("Workspace se reinició y un permiso de %s quedó sin contestar" % q) if n == 1
              else ("Workspace se reinició y %d permisos de %s quedaron sin contestar" % (n, q)),
              ("otra_vez", "Pedírselo otra vez"), ahora, estado="caducada", color=color)
    b.pie = "no fue un «no» tuyo"
    return b


def pregunta(agente, nombre, color, ahora):
    """«Atlas te pregunta · [Contestar]»: la pregunta misma (texto del agente) NO va en la ficha; se contesta en su chat."""
    q = nombre_limpio(nombre, agente)
    b = Ficha("q:" + agente, "aviso", "lavanda", agente, q, "%s te pregunta" % q, ("contestar", "Contestar"), ahora,
              color=color)
    b.no_titulo = "Luego"
    b.pie = "su pregunta está en su chat: «Contestar» lo abre"
    b.arma_ms = 0
    return b


def id_propuesta(pid):
    """El id de la ficha de una propuesta de encargo (TextoFicha.idPropuesta)."""
    return "enc:" + pid


def propuesta(pid, agente, nombre, color, datos, ahora):
    """F2 · la propuesta de encargo con el chat cerrado: SU ficha junto al nido, con «Encargar», «Ahora no» y «Verla en
    el chat» (TextoFicha.propuesta). La arma la cáscara con lo suyo (escritorio/win/encargo_win.Encargos.ficha): lo que
    TÚ pediste, el archivo, la plantilla y lo que puede; el título que puso el agente NO va. `casilla`: con un motor que
    Workspace no acota, encargarlo pide marcar «igual que en su página». F3 · `cambio` (nombre, v): la propuso el agente
    como un cambio a algo que ya te entregó; `vencida`: su herramienta ya no espera (la ficha lo dice y se queda)."""
    q = nombre_limpio(nombre, agente)
    lo = str(datos.get("pedido") or "").strip()[:1000]
    c = datos.get("cambio") if isinstance(datos.get("cambio"), (list, tuple)) and len(datos.get("cambio")) == 2 else None
    if c:
        titulo, principal = "%s propone: cambiar «%s» → v%s" % (q, c[0], c[1]), ("encargar", "Hacer la v%s" % c[1])
    else:
        titulo, principal = "%s propone encargarlo en segundo plano" % q, ("encargar", "Encargar")
    b = Ficha(id_propuesta(pid), "aviso", "ambar", agente, q, titulo, principal, ahora, color=color)
    b.detalle = lo
    b.partes = [("Pediste", lo)]
    if c:
        b.partes.append(("Cambia", "%s (queda junto a la anterior)" % c[0]))
    for e, k in (("Lleva", "archivo"), ("Usa", "plantilla")):
        if datos.get(k):
            b.partes.append((e, str(datos[k])))
    b.partes.append(("Puede", str(datos.get("puede") or "")))
    b.segundo = ("chat", "Verla en el chat")
    b.no_titulo = "Ahora no"
    b.casilla = datos.get("casilla") or None
    b.pie = ("Ya no te espera: si lo encargas, lo hace en segundo plano y te aviso al terminar" if datos.get("vencida")
             else "Encargo · lo hace su conversación de trabajo y te aviso al terminar")
    return b


def otra_vez(f):
    """Lo que se le manda al agente con «Pedírselo otra vez»."""
    return ("Ya volví. Lo que quedó sin contestar por el reinicio: si todavía hace falta, vuelve a pedírmelo."
            if f.id.startswith("mi:") else
            "Ya volví. Lo que pediste antes ya pasó: si todavía hace falta, vuelve a pedírmelo.")


# ── la bandeja ──
def clave_grupo(f):
    if f.origen != "motor" or f.clase not in BAJO_RIESGO or f.estado not in ("esperando", "despues"):
        return None
    return f.agente + "|" + f.clase + "|" + f.estado


class Bandeja:
    """Qué fichas hay, cuál está abierta, si está doblada y qué cabecitas se ven (Bandeja de la Mac, tal cual)."""

    def __init__(self):
        self.fichas = []
        self.plegada = True
        self.tocada = float("-inf")
        self.sueltos = set()
        self.abierta = None
        self.respondidas = 0
        self.antes = []
        self.dobladas = set()
        self.caduco = {}

    def ficha(self, fid):
        return next((f for f in self.fichas if f.id == fid), None)

    @property
    def cuenta(self):
        return sum(1 for f in self.fichas if f.estado != "hecha")

    @property
    def punto(self):
        return self.plegada and self.cuenta > 0

    @property
    def vacia(self):
        return not self.fichas

    def poner(self, f, ahora, desplegar=True):
        """Llega (o cambia) una ficha. → 'nueva' | 'cambio' | 'igual'."""
        if f.estado == "caducada":
            self.caduco.setdefault(f.id, ahora)
        else:
            self.caduco.pop(f.id, None)
        for i, x in enumerate(self.fichas):
            if x.id == f.id:
                if x == f:
                    return "igual"
                y = f.copia(llego=x.llego)
                if x == y:
                    return "igual"
                self.fichas[i] = y
                self._acomodar()
                return "cambio"
        self.fichas.append(f)
        if not desplegar:
            self.dobladas.add(f.id)
            self._acomodar()
            return "nueva"
        self.dobladas.discard(f.id)
        if self.plegada or self.abierta is None:
            self.abierta = self.id_en_vista(f.id)
        self.plegada = False
        self.tocada = ahora
        self._acomodar()
        return "nueva"

    def quitar(self, fid):
        for i, x in enumerate(self.fichas):
            if x.id == fid:
                del self.fichas[i]
                self.caduco.pop(fid, None)
                self.dobladas.discard(fid)
                self._acomodar()
                return x
        return None

    def poner_de_motor(self, agente, nuevas, ahora):
        """Los permisos de su motor de UN agente, como están ahora (la foto manda). → cuántas nuevas."""
        ids = {f.id for f in nuevas}
        self.fichas = [f for f in self.fichas if not (f.origen == "motor" and f.agente == agente and f.id not in ids)]
        self._acomodar()
        return sum(1 for f in nuevas if self.poner(f, ahora) == "nueva")

    def tocar(self, ahora):
        self.tocada = ahora

    def desplegar(self, ahora):
        if not self.fichas:
            return False
        self.dobladas = set()
        self.plegada = False
        self.tocada = ahora
        self._acomodar()
        return True

    def abrir(self, vid, ahora):
        if not any(f.id == vid for f in self.vista()):
            return False
        for m in self.miembros(vid):
            self.dobladas.discard(m.id)
        self.abierta = vid
        self.plegada = False
        self.tocada = ahora
        return True

    def plegar(self):
        self.plegada = True
        self.respondidas = 0
        self.dobladas = {f.id for f in self.fichas}

    def doblada(self, vid):
        ms = self.miembros(vid)
        return bool(ms) and all(m.id in self.dobladas for m in ms)

    def soltar(self, clave):
        primera = next((f.id for f in self.fichas if clave_grupo(f) == clave), None)
        self.sueltos.add(clave)
        if self.abierta == "g:" + clave:
            self.abierta = primera
        self._acomodar()

    def tic(self, ahora):
        """Lo hecho se va solo y, sin tocarla PLEGAR_A s, se dobla. → True si algo cambió."""
        cambio = False
        n0 = len(self.fichas)
        self.fichas = [f for f in self.fichas if not (f.estado == "hecha" and ahora - f.llego >= HECHA_SE_VA)]
        self.fichas = [f for f in self.fichas
                       if not (f.estado == "caducada" and ahora - self.caduco.get(f.id, f.llego) >= CADUCADA_SE_VA)]
        if len(self.fichas) != n0:
            cambio = True
            self.caduco = {k: v for k, v in self.caduco.items() if any(f.id == k for f in self.fichas)}
            self._acomodar()
        if not self.fichas:
            if not self.plegada:
                self.plegada = True
                cambio = True
            return cambio
        if not self.plegada and ahora - self.tocada >= PLEGAR_A:
            self.plegar()
            cambio = True
        return cambio

    def id_en_vista(self, fid):
        f = self.ficha(fid)
        k = clave_grupo(f) if f else None
        if not k or k in self.sueltos or sum(1 for x in self.fichas if clave_grupo(x) == k) < 2:
            return fid
        return "g:" + k

    def vista(self):
        """Todas, como se ven: las del mismo tipo y bajo riesgo juntas, en fila por lo que te necesita ahora."""
        grupos = {}
        for f in self.fichas:
            k = clave_grupo(f)
            if k and k not in self.sueltos:
                grupos.setdefault(k, []).append(f)
        out, hechos = [], set()
        for f in self.fichas:
            k = clave_grupo(f)
            if k and len(grupos.get(k) or []) >= 2:
                if k not in hechos:
                    hechos.add(k)
                    out.append(grupo(grupos[k], k))
            else:
                out.append(f)

        def orden(par):
            i, f = par
            u = URGENCIA.get(f.estado, 3)
            return (u, f.llego if u == 0 else 0, i)
        return [f for _i, f in sorted(enumerate(out), key=orden)]

    @property
    def la_abierta(self):
        if self.plegada or self.abierta is None:
            return None
        return next((f for f in self.vista() if f.id == self.abierta), None)

    def cola(self):
        """Las cabecitas (la primera junto al nido) y cuántas más no caben («+N»)."""
        v = self.vista()
        if len(v) <= 1:
            return (v if self.plegada else []), 0
        if len(v) <= CABEZAS:
            return v, 0
        c = v[:3]
        if self.abierta and not any(x.id == self.abierta for x in c):
            x = next((f for f in v if f.id == self.abierta), None)
            if x:
                c[2] = x
        return c, len(v) - 3

    def primera_oculta(self):
        c = {f.id for f in self.cola()[0]}
        return next((f.id for f in self.vista() if f.id not in c), None)

    def posicion(self):
        """«2 de 5»: la abierta es la n-ésima de esta tanda. None si es una sola."""
        quedan = len(self.vista())
        total = self.respondidas + quedan
        if total <= 1 or quedan <= 0:
            return None
        return self.respondidas + 1, total

    def _acomodar(self):
        v = [f.id for f in self.vista()]
        try:
            ids = {f.id for f in self.fichas}
            self.dobladas = {d for d in self.dobladas if d in ids}
            if not v:
                self.abierta, self.respondidas = None, 0
                return
            if self.abierta in v and (self.plegada or not self.doblada(self.abierta)):
                return
            if self.abierta is not None and len(v) < len(self.antes):
                self.respondidas += 1
            sigue = next((x for x in v if not self.doblada(x)), None)
            if sigue:
                self.abierta = sigue
                return
            self.abierta = v[0]
            if not self.plegada:
                self.plegada, self.respondidas = True, 0
        finally:
            self.antes = v

    def miembros(self, vid):
        if vid and vid.startswith("g:"):
            k = vid[2:]
            return [f for f in self.fichas if clave_grupo(f) == k]
        f = self.ficha(vid)
        return [f] if f else []


# ── el contador del icono junto al reloj (PuntoBarra) ──
def cuantas(fichas, plegada, escondida, toques):
    """Lo que te espera y NO está a la vista: las fichas si están dobladas o el Compañero escondido, y los toques."""
    return (max(0, fichas) if (plegada or escondida) else 0) + max(0, toques)


def insignia(n):
    """Lo que se pinta en el icono: '' (nada), '•' (un punto) o el número («9+» de 10 en adelante)."""
    return "" if n <= 0 else "•" if n == 1 else ("9+" if n > 9 else str(n))


def ayuda(n, atajo="Ctrl+Alt+Espacio"):
    if n <= 0:
        return "Workspace Compañero · " + atajo
    if n == 1:
        return "Workspace Compañero · tienes algo esperándote (un clic en el monito lo enseña)"
    return "Workspace Compañero · tienes %d cosas esperándote (un clic en el monito las enseña)" % n


# ── el clic de una persona (ClicFicha) ──
VIGENCIA = 0.6
ANCHO_MAX, ALTO_MAX, HOLGURA = 420.0, 64.0, 2.0


def marco(r):
    """El marco del botón que manda la página ([x, y, ancho, alto], de getBoundingClientRect), o None si viene mal."""
    if not isinstance(r, list) or len(r) != 4:
        return None
    try:
        n = [float(v) for v in r if not isinstance(v, bool)]
    except (TypeError, ValueError):
        return None
    if len(n) != 4 or any(v != v or v in (float("inf"), float("-inf")) for v in n):
        return None
    return tuple(n)


def vale(clic, boton, ahora):
    """¿`clic` ({"t": cuándo, "x", "y"} en coordenadas de la página) fue de una persona, hace un instante, sobre ese botón?"""
    if not clic or not boton:
        return False
    x, y, w, h = boton
    if w <= 0 or h <= 0 or w > ANCHO_MAX or h > ALTO_MAX:
        return False
    hace = ahora - clic["t"]
    if hace < 0 or hace >= VIGENCIA:
        return False
    return x - HOLGURA <= clic["x"] <= x + w + HOLGURA and y - HOLGURA <= clic["y"] <= y + h + HOLGURA


class Clics:
    """El último clic de una persona en la ventana del Compañero (la cáscara lo anota por Raw Input). Se gasta al usarse."""

    def __init__(self):
        self.ultimo = None

    def anotar(self, x, y, ahora):
        self.ultimo = {"t": ahora, "x": float(x), "y": float(y)}

    def gastar(self, r, ahora):
        if not vale(self.ultimo, marco(r), ahora):
            return False
        self.ultimo = None
        return True


# ── la cáscara y sus fichas: lo que pasa con cada cosa (sin Windows) ──
class FichasWin:
    """Lo que la cáscara hace con las fichas (Bandeja.swift de la Mac, sin AppKit). Cada método devuelve lo que hay que
    mandar al puente (una lista de ops) y deja `cambio` en True si hay que volver a pintarlas."""

    def __init__(self, reloj=time.time, atajo="Ctrl+Alt+Espacio"):
        self.reloj = reloj
        self.atajo = atajo
        self.bandeja = Bandeja()
        self.agentes = {}
        self.toques = 0
        self.escondida = False
        self.visto = {}               # id en vista de la abierta → desde cuándo se ve (el armado)
        self.rechazos = []            # para la evidencia: (id, botón, por qué)
        self.llegaron = 0             # cuántas nuevas (la página brinca)

    # quién es quién (lo dice el puente con {"t": "agentes"})
    def agentes_llegaron(self, lista):
        out = {}
        for a in lista or []:
            if isinstance(a, dict) and isinstance(a.get("id"), str) and a["id"]:
                c = a.get("c") if isinstance(a.get("c"), str) and len(a.get("c")) == 7 and a["c"].startswith("#") else COLOR
                out.setdefault(a["id"], {"nombre": str(a.get("n") or a["id"]), "color": c,
                                         "forma": str(a.get("f") or "bolita")})
        self.agentes = out

    def nombre(self, a):
        return (self.agentes.get(a) or {}).get("nombre") or a

    def color(self, a):
        return (self.agentes.get(a) or {}).get("color") or COLOR

    def forma(self, a):
        return (self.agentes.get(a) or {}).get("forma") or "bolita"

    # lo que llega
    def de_motor(self, o):
        e = evento(o)
        if not e:
            return False
        ahora = self.reloj()
        a, motor, esperan, despues, cortados = e
        n, c = self.nombre(a), self.color(a)
        fs = [de_motor(p, a, n, c, motor, False, ahora) for p in esperan]
        fs += [de_motor(p, a, n, c, motor, True, ahora) for p in despues]
        if cortados > 0:
            fs.append(interrumpida(cortados, a, n, c, ahora))
        self.llegaron += self.bandeja.poner_de_motor(a, fs, ahora)
        return True

    def pregunta(self, a, hay, ya=False):
        """La pide la página (op «pide», que «pregunta»): solo con el chat de ese agente cerrado, una vez."""
        fid = "q:" + a
        if not hay:
            return self.bandeja.quitar(fid) is not None
        if self.bandeja.ficha(fid):
            return False
        r = self.bandeja.poner(pregunta(a, self.nombre(a), self.color(a), self.reloj()), self.reloj(), desplegar=not ya)
        if r == "nueva" and not ya:
            self.llegaron += 1
        return True

    def propuesta(self, pid, hay, ya=False, datos=None):
        """F2 · la propone la página (op «pide», que «propuesta»): con el chat de ese agente cerrado, su ficha, UNA vez;
        `datos` (encargo_win.Encargos.ficha) es lo que la arma: sin propuesta viva no hay ficha. `ya`: la viste en el
        chat que cerraste (llega doblada). → True si algo cambió."""
        if not isinstance(pid, str) or not pid:
            return False
        fid = id_propuesta(pid)
        if not hay or not datos:
            return self.bandeja.quitar(fid) is not None
        if self.bandeja.ficha(fid):
            return False
        a = datos["agente"]
        r = self.bandeja.poner(propuesta(pid, a, self.nombre(a), self.color(a), datos, self.reloj()), self.reloj(),
                               desplegar=not ya)
        if r == "nueva" and not ya:
            self.llegaron += 1
        return True

    def cambiar_propuesta(self, pid, datos):
        """Greptile 1.3 · su propuesta cambió (el pedido que corregiste en su tarjeta): su ficha, si ya está, se repinta
        con `datos` y vuelve a armarse (cambió lo que se aprueba). Sin ficha, no se crea una. → True si cambió."""
        fid = id_propuesta(pid) if isinstance(pid, str) and pid else ""
        f = self.bandeja.ficha(fid) if fid else None
        if not f or not datos:
            return False
        a = datos["agente"]
        nueva = propuesta(pid, a, self.nombre(a), self.color(a), datos, f.llego)
        if self.bandeja.poner(nueva.copia(resaltar=f.resaltar), self.reloj(), desplegar=False) != "cambio":
            return False
        self.visto.pop(fid, None)
        return True

    # lo que haces
    def boton(self, vid, b, casilla=False):
        """Un botón de una ficha (o de su grupo), ya revisado. → (ops al puente, lo que hace la cáscara: None |
        ('contestar', agente) | ('encargo', id, 'encargar'|'chat'|'no', casilla) | ('resaltar', id))."""
        self.bandeja.tocar(self.reloj())
        ms = self.bandeja.miembros(vid)
        if not ms:
            return [], None
        p = ms[0]
        if p.id.startswith("enc:"):
            pid = p.id[4:]
            if b == "encargar" and p.casilla and not casilla:     # sin su casilla marcada no se encarga: se resalta
                self.bandeja.poner(p.copia(resaltar=True), self.reloj())
                return [], ("resaltar", pid)
            self.bandeja.quitar(p.id)
            return [], ("encargo", pid, b if b in ("encargar", "chat") else "no", bool(casilla))
        if p.id.startswith("q:"):
            self.bandeja.quitar(p.id)
            return [], (("contestar", p.agente) if b == "contestar" else None)
        if b == "sueltas":
            k = clave_grupo(p)
            if k:
                self.bandeja.soltar(k)
            return [], None
        if p.id.startswith("mi:"):
            ops = [{"op": "mandar", "agente": p.agente, "texto": otra_vez(p), "sin_contexto": True}] if b == "otra_vez" else []
            self.bandeja.quitar(p.id)
            return ops, None
        ids = [x for m in ms for x in m.de_motor]
        if p.estado == "despues":
            if b not in ("no", "despues", "todas"):
                return [], None
            ops = [{"op": "permiso_despues", "agente": p.agente, "ids": ids,
                    "decision": "negar" if b == "no" else "permitir"}]
        else:
            d = {"permitir": "permitir", "todas": "permitir", "permitir_turno": "permitir_turno", "no": "negar"}.get(b)
            if not d:
                return [], None
            ops = [{"op": "permiso", "agente": p.agente, "id": pid, "decision": d} for pid in ids]
        for m in ms:
            self.bandeja.quitar(m.id)
        return ops, None

    def tocar(self, d, persona):
        """{"op": "ficha_tocar", "id", "boton"} de la página. Lo que aprueba algo solo vale con un clic de una persona
        (`persona`, ya revisado por la cáscara) y con la ficha armada (0.6 s a la vista). → (ops, efecto)."""
        vid, b = d.get("id"), d.get("boton")
        if not isinstance(vid, str) or not isinstance(b, str):
            return [], None
        ahora = self.reloj()
        f = next((x for x in self.bandeja.vista() if x.id == vid), None) or self.bandeja.ficha(vid)
        if not f:
            return [], None
        inocuo = b in ("no", "cerrar", "sueltas")
        if not inocuo:
            desde = self.visto.get(vid)
            lista = desde is not None and armada((ahora - desde) * 1000, f.arma_ms) and self.bandeja.la_abierta is not None \
                and self.bandeja.la_abierta.id == vid
            if not persona or not lista:
                self.rechazos.append((vid, b, "sin clic de una persona" if not persona else "sin armar"))
                self.rechazos = self.rechazos[-20:]
                self.bandeja.abrir(vid, ahora)
                self.bandeja.desplegar(ahora)
                return [], None
        validos = ["no", f.principal[0]] + [x[0] for x in (f.segundo, f.tercero) if x]
        if b not in validos:
            return [], None
        return self.boton(vid, b, casilla=d.get("casilla") is True)

    def tocar_desde_ventana(self, d, persona):
        """F2 · un botón de una ficha en «Te esperan» de la ventana grande (BandejaApp.deLaBurbuja de la Mac). Lo inocuo
        («No»), siempre. Lo que aprueba, solo con el clic de una persona sobre ESE botón en ESA ventana (`persona`, ya
        revisado por la cáscara) y ya armada (desde que llegó). Lo delicado (coral) y lo que trae casilla se contestan
        solo en su ficha junto al nido: ahí se abre (y si no fue tu clic, queda anotado). → (ops, efecto)."""
        vid, b = d.get("id"), d.get("boton")
        if not isinstance(vid, str) or not isinstance(b, str):
            return [], None
        ahora = self.reloj()
        f = next((x for x in self.bandeja.vista() if x.id == vid), None) or self.bandeja.ficha(vid)
        if not f:
            return [], None
        if b not in ("no", "cerrar", "sueltas"):
            lista = armada((ahora - f.llego) * 1000, f.arma_ms)
            if f.tono == "coral" or f.casilla or not persona or not lista:
                if not persona:
                    self.rechazos.append((vid, b, "sin clic de una persona"))
                    self.rechazos = self.rechazos[-20:]
                self.bandeja.abrir(vid, ahora)                 # se contesta en su ficha, junto al nido
                self.bandeja.desplegar(ahora)
                return [], None
        validos = ["no", f.principal[0]] + [x[0] for x in (f.segundo, f.tercero) if x]
        if b not in validos:
            return [], None
        return self.boton(vid, b, casilla=False)

    def ver(self, d):
        """«ficha_ver»: un clic en una cabecita o en «+N» abre esa ficha (sin id, despliega)."""
        ahora = self.reloj()
        vid = d.get("id") if isinstance(d.get("id"), str) else ""
        if vid:
            self.bandeja.abrir(vid, ahora)
        return self.bandeja.desplegar(ahora)

    def clic_en_monito(self):
        """Un clic en el monito con algo pendiente y doblado: se despliega (no abre la barra). → True si eso hizo."""
        if not (self.bandeja.cuenta > 0 and self.bandeja.plegada):
            return False
        self.bandeja.desplegar(self.reloj())
        self.visto = {}
        return True

    def plegar(self):
        if self.bandeja.plegada:
            return False
        self.bandeja.plegar()
        self.visto = {}
        return True

    def tic(self, encima=False):
        ahora = self.reloj()
        if encima:
            self.bandeja.tocar(ahora)
        return self.bandeja.tic(ahora)

    # lo que se pinta
    def punto(self):
        return cuantas(self.bandeja.cuenta, self.bandeja.plegada, self.escondida, self.toques)

    def para_pagina(self, visible=True):
        """Lo que pinta la página junto al nido (WSMWin.fichas) y anota desde cuándo se ve la abierta (su armado)."""
        ahora = self.reloj()
        v = self.bandeja.vista()
        ab = self.bandeja.la_abierta if visible and not self.escondida else None
        if ab:
            if ab.id not in self.visto:
                self.visto = {ab.id: ahora}
        else:
            self.visto = {}
        cab, mas = self.bandeja.cola()
        pos = self.bandeja.posicion() if ab else None
        return {"n": self.bandeja.cuenta, "plegada": self.bandeja.plegada, "arma_ms": ARMA_MS,
                "abierta": ab.json() if ab else None, "posicion": list(pos) if pos else None,
                "cabezas": [{"id": f.id, "agente": f.agente, "nombre": f.nombre, "color": f.color,
                             "forma": self.forma(f.agente), "riesgo": f.riesgo, "abierta": bool(ab and f.id == ab.id)}
                            for f in cab],
                "mas": mas, "primera_oculta": self.bandeja.primera_oculta() if mas else None,
                "fichas": [f.json() for f in v]}
