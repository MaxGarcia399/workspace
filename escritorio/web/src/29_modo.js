/* ================= la píldora «Callado | Míralo» (A2 · cambiar de modo sin fricción) =================
   Cómo hace las cosas tu agente cuando actúa en tu Mac, a un clic y siempre en el mismo lugar: arriba de la barra, junto
   a tus agentes (sale al llamar a tu agente, solo para el que puede hacer cosas en tu Mac).
     · Callado: lo hace sin interrumpirte y te deja UNA línea con lo que hizo (y «Míralo», para verlo después).
     · Míralo:  lo ves pasar con SU cursor, que te dice qué va a apretar. Tu mouse sigue siendo tuyo.
   Se queda pegado POR AGENTE (lo guarda la app). Los otros dos lugares son de la app: «Hazlo y lo veo» en una ficha (esa
   vez) y lo de fábrica en la barra de menú («Cómo hace las cosas»). El agente nunca lo elige.

   Un clic le pide a la app {op: 'ficha_modo', agente, modo}; la app contesta con WSMModo.poner({modos, de_fabrica}).
   El modo NO cambia la seguridad (las fichas salen igual): por eso este clic no aprueba nada. Todo con textContent. */
var WSMModo = (function () {
  var S = { modos: {}, deFabrica: 'segundo_plano', puede: false };
  var M = { alHost: null }, R = {};
  var MODOS = [
    ['segundo_plano', 'Callado', 'Lo hace sin interrumpirte y te deja una línea con lo que hizo.',
      ['..XXX..', '.XX....', 'XX.....', 'XX.....', 'XX.....', '.XX....', '..XXX..']],
    ['a_la_vista', 'Míralo', 'Lo ves pasar con su cursor. Tu mouse sigue siendo tuyo.',
      ['..XXXXX..', '.X.....X.', 'X..XXX..X', 'X..XXX..X', '.X.....X.', '..XXXXX..']]
  ];

  function host(op) {
    if (M.alHost) { try { M.alHost(op); } catch (e) { } return; }
    try { WSM.host(op); } catch (e) { }
  }
  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function barra() { try { return WSM.piezas().barra || null; } catch (e) { return null; } }
  function elegido() { try { return (WSM.s && WSM.s.elegido) || ''; } catch (e) { return ''; } }
  function agente(id) {
    try { var l = WSM.s.agentes || []; for (var i = 0; i < l.length; i++) if (l[i].id === id) return l[i]; } catch (e) { }
    return null;
  }
  function valido(m) { return m === 'segundo_plano' || m === 'a_la_vista'; }
  function de(id) { return valido(S.modos[id]) ? S.modos[id] : S.deFabrica; }
  /* un ícono pixel (cuadritos): la luna de «Callado» y el ojo de «Míralo» */
  function pixel(filas) {
    if (!document.createElementNS) return nodo('i', 'wsmo-ico');
    var NS = 'http://www.w3.org/2000/svg', s = document.createElementNS(NS, 'svg'), w = filas[0].length, h = filas.length;
    s.setAttribute('class', 'wsmo-ico'); s.setAttribute('viewBox', '0 0 ' + w + ' ' + h); s.setAttribute('width', w * 2); s.setAttribute('height', h * 2);
    s.setAttribute('shape-rendering', 'crispEdges'); s.setAttribute('aria-hidden', 'true');
    filas.forEach(function (f, y) {
      for (var x = 0; x < f.length; x++) if (f.charAt(x) === 'X') {
        var r = document.createElementNS(NS, 'rect'); r.setAttribute('x', x); r.setAttribute('y', y); r.setAttribute('width', 1); r.setAttribute('height', 1);
        s.appendChild(r);
      }
    });
    return s;
  }
  function armar() {
    R.caja = nodo('div', 'wsmo');
    R.seg = nodo('div', 'wsmo-seg'); R.seg.setAttribute('role', 'radiogroup'); R.seg.setAttribute('aria-label', 'Cómo hace las cosas');
    R.ops = {};
    MODOS.forEach(function (m) {
      var b = nodo('button', 'wsmo-op'); b.setAttribute('type', 'button'); b.setAttribute('role', 'radio'); b.setAttribute('data-m', m[0]);
      b.setAttribute('title', m[2]);
      b.appendChild(pixel(m[3])); b.appendChild(nodo('span', null, m[1]));
      b.onclick = function () { elegir(elegido(), m[0]); };
      R.ops[m[0]] = b; R.seg.appendChild(b);
    });
    R.pie = nodo('small', 'wsmo-pie');
    R.caja.appendChild(R.seg); R.caja.appendChild(R.pie);
  }
  /* la pinta (o la quita) en la barra: justo debajo de tus agentes. `puede`: el agente elegido puede hacer cosas en tu Mac */
  function pintar(puede) {
    if (puede !== undefined) S.puede = !!puede;
    var b = barra();
    if (!b || !S.puede || !elegido()) { if (R.caja && R.caja.parentNode) R.caja.remove(); return; }
    if (!R.caja) armar();
    if (R.caja.parentNode !== b) {
      var ref = (b.children || [])[1] || null;
      if (ref && b.insertBefore) b.insertBefore(R.caja, ref); else b.appendChild(R.caja);
      if (!R.oye && b.addEventListener) { R.oye = true; b.addEventListener('click', function () { setTimeout(function () { pintar(); }, 0); }); }
    }
    var a = agente(elegido()), m = de(elegido());
    R.caja.style.setProperty('--a', a && /^#[0-9a-fA-F]{6}$/.test(a.c || '') ? a.c : '#a594ff');
    MODOS.forEach(function (x) {
      R.ops[x[0]].classList.toggle('on', x[0] === m);
      R.ops[x[0]].setAttribute('aria-checked', x[0] === m ? 'true' : 'false');
      if (x[0] === m) R.pie.textContent = x[2];
    });
  }
  /* tu clic: cambia ya (sin esperar a nadie) y se lo dice a la app, que lo guarda para ese agente */
  function elegir(id, modo) {
    if (!id || !valido(modo)) return false;
    S.modos[id] = modo;
    host({ op: 'ficha_modo', agente: id, modo: modo });
    pintar();
    return true;
  }
  /* lo que dice la app (la verdad): el modo de cada agente y lo de fábrica */
  function poner(d) {
    if (!d) return;
    if (valido(d.de_fabrica)) S.deFabrica = d.de_fabrica;
    var ms = d.modos || {}, k;
    for (k in ms) if (Object.prototype.hasOwnProperty.call(ms, k) && valido(ms[k])) S.modos[k] = ms[k];
    pintar();
  }

  M.pintar = pintar; M.elegir = elegir; M.poner = poner; M.de = de; M.s = S;
  return M;
})();
