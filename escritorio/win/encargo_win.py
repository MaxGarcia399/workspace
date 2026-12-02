#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/encargo_win — la propuesta de encargo de Workspace Compañero en Windows (pura lógica).

Lo mismo que la app de la Mac (escritorio/mac/…/LogicaEntregas.swift: Plantillas, Recado, Propuesta; Entregas.swift:
proponer y decidir) pasado a Python, para la cáscara de Windows (escritorio/win/companero_win.py):

  · la tarjeta la ARMA LA CÁSCARA con datos suyos, no del modelo: lo que TÚ escribiste en la burbuja (tus últimos tres
    mensajes de los últimos 15 min, o lo que pidió el botón «Hazme un entregable»), el archivo que adjuntaste, la
    plantilla de una lista fija, lo que su conversación de trabajo puede hacer con el nivel de ESTE encargo (de fábrica:
    su carpeta y sus skills, sin comandos ni internet; cada casilla lo sube) y quién lo lee;
  · con el chat cerrado sale como ficha junto al nido (escritorio/win/fichas_win.propuesta), con «Encargar», «Ahora
    no» y «Verla en el chat»; «Encargar» solo con el clic de una persona, como las demás fichas;
  · decidir: «encargar» manda al puente {"op": "encargar", …} con el `origen_conv` que trajo la propuesta (C1: el
    puente no inventa uno), y solo con el clic de una persona (de su ficha o de su tarjeta en el chat); «aqui» y «no»
    no mandan nada.
  · F3 · la propone el AGENTE (su herramienta `encargar`, por el puerto de las manos: escritorio/win/servidor_win.py):
    la misma tarjeta, con lo que TÚ escribiste (nunca lo que dice el agente: su título solo nombra la carpeta), el
    origen de su plática del Compañero y, si es un cambio a algo que ya te entregó, su base («Cambiar «X» → v2»). Su
    herramienta espera tu decisión (ESPERA) y se le contesta qué elegiste (decision_texto); si no decides, se le dice
    que quedó ahí y la ficha lo dice (`vencer`): si la apruebas después, igual se hace.

Corre igual en la Mac (sus pruebas: tests/test_escritorio_win_f2.py). Stdlib."""
import time
import uuid

#: Los entregables de «Hazme un entregable ▾» (los mismos de encargos.PLANTILLAS y de Plantillas en la Mac).
PLANTILLAS = (("resumen", "Resumen ejecutivo", "Word · 1 página"),
              ("presentacion", "Presentación", "PowerPoint · 5 láminas"),
              ("tabla", "Tabla limpia", "Excel · con totales y formato"),
              ("minuta", "Minuta con pendientes", "Word · quién, qué y cuándo"),
              ("correo", "Correo listo", "texto para copiar"))
#: Las casillas del nivel de un encargo: solo cuentan si el socio las marcó (True de verdad).
CASILLAS = ("comandos", "internet", "como_pagina")
#: Las decisiones de la tarjeta.
DECISIONES = ("encargar", "aqui", "no")
#: F3 · lo que la herramienta del agente espera tu decisión (Entregas.espera en la Mac; manos_mcp espera un poco más).
ESPERA = 70.0
SIN_RECADO = "No sé qué te pidió el socio: pregúntale en una línea qué quiere que hagas."
SIN_TURNO = "Ahora no hay un turno del monito abierto."


def decision_texto(d, base=""):
    """Lo que la herramienta `encargar` le contesta al agente (Decision.texto en la Mac)."""
    if d == "encargar" and base:
        return ("El socio pidió el cambio: tu conversación de trabajo hace la versión nueva de «%s» junto a la anterior "
                "(sale en su misma tarjeta) y el monito le avisa al terminar. Dile en una línea que ya va y que puede "
                "seguir con lo suyo." % base)
    if d == "encargar":
        return ("El socio lo encargó: tu conversación de trabajo ya lo tiene (con su archivo y su plantilla) y el monito "
                "le avisa al terminar. Dile en una línea que te encargaste y que puede seguir con lo suyo.")
    if d == "aqui":
        return "El socio prefirió que lo hagas aquí, corto: contéstale en 1 a 3 frases, sin archivos."
    if d == "no":
        return "El socio dijo que no. No lo hagas; pregúntale en una línea si quiere otra cosa."
    return ("El socio todavía no decide y ya no esperé más. Su propuesta sigue junto a su Compañero (una ficha con "
            "«Encargar» y «Ahora no»; no se le abrió nada): si la aprieta, lo hace tu conversación de trabajo y el monito "
            "le avisa al terminar. No lo hagas tú ahora; dile en una línea que quedó ahí para cuando quiera.")


def origen_del_agente(agente):
    """C1 · el origen de una propuesta que pidió el agente: la plática del Compañero de ese agente (Propuesta.origen)."""
    return {"canal": "escritorio", "agente": agente, "conv": ""}


def base_de(args):
    """1-dic · el cambio a algo que ya te entregó en esta conversación, como lo mandan las manos
    (manos_mcp.preparar_encargar: base, base_nombre y base_v, ya revisados). None si falta algo o no tiene forma (la
    cáscara nunca la inventa)."""
    if not isinstance(args, dict):
        return None
    r, n, v = args.get("base"), _limpio(args.get("base_nombre"), 200), args.get("base_v")
    if not isinstance(r, str) or not r or len(r) > 1000 or "\0" in r or not n:
        return None
    if not isinstance(v, int) or isinstance(v, bool) or not 2 <= v < 1000:
        return None
    return {"ruta": r, "nombre": n, "v": v}


def plantilla_valida(pid):
    return pid if isinstance(pid, str) and any(p[0] == pid for p in PLANTILLAS) else ""


def plantilla_titulo(pid):
    for p in PLANTILLAS:
        if p[0] == pid:
            return "%s (%s)" % (p[1], p[2])
    return None


class Recado:
    """Tus últimos mensajes de esa plática (solo los tuyos), no solo el último («sí, hazlo»)."""
    CUANTOS = 3
    VIGENCIA = 15 * 60
    TOPE = 1000

    def __init__(self):
        self.mensajes = []

    def anotar(self, t, cuando):
        x = str(t or "").strip()
        if not x:
            return
        self.mensajes.append((x, cuando))
        self.mensajes = self.mensajes[-self.CUANTOS:]

    def vaciar(self):
        self.mensajes = []

    def texto(self, ahora):
        """Del más viejo al más nuevo, un renglón cada uno; "" si la plática ya es vieja."""
        if not self.mensajes or ahora - self.mensajes[-1][1] > self.VIGENCIA:
            return ""
        t = "\n".join(m[0] for m in self.mensajes)
        return t[-self.TOPE:] if len(t) > self.TOPE else t


# ── lo que puede hacer su conversación de trabajo (Propuesta en la Mac) ──
BASE = "leer y guardar solo en su carpeta de este encargo, y usar sus skills"
SIN = "sin comandos ni internet"
CON_COMANDOS = "correr comandos en tu PC (un comando también puede usar internet)"
CON_INTERNET = "buscar y leer páginas de internet"


def puede(nivel):
    """Lo que puede sin preguntarte con el nivel de su PÁGINA (Configuración → Permisos). No calla nada."""
    return {"auto": "correr comandos y cambiar archivos sin preguntarte (lo más arriesgado te lo pregunta)",
            "preguntar": "te pregunta antes de cambiar archivos y antes de correr comandos (te toco aquí cuando pregunte)",
            "editar": "cambiar archivos en su carpeta sin preguntarte; los comandos te los pregunta",
            "sin_permisos": "cambiar archivos y correr comandos sin preguntarte, solo en su carpeta y sin internet "
                            "(el sandbox de su motor)"}.get(nivel, "lo que tenga permitido en la página (Permisos)")


def nivel(nivel_pagina, motor, acotado):
    """El nivel de UN encargo: acotado (Workspace lo cumple con su motor) o, si no, el de su página, solo si lo eliges."""
    if acotado:
        return {"acotado": True, "base": BASE, "sin": SIN, "comandos": CON_COMANDOS, "internet": CON_INTERNET,
                "casillas": [["comandos", "También comandos (para Word, Excel o PowerPoint)"],
                             ["internet", "También internet"]]}
    m = motor or "su motor"
    return {"acotado": False, "pagina": puede(nivel_pagina),
            "aviso": "Con %s, Workspace todavía no puede acotar un encargo: si lo encargas, trabaja con el nivel de su "
                     "página." % m,
            "casillas": [["como_pagina", "Igual que en su página: " + puede(nivel_pagina)]]}


def puede_de_fabrica(n):
    if n.get("acotado"):
        return BASE + "; " + SIN
    return n.get("pagina") or puede("")


def lo_lee(motor):
    return [motor or "su motor", "en la nube de su proveedor"]


def cita(s, tope=220):
    t = " ".join(x for x in str(s or "").replace("\r", "\n").split("\n")).strip()
    return t if len(t) <= tope else t[:tope - 1] + "…"


def _limpio(s, tope):
    from escritorio.win import fichas_win as FW
    return FW.limpio(s, tope)


def tarjeta(id, agente, nombre, pedido, titulo, plantilla, archivo, nivel_pagina, motor="", acotado=False, base=None):
    """La tarjeta (lo que pinta la burbuja tal cual: WSMEntregas.propuesta). `archivo`: (nombre, de dónde) o None.
    `base` (F3, base_de): un CAMBIO a algo que ya te entregó; la tarjeta dice «Cambiar «X» → v2»."""
    filas = []
    n = nivel(nivel_pagina, motor, acotado)
    if base:
        filas.append(["Cambia", base["nombre"], "algo que te entregó aquí"])
    if archivo:
        filas.append(["Lleva", archivo[0], "el archivo de verdad (" + archivo[1] + "), no la foto"])
    p = plantilla_titulo(plantilla)
    if p:
        filas.append(["Usa", p, ""])
    filas.append(["Puede", puede_de_fabrica(n), ""])
    filas.append(["Lo lee"] + lo_lee(motor))
    if base:
        filas.append(["Queda en", "v%d, junto a la anterior" % base["v"], "en la misma carpeta; la anterior no se toca"])
    else:
        filas.append(["Queda en", "su carpeta de entregas", "deliverables/, con versiones"])
    d = {"id": id, "agente": agente, "cab": "Cambio · con tu OK" if base else "Encargo · con tu OK",
         "quien": ("Cambiar «%s» → v%d (%s, en su conversación de trabajo):" % (base["nombre"], base["v"], nombre)
                   if base else "Encargar a %s, en su conversación de trabajo:" % nombre),
         "pedido": cita(pedido), "titulo": _limpio(titulo, 80) or "", "filas": filas,
         "pedido_completo": str(pedido or "").strip()[:Recado.TOPE], "editable": True,
         "botones": [["Encargar", "encargar", True], ["Mejor aquí, corto", "aqui", False], ["No", "no", False]],
         "nivel": n}
    if base:
        d["base"], d["v"] = base["ruta"], base["v"]          # la burbuja junta la v2 con la tarjeta de la anterior
    if acotado and plantilla in ("minuta", "resumen", "presentacion", "tabla"):
        d["formato"] = "Sin comandos lo entrega en texto (.md); para el Office de verdad, marca «También comandos»."
    return d


def origen_valido(o, agente):
    """C1 · el `origen_conv` que trajo la propuesta, si tiene forma y es de esa plática (de ese agente); si no, None."""
    if not isinstance(o, dict):
        return None
    canal, ag, conv = o.get("canal"), o.get("agente"), o.get("conv", "")
    if canal not in ("escritorio", "trabajo") or ag != agente or not isinstance(conv, str) or len(conv) > 80:
        return None
    return {"canal": canal, "agente": ag, "conv": conv}


class Encargos:
    """Las propuestas vivas y lo que hace falta para armarlas (lo que dice el puente de cada agente y lo que escribiste)."""

    def __init__(self, reloj=time.time, nuevo_id=None):
        self.reloj = reloj
        self.nuevo_id = nuevo_id or (lambda: "p" + uuid.uuid4().hex[:12])
        self.vivas = {}
        self.recados = {}
        self.nombres, self.niveles, self.motores, self.acotados = {}, {}, {}, {}

    def agentes(self, lista):
        """{"t": "agentes"}: el nombre, el nivel de su página, su motor y si Workspace le acota un encargo."""
        for a in lista or []:
            if not isinstance(a, dict) or not isinstance(a.get("id"), str) or not a["id"]:
                continue
            i = a["id"]
            self.nombres[i] = str(a.get("n") or i)
            if isinstance(a.get("nivel"), str):
                self.niveles[i] = a["nivel"]
            if isinstance(a.get("motor_nombre"), str):
                self.motores[i] = a["motor_nombre"]
            self.acotados[i] = a.get("encargo_acotado") is True

    def observar(self, d):
        """Lo que mandas desde la burbuja (mandar, responder): el recado de un encargo es tuyo."""
        a, t = d.get("agente"), d.get("texto")
        if isinstance(a, str) and a and isinstance(t, str) and t.strip():
            self.recados.setdefault(a, Recado()).anotar(t, self.reloj())

    def proponer(self, agente, pedido, titulo, plantilla, adjunto, origen=None, base=None, del_agente=False):
        """«Hazme un entregable ▾» (encargo_proponer) o, F3, la herramienta `encargar` del agente (`del_agente`: su
        herramienta espera tu decisión; `base`: un cambio a algo que ya te entregó, ya revisado por las manos: base_de).
        → la tarjeta, o None si no hay qué encargar."""
        agente = agente if isinstance(agente, str) else ""
        lo = str(pedido or "").strip() or (self.recados[agente].texto(self.reloj()) if agente in self.recados else "")
        if not agente or not lo.strip():
            return None
        pid = self.nuevo_id()
        rel = "" if base else (adjunto if isinstance(adjunto, str) and adjunto.strip() else "")
        lleva = (rel.replace("\\", "/").rsplit("/", 1)[-1], "ya está en su carpeta") if rel else None
        self.vivas[pid] = {"agente": agente, "pedido": lo, "original": lo, "titulo": _limpio(titulo, 80) or "",
                           "plantilla": plantilla_valida(plantilla), "archivo": rel, "origen": origen_valido(origen, agente),
                           "base": base or None, "espera": bool(del_agente), "vencida": False}
        return tarjeta(pid, agente, self.nombres.get(agente, agente), lo, titulo, plantilla_valida(plantilla), lleva,
                       self.niveles.get(agente, ""), self.motores.get(agente, ""), self.acotados.get(agente, False),
                       base=base or None)

    def vencer(self, pid):
        """F3 · pasó lo que su herramienta esperaba: ya no espera (la decisión ya no se le contesta al agente) y su ficha
        lo dice; sigue viva y, si la apruebas, igual se hace. → True si cambió."""
        v = self.vivas.get(pid) if isinstance(pid, str) else None
        if not v or v.get("vencida"):
            return False
        v["espera"], v["vencida"] = False, True
        return True

    def base_nombre(self, pid):
        v = self.vivas.get(pid) if isinstance(pid, str) else None
        return ((v or {}).get("base") or {}).get("nombre", "")

    def recado(self, pid, texto):
        """Greptile 1.3 · lo que le corregiste al pedido en su tarjeta del chat, al pasar a su ficha (op «encargo_recado»):
        desde ahora es el pedido de esa propuesta (lo que «Encargar» de su ficha manda y lo que la ficha enseña), con su
        tope. Revisión r2: volver al texto original también vale, y vacío (o sin texto) es el pedido original. De una
        propuesta que ya no está, o sin cambio: nada. → True si cambió."""
        v = self.vivas.get(pid) if isinstance(pid, str) else None
        if not v:
            return False
        t = (texto.strip()[:Recado.TOPE] if isinstance(texto, str) else "") or v.get("original") or ""
        if not t or t == v["pedido"]:
            return False
        v["pedido"] = t
        return True

    def ficha(self, pid):
        """Lo que su ficha junto al nido necesita (fichas_win.propuesta), o None si ya no está viva."""
        v = self.vivas.get(pid) if isinstance(pid, str) else None
        if not v:
            return None
        n = nivel(self.niveles.get(v["agente"], ""), self.motores.get(v["agente"], ""), self.acotados.get(v["agente"], False))
        d = {"agente": v["agente"], "pedido": v["pedido"], "puede": puede_de_fabrica(n),
             "archivo": v["archivo"].replace("\\", "/").rsplit("/", 1)[-1] if v["archivo"] else None,
             "plantilla": plantilla_titulo(v["plantilla"]),
             "casilla": None if n["acotado"] else n["casillas"][0][1]}
        if v.get("base"):
            d["cambio"] = (v["base"]["nombre"], v["base"]["v"])
        if v.get("vencida"):
            d["vencida"] = True
        return d

    def decidir(self, pid, decision, d, persona=False):
        """Tu clic: «encargar», «aqui» o «no». → (op para el puente o None, lo que se le dice a la página), o None si no
        vale (otra decisión, una propuesta que ya no está, o encargar sin recado). «Encargar» lanza el trabajo: solo con
        `persona` (la cáscara ya comprobó el clic de una persona sobre ESE botón en ESA ventana, por Raw Input; su ficha,
        o su tarjeta en el chat). Sin él no sale nada, la propuesta sigue viva y la página lo sabe ({"sin_clic": True})."""
        v = self.vivas.get(pid) if isinstance(pid, str) else None
        if not v or decision not in DECISIONES:
            return None
        if decision == "encargar" and persona is not True:
            return None, {"id": pid, "decision": decision, "sin_clic": True}
        op = None
        if decision == "encargar":
            editado = d.get("pedido") if isinstance(d, dict) else None
            pedido = editado.strip()[:Recado.TOPE] if isinstance(editado, str) else v["pedido"]
            if not pedido:
                return None
            if v["agente"] in self.recados:
                self.recados[v["agente"]].vaciar()
            op = {"op": "encargar", "agente": v["agente"], "pedido": pedido, "ref": pid}
            for k in ("titulo", "plantilla", "archivo"):
                if v[k]:
                    op[k] = v[k]
            for k in CASILLAS:
                if isinstance(d, dict) and d.get(k) is True:
                    op[k] = True
                elif v.get("base"):
                    op[k] = False          # Greptile 4.4: un cambio lleva las casillas COMPLETAS (no hereda de la base)
            if v["origen"]:
                op["origen_conv"] = v["origen"]
            if v.get("base"):
                op["base"], op["base_platica"] = v["base"]["ruta"], True
        del self.vivas[pid]
        return op, {"id": pid, "decision": decision, "esperaba": bool(v.get("espera"))}
