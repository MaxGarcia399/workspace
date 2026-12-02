#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/w32 — lo que la cáscara de Windows le pide al sistema, por ctypes (sin instalar nada).

  · COM a mano: llamar un método por su número en la tabla (`com`) y un objeto mínimo para que WebView2 nos avise (`Oido`).
  · El WebView2 que ya trae Windows, hallado por el registro (`motor_webview2`): sin SDK ni WebView2Loader.dll.
  · Ventanas, regiones, pantallas con su escala, el icono junto al reloj y su menú.
  · Para las pruebas: las ventanas de este proceso, una foto de un rectángulo PROPIO de la pantalla y PNG sin Pillow.
Solo se importa en Windows. Stdlib."""
import ctypes as C
import os
import sys
import threading
import time
from ctypes import wintypes as W

CLIENTE_WEBVIEW2 = "{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
LLAVE = 0x00030201                          # el color llave de --capa (COLORREF: casi negro, no se usa en la burbuja)

HRESULT = C.c_long
E_NOINTERFACE = -2147467262
WM_DESTROY, WM_TIMER, WM_HOTKEY, WM_APP = 0x0002, 0x0113, 0x0312, 0x8000
WM_PUENTE = WM_APP + 1
WS_POPUP = 0x80000000
WS_EX_TOPMOST, WS_EX_TOOLWINDOW, WS_EX_LAYERED, WS_EX_NOACTIVATE = 0x8, 0x80, 0x80000, 0x08000000
SW_SHOWNOACTIVATE = 4
LRESULT = C.c_ssize_t


class GUID(C.Structure):
    _fields_ = [("d1", C.c_ulong), ("d2", C.c_ushort), ("d3", C.c_ushort), ("d4", C.c_ubyte * 8)]


def guid(s):
    g = GUID()
    C.oledll.ole32.CLSIDFromString(C.c_wchar_p("{%s}" % s.strip("{}")), C.byref(g))
    return g


def igual(a, b):
    return bytes(a) == bytes(b)


class RECT(C.Structure):
    _fields_ = [("left", C.c_long), ("top", C.c_long), ("right", C.c_long), ("bottom", C.c_long)]


class COLOR(C.Structure):                    # COREWEBVIEW2_COLOR
    _fields_ = [("A", C.c_ubyte), ("R", C.c_ubyte), ("G", C.c_ubyte), ("B", C.c_ubyte)]


class MONITORINFO(C.Structure):
    _fields_ = [("cbSize", C.c_ulong), ("rcMonitor", RECT), ("rcWork", RECT), ("dwFlags", C.c_ulong)]


IID_IUnknown = "00000000-0000-0000-C000-000000000046"
IID_EnvHecho = "4E8A3389-C9D8-4BD2-B6B5-124FEE6CC14D"
IID_CtrlHecho = "6C4819F3-C9B7-4260-8127-C9F5BDE7F68C"
IID_Mensaje = "57213F19-00E6-49FA-8E07-898EA01ECBD2"
IID_ScriptHecho = "49511172-CC67-4BCA-9923-137112F4C4CC"
IID_CDPHecho = "5C4889F0-5EF6-4C5A-952C-D8F1B92D0574"
IID_NavInicio = "9ADBE429-F36D-432B-9DDC-F8881FBD76E3"
IID_Controller2 = "C979903E-D4CA-4228-92EB-47EE3FA96EAB"

_LOG = None
_CERROJO = threading.Lock()


def abrir_log(ruta):
    global _LOG
    _LOG = open(ruta, "a", encoding="utf-8")


def anotar(s):
    linea = "%s %s" % (time.strftime("%H:%M:%S"), s)
    with _CERROJO:
        if _LOG:
            _LOG.write(linea + "\n")
            _LOG.flush()
        else:
            sys.stderr.write(linea + "\n")


def com(ptr, indice, *argtypes, res=HRESULT):
    """El método número `indice` de la tabla de un objeto COM."""
    vt = C.cast(ptr, C.POINTER(C.POINTER(C.c_void_p)))[0]
    f = C.WINFUNCTYPE(res, C.c_void_p, *argtypes)(vt[indice])
    return lambda *a: f(ptr, *a)


def retener(ptr):
    com(ptr, 1, res=C.c_ulong)()
    return ptr


_VIVOS = []


class Oido:
    """Un objeto COM mínimo (IUnknown + Invoke) para que WebView2 nos avise: su tabla de funciones, hecha a mano."""

    def __init__(self, iid, argtypes, fn, nombre=""):
        self.iid, self.fn, self.nombre, self.refs = guid(iid), fn, nombre, 1
        self._f = (C.WINFUNCTYPE(HRESULT, C.c_void_p, C.POINTER(GUID), C.POINTER(C.c_void_p))(self._qi),
                   C.WINFUNCTYPE(C.c_ulong, C.c_void_p)(self._mas),
                   C.WINFUNCTYPE(C.c_ulong, C.c_void_p)(self._menos),
                   C.WINFUNCTYPE(HRESULT, C.c_void_p, *argtypes)(self._invoke))
        self.vt = (C.c_void_p * 4)(*[C.cast(f, C.c_void_p) for f in self._f])
        self.obj = C.c_void_p(C.addressof(self.vt))
        self.ptr = C.addressof(self.obj)
        _VIVOS.append(self)                  # nunca se sueltan: son pocos y viven lo que la ventana

    def _qi(self, this, riid, ppv):
        g = riid.contents
        if igual(g, guid(IID_IUnknown)) or igual(g, self.iid):
            ppv[0] = this
            self.refs += 1
            return 0
        ppv[0] = None
        return E_NOINTERFACE

    def _mas(self, this):
        self.refs += 1
        return self.refs

    def _menos(self, this):
        self.refs = max(1, self.refs - 1)
        return self.refs

    def _invoke(self, this, *a):
        try:
            self.fn(*a)
        except Exception as e:               # nada de excepciones de Python hacia COM
            anotar("✗ %s: %s: %s" % (self.nombre, type(e).__name__, e))
        return 0


def motor_webview2():
    """(versión, ruta de EmbeddedBrowserWebView.dll) del WebView2 instalado, por el registro; o (None, motivo)."""
    import winreg
    lugares = ((winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients" + "\\" + CLIENTE_WEBVIEW2),
               (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\EdgeUpdate\Clients" + "\\" + CLIENTE_WEBVIEW2),
               (winreg.HKEY_CURRENT_USER, r"SOFTWARE\Microsoft\EdgeUpdate\Clients" + "\\" + CLIENTE_WEBVIEW2))
    arq = "x64" if C.sizeof(C.c_void_p) == 8 else "x86"
    for raiz, clave in lugares:
        try:
            with winreg.OpenKey(raiz, clave) as k:
                pv = winreg.QueryValueEx(k, "pv")[0]
                donde = winreg.QueryValueEx(k, "location")[0]
        except OSError:
            continue
        if not pv or pv == "0.0.0.0":
            continue
        dll = os.path.join(donde, pv, "EBWebView", arq, "EmbeddedBrowserWebView.dll")
        if os.path.isfile(dll):
            return pv, dll
    return None, "Windows no trae el WebView2 Runtime (o no lo encuentro en el registro)"


u32 = C.WinDLL("user32", use_last_error=True)
g32 = C.WinDLL("gdi32", use_last_error=True)
k32 = C.WinDLL("kernel32", use_last_error=True)
WNDPROC = C.WINFUNCTYPE(LRESULT, W.HWND, C.c_uint, W.WPARAM, W.LPARAM)


class WNDCLASSEX(C.Structure):
    _fields_ = [("cbSize", C.c_uint), ("style", C.c_uint), ("lpfnWndProc", WNDPROC), ("cbClsExtra", C.c_int),
                ("cbWndExtra", C.c_int), ("hInstance", W.HINSTANCE), ("hIcon", W.HANDLE), ("hCursor", W.HANDLE),
                ("hbrBackground", W.HANDLE), ("lpszMenuName", C.c_wchar_p), ("lpszClassName", C.c_wchar_p),
                ("hIconSm", W.HANDLE)]


u32.DefWindowProcW.argtypes = [W.HWND, C.c_uint, W.WPARAM, W.LPARAM]
u32.DefWindowProcW.restype = LRESULT
u32.CreateWindowExW.argtypes = [C.c_ulong, C.c_wchar_p, C.c_wchar_p, C.c_ulong, C.c_int, C.c_int, C.c_int, C.c_int,
                                W.HWND, W.HANDLE, W.HINSTANCE, C.c_void_p]
u32.CreateWindowExW.restype = W.HWND
u32.RegisterClassExW.argtypes = [C.POINTER(WNDCLASSEX)]
u32.RegisterClassExW.restype = C.c_ushort
u32.ShowWindow.argtypes = [W.HWND, C.c_int]
u32.UpdateWindow.argtypes = [W.HWND]
u32.PostMessageW.argtypes = [W.HWND, C.c_uint, W.WPARAM, W.LPARAM]
u32.SetTimer.argtypes = [W.HWND, C.c_size_t, C.c_uint, C.c_void_p]
u32.GetMessageW.argtypes = [C.POINTER(W.MSG), W.HWND, C.c_uint, C.c_uint]
u32.TranslateMessage.argtypes = [C.POINTER(W.MSG)]
u32.DispatchMessageW.argtypes = [C.POINTER(W.MSG)]
u32.DispatchMessageW.restype = LRESULT
u32.SetWindowRgn.argtypes = [W.HWND, W.HANDLE, C.c_int]
u32.GetWindowRgn.argtypes = [W.HWND, W.HANDLE]
u32.GetWindowLongPtrW.argtypes = [W.HWND, C.c_int]
u32.GetWindowLongPtrW.restype = C.c_ssize_t
u32.GetWindowRect.argtypes = [W.HWND, C.POINTER(RECT)]
u32.SetLayeredWindowAttributes.argtypes = [W.HWND, C.c_ulong, C.c_ubyte, C.c_ulong]
u32.RegisterHotKey.argtypes = [W.HWND, C.c_int, C.c_uint, C.c_uint]
u32.UnregisterHotKey.argtypes = [W.HWND, C.c_int]
u32.DestroyWindow.argtypes = [W.HWND]
u32.SetWindowPos.argtypes = [W.HWND, W.HWND, C.c_int, C.c_int, C.c_int, C.c_int, C.c_uint]
u32.IsWindowVisible.argtypes = [W.HWND]
u32.GetForegroundWindow.restype = W.HWND
u32.GetDpiForWindow.argtypes = [W.HWND]
u32.MonitorFromPoint.argtypes = [W.POINT, C.c_ulong]
u32.MonitorFromPoint.restype = W.HANDLE
u32.GetMonitorInfoW.argtypes = [W.HANDLE, C.POINTER(MONITORINFO)]
u32.GetWindowThreadProcessId.argtypes = [W.HWND, C.POINTER(C.c_ulong)]
u32.GetClassNameW.argtypes = [W.HWND, C.c_wchar_p, C.c_int]
u32.GetWindowTextW.argtypes = [W.HWND, C.c_wchar_p, C.c_int]
g32.CreateRectRgn.argtypes = [C.c_int] * 4
g32.CreateRectRgn.restype = W.HANDLE
g32.CreateRoundRectRgn.argtypes = [C.c_int] * 6
g32.CreateRoundRectRgn.restype = W.HANDLE
g32.CreateEllipticRgn.argtypes = [C.c_int] * 4
g32.CreateEllipticRgn.restype = W.HANDLE
g32.CombineRgn.argtypes = [W.HANDLE, W.HANDLE, W.HANDLE, C.c_int]
g32.DeleteObject.argtypes = [W.HANDLE]
g32.GetRgnBox.argtypes = [W.HANDLE, C.POINTER(RECT)]
g32.CreateSolidBrush.argtypes = [C.c_ulong]
g32.CreateSolidBrush.restype = W.HANDLE
u32.GetDC.argtypes = [W.HWND]
u32.GetDC.restype = W.HANDLE
u32.ReleaseDC.argtypes = [W.HWND, W.HANDLE]
u32.WindowFromPoint.argtypes = [W.POINT]
u32.WindowFromPoint.restype = W.HWND
u32.GetAncestor.argtypes = [W.HWND, C.c_uint]
u32.GetAncestor.restype = W.HWND
g32.CreateCompatibleDC.argtypes = [W.HANDLE]
g32.CreateCompatibleDC.restype = W.HANDLE
g32.CreateCompatibleBitmap.argtypes = [W.HANDLE, C.c_int, C.c_int]
g32.CreateCompatibleBitmap.restype = W.HANDLE
g32.SelectObject.argtypes = [W.HANDLE, W.HANDLE]
g32.SelectObject.restype = W.HANDLE
g32.BitBlt.argtypes = [W.HANDLE, C.c_int, C.c_int, C.c_int, C.c_int, W.HANDLE, C.c_int, C.c_int, C.c_ulong]
g32.GetDIBits.argtypes = [W.HANDLE, W.HANDLE, C.c_uint, C.c_uint, C.c_void_p, C.c_void_p, C.c_uint]
g32.DeleteDC.argtypes = [W.HANDLE]
k32.GetModuleHandleW.argtypes = [C.c_wchar_p]
k32.GetModuleHandleW.restype = W.HINSTANCE


def monitores():
    """Todas las pantallas: su marco, su área de trabajo (sin la barra de tareas) y su escala (1.0 = 100 %)."""
    out = []
    PROC = C.WINFUNCTYPE(C.c_int, W.HANDLE, W.HANDLE, C.POINTER(RECT), W.LPARAM)
    try:
        shcore = C.WinDLL("shcore")
        shcore.GetDpiForMonitor.argtypes = [W.HANDLE, C.c_int, C.POINTER(C.c_uint), C.POINTER(C.c_uint)]
    except OSError:
        shcore = None

    def cada(h, _dc, _r, _l):
        mi = MONITORINFO(cbSize=C.sizeof(MONITORINFO))
        if u32.GetMonitorInfoW(h, C.byref(mi)):
            dx, dy = C.c_uint(96), C.c_uint(96)
            if shcore:
                try:
                    shcore.GetDpiForMonitor(h, 0, C.byref(dx), C.byref(dy))
                except OSError:
                    pass
            out.append({"marco": [mi.rcMonitor.left, mi.rcMonitor.top, mi.rcMonitor.right, mi.rcMonitor.bottom],
                        "trabajo": [mi.rcWork.left, mi.rcWork.top, mi.rcWork.right, mi.rcWork.bottom],
                        "escala": (dx.value or 96) / 96.0, "principal": bool(mi.dwFlags & 1)})
        return 1
    u32.EnumDisplayMonitors.argtypes = [W.HANDLE, C.c_void_p, PROC, W.LPARAM]
    u32.EnumDisplayMonitors(None, None, PROC(cada), 0)
    return out


def mis_ventanas():
    """Las ventanas de arriba de ESTE proceso (EnumWindows): su clase, su título y sus estilos."""
    out, yo = [], os.getpid()
    PROC = C.WINFUNCTYPE(C.c_int, W.HWND, W.LPARAM)

    def cada(h, _l):
        pid = C.c_ulong(0)
        u32.GetWindowThreadProcessId(h, C.byref(pid))
        if pid.value == yo:
            cls, tit, r = C.create_unicode_buffer(128), C.create_unicode_buffer(128), RECT()
            u32.GetClassNameW(h, cls, 128)
            u32.GetWindowTextW(h, tit, 128)
            u32.GetWindowRect(h, C.byref(r))
            ex = u32.GetWindowLongPtrW(h, -20) & 0xFFFFFFFF
            out.append({"clase": cls.value, "titulo": tit.value, "visible": bool(u32.IsWindowVisible(h)),
                        "marco": [r.left, r.top, r.right, r.bottom], "ex": "0x%08X" % ex,
                        "siempre_encima": bool(ex & WS_EX_TOPMOST), "sin_foco": bool(ex & WS_EX_NOACTIVATE),
                        "fuera_de_la_barra": bool(ex & WS_EX_TOOLWINDOW), "por_capas": bool(ex & WS_EX_LAYERED)})
        return 1
    u32.EnumWindows.argtypes = [PROC, W.LPARAM]
    u32.EnumWindows(PROC(cada), 0)
    return out


def png_info(datos):
    """De un PNG: ancho, alto, tipo de color y, si trae transparencia (RGBA de 8 bits), cuántos píxeles son
    transparentes del todo y cuántos opacos. Sin Pillow: zlib y los filtros de PNG a mano."""
    import struct
    import zlib
    if datos[:8] != b"\x89PNG\r\n\x1a\n":
        return {"png": False}
    i, idat, w = 8, b"", {}
    while i < len(datos):
        n, tipo = struct.unpack(">I4s", datos[i:i + 8])
        cuerpo = datos[i + 8:i + 8 + n]
        if tipo == b"IHDR":
            ancho, alto, bits, color = struct.unpack(">IIBB", cuerpo[:10])
            w = {"png": True, "ancho": ancho, "alto": alto, "bits": bits, "color": color}
        elif tipo == b"IDAT":
            idat += cuerpo
        i += 12 + n
    if w.get("color") != 6 or w.get("bits") != 8:
        return w
    crudo, bpp, paso = zlib.decompress(idat), 4, w["ancho"] * 4
    antes, transp, opacos, colores = bytearray(paso), 0, 0, set()
    p = 0
    for _y in range(w["alto"]):
        f = crudo[p]
        fila = bytearray(crudo[p + 1:p + 1 + paso])
        p += 1 + paso
        if f == 1:
            for x in range(bpp, paso):
                fila[x] = (fila[x] + fila[x - bpp]) & 255
        elif f == 2:
            for x in range(paso):
                fila[x] = (fila[x] + antes[x]) & 255
        elif f == 3:
            for x in range(paso):
                fila[x] = (fila[x] + (((fila[x - bpp] if x >= bpp else 0) + antes[x]) >> 1)) & 255
        elif f == 4:
            for x in range(paso):
                a = fila[x - bpp] if x >= bpp else 0
                b = antes[x]
                c = antes[x - bpp] if x >= bpp else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                fila[x] = (fila[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        alfa = fila[3::4]
        transp += alfa.count(0)
        opacos += alfa.count(255)
        if len(colores) < 2000:
            for x in range(0, paso, 4 * 7):
                if fila[x + 3] == 255:
                    colores.add(bytes(fila[x:x + 3]))
        antes = fila
    w.update(transparentes=transp, opacos=opacos, total=w["ancho"] * w["alto"], colores_distintos=len(colores))
    return w


VERDE = 0x0000FF00                           # el telón de --telon (COLORREF)


def capturar(x, y, w, h):
    """Los píxeles de ESE rectángulo de la pantalla (filas de arriba abajo, BGRA). Solo se usa sobre el telón propio."""
    pant = u32.GetDC(None)
    mem = g32.CreateCompatibleDC(pant)
    bmp = g32.CreateCompatibleBitmap(pant, w, h)
    viejo = g32.SelectObject(mem, bmp)
    ok = g32.BitBlt(mem, 0, 0, w, h, pant, x, y, 0x00CC0020 | 0x40000000)    # SRCCOPY | CAPTUREBLT (ventanas por capas)
    cab = (C.c_ubyte * 40)()
    C.memmove(cab, (C.c_uint32 * 3)(40, w, (-h) & 0xFFFFFFFF), 12)
    C.memmove(C.addressof(cab) + 12, (C.c_uint16 * 2)(1, 32), 4)
    datos = (C.c_ubyte * (w * h * 4))()
    g32.SelectObject(mem, viejo)
    g32.GetDIBits(mem, bmp, 0, h, datos, cab, 0)
    g32.DeleteObject(bmp)
    g32.DeleteDC(mem)
    u32.ReleaseDC(None, pant)
    return bool(ok), bytes(datos)


def a_png(bgra, w, h):
    import struct
    import zlib
    filas = b"".join(b"\x00" + bytes(v for i in range(y * w * 4, (y + 1) * w * 4, 4) for v in (bgra[i + 2], bgra[i + 1], bgra[i]))
                     for y in range(h))

    def trozo(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + trozo(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) +
            trozo(b"IDAT", zlib.compress(filas, 6)) + trozo(b"IEND", b""))


# ── más de user32/shell32 (la cáscara de verdad: ratón, foco, icono junto al reloj, menú) ──
IID_Controller3 = "F9614724-5D2B-41DC-AEF7-73D62B51543B"
WM_CLOSE, WM_DISPLAYCHANGE, WM_SETTINGCHANGE, WM_DPICHANGED, WM_COMMAND = 0x0010, 0x007E, 0x001A, 0x02E0, 0x0111
WM_LBUTTONUP, WM_RBUTTONUP = 0x0202, 0x0205
WM_BANDEJA = WM_APP + 2
WS_EX_TRANSPARENT = 0x20
s32 = C.WinDLL("shell32", use_last_error=True)


class NOTIFYICONDATA(C.Structure):
    _fields_ = [("cbSize", C.c_ulong), ("hWnd", W.HWND), ("uID", C.c_uint), ("uFlags", C.c_uint),
                ("uCallbackMessage", C.c_uint), ("hIcon", W.HANDLE), ("szTip", C.c_wchar * 128),
                ("dwState", C.c_ulong), ("dwStateMask", C.c_ulong), ("szInfo", C.c_wchar * 256),
                ("uVersion", C.c_uint), ("szInfoTitle", C.c_wchar * 64), ("dwInfoFlags", C.c_ulong),
                ("guidItem", GUID), ("hBalloonIcon", W.HANDLE)]


class ICONINFO(C.Structure):
    _fields_ = [("fIcon", C.c_int), ("xHotspot", C.c_ulong), ("yHotspot", C.c_ulong), ("hbmMask", W.HANDLE),
                ("hbmColor", W.HANDLE)]


class BITMAPINFOHEADER(C.Structure):
    _fields_ = [("biSize", C.c_uint32), ("biWidth", C.c_int32), ("biHeight", C.c_int32), ("biPlanes", C.c_uint16),
                ("biBitCount", C.c_uint16), ("biCompression", C.c_uint32), ("biSizeImage", C.c_uint32),
                ("biXPelsPerMeter", C.c_int32), ("biYPelsPerMeter", C.c_int32), ("biClrUsed", C.c_uint32),
                ("biClrImportant", C.c_uint32)]


s32.Shell_NotifyIconW.argtypes = [C.c_ulong, C.POINTER(NOTIFYICONDATA)]
u32.GetCursorPos.argtypes = [C.POINTER(W.POINT)]
u32.GetAsyncKeyState.argtypes = [C.c_int]
u32.GetAsyncKeyState.restype = C.c_short
u32.GetSystemMetrics.argtypes = [C.c_int]
u32.SetForegroundWindow.argtypes = [W.HWND]
u32.IsWindow.argtypes = [W.HWND]
# F2 · la ventana grande (escritorio/win/grande_win.py)
u32.GetClientRect.argtypes = [W.HWND, C.POINTER(RECT)]
u32.ClientToScreen.argtypes = [W.HWND, C.POINTER(W.POINT)]
u32.SendMessageW.argtypes = [W.HWND, C.c_uint, W.WPARAM, W.LPARAM]
u32.SendMessageW.restype = LRESULT
u32.IsZoomed.argtypes = [W.HWND]
u32.IsIconic.argtypes = [W.HWND]
u32.LoadCursorW.argtypes = [W.HINSTANCE, C.c_void_p]
u32.LoadCursorW.restype = W.HANDLE
u32.GetWindow.argtypes = [W.HWND, C.c_uint]
u32.GetWindow.restype = W.HWND
u32.FindWindowW.argtypes = [C.c_wchar_p, C.c_wchar_p]
u32.FindWindowW.restype = W.HWND
u32.RegisterWindowMessageW.argtypes = [C.c_wchar_p]
u32.RegisterWindowMessageW.restype = C.c_uint
u32.KillTimer.argtypes = [W.HWND, C.c_size_t]
u32.CreatePopupMenu.restype = W.HANDLE
u32.AppendMenuW.argtypes = [W.HANDLE, C.c_uint, C.c_size_t, C.c_wchar_p]
u32.TrackPopupMenu.argtypes = [W.HANDLE, C.c_uint, C.c_int, C.c_int, C.c_int, W.HWND, C.c_void_p]
u32.DestroyMenu.argtypes = [W.HANDLE]
u32.CreateIconIndirect.argtypes = [C.POINTER(ICONINFO)]
u32.CreateIconIndirect.restype = W.HANDLE
u32.DestroyIcon.argtypes = [W.HANDLE]
g32.CreateDIBSection.argtypes = [W.HANDLE, C.c_void_p, C.c_uint, C.POINTER(C.c_void_p), W.HANDLE, C.c_ulong]
g32.CreateDIBSection.restype = W.HANDLE
g32.CreateBitmap.argtypes = [C.c_int, C.c_int, C.c_uint, C.c_uint, C.c_void_p]
g32.CreateBitmap.restype = W.HANDLE


def raton():
    p = W.POINT()
    u32.GetCursorPos(C.byref(p))
    return (p.x, p.y)


def boton_apretado():
    """¿Sigue apretado el botón principal del ratón? (Solo se lee: nunca se mueve ni se aprieta nada.)"""
    vk = 0x02 if u32.GetSystemMetrics(23) else 0x01                  # SM_SWAPBUTTON: zurdos
    return bool(u32.GetAsyncKeyState(vk) & 0x8000)


def icono_carita(lado=32, color=(0xB7, 0xA6, 0xFF)):
    """El icono de junto al reloj, dibujado aquí (sin archivo .ico): un círculo lavanda con dos ojos."""
    cab = BITMAPINFOHEADER(biSize=C.sizeof(BITMAPINFOHEADER), biWidth=lado, biHeight=-lado, biPlanes=1, biBitCount=32)
    bits = C.c_void_p()
    color_bmp = g32.CreateDIBSection(None, C.byref(cab), 0, C.byref(bits), None, 0)
    px = (C.c_ubyte * (lado * lado * 4)).from_address(bits.value)
    c, r = (lado - 1) / 2.0, lado / 2.0 - 1
    for y in range(lado):
        for x in range(lado):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            a = max(0.0, min(1.0, r - d + 0.5))
            ojo = abs(y - lado * 0.45) < lado * 0.13 and (abs(x - lado * 0.36) < lado * 0.06 or abs(x - lado * 0.64) < lado * 0.06)
            rr, gg, bb = (0x15, 0x15, 0x18) if ojo else color
            i = (y * lado + x) * 4
            px[i], px[i + 1], px[i + 2], px[i + 3] = int(bb * a), int(gg * a), int(rr * a), int(255 * a)
    mascara = g32.CreateBitmap(lado, lado, 1, 1, None)
    ii = ICONINFO(fIcon=1, hbmMask=mascara, hbmColor=color_bmp)
    h = u32.CreateIconIndirect(C.byref(ii))
    g32.DeleteObject(mascara)
    g32.DeleteObject(color_bmp)
    return h


def bandeja(hwnd, accion, icono=None, texto=""):
    """El icono junto al reloj: accion 0 lo pone, 2 lo quita. → True si Windows lo aceptó."""
    d = NOTIFYICONDATA(cbSize=C.sizeof(NOTIFYICONDATA), hWnd=hwnd, uID=1)
    if accion == 0:
        d.uFlags, d.uCallbackMessage, d.hIcon, d.szTip = 0x1 | 0x2 | 0x4, WM_BANDEJA, icono, texto[:127]
    return bool(s32.Shell_NotifyIconW(accion, C.byref(d)))


def menu(hwnd, opciones):
    """Un menú en el ratón (el del icono). opciones: [(número, texto)] ('' = raya). → el número elegido o 0."""
    m = u32.CreatePopupMenu()
    for n, t in opciones:
        u32.AppendMenuW(m, 0x800 if not t else 0, n, t or None)
    x, y = raton()
    u32.SetForegroundWindow(hwnd)                                     # si no, el menú no se cierra al hacer clic fuera
    r = u32.TrackPopupMenu(m, 0x0100 | 0x0080, x, y, 0, hwnd, None)   # TPM_RETURNCMD | TPM_NONOTIFY
    u32.DestroyMenu(m)
    return r


# ── procesos: quién está abierto (os.kill(pid, 0) NO sirve en Windows: manda Ctrl+C). Terminar uno es de abrir_win,
#    con su huella (hora de inicio y programa) comprobada en el mismo handle: Windows reusa los pid ──
k32.OpenProcess.argtypes = [C.c_ulong, C.c_int, C.c_ulong]
k32.OpenProcess.restype = W.HANDLE
k32.GetExitCodeProcess.argtypes = [W.HANDLE, C.POINTER(C.c_ulong)]
k32.CloseHandle.argtypes = [W.HANDLE]


def proceso_vivo(pid):
    h = k32.OpenProcess(0x1000, 0, int(pid))                         # PROCESS_QUERY_LIMITED_INFORMATION
    if not h:
        return False
    codigo = C.c_ulong()
    ok = k32.GetExitCodeProcess(h, C.byref(codigo))
    k32.CloseHandle(h)
    return bool(ok) and codigo.value == 259                           # STILL_ACTIVE


def pid_de_archivo(ruta, vivo=True):
    """El pid anotado en ese archivo (app.pid); con `vivo`, solo si ese proceso sigue corriendo. → pid o 0."""
    try:
        with open(ruta, encoding="utf-8") as fh:
            pid = int(fh.read().strip() or 0)
    except (OSError, ValueError):
        return 0
    return pid if pid > 0 and (not vivo or proceso_vivo(pid)) else 0


def ventana_de(pid, clase):
    """La ventana de arriba de ese proceso con esa clase (la del Compañero), o None."""
    hallada = []
    PROC = C.WINFUNCTYPE(C.c_int, W.HWND, W.LPARAM)

    def cada(h, _l):
        p = C.c_ulong(0)
        u32.GetWindowThreadProcessId(h, C.byref(p))
        if p.value == pid:
            cls = C.create_unicode_buffer(128)
            u32.GetClassNameW(h, cls, 128)
            if cls.value == clase:
                hallada.append(h)
                return 0
        return 1
    u32.EnumWindows.argtypes = [PROC, W.LPARAM]
    u32.EnumWindows(PROC(cada), 0)
    return hallada[0] if hallada else None


def python_con_consola():
    """python.exe (no pythonw.exe): para el puente, que habla por su entrada y su salida."""
    d, n = os.path.split(sys.executable)
    if n.lower() == "pythonw.exe" and os.path.isfile(os.path.join(d, "python.exe")):
        return os.path.join(d, "python.exe")
    return sys.executable


def python_sin_consola():
    """pythonw.exe si está junto a este Python: la cáscara corre sin ventana negra."""
    d, n = os.path.split(sys.executable)
    w = os.path.join(d, "pythonw.exe")
    return w if n.lower() == "python.exe" and os.path.isfile(w) else sys.executable


# ── F1: los ajustes de WebView2, ventanas nuevas y el host virtual (WebView2.h del SDK, tablas verificadas) ──
IID_Settings3 = "FDB5AB74-AF33-4854-84F0-0A631DEB5EBA"
IID_Settings4 = "CB56846C-4168-4D53-B04F-03B6D6796FF2"
IID_Settings5 = "183E7052-1D03-43A0-AB99-98E043B66B39"
IID_VentanaNueva = "D4C185FE-C81C-4989-97AF-2D3FA7AB5651"     # ICoreWebView2NewWindowRequestedEventHandler
IID_WebView2_3 = "A0D6DF20-3B92-416D-AA0C-437A9C727857"       # ICoreWebView2_3 (SetVirtualHostNameToFolderMapping)
SW_HIDE = 0
WM_INPUT = 0x00FF


def ajustar_webview2(web):
    """Lo que la burbuja no debe tener: el menú del clic derecho, DevTools, la barra de estado, el zoom (Ctrl+rueda,
    Ctrl+±, pellizcar), las teclas del navegador (F5, Ctrl+P, Ctrl+F…), objetos del anfitrión y el autollenado.
    → {ajuste: True/False} (lo que no se pudo, en False; nada de esto tumba la ventana)."""
    hecho = {}
    s = C.c_void_p()
    try:
        com(web, 3, C.POINTER(C.c_void_p))(C.byref(s))                     # get_Settings
    except OSError as e:
        return {"settings": False, "error": str(e)}
    for nombre, i in (("barra_de_estado", 10), ("devtools", 12), ("menu_clic_derecho", 14), ("objetos_del_anfitrion", 16),
                      ("zoom", 18)):
        try:
            com(s.value, i, C.c_int)(0)
            hecho[nombre] = True
        except OSError:
            hecho[nombre] = False
    for iid, nombre, i in ((IID_Settings3, "teclas_del_navegador", 24), (IID_Settings4, "guardar_contrasenas", 26),
                           (IID_Settings4, "autollenado", 28), (IID_Settings5, "pellizcar", 30)):
        x = C.c_void_p()
        try:
            com(s.value, 0, C.POINTER(GUID), C.POINTER(C.c_void_p))(C.byref(guid(iid)), C.byref(x))
            com(x.value, i, C.c_int)(0)
            com(x.value, 2, res=C.c_ulong)()                                  # Release
            hecho[nombre] = True
        except OSError:
            hecho[nombre] = False
    com(s.value, 2, res=C.c_ulong)()
    return hecho


def host_virtual(web, host, carpeta):
    """La carpeta de la página como https://<host>/ (ICoreWebView2_3): la dirección queda en ASCII aunque la carpeta
    lleve «ñ» o acentos. Solo lo de esa carpeta, y nada de otros orígenes (DENY). → True si quedó."""
    w3 = C.c_void_p()
    try:
        com(web, 0, C.POINTER(GUID), C.POINTER(C.c_void_p))(C.byref(guid(IID_WebView2_3)), C.byref(w3))
        com(w3.value, 71, C.c_wchar_p, C.c_wchar_p, C.c_int)(host, carpeta, 0)
        com(w3.value, 2, res=C.c_ulong)()
        return True
    except OSError as e:
        anotar("✗ host virtual: %s" % e)
        return False


def texto_com(f):
    """Un LPWSTR que da WebView2 (y que hay que soltar con CoTaskMemFree) → str."""
    p = C.c_void_p()
    f(C.byref(p))
    t = C.wstring_at(p.value) if p.value else ""
    C.windll.ole32.CoTaskMemFree(p)
    return t


# ── el clic de una persona: Raw Input (lo que sale de un ratón de verdad trae su aparato; lo inyectado, no) ──
class RAWINPUTDEVICE(C.Structure):
    _fields_ = [("usUsagePage", C.c_ushort), ("usUsage", C.c_ushort), ("dwFlags", C.c_ulong), ("hwndTarget", W.HWND)]


class RAWINPUTHEADER(C.Structure):
    _fields_ = [("dwType", C.c_ulong), ("dwSize", C.c_ulong), ("hDevice", W.HANDLE), ("wParam", W.WPARAM)]


class RAWMOUSE(C.Structure):           # (con el relleno de la unión de usButtonFlags, como en winuser.h)
    _fields_ = [("usFlags", C.c_ushort), ("_pad", C.c_ushort), ("usButtonFlags", C.c_ushort), ("usButtonData", C.c_ushort),
                ("ulRawButtons", C.c_ulong), ("lLastX", C.c_long), ("lLastY", C.c_long), ("ulExtraInformation", C.c_ulong)]


class RAWINPUT(C.Structure):
    _fields_ = [("header", RAWINPUTHEADER), ("mouse", RAWMOUSE)]


u32.RegisterRawInputDevices.argtypes = [C.POINTER(RAWINPUTDEVICE), C.c_uint, C.c_uint]
u32.GetRawInputData.argtypes = [W.HANDLE, C.c_uint, C.c_void_p, C.POINTER(C.c_uint), C.c_uint]
u32.GetRawInputData.restype = C.c_uint
_RAW = RAWINPUT()


def oir_raton(hwnd, si):
    """Raw Input del ratón para esta ventana, también si no está al frente (RIDEV_INPUTSINK); o deja de oírlo.
    Solo se mira si un botón se apretó o se soltó: ni el movimiento ni dónde estaba se guardan. → True si quedó."""
    d = RAWINPUTDEVICE(0x01, 0x02, 0x00000100 if si else 0x00000001, hwnd if si else None)
    return bool(u32.RegisterRawInputDevices(C.byref(d), 1, C.sizeof(RAWINPUTDEVICE)))


def boton_raw(lp):
    """De un WM_INPUT: (botón principal apretado o soltado, de un aparato de verdad) → 'persona' | 'inyectado' | None."""
    tam = C.c_uint(C.sizeof(RAWINPUT))
    n = u32.GetRawInputData(lp, 0x10000003, C.byref(_RAW), C.byref(tam), C.sizeof(RAWINPUTHEADER))   # RID_INPUT
    if n == 0xFFFFFFFF or n == 0 or _RAW.header.dwType != 0:                                       # RIM_TYPEMOUSE
        return None
    zurdo = bool(u32.GetSystemMetrics(23))
    mascara = 0x000C if zurdo else 0x0003            # RI_MOUSE_(RIGHT|LEFT)_BUTTON_DOWN | _UP
    if not (_RAW.mouse.usButtonFlags & mascara):
        return None
    return "persona" if _RAW.header.hDevice else "inyectado"


# ── el portapapeles (copiar su respuesta) ──
k32.GlobalAlloc.argtypes = [C.c_uint, C.c_size_t]
k32.GlobalAlloc.restype = W.HANDLE
k32.GlobalLock.argtypes = [W.HANDLE]
k32.GlobalLock.restype = C.c_void_p
k32.GlobalUnlock.argtypes = [W.HANDLE]
k32.GlobalFree.argtypes = [W.HANDLE]
u32.OpenClipboard.argtypes = [W.HWND]
u32.SetClipboardData.argtypes = [C.c_uint, W.HANDLE]
u32.SetClipboardData.restype = W.HANDLE


u32.RegisterClipboardFormatW.argtypes = [C.c_wchar_p]
u32.RegisterClipboardFormatW.restype = C.c_uint


def _al_portapapeles(hwnd, formatos):
    """[(formato, bytes), …] al portapapeles de Windows, de una vez (lo de antes se va). → True si quedaron todos."""
    for _ in range(10):                                  # otro programa puede tenerlo abierto un instante
        if u32.OpenClipboard(hwnd):
            break
        time.sleep(0.03)
    else:
        return False
    try:
        u32.EmptyClipboard()
        for fmt, datos in formatos:
            h = k32.GlobalAlloc(0x0002, len(datos))      # GMEM_MOVEABLE
            if not h:
                return False
            p = k32.GlobalLock(h)
            C.memmove(p, datos, len(datos))
            k32.GlobalUnlock(h)
            if not u32.SetClipboardData(fmt, h):         # (si quedó, ya es de Windows)
                k32.GlobalFree(h)
                return False
        return True
    finally:
        u32.CloseClipboard()


def copiar(hwnd, texto):
    """El texto al portapapeles de Windows (CF_UNICODETEXT). → True si quedó."""
    return _al_portapapeles(hwnd, [(13, (str(texto) + "\0").encode("utf-16-le"))])


def copiar_archivo(hwnd, ruta):
    """F2 · el archivo al portapapeles, como si lo copiaras en el Explorador: CF_HDROP (se pega en una carpeta, en
    Outlook o en Teams) y «Preferred DropEffect» = copiar (no moverlo). → True si quedó."""
    from escritorio.win import logica_win as LW
    efecto = u32.RegisterClipboardFormatW("Preferred DropEffect")
    formatos = [(15, LW.dropfiles([ruta]))]                                         # CF_HDROP
    if efecto:
        formatos.append((efecto, (1).to_bytes(4, "little")))                        # DROPEFFECT_COPY
    return _al_portapapeles(hwnd, formatos)


# ── el icono junto al reloj, con su contador (los píxeles: escritorio/win/logica_win.icono) ──
def icono_de_pixeles(px, lado):
    """Un HICON de esos píxeles (BGRA premultiplicado, filas de arriba abajo)."""
    cab = BITMAPINFOHEADER(biSize=C.sizeof(BITMAPINFOHEADER), biWidth=lado, biHeight=-lado, biPlanes=1, biBitCount=32)
    bits = C.c_void_p()
    color_bmp = g32.CreateDIBSection(None, C.byref(cab), 0, C.byref(bits), None, 0)
    C.memmove(bits.value, bytes(px), lado * lado * 4)
    mascara = g32.CreateBitmap(lado, lado, 1, 1, None)
    ii = ICONINFO(fIcon=1, hbmMask=mascara, hbmColor=color_bmp)
    h = u32.CreateIconIndirect(C.byref(ii))
    g32.DeleteObject(mascara)
    g32.DeleteObject(color_bmp)
    return h


def lado_icono():
    """El lado del icono chico de ESTE sistema (16 a 100 %, 24 a 150 %…): así el número no se emborrona al escalarlo."""
    n = u32.GetSystemMetrics(49)                         # SM_CXSMICON
    return n if 12 <= n <= 64 else 16


def bandeja_cambiar(hwnd, icono, texto):
    """El icono junto al reloj, con otro dibujo y otro texto de ayuda (NIM_MODIFY). → True si Windows lo aceptó."""
    d = NOTIFYICONDATA(cbSize=C.sizeof(NOTIFYICONDATA), hWnd=hwnd, uID=1)
    d.uFlags, d.hIcon, d.szTip = 0x2 | 0x4, icono, texto[:127]
    return bool(s32.Shell_NotifyIconW(1, C.byref(d)))


u32.IsWindowVisible.restype = C.c_int


# ── la mudanza de lado: una foto del nido lo tapa mientras la ventana se pone del lado nuevo (Monito.mudarse) ──
class BLENDFUNCTION(C.Structure):
    _fields_ = [("BlendOp", C.c_ubyte), ("BlendFlags", C.c_ubyte), ("SourceConstantAlpha", C.c_ubyte),
                ("AlphaFormat", C.c_ubyte)]


u32.UpdateLayeredWindow.argtypes = [W.HWND, W.HANDLE, C.POINTER(W.POINT), C.POINTER(W.SIZE), W.HANDLE, C.POINTER(W.POINT),
                                    C.c_ulong, C.POINTER(BLENDFUNCTION), C.c_ulong]
u32.SystemParametersInfoW.argtypes = [C.c_uint, C.c_uint, C.c_void_p, C.c_uint]
_FOTO = {"proc": None}


def foto_nido(r):
    """Una ventanita encima de `r` (izq, arriba, der, abajo, en la pantalla) con lo que se ve AHÍ ahora mismo (BitBlt
    de la pantalla): idéntica a lo de abajo, la tapa mientras se muda. No toma clics (transparente al ratón) ni el
    foco, y no sale en la barra de tareas. → hwnd o None."""
    x, y, w, h = r[0], r[1], r[2] - r[0], r[3] - r[1]
    if w <= 0 or h <= 0:
        return None
    hinst = k32.GetModuleHandleW(None)
    if _FOTO["proc"] is None:
        _FOTO["proc"] = WNDPROC(lambda hh, m, wp, lp: u32.DefWindowProcW(hh, m, wp, lp))
        cls = WNDCLASSEX(cbSize=C.sizeof(WNDCLASSEX), lpfnWndProc=_FOTO["proc"], hInstance=hinst,
                         lpszClassName="WorkspaceCompaneroFoto")
        u32.RegisterClassExW(C.byref(cls))
    hwnd = u32.CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_LAYERED | WS_EX_TRANSPARENT,
                               "WorkspaceCompaneroFoto", "", WS_POPUP, x, y, w, h, None, None, hinst, None)
    if not hwnd:
        return None
    pantalla = u32.GetDC(None)
    mem = g32.CreateCompatibleDC(pantalla)
    bmp = g32.CreateCompatibleBitmap(pantalla, w, h)
    viejo = g32.SelectObject(mem, bmp)
    g32.BitBlt(mem, 0, 0, w, h, pantalla, x, y, 0x00CC0020 | 0x40000000)        # SRCCOPY | CAPTUREBLT
    ok = u32.UpdateLayeredWindow(hwnd, pantalla, C.byref(W.POINT(x, y)), C.byref(W.SIZE(w, h)), mem,
                                 C.byref(W.POINT(0, 0)), 0, None, 0x00000004)  # ULW_OPAQUE
    g32.SelectObject(mem, viejo)
    g32.DeleteObject(bmp)
    g32.DeleteDC(mem)
    u32.ReleaseDC(None, pantalla)
    if not ok:
        u32.DestroyWindow(hwnd)
        return None
    u32.SetWindowPos(hwnd, W.HWND(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010 | 0x0040)   # encima de todo, a la vista
    return hwnd


def animaciones():
    """¿Windows anima? («Efectos de animación» en Accesibilidad: SPI_GETCLIENTAREAANIMATION). Si no, nada se desliza."""
    si = W.BOOL(1)
    try:
        if u32.SystemParametersInfoW(0x1042, 0, C.byref(si), 0):
            return bool(si.value)
    except (OSError, AttributeError):
        pass
    return True
