#!/usr/bin/env python3
"""WORKSPACE · escritorio/win/lugar — dónde vive el nido del Compañero en Windows (pura cuenta, sin tocar Windows).

Lo mismo que `Lugar` en la Mac (escritorio/mac/…/Logica.swift), con las coordenadas de Windows (la «y» crece hacia
abajo, píxeles de verdad, una escala por pantalla):
  · el nido de fábrica (abajo a la derecha de la pantalla principal) y dentro de la parte libre de su pantalla;
  · hacia dónde abre la burbuja (hacia donde hay espacio) y la ventana que deja al nido en su sitio;
  · recordar dónde lo dejaste, por cada arreglo de pantallas (lugar.json, el mismo archivo y la misma forma que la Mac:
    {firma: {"pantalla", "x", "y"}}, con x/y como fracción de la parte libre de esa pantalla);
  · el arrastre: del ratón al nido, y dónde cae al soltarlo;
  · cuándo la ventana puede tomar el teclado (solo tras un gesto tuyo: un clic en el nido o el atajo).

Un rectángulo es (izquierda, arriba, derecha, abajo). Una pantalla: {"marco", "trabajo", "escala", "principal"}.
Corre igual en la Mac (sus pruebas: tests/test_escritorio_win.py). Stdlib."""
from escritorio.win import estado_win as EST

#: El panel y el nido, en píxeles de CSS (Monito.swift: Monito.ancho × Monito.alto = 470×860; el nido 100×118 a 14 px
#: del borde del panel). Si la pantalla no da para los 860, la ventana se achica (panel).
PANEL = (470, 860)
#: Al lado del panel, el sitio de las fichas (en la Mac son su propio panel junto al nido; aquí van en la misma
#: ventana, a un lado de la burbuja, y lo que no está pintado no existe: ni se ve ni toma clics).
JUNTO = 300
NIDO = (100, 118)
ADENTRO = 14
#: Lo que se deja libre contra los bordes de la pantalla (la barra de tareas ya queda fuera de «trabajo»).
MARGEN = 8
#: Menos que esto (en píxeles de CSS) entre apretar y soltar es un clic, no un arrastre.
UMBRAL = 4
#: Cuánto vale un gesto tuyo (un clic en el nido, el atajo) para que la ventana tome el teclado.
GESTO_S = 1.5


def ancho(r):
    return r[2] - r[0]


def alto(r):
    return r[3] - r[1]


def esc(n, escala):
    return int(round(n * escala))


def firma(pantallas):
    """El arreglo de pantallas, en una línea: sus marcos y sus escalas (Windows no da un número estable por pantalla)."""
    return "|".join("%d,%d,%d,%d@%d" % (tuple(p["marco"]) + (int(round(p.get("escala", 1.0) * 100)),))
                    for p in sorted(pantallas, key=lambda p: tuple(p["marco"])))


def principal(pantallas):
    for i, p in enumerate(pantallas):
        if p.get("principal"):
            return i
    return 0 if pantallas else -1


def encimado(a, b):
    w, h = min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])
    return w * h if w > 0 and h > 0 else 0


def pantalla_de(r, pantallas):
    """La pantalla donde está (más de) ese rectángulo; si no toca ninguna, la más cercana a su centro. → índice o -1."""
    if not pantallas:
        return -1
    mejor = max(range(len(pantallas)), key=lambda i: encimado(r, pantallas[i]["marco"]))
    if encimado(r, pantallas[mejor]["marco"]) > 0:
        return mejor
    cx, cy = (r[0] + r[2]) / 2.0, (r[1] + r[3]) / 2.0

    def lejos(i):
        m = pantallas[i]["marco"]
        dx = max(m[0] - cx, 0, cx - m[2])
        dy = max(m[1] - cy, 0, cy - m[3])
        return dx * dx + dy * dy
    return min(range(len(pantallas)), key=lejos)


def pantalla_del_punto(x, y, pantallas):
    return pantalla_de((x, y, x + 1, y + 1), pantallas)


def tam_nido(escala):
    return esc(NIDO[0], escala), esc(NIDO[1], escala)


def dentro(nido, trabajo, escala=1.0):
    """El nido dentro de la parte libre de su pantalla, con margen: nunca bajo la barra de tareas ni fuera."""
    m, w, h = esc(MARGEN, escala), ancho(nido), alto(nido)
    x = min(max(nido[0], trabajo[0] + m), max(trabajo[0] + m, trabajo[2] - m - w))
    y = min(max(nido[1], trabajo[1] + m), max(trabajo[1] + m, trabajo[3] - m - h))
    return (x, y, x + w, y + h)


def de_fabrica(pantalla, izquierda=False):
    """Donde vive de fábrica: abajo a la derecha (o a la izquierda) de la parte libre de esa pantalla."""
    e, t = pantalla.get("escala", 1.0), pantalla["trabajo"]
    w, h = tam_nido(e)
    x = t[0] if izquierda else t[2] - w
    return dentro((x, t[3] - h, x + w, t[3]), t, e)


def lado(nido, trabajo):
    """Hacia dónde abre: hacia el centro de su pantalla. («der»: el nido a la derecha, abre a la izquierda;
    «abajo»: el nido abajo, abre hacia arriba. Las palabras de WSM.lado.)"""
    cx, cy = (nido[0] + nido[2]) / 2.0, (nido[1] + nido[3]) / 2.0
    return ("der" if cx >= (trabajo[0] + trabajo[2]) / 2.0 else "izq",
            "abajo" if cy >= (trabajo[1] + trabajo[3]) / 2.0 else "arriba")


def tam_panel(escala=1.0):
    """El panel entero (con el sitio de las fichas), a esa escala."""
    return esc(PANEL[0] + JUNTO, escala), esc(PANEL[1], escala)


def panel(nido, ld, trabajo, escala=1.0):
    """La ventana que deja al nido en `nido` con ese lado. Su alto, el que quepa hacia donde abre (sin pasar del panel);
    su ancho, el del panel con el sitio de las fichas, sin pasar del de la pantalla."""
    a = esc(ADENTRO, escala)
    pw, ph = tam_panel(escala)
    pw = min(pw, max(ancho(nido) + 2 * a, ancho(trabajo)))
    disponible = (nido[3] + a) - trabajo[1] if ld[1] == "abajo" else trabajo[3] - (nido[1] - a)
    h = max(alto(nido) + 2 * a, min(ph, disponible))
    x = nido[2] + a - pw if ld[0] == "der" else nido[0] - a
    y = nido[3] + a - h if ld[1] == "abajo" else nido[1] - a
    return (x, y, x + pw, y + h)


def nido_en_panel(p, ld, escala=1.0):
    """Lo contrario: dónde queda el nido en una ventana con ese lado."""
    a = esc(ADENTRO, escala)
    w, h = tam_nido(escala)
    x = p[2] - a - w if ld[0] == "der" else p[0] + a
    y = p[3] - a - h if ld[1] == "abajo" else p[1] + a
    return (x, y, x + w, y + h)


def fraccion(nido, trabajo):
    """Dónde está el nido en la parte libre de su pantalla, de 0 a 1 (así vale aunque cambie la barra de tareas)."""
    lx, ly = ancho(trabajo) - ancho(nido), alto(trabajo) - alto(nido)
    return (min(1.0, max(0.0, (nido[0] - trabajo[0]) / float(lx))) if lx > 0 else 1.0,
            min(1.0, max(0.0, (nido[1] - trabajo[1]) / float(ly))) if ly > 0 else 1.0)


def desde_fraccion(f, pantalla):
    e, t = pantalla.get("escala", 1.0), pantalla["trabajo"]
    w, h = tam_nido(e)
    x = t[0] + int(round(f[0] * (ancho(t) - w)))
    y = t[1] + int(round(f[1] * (alto(t) - h)))
    return dentro((x, y, x + w, y + h), t, e)


# ── recordar dónde lo dejaste (lugar.json: se lee y se guarda con escritorio/win/estado_win) ──
def leer(ruta):
    """Lo anotado de todos los arreglos de pantallas ({} si no hay). Uno dañado se aparta y se avisa (estado_win)."""
    return EST.leer(ruta)[0] or {}


def guardar(ruta, nido, pantallas):
    """Anota el nido en lugar.json para ESTE arreglo de pantallas (los de otros arreglos se quedan). → lo anotado, o None
    si no se pudo (tampoco si no se pudo LEER lo de antes: así no se pierden los otros arreglos)."""
    i = pantalla_de(nido, pantallas)
    if i < 0:
        return None
    f = fraccion(nido, pantallas[i]["trabajo"])
    todos, como = EST.leer(ruta)
    if como == EST.NO_SE_PUDO:
        return None
    todos = todos or {}
    todos[firma(pantallas)] = {"pantalla": i, "x": round(f[0], 5), "y": round(f[1], 5)}
    try:
        EST.guardar(ruta, todos)
    except OSError:
        return None
    return todos[firma(pantallas)]


def nido_guardado(ruta, pantallas, izquierda=False):
    """El nido donde lo dejaste en este arreglo de pantallas; si nunca (o esa pantalla ya no está), el de fábrica."""
    if not pantallas:
        return (0, 0) + tam_nido(1.0)
    g = leer(ruta).get(firma(pantallas))
    try:
        i = int(g["pantalla"])
        if 0 <= i < len(pantallas):
            return desde_fraccion((float(g["x"]), float(g["y"])), pantallas[i])
    except (TypeError, KeyError, ValueError):
        pass
    return de_fabrica(pantallas[principal(pantallas)], izquierda)


def colocar(nido, pantallas):
    """Todo lo que la ventana necesita para dejar el nido ahí: su pantalla, el nido ya dentro de ella y a su escala,
    hacia dónde abre y el rectángulo de la ventana."""
    i = pantalla_de(nido, pantallas)
    p = pantallas[i]
    e = p.get("escala", 1.0)
    w, h = tam_nido(e)
    n = dentro((nido[0], nido[1], nido[0] + w, nido[1] + h), p["trabajo"], e)
    ld = lado(n, p["trabajo"])
    return {"pantalla": i, "escala": e, "nido": n, "lado": ld, "ventana": panel(n, ld, p["trabajo"], e)}


# ── el arrastre ──
class Arrastre:
    """Del ratón al nido mientras lo arrastras. La burbuja avisa que empezó (ya pasó su umbral); la cáscara le pasa
    dónde anda el ratón y si sigue apretado; al soltar, el nido cae dentro de la pantalla donde quedó."""

    def __init__(self, nido, raton):
        self.nido0, self.raton0 = tuple(nido), tuple(raton)
        self.nido = tuple(nido)
        self.movido = False

    def mover(self, raton):
        dx, dy = raton[0] - self.raton0[0], raton[1] - self.raton0[1]
        if dx or dy:
            self.movido = True
        n = self.nido0
        self.nido = (n[0] + dx, n[1] + dy, n[2] + dx, n[3] + dy)
        return self.nido

    def ventana(self, ld, escala=1.0, tam=None):
        """Mientras se arrastra, la ventana sigue al nido con el lado que traía (sin recortarse contra los bordes).
        `tam`: el tamaño que ya tiene (si se achicó porque la pantalla no daba); si no, el del panel."""
        n, a = self.nido, esc(ADENTRO, escala)
        pw, ph = tam or tam_panel(escala)
        x = n[2] + a - pw if ld[0] == "der" else n[0] - a
        y = n[3] + a - ph if ld[1] == "abajo" else n[1] - a
        return (x, y, x + pw, y + ph)

    def soltar(self, pantallas):
        """Dónde cae: en la pantalla donde quedó, dentro de su parte libre, abriendo hacia donde hay espacio."""
        return colocar(self.nido, pantallas)


# ── el acomodo: al soltarlo, el nido llega a su lugar (dentro de la pantalla) con un resorte corto, no de un brinco ──
#: Lo que dura (el resorte de la Mac dura ~0.35 s; aquí, sin rebote).
ACOMODO_S = 0.24


def acomodo(desde, hasta, t, dur=ACOMODO_S):
    """La ventana a los `t` segundos de soltarlo: de `desde` a `hasta`, rápido al principio y suave al llegar
    (ease-out cúbico). Solo se mueve: su tamaño es el de `hasta`."""
    if dur <= 0 or t >= dur:
        return tuple(hasta)
    k = 1.0 - (1.0 - max(0.0, t) / dur) ** 3
    x = int(round(desde[0] + (hasta[0] - desde[0]) * k))
    y = int(round(desde[1] + (hasta[1] - desde[1]) * k))
    return (x, y, x + ancho(hasta), y + alto(hasta))


# ── el teclado ──
def puede_tomar_teclado(ahora, gesto, fantasma=False, ventana=GESTO_S):
    """La ventana nunca toma el foco por su cuenta: solo si TÚ la llamaste hace un instante (un clic en el nido o el
    atajo). Una barra que abre la página sola (o una prueba) no le quita el teclado a lo que estás haciendo."""
    return (not fantasma) and gesto is not None and 0 <= ahora - gesto <= ventana
