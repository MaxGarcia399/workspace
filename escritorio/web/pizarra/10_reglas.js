/* ================= la pizarra · las reglas (P4-a): el agente da la plantilla y el contenido; la app decide =================
   El agente NO dibuja: elige una de 5 plantillas y escribe el contenido, sin posiciones, tamaños ni colores. Aquí se
   revisa con las reglas (las 9 de la v3 más la de la v6: medir antes de dibujar) y se arma lo que se dibuja:
     · plantilla desconocida o vacía → no se dibuja (ok: false) y la herramienta le dice al agente que lo mande como
       texto al chat;
     · más pasos (o renglones) de los que caben → se parte en pizarras con «Sigue», parejas (5 → 3 + 2, nunca 4 + 1);
     · texto que se pasa → se recorta con «…» y se avisa (avisos: lo que la herramienta le contesta al agente).
   Funciones puras: misma entrada, mismo resultado (sin hora, sin azar, sin DOM). Las usa la página de la pizarra
   (30_pizarra.js) y se prueban en node (tests/test_companero_pizarra.py). */
var WSPReglas = (function () {
  var PLANTILLAS = ['pasos', 'lista', 'comparar', 'antes_despues', 'nota'];
  /* los topes: piezas por pizarra y palabras (y letras, de respaldo) por texto */
  var LIM = {
    pasos: [2, 4], items: [2, 6], lado: [1, 5], partes: 5,
    palabras: { titulo: 7, nombre: 4, caja: 14, item: 10, lado: 8, nota: 26 },
    letras: { titulo: 80, nombre: 48, caja: 140, item: 100, lado: 90, nota: 260 }
  };
  /* las reglas, como las ve el socio (v3 · REGLAS, con la 9 de la v6) */
  var REGLAS = [
    ['Una idea por pizarra', 'Si hay más ideas, son más pizarras en pasos con «Sigue» (P2-a).'],
    ['5 plantillas', 'Pasos · Lista · Comparación · Antes → después · Nota. Nada más.'],
    ['El agente no da posiciones ni colores', 'Solo el contenido. La app acomoda, mide y colorea con el color del agente.'],
    ['Topes de texto', 'Título ≤ 7 palabras · caja ≤ 14 · renglón de lista ≤ 10.'],
    ['Topes de piezas', 'Pasos: 2 a 4 · Lista: 2 a 6 renglones · Comparación: hasta 5 por lado.'],
    ['Si se pasa', 'Más pasos: los parte en pizarras con «Sigue». Más texto: recorta con «…» y dice que lo hizo.'],
    ['Si no sirve', 'Una plantilla que no existe o vacía no se dibuja: va como texto normal al chat.'],
    ['Nunca tapa lo que explica', 'Abre en espacio libre, se puede arrastrar y no caduca mientras lees.'],
    ['Mide antes de dibujar', 'Si las cajas no caben en fila a 120 de ancho, se apilan; una palabra larga se parte dentro de su caja: el texto nunca se sale.']
  ];
  var CHAT = ' Mándalo como texto en el chat.';

  /* el texto limpio: sin caracteres de control ni invisibles, los espacios en uno */
  var INVISIBLES = /[\u0000-\u001f\u007f-\u009f\u00ad\u200b-\u200f\u2028-\u202e\u2060-\u2064\ufeff]/g;
  function limpio(t) {
    if (t == null || typeof t === 'object' || typeof t === 'function') return '';
    return String(t).replace(INVISIBLES, ' ').replace(/\s+/g, ' ').trim();
  }
  function letras(s) { return Array.from(s); }
  /* hasta `nPal` palabras y `nLet` letras; si se pasa, «…» al final → {t, c (se recortó)} */
  function corta(t, nPal, nLet) {
    var s = limpio(t), w = s ? s.split(' ') : [], c = false;
    if (w.length > nPal) { w = w.slice(0, nPal); c = true; }
    s = w.join(' ');
    var L = letras(s);
    if (L.length > nLet) {
      var k = s.lastIndexOf(' ', nLet - 1);
      s = k > nLet * 0.6 ? s.slice(0, k) : L.slice(0, nLet - 1).join('');
      c = true;
    }
    if (c) s = s.replace(/[\s,;:.·—–-]+$/, '') + '…';
    return { t: s, c: c };
  }
  /* partir n piezas en grupos parejos de a lo más `tope` (5 → 3 + 2; 9 → 3 + 3 + 3): nunca queda una sola */
  function grupos(n, tope) {
    var k = Math.ceil(n / tope), base = Math.floor(n / k), extra = n % k, out = [], i = 0;
    for (var g = 0; g < k; g++) { var m = base + (g < extra ? 1 : 0); out.push([i, i + m]); i += m; }
    return out;
  }

  /* lo que hizo la app, para el agente: cada cosa una vez; los recortes del mismo tipo, juntos («Recorté 6 renglones…») */
  function Avisos() { this.l = []; this.tipos = {}; }
  Avisos.prototype.uno = function (t) { if (this.l.indexOf(t) < 0) this.l.push(t); };
  Avisos.prototype.recorte = function (tipo, uno, varios) {
    var x = this.tipos[tipo];
    if (!x) { x = this.tipos[tipo] = { n: 0, uno: uno, varios: varios, i: this.l.length }; this.l.push(x); }
    x.n++;
  };
  Avisos.prototype.lista = function () {
    return this.l.map(function (x) { return typeof x === 'string' ? x : x.n === 1 ? x.uno : x.varios(x.n); });
  };

  /* una caja {t, d} (o un texto suelto: su nombre). `de`: «del paso 2», «del antes»… */
  function caja(x, av, de) {
    var t = '', d = '';
    if (typeof x === 'string' || typeof x === 'number') t = x;
    else if (x && typeof x === 'object' && !Array.isArray(x)) { t = x.t; d = x.d; }
    var n = corta(t, LIM.palabras.nombre, LIM.letras.nombre), e = corta(d, LIM.palabras.caja, LIM.letras.caja);
    if (n.c) av.recorte('nombre', 'Recorté el nombre ' + de + ' a ' + LIM.palabras.nombre + ' palabras.',
                        function (k) { return 'Recorté ' + k + ' nombres a ' + LIM.palabras.nombre + ' palabras.'; });
    if (e.c) av.recorte('caja', 'Recorté ' + (n.t ? '«' + n.t.replace(/…$/, '') + '»' : 'lo ' + de) + ' a ' + LIM.palabras.caja + ' palabras.',
                        function (k) { return 'Recorté ' + k + ' cajas a ' + LIM.palabras.caja + ' palabras.'; });
    return { t: n.t, d: e.t };
  }
  function renglon(x, nPal, nLet, av) {
    var r = corta(x && typeof x === 'object' && !Array.isArray(x) ? x.t : x, nPal, nLet);
    if (r.c) av.recorte('renglon' + nPal, 'Recorté un renglón a ' + nPal + ' palabras.',
                        function (k) { return 'Recorté ' + k + ' renglones a ' + nPal + ' palabras.'; });
    return r.t;
  }
  /* la nota: «**así**» resalta. → [{t, r}] con lo resaltado aparte (un ** sin pareja se queda como texto) */
  function trozos(texto, av) {
    var partes = limpio(texto).split('**'), pal = [], esp = false;
    if (partes.length % 2 === 0) { var ult = partes.pop(); partes[partes.length - 1] += ult; }
    partes.forEach(function (s, k) {
      (s.match(/\s+|[^\s]+/g) || []).forEach(function (m) {
        if (/^\s+$/.test(m)) { esp = true; return; }
        pal.push({ p: m, r: k % 2 === 1, esp: pal.length ? esp : false });   /* esp: ¿iba un espacio antes? */
        esp = false;
      });
    });
    var corto = false, total = 0, quedan = [];
    for (var i = 0; i < pal.length; i++) {
      var w = pal[i], n = letras(w.p).length + (quedan.length && w.esp ? 1 : 0);
      if (quedan.length >= LIM.palabras.nota || total + n > LIM.letras.nota) { corto = true; break; }
      quedan.push(w); total += n;
    }
    if (corto && quedan.length) {
      var u = quedan[quedan.length - 1];
      quedan[quedan.length - 1] = { p: u.p.replace(/[,;:.·—–-]+$/, '') + '…', r: u.r, esp: u.esp };
      av.uno('El texto pasaba de ' + LIM.palabras.nota + ' palabras: lo recorté con «…»; lo demás, dilo en el chat.');
    }
    /* los trozos: el espacio dentro de lo resaltado es suyo; el de la orilla, del texto normal */
    var out = [];
    quedan.forEach(function (w) {
      var cur = out[out.length - 1];
      if (cur && w.esp) {
        if (cur.r === w.r || !cur.r) cur.t += ' ';
        else { cur = { t: ' ', r: false }; out.push(cur); }
      }
      if (cur && cur.r === w.r) cur.t += w.p;
      else out.push({ t: w.p, r: w.r });
    });
    return out;
  }
  function vacio(x) { return !x || (!x.t && !x.d); }
  function lista(x) { return Array.isArray(x) ? x : []; }

  /* revisa lo que mandó el agente → {ok:true, plantilla, titulo, partes:[…], avisos:[…]} o {ok:false, motivo, avisos:[]} */
  function validar(s) {
    var av = new Avisos();
    function no(m) { return { ok: false, motivo: m + CHAT, avisos: [] }; }
    if (!s || typeof s !== 'object' || Array.isArray(s)) return no('No llegó una pizarra (falta la plantilla y su contenido).');
    var pl = limpio(s.plantilla);
    if (!pl) return no('Falta la plantilla: es una de ' + PLANTILLAS.join(', ') + '.');
    if (PLANTILLAS.indexOf(pl) < 0) return no('No conozco la plantilla «' + corta(pl, 4, 30).t + '» (hay: ' + PLANTILLAS.join(', ') + '): no la dibujé.');
    var ti = corta(s.titulo, LIM.palabras.titulo, LIM.letras.titulo);
    if (ti.c) av.uno('Recorté el título a ' + LIM.palabras.titulo + ' palabras.');
    var titulo = ti.t, partes = [];
    function enGrupos(n, tope, cual) {
      var gs = grupos(n, tope);
      if (gs.length > LIM.partes) {
        av.uno('Más de ' + LIM.partes * tope + ' ' + cual + ': puse los primeros ' + LIM.partes * tope + '; lo demás, dilo en el chat.');
        gs = grupos(LIM.partes * tope, tope);
      }
      if (gs.length > 1) av.uno(Math.min(n, LIM.partes * tope) + ' ' + cual + ' no caben en una: los partí en ' + gs.length + ' pizarras con «Sigue».');
      return gs;
    }
    if (pl === 'pasos') {
      var crudos = lista(s.pasos), ps = [];
      crudos.forEach(function (x, i) { var c = caja(x, av, 'del paso ' + (i + 1)); if (!vacio(c)) ps.push(c); });
      if (ps.length < crudos.length) av.uno('Quité ' + (crudos.length - ps.length) + ' paso' + (crudos.length - ps.length === 1 ? '' : 's') + ' vacío' + (crudos.length - ps.length === 1 ? '' : 's') + '.');
      if (ps.length < LIM.pasos[0]) return no('Una pizarra de pasos lleva al menos ' + LIM.pasos[0] + ' pasos con texto: no la dibujé.');
      enGrupos(ps.length, LIM.pasos[1], 'pasos').forEach(function (g) {
        partes.push({ plantilla: 'pasos', titulo: titulo, base: g[0], cajas: ps.slice(g[0], g[1]) });
      });
    } else if (pl === 'lista') {
      var its = [];
      lista(s.items).forEach(function (x) { var r = renglon(x, LIM.palabras.item, LIM.letras.item, av); if (r) its.push(r); });
      if (its.length < LIM.items[0]) return no('Una lista lleva al menos ' + LIM.items[0] + ' renglones con texto: no la dibujé.');
      enGrupos(its.length, LIM.items[1], 'renglones').forEach(function (g) {
        partes.push({ plantilla: 'lista', titulo: titulo, base: g[0], items: its.slice(g[0], g[1]) });
      });
    } else if (pl === 'comparar') {
      var lados = [s.izq, s.der].map(function (x, k) {
        var nombre = k ? 'B' : 'A', t = '', items = [];
        if (Array.isArray(x)) items = x;
        else if (x && typeof x === 'object') { t = x.t; items = lista(x.items); }
        else t = x;
        var n = corta(t, LIM.palabras.nombre, LIM.letras.nombre);
        if (n.c) av.recorte('lado', 'Recorté el nombre del lado ' + nombre + ' a ' + LIM.palabras.nombre + ' palabras.',
                            function () { return 'Recorté el nombre de los dos lados a ' + LIM.palabras.nombre + ' palabras.'; });
        var llenos = items.filter(function (y) { return limpio(y && typeof y === 'object' && !Array.isArray(y) ? y.t : y); });
        if (llenos.length > LIM.lado[1]) {
          av.uno('El lado ' + (n.t ? '«' + n.t + '»' : nombre) + ' traía ' + llenos.length + ' renglones: dejé los primeros ' + LIM.lado[1] + '.');
          llenos = llenos.slice(0, LIM.lado[1]);
        }
        return { t: n.t, items: llenos.map(function (y) { return renglon(y, LIM.palabras.lado, LIM.letras.lado, av); }) };
      });
      if (lados.some(function (l) { return !l.t && !l.items.length; })) return no('A la comparación le falta un lado (izq o der): no la dibujé.');
      partes.push({ plantilla: 'comparar', titulo: titulo, lados: lados });
    } else if (pl === 'antes_despues') {
      var a = caja(s.antes, av, 'del antes'), d = caja(s.despues, av, 'del después');
      if (vacio(a) || vacio(d)) return no('Le falta el antes o el después: no la dibujé.');
      partes.push({ plantilla: 'antes_despues', titulo: titulo, cajas: [a, d] });
    } else {
      var tx = trozos(s.texto, av);
      if (!tx.length) return no('La nota está vacía: no la dibujé.');
      partes.push({ plantilla: 'nota', titulo: titulo, texto: tx });
    }
    return { ok: true, plantilla: pl, titulo: titulo, partes: partes, avisos: av.lista() };
  }

  return { PLANTILLAS: PLANTILLAS, LIM: LIM, REGLAS: REGLAS, limpio: limpio, corta: corta, grupos: grupos, validar: validar };
})();
