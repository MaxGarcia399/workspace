/* ================= señalar: el monito vuela por tu pantalla (F1, «manos») =================
   Una capa transparente por pantalla: la app de la Mac (MonitoEscritorio) la pone encima de todo, en todos los
   escritorios, y deja pasar los clics. El monito es el MISMO de la página y de la esquina (Monito, de
   web/front/src/10_monitos.js), con la forma y el color del agente: sale del nido, vuela en arco hasta lo que te
   enseña, lo ilumina con un anillo suave y sus esquinas pixel, dice qué es en una etiqueta y regresa. Nunca hace clic
   ni escribe: solo enseña.
   Idea de Clicky y OpenClicky (MIT, ver escritorio/mac/NOTICE.md): el vuelo en arco con el cuerpo que se estira y
   la etiqueta junto al objetivo. Aquí con el lenguaje del sitio: lo que se mueve va con resorte suave y lo pixel
   (estela, esquinas, salida) va en escalón.

   La app manda tramos (uno por pantalla) con WSS.tramo({c, f, desde, pasos, hasta}) en coordenadas de ESTA pantalla
   (puntos, arriba-izquierda); la capa contesta por webkit.messageHandlers.capa: {op:'listo'}, {op:'paso', n} al llegar
   a cada paso y {op:'fin'} al terminar el tramo. */
var WSS = (function () {
  var PX = 76;
  var R = {}, M = null, VIVO = 0;
  var QUIETO = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  var W = { alHost: null };

  function host(op) {
    if (W.alHost) { try { W.alHost(op); } catch (e) { } return; }
    try { window.webkit.messageHandlers.capa.postMessage(op); } catch (e) { }
  }
  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function vivo(tk) { return tk === VIVO; }
  function dormir(ms) { return new Promise(function (ok) { setTimeout(ok, ms); }); }
  function acotar(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function contraste(c) { try { return claro(c) ? '#151518' : '#ffffff'; } catch (e) { return '#151518'; } }

  /* cubic-bezier(x1,y1,x2,y2) como función de 0…1 (la misma curva que en CSS) */
  function curvaCSS(x1, y1, x2, y2) {
    function b(t, p1, p2) { var u = 1 - t; return 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t; }
    function db(t, p1, p2) { var u = 1 - t; return 3 * u * u * p1 + 6 * u * t * (p2 - p1) + 3 * t * t * (1 - p2); }
    return function (x) {
      if (x <= 0) return 0; if (x >= 1) return 1;
      var t = x;
      for (var i = 0; i < 8; i++) { var d = db(t, x1, x2); if (Math.abs(d) < 1e-5) break; t -= (b(t, x1, x2) - x) / d; t = acotar(t, 0, 1); }
      return b(t, y1, y2);
    };
  }
  var VUELO = curvaCSS(.45, 0, .25, 1);       /* despega con calma y llega suave */

  /* ---------- armar ---------- */
  function montar() {
    R.raiz = document.getElementById('wss') || document.body;
    R.yo = nodo('div', 'wss-yo'); R.yo.hidden = true;
    R.cuerpo = nodo('div', 'wss-cuerpo'); R.yo.appendChild(R.cuerpo);
    R.raiz.appendChild(R.yo);
    host({ op: 'listo' });
  }
  function quien(c, f) {
    c = /^#[0-9a-fA-F]{6}$/.test(c || '') ? c.toLowerCase() : '#ffffff';
    if (!M || M.c !== c || M.f !== f) {
      R.cuerpo.textContent = '';
      M = new Monito(c, FORMAS6.indexOf(f) >= 0 ? f : 'bolita', PX);
      M.setEstado('libre'); M.quieto = true;
      R.cuerpo.appendChild(M.el);
    }
    R.raiz.style.setProperty('--c', c); R.raiz.style.setProperty('--acx', contraste(c));
    R.mw = PX; R.mh = PX * 133 / 118;
  }
  function poner(p) { R.pos = { x: p.x, y: p.y }; R.yo.style.transform = 'translate(' + p.x.toFixed(1) + 'px,' + p.y.toFixed(1) + 'px)'; }
  function cuerpo(rot, sx, sy) { R.cuerpo.style.transform = 'rotate(' + rot.toFixed(2) + 'deg) scale(' + sx.toFixed(3) + ',' + sy.toFixed(3) + ')'; }
  function mirar(dx, dy) { if (!M) return; var d = Math.hypot(dx, dy) || 1; M.tgx = dx / d * 6; M.tgy = dy / d * 4.4; }

  /* dónde se para el monito junto a lo que enseña: a la derecha si cabe, si no a la izquierda, si no encima */
  function junto(t) {
    var w = innerWidth, h = innerHeight, gap = 12, der = t.x + t.w + gap + R.mw <= w - 6;
    var x = der ? t.x + t.w + gap : t.x - gap - R.mw, y = t.y + t.h / 2 - R.mh * .6;
    if (!der && x < 6) { x = acotar(t.x + t.w / 2 - R.mw / 2, 6, w - R.mw - 6); y = t.y - R.mh - gap; if (y < 6) y = t.y + t.h + gap; der = false; }
    return { x: acotar(x, 6, w - R.mw - 6), y: acotar(y, 6, h - R.mh - 6), der: der };
  }

  /* ---------- el vuelo: arco con el cuerpo que se estira, estela pixel y aterrizaje con resorte ---------- */
  function volar(b, tk) {
    var a = R.pos, dx = b.x - a.x, dy = b.y - a.y, dist = Math.hypot(dx, dy);
    if (QUIETO || dist < 2) { poner(b); return Promise.resolve(vivo(tk)); }
    var dur = acotar(420 + dist * .5, 560, 1250);
    /* el punto de control: hacia arriba de la línea (perpendicular), más alto si el viaje es largo */
    var nx = -dy / (dist || 1), ny = dx / (dist || 1); if (ny > 0) { nx = -nx; ny = -ny; }
    var alto = acotar(dist * .24, 46, 170), cx = (a.x + b.x) / 2 + nx * alto, cy = (a.y + b.y) / 2 + ny * alto;
    mirar(dx, dy); M.salta(.5);
    var agacha = R.cuerpo.animate([{ transform: 'scale(1,1)' }, { transform: 'scale(1.14,.84)' }], { duration: 130, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'forwards' });
    return new Promise(function (fin) {
      agacha.onfinish = function () {
        agacha.cancel();
        var t0 = performance.now(), cuadro = 0, antes = { x: a.x, y: a.y };
        function paso(ahora) {
          if (!vivo(tk)) { fin(false); return; }
          var lin = acotar((ahora - t0) / dur, 0, 1), p = VUELO(lin), u = 1 - p;
          var x = u * u * a.x + 2 * u * p * cx + p * p * b.x, y = u * u * a.y + 2 * u * p * cy + p * p * b.y;
          var vx = x - antes.x; antes = { x: x, y: y };
          poner({ x: x, y: y });
          var estira = Math.sin(Math.PI * lin);
          cuerpo(acotar(vx * 1.6, -13, 13), 1 - .08 * estira, 1 + .13 * estira);
          if (++cuadro % 3 === 0 && lin < .92) estela(x + R.mw / 2, y + R.mh * .78);
          if (lin < 1) requestAnimationFrame(paso);
          else {
            cuerpo(0, 1, 1);
            R.cuerpo.animate([{ transform: 'scale(1.2,.8)' }, { transform: 'scale(.95,1.06)', offset: .45 }, { transform: 'scale(1,1)' }],
              { duration: 440, easing: 'cubic-bezier(.2,.8,.2,1)' });
            M.gel.vel += (dx < 0 ? -1 : 1) * 55;
            fin(true);
          }
        }
        requestAnimationFrame(paso);
      };
    });
  }
  function estela(x, y) {
    var q = nodo('i', 'wss-px'), s = 4 + Math.round(Math.random() * 3);
    q.style.left = (x - s / 2 + (Math.random() - .5) * 10).toFixed(0) + 'px'; q.style.top = (y - s / 2 + (Math.random() - .5) * 6).toFixed(0) + 'px';
    q.style.width = q.style.height = s + 'px';
    q.addEventListener('animationend', function () { q.remove(); });
    R.raiz.appendChild(q);
  }
  /* un «puf» pixel: cuadritos que salen en escalón (al entrar o salir por otra pantalla) */
  function puf(x, y) {
    if (QUIETO) return;
    for (var i = 0; i < 10; i++) {
      var q = nodo('i', 'wss-puf'), a = i / 10 * Math.PI * 2 + Math.random() * .4, d = 26 + Math.random() * 18;
      q.style.left = x + 'px'; q.style.top = y + 'px';
      q.style.setProperty('--dx', (Math.cos(a) * d).toFixed(0) + 'px'); q.style.setProperty('--dy', (Math.sin(a) * d).toFixed(0) + 'px');
      q.addEventListener('animationend', function (e) { e.target.remove(); });
      R.raiz.appendChild(q);
    }
  }
  function aparecer(p, tk) {
    poner(p); R.yo.hidden = false; puf(p.x + R.mw / 2, p.y + R.mh * .6);
    if (QUIETO) return dormir(60).then(function () { return vivo(tk); });
    var an = R.cuerpo.animate([{ transform: 'scale(0)', opacity: 0 }, { transform: 'scale(1.08)', opacity: 1, offset: .6 }, { transform: 'scale(1)', opacity: 1 }],
      { duration: 420, easing: 'cubic-bezier(.2,.9,.25,1.15)' });
    return new Promise(function (ok) { an.onfinish = function () { ok(vivo(tk)); }; });
  }
  function desaparecer(tk) {
    puf(R.pos.x + R.mw / 2, R.pos.y + R.mh * .6);
    if (QUIETO) { R.yo.hidden = true; return dormir(60).then(function () { return vivo(tk); }); }
    var an = R.cuerpo.animate([{ transform: 'scale(1.1,.86)' }, { transform: 'scale(0)', opacity: 0 }], { duration: 260, easing: 'cubic-bezier(.4,0,.2,1)', fill: 'forwards' });
    return new Promise(function (ok) { an.onfinish = function () { R.yo.hidden = true; an.cancel(); ok(vivo(tk)); }; });
  }

  /* ---------- lo que enseña: anillo suave, esquinas pixel y la etiqueta que se escribe sola ---------- */
  /* la etiqueta va pegada a lo que enseña, sin tapar al monito ni salirse de la pantalla: abajo o arriba, alineada a
     la izquierda o a la derecha del anillo; si nada cabe, debajo del monito */
  function dondeEtiqueta(r, ew, eh, mon) {
    var sep = 12, W = innerWidth, H = innerHeight;
    var cand = [[r.x, r.y + r.h + sep], [r.x + r.w - ew, r.y + r.h + sep], [r.x, r.y - eh - sep], [r.x + r.w - ew, r.y - eh - sep]];
    if (mon) cand.push([mon.x + R.mw / 2 - ew / 2, mon.y + R.mh + 6], [mon.x + R.mw / 2 - ew / 2, mon.y - eh - 6]);
    function choca(x, y) { return mon && x < mon.x + R.mw + 4 && x + ew > mon.x - 4 && y < mon.y + R.mh + 4 && y + eh > mon.y - 4; }
    for (var i = 0; i < cand.length; i++) {
      var c = cand[i];
      if (c[0] >= 8 && c[1] >= 8 && c[0] + ew <= W - 8 && c[1] + eh <= H - 8 && !choca(c[0], c[1])) return { x: c[0], y: c[1] };
    }
    return { x: acotar(r.x, 8, W - ew - 8), y: acotar(r.y + r.h + sep, 8, H - eh - 8) };
  }
  function iluminar(t, etiqueta, n, de, mon) {
    var g = [], pad = t.punto ? 0 : 6, an = nodo('div', 'wss-anillo' + (t.punto ? ' punto' : ''));
    var x = t.x - pad, y = t.y - pad, w = t.w + pad * 2, h = t.h + pad * 2;
    /* un punto suelto (sin elemento ni texto): «por aquí», más amplio y punteado, sin prometer precisión */
    if (t.punto) { w = h = 76; x = t.x + t.w / 2 - 38; y = t.y + t.h / 2 - 38; }
    an.style.left = x + 'px'; an.style.top = y + 'px'; an.style.width = w + 'px'; an.style.height = h + 'px';
    ['a', 'b', 'c', 'd'].forEach(function (k) { an.appendChild(nodo('i', 'wss-esq ' + k)); });
    R.raiz.appendChild(an); g.push(an);
    if (etiqueta || de > 1) {
      var et = nodo('div', 'wss-etq');
      if (de > 1) { var nn = nodo('b', 'n'); for (var i = 1; i <= de; i++) nn.appendChild(nodo('i', i < n ? 'h' : i === n ? 'a' : '')); et.appendChild(nn); }
      var tx = nodo('span', 't'); et.appendChild(tx);
      var cur = nodo('i', 'cur'); et.appendChild(cur);
      R.raiz.appendChild(et); g.push(et);
      /* se mide con el texto completo y luego se escribe: así no brinca. Una frase larga baja de renglón (nunca se
         corta); su tamaño queda fijo desde el principio */
      tx.textContent = etiqueta || '';
      if (et.scrollWidth > et.clientWidth + 1 || (etiqueta || '').length > 38) et.classList.add('larga');
      var ew = et.offsetWidth, eh = et.offsetHeight; tx.textContent = '';
      var lugar = dondeEtiqueta({ x: x, y: y, w: w, h: h }, ew, eh, mon);
      et.style.left = lugar.x + 'px'; et.style.top = lugar.y + 'px';
      et.style.minWidth = ew + 'px'; et.style.minHeight = eh + 'px';
      g.escrita = escribir(tx, cur, etiqueta || '');
    }
    return g;
  }
  /* se escribe sola a ~22 ms por letra, POR TIEMPO (cuántas letras van según el reloj, en cada cuadro): si la página se
     frena un momento, se pone al día en vez de quedarse a medias. → cuánto tarda en estar entera (ms) */
  function escribir(tx, cur, s) {
    if (QUIETO || !s) { tx.textContent = s; cur.remove(); return 0; }
    var tk = VIVO, t0 = performance.now(), dura = s.length * 22;
    (function letra() {
      if (!vivo(tk) || !tx.isConnected) return;
      var n = Math.min(s.length, Math.ceil((performance.now() - t0) / 22));
      if (tx.textContent.length !== n) tx.textContent = s.slice(0, n);
      if (n < s.length) requestAnimationFrame(letra);
      else setTimeout(function () { cur.classList.add('fin'); }, 650);
    })();
    setTimeout(function () { if (vivo(tk) && tx.isConnected && tx.textContent !== s) tx.textContent = s; }, dura + 120);
    return dura;
  }
  function apagar(g) {
    g.forEach(function (n) { n.classList.add('sale'); setTimeout(function () { n.remove(); }, 300); });
  }

  /* ---------- un tramo: los pasos de esta pantalla ---------- */
  async function tramo(T) {
    var tk = ++VIVO;
    limpiar(false);
    quien(T.c, T.f);
    var pasos = T.pasos || [];
    if (T.desde) { poner(T.desde); R.yo.hidden = false; }
    else if (pasos.length) { if (!(await aparecer(junto(pasos[0]), tk))) return; }
    else if (T.hasta) { if (!(await aparecer(T.hasta, tk))) return; }
    for (var i = 0; i < pasos.length; i++) {
      var t = pasos[i], j = junto(t);
      if (!(await volar(j, tk))) return;
      mirar(j.der ? -1 : 1, 0); M.modoOjo = 'feliz'; M.sx = 1.12; M.sy = .88;
      var g = iluminar(t, t.etiqueta, t.n || i + 1, t.de || pasos.length, j);
      host({ op: 'paso', n: t.n || i + 1 });
      setTimeout(function () { if (!M) return; M.modoOjo = 'normal'; M.signo('exclama', { donde: j.der ? 'izq' : 'der', esc: .8, sube: 8 }); }, 480);
      /* lo que pide la app, pero nunca menos que escribir la frase entera y leerla (~60 ms por letra) */
      var txt = t.etiqueta || '';
      await dormir(Math.max(t.ms || 2600, (g.escrita || 0) + 900 + txt.length * 38));
      if (!vivo(tk)) { apagar(g); return; }
      apagar(g);
      await dormir(140);
    }
    if (T.hasta) {
      if (pasos.length && !(await volar(T.hasta, tk))) return;
      M.tgx = 0; M.tgy = 0;
      await dormir(240);
    } else if (!(await desaparecer(tk))) return;
    if (!vivo(tk)) return;
    host({ op: 'fin' });
  }
  function limpiar(todo) {
    R.raiz.querySelectorAll('.wss-anillo,.wss-etq,.wss-px,.wss-puf').forEach(function (n) { n.remove(); });
    if (todo) R.yo.hidden = true;
  }
  /* para la app: corta lo que esté haciendo (llegó otro señalar o se cerró) */
  function cortar() { VIVO++; limpiar(true); if (F.toque) F.toque(null); quitarFantasma(); }

  /* ================= el cursor fantasma (A2 · modo «Míralo», en vivo) =================
     Cuando tu Compañero actúa en vivo, lo que ves NO es tu flecha: es SU cursor, una flecha pixel del color del agente
     con su carita colgando y una etiqueta que dice qué va a hacer. Vuela con calma hasta el elemento (estela pixel),
     se queda con el anillo y «Luna · voy a apretar: Reproducir», hace el «toque» (una onda pixel) y enseña el
     resultado. Solo PINTA: quien toca de verdad es la mano de la app (por accesibilidad); tu mouse no se mueve.

     La app manda  WSS.fantasma({c, f, quien, desde, espera, pasos: [{x, y, w, h, verbo, nombre, n, de, repeticion,
     resultado}]})  y la capa contesta {op:'llego', n} (ya está sobre el elemento, con su anillo), {op:'etq', x, y,
     w, h} (dónde quedó su etiqueta: ahí pega la app su «Parar» rojo), {op:'tocado', n} y {op:'fin'}.
       · espera: true   → se queda parado hasta WSS.toque({ok, texto}) (lo manda la app cuando la mano terminó; o
                          WSS.cortar() si dijiste que no). Es el de verdad.
       · sin espera     → el «toque» sale solo: es la REPETICIÓN («Míralo»), que no hace nada.
     WSS.decir(verbo) cambia la frase (de «quiere apretar» a «voy a apretar»); WSS.pausa({si, texto}) lo detiene
     («Pausé: estás aquí. ¿Sigo?»). Todo con textContent. */
  var F = { n: null, toque: null };
  /* la flecha pixel: X = orilla oscura, o = su color. 11 × 17 cuadritos */
  var FLECHA = ['X..........', 'XX.........', 'XoX........', 'XooX.......', 'XoooX......', 'XooooX.....', 'XoooooX....', 'XooooooX...',
    'XoooooooX..', 'XooooooooX.', 'XoooooXXXXX', 'XooXooX....', 'XoX.XooX...', 'XX..XooX...', 'X....XooX..', '.....XooX..', '......XX...'];
  var CELDA = 2;
  function flecha() {
    if (!document.createElementNS) return nodo('i', 'wss-f-flecha');
    var NS = 'http://www.w3.org/2000/svg', s = document.createElementNS(NS, 'svg');
    s.setAttribute('class', 'wss-f-flecha'); s.setAttribute('width', 11 * CELDA); s.setAttribute('height', 17 * CELDA);
    s.setAttribute('viewBox', '0 0 11 17'); s.setAttribute('shape-rendering', 'crispEdges');
    FLECHA.forEach(function (fila, y) {
      for (var x = 0; x < fila.length; x++) {
        var k = fila.charAt(x); if (k === '.') continue;
        var r = document.createElementNS(NS, 'rect');
        r.setAttribute('x', x); r.setAttribute('y', y); r.setAttribute('width', 1); r.setAttribute('height', 1);
        r.setAttribute('class', k === 'X' ? 'o' : 'c');
        s.appendChild(r);
      }
    });
    return s;
  }
  function armarFantasma(T) {
    var c = /^#[0-9a-fA-F]{6}$/.test(T.c || '') ? T.c.toLowerCase() : '#a594ff';
    R.raiz.style.setProperty('--c', c); R.raiz.style.setProperty('--acx', contraste(c));
    var n = nodo('div', 'wss-f'); n.hidden = true;
    var punta = nodo('div', 'wss-f-punta'); punta.appendChild(flecha()); n.appendChild(punta);
    var cara = nodo('div', 'wss-f-cara');
    try { var m = new Monito(c, FORMAS6.indexOf(T.f) >= 0 ? T.f : 'bolita', 26); m.setEstado('libre'); m.quieto = true; cara.appendChild(m.el); F.mono = m; } catch (e) { }
    n.appendChild(cara);
    var et = nodo('div', 'wss-f-etq'), q = nodo('b', 'q'), v = nodo('span', 'v'), o = nodo('span', 'o');
    et.appendChild(q); et.appendChild(v); et.appendChild(o); n.appendChild(et);
    R.raiz.appendChild(n);
    F.n = n; F.punta = punta; F.etq = et; F.q = q; F.v = v; F.o = o; F.quien = String(T.quien || '').slice(0, 40);
    return n;
  }
  function ponerF(p) { F.pos = { x: p.x, y: p.y }; F.n.style.transform = 'translate(' + p.x.toFixed(1) + 'px,' + p.y.toFixed(1) + 'px)'; }
  /* dónde apunta la punta: un poco abajo del centro del elemento (que no tape su texto) */
  function puntaEn(t) { return { x: t.x + t.w * .5, y: t.y + t.h * .62 }; }
  /* la frase: «Luna · voy a apretar: Reproducir». El nombre del elemento lo dio el sistema: va como texto y recortado */
  function frase(verbo, nombre, clase) {
    F.q.textContent = F.quien; F.v.textContent = (F.quien ? ' · ' : '') + String(verbo || '').slice(0, 60);
    var nom = String(nombre || '').slice(0, 60);
    F.o.textContent = nom ? ': ' + nom : '';
    F.etq.className = 'wss-f-etq' + (clase ? ' ' + clase : '');
    acomodarEtq();
  }
  /* la etiqueta va a la derecha de la flecha; si no cabe, a la izquierda; si abajo no cabe, arriba */
  function acomodarEtq() {
    if (!F.n || !F.pos) return;
    F.etq.classList.remove('izq', 'arriba');
    var w = F.etq.offsetWidth || 0, h = F.etq.offsetHeight || 0;
    if (F.pos.x + 44 + w > innerWidth - 8) F.etq.classList.add('izq');
    if (F.pos.y + 30 + h > innerHeight - 8) F.etq.classList.add('arriba');
    avisarEtq();
  }
  function avisarEtq() {
    if (!F.n || F.n.hidden) return;
    var r = F.etq.getBoundingClientRect ? F.etq.getBoundingClientRect() : null;
    if (r && r.width) host({ op: 'etq', x: r.left, y: r.top, w: r.width, h: r.height });
  }
  function volarF(b, tk) {
    var a = F.pos, dx = b.x - a.x, dy = b.y - a.y, dist = Math.hypot(dx, dy);
    if (QUIETO || dist < 2) { ponerF(b); return Promise.resolve(vivo(tk)); }
    var dur = acotar(360 + dist * .32, 420, 900);
    var nx = -dy / (dist || 1), ny = dx / (dist || 1); if (ny > 0) { nx = -nx; ny = -ny; }
    var alto = acotar(dist * .16, 24, 110), cx = (a.x + b.x) / 2 + nx * alto, cy = (a.y + b.y) / 2 + ny * alto;
    F.n.classList.add('vuela');
    return new Promise(function (fin) {
      var t0 = performance.now(), cuadro = 0;
      function paso(ahora) {
        if (!vivo(tk)) { fin(false); return; }
        var lin = acotar((ahora - t0) / dur, 0, 1), p = VUELO(lin), u = 1 - p;
        var x = u * u * a.x + 2 * u * p * cx + p * p * b.x, y = u * u * a.y + 2 * u * p * cy + p * p * b.y;
        ponerF({ x: x, y: y });
        if (++cuadro % 2 === 0 && lin < .94) estela(x + 6, y + 14);
        if (lin < 1) requestAnimationFrame(paso);
        else {
          F.n.classList.remove('vuela');
          F.punta.animate([{ transform: 'scale(1.18)' }, { transform: 'scale(.94)', offset: .5 }, { transform: 'scale(1)' }], { duration: 300, easing: 'cubic-bezier(.2,.8,.2,1)' });
          fin(true);
        }
      }
      requestAnimationFrame(paso);
    });
  }
  /* el «toque»: la flecha se hunde y sale una onda pixel (tres cuadros en escalón) */
  function onda(p) {
    if (QUIETO) return;
    for (var i = 0; i < 3; i++) {
      var q = nodo('i', 'wss-f-onda'); q.style.left = p.x + 'px'; q.style.top = p.y + 'px'; q.style.animationDelay = (i * 90) + 'ms';
      q.addEventListener('animationend', function (e) { e.target.remove(); });
      R.raiz.appendChild(q);
    }
  }
  function hundir() {
    if (QUIETO) return dormir(40);
    var an = F.punta.animate([{ transform: 'scale(1)' }, { transform: 'scale(.72) translate(1px,2px)', offset: .4 }, { transform: 'scale(1)' }], { duration: 260, easing: 'steps(4)' });
    return new Promise(function (ok) { an.onfinish = ok; });
  }
  function anilloF(t) {
    var an = nodo('div', 'wss-anillo fan'), pad = 5;
    an.style.left = (t.x - pad) + 'px'; an.style.top = (t.y - pad) + 'px'; an.style.width = (t.w + pad * 2) + 'px'; an.style.height = (t.h + pad * 2) + 'px';
    ['a', 'b', 'c', 'd'].forEach(function (k) { an.appendChild(nodo('i', 'wss-esq ' + k)); });
    R.raiz.appendChild(an);
    return an;
  }
  function esperarToque(tk) {
    return new Promise(function (ok) { F.toque = function (d) { F.toque = null; ok(vivo(tk) ? (d || {}) : null); }; });
  }
  async function fantasma(T) {
    var tk = ++VIVO;
    limpiar(true); quitarFantasma();
    var pasos = (T && T.pasos) || [];
    if (!pasos.length) { host({ op: 'fin' }); return; }
    armarFantasma(T);
    var p0 = puntaEn(pasos[0]);
    var ini = T.desde ? { x: +T.desde.x || 0, y: +T.desde.y || 0 } : { x: acotar(p0.x + 150, 20, innerWidth - 60), y: acotar(p0.y + 110, 20, innerHeight - 60) };
    ponerF(QUIETO ? p0 : ini); F.n.hidden = false;
    frase(pasos[0].verbo, pasos[0].nombre, pasos[0].repeticion ? 'rep' : '');
    if (!QUIETO) { puf(ini.x + 8, ini.y + 12); F.n.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 180, easing: 'steps(3)' }); }
    for (var i = 0; i < pasos.length; i++) {
      var t = pasos[i], n = t.n || i + 1;
      frase(t.verbo, t.nombre, t.repeticion ? 'rep' : '');
      if (!(await volarF(puntaEn(t), tk))) return;
      var an = anilloF(t);
      acomodarEtq();
      host({ op: 'llego', n: n });
      var d;
      if (T.espera) {
        d = await esperarToque(tk);
        if (!d) { an.remove(); return; }
      } else {
        await dormir(QUIETO ? 500 : 400);
        if (!vivo(tk)) { an.remove(); return; }
        d = { ok: true, texto: t.resultado || '' };
      }
      onda(puntaEn(t));
      await hundir();
      if (!vivo(tk)) { an.remove(); return; }
      host({ op: 'tocado', n: n });
      /* el resultado: lo que se comprobó, con palabras de la app («✓ Ahora dice…», «~ Lo apreté; no vi que cambiara nada») */
      var texto = String(d.texto || '').slice(0, 200);
      if (texto) { F.q.textContent = ''; F.v.textContent = (d.ok === false ? '~ ' : '✓ ') + texto; F.o.textContent = ''; F.etq.className = 'wss-f-etq ' + (d.ok === false ? 'duda' : 'bien'); acomodarEtq(); }
      await dormir(texto ? 800 : 260);
      apagar([an]);
      if (!vivo(tk)) return;
    }
    if (!QUIETO) puf(F.pos.x + 8, F.pos.y + 12);
    quitarFantasma();
    host({ op: 'fin' });
  }
  function quitarFantasma() {
    if (F.n) F.n.remove();
    F.n = null; F.toque = null; F.mono = null; F.pos = null;
    R.raiz.querySelectorAll('.wss-f,.wss-f-onda,.wss-anillo.fan').forEach(function (n) { n.remove(); });
  }
  W.fantasma = function (T) { fantasma(T || {}); return true; };
  W.toque = function (d) { if (F.toque) { F.toque(d); return true; } return false; };
  W.decir = function (verbo) { if (F.n) { F.v.textContent = (F.quien ? ' · ' : '') + String(verbo || '').slice(0, 60); acomodarEtq(); } };
  W.pausa = function (d) {
    if (!F.n) return;
    var si = !!(d && d.si);
    F.n.classList.toggle('pausa', si);
    if (si) { F.antes = [F.q.textContent, F.v.textContent, F.o.textContent, F.etq.className]; F.q.textContent = ''; F.v.textContent = String(d.texto || 'Pausé: estás aquí. ¿Sigo?').slice(0, 80); F.o.textContent = ''; F.etq.className = 'wss-f-etq pausa'; }
    else if (F.antes) { F.q.textContent = F.antes[0]; F.v.textContent = F.antes[1]; F.o.textContent = F.antes[2]; F.etq.className = F.antes[3]; F.antes = null; }
    acomodarEtq();
  };
  W.hayFantasma = function () { return !!F.n; };

  W.montar = montar; W.tramo = function (T) { tramo(T); return true; }; W.cortar = cortar; W.mono = function () { return M; };

  /* ================= los recorridos guiados (29-nov · diseño decidido, sección 7): las marcas de cada paso =================
     El monito se queda en su nido y el globo del paso lo pinta la burbuja (escritorio/web/src/25_recorrido.js). Aquí solo
     se PINTA lo que la app ya acomodó (LogicaRecorrido.swift · Acomodador), en su orden fijo: marcas, números, etiquetas y
     la flecha (abajo de todo). La app manda WSS.recorrido({c, marcas, numeros, etiquetas, flecha}) cada vez que algo
     cambia (otro paso; su control se movió o desapareció) y WSS.recorrido(null) al terminar. Cada pieza tiene su llave
     (su número): la que ya está se queda y solo se recorre; la nueva entra; la que ya no va se apaga. Nada se redibuja
     entero y solo se anima transform y opacity. Todo con textContent. */
  var RC = { raiz: null, svg: null, punta: null, marcas: {}, numeros: {}, etiquetas: {}, flecha: null };
  var SVGNS = 'http://www.w3.org/2000/svg';
  var TIPOS = { anillo: 1, area: 1, circulo: 1, subrayado: 1 };
  function cifra(v) { v = +v; return isFinite(v) ? v : 0; }
  function recorrer(n, x, y, mas) { n.style.transform = 'translate(' + cifra(x).toFixed(1) + 'px,' + cifra(y).toFixed(1) + 'px)' + (mas || ''); }
  /* entra con su opacidad (y la marca, de .97 a su tamaño); con «reducir movimiento», de una vez */
  function entra(n) {
    if (QUIETO) { n.classList.add('ve'); return; }
    requestAnimationFrame(function () { requestAnimationFrame(function () {
      n.classList.add('ve'); if (n._x != null) recorrer(n, n._x, n._y);
    }); });
  }
  function seVa(n) { n.classList.remove('ve'); n.classList.add('sale'); setTimeout(function () { n.remove(); }, 260); }
  function svg(t, clase) {
    var e = document.createElementNS(SVGNS, t);
    if (clase) { e.setAttribute('class', clase); e.classList.add(clase); }
    return e;
  }
  function lienzo() {
    if (RC.raiz && RC.raiz.parentNode) return RC.raiz;
    RC.raiz = nodo('div', 'wsr'); RC.marcas = {}; RC.numeros = {}; RC.etiquetas = {}; RC.flecha = null;
    RC.svg = svg('svg', 'wsr-flechas');
    var defs = svg('defs'), mk = svg('marker');
    /* la punta: 3.2 veces el trazo de 2.5 = 8 */
    [['id', 'wsr-punta'], ['viewBox', '0 0 10 10'], ['refX', '7'], ['refY', '5'], ['markerWidth', '3.2'], ['markerHeight', '3.2'],
      ['orient', 'auto']].forEach(function (a) { mk.setAttribute(a[0], a[1]); });
    RC.punta = svg('path'); RC.punta.setAttribute('d', 'M0 0L10 5L0 10z');
    mk.appendChild(RC.punta); defs.appendChild(mk); RC.svg.appendChild(defs);
    RC.raiz.appendChild(RC.svg);
    (R.raiz || document.body).appendChild(RC.raiz);
    return RC.raiz;
  }
  /* las piezas de un tipo, por su llave: las que siguen se recorren, las nuevas entran, las que no van se apagan */
  function piezas(mapa, lista, crear, poner) {
    var vistas = {};
    (lista || []).forEach(function (d) {
      var k = String(d.n); if (vistas[k]) return; vistas[k] = 1;
      var n = mapa[k], nueva = !n || !n.parentNode;
      if (nueva) { n = mapa[k] = crear(d); RC.raiz.appendChild(n); }
      poner(n, d, nueva);
      if (nueva) entra(n);
    });
    Object.keys(mapa).forEach(function (k) { if (!vistas[k]) { seVa(mapa[k]); delete mapa[k]; } });
  }
  function recorrido(d) {
    if (!d || typeof d !== 'object') { soltarRecorrido(false); return true; }
    var raiz = lienzo();
    var c = /^#[0-9a-fA-F]{6}$/.test(d.c || '') ? d.c.toLowerCase() : '#ffffff';
    raiz.style.setProperty('--c', c); raiz.style.setProperty('--acx', contraste(c));
    if (RC.punta) RC.punta.setAttribute('fill', c);
    /* 1 · las marcas */
    piezas(RC.marcas, d.marcas, function () { return nodo('div', 'wsr-mk'); }, function (n, m, nueva) {
      var ve = !nueva && n.classList.contains('ve');
      n.className = 'wsr-mk ' + (TIPOS[m.t] ? m.t : 'anillo') + (m.tenue ? ' tenue' : '') + (ve ? ' ve' : '');
      n.style.width = Math.max(0, cifra(m.w)) + 'px'; n.style.height = Math.max(0, cifra(m.h)) + 'px';
      n._x = cifra(m.x); n._y = cifra(m.y); recorrer(n, n._x, n._y, nueva && !QUIETO ? ' scale(.97)' : '');
    });
    /* 2 · los números */
    piezas(RC.numeros, d.numeros, function (m) { return nodo('div', 'wsr-num', String(cifra(m.n))); }, function (n, m, nueva) {
      var ve = !nueva && n.classList.contains('ve');
      n.className = 'wsr-num' + (m.tenue ? ' tenue' : '') + (ve ? ' ve' : '');
      n._x = cifra(m.x); n._y = cifra(m.y); recorrer(n, n._x, n._y);
    });
    /* 3 · las etiquetas (su texto ya viene cortado a 24 letras; aquí no pasa de ahí) */
    piezas(RC.etiquetas, d.etiquetas, function () { return nodo('div', 'wsr-lbl'); }, function (n, m) {
      var t = String(m.texto || '');
      if (t.length > 24) t = t.slice(0, 23) + '…';
      if (n.textContent !== t) n.textContent = t;
      n.style.width = Math.max(24, cifra(m.w)) + 'px';
      n._x = cifra(m.x); n._y = cifra(m.y); recorrer(n, n._x, n._y);
    });
    /* 4 · la flecha (una por paso): de borde a borde, con su curva fija; si cambia de marcas, la de antes se apaga */
    var f = d.flecha && typeof d.flecha === 'object' ? d.flecha : null, llave = f ? cifra(f.desde) + '-' + cifra(f.hasta) : '';
    if (RC.flecha && RC.flecha._llave !== llave) { seVa(RC.flecha); RC.flecha = null; }
    if (f) {
      var p = RC.flecha, nueva = !p;
      if (nueva) {
        p = RC.flecha = svg('path', 'wsr-fl'); p._llave = llave;
        p.setAttribute('fill', 'none'); p.setAttribute('stroke-width', String(cifra(d.trazo) || 2.5));
        p.setAttribute('stroke-linecap', 'round'); p.setAttribute('marker-end', 'url(#wsr-punta)');
        RC.svg.appendChild(p);
      }
      p.setAttribute('stroke', c);
      p.setAttribute('d', 'M' + cifra(f.x1) + ' ' + cifra(f.y1) + ' Q' + cifra(f.cx) + ' ' + cifra(f.cy) + ' ' + cifra(f.x2) + ' ' + cifra(f.y2));
      if (nueva) entra(p);
    }
    return true;
  }
  /* al terminar se apagan (de una vez si lo cortaron) */
  function soltarRecorrido(deUnaVez) {
    if (!RC.raiz) return;
    var todas = [];
    [RC.marcas, RC.numeros, RC.etiquetas].forEach(function (m) { Object.keys(m).forEach(function (k) { todas.push(m[k]); }); });
    if (RC.flecha) todas.push(RC.flecha);
    RC.marcas = {}; RC.numeros = {}; RC.etiquetas = {}; RC.flecha = null;
    if (deUnaVez) { todas.forEach(function (n) { n.remove(); }); return; }
    todas.forEach(seVa);
  }
  var cortarSenalar = W.cortar;
  W.recorrido = recorrido;
  W.cortar = function () { cortarSenalar(); soltarRecorrido(true); };
  return W;
})();
if (document.documentElement.classList.contains('wss-app')) WSS.montar();
