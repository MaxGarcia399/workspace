/* ================= Windows (F1): lo que la página hace distinto con la cáscara de Windows =================
   La cáscara de Windows (escritorio/win/companero_win.py) se presenta con {sistema: 'windows', atajo} (WSM.app). La
   página distingue por `sistema` (nunca por capacidades nuevas de la app de la Mac). Aquí:
     · la marca <html class="wsm-win">: el CSS (17_windows.css) esconde lo que en Windows todavía no está (Vista
       rápida, «Mandar a…», arrastrar una entrega): nada de botones que no hacen nada. ⤢ sí (F2): la ventana grande es
       otra ventana de la cáscara (escritorio/win/grande_win.py) con esta misma página y la clase wsm-ventana;
     · su atajo (Ctrl+Alt+Espacio), para los textos que lo dicen;
     · las fichas JUNTO AL NIDO. En la Mac son una ventanita de la app; en Windows las arma la cáscara (fichas_win.py, la
       misma lógica) y las pinta esta página con el espejo de 28_fichas.js: la abierta como globo (mensaje primero, «Ver
       comando», «Sí» y «No» grandes y el medidor R2), «2 de 5», sus cabecitas y «+N». Se ve armándose 0.6 s (y la
       cáscara lo cuenta igual). Un botón solo le PIDE a la cáscara ({op: 'ficha_tocar', id, boton, r}): ella revisa
       que fue el clic de una persona sobre ese botón (Raw Input) y que ya estaba armada;
     · sus piezas, para la región de la ventana (WSM.zonas): fuera de ellas la ventana no existe. Y como lo transparente
       DENTRO de la región se ve negro, la región es lo que de verdad se ve (visibles: nada de lo que se esconde al
       mudarse o se aparta), cada pieza con el redondeo de cada esquina (radios: el minichat es redondo arriba en la
       plática y abajo en la caja), y mientras algo se anima la región se vuelve a mandar en cada cuadro (seguir).
   Todo con textContent: nada se interpreta como HTML. */
var WSMWin = (function () {
  var S = { on: false, atajo: 'Ctrl+Alt+Espacio', e: null, visto: {}, reloj: null, monos: {} };
  var R = {};
  var RIESGO = { mira: 'Solo mira', cambia: 'Cambia algo', delicado: 'Delicado', termino: 'Terminó' };

  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function host(op) { try { WSM.host(op); } catch (e) { } }
  function txt(v, tope) { return typeof v === 'string' ? v.slice(0, tope || 200) : ''; }

  /* la cáscara se presenta (o no: una app de la Mac, que no dice `sistema`) */
  function app(info) {
    S.on = !!(info && typeof info === 'object' && info.sistema === 'windows');
    if (S.on && typeof info.atajo === 'string' && info.atajo.trim()) S.atajo = info.atajo.trim().slice(0, 40);
    document.documentElement.classList.toggle('wsm-win', S.on);
    if (!S.on && R.caja) R.caja.hidden = true;
    return S.on;
  }
  function es() { return S.on; }
  function atajo() { return S.on ? S.atajo : '⌥ Espacio'; }

  /* su caja, al lado del nido (o de la burbuja, si está abierta): fuera del acomodo de la burbuja */
  function caja() {
    if (R.caja && R.caja.parentNode) return R.caja;
    var raiz = null; try { raiz = WSM.piezas().raiz; } catch (e) { }
    if (!raiz) return null;
    R.caja = nodo('div', 'wsmw-fichas'); R.caja.hidden = true;
    R.cabs = nodo('div', 'wsmw-cabs'); R.cabs.hidden = true;
    R.ficha = nodo('div', 'wsmw-ficha'); R.ficha.hidden = true;
    R.caja.appendChild(R.cabs); R.caja.appendChild(R.ficha);
    raiz.appendChild(R.caja);
    return R.caja;
  }

  /* lo que manda la cáscara: {n, plegada, arma_ms, abierta, posicion, cabezas, mas, primera_oculta, fichas} */
  function fichas(e) {
    if (!e || typeof e !== 'object' || !S.on) return;
    S.e = e;
    var C = caja(); if (!C) return;
    pintarFicha(e.abierta && typeof e.abierta === 'object' ? e.abierta : null, e);
    pintarCabs(Array.isArray(e.cabezas) ? e.cabezas.slice(0, 6) : [], Math.max(0, +e.mas || 0), txt(e.primera_oculta, 200));
    C.hidden = R.ficha.hidden && R.cabs.hidden;
  }

  function pintarFicha(f, e) {
    var pos = Array.isArray(e.posicion) && e.posicion.length === 2 ? (+e.posicion[0] || 0) + ' de ' + (+e.posicion[1] || 0) : '';
    var k = f ? JSON.stringify([f, pos]) : '';
    if (R.ficha._k === k) return;
    R.ficha._k = k; R.ficha.textContent = '';
    clearTimeout(S.reloj);
    if (!f || typeof WSFichas === 'undefined' || !WSFichas.limpia) { R.ficha.hidden = true; S.visto = {}; return; }
    var x = WSFichas.limpia(f);
    if (!x) { R.ficha.hidden = true; return; }
    /* el espejo de la Mac, como globo y con sus botones de verdad (es la ficha de la cáscara, no una copia) */
    var n = WSFichas.ficha(x, false, { globo: true, propia: true });
    if (pos) {
      var q = [].filter.call(n.children || [], function (c) { return /(^| )wsf-quien( |$)/.test(c.className || ''); })[0];
      if (q) q.insertBefore(nodo('span', 'wsmw-pos', pos), q.children[1] || null);
    }
    /* el armado: 0.6 s desde que se ve (la cáscara cuenta lo mismo); un clic antes no cuenta */
    var arma = typeof f.arma_ms === 'number' ? f.arma_ms : +e.arma_ms || 600;
    if (!S.visto[x.id]) { S.visto = {}; S.visto[x.id] = Date.now(); }
    var falta = arma - (Date.now() - S.visto[x.id]);
    if (falta > 0) {
      n.classList.add('armando');
      S.reloj = setTimeout(function () { n.classList.remove('armando'); }, falta);
    }
    R.ficha.appendChild(n);
    R.ficha.hidden = false;
  }

  /* las cabecitas: su monito del color de su agente y una bolita del riesgo; un clic abre su ficha; «+N» las demás */
  function cabeza(c) {
    var k = [c.id, c.color, c.forma].join('|'), m = S.monos[k];
    if (!m) {
      try { m = monito(c.color, c.forma, 24, { quieto: true }); } catch (x) { m = nodo('i', 'pt'); }
      S.monos[k] = m;
    }
    return m;
  }
  function pintarCabs(l, mas, oculta) {
    var k = JSON.stringify([l, mas, oculta]);
    if (R.cabs._k === k) return;
    R.cabs._k = k; R.cabs.textContent = '';
    var vivos = {};
    l.forEach(function (c) {
      if (!c || typeof c !== 'object' || !c.id) return;
      c = { id: txt(c.id), nombre: txt(c.nombre, 60), color: /^#[0-9a-fA-F]{6}$/.test(c.color || '') ? c.color : '#8b5cf6',
        forma: txt(c.forma, 20) || 'bolita', riesgo: RIESGO[c.riesgo] ? c.riesgo : 'mira', abierta: !!c.abierta };
      var b = nodo('button', 'wsmw-cab' + (c.abierta ? ' on' : ''));
      b.style.setProperty('--c', c.color);
      b.title = c.nombre + ' · ' + RIESGO[c.riesgo];
      b.setAttribute('aria-label', b.title);
      var m = cabeza(c); vivos[[c.id, c.color, c.forma].join('|')] = 1;
      b.appendChild(m); b.appendChild(nodo('i', 'rg ' + c.riesgo));
      b.onclick = function () { host({ op: 'ficha_ver', id: c.id, boton: 'ver' }); };
      R.cabs.appendChild(b);
    });
    for (var x in S.monos) if (!vivos[x]) delete S.monos[x];
    if (mas) {
      var v = nodo('button', 'wsmw-mas', '+' + mas); v.title = 'Ver las demás';
      v.onclick = function () { host({ op: 'ficha_ver', id: oculta || '', boton: 'ver' }); };
      R.cabs.appendChild(v);
    }
    R.cabs.hidden = !R.cabs.firstChild;
  }

  /* la región de la ventana: solo lo que de verdad se ve. Al mudarse (o al apartarse, con un arrastre de antes) lo que
     se va se quita YA (aunque se esté desvaneciendo: lo transparente adentro de la región se vería negro) */
  function tiene(n, c) { return (' ' + ((n && n.className) || '') + ' ').indexOf(' ' + c + ' ') >= 0; }
  function visibles(l, raiz) {
    var sevan = raiz && (tiene(raiz, 'mudando') || tiene(raiz, 'arrastrando'));
    return (l || []).filter(function (n) {
      if (!n) return false;
      if (sevan && n.parentNode === raiz && !tiene(n, 'wsm-nido')) return false;
      var c = null;
      try { c = getComputedStyle(n); } catch (e) { return true; }
      return !(c && (c.visibility === 'hidden' || c.display === 'none' || c.opacity === '0'));
    });
  }
  /* el redondeo de cada esquina de cada pieza: [arriba-izq, arriba-der, abajo-der, abajo-izq], en píxeles de CSS */
  function radios(l) {
    return (l || []).map(function (n) {
      var c = null, b = null;
      try { c = getComputedStyle(n); b = n.getBoundingClientRect(); } catch (e) { return [0, 0, 0, 0]; }
      var lado = b ? Math.min(b.width, b.height) : 0;
      return [c.borderTopLeftRadius, c.borderTopRightRadius, c.borderBottomRightRadius, c.borderBottomLeftRadius].map(function (v) {
        v = String(v || '0'); var x = parseFloat(v) || 0;
        if (/%\s*$/.test(v.split(' ')[0])) x = lado * x / 100;
        return Math.round(x * 10) / 10;
      });
    });
  }
  /* mientras algo se anima (entrar, salir, levantarse al agarrarlo, mudarse), la región va con ello cuadro a cuadro;
     lo que se repite sin fin (los puntitos de «pensando») no cuenta */
  var SIG = { hasta: 0, rf: 0 };
  function animando() {
    try {
      return document.getAnimations().some(function (a) {
        var t = a.effect && a.effect.getTiming ? a.effect.getTiming() : null;
        return a.playState === 'running' && t && t.iterations !== Infinity;
      });
    } catch (e) { return false; }
  }
  function cuadro() {
    SIG.rf = 0;
    try { WSM.zonas(); } catch (e) { }
    if (S.on && (Date.now() < SIG.hasta || animando())) SIG.rf = requestAnimationFrame(cuadro);
  }
  function seguir(ms) {
    if (!S.on) return;
    SIG.hasta = Math.max(SIG.hasta, Date.now() + (ms || 500));
    if (!SIG.rf) SIG.rf = requestAnimationFrame(cuadro);
  }
  if (typeof document !== 'undefined' && document && typeof document.addEventListener === 'function') {
    ['animationstart', 'animationend', 'transitionrun', 'transitionend'].forEach(function (t) {
      document.addEventListener(t, function () { seguir(); }, true);
    });
  }

  /* lo que se puede tocar (la región de la ventana): la ficha y cada cabecita, cada una con su redondeo */
  function piezas() {
    if (!S.on || !R.caja || R.caja.hidden) return [];
    var out = [];
    if (!R.ficha.hidden && R.ficha.firstChild) out.push(R.ficha.firstChild);
    if (!R.cabs.hidden) [].forEach.call(R.cabs.children || [], function (b) { out.push(b); });
    return out;
  }

  return { app: app, es: es, atajo: atajo, fichas: fichas, piezas: piezas, visibles: visibles, radios: radios, seguir: seguir, s: S };
})();
