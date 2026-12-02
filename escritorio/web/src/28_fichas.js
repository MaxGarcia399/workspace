/* ================= las fichas en la burbuja (ronda 2 · bloque P): un espejo para pintar =================
   Las fichas de verdad son de la APP (Bandeja.swift): un globo suyo pegado al nido del monito, armado con datos del
   portero o de la página, que solo acepta clics de una persona. Aquí vive su ESPEJO, para quien quiera enseñarlas dentro
   de la burbuja (la columna «Te esperan» del chat grande, carril 3 · CONTRATO_BANDEJA.md), con el MISMO diseño
   (decidido el 28-nov, con lo que pidió el dueño el 1-dic):
     · todo del color de su agente (R1-a); el riesgo, aparte, con su medidor de 3 barritas y su palabra;
     · arriba, en un renglón chico, su agente y el medidor; luego el mensaje, grande y hasta 3 renglones (con «…»);
       el dato (el comando, la ruta, la dirección, el borrador) escondido de fábrica, también lo delicado, tras un
       enlace chico («Ver comando», «Ver archivo», «Ver página», «Ver detalle») que lo abre ENTERO en letra de máquina,
       con su barrita, y cambia a «Ocultar»; y abajo «Sí» (lleno de su color) y «No» (neutro), grandes y del ancho de
       la ficha. Las opciones de más, en su renglón aparte y más discretas. Sin emojis: lo que no es letra va dibujado.

     WSFichas.lista()                    → [{id, tono, riesgo, estado, agente, nombre, color, titulo, detalle, dato,
                                             detalle_tipo, sitio, leyo, boton, boton_id, segundo, segundo_id, con_no, no,
                                             casilla, pie, tercero, tercero_id («Hazlo y lo veo»),
                                             identidad: {nombre, rol, donde, ventana},
                                             partes: [{e, v}] (un borrador: Para · Asunto · Texto)}]
     WSFichas.cuenta()                   → cuántas esperan tu clic
     WSFichas.pintar(caja, {mini, agente, tope, globo})   pinta las fichas en `caja` (y las vuelve a pintar cuando cambian)
     WSFichas.soltar(caja)               deja de pintarlas ahí
     WSFichas.alCambiar(fn)              avisa cuando cambian (fn(lista))

   Un botón de aquí NO decide nada: le pide a la app que lo haga ({op: 'ficha_tocar', id, boton}). La app solo lo acepta
   si hubo un clic de una persona en el monito en ese instante y la ficha ya estaba armada; lo coral (delicado) se
   contesta en su ficha de la app, que se abre junto al monito (con UN clic: ya no hay «mantener apretado»). Todo con
   textContent: nada se interpreta como HTML. */
var WSFichas = (function () {
  var S = { lista: [], n: 0, plegada: true }, CAJAS = [], OYEN = [], ABIERTOS = {}, MARCADAS = {};
  var M = { alHost: null };
  var TONOS = { lavanda: 1, ambar: 1, coral: 1, menta: 1 };
  /* R2 · [palabra, barritas, color]; si la app no lo dice (una de antes), sale de su tono */
  var RIESGO = { mira: ['Solo mira', 1, '#9db4ff'], cambia: ['Cambia algo', 2, '#ffcf7a'], delicado: ['Delicado', 3, '#ff8f86'],
    termino: ['Terminó', 0, '#9fe3b0'] };
  var DE_TONO = { lavanda: 'mira', ambar: 'cambia', coral: 'delicado', menta: 'termino' };
  /* el dato de un permiso llega ENTERO hasta el tope de la app (PermisoMotor.topeDato, el mismo del puente) y, si lo
     pasaba, con su renglón «… recortado: N caracteres más»: aquí cabe todo, para que «Ver comando» lo enseñe completo */
  var TOPE_DATO = 20000, TOPE_CAJITA = TOPE_DATO + 200;
  var SVGNS = 'http://www.w3.org/2000/svg';
  /* el enlace que abre el dato, según lo que es (como VerDato en la app); abierto, «Ocultar» */
  var VER = { comando: 'Ver comando', ruta: 'Ver archivo', url: 'Ver página' }, OCULTAR = 'Ocultar';
  function verDato(f) { return VER[f.detalle_tipo] || 'Ver detalle'; }

  function host(op) {
    if (M.alHost) { try { M.alHost(op); } catch (e) { } return; }
    try { WSM.host(op); } catch (e) { }
  }
  function nodo(t, c, txt) { var e = document.createElement(t); if (c) e.className = c; if (txt != null) e.textContent = txt; return e; }
  function txt(v, tope) { return typeof v === 'string' ? v.slice(0, tope || 400) : ''; }
  /* de lo que manda la app solo se guardan estos campos, como texto */
  function limpia(f) {
    if (!f || typeof f !== 'object' || !f.id) return null;
    var tono = TONOS[f.tono] ? f.tono : 'lavanda';
    return { id: txt(f.id, 200), tono: tono, riesgo: RIESGO[f.riesgo] ? f.riesgo : DE_TONO[tono], estado: txt(f.estado, 20), agente: txt(f.agente, 80),
      nombre: txt(f.nombre, 60), color: /^#[0-9a-fA-F]{6}$/.test(f.color || '') ? f.color : '#8b5cf6', titulo: txt(f.titulo, 300),
      detalle: txt(f.detalle, TOPE_CAJITA), dato: txt(f.dato, TOPE_CAJITA), detalle_tipo: txt(f.detalle_tipo, 20), sitio: txt(f.sitio, 300), leyo: txt(f.leyo, 200),
      boton: txt(f.boton, 60), boton_id: txt(f.boton_id, 40), segundo: txt(f.segundo, 60), segundo_id: txt(f.segundo_id, 40),
      /* A2 · «Hazlo y lo veo» y la identidad de lo que se tocaría (la dio el sistema; aquí solo es texto) */
      tercero: txt(f.tercero, 60), tercero_id: txt(f.tercero_id, 40),
      identidad: f.identidad && typeof f.identidad === 'object' && txt(f.identidad.nombre, 200)
        ? { nombre: txt(f.identidad.nombre, 200), rol: txt(f.identidad.rol, 40), donde: txt(f.identidad.donde, 200), ventana: txt(f.identidad.ventana, 200) } : null,
      partes: (Array.isArray(f.partes) ? f.partes : []).slice(0, 6).map(function (p) { return { e: txt(p && p.e, 20), v: txt(p && p.v, 4000) }; })
        .filter(function (p) { return p.e; }),
      conRenglones: Array.isArray(f.renglones) && f.renglones.length > 0, con_no: f.con_no !== false, no: txt(f.no, 20) || 'No',
      casilla: txt(f.casilla, 120), resaltar: !!f.resaltar, pie: txt(f.pie, 300) };
  }
  function poner(d) {
    var l = (d && Array.isArray(d.fichas) ? d.fichas : []).map(limpia).filter(Boolean);
    S.lista = l; S.n = Math.max(0, +(d && d.n) || 0); S.plegada = !!(d && d.plegada);
    var hay = {}; l.forEach(function (f) { hay[f.id] = 1; });
    for (var k in ABIERTOS) if (!hay[k]) delete ABIERTOS[k];
    CAJAS.forEach(function (c) { pinta(c); });
    OYEN.forEach(function (fn) { try { fn(S.lista.slice()); } catch (e) { } });
  }
  /* M-3: con el marco del botón tocado (la app solo acepta un clic de persona SOBRE ese botón, y lo gasta) */
  function marco(n) {
    try { var r = n.getBoundingClientRect(); return [r.left, r.top, r.width, r.height]; } catch (e) { return null; }
  }
  function tocar(f, boton, n) {
    var o = { op: 'ficha_tocar', id: f.id, boton: boton }, r = n ? marco(n) : null;
    if (r) o.r = r;
    if (f.casilla) o.casilla = !!MARCADAS[f.id];          /* (su casilla, en Windows: la cáscara la revisa) */
    host(o);
  }

  /* el texto del dato, ENTERO y como texto, con el sitio de una dirección resaltado */
  function conSitio(n, s, sitio) {
    var i = sitio ? s.toLowerCase().indexOf(sitio.toLowerCase()) : -1;
    if (i < 0) { n.textContent = s; return; }
    n.appendChild(document.createTextNode(s.slice(0, i)));
    n.appendChild(nodo('b', null, s.slice(i, i + sitio.length)));
    n.appendChild(document.createTextNode(s.slice(i + sitio.length)));
  }
  function claro(c) { var n = parseInt(c.slice(1), 16); return (((n >> 16) & 255) * 299 + ((n >> 8) & 255) * 587 + (n & 255) * 114) / 1000 > 150; }
  /* R2 · el medidor: 3 barritas que suben y se llenan, y su palabra; «Terminó», su palomita dibujada */
  function medidor(r) {
    var R = RIESGO[r] || RIESGO.mira, m = nodo('span', 'wsf-rg ' + r), b = nodo('span', 'bars');
    m.style.setProperty('--rc', R[2]);
    if (r === 'termino' && !document.createElementNS) b.appendChild(nodo('i', 'ok'));
    else if (r === 'termino') {
      var s = document.createElementNS(SVGNS, 'svg'); s.setAttribute('viewBox', '0 0 16 16'); s.setAttribute('class', 'ico');
      var p = document.createElementNS(SVGNS, 'path'); p.setAttribute('d', 'M3 8.5l3.2 3L13 4.5'); p.setAttribute('fill', 'none');
      p.setAttribute('stroke', 'currentColor'); p.setAttribute('stroke-width', '1.8'); p.setAttribute('stroke-linecap', 'round'); p.setAttribute('stroke-linejoin', 'round');
      s.appendChild(p); b.appendChild(s);
    } else for (var i = 1; i <= 3; i++) b.appendChild(nodo('i', i <= R[1] ? 'on' : ''));
    m.appendChild(b); m.appendChild(nodo('span', 'pal', R[0]));
    return m;
  }

  /* una ficha: su agente y el medidor, el mensaje, el dato escondido tras su enlace, y abajo «Sí» y «No» */
  function ficha(f, mini, o) {
    o = o || {};
    var n = nodo('div', 'wsf ' + f.riesgo + (mini ? ' mini' : '') + (o.globo ? ' globo' : ''));
    n.setAttribute('data-ficha', f.id); n._ficha = f.id;
    n.style.setProperty('--c', f.color);
    n.style.setProperty('--ink', claro(f.color) ? '#1b1530' : '#ffffff');
    if (f.pie) n.title = f.pie;
    /* arriba, en un renglón chico: su agente en su color y, a la derecha, el medidor */
    var quien = nodo('div', 'wsf-quien'); quien.appendChild(nodo('b', null, f.nombre)); quien.appendChild(medidor(f.riesgo));
    n.appendChild(quien);
    /* el mensaje: grande y claro, hasta 3 renglones (entero, en su globito) */
    var hd = nodo('div', 'wsf-hd', f.titulo); hd.title = f.titulo; n.appendChild(hd);
    if (f.leyo) n.appendChild(nodo('span', 'wsf-leyo', f.leyo));
    /* el dato: escondido de fábrica (también lo delicado); su enlace lo abre ENTERO y cambia a «Ocultar» */
    var det = null;
    if (f.identidad) {
      /* A2 · lo que se tocaría: su nombre y su rol, dónde está y en qué ventana */
      det = nodo('div', 'wsf-id'); var r1 = nodo('div', 'wsf-id-n');
      r1.appendChild(nodo('b', null, '«' + f.identidad.nombre + '»')); if (f.identidad.rol) r1.appendChild(nodo('small', null, f.identidad.rol));
      det.appendChild(r1);
      if (f.identidad.donde) det.appendChild(nodo('span', null, 'En: ' + f.identidad.donde));
      if (f.identidad.ventana) det.appendChild(nodo('span', 'v', 'Ventana: «' + f.identidad.ventana + '»'));
    } else if (f.partes.length) {
      /* un borrador de correo: Para · Asunto · Texto, cada uno con su etiqueta */
      det = nodo('div', 'wsf-partes');
      f.partes.forEach(function (p) {
        var r = nodo('div', 'wsf-parte');
        r.appendChild(nodo('small', null, p.e)); r.appendChild(nodo('span', p.v ? null : 'vacio', p.v || '(vacío)'));
        det.appendChild(r);
      });
    } else if (f.dato || f.detalle) {
      det = nodo('div', 'wsf-det dato');
      conSitio(det, f.dato || f.detalle, f.detalle_tipo === 'url' ? f.sitio : '');
    }
    if (det) {
      var etq = verDato(f), ver = nodo('button', 'wsf-ver');
      var abrir = function (si) {
        det.hidden = !si; ver.textContent = si ? OCULTAR : etq;
        ver.setAttribute('aria-expanded', si ? 'true' : 'false'); n.classList.toggle('abierto', si);
      };
      /* (en su lugar: ni se repinta la ficha ni se mueve nada más que lo que está debajo) */
      ver.onclick = function () { var si = !ABIERTOS[f.id]; if (si) ABIERTOS[f.id] = 1; else delete ABIERTOS[f.id]; abrir(si); };
      n.appendChild(det); n.appendChild(ver);
      abrir(!!ABIERTOS[f.id]);
    }
    /* abajo, los botones para contestar; las opciones de más, en su renglón aparte */
    var bt = nodo('div', 'wsf-bt'), mas = nodo('div', 'wsf-otros'), cas = null;
    if (o.propia && f.casilla) {
      /* F2 · en Windows esta ES su ficha: su casilla (encargar con un motor que Workspace no acota pide marcar «igual
         que en su página»). Marcarla no decide nada: va con el botón y la cáscara la revisa (si falta, la resalta) */
      cas = nodo('button', 'wsf-casilla', f.casilla);
      var marcar = function () {
        var on = !!MARCADAS[f.id];
        cas.className = 'wsf-casilla' + (on ? ' on' : f.resaltar ? ' resaltar' : '');
        cas.setAttribute('aria-pressed', on ? 'true' : 'false');
      };
      cas.onclick = function () { if (MARCADAS[f.id]) delete MARCADAS[f.id]; else MARCADAS[f.id] = 1; marcar(); };
      marcar();
    }
    if (!o.propia && (f.tono === 'coral' || f.casilla || f.conRenglones)) {
      /* lo coral (delicado), una casilla y elegir entre archivos se contestan en su ficha de la app: aquí se lleva a ella
         (en Windows esta ES su ficha, junto al nido: `propia`, con sus botones de verdad; 29_windows.js) */
      var ir = nodo('button', 'wsf-btn', 'Ver junto al monito');
      ir.onclick = function () { host({ op: 'ficha_ver', id: f.id, boton: 'ver' }); };
      bt.appendChild(ir);
    } else {
      if (f.boton) { var b = nodo('button', 'wsf-btn', f.boton); b.onclick = function () { tocar(f, f.boton_id, b); }; bt.appendChild(b); }
      /* A2 · «Hazlo y lo veo»: la misma aprobación (la revisa la app igual) y esa vez lo ves en vivo */
      if (f.tercero) { var s3 = nodo('button', 'wsf-btn sec', f.tercero); s3.onclick = function () { tocar(f, f.tercero_id, s3); }; mas.appendChild(s3); }
      if (f.segundo) { var s2 = nodo('button', 'wsf-btn sec', f.segundo); s2.onclick = function () { tocar(f, f.segundo_id, s2); }; mas.appendChild(s2); }
    }
    if (f.con_no) { var no = nodo('button', 'wsf-no', f.no); no.onclick = function () { tocar(f, 'no'); }; bt.appendChild(no); }
    /* los dos, del mismo ancho; si la palabra de uno no cabe en la mitad, uno arriba del otro (nunca se salen) */
    if ([].some.call(bt.children, function (x) { return (x.textContent || '').length > 12; })) bt.classList.add('largo');
    if (cas) n.appendChild(cas);
    if (bt.children.length) n.appendChild(bt);
    if (mas.children.length) n.appendChild(mas);
    return n;
  }
  /* ¿se anima? (con «reducir movimiento», o sin la burbuja, todo cambia de una vez) */
  function mueve(n) {
    try { return !!(n && typeof n.animate === 'function' && typeof WSM !== 'undefined' && WSM.quieto && !WSM.quieto()); } catch (e) { return false; }
  }
  function hijos(caja) { return [].slice.call(caja.children || []); }
  /* La caja se pinta POR FICHA (su id): la que no cambió se queda tal cual (no vuelve a entrar ni parpadea), la nueva
     entra una vez, la que cambió se rehace en su lugar y la que se contestó sale más corto (.sale) sin dejar su hueco
     de golpe: las de abajo suben deslizándose (FLIP con translate). Antes se rehacía TODA la caja en cada cambio y las
     que se quedaban volvían a aparecer desde cero. */
  function pinta(c) {
    var caja = c.caja, o = c.o || {};
    var l = S.lista.filter(function (f) { return !o.agente || f.agente === o.agente; });
    var tope = +o.tope || 0, mas = tope && l.length > tope ? l.length - tope : 0;
    if (mas) l = l.slice(0, tope);
    caja.classList.add('wsf-caja');
    var anim = mueve(caja) && !caja.hidden, viejas = {}, antes = [];
    hijos(caja).forEach(function (n) {
      if (n.classList.contains('wsf-mas')) { n.remove(); return; }
      var id = n._ficha;
      if (!id || n.classList.contains('sale')) return;
      viejas[id] = n;
      if (anim) antes.push([n, n.offsetTop]);
    });
    var nuevas = l.map(function (f) {
      var k = JSON.stringify([f, o.mini !== false, !!o.globo]), v = viejas[f.id];
      if (v && v._firma === k) { delete viejas[f.id]; return v; }
      var n = ficha(f, o.mini !== false, { globo: o.globo }); n._firma = k;
      /* cambió lo que dice (otra ficha con el mismo id): en su lugar, sin volver a entrar */
      if (v) { n.style.animation = 'none'; caja.insertBefore(n, v); v.remove(); delete viejas[f.id]; }
      return n;
    });
    /* las que ya no están: salen en su lugar, encima, sin ocupar lugar (o se van ya, sin movimiento) */
    for (var id in viejas) {
      var x = viejas[id];
      if (!anim) { x.remove(); continue; }
      x.style.position = 'absolute'; x.style.left = x.offsetLeft + 'px'; x.style.top = x.offsetTop + 'px'; x.style.width = x.offsetWidth + 'px';
      x.style.margin = '0'; x.classList.add('sale');
      (function (y) {
        var fin = function () { if (y.parentNode) y.remove(); esconder(); };
        y.addEventListener('animationend', fin); setTimeout(fin, 260);
      })(x);
    }
    /* en su orden (insertar solo lo que falta: mover un nodo que ya estaba le reinicia su animación) */
    nuevas.forEach(function (n, i) {
      var h = hijos(caja).filter(function (z) { return !z.classList.contains('sale'); });
      if (h[i] !== n) caja.insertBefore(n, h[i] || null);
    });
    if (mas) { var v = nodo('button', 'wsf-mas', 'Ver todas (' + (l.length + mas) + ')'); v.onclick = function () { host({ op: 'ficha_ver', id: '', boton: 'ver' }); }; caja.appendChild(v); }
    /* lo que se recorrió (porque otra salió o entró arriba) llega a su lugar deslizándose */
    antes.forEach(function (x) {
      var n = x[0]; if (!n.parentNode || n.classList.contains('sale')) return;
      var d = x[1] - n.offsetTop;
      if (Math.abs(d) > .5) n.animate([{ translate: '0 ' + d + 'px' }, { translate: '0 0' }], { duration: 240, easing: 'cubic-bezier(.2,.8,.2,1)' });
    });
    function esconder() { caja.hidden = !hijos(caja).some(function (z) { return z._ficha; }) && o.esconder !== false; }
    if (l.length || !anim) caja.hidden = !l.length && o.esconder !== false;
  }
  function pintar(caja, o) {
    if (!caja) return;
    soltar(caja);
    var c = { caja: caja, o: o || {} };
    CAJAS.push(c); pinta(c);
  }
  function soltar(caja) { CAJAS = CAJAS.filter(function (c) { return c.caja !== caja; }); }
  function alCambiar(fn) { if (typeof fn === 'function') OYEN.push(fn); }

  M.poner = poner; M.pintar = pintar; M.soltar = soltar; M.alCambiar = alCambiar; M.ficha = ficha; M.limpia = limpia;
  M.lista = function () { return S.lista.slice(); };
  M.cuenta = function () { return S.n; };
  M.plegada = function () { return S.plegada; };
  return M;
})();
