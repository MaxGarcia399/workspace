#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/probar_win — las pruebas de la cáscara de Windows en una PC de verdad, sin molestar a nadie.

    python escritorio\\win\\probar_win.py                    corre todo lo que NO se ve
    python escritorio\\win\\probar_win.py --visible          además, las dos mediciones que sí se ven (chiquitas y cortas)
    python escritorio\\win\\probar_win.py --salida <dir>     deja ahí la evidencia (fotos de SU página, registros, JSON)
    python escritorio\\win\\probar_win.py --solo conversacion,arrastre_una
    python escritorio\\win\\probar_win.py --solo fichas,visible,ruta_con_acentos     (F1)
    python escritorio\\win\\probar_win.py --solo encargo,grande,grande_reabre        (F2)
    python escritorio\\win\\probar_win.py --solo pizarra,encargar_agente             (F3: lo pide el servidor de las manos
                                                                                 de verdad, por el puerto de la cáscara)

Por qué así. WebView2 solo vive en la sesión de escritorio (desde SSH da 0x80070578). Si esto corre por SSH, crea UNA
tarea programada temporal (se borra al terminar, pase lo que pase) que corre la parte de adentro en el escritorio abierto.

La disciplina (lo que cuida, y lo que revisa al final):
  · Perfil de Windows temporal (USERPROFILE, HOME, APPDATA): nada de tu Workspace de verdad. Motores falsos (`claude`,
    `codex`, `hermes`) primero en el PATH; ningún inicio de sesión. Un agente de prueba («lumen») en ese perfil.
  · La página local de ESTA copia, aparte, en otro puerto (escritorio/pagina_rama.py).
  · La ventana, en pantallas DE MENTIRA lejos de las tuyas (−32000): no se ve. Sin icono, sin atajo, y jamás toma el
    teclado (--fantasma). El arrastre usa un ratón de mentira: el tuyo no se mueve ni se lee.
  · Con --visible, dos cosas sí aparecen, con su hora anotada en visible.log: un cuadrito verde de 160×170 con el
    monito en la esquina de abajo a la derecha (~2 s; se fotografía SOLO ese cuadrito, que es nuestro) y el icono junto
    al reloj (~2 s).
  · Al final revisa: la tarea ya no existe, ningún proceso quedó colgado, el PATH de usuario está igual, y la carpeta
    temporal se borró.
Stdlib."""
import ctypes
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

AQUI = os.path.dirname(os.path.abspath(__file__))


def _estado_de(home):
    """El directorio de estado de Workspace para ese HOME de prueba (paths.state_dir: nunca a mano)."""
    raiz = os.path.dirname(os.path.dirname(AQUI))
    if raiz not in sys.path:
        sys.path.insert(0, raiz)
    import paths
    return paths.state_dir(home)
ESCRITORIO = os.path.dirname(AQUI)
RAIZ = os.path.dirname(ESCRITORIO)
SIN_VENTANA = 0x08000000
#: Pantallas de mentira, lejos de las de verdad: una al 100 % y, a su derecha, otra de 2560×1440 al 150 %.
UNA = [{"marco": [-32000, -32000, -30080, -30920], "trabajo": [-32000, -32000, -30080, -30968], "escala": 1.0, "principal": True}]
DOS = [UNA[0], {"marco": [-30080, -32000, -27520, -30560], "trabajo": [-30080, -32000, -27520, -30620], "escala": 1.5,
                "principal": False}]
CASOS = ("apagado", "conversacion", "arrastre_una", "reabre_una", "arrastre_150", "reabre_150", "abrir_y_cerrar",
         "dos_a_la_vez", "fichas", "visible", "ruta_con_acentos", "encargo", "grande", "grande_reabre", "aspecto",
         "pizarra", "encargar_agente")
#: F1 · la carpeta con «ñ» y acentos donde se copia la página (el bug: la burbuja quedaba en blanco).
CON_ACENTOS = "Compañero ñandú é"
VISIBLES = ("telon", "bandeja")


def py(consola=True):
    d = os.path.dirname(sys.executable)
    n = os.path.join(d, "python.exe" if consola else "pythonw.exe")
    return n if os.path.isfile(n) else sys.executable


def entorno(tmp):
    h = os.path.join(tmp, "home")
    env = {k: v for k, v in os.environ.items() if not (k.upper().startswith(("WORKSPACE_", "HERDR_", "ZENITH_")))}
    env.update(USERPROFILE=h, HOME=h, APPDATA=os.path.join(h, "AppData", "Roaming"),
               LOCALAPPDATA=os.path.join(h, "AppData", "Local"), WORKSPACE_NO_AUTOUPDATE="1", PYTHONUTF8="1",
               BROWSER="true", WORKSPACE_ROOT=RAIZ,
               PATH=os.pathsep.join([os.path.join(tmp, "bin"), os.path.dirname(py()), r"C:\Program Files\Git\cmd",
                                     r"C:\Windows\System32", r"C:\Windows", r"C:\Windows\System32\WindowsPowerShell\v1.0"]))
    return env


def sesion():
    s = ctypes.c_ulong(0)
    ctypes.windll.kernel32.ProcessIdToSessionId(os.getpid(), ctypes.byref(s))
    return s.value


def path_de_usuario():
    import winreg
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
            return str(winreg.QueryValueEx(k, "Path")[0])
    except OSError:
        return ""


#: colgados(): la carpeta y el pid que no cuentan van APARTE del código de PowerShell, en su entorno (un nombre con «'»
#: no rompe la consulta ni se vuelve código); se busca como texto, no como comodín de -like.
VAR_CARPETA, VAR_PID = "WS_PRUEBA_CARPETA", "WS_PRUEBA_PID"
COLGADOS_PS = ("$t = $env:WS_PRUEBA_CARPETA; $yo = [int]$env:WS_PRUEBA_PID; "
               "Get-CimInstance Win32_Process | ? { $_.CommandLine -and "
               "$_.CommandLine.IndexOf($t, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and $_.ProcessId -ne $yo -and "
               "$_.Name -ne 'powershell.exe' } | ForEach-Object { $_.Name + ':' + $_.ProcessId }")


def colgados(tmp):
    """Procesos que siguen vivos y nombran la carpeta temporal en su línea de comando."""
    nombre = os.path.basename(os.path.normpath(tmp)) if tmp else ""
    if not nombre.strip(os.sep + "/"):
        return ["?"]                              # (un texto vacío estaría en la línea de comando de todos)
    try:
        r = subprocess.run(["powershell", "-NoProfile", "-Command", COLGADOS_PS], capture_output=True, text=True,
                           encoding="oem", errors="replace", timeout=40, creationflags=SIN_VENTANA,
                           env=dict(os.environ, **{VAR_CARPETA: nombre, VAR_PID: str(os.getpid())}))
        return [x for x in (r.stdout or "").split() if x]
    except (OSError, subprocess.SubprocessError):
        return ["?"]


# ── la parte de afuera: prepara, lanza en el escritorio, revisa y limpia ──
def preparar(tmp):
    env = entorno(tmp)
    for d in ("home", "bin", "ev", os.path.join("home", "AppData", "Local"), os.path.join("home", "AppData", "Roaming")):
        os.makedirs(os.path.join(tmp, d), exist_ok=True)
    for motor in ("claude", "codex", "hermes"):
        with open(os.path.join(tmp, "bin", motor + ".cmd"), "w", encoding="ascii") as fh:
            fh.write('@echo off\r\n"%s" "%s" %%*\r\n' % (py(), os.path.join(RAIZ, "tests", "control_falsos", motor + "_falso.py")))
    r = subprocess.run([py(), "agent_admin.py", "create", "lumen", "--display", "Lumen", "--engine", "claude-code",
                        "--brain-dest", os.path.join(tmp, "brains", "lumen"), "--owner", "prueba"], cwd=RAIZ, env=env,
                       capture_output=True, text=True, encoding="utf-8", errors="replace", creationflags=SIN_VENTANA)
    if r.returncode != 0 or not os.path.isdir(os.path.join(tmp, "brains", "lumen")):
        raise RuntimeError("no pude crear el agente de prueba: %s" % (r.stderr or r.stdout)[-400:])
    for nombre, ps in (("una.json", UNA), ("dos.json", DOS)):
        with open(os.path.join(tmp, nombre), "w", encoding="utf-8") as fh:
            json.dump(ps, fh)


def afuera(op):
    # no mkdtemp: en Windows deja la carpeta solo para quien la creó, y por SSH (con permisos elevados) el escritorio
    # abierto (sin elevar) no podría ni leerla. Así hereda los permisos de la carpeta temporal del usuario.
    # Y en la ruta MÁS CORTA de las dos (junto a esta copia o la temporal del usuario): los motores falsos son .cmd, y
    # cmd.exe no acepta líneas de más de 8191 letras (con una ruta larga: «La línea de comandos es demasiado larga»).
    base = min((os.path.dirname(RAIZ), tempfile.gettempdir()), key=len)
    tmp = os.path.join(base, "wsc-prueba-%d" % os.getpid())
    os.makedirs(tmp)
    tarea = "ws-companero-prueba-%d" % os.getpid()
    path_antes = path_de_usuario()
    res, hecho = None, os.path.join(tmp, "hecho.json")
    try:
        preparar(tmp)
        with open(os.path.join(tmp, "plan.json"), "w", encoding="utf-8") as fh:
            json.dump({"casos": op["casos"]}, fh)
        dentro = [os.path.join(AQUI, "probar_win.py"), "--dentro", tmp]
        if sesion() != 0:
            subprocess.run([py()] + dentro, creationflags=SIN_VENTANA, timeout=900)
        else:
            orden = '"%s" "%s" --dentro "%s"' % (py(consola=False), dentro[0], tmp)
            try:
                r = subprocess.run(["schtasks", "/create", "/tn", tarea, "/tr", orden, "/sc", "once", "/st", "23:59", "/it", "/f"],
                                   capture_output=True, text=True, encoding="oem", errors="replace")
                if r.returncode != 0:
                    raise RuntimeError("no pude crear la tarea temporal: %s" % (r.stderr or r.stdout).strip()[-300:])
                subprocess.run(["schtasks", "/run", "/tn", tarea], capture_output=True, text=True, encoding="oem", errors="replace")
                fin = time.time() + 900                                  # (F2 y F3: más casos)
                while time.time() < fin and not os.path.exists(hecho):
                    time.sleep(1)
            finally:
                subprocess.run(["schtasks", "/delete", "/tn", tarea, "/f"], capture_output=True, text=True, encoding="oem",
                               errors="replace")
        if os.path.exists(hecho):
            with open(hecho, encoding="utf-8") as fh:
                res = json.load(fh)
        else:
            res = {"casos": {}, "fallo": "la parte de adentro no terminó (¿hay un escritorio abierto en esta PC?)"}
        time.sleep(2)
        tarea_queda = subprocess.run(["schtasks", "/query", "/tn", tarea], capture_output=True, text=True, encoding="oem",
                                     errors="replace").returncode == 0
        res["limpieza"] = {"tarea_borrada": not tarea_queda, "procesos_colgados": colgados(tmp),
                           "path_de_usuario_igual": path_de_usuario() == path_antes}
        if op["salida"]:
            os.makedirs(op["salida"], exist_ok=True)
            for base, _d, archivos in os.walk(os.path.join(tmp, "ev")):
                for a in archivos:
                    rel = os.path.relpath(os.path.join(base, a), os.path.join(tmp, "ev")).replace(os.sep, "_")
                    shutil.copyfile(os.path.join(base, a), os.path.join(op["salida"], rel))
    finally:
        for _ in range(10):
            shutil.rmtree(tmp, ignore_errors=True)
            if not os.path.exists(tmp):
                break
            time.sleep(1)
    res.setdefault("limpieza", {})["carpeta_temporal_borrada"] = not os.path.exists(tmp)
    lim = res["limpieza"]
    limpio = bool(lim.get("tarea_borrada") and not lim.get("procesos_colgados") and lim.get("path_de_usuario_igual")
                  and lim["carpeta_temporal_borrada"])
    todo = bool(res.get("casos")) and all(c.get("ok") for c in res["casos"].values()) and limpio and not res.get("fallo")
    res["ok"] = todo
    if op["salida"]:
        with open(os.path.join(op["salida"], "resultado.json"), "w", encoding="utf-8") as fh:
            json.dump(res, fh, ensure_ascii=False, indent=1)
    for nombre, c in res.get("casos", {}).items():
        print("%s %-16s %s" % ("ok " if c.get("ok") else "MAL", nombre, c.get("nota", "")))
    if res.get("fallo"):
        print("MAL " + res["fallo"])
    for v in res.get("visible", []):
        print("  se vio: " + v)
    print("limpieza: " + json.dumps(lim, ensure_ascii=False))
    print("TODO BIEN" if todo else "HAY FALLAS")
    return 0 if todo else 1


# ── la parte de adentro: corre en el escritorio abierto, sin consola ──
def dentro(tmp):
    env = entorno(tmp)
    ev = os.path.join(tmp, "ev")
    with open(os.path.join(tmp, "plan.json"), encoding="utf-8") as fh:
        plan = json.load(fh)
    res = {"casos": {}, "visible": [], "sesion": sesion()}
    pj = os.path.join(tmp, "pagina.json")
    log = open(os.path.join(ev, "pagina.log"), "ab")
    pag = None
    una, dos = os.path.join(tmp, "una.json"), os.path.join(tmp, "dos.json")
    datos = os.path.join(tmp, "webview2")

    def cascara(nombre, extra, tope=100):
        d = os.path.join(ev, nombre)
        os.makedirs(d, exist_ok=True)
        try:
            subprocess.run([py(), os.path.join(AQUI, "companero_win.py"), "--evidencia", d, "--datos", datos, "--agente", "lumen"]
                           + extra, cwd=RAIZ, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                           stderr=open(os.path.join(d, "cascara.err"), "ab"), creationflags=SIN_VENTANA, timeout=tope)
        except subprocess.TimeoutExpired:
            return {"ok": False, "fallo": "no terminó a tiempo"}
        try:
            with open(os.path.join(d, "evidencia.json"), encoding="utf-8") as fh:
                return json.load(fh)
        except (OSError, ValueError):
            return {"ok": False, "fallo": "sin evidencia.json"}

    def anotar(nombre, ok, nota):
        res["casos"][nombre] = {"ok": bool(ok), "nota": nota}

    try:
        pag = subprocess.Popen([py(), os.path.join(ESCRITORIO, "pagina_rama.py"), pj], cwd=RAIZ, env=env,
                               stdin=subprocess.DEVNULL, stdout=log, stderr=log, creationflags=SIN_VENTANA)
        fin = time.time() + 30
        while time.time() < fin and not os.path.exists(pj):
            time.sleep(0.25)
        env["WORKSPACE_ESCRITORIO_PAGINA"] = pj
        casos = plan["casos"]
        fant = ["--fantasma", "--pantallas"]

        def correr_abrir(args):
            return subprocess.run([py(), os.path.join(ESCRITORIO, "abrir.py")] + args, cwd=RAIZ, env=env, capture_output=True,
                                  text=True, encoding="utf-8", errors="replace", creationflags=SIN_VENTANA, timeout=60)

        if "apagado" in casos:                                       # T8: de fábrica apagado, y apagado no abre nada
            r = correr_abrir([])
            e = correr_abrir(["estado"])
            anotar("apagado", r.returncode == 2 and "apagado" in r.stdout and "apagado · cerrado" in e.stdout,
                   "abrir sin prender → %d · %s" % (r.returncode, e.stdout.strip()[:90]))
        if "conversacion" in casos:
            d = cascara("conversacion", fant + [una, "--guion", "conversacion"])
            anotar("conversacion", d.get("ok"), "«%s» → %s · foco intacto: %s · tomó el teclado: %s" % (
                "hola desde Windows", next((e.get("texto") for e in d.get("eventos_puente", []) if e.get("t") == "respuesta"), None),
                d.get("foco_intacto_al_final"), any(p["paso"] == "teclado_tomado" for p in d.get("pasos", []))))
        despues = {}
        for nombre, ps, destino, escala in (("arrastre_una", una, "-31900,-31900", 1.0), ("arrastre_150", dos, "-28500,-31000", 1.5)):
            if nombre in casos:
                d = cascara(nombre, fant + [ps, "--guion", "arrastre", "--destino", destino])
                a = d.get("arrastre", {})
                despues[nombre] = a.get("ventana_despues")
                m = a.get("mudanza") or {}
                anotar(nombre, d.get("ok") and a.get("escala_despues") == escala,
                       "ventana %s → %s · lado %s → %s · escala %s (la página: %s) · lugar.json: %s · foco intacto: %s · "
                       "mudanza: %s" % (
                           a.get("ventana_antes"), a.get("ventana_despues"), a.get("lado_antes"), a.get("lado_despues"),
                           a.get("escala_despues"), (a.get("pagina") or {}).get("dpr"), bool(a.get("lugar_json")),
                           d.get("foco_intacto_al_final"), ("fases %s, foto %s, quitada %s" % (
                               m.get("contesto"), m.get("foto"), m.get("foto_quitada"))) if m.get("hubo") else "no hizo falta"))
            re_ = nombre.replace("arrastre", "reabre")
            if re_ in casos:
                d = cascara(re_, fant + [ps, "--guion", "reposo"])
                anotar(re_, d.get("ok") and d.get("ventana_al_abrir") == despues.get(nombre),
                       "al volver a abrir: %s (lo dejaste en %s) · escala de la página %s" % (
                           d.get("ventana_al_abrir"), despues.get(nombre), (d.get("dom") or {}).get("dpr")))
        if "abrir_y_cerrar" in casos:                                # T8 + cerrar limpio, por el camino de verdad (abrir.py)
            extra = ["--fantasma", "--pantallas", una, "--datos", datos, "--segundos", "60"]
            # el interruptor se prende SIN abrir (`encender` abriría la cáscara de verdad, a la vista): se abre con los extras
            r1 = subprocess.run([py(), "-c", "from escritorio.win import abrir_win as A; A.poner_interruptor(True)"], cwd=RAIZ,
                                env=env, creationflags=SIN_VENTANA, timeout=30)
            r2 = correr_abrir(extra)
            e1 = correr_abrir(["estado"]).stdout.strip()
            r3 = correr_abrir(extra)                                  # otra vez: no abre una segunda
            t = time.time()
            r4 = correr_abrir(["cerrar"])
            seg = round(time.time() - t, 1)
            time.sleep(2)
            cuelga = [x for x in colgados(tmp) if x.lower().startswith("msedgewebview2")]
            r5 = correr_abrir(["apagar"])
            e2 = correr_abrir(["estado"]).stdout.strip()
            ok = (r2.returncode == 0 and "prendido · abierto" in e1 and "ya está abierto" in r3.stdout and r4.returncode == 0
                  and "cerrado." in r4.stdout and not cuelga and "apagado · cerrado" in e2 and
                  not os.path.exists(os.path.join(_estado_de(env["USERPROFILE"]), "escritorio", "app.pid")))
            anotar("abrir_y_cerrar", ok, "%s · segunda vez: %s · cerrar: %s en %s s · WebView2 colgados: %d · al final: %s" % (
                e1[:60], r3.stdout.strip()[:40], r4.stdout.strip()[:40], seg, len(cuelga), e2[:50]))
            res["encender_abrio"] = r1.returncode
        if "dos_a_la_vez" in casos:                                  # Greptile 3.2: dos aperturas a la vez, UNA cáscara
            est, procs = os.path.join(tmp, "estado-dos"), []
            for i in (1, 2):
                d = os.path.join(ev, "dos_a_la_vez_%d" % i)
                os.makedirs(d, exist_ok=True)
                err = open(os.path.join(d, "cascara.err"), "ab")
                procs.append((subprocess.Popen(
                    [py(), os.path.join(AQUI, "companero_win.py"), "--evidencia", d, "--datos", datos, "--agente", "lumen",
                     "--estado", est, "--segundos", "8"] + fant + [una], cwd=RAIZ, env=env, stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL, stderr=err, creationflags=SIN_VENTANA), err))
            salidas = []
            for p_, err in procs:
                try:
                    salidas.append(str(p_.wait(timeout=90)))
                except subprocess.TimeoutExpired:
                    p_.kill()
                    salidas.append("colgada")
                err.close()
            queda = os.path.exists(os.path.join(est, "app.pid"))
            anotar("dos_a_la_vez", sorted(salidas) == ["0", "3"] and not queda,
                   "salidas %s (una abre; la otra ve el candado y sale con 3) · app.pid al final: %s" % (
                       ", ".join(salidas), "se quedó" if queda else "quitado"))
        if "fichas" in casos:                                        # F1: las fichas junto al nido (pantallas de mentira)
            d = cascara("fichas", fant + [una, "--guion", "fichas"], tope=170)
            ch = d.get("chequeo") or {}
            anotar("fichas", d.get("ok"), "%d de %d · %s%s" % (sum(1 for v in ch.values() if v), len(ch),
                   ", ".join(k for k, v in ch.items() if not v) or "todo",
                   (" · " + d["fallo"]) if d.get("fallo") else ""))
        if "encargo" in casos:                                       # F2: la propuesta de encargo, en su ficha
            d = cascara("encargo", fant + [una, "--guion", "encargo"])
            ch = d.get("chequeo") or {}
            anotar("encargo", d.get("ok"), "%d de %d · %s · casilla: %s%s" % (
                sum(1 for v in ch.values() if v), len(ch), ", ".join(k for k, v in ch.items() if not v) or "todo",
                "sí" if d.get("casilla") else "no (su motor se acota)", (" · " + d["fallo"]) if d.get("fallo") else ""))
        if "aspecto" in casos:                                       # cómo se ve: fotos de su página con su región
            d = cascara("aspecto", fant + [una, "--guion", "aspecto"])
            anotar("aspecto", d.get("ok"), "%d fotos · fuente %s" % (len(d.get("fotos") or {}), (
                (d.get("aspecto") or {}).get("a2_minichat") or {}).get("fuente", "?")[:60]))
        for nombre in ("pizarra", "encargar_agente"):                # F3: lo pide escritorio/manos_mcp.py por el puerto
            if nombre in casos:
                d = cascara(nombre, fant + [una, "--guion", nombre], tope=200)
                ch = d.get("chequeo") or {}
                anotar(nombre, d.get("ok"), "%d de %d · %s%s" % (sum(1 for v in ch.values() if v), len(ch),
                       ", ".join(k for k, v in ch.items() if not v) or "todo",
                       (" · " + d["fallo"]) if d.get("fallo") else ""))
        for nombre in ("grande", "grande_reabre"):                   # F2: la ventana grande (y otra vez, ya recordada)
            if nombre in casos:
                d = cascara(nombre, fant + [una, "--guion", nombre], tope=170)
                ch = d.get("chequeo") or {}
                anotar(nombre, d.get("ok"), "%d de %d · %s%s" % (sum(1 for v in ch.values() if v), len(ch),
                       ", ".join(k for k, v in ch.items() if not v) or "todo",
                       (" · " + d["fallo"]) if d.get("fallo") else ""))
        if "visible" in casos:                                       # F1: visible.json (el hub) y el atajo
            d = cascara("visible", fant + [una, "--guion", "visible", "--estado", os.path.join(tmp, "estado-visible")])
            ch = d.get("chequeo") or {}
            anotar("visible", d.get("ok"), "%d de %d · %s%s" % (sum(1 for v in ch.values() if v), len(ch),
                   ", ".join(k for k, v in ch.items() if not v) or "todo",
                   (" · " + d["fallo"]) if d.get("fallo") else ""))
        if "ruta_con_acentos" in casos:                              # F1: la página en una carpeta con «ñ» y acentos
            carpeta = os.path.join(tmp, CON_ACENTOS)
            os.makedirs(carpeta, exist_ok=True)
            shutil.copyfile(os.path.join(ESCRITORIO, "web", "monito.html"), os.path.join(carpeta, "monito.html"))
            d = cascara("ruta_con_acentos", fant + [una, "--guion", "reposo", "--html", os.path.join(carpeta, "monito.html")])
            dire = next((p for p in d.get("pasos", []) if p.get("paso") == "direccion"), {})
            lista = any(p.get("paso") == "burbuja_lista" for p in d.get("pasos", []))
            anotar("ruta_con_acentos", d.get("ok") and lista and dire.get("virtual"),
                   "«%s» → %s · la burbuja %s" % (CON_ACENTOS, dire.get("url"), "cargó" if lista else "NO cargó"))
        if "telon" in casos:                                         # SE VE: un cuadrito verde de 160×170, ~2 s
            t0 = time.strftime("%H:%M:%S")
            d = cascara("telon", ["--fantasma", "--tamano", "160,170", "--guion", "telon"])
            res["visible"].append("cuadrito verde de 160×170 con el monito, esquina de abajo a la derecha, de %s a %s"
                                  % (t0, time.strftime("%H:%M:%S")))
            p = (d.get("telon") or {}).get("puntos") or {}
            anotar("telon", d.get("ok"), "centro del nido: clic para %s · esquina redonda: %s, clic para %s" % (
                (p.get("centro_del_nido") or {}).get("clic_para"), (p.get("esquina_redonda_del_nido") or {}).get("color"),
                (p.get("esquina_redonda_del_nido") or {}).get("clic_para")))
        if "bandeja" in casos:                                       # SE VE: el icono junto al reloj, ~2 s
            t0 = time.strftime("%H:%M:%S")
            d = cascara("bandeja", fant + [una, "--guion", "bandeja"])
            res["visible"].append("icono junto al reloj, de %s a %s" % (t0, time.strftime("%H:%M:%S")))
            anotar("bandeja", d.get("ok"), "Windows aceptó el icono: %s · lo quitó: %s" % (
                (d.get("icono") or {}).get("puesto"), (d.get("icono") or {}).get("quitado")))
    except Exception as e:                                           # que afuera siempre sepa qué pasó
        res["fallo"] = "%s: %s" % (type(e).__name__, e)
    finally:
        if pag:
            pag.kill()
        log.close()
        with open(os.path.join(ev, "visible.log"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(res["visible"]) + "\n")
        with open(os.path.join(tmp, "hecho.json"), "w", encoding="utf-8") as fh:
            json.dump(res, fh, ensure_ascii=False)
    return 0


def main(argv):
    try:                                                             # (por SSH la salida es un tubo: cp1252 no tiene «→»)
        sys.path.insert(0, RAIZ)
        import _utf8
        _utf8.harden()
    except ImportError:
        pass
    if os.name != "nt":
        sys.stderr.write("Esto corre en la PC (Windows). Lo que se prueba sin Windows: tests/test_escritorio_win.py\n")
        return 2
    if argv[:1] == ["--dentro"] and len(argv) == 2:
        try:
            return dentro(argv[1])
        except BaseException as e:                                   # sin consola: que quede escrito por qué no arrancó
            import traceback
            with open(os.path.join(argv[1], "hecho.json"), "w", encoding="utf-8") as fh:
                json.dump({"casos": {}, "fallo": "la parte de adentro reventó: " + traceback.format_exc()[-1500:]}, fh)
            return 1
    op = {"casos": list(CASOS), "salida": ""}
    i = 0
    while i < len(argv):
        if argv[i] == "--visible":
            op["casos"] += list(VISIBLES)
        elif argv[i] == "--salida" and i + 1 < len(argv):
            i += 1
            op["salida"] = os.path.abspath(argv[i])
        elif argv[i] == "--solo" and i + 1 < len(argv):
            i += 1
            op["casos"] = [c for c in argv[i].split(",") if c in CASOS + VISIBLES]
        else:
            print(__doc__)
            return 2
        i += 1
    return afuera(op)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
