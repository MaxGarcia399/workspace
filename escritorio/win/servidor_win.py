#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/servidor_win — el puerto local de las manos de Workspace Compañero en Windows (F3).

Lo mismo que la app de la Mac (escritorio/mac/…/Servidor.swift; HTTP, Candado y CandadoPizarra en Logica.swift y
LogicaPizarra.swift) para la cáscara de Windows (escritorio/win/companero_win.py):

  · HTTP mínimo SOLO en 127.0.0.1 (nunca en otra interfaz), puerto al azar y una ficha (token) al azar que se anotan en
    <estado de Workspace>/escritorio/manos.json (lo lee escritorio/manos_mcp.py; está en lo prohibido de leer para los
    agentes: arquitectura/paquete/lanzador/prohibidos.py). Sin la ficha correcta, con otro Host o desde una página web
    (Origin), no pasa nada.
  · Aunque traiga la ficha, `encargar` y `pizarra` solo pasan con el turno del escritorio abierto (el que salió de la
    burbuja: el puente le da un id; la cáscara lo anota en turno.json y manos_mcp lo trae en su pedido) y solo si quien
    llama es el servidor de las manos (escritorio/manos_mcp.py): el pid DUEÑO de la conexión, comprobado en la tabla
    TCP de Windows (GetExtendedTcpTable), no lo que dice el pedido, y su línea de comando. `salud` no pide turno.
  · Cada conexión en su hilo; lo que pide se atiende en el hilo de la ventana (la cáscara) y la respuesta vuelve aquí.

Lo de arriba de `Servidor` es pura cuenta: corre y se prueba también en la Mac (tests/test_escritorio_win_pizarra.py).
Quién llama (la tabla TCP y la línea de comando de un proceso), solo en Windows. Stdlib."""
import hmac
import json
import os
import secrets
import socket
import threading
import time

#: Solo esta máquina.
HOST = "127.0.0.1"
TOPE_CUERPO = 256 * 1024
TOPE_CABECERA = 16 * 1024
#: Una conexión no se queda colgada (la Mac: 120 s); lo más que espera una respuesta de la cáscara (encargar espera tu
#: decisión hasta 70 s, como Entregas.espera en la Mac).
TOPE_CONEXION = 125.0
#: Un turno no se queda abierto para siempre (si el puente no avisó que terminó): Candado.tope en la Mac.
TOPE_TURNO = 15 * 60
#: Lo que necesita el turno abierto y venir de las manos (Candado.conTurno sin las manos de pantalla, y la pizarra).
CON_TURNO = ("encargar", "pizarra")
#: Lo que esta cáscara sabe hacer (su «salud»; la Mac: Manos.herramientas sin las manos de pantalla ni las de trabajo).
HERRAMIENTAS = ("salud", "encargar", "pizarra")
APP = "CompaneroWindows"

SIN_TURNO = ("Nadie me llamó: el monito solo atiende mientras el socio te habla desde su burbuja. Vuelve a intentarlo "
             "cuando te escriba desde ahí.")
OTRO_TURNO = "Este pedido no es del turno que está abierto en el monito (¿viene de otra conversación?). No miro."
SOLO_MANOS = "Solo las manos del monito (su servidor MCP) pueden pedirle esto a la app."
FRASES = {200: "OK", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found",
          405: "Method Not Allowed", 413: "Payload Too Large", 431: "Request Header Fields Too Large",
          500: "Internal Server Error", 501: "Not Implemented", 503: "Service Unavailable", 504: "Gateway Timeout"}


# ── HTTP (HTTP en Logica.swift) ──
class Pedido:
    __slots__ = ("metodo", "ruta", "cabeceras", "cuerpo")

    def __init__(self, metodo, ruta, cabeceras, cuerpo):
        self.metodo, self.ruta, self.cabeceras, self.cuerpo = metodo, ruta, cabeceras, cuerpo


def leer(datos):
    """Lo recibido hasta ahora → ("falta", None) | ("malo", código) | ("listo", Pedido)."""
    fin = datos.find(b"\r\n\r\n")
    if fin < 0:
        return ("malo", 431) if len(datos) > TOPE_CABECERA else ("falta", None)
    try:
        cab = datos[:fin].decode("utf-8")
    except UnicodeDecodeError:
        return "malo", 400
    lineas = cab.split("\r\n")
    primera = lineas[0].split(" ")
    if len(primera) != 3 or not primera[2].startswith("HTTP/1."):
        return "malo", 400
    cabeceras = {}
    for l in lineas[1:]:
        if not l:
            continue
        if ":" not in l:
            return "malo", 400
        k, v = l.split(":", 1)
        cabeceras[k.strip().lower()] = v.strip()
    if "transfer-encoding" in cabeceras:
        return "malo", 501
    try:
        largo = int(cabeceras.get("content-length", "0"))
    except ValueError:
        return "malo", 400
    if largo < 0:
        return "malo", 400
    if largo > TOPE_CUERPO:
        return "malo", 413
    inicio = fin + 4
    if len(datos) - inicio < largo:
        return "falta", None
    ruta = primera[1].split("?", 1)[0] or "/"
    return "listo", Pedido(primera[0], ruta, cabeceras, datos[inicio:inicio + largo])


def igual(a, b):
    """Sin cortar en la primera diferencia (que el tiempo no diga cuánto se acertó); vacío nunca vale."""
    a, b = str(a or ""), str(b or "")
    return bool(a) and hmac.compare_digest(a.encode("utf-8"), b.encode("utf-8"))


def revisar(p, token, puerto):
    """None si el pedido puede pasar; si no, el código HTTP. Solo de esta máquina (Host 127.0.0.1/localhost con el
    puerto), nunca desde una página web (con Origin), y con la ficha (token) de manos.json."""
    host = p.cabeceras.get("host", "").lower()
    if host not in ("127.0.0.1:%d" % puerto, "localhost:%d" % puerto):
        return 403
    if "origin" in p.cabeceras:
        return 403
    auth = p.cabeceras.get("authorization", "")
    if not auth.startswith("Bearer ") or not igual(auth[7:], token):
        return 401
    return None


def respuesta(codigo, cuerpo):
    d = json.dumps(cuerpo, ensure_ascii=False).encode("utf-8")
    cab = ("HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\n"
           "Cache-Control: no-store\r\nConnection: close\r\n\r\n" % (codigo, FRASES.get(codigo, "Error"), len(d)))
    return cab.encode("ascii") + d


# ── quién llama y el candado del turno ──
class Llamador:
    """Lo que dice el pedido (su turno, su pid) y lo que se comprobó (el pid dueño de la conexión y su comando)."""
    __slots__ = ("turno", "pid_dicho", "puerto_del_otro", "pid", "proceso", "comando")

    def __init__(self, turno=None, pid_dicho=None, puerto_del_otro=0, pid=None, proceso="", comando=""):
        self.turno, self.pid_dicho, self.puerto_del_otro = turno, pid_dicho, puerto_del_otro
        self.pid, self.proceso, self.comando = pid, proceso, comando

    def json(self):
        return {"pid": self.pid if self.pid is not None else -1, "proceso": self.proceso, "comando": self.comando[:300]}


class Turno:
    """El turno del escritorio que está abierto (lo abre el puente: {"t": "turno", "abierto": true, "id", "agente"})."""
    __slots__ = ("id", "desde", "agente")

    def __init__(self, id, agente, desde):
        self.id, self.agente, self.desde = id, agente, desde


def revisar_turno(turno, pedido, ahora):
    """El turno abierto y su id (Candado.turno): None si vale; si no, la frase para el agente."""
    if turno is None or ahora - turno.desde >= TOPE_TURNO:
        return SIN_TURNO
    if not pedido or not igual(pedido, turno.id):
        return OTRO_TURNO
    return None


def candado(nombre, turno, quien, ahora):
    """Lo que necesita turno (CON_TURNO) solo pasa dentro del turno abierto, con su id, y solo si lo pide el servidor de
    las manos (el pid dueño de la conexión, comprobado, corre escritorio/manos_mcp.py). → None o la frase."""
    if nombre not in CON_TURNO:
        return None
    porque = revisar_turno(turno, quien.turno, ahora)
    if porque:
        return porque
    if quien.pid is None or "manos_mcp" not in (quien.comando or ""):
        return SOLO_MANOS
    return None


def pid_de_conexion(filas, puerto_del_otro, nuestro, pista=None):
    """El pid que tiene la conexión TCP con puerto local `puerto_del_otro` hacia nuestro puerto `nuestro`, en esta
    máquina (Quien.pid en la Mac). `filas`: [(ip local, puerto local, ip remota, puerto remoto, pid)] (la tabla TCP).
    Primero mira la pista (el pid que dice el pedido); si no cuadra, el que la tabla diga. → pid o None."""
    if not puerto_del_otro or not nuestro:
        return None
    hallados = [f[4] for f in filas or ()
                if len(f) == 5 and f[1] == puerto_del_otro and f[3] == nuestro and _local(f[0]) and _local(f[2])
                and isinstance(f[4], int) and f[4] > 0]
    if pista and pista in hallados:
        return pista
    return hallados[0] if hallados else None


def _local(ip):
    return isinstance(ip, str) and (ip.startswith("127.") or ip == "::1")


# ── manos.json y turno.json (los lee escritorio/manos_mcp.py) ──
def _escribir(ruta, d):
    import atomico
    atomico.escribir(ruta, json.dumps(d, ensure_ascii=False, sort_keys=True))
    try:
        os.chmod(ruta, 0o600)
    except OSError:
        pass


def anotar_manos(carpeta, puerto, token, pid=None):
    """<carpeta>/manos.json: el puerto y la ficha (sin «actuar»: en Windows no hay manos de trabajo). → la ruta."""
    os.makedirs(carpeta, exist_ok=True)
    ruta = os.path.join(carpeta, "manos.json")
    _escribir(ruta, {"version": 1, "puerto": int(puerto), "token": token, "pid": int(pid or os.getpid()), "app": APP,
                     "host": HOST})
    return ruta


def _nuestro(ruta, pid):
    try:
        with open(ruta, encoding="utf-8") as fh:
            return (json.load(fh) or {}).get("pid") == int(pid or os.getpid())
    except (OSError, ValueError, AttributeError, TypeError):
        return False


def borrar_manos(carpeta, pid=None):
    """Lo borra al cerrar, solo si sigue siendo el nuestro."""
    ruta = os.path.join(carpeta, "manos.json")
    if _nuestro(ruta, pid):
        try:
            os.remove(ruta)
        except OSError:
            pass


def anotar_turno(carpeta, id, agente, pid=None):
    os.makedirs(carpeta, exist_ok=True)
    ruta = os.path.join(carpeta, "turno.json")
    _escribir(ruta, {"version": 1, "id": id, "agente": agente, "pid": int(pid or os.getpid())})
    return ruta


def borrar_turno(carpeta, pid=None):
    """El turno terminó: turno.json se va (si es nuestro; sin pid, el que esté)."""
    ruta = os.path.join(carpeta, "turno.json")
    if pid is not None and os.path.exists(ruta) and not _nuestro(ruta, pid):
        return
    try:
        os.remove(ruta)
    except OSError:
        pass


# ── el servidor ──
class _Respuesta:
    """La respuesta que da la cáscara (desde su hilo): la primera vale; el hilo de la conexión la manda."""

    def __init__(self):
        self.listo = threading.Event()
        self.codigo, self.cuerpo = 503, {"ok": False, "error": "el monito no está listo"}

    def __call__(self, codigo, cuerpo):
        if self.listo.is_set():
            return
        self.codigo, self.cuerpo = int(codigo), cuerpo if isinstance(cuerpo, dict) else {"ok": False}
        self.listo.set()


class Servidor:
    """El puerto de las manos. `al_pedido(nombre, args, quien, responder)`: lo llama el hilo de cada conexión con lo que
    ya pasó Host, Origin y la ficha; la cáscara lo atiende en SU hilo y contesta con `responder(código, cuerpo)` (la
    primera vale; si no contesta en TOPE_CONEXION, la conexión se cierra con 504). `quien_fn(puerto_del_otro,
    nuestro, pista)` → (pid, proceso, comando): de fábrica la tabla TCP de Windows; las pruebas ponen la suya."""

    def __init__(self, al_pedido, quien_fn=None, token=None, tope=TOPE_CONEXION):
        self.al_pedido = al_pedido
        self.quien_fn = quien_fn or quien_llama
        self.token = token or secrets.token_hex(32)
        self.tope = tope
        self.puerto = 0
        self.sock = None
        self.vivo = False

    def arrancar(self):
        """Escucha en 127.0.0.1 y un puerto libre. → el puerto (o 0 si no se pudo)."""
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
                s.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)    # (Windows: nadie más en ese puerto)
            s.bind((HOST, 0))
            s.listen(16)
        except OSError:
            return 0
        self.sock, self.vivo = s, True
        self.puerto = s.getsockname()[1]
        threading.Thread(target=self._aceptar, name="manos-puerto", daemon=True).start()
        return self.puerto

    def parar(self):
        self.vivo = False
        if self.sock:
            try:
                self.sock.close()
            except OSError:
                pass
            self.sock = None

    def _aceptar(self):
        while self.vivo:
            try:
                c, otro = self.sock.accept()
            except OSError:
                return
            threading.Thread(target=self._conexion, args=(c, otro), name="manos-conexion", daemon=True).start()

    def _conexion(self, c, otro):
        try:
            if not _local(otro[0]):                       # (solo escucha en 127.0.0.1; y aun así)
                return
            c.settimeout(10)
            datos, fin = b"", time.monotonic() + 10
            while True:
                que, p = leer(datos)
                if que != "falta":
                    break
                if time.monotonic() > fin:
                    return
                trozo = c.recv(64 * 1024)
                if not trozo:
                    return
                datos += trozo
            if que == "malo":
                c.sendall(respuesta(p, {"ok": False, "error": "pedido inválido"}))
                return
            codigo, cuerpo = self._despachar(p, otro[1])
            c.sendall(respuesta(codigo, cuerpo))
        except OSError:
            pass
        finally:
            try:
                c.close()
            except OSError:
                pass

    def _despachar(self, p, puerto_del_otro):
        codigo = revisar(p, self.token, self.puerto)
        if codigo:
            return codigo, {"ok": False, "error": "falta la ficha de manos.json" if codigo == 401 else "solo desde esta máquina"}
        if not p.ruta.startswith("/v1/"):
            return 404, {"ok": False, "error": "no existe"}
        nombre = p.ruta[4:]
        args = {}
        if p.cuerpo:
            try:
                args = json.loads(p.cuerpo.decode("utf-8"))
            except (UnicodeDecodeError, ValueError):
                args = None
            if not isinstance(args, dict):
                return 400, {"ok": False, "error": "el cuerpo no es un objeto JSON"}
        if p.metodo != "POST" and not (p.metodo == "GET" and nombre == "salud"):
            return 405, {"ok": False, "error": "usa POST"}
        try:
            dicho = int(p.cabeceras.get("x-workspace-pid", ""))
        except ValueError:
            dicho = None
        quien = Llamador(turno=p.cabeceras.get("x-workspace-turno"), pid_dicho=dicho, puerto_del_otro=puerto_del_otro)
        try:
            quien.pid, quien.proceso, quien.comando = self.quien_fn(puerto_del_otro, self.puerto, dicho)
        except Exception:
            quien.pid, quien.proceso, quien.comando = None, "", ""
        r = _Respuesta()
        try:
            self.al_pedido(nombre, args, quien, r)
        except Exception:
            r(500, {"ok": False, "error": "el monito no pudo atenderlo"})
        if not r.listo.wait(self.tope):
            return 504, {"ok": False, "error": "el monito no contestó a tiempo"}
        return r.codigo, r.cuerpo


# ── quién llama (solo Windows: la tabla TCP y la línea de comando de un proceso, sin permisos de más) ──
def filas_tcp():
    """Las conexiones TCP (IPv4) de esta máquina con su dueño: [(ip local, puerto local, ip remota, puerto remoto, pid)]
    (GetExtendedTcpTable, TCP_TABLE_OWNER_PID_CONNECTIONS; no pide permisos)."""
    import ctypes as C
    from ctypes import wintypes as W
    ip = C.WinDLL("iphlpapi")
    f = ip.GetExtendedTcpTable
    f.argtypes = [C.c_void_p, C.POINTER(W.DWORD), W.BOOL, W.ULONG, C.c_int, W.ULONG]
    f.restype = W.DWORD
    tam = W.DWORD(0)
    f(None, C.byref(tam), False, 2, 4, 0)                    # AF_INET, TCP_TABLE_OWNER_PID_CONNECTIONS
    for _ in range(4):
        buf = C.create_string_buffer(tam.value + 4096)
        tam = W.DWORD(len(buf))
        r = f(buf, C.byref(tam), False, 2, 4, 0)
        if r == 0:
            break
        if r != 122:                                         # ERROR_INSUFFICIENT_BUFFER: otra vez, más grande
            return []
    else:
        return []
    n = C.cast(buf, C.POINTER(W.DWORD))[0]
    filas = (W.DWORD * (6 * n)).from_buffer_copy(buf.raw[4:4 + 24 * n])

    def ip4(v):
        return "%d.%d.%d.%d" % (v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >> 24) & 255)

    def puerto(v):
        return ((v & 0xFF) << 8) | ((v >> 8) & 0xFF)
    out = []
    for i in range(n):
        _estado, la, lp, ra, rp, pid = filas[6 * i:6 * i + 6]
        out.append((ip4(la), puerto(lp), ip4(ra), puerto(rp), int(pid)))
    return out


def comando_de(pid):
    """La línea de comando de un proceso (para saber si es escritorio/manos_mcp.py), o ''. NtQueryInformationProcess con
    ProcessCommandLineInformation (Windows 8.1 o más nuevo; lo de este mismo usuario no pide permisos de más)."""
    import ctypes as C
    from ctypes import wintypes as W
    k32 = C.WinDLL("kernel32", use_last_error=True)
    k32.OpenProcess.restype = W.HANDLE
    k32.OpenProcess.argtypes = [W.DWORD, W.BOOL, W.DWORD]
    k32.CloseHandle.argtypes = [W.HANDLE]
    nt = C.WinDLL("ntdll")
    nt.NtQueryInformationProcess.argtypes = [W.HANDLE, C.c_int, C.c_void_p, W.ULONG, C.POINTER(W.ULONG)]
    nt.NtQueryInformationProcess.restype = C.c_long
    h = k32.OpenProcess(0x1000, False, int(pid))              # PROCESS_QUERY_LIMITED_INFORMATION
    if not h:
        return ""
    try:
        largo = W.ULONG(0)
        nt.NtQueryInformationProcess(h, 60, None, 0, C.byref(largo))
        if not largo.value or largo.value > 1 << 20:
            return ""
        buf = C.create_string_buffer(largo.value)
        if nt.NtQueryInformationProcess(h, 60, buf, largo, C.byref(largo)) != 0:
            return ""

        class UNICODE_STRING(C.Structure):
            _fields_ = [("Length", W.USHORT), ("MaximumLength", W.USHORT), ("Buffer", C.c_void_p)]
        u = UNICODE_STRING.from_buffer(buf)
        if not u.Buffer or not u.Length:
            return ""
        return C.wstring_at(u.Buffer, u.Length // 2)[:2000]
    finally:
        k32.CloseHandle(h)


def nombre_de(pid):
    """El ejecutable de un proceso («python.exe»), o ''."""
    import ctypes as C
    from ctypes import wintypes as W
    k32 = C.WinDLL("kernel32", use_last_error=True)
    k32.OpenProcess.restype = W.HANDLE
    k32.OpenProcess.argtypes = [W.DWORD, W.BOOL, W.DWORD]
    k32.QueryFullProcessImageNameW.argtypes = [W.HANDLE, W.DWORD, W.LPWSTR, C.POINTER(W.DWORD)]
    k32.CloseHandle.argtypes = [W.HANDLE]
    h = k32.OpenProcess(0x1000, False, int(pid))
    if not h:
        return ""
    try:
        b = C.create_unicode_buffer(1024)
        n = W.DWORD(1024)
        return os.path.basename(b.value) if k32.QueryFullProcessImageNameW(h, 0, b, C.byref(n)) else ""
    finally:
        k32.CloseHandle(h)


def quien_llama(puerto_del_otro, nuestro, pista=None):
    """→ (pid, proceso, comando) del dueño de la conexión, comprobado en la tabla TCP (nunca lo que dice el pedido)."""
    pid = pid_de_conexion(filas_tcp(), puerto_del_otro, nuestro, pista)
    if pid is None or pid == os.getpid():
        return None, "", ""
    return pid, nombre_de(pid), comando_de(pid)
