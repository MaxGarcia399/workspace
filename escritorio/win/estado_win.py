#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/estado_win — los archivos de la cáscara de Windows en su carpeta de estado
(<estado>/escritorio: encendido.json, lugar.json, grande.json y app.pid), sin perder nada.

  · leer(ruta): con utf-8-sig (el BOM del Bloc de notas no es daño) y con los reintentos de atomico.leer. Uno que no se
    entiende (no es JSON, no es UTF-8 o no es un objeto) se APARTA como `<nombre>.danado-<fecha>` (nada se borra ni se
    pisa) y se avisa: en `avisos()` y a quien escuche (`al_avisar`: la cáscara lo anota en su registro y lo dice en su
    burbuja). En otro proceso (el hub, `abrir.py`) queda pendiente en <carpeta>/avisos.pendientes.json y la cáscara lo
    entrega al arrancar (entregar_pendientes); nunca en stderr: salía encima de la pantalla del hub (revisión r2 de
    3.4). Quien lo leyó sigue con lo de fábrica. Uno que no se pudo LEER (otro programa lo
    tiene abierto) no está dañado: no se aparta, y quien iba a guardar encima de lo leído no guarda.
  · guardar(ruta, d): atomico.escribir (un temporal único en la misma carpeta y os.replace, con sus reintentos cuando
    Windows tiene el archivo abierto un instante). Si no se pudo, OSError.
  · una_sola(ruta_pid): el candado de UNA cáscara por carpeta de estado, para toda su vida (olock: <app.pid>.lock; el
    sistema lo suelta solo si el proceso muere). Dos aperturas a la vez: una lo toma y la otra se va.
Corre igual en la Mac (sus pruebas: tests/test_escritorio_win_g3.py). Stdlib."""
import datetime
import json
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
import atomico  # noqa: E402

#: Cómo salió una lectura.
OK, NO_EXISTE, APARTADO, NO_SE_PUDO = "ok", "no_existe", "apartado", "no_se_pudo"
#: Quien quiera oír cada aviso (la cáscara: su registro y su burbuja). Recibe el texto.
al_avisar = None
_AVISOS = []


def avisos():
    """Los avisos que todavía nadie leyó (y se olvidan: cada uno se dice una vez)."""
    out = list(_AVISOS)
    del _AVISOS[:]
    return out


#: Los avisos de otro proceso (el hub, `abrir.py`) que esperan a la cáscara, en la carpeta del archivo (a lo más
#: MAX_PENDIENTES).
PENDIENTES = "avisos.pendientes.json"
MAX_PENDIENTES = 10


def avisar(texto, carpeta=None):
    """En avisos() y a quien escuche (la cáscara: su registro y su burbuja). Sin nadie que escuche en este proceso, queda
    pendiente en `carpeta` para la cáscara. Nunca en stderr (el hub lo pintaba encima de su pantalla). Jamás levanta."""
    _AVISOS.append(texto)
    del _AVISOS[:-20]
    if al_avisar is not None:
        try:
            al_avisar(texto)
        except Exception:
            pass
        return
    if carpeta:
        _dejar_pendiente(carpeta, texto)


def _candado(ruta):
    from olock import file_lock
    return file_lock(ruta, timeout=2)


def _leer_pendientes(ruta):
    try:
        lista = json.loads(atomico.leer(ruta, "utf-8-sig"))
    except (OSError, ValueError):
        return []
    return [x for x in lista if isinstance(x, str) and x.strip()] if isinstance(lista, list) else []


def _dejar_pendiente(carpeta, texto):
    try:
        ruta = os.path.join(carpeta, PENDIENTES)
        with _candado(ruta):
            lista = (_leer_pendientes(ruta) + [str(texto)])[-MAX_PENDIENTES:]
            atomico.escribir(ruta, json.dumps(lista, ensure_ascii=False))
    except Exception:
        pass


def entregar_pendientes(carpeta):
    """La cáscara, al arrancar (ya con `al_avisar`): los avisos que dejaron otros procesos van a su registro y a su
    burbuja, una vez. → cuántos."""
    ruta = os.path.join(carpeta, PENDIENTES)
    if not os.path.exists(ruta):
        return 0
    try:
        with _candado(ruta):
            lista = _leer_pendientes(ruta)
            os.remove(ruta)
    except Exception:
        return 0
    for t in lista:
        avisar(t)
    return len(lista)


def _apartar(ruta):
    """`<ruta>.danado-<fecha>` (con -2, -3… si ya hay uno de ese segundo). → el nombre, o None si no se pudo moverlo."""
    base = "%s.danado-%s" % (ruta, datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    destino, n = base, 1
    while os.path.lexists(destino):
        n += 1
        destino = "%s-%d" % (base, n)
    try:
        os.rename(ruta, destino)                 # (rename, no replace: jamás encima de otro apartado)
    except OSError:
        return None
    return destino


def leer(ruta):
    """→ (dict, OK) · (None, NO_EXISTE) · (None, APARTADO): no se entendía, quedó aparte y se avisó · (None, NO_SE_PUDO):
    no se pudo leer (o no se pudo apartar): no está perdido, así que nadie debe guardar encima."""
    try:
        texto = atomico.leer(ruta, "utf-8-sig")
        d = json.loads(texto)
    except FileNotFoundError:
        return None, NO_EXISTE
    except ValueError:                           # (JSON roto o no es UTF-8: UnicodeDecodeError también es ValueError)
        d = None
    except OSError:
        return None, NO_SE_PUDO
    if isinstance(d, dict):
        return d, OK
    nombre, carpeta = os.path.basename(ruta), os.path.dirname(ruta)
    apartado = _apartar(ruta)
    if apartado is None:
        avisar("%s está dañado y no lo pude apartar: lo dejo como está (no lo piso)" % nombre, carpeta)
        return None, NO_SE_PUDO
    avisar("%s estaba dañado: lo aparté como %s (no se borró nada) y seguí con lo de fábrica"
           % (nombre, os.path.basename(apartado)), carpeta)
    return None, APARTADO


def guardar(ruta, d):
    """`d` en `ruta` de un golpe (atomico.escribir). Si no se pudo, OSError (y no queda ningún temporal)."""
    atomico.escribir(ruta, json.dumps(d, ensure_ascii=False, sort_keys=True))


# ── una sola cáscara ──
def una_sola(ruta_pid, espera=1.0):
    """El candado de UNA cáscara por carpeta de estado, tomado para toda su vida. → el candado (se suelta con soltar(),
    o solo, si el proceso muere) o None si otra cáscara ya lo tiene."""
    from olock import LockTimeout, file_lock
    c = file_lock(ruta_pid, timeout=espera)
    try:
        c.__enter__()
    except LockTimeout:
        return None
    return c


def soltar(candado):
    if candado is not None:
        try:
            candado.__exit__(None, None, None)
        except OSError:
            pass
