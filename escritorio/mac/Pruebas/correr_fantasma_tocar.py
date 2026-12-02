#!/usr/bin/env python3
"""WORKSPACE · la prueba EN VIVO de la mano de A2 (Tocar.swift), sin tocar nada del dueño.

Compila dos apps NUESTRAS en una carpeta temporal, con identificadores temporales y firma ad hoc (nunca la identidad de
Developer ID): la ventana de prueba (VentanaDePrueba.swift: invisible, fuera de la pantalla, no se puede activar) y la
mano (FantasmaTocar.swift: el portero y la mano de verdad). La mano solo busca dentro del proceso de la ventana de
prueba. Al terminar mata las dos y deja la evidencia (JSON) en --salida.

  python3 escritorio/mac/Pruebas/correr_fantasma_tocar.py --salida <evidencia.json>

Necesita que quien la corre tenga Accesibilidad (la terminal); si no, lo dice y sale con 2. Solo Mac. Stdlib."""
import argparse
import json
import os
import platform
import shutil
import subprocess
import sys
import tempfile
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
MAC = os.path.dirname(AQUI)
FUENTES = os.path.join(MAC, "Sources", "MonitoEscritorio")
REGLAS = os.path.join(os.path.dirname(MAC), "reglas", "portero.json")
PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>%s</string><key>CFBundleName</key><string>%s</string>
<key>CFBundleExecutable</key><string>%s</string><key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/><key>LSBackgroundOnly</key><false/>
</dict></plist>
"""


def armar(carpeta, nombre, ident, fuentes):
    """Una app con identificador temporal y firma ad hoc. → la ruta de su ejecutable."""
    app = os.path.join(carpeta, nombre + ".app", "Contents")
    os.makedirs(os.path.join(app, "MacOS"))
    exe = os.path.join(app, "MacOS", nombre)
    destino = ("arm64" if platform.machine() == "arm64" else "x86_64") + "-apple-macosx14.0"
    # (la mano de tocar es de las manos de pantalla: se arma con su interruptor prendido, -D PANTALLA_MANOS)
    r = subprocess.run(["swiftc", "-parse-as-library", "-target", destino, "-D", "PANTALLA_MANOS"] + fuentes + ["-o", exe], capture_output=True, text=True,
                       encoding="utf-8", timeout=900)
    if r.returncode != 0:
        raise RuntimeError("no compiló %s:\n%s" % (nombre, (r.stderr or r.stdout)[-3000:]))
    with open(os.path.join(app, "Info.plist"), "w", encoding="utf-8") as fh:
        fh.write(PLIST % (ident, nombre, nombre))
    subprocess.run(["codesign", "--force", "--sign", "-", os.path.dirname(app)], capture_output=True, timeout=120)   # ad hoc
    return exe


def correr(salida, carpeta=None):
    """→ (código, evidencia). 0: todo bien · 1: algo falló · 2: no se puede correr aquí."""
    if sys.platform != "darwin" or not shutil.which("swiftc"):
        return 2, {"error": "solo en una Mac con swiftc"}
    tmp = carpeta or tempfile.mkdtemp(prefix="a2-fantasma-")
    sello = "%d" % os.getpid()
    ventana = armar(tmp, "VentanaDePrueba", "mx.workspace.prueba.a2ventana.p" + sello, [os.path.join(AQUI, "VentanaDePrueba.swift")])
    mano = armar(tmp, "FantasmaTocar", "mx.workspace.prueba.a2mano.p" + sello,
                 [os.path.join(FUENTES, n) for n in ("Logica.swift", "Seguridad.swift", "Tocar.swift")] + [os.path.join(AQUI, "FantasmaTocar.swift")])
    estado = os.path.join(tmp, "pagina.json")
    v = subprocess.Popen([ventana, "--estado", estado, "--vive", "70"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                         encoding="utf-8")
    try:
        linea = v.stdout.readline().strip()
        if not linea.startswith("lista "):
            return 2, {"error": "la ventana de prueba no arrancó"}
        pid = linea.split()[1]
        fin = time.time() + 15
        while time.time() < fin and not os.path.isfile(estado):
            time.sleep(0.2)
        time.sleep(1.0)                                    # que la página termine de armar su árbol
        r = subprocess.run([mano, "--pid", pid, "--reglas", REGLAS, "--estado", estado, "--salida", salida], capture_output=True, text=True,
                           encoding="utf-8", timeout=90)
        if r.returncode == 2:
            return 2, {"error": (r.stdout or r.stderr).strip()[-300:] or "la mano no pudo empezar"}
        ev = {}
        if os.path.isfile(salida):
            with open(salida, encoding="utf-8") as fh:
                ev = json.load(fh)
        ev["salida_de_la_mano"] = (r.stdout + r.stderr).strip()[-2000:]
        return (0 if r.returncode == 0 else 1), ev
    finally:
        v.kill()
        v.wait(timeout=10)
        if not carpeta:
            shutil.rmtree(tmp, True)


def main(argv=None):
    ap = argparse.ArgumentParser(description="La prueba en vivo de la mano de A2, contra una ventana propia.")
    ap.add_argument("--salida", required=True)
    a = ap.parse_args(argv)
    c, ev = correr(os.path.abspath(a.salida))
    if c == 2:
        print("No se puede correr aquí: %s" % ev.get("error"))
        return 2
    r = ev.get("resumen") or {}
    for p in ev.get("pasos") or []:
        print("· %-22s %-10s %s" % (p.get("paso"), (p.get("ficha") or {}).get("tono") or (p.get("portero") or {}).get("salida"),
                                     p.get("al_socio") or (p.get("portero") or {}).get("motivo") or ""))
    print("tu puntero se movió: %s · tu app de enfrente cambió: %s · la ventana de prueba estuvo activa: %s" % (
        r.get("puntero_se_movio"), r.get("frente_cambio"), r.get("la_ventana_de_prueba_estuvo_activa")))
    for f in ev.get("fallos") or []:
        print("FALLA · " + f)
    print(ev.get("salida_de_la_mano", ""))
    return c


if __name__ == "__main__":
    sys.exit(main())
