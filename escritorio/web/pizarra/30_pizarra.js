/* ================= la pizarra · la página (la carga Workspace Compañero en su propia ventanita, que sí toma clics) =================
   La app manda WSP.mostrar({id, spec, agente:{n, c, f}, modo, paso, propio}): `spec` es lo que mandó el agente
   (plantilla y contenido, nada más). Aquí se valida (WSPReglas), se mide (WSPAcomodar), se dibuja con el color del
   agente que la pone (P5-a) y se le contesta a la app por window.webkit.messageHandlers.pizarra:
     {op:'listo'}                                   la página cargó
     {op:'medida', id, ok, motivo?, avisos, partes, paso, w, h, asas, titulo}   lo que hizo y cuánto mide (con su margen)
     {op:'paso', id, i}  ·  {op:'cerrar', id, i, como}  ·  {op:'modo', id, m}   lo que hizo el socio
   Sin temporizador: «Sigue» avanza, «Atrás» regresa, «Listo» o ✕ la quitan, ☀/☾ cambia el modo solo en esta pizarra.
   Ningún botón hace nada en la Mac. Todo con textContent: nada de lo que manda el agente se interpreta como HTML. */
var WSP = (function () {
  var R = WSPReglas, A = WSPAcomodar;
  var MARGEN = 16;                     /* alrededor de la pizarra (su sombra): #wsp en pizarra.css */
  var SVG = 'http://www.w3.org/2000/svg';
  var FORMAS_OK = ['bolita', 'pico', 'cuadrito', 'gatito', 'fantasma', 'nube'];
  var W = { alHost: null };
  var S = { id: 0, v: null, partes: [], formas: [], i: 0, ag: null, modoWs: 'sistema', propio: null, ancho: 0, raiz: null, mono: null };

  function host(op) {
    if (W.alHost) { try { W.alHost(op); } catch (e) { } return; }
    try { window.webkit.messageHandlers.pizarra.postMessage(op); } catch (e) { }
  }
  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function caja(e) { e.setAttribute('data-caja', ''); return e; }
  function icono(d, extra) {
    var s = document.createElementNS(SVG, 'svg');
    s.setAttribute('viewBox', '0 0 16 16'); s.setAttribute('fill', 'none'); s.setAttribute('stroke', 'currentColor');
    s.setAttribute('stroke-width', '1.7'); s.setAttribute('stroke-linecap', 'round'); s.setAttribute('stroke-linejoin', 'round');
    s.setAttribute('aria-hidden', 'true');
    d.forEach(function (x) { var p = document.createElementNS(SVG, x[0]); for (var k in x[1]) p.setAttribute(k, x[1][k]); s.appendChild(p); });
    if (extra) extra(s);
    return s;
  }
  var ICO = {
    sol: [['circle', { cx: 8, cy: 8, r: 3 }], ['path', { d: 'M8 1.5v1.6M8 12.9v1.6M1.5 8h1.6M12.9 8h1.6M3.4 3.4l1.1 1.1M11.5 11.5l1.1 1.1M3.4 12.6l1.1-1.1M11.5 4.5l1.1-1.1' }]],
    luna: [['path', { d: 'M13.2 9.6A5.6 5.6 0 0 1 6.4 2.8a5.6 5.6 0 1 0 6.8 6.8z' }]],
    cerrar: [['path', { d: 'M4 4l8 8M12 4l-8 8' }]]
  };
  function flecha() {
    var s = document.createElementNS(SVG, 'svg');
    s.setAttribute('viewBox', '0 0 18 12'); s.setAttribute('aria-hidden', 'true');
    var p = document.createElementNS(SVG, 'path');
    p.setAttribute('d', 'M1.5 6h13M10.5 2l4 4-4 4'); p.setAttribute('fill', 'none'); p.setAttribute('stroke', 'currentColor');
    p.setAttribute('stroke-width', '2.2'); p.setAttribute('stroke-linecap', 'round'); p.setAttribute('stroke-linejoin', 'round');
    s.appendChild(p);
    var e = nodo('span', 'ar'); e.appendChild(s); return e;
  }
  function claro(c) { var n = parseInt(c.slice(1), 16); return (((n >> 16) & 255) * 299 + ((n >> 8) & 255) * 587 + (n & 255) * 114) / 1000 > 150; }

  /* el agente que la pone: lo dice la app (su nombre, su color y su forma), nunca el agente */
  function agente(a) {
    a = a || {};
    var c = /^#[0-9a-fA-F]{6}$/.test(a.c || '') ? a.c.toLowerCase() : '#b9a7ff';
    return { n: R.corta(a.n, 3, 18).t || 'Tu agente', c: c, f: FORMAS_OK.indexOf(a.f) >= 0 ? a.f : 'bolita', ink: claro(c) ? '#1b1530' : '#ffffff' };
  }
  /* el modo: el de Workspace (claro, oscuro o el del sistema), salvo que en esta pizarra se cambió con ☀/☾ */
  function oscuroSistema() { try { return matchMedia('(prefers-color-scheme: dark)').matches; } catch (e) { return false; } }
  function modo() {
    var m = S.propio || S.modoWs;
    if (m !== 'claro' && m !== 'oscuro') m = oscuroSistema() ? 'oscuro' : 'claro';
    return m;
  }
  function pintarModo() {
    if (!S.raiz) return;
    var m = modo(), md = S.raiz.querySelector('.md');
    S.raiz.classList.toggle('cl', m === 'claro'); S.raiz.classList.toggle('os', m === 'oscuro');
    if (md) {
      while (md.firstChild) md.removeChild(md.firstChild);
      md.appendChild(icono(m === 'claro' ? ICO.luna : ICO.sol));
      md.setAttribute('aria-label', m === 'claro' ? 'Cambiar a oscuro' : 'Cambiar a claro'); md.title = md.getAttribute('aria-label');
    }
  }

  /* lo que se mide, con el mismo tipo de letra que se pinta (pizarra.css) */
  var LETRA = { titulo: '700 17px', nombre: '700 13px', desc: '400 12.5px', item: '400 14px', nota: '400 14px', cab: '700 13px' };
  var lienzo = null;
  function medir(t, tipo) {
    if (!lienzo) lienzo = document.createElement('canvas').getContext('2d');
    var sans = (getComputedStyle(document.documentElement).getPropertyValue('--sans') || 'system-ui').trim();
    lienzo.font = (LETRA[tipo] || LETRA.item) + ' ' + sans;
    return Math.ceil(lienzo.measureText(String(t)).width);
  }
  function cabecera(i, n) { return S.ag.n + ' te explica' + (n > 1 ? ' · ' + (i + 1) + ' de ' + n : ''); }

  /* ── el dibujo de una pizarra: sus piezas, en el orden fijo de su plantilla ── */
  function cajaDe(c, num) {
    var b = caja(nodo('div', 'bx')), h = caja(nodo('b'));
    if (num != null) h.appendChild(nodo('span', 'nm', String(num)));
    if (c.t) h.appendChild(nodo('span', 'bt', c.t));
    if (num != null || c.t) b.appendChild(h);
    if (c.d) b.appendChild(caja(nodo('div', 'dd', c.d)));
    return b;
  }
  function contenido(p, forma) {
    var v = nodo('div', 'va');
    if (p.titulo) v.appendChild(caja(nodo('h5', '', p.titulo)));
    if (p.plantilla === 'pasos' || p.plantilla === 'antes_despues') {
      var r = nodo('div', forma === 'fila' ? 'fila' : 'pila');
      p.cajas.forEach(function (c, k) {
        if (k) r.appendChild(flecha());
        r.appendChild(cajaDe(c, p.plantilla === 'pasos' ? (p.base || 0) + k + 1 : null));
      });
      v.appendChild(r);
    } else if (p.plantilla === 'lista') {
      var ol = nodo('ol', 'ls');
      p.items.forEach(function (x, k) {
        var li = caja(nodo('li'));
        li.appendChild(nodo('span', 'nm', String((p.base || 0) + k + 1)));
        li.appendChild(caja(nodo('span', 'lt', x)));
        ol.appendChild(li);
      });
      v.appendChild(ol);
    } else if (p.plantilla === 'comparar') {
      var cs = nodo('div', 'cols');
      p.lados.forEach(function (l, k) {
        var b = cajaDe({ t: l.t }, k ? 'B' : 'A');
        if (l.items.length) { var u = nodo('ul'); l.items.forEach(function (x) { u.appendChild(caja(nodo('li', '', x))); }); b.appendChild(u); }
        cs.appendChild(b);
      });
      v.appendChild(cs);
    } else {
      var bb = caja(nodo('div', 'bx nt'));
      p.texto.forEach(function (x) { if (x.r) bb.appendChild(nodo('span', 'resal', x.t)); else bb.appendChild(document.createTextNode(x.t)); });
      v.appendChild(bb);
    }
    return v;
  }
  /* un solo monito por lugar (las reglas de fluidez): el mismo mientras sea el mismo agente */
  function monitoDe(ag) {
    if (S.mono && S.mono.c === ag.c && S.mono.f === ag.f) return S.mono;
    if (S.mono && typeof TODOS !== 'undefined') { var k = TODOS.indexOf(S.mono); if (k >= 0) TODOS.splice(k, 1); }
    S.mono = new Monito(ag.c, ag.f, 22); S.mono.setEstado('termino');
    return S.mono;
  }
  function armar() {
    var ag = S.ag, z = caja(nodo('div', 'pz d-a'));
    z.style.setProperty('--k', ag.c); z.style.setProperty('--ink', ag.ink); z.style.width = S.ancho + 'px';
    var c = caja(nodo('div', 'pzc'));
    try { c.appendChild(monitoDe(ag).el); } catch (e) { }
    var q = caja(nodo('span', 'quien')); q.appendChild(nodo('em', '', ag.n)); q.appendChild(document.createTextNode(' te explica'));
    q.appendChild(nodo('span', 'cuenta')); c.appendChild(q);
    var md = caja(nodo('button', 'md')); md.type = 'button'; md.onclick = cambiarModo; c.appendChild(md);
    var x = caja(nodo('button', 'pzx')); x.type = 'button'; x.setAttribute('aria-label', 'Cerrar'); x.title = 'Cerrar';
    x.appendChild(icono(ICO.cerrar)); x.onclick = function () { cerrar('cerrar'); }; c.appendChild(x);
    z.appendChild(c);
    z.appendChild(caja(nodo('div', 'lz')));
    var pp = nodo('div', 'pp'), pts = nodo('div', 'pts');
    for (var k = 0; k < S.partes.length && S.partes.length > 1; k++) pts.appendChild(nodo('i'));
    pp.appendChild(pts);
    var at = caja(nodo('button', 'at', 'Atrás')); at.type = 'button'; at.onclick = function () { ir(S.i - 1); }; pp.appendChild(at);
    var sg = caja(nodo('button', 'sg', 'Sigue')); sg.type = 'button';
    sg.onclick = function () { if (S.i < S.partes.length - 1) ir(S.i + 1); else cerrar('listo'); };
    pp.appendChild(sg);
    z.appendChild(pp);
    return z;
  }
  /* pone la pizarra i (sin avisar a la app): su contenido, «N de M», los puntitos y los botones */
  function poner(i, atras) {
    var z = S.raiz, lz = z.querySelector('.lz'), n = S.partes.length;
    S.i = Math.max(0, Math.min(n - 1, i | 0));
    while (lz.firstChild) lz.removeChild(lz.firstChild);
    var v = contenido(S.partes[S.i], S.formas[S.i]);
    if (atras) v.classList.add('atras');
    lz.appendChild(v);
    z.querySelector('.cuenta').textContent = n > 1 ? ' · ' + (S.i + 1) + ' de ' + n : '';
    [].forEach.call(z.querySelectorAll('.pts i'), function (e, k) { e.className = k === S.i ? 'on' : ''; });
    z.querySelector('.at').className = 'at' + (S.i === 0 ? ' no' : '');
    z.querySelector('.sg').textContent = S.i < n - 1 ? 'Sigue' : 'Listo';
  }
  function ir(i) {
    if (!S.raiz || i < 0 || i >= S.partes.length || i === S.i) return;
    poner(i, i < S.i);
    host({ op: 'paso', id: S.id, i: S.i });
  }
  function cerrar(como) {
    var i = S.i;
    quitar();
    host({ op: 'cerrar', id: S.id, i: i, como: como || 'cerrar' });
  }
  function quitar() { var r = document.getElementById('wsp'); while (r && r.firstChild) r.removeChild(r.firstChild); S.raiz = null; }
  function cambiarModo() {
    S.propio = modo() === 'claro' ? 'oscuro' : 'claro';
    pintarModo();
    host({ op: 'modo', id: S.id, m: S.propio });
  }
  /* de dónde se toma para moverla: la cabecera, sin sus dos botones (en puntos de la página) */
  function asas() {
    var c = S.raiz.querySelector('.pzc'), md = S.raiz.querySelector('.md');
    return [[MARGEN + 1, MARGEN + 1, Math.max(0, md.offsetLeft - 4), c.offsetHeight]];
  }

  /* ── lo que pide la app ── */
  W.mostrar = function (d) {
    d = d || {};
    var id = d.id == null ? S.id + 1 : d.id;
    var v = R.validar(d.spec);
    if (!v.ok) {                       /* no se dibuja: la que está a la vista (si hay) se queda como está */
      var no = { op: 'medida', id: id, ok: false, motivo: v.motivo, avisos: [] };
      host(no); return no;
    }
    S.id = id; S.v = v; S.partes = v.partes; S.ag = agente(d.agente);
    S.modoWs = d.modo === 'claro' || d.modo === 'oscuro' ? d.modo : 'sistema';
    S.propio = d.propio === 'claro' || d.propio === 'oscuro' ? d.propio : null;
    var n = S.partes.length, ac = A.todas(S.partes, medir, cabecera(n - 1, n));
    S.ancho = ac.ancho; S.formas = ac.formas;
    quitar();
    var raiz = document.getElementById('wsp');
    S.raiz = armar(); raiz.appendChild(S.raiz); pintarModo();
    /* mide todas con el mismo ancho y deja el pizarrón del alto de la más alta: «Sigue» no brinca */
    var lz = S.raiz.querySelector('.lz'), alto = 0;
    /* (con offset*: lo que mide de verdad, sin la animación de entrada, que la achica un poco al empezar) */
    for (var k = 0; k < n; k++) { poner(k); alto = Math.max(alto, lz.offsetHeight); }
    lz.style.minHeight = Math.ceil(alto) + 'px';
    poner(d.paso | 0);
    var m = { op: 'medida', id: id, ok: true, avisos: v.avisos, partes: n, paso: S.i, titulo: v.titulo, plantilla: v.plantilla,
              w: S.raiz.offsetWidth + 2 * MARGEN, h: S.raiz.offsetHeight + 2 * MARGEN, asas: asas() };
    host(m);
    return m;
  };
  W.ir = ir;
  W.cerrar = function () { if (S.raiz) quitar(); };
  /* el modo de Workspace cambió (claro, oscuro o el del sistema): lo sigue, salvo que en esta pizarra se eligió otro */
  W.tema = function (m) { S.modoWs = m === 'claro' || m === 'oscuro' ? m : 'sistema'; pintarModo(); };
  W.estado = function () { return { id: S.id, i: S.i, partes: S.partes.length, modo: S.raiz ? modo() : null, ancho: S.ancho }; };
  /* sin la app (capturas y pruebas): un escritorio de fondo */
  W.demo = function (claroFondo) {
    document.documentElement.classList.add('wsp-demo'); document.body.classList.add('wsp-demo');
    document.documentElement.classList.toggle('wsp-claro', !!claroFondo); document.body.classList.toggle('wsp-claro', !!claroFondo);
  };
  try { matchMedia('(prefers-color-scheme: dark)').addEventListener('change', function () { pintarModo(); }); } catch (e) { }
  host({ op: 'listo' });
  return W;
})();
