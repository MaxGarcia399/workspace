/* ================= el globo del recorrido guiado (29-nov · diseño decidido, sección 7) =================
   Parte de la burbuja: va en la caja de las manos, junto al nido (sus mismas zonas de clic). El monito se queda en su
   nido y cada paso del recorrido sale aquí, en un globo que le sale al nido, del color del agente:
     · «Agente · título» y, a la derecha, «N de M»;
     · el texto en máximo 4 renglones, con los números de sus marcas como circulitos ([1] y [2] en el texto son las marcas
       del paso; si no los trae, van al principio);
     · una barra delgada de tiempo: avanza solo al vencer y se pausa con el mouse encima o con «Pausa»;
     · «Atrás», «Pausa» y «Sigue» («Listo» en el último), y la ✕ arriba, que lo cierra de un golpe.
   Al terminar se va y el monito queda en «terminó» (con la ✕, se va sin «terminó»). Las marcas las pinta la capa de la
   pantalla (manos/senalar.js); este globo solo le dice a la app en qué paso va: host {op:'recorrido_paso', id, i},
   {op:'recorrido_pausa', id, si} y {op:'recorrido_fin', id, motivo: 'termino' | 'cerrado', i}. La app lo empieza con WSMRecorrido.empezar({id, agente, titulo, seg, pasos:
   [{texto, nums}]}) y lo corta con WSMRecorrido.cortar(id). Solo se anima transform y opacity. Todo con textContent. */
var WSMRecorrido = (function () {
  var S = null;               /* el recorrido de ahora */
  var vueltas = 0;            /* la vuelta del reloj: una sola a la vez */
  var M = {
    alHost: null,
    reloj: function () { return performance.now(); },
    cuadro: function (f) { requestAnimationFrame(f); }
  };

  function host(op) {
    if (M.alHost) { try { M.alHost(op); } catch (e) { } return; }
    try { WSM.host(op); } catch (e) { }
  }
  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function mono() { try { return WSM.mono(); } catch (e) { return null; } }
  function quieto() { try { return WSM.quieto(); } catch (e) { return false; } }
  function caja() { try { return WSM.piezas().manos || null; } catch (e) { return null; } }
  /* el agente del recorrido (el del turno); si no se conoce, el elegido */
  function agente(id) {
    var s = (typeof WSM !== 'undefined' && WSM.s) || {}, l = s.agentes || [], i;
    for (i = 0; i < l.length; i++) if (l[i].id === id) return l[i];
    for (i = 0; i < l.length; i++) if (l[i].id === s.elegido) return l[i];
    return l[0] || { n: 'Workspace', c: '#ffffff' };
  }
  function entero(v) { return typeof v === 'number' && isFinite(v) && v === Math.round(v) ? v : null; }

  /* lo que manda la app, revisado otra vez: de 1 a 6 pasos, cada uno con su texto y 1 o 2 números */
  function limpio(d) {
    if (!d || typeof d !== 'object' || typeof d.id !== 'string' || d.id.length < 8 || d.id.length > 80) return null;
    if (!Array.isArray(d.pasos) || !d.pasos.length || d.pasos.length > 6) return null;
    var pasos = [];
    for (var i = 0; i < d.pasos.length; i++) {
      var p = d.pasos[i];
      if (!p || typeof p.texto !== 'string' || !p.texto.trim() || !Array.isArray(p.nums) || !p.nums.length || p.nums.length > 2) return null;
      var nums = p.nums.map(entero);
      if (nums.some(function (n) { return n === null || n < 1; })) return null;
      pasos.push({ texto: p.texto.slice(0, 180), nums: nums });
    }
    var seg = entero(d.seg);
    return { id: d.id, agente: typeof d.agente === 'string' ? d.agente : '', titulo: String(d.titulo || 'Paso a paso').slice(0, 40),
      seg: seg !== null && seg >= 5 && seg <= 12 ? seg : 7, pasos: pasos };
  }

  /* ---------- los iconos (propios, sin emojis): pausa y seguir ---------- */
  function icono(que) {
    if (!document.createElementNS) return nodo('i', 'wsr-ico');
    var NS = 'http://www.w3.org/2000/svg', s = document.createElementNS(NS, 'svg');
    s.setAttribute('viewBox', '0 0 12 12'); s.setAttribute('width', '12'); s.setAttribute('height', '12');
    var forma = que === 'pausa' ? [['rect', { x: 2.5, y: 2, width: 2.5, height: 8, rx: .6 }], ['rect', { x: 7, y: 2, width: 2.5, height: 8, rx: .6 }]]
      : [['path', { d: 'M3.5 2.2L10 6L3.5 9.8z' }]];
    forma.forEach(function (f) {
      var e = document.createElementNS(NS, f[0]);
      Object.keys(f[1]).forEach(function (k) { e.setAttribute(k, f[1][k]); });
      s.appendChild(e);
    });
    return s;
  }

  /* ---------- el globo ---------- */
  function armar(k) {
    var a = agente(S.d.agente), c = /^#[0-9a-fA-F]{6}$/.test(a.c || '') ? a.c.toLowerCase() : '#ffffff';
    S.c = c;
    var n = S.n = { g: nodo('div', 'wsr-globo') };
    n.g.style.setProperty('--c', c);
    n.g.style.setProperty('--acx', (typeof claroHex === 'function' ? claroHex(c) : true) ? '#1b1530' : '#ffffff');
    var gh = nodo('div', 'wsr-gh');
    n.quien = nodo('b', null, String(a.n || '').slice(0, 40)); n.tit = nodo('span', 't'); n.cuenta = nodo('span', 'n');
    /* la ✕: lo cierra de un golpe (ya entendiste: no hace falta darle «Sigue» hasta el final) */
    n.x = nodo('button', 'x', '\u00d7'); n.x.type = 'button'; n.x.title = 'Cerrar el recorrido';
    n.x.setAttribute('aria-label', 'Cerrar el recorrido');
    n.x.onclick = function () { cerrar(); };
    [n.quien, n.tit, n.cuenta, n.x].forEach(function (x) { gh.appendChild(x); });
    n.txt = nodo('div', 'wsr-gt');
    var ti = nodo('div', 'wsr-tiempo'); n.barra = nodo('i'); ti.appendChild(n.barra);
    var gb = nodo('div', 'wsr-gb');
    n.atras = nodo('button', 'at', 'Atrás'); n.pausa = nodo('button', 'pausa'); n.sigue = nodo('button', 'sg', 'Sigue');
    n.atras.onclick = function () { atras(); };
    n.pausa.onclick = function () { pausar(); };
    n.sigue.onclick = function () { siguiente(); };
    [n.atras, n.pausa, n.sigue].forEach(function (b) { b.type = 'button'; gb.appendChild(b); });
    [gh, n.txt, ti, gb].forEach(function (x) { n.g.appendChild(x); });
    /* el mouse encima lo detiene (para leer con calma) */
    n.g.addEventListener('mouseenter', function () { if (S) S.encima = true; });
    n.g.addEventListener('mouseleave', function () { if (S) S.encima = false; });
    try { WSM.acomodar(function () { k.appendChild(n.g); }); } catch (e) { k.appendChild(n.g); }
  }
  function circulo(num) { return nodo('i', null, String(num)); }
  /* el texto con sus circulitos: [1] y [2] son las marcas del paso; sin ellos, sus números van al principio */
  function texto(dest, t, nums) {
    dest.textContent = '';
    if (!/\[[12]\]/.test(t)) nums.forEach(function (x) { dest.appendChild(circulo(x)); dest.appendChild(document.createTextNode(' ')); });
    String(t).split(/(\[[12]\])/).forEach(function (s) {
      var m = /^\[([12])\]$/.exec(s);
      if (m) { var x = nums[+m[1] - 1]; if (x) dest.appendChild(circulo(x)); }
      else if (s) dest.appendChild(document.createTextNode(s));
    });
  }
  function pintarPausa() {
    var b = S.n.pausa, si = S.pausa;
    b.textContent = ''; b.appendChild(icono(si ? 'sigue' : 'pausa'));
    b.title = si ? 'Seguir' : 'Pausa';
    b.setAttribute('aria-label', b.title);
    S.n.g.classList.toggle('en-pausa', si);
  }
  function pintar() {
    var d = S.d, p = d.pasos[S.i], n = S.n;
    n.tit.textContent = '\u00a0· ' + d.titulo;           /* el espacio no se pierde al principio */
    n.cuenta.textContent = (S.i + 1) + ' de ' + d.pasos.length;
    texto(n.txt, p.texto, p.nums);
    n.atras.disabled = S.i === 0;
    n.sigue.textContent = S.i < d.pasos.length - 1 ? 'Sigue' : 'Listo';
    pintarPausa();
    n.barra.style.transform = 'scaleX(0)';
    var m = mono(); if (m && m.setEstado) m.setEstado('pregunta');       /* se queda en su nido, atento */
  }
  function avisar() { host({ op: 'recorrido_paso', id: S.id, i: S.i }); }

  /* ---------- el reloj: corre solo; se detiene con el mouse encima o con «Pausa» ---------- */
  function correr() {
    var v = ++vueltas;
    (function cuadro() {
      if (!S || v !== vueltas) return;
      tic();
      if (S && v === vueltas) M.cuadro(cuadro);
    })();
  }
  function tic(ahora) {
    if (!S) return;
    ahora = ahora == null ? M.reloj() : ahora;
    var dt = Math.max(0, ahora - S.t0); S.t0 = ahora;
    if (!S.pausa && !S.encima) S.restante -= dt;
    S.n.barra.style.transform = 'scaleX(' + (1 - Math.max(0, S.restante) / S.total).toFixed(4) + ')';
    if (S.restante <= 0) siguiente();
  }
  function ir(i) { S.i = i; S.restante = S.total; S.t0 = M.reloj(); pintar(); avisar(); }
  function siguiente() {
    if (!S) return;
    if (S.i < S.d.pasos.length - 1) ir(S.i + 1);
    else terminar('termino');
  }
  function atras() { if (S && S.i > 0) ir(S.i - 1); }
  function pausar() {
    if (!S) return;
    S.pausa = !S.pausa;
    pintarPausa();
    host({ op: 'recorrido_pausa', id: S.id, si: S.pausa });
  }

  /* ---------- empezar y terminar ---------- */
  function empezar(d) {
    var x = limpio(d), k = caja();
    if (!x || !k) return 'no';
    if (S) quitar();
    S = { id: x.id, d: x, i: 0, pausa: false, encima: false, total: x.seg * 1000, restante: x.seg * 1000, t0: M.reloj(), n: null };
    armar(k);
    pintar();
    avisar();
    correr();
    return 'ok';
  }
  function quitar() {
    var g = S.n.g;
    S = null; vueltas++;
    try { WSM.salir(g, 260, function () { g.remove(); }); } catch (e) { g.remove(); }
  }
  /* terminó (pasó por todos sus pasos): se va y el monito queda en «terminó»; cerrado con la ✕, se va y el monito
     vuelve a estar libre */
  function terminar(motivo) {
    var id = S.id, i = S.i;
    quitar();
    host({ op: 'recorrido_fin', id: id, motivo: motivo, i: i });
    var m = mono();
    if (!m || !m.setEstado) return;
    if (motivo !== 'termino') { m.setEstado('libre'); return; }
    m.setEstado('termino'); if (!quieto() && m.salta) m.salta(1.05);
  }
  function cerrar() { if (S) terminar('cerrado'); }
  /* la app lo corta (otro señalar u otro recorrido): se va sin avisar «fin» */
  function cortar(id) {
    if (!S || (id && id !== S.id)) return false;
    quitar();
    return true;
  }

  M.empezar = function (d) { try { return empezar(d); } catch (e) { return 'no'; } };
  M.cortar = cortar;
  M.tic = function () { tic(); };
  /* el color del agente del globo (la app lo usa para sus marcas: todo va del mismo color) */
  M.color = function () { return S ? S.c : ''; };
  M.estado = function () { return S ? { id: S.id, i: S.i, de: S.d.pasos.length, pausa: S.pausa } : null; };
  return M;
})();
