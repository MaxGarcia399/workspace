/* ================= la pizarra · el acomodo: mide antes de dibujar (regla 9; v6 · .pz6) =================
   Con lo que ya pasó las reglas (WSPReglas.validar) decide el ancho de la pizarra (de 360 a 520, el mismo para todas
   las de una serie: «Sigue» no brinca) y cómo va cada una:
     · pasos y antes → después: en FILA si cada caja tiene 120 o más; si no, se APILAN (de arriba abajo);
     · lista: renglones numerados · comparar: dos columnas · nota: una caja.
   Una palabra larga no cambia nada aquí: se parte dentro de su caja al dibujar (overflow-wrap). Puro: recibe `medir`
   (texto, tipo) → ancho en una línea; la página mide con el mismo tipo de letra que pinta, las pruebas con uno de
   mentira. Las medidas de abajo son las del CSS (pizarra.css): si cambian allá, cambian aquí. */
var WSPAcomodar = (function () {
  var M = {
    min: 360, max: 520,
    borde: 52,          /* de la orilla de la pizarra a su contenido: 1 + 10 + 1 + 14 por lado */
    flecha: 30,         /* una flecha entre cajas en fila: 18 + 6 + 6 */
    minCaja: 120,       /* lo menos que mide una caja en fila */
    cajaPad: 26,        /* el relleno y el borde de una caja: 11 + 1.5 por lado (redondeado) */
    num: 28,            /* el número de un paso y su espacio: 21 + 7 */
    idealCaja: 200,     /* lo más que pide una caja en fila */
    colGap: 10, colMax: 229, vineta: 18,
    itemNum: 30,        /* el número de un renglón y su espacio: 21 + 9 */
    cabFija: 120        /* la cabecera sin el nombre: 12 + 22 + 2 + 6 + 6 + 26 + 6 + 26 + 12 + 2 */
  };
  function max(l) { return l.reduce(function (a, b) { return Math.max(a, b); }, 0); }
  function suma(l) { return l.reduce(function (a, b) { return a + b; }, 0); }
  function texto(tx) { return (tx || []).map(function (x) { return x.t; }).join(''); }

  /* lo que pide una pizarra: {ideal, fila: ¿es de cajas en fila?, n} */
  function una(p, medir) {
    var ideal = 0, fila = false, n = 0;
    if (p.plantilla === 'pasos' || p.plantilla === 'antes_despues') {
      var num = p.plantilla === 'pasos' ? M.num : 0;
      var nat = p.cajas.map(function (c) { return Math.max(c.t ? num + medir(c.t, 'nombre') : 0, c.d ? medir(c.d, 'desc') : 0) + M.cajaPad; });
      n = p.cajas.length; fila = true;
      var necesita = M.borde + (n - 1) * M.flecha + n * M.minCaja;
      if (necesita <= M.max) ideal = Math.max(necesita, M.borde + (n - 1) * M.flecha + suma(nat.map(function (x) { return Math.min(x, M.idealCaja); })));
      else ideal = M.borde + max(nat);
    } else if (p.plantilla === 'lista') {
      ideal = M.borde + M.itemNum + max(p.items.map(function (x) { return medir(x, 'item'); }));
    } else if (p.plantilla === 'comparar') {
      var col = max(p.lados.map(function (l) {
        return Math.max(l.t ? M.num + medir(l.t, 'nombre') : 0, M.vineta + max(l.items.map(function (x) { return medir(x, 'item'); }))) + M.cajaPad;
      }));
      ideal = M.borde + M.colGap + 2 * Math.min(col, M.colMax);
    } else if (p.plantilla === 'nota') {
      ideal = M.borde + M.cajaPad + medir(texto(p.texto), 'nota');
    }
    if (p.titulo) ideal = Math.max(ideal, M.borde + medir(p.titulo, 'titulo'));
    return { ideal: ideal, fila: fila, n: n };
  }

  /* cómo va con el ancho ya decidido */
  function forma(p, u, ancho) {
    if (u.fila) return (ancho - M.borde - (u.n - 1) * M.flecha) / u.n >= M.minCaja ? 'fila' : 'pila';
    return { lista: 'lista', comparar: 'cols', nota: 'nota' }[p.plantilla] || 'nota';
  }

  /* todas las de una serie: un solo ancho (el de la que más pide, y que quepa la cabecera) → {ancho, formas, cab} */
  function todas(partes, medir, cab) {
    var us = partes.map(function (p) { return una(p, medir); });
    var cabW = M.cabFija + (cab ? medir(cab, 'cab') : 0);
    var ancho = Math.ceil(Math.min(M.max, Math.max(M.min, cabW, max(us.map(function (u) { return u.ideal; })))));
    return { ancho: ancho, cab: Math.ceil(cabW), formas: partes.map(function (p, i) { return forma(p, us[i], ancho); }) };
  }

  return { M: M, una: una, todas: todas };
})();
