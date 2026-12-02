/* WORKSPACE · la voz del monito (pieza suelta): el micrófono grande de una caja de escribir y, V5, «hablar y mandar».
   El micrófono de la caja: hablas → el texto cae en la caja para que lo revises → TÚ lo mandas. Ese nunca manda.
   Hablar y mandar (V5): mantienes ⌥ ⌘ (o el clic en el nido) y hablas; al soltar hay 1.5 s de «Mandando… · Esc
   cancela» y se manda por el MISMO camino que Enter: lo manda la caja (api.mandar = WSM.mic.mandar → enviar, el canal
   del Compañero), nunca esta pieza por su cuenta. Con la barra cerrada, lo que dices se ve junto al nido y solo eso se
   manda (lo que tenías escrito se queda). Esc, «Cancelar» o escribir lo dejan en la caja, sin mandar.
   Diseño S4 (decidido 28-nov, Companero_Diseno_Decidido_v1 §6): un globo que le sale al nido, del color del agente al
   20 %, con su colita, su nombre y el nivel de tu voz; lo que dices en vivo (3 renglones, lo último en su color; solo
   se agregan las palabras nuevas); «Suelta para mandar» y, al soltar, la cuenta de 1.5 s; al mandarse, la píldora
   «✓ Mandado a <agente>». El nido, mientras escucha: su borde de color y un halo que respira. El ajuste V0 (sin texto)
   deja solo el nido y una píldora chica con el nivel y «Te escucho». Todo se mueve con transform y opacity.
   Quien oye, transcribe y cuenta los 1.5 s es la app de la Mac (Voz.swift), en tu Mac; aquí solo se pinta.

   Cómo se coloca (una línea por caja; se puede en varias: la burbuja y el chat grande):
       WSMVoz.montar({ caja: <div de la caja>, ta: <su textarea>, nido: <el nido del monito, si hay>, api: WSM.mic });
   El micrófono queda antes del botón de mandar. Sin la app (o con una app de antes, que no sabe de voz) no se pinta.

   La app le habla con: WSMVoz.app({camino, atajo, teclas, al_soltar, diseno}) · WSMVoz.estado({fase, frase, avance, nota, globo,
   manda, origen, diseno, espera, mandar, cancelado, corto}) · WSMVoz.dictado({firme, volatil}) · WSMVoz.nivel(0…1).
   Y esta pieza le manda: voz_hola · voz_tocar · voz_seguir · voz_no · voz_ajustes · voz_cancelar · voz_no_mandar. */
var WSMVoz = (function () {
  'use strict';
  var M = [];                 /* las cajas donde hay micrófono */
  var A = null;               /* la caja donde se está dictando (la del último toque) */
  var S = { app: null, fase: 'reposo', base: '', corte: 0, ultimo: '', mio: false, quitar: 0,
    /* V5 · esta vuelta: ¿en el globito?, ¿se manda sola al soltar?, desde dónde (atajo · nido) y lo dicho en el globito */
    globo: false, manda: false, origen: '', dicho: '', quitarG: 0, quitarF: 0 };

  function host(op) {
    if (typeof WSM !== 'undefined' && WSM.alHost) { WSM.alHost(op); return; }           /* el boceto */
    try { window.webkit.messageHandlers.ws.postMessage(op); } catch (e) { }
  }
  function sabe() {
    var a = typeof WSM !== 'undefined' && WSM.s && WSM.s.app;
    return !!(a && a.capacidades && a.capacidades.indexOf('voz') >= 0);
  }
  /* lo que ya habías escrito + lo dictado, con un espacio si hace falta (lo mismo que VozLogica.unir) */
  function unir(base, dictado) {
    var d = String(dictado || '').replace(/^\s+|\s+$/g, '');
    if (!d) return base;
    if (!base) return d;
    return /[ \n]$/.test(base) ? base + d : base + ' ' + d;
  }

  function montar(o) {
    if (!o || !o.caja || !o.ta) return null;
    for (var i = 0; i < M.length; i++) if (M[i].caja === o.caja) return M[i].b;
    var m = { caja: o.caja, ta: o.ta, nido: o.nido || null, api: o.api || null };
    var b = m.b = el('button', 'wsmv-mic'); b.type = 'button'; b.title = 'Dictar'; b.setAttribute('aria-label', 'Dictar');
    b.appendChild(icono('mic'));
    var barras = el('i', 'wsmv-barras'); for (var k = 0; k < 5; k++) barras.appendChild(el('i')); b.appendChild(barras);
    b.hidden = true;
    var antes = o.antes || null;                               /* de fábrica, antes del botón de mandar de la caja */
    for (var h = 0; !antes && h < m.caja.children.length; h++) if (m.caja.children[h].classList.contains('wsm-send')) antes = m.caja.children[h];
    if (antes && antes.parentNode === m.caja) m.caja.insertBefore(b, antes); else m.caja.appendChild(b);
    /* su tarjeta (la frase de la primera vez, preparando, «Mandando…», una nota) va justo arriba de la caja */
    m.tarjeta = el('div', 'wsmv-tarjeta'); m.tarjeta.hidden = true;
    m.caja.parentNode.insertBefore(m.tarjeta, m.caja);
    m.pie = el('div', 'wsmv-pie'); m.pie.hidden = true;
    m.caja.parentNode.insertBefore(m.pie, m.caja.nextSibling);
    if (m.nido) { m.onda = el('div', 'wsmv-onda'); for (var j = 0; j < 7; j++) m.onda.appendChild(el('i')); m.nido.appendChild(m.onda); }
    /* V5 · el globo del nido (S4): va justo antes del nido, del lado donde abre la burbuja (como la barra). Sus piezas
       se arman UNA vez; luego solo cambian su texto y sus clases (nada se vuelve a crear entero) */
    if (m.nido && m.nido.parentNode) {
      var G = m.globito = el('div', 'wsmv-globito s4'); G.hidden = true;
      G.setAttribute('role', 'status'); G.setAttribute('aria-live', 'polite');
      m.gCab = el('div', 'wsmv-g-cab'); m.gNombre = el('b');
      m.gNivel = el('span', 'wsmv-niv'); for (var q = 0; q < 5; q++) m.gNivel.appendChild(el('i'));   /* tu voz, en vivo */
      m.gCab.appendChild(m.gNombre); m.gCab.appendChild(m.gNivel);
      m.gTxt = el('div', 'wsmv-g-txt'); m.gLinea = el('span', 'wsmv-g-linea'); m.gTxt.appendChild(m.gLinea);
      m.gNota = el('div', 'wsmv-g-nota');
      /* Fable 8 · la primera vez que mantener ⌥ ⌘ (o el clic) manda: la línea que lo dice y su enlace (una sola vez) */
      m.gAviso = el('div', 'wsmv-g-aviso'); m.gAviso.hidden = true; m.gAvisoT = el('span');
      m.gAvisoB = el('button', 'wsmv-enlace'); m.gAvisoB.type = 'button';
      m.gAvisoB.onclick = function () { S.aviso = null; m.gAviso.hidden = true; host({ op: 'voz_al_soltar' }); };
      m.gAviso.appendChild(m.gAvisoT); m.gAviso.appendChild(m.gAvisoB);
      /* Fable 6 · lo que tienes enfrente, como chip con su ✕ (viaja solo si se vio aquí) */
      m.gCtx = el('div', 'wsmv-g-ctx'); m.gCtx.hidden = true; m.gCtxT = el('span');
      m.gCtxX = el('button', 'wsmv-cx'); m.gCtxX.type = 'button'; m.gCtxX.title = 'Quitar: no le digo lo que tienes enfrente';
      m.gCtxX.setAttribute('aria-label', 'Quitar lo que tienes enfrente'); m.gCtxX.appendChild(icono('x'));
      m.gCtxX.onclick = function () { if (m.api && typeof m.api.quitarCtx === 'function') m.api.quitarCtx(); pintarCtx(m, S.fase); };
      m.gCtx.appendChild(m.gCtxT); m.gCtx.appendChild(m.gCtxX);
      if (m.api && typeof m.api.alCtx === 'function') m.api.alCtx(function () {   /* cambió lo de enfrente: el chip, al día */
        if (A === m && S.globo && !m.globito.hidden) pintarCtx(m, S.fase);
      });
      m.gPie = el('div', 'wsmv-g-pie'); m.gDice = el('span');
      m.gNo = el('button', 'wsmv-b', 'Cancelar'); m.gNo.type = 'button'; m.gNo.title = 'No lo mando: queda en la caja';
      m.gNo.onclick = function () { host({ op: 'voz_no_mandar' }); };
      m.gPie.appendChild(m.gDice); m.gPie.appendChild(m.gNo);
      m.gCuenta = el('div', 'wsmv-cuenta'); m.gCuenta.appendChild(el('i')); m.gCuenta.hidden = true;
      [m.gCab, m.gTxt, m.gCtx, m.gAviso, m.gNota, m.gPie, m.gCuenta].forEach(function (x) { G.appendChild(x); });
      m.nido.parentNode.insertBefore(G, m.nido);
      if (m.api && typeof m.api.zona === 'function') m.api.zona(G);   /* su «Cancelar» se puede tocar */
      /* el halo del nido (dos anillos que respiran mientras oye) y la píldora del final («✓ Mandado a …») */
      m.halo = el('i', 'wsmv-halo'); m.halo.appendChild(el('i')); m.halo.appendChild(el('i')); m.nido.appendChild(m.halo);
      m.fin = el('div', 'wsmv-fin'); m.fin.hidden = true; m.nido.parentNode.appendChild(m.fin);
    }
    b.onclick = function () { if (S.fase === 'reposo') A = m; host({ op: 'voz_tocar' }); m.ta.focus(); };
    /* si escribes mientras dictas, lo tuyo se queda: lo dictado sigue después. Escribir en la ventana para arrepentirte
       (con la caja a la vista) es arrepentirte: no se manda y lo tuyo sigue ahí */
    m.ta.addEventListener('input', function () {
      if (S.mio || A !== m) return;
      if (S.fase === 'mandando' && !S.globo) { host({ op: 'voz_no_mandar' }); return; }
      if (S.fase !== 'oyendo' && S.fase !== 'escribiendo') return;
      S.base = m.ta.value; S.corte = S.ultimo.length;
    });
    /* Enter manda lo que hay (lo manda la caja, no esta pieza): el micrófono se apaga y ya no cae más texto (ni sale
       otra vez cuando acaben los 1.5 s); lo del globito, antes, a la caja (va con lo tuyo) */
    m.ta.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' && !e.shiftKey && !e.isComposing && A === m && (S.fase === 'oyendo' || S.fase === 'escribiendo' || S.fase === 'mandando')) {
        if (S.globo) aLaCaja(m);
        S.fase = 'reposo'; host({ op: 'voz_cancelar' }); pintar({ fase: 'reposo' });
      }
    }, true);
    /* la barra se cierra: el micrófono también (con el globito la barra ya estaba cerrada: eso no cuenta) */
    var barra = m.caja.closest ? m.caja.closest('.wsm-barra') : null;
    if (barra && typeof MutationObserver !== 'undefined') {
      new MutationObserver(function () { if (barra.hidden && A === m && S.fase !== 'reposo' && !S.globo) host({ op: 'voz_cancelar' }); })
        .observe(barra, { attributes: true, attributeFilter: ['hidden'] });
    }
    M.push(m);
    if (!A) A = m;
    if (S.app) b.hidden = false; else saludar(0);
    return b;
  }

  /* Esc en la ventana para arrepentirse, si esta página lo recibe (la app ya lo toma como atajo esos 1.5 s) */
  if (typeof window !== 'undefined' && window.addEventListener) {
    window.addEventListener('keydown', function (e) {
      if (e.key !== 'Escape' || S.fase !== 'mandando') return;
      if (e.preventDefault) e.preventDefault();
      if (e.stopPropagation) e.stopPropagation();
      host({ op: 'voz_no_mandar' });
    }, true);
  }

  /* la app tarda un momento en presentarse (WSM.app): se le pregunta por la voz cuando ya dijo que sabe */
  function saludar(n) {
    if (S.app || S.saludo) return;
    if (sabe()) { S.saludo = true; host({ op: 'voz_hola' }); return; }
    if (n < 40) setTimeout(function () { saludar(n + 1); }, 250);
  }

  /* la burbuja del monito: su caja, su textarea y su nido (30_arranque.js, tras WSM.montar) */
  function auto() {
    if (typeof WSM === 'undefined' || !WSM.piezas) return null;
    var R = WSM.piezas();
    if (!R || !R.ta || !R.ta.parentNode) return null;
    return montar({ caja: R.ta.parentNode, ta: R.ta, nido: R.nido, antes: R.send, api: WSM.mic });
  }

  function app(info) {
    S.app = info && typeof info === 'object' ? info : null;
    M.forEach(function (m) { m.b.hidden = !S.app; });
    return !!S.app;
  }

  function boton(txt, op, principal) {
    var b = el('button', 'wsmv-b' + (principal ? ' p' : ''), txt); b.type = 'button';
    b.onclick = function () { host({ op: op }); if (A) A.ta.focus(); };
    return b;
  }

  function tarjeta(m, frase, botones, clase) {
    var t = m.tarjeta; t.textContent = ''; t.className = 'wsmv-tarjeta' + (clase ? ' ' + clase : '');
    if (!frase) { t.hidden = true; return; }
    t.appendChild(el('p', null, frase));
    if (botones && botones.length) { var f = el('div', 'wsmv-botones'); botones.forEach(function (x) { f.appendChild(x); }); t.appendChild(f); }
    t.hidden = false;
  }

  /* V5 · a quién va (lo dice la caja: su agente elegido; siempre a su plática) */
  function destino(m) {
    var d = null;
    try { d = m.api && typeof m.api.destino === 'function' ? m.api.destino() : null; } catch (e) { d = null; }
    return { n: (d && d.n) || 'tu agente' };
  }
  function soltar(o) { return o.origen === 'nido' ? 'el clic' : '⌥ ⌘'; }
  function lineaMandando(m) {
    return 'Mandando a ' + destino(m).n + ' · Esc cancela';
  }
  /* con la caja a la vista se manda TODA la caja (el camino de Enter): si ya tenías algo escrito, se dice (Fable 12) */
  function lineaMandandoCaja(m) {
    if (!String(S.base || '').trim()) return lineaMandando(m);
    return 'Mando todo lo de la caja a ' + destino(m).n + ' · Esc cancela';
  }
  /* la cuenta de los 1.5 s: una barra delgada que se vacía sola (CSS, transform scaleX) y se reinicia en cada vuelta */
  function cuenta(n, espera) {
    if (!n) return;
    n.style.setProperty('--espera', (Math.max(0.2, +espera || 1.5)) + 's');
    n.classList.remove('va'); void n.offsetWidth; n.classList.add('va');
  }
  /* el diseño de esta vuelta: S4 (de fábrica) o V0 (sin texto) */
  function diseno(o) {
    var d = (o && o.diseno) || (S.app && S.app.diseno) || 's4';
    return d === 'v0' ? 'v0' : 's4';
  }

  /* lo que vas diciendo, en vivo: solo se agregan (o cambian) las palabras del final; las dos últimas van en su color.
     `fijo`: ya soltaste (todo del mismo color). */
  function pintarDicho(m, fijo) {
    var L = m.gLinea; if (!L) return;
    var nuevas = String(S.dicho || '').split(/\s+/).filter(Boolean), ya = L.children, p = 0;
    m.gTxt.classList.toggle('vacio', !nuevas.length);
    while (p < ya.length && p < nuevas.length && ya[p]._w === nuevas[p]) p++;
    while (L.children.length > p) L.children[L.children.length - 1].remove();
    for (var i = p; i < nuevas.length; i++) {
      var w = el('span', 'wsmv-w', (i ? ' ' : '') + nuevas[i]); w._w = nuevas[i]; L.appendChild(w);
    }
    for (var j = Math.max(0, Math.min(p, L.children.length) - 2); j < L.children.length; j++) {
      L.children[j].classList.toggle('nueva', !fijo && j >= L.children.length - 2);
    }
  }
  function vaciarDicho(m) { if (m.gLinea) { m.gLinea.textContent = ''; m.gTxt.classList.add('vacio'); } }

  /* Fable 6 · con la barra cerrada, lo que tienes enfrente (la app, su ventana, su dirección, tu selección) se enseña en
     el globo como chip con su ✕, igual que al escribir: lo quitas antes de soltar. Solo viaja si el chip estuvo a la
     vista al mandarse (con el diseño sin texto, V0, no hay chip: no viaja nada). Lo dice la caja (api.ctx). */
  function ctxDe(m) { try { return m.api && typeof m.api.ctx === 'function' ? m.api.ctx() : null; } catch (e) { return null; } }
  function pintarCtx(m, f) {
    var C = m.gCtx; if (!C) return;
    var c = (f === 'oyendo' || f === 'escribiendo' || f === 'mandando') && S.dis === 's4' ? ctxDe(m) : null;
    if (!c || !c.app) { C.hidden = true; return; }
    var mas = [c.url ? 'su dirección' : '', c.seleccion ? 'lo que seleccionaste' : ''].filter(Boolean);
    var t = 'Le digo: ' + c.app + (c.ventana ? ' · ' + c.ventana : '') + (mas.length ? ' · y ' + mas.join(' y ') : '');
    if (m.gCtxT.textContent !== t) m.gCtxT.textContent = t;
    C.title = t;
    C.hidden = false;
  }
  /* Fable 8 · el aviso de la primera vez (lo manda la app UNA vez, con la fase «oyendo»): mientras dura esta vuelta */
  function pintarAviso(m, f) {
    var A2 = m.gAviso; if (!A2) return;
    var a = S.aviso && (f === 'oyendo' || f === 'escribiendo' || f === 'mandando') ? S.aviso : null;
    if (!a) { A2.hidden = true; return; }
    m.gAvisoT.textContent = a.texto + ' ';
    m.gAvisoB.textContent = a.enlace;
    A2.hidden = false;
  }
  function chipALaVista(m) { return !!(m && m.globito && !m.globito.hidden && m.gCtx && !m.gCtx.hidden); }

  /* el icono de la píldora (propio, sin emojis): una palomita */
  function palomita() {
    if (typeof document === 'undefined' || !document.createElementNS) return el('i', 'wsmv-ok');
    var ns = 'http://www.w3.org/2000/svg', v = document.createElementNS(ns, 'svg'), d = document.createElementNS(ns, 'path');
    v.setAttribute('viewBox', '0 0 16 16'); v.setAttribute('class', 'wsmv-ok'); v.setAttribute('aria-hidden', 'true');
    d.setAttribute('d', 'M3 8.5l3.2 3L13 4.5'); v.appendChild(d);
    return v;
  }
  /* la píldora junto al nido, que se va sola: «✓ Mandado a <agente>» o, gris, «Quedó en la caja, sin mandar» */
  function pildora(m, texto, bien) {
    var F = m.fin; if (!F) return;
    clearTimeout(S.quitarF);
    F.textContent = ''; F.className = 'wsmv-fin' + (bien ? ' bien' : '');
    if (bien) F.appendChild(palomita());
    F.appendChild(el('span', null, texto));
    F.hidden = true; void F.offsetWidth; F.hidden = false;        /* su entrada otra vez, aunque ya estuviera */
    S.quitarF = setTimeout(function () { F.hidden = true; }, 2300);
  }

  /* el globito llega dejando que lo demás se acomode (lo de arriba se recorre deslizándose) y se va como llegó, más
     corto, en su lugar (WSM.salir); antes aparecía y desaparecía de golpe. Sin la burbuja, de una vez. */
  function verG(G) {
    if (G._sale) G._sale();                                   /* (volvió mientras salía: se queda) */
    if (!G.hidden) return;
    try { WSM.acomodar(function () { G.hidden = false; }); } catch (e) { G.hidden = false; }
  }
  function irseG(G) {
    if (!G || G.hidden || G._sale) return;
    try { if (typeof WSM !== 'undefined' && WSM.salir) { WSM.salir(G, 220, function () { G.hidden = true; }); return; } } catch (e) { }
    G.hidden = true;
  }
  function globito(m, o) {
    var G = m.globito, f = o.fase; if (!G) return;
    clearTimeout(S.quitarG);
    /* al salir, siempre pegado al nido (el chat grande pudo reacomodar la burbuja y la barra) */
    if (G.hidden && m.nido.parentNode) m.nido.parentNode.insertBefore(G, m.nido);
    var d = diseno(o);
    G.classList.toggle('s4', d === 's4'); G.classList.toggle('v0', d === 'v0');
    G.classList.toggle('oye', f === 'oyendo');
    G.classList.toggle('manda', f === 'mandando');
    G.classList.toggle('nota', f !== 'oyendo' && f !== 'escribiendo' && f !== 'mandando');
    pintarCtx(m, f);
    pintarAviso(m, f);
    m.gNo.hidden = f !== 'mandando';
    m.gCuenta.hidden = f !== 'mandando';
    if (f === 'oyendo' || f === 'escribiendo' || f === 'mandando') {
      var de = destino(m);
      if (m.gNombre.textContent !== de.n) m.gNombre.textContent = de.n;
      pintarDicho(m, f !== 'oyendo');
      m.gDice.textContent = f === 'mandando' ? lineaMandando(m) : f === 'escribiendo' ? 'Un momento…'
        : d === 'v0' ? 'Te escucho' : o.manda === false ? 'Suelta y queda en la caja' : 'Suelta para mandar';
      if (f === 'mandando') cuenta(m.gCuenta, o.espera);
      verG(G);
    } else if (f === 'preparando') {
      m.gNota.textContent = d === 'v0' ? 'Preparando el español…' : 'Preparando el español de tu Mac para dictar (una sola vez)…';
      verG(G);
    } else if (o.nota) {
      m.gNota.textContent = o.nota;
      verG(G);
      S.quitarG = setTimeout(function () { irseG(G); }, 6000);
    } else irseG(G);
  }

  function pintar(o) {
    var m = A; if (!m) return;
    /* (al tope, lo oído pasa a la caja y la barra se abre: su línea va junto a la caja, no en el globito) */
    var f = o.fase, oye = f === 'oyendo', g = !!o.globo && !!m.globito && !o.al_tope;
    clearTimeout(S.quitar);
    M.forEach(function (x) {
      var esta = x === m;
      x.b.classList.toggle('on', esta && oye);
      x.b.classList.toggle('espera', esta && (f === 'preparando' || f === 'escribiendo'));
      x.b.title = esta && oye ? 'Terminar de dictar' : 'Dictar';
      x.b.setAttribute('aria-pressed', esta && oye ? 'true' : 'false');
      if (x.nido) x.nido.classList.toggle('wsmv-oye', oye);
      if (!esta) { x.tarjeta.hidden = true; x.pie.hidden = true; if (x.globito) irseG(x.globito); }
    });
    if (g) { m.pie.hidden = true; tarjeta(m, null); globito(m, o); S.barraAvance = null; return; }
    /* la caja a la vista: el globito se va (salvo una nota suya que todavía se está leyendo) */
    var notaG = m.globito && !m.globito.hidden && m.globito.classList.contains('nota');
    if (m.globito && !(notaG && f === 'reposo' && !o.nota)) irseG(m.globito);
    m.pie.hidden = !oye;
    if (oye) m.pie.textContent = o.manda
      ? 'Te escucho. Suelta ' + soltar(o) + ' y se lo mando a ' + destino(m).n + '.'
      : 'Te escucho. Toca el micrófono' + (S.app && S.app.teclas ? ' o suelta ⌥ ⌘' : '') + ' para terminar; tú lo mandas.';
    if (S.aviso && (oye || f === 'escribiendo')) {
      var bA = el('button', 'wsmv-b', S.aviso.enlace); bA.type = 'button';
      bA.onclick = function () { S.aviso = null; m.tarjeta.hidden = true; host({ op: 'voz_al_soltar' }); m.ta.focus(); };
      tarjeta(m, S.aviso.texto, [bA], 'nota aviso');
    } else if (f === 'aviso') tarjeta(m, o.frase, [boton('Seguir', 'voz_seguir', true), boton('Ahora no', 'voz_no')]);
    else if (f === 'apagado') tarjeta(m, o.frase, [boton('Abrir Ajustes', 'voz_ajustes', true), boton('Cerrar', 'voz_no')]);
    else if (f === 'mandando') {
      /* la caja a la vista: tu texto está ahí; Esc, «Cancelar» o escribir lo dejan sin mandar */
      tarjeta(m, lineaMandandoCaja(m), [boton('Cancelar', 'voz_no_mandar')], 'manda');
      var cu = el('div', 'wsmv-cuenta'); cu.appendChild(el('i')); m.tarjeta.appendChild(cu); cuenta(cu, o.espera);
    } else if (f === 'preparando') {
      var av = +o.avance;
      if (!(av >= 0)) { tarjeta(m, null); S.barraAvance = null; }       /* casi siempre ya está listo: sin tarjeta */
      else {
        if (!S.barraAvance || m.tarjeta.hidden) {
          tarjeta(m, 'Preparando el español de tu Mac para dictar (una sola vez)…');
          var caja = el('div', 'wsmv-avance'); S.barraAvance = el('i'); caja.appendChild(S.barraAvance); m.tarjeta.appendChild(caja);
        }
        /* (con scaleX, no con su ancho: la barra avanza sin volver a acomodar la tarjeta) */
        S.barraAvance.style.transform = 'scaleX(' + Math.round(Math.max(0.03, Math.min(1, av)) * 100) / 100 + ')';
      }
    } else if (o.nota) {
      tarjeta(m, o.nota, null, 'nota');
      S.quitar = setTimeout(function () { m.tarjeta.hidden = true; }, 9000);
    } else tarjeta(m, null);
    if (f !== 'preparando') S.barraAvance = null;
  }

  /* V5 · lo dicho en el globito, a la caja (después de lo que ya tenías): nunca se pierde lo que dijiste */
  function aLaCaja(m) {
    var t = S.dicho; S.dicho = '';
    if (!t) return;
    S.mio = true;
    m.ta.value = unir(m.ta.value, t);
    try { m.ta.dispatchEvent(new Event('input', { bubbles: true })); } catch (e) { }
    S.mio = false;
  }
  /* V5 · se acabaron los 1.5 s: lo manda la caja, por el camino de Enter. Con el globito, solo lo dicho (y lo de
     enfrente solo si su chip estaba a la vista: `chip`). */
  function mandarYa(m, g, chip) {
    var api = m.api, ok = false, puede = !!(api && typeof api.mandar === 'function');
    if (puede) { try { ok = g ? api.mandar(S.dicho, { ctx: !!chip }) === true : api.mandar() === true; } catch (e) { ok = false; } }
    var n = destino(m).n;
    if (g) {
      if (!puede) aLaCaja(m);                                     /* (api.mandar ya lo deja en la caja si no salió) */
      S.dicho = '';
      if (!ok) globito(m, { fase: 'reposo', nota: 'No lo pude mandar: quedó en la caja.' });
    } else if (!ok && !puede) tarjeta(m, 'No lo pude mandar: sigue en la caja.', null, 'nota');
    if (ok) pildora(m, 'Mandado a ' + n, true);
  }

  function estado(o) {
    if (!o || !o.fase) return;
    var antes = S.fase;
    if (o.fase === 'preparando' && antes === 'preparando' && +o.avance >= 0) { pintar(o); return; }
    var chip = S.globo && chipALaVista(A);                    /* (antes de que el globito se vaya) */
    S.fase = o.fase;
    var m = A;
    S.globo = !!o.globo && !!(m && m.globito);
    S.dis = diseno(o);
    if (m && o.fase === 'oyendo' && antes !== 'oyendo') {
      S.base = m.ta.value; S.corte = 0; S.ultimo = ''; S.dicho = ''; nivel(0);
      S.manda = !!o.manda; S.origen = String(o.origen || ''); if (m.globito) vaciarDicho(m);
      S.aviso = o.aviso_soltar ? { texto: String(o.aviso_soltar).slice(0, 200), enlace: String(o.aviso_enlace || 'Cambiar el ajuste').slice(0, 40) } : null;
      if (S.globo && m.api && typeof m.api.escuchar === 'function') m.api.escuchar(true);   /* el monito, a escuchar */
    }
    pintar(o);
    if (o.fase === 'reposo') S.aviso = null;
    if (!m || o.fase !== 'reposo') return;
    var venia = antes === 'oyendo' || antes === 'escribiendo' || antes === 'mandando';
    if (o.mandar && antes === 'mandando') mandarYa(m, S.globo, chip);
    else if (S.globo && !o.corto) {                                   /* se cortó o te arrepentiste: a la caja */
      if (S.dicho && (antes === 'mandando' || o.cancelado)) pildora(m, 'Quedó en la caja, sin mandar', false);
      aLaCaja(m);
    }
    if (S.globo) {
      S.dicho = '';
      vaciarDicho(m);
      if (m.api && typeof m.api.escuchar === 'function') m.api.escuchar(false);
    } else if (venia && !o.mandar) {
      m.ta.focus();
      try { m.ta.selectionStart = m.ta.selectionEnd = m.ta.value.length; } catch (e) { }
    }
  }

  /* lo que va oyendo: `firme` ya no cambia, `volatil` todavía sí. Cae en la caja, después de lo que ya tenías (o, con
     la barra cerrada, en el globito). */
  function dictado(o) {
    var m = A;
    if (!m || !o || (S.fase !== 'oyendo' && S.fase !== 'escribiendo')) return;
    S.ultimo = String(o.firme || '') + String(o.volatil || '');
    if (S.globo) { S.dicho = S.ultimo.replace(/^\s+|\s+$/g, ''); pintarDicho(m, false); return; }
    var v = unir(S.base, S.ultimo.slice(S.corte));
    if (m.ta.value === v) return;
    S.mio = true;
    m.ta.value = v;
    try { m.ta.dispatchEvent(new Event('input', { bubbles: true })); } catch (e) { }
    S.mio = false;
    m.ta.scrollTop = m.ta.scrollHeight;
  }

  function nivel(n) {
    var m = A; if (!m) return;
    n = Math.max(0, Math.min(1, +n || 0));
    m.b.style.setProperty('--n', n);
    if (m.onda) m.onda.style.setProperty('--n', n);
    if (m.globito) m.globito.style.setProperty('--n', n);
  }

  return { montar: montar, auto: auto, app: app, estado: estado, dictado: dictado, nivel: nivel, unir: unir,
    s: S, cajas: function () { return M; } };
})();
