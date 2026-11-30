'use strict';
/* app.js · enrutador (por # en la URL) y páginas del adoptante:
 * inicio, catálogo, ficha, registro, inicio de sesión, solicitud (test + datos) y estado de la solicitud.
 * Las páginas del administrador están en admin.js. */

const estado = { usuario: null, filtros: null };
let temporizador = null; // carrusel automático o sondeo de solicitud pendiente
const app = () => $('#app');

// ---------- Sesión y menú ----------
async function cargarSesion() {
  estado.usuario = (await api('sesion')).usuario;
  pintarMenu();
}

function pintarMenu() {
  const u = estado.usuario;
  let html = '<a href="#/">Inicio</a><a href="#/catalogo">Catálogo</a><a href="#/como-funciona">Cómo funciona</a>';
  if (u?.rol === 'adoptante') html += '<a href="#/mis-solicitudes">Mis solicitudes</a>';
  if (u?.rol === 'admin') html += '<a href="#/admin">Panel</a><a href="#/admin/solicitudes">Solicitudes</a><a href="#/admin/catalogo">Gestionar catálogo</a>';
  html += u
    ? `<span class="saludo">Hola, ${esc(u.nombre.split(' ')[0])}</span><button class="btn mini ghost" id="salir">Salir</button>`
    : '<a class="btn mini ghost" href="#/login">Ingresar</a><a class="btn mini verde" href="#/registro">Registrarme</a>';
  $('#enlaces').innerHTML = html;
  $('#salir')?.addEventListener('click', async () => {
    await api('logout', { metodo: 'POST' });
    estado.usuario = null;
    pintarMenu();
    location.hash = '#/';
    toast('Sesión cerrada. ¡Vuelve pronto!');
  });
  marcarActivo();
}

function marcarActivo() {
  const actual = location.hash.split('?')[0] || '#/';
  $$('#enlaces a:not(.btn)').forEach((a) => a.classList.toggle('activo', a.getAttribute('href') === actual));
}

$('#burger').addEventListener('click', () => $('#enlaces').classList.toggle('abierto'));
$('#enlaces').addEventListener('click', (e) => { if (e.target.closest('a')) $('#enlaces').classList.remove('abierto'); });

// Comprueba la sesión y el rol; si no corresponde, redirige.
function requiere(rol) {
  const u = estado.usuario;
  if (!u) {
    sessionStorage.setItem('volver', location.hash);
    toast('Inicia sesión para continuar.');
    location.hash = '#/login';
    return false;
  }
  if (u.rol !== rol) {
    toast('Esta sección no está disponible para tu cuenta.', 'mal');
    location.hash = u.rol === 'admin' ? '#/admin' : '#/';
    return false;
  }
  return true;
}

// ---------- Enrutador ----------
const rutas = [
  [/^#\/?$/, paginaInicio],
  [/^#\/catalogo$/, paginaCatalogo],
  [/^#\/mascota\/(\d+)$/, paginaMascota],
  [/^#\/como-funciona$/, paginaComoFunciona],
  [/^#\/registro$/, paginaRegistro],
  [/^#\/login$/, paginaLogin],
  [/^#\/solicitar\/(\d+)$/, paginaSolicitar],
  [/^#\/mis-solicitudes$/, paginaMisSolicitudes],
  [/^#\/solicitud\/(\d+)$/, paginaSolicitud],
  [/^#\/admin$/, paginaAdminPanel],
  [/^#\/admin\/solicitudes$/, paginaAdminSolicitudes],
  [/^#\/admin\/catalogo$/, paginaAdminCatalogo]
];

async function render() {
  clearInterval(temporizador);
  document.querySelector('.modal-fondo')?.remove();
  const [ruta, consulta = ''] = (location.hash || '#/').split('?');
  marcarActivo();
  try {
    for (const [patron, pagina] of rutas) {
      const m = ruta.match(patron);
      if (m) { await pagina(...m.slice(1), consulta); window.scrollTo(0, 0); return; }
    }
    app().innerHTML = `<div class="contenedor seccion"><div class="vacio"><div class="emoji">🔍</div><h2>No encontramos esa página</h2><a class="btn" href="#/">Volver al inicio</a></div></div>`;
  } catch (error) {
    if (error.estado === 401) { estado.usuario = null; pintarMenu(); location.hash = '#/login'; return; }
    app().innerHTML = `<div class="contenedor seccion"><div class="vacio"><div class="emoji">😿</div><h2>Algo salió mal</h2><p>${esc(error.message)}</p><a class="btn" href="#/">Volver al inicio</a></div></div>`;
  }
}

async function cargarFiltros() {
  if (!estado.filtros) estado.filtros = await api('filtros');
  return estado.filtros;
}

// ---------- Selección de adopción (buscador) ----------
function formBuscador(f, valores = {}, clase = 'buscador-campos') {
  const lista = (arr) => Object.fromEntries(arr.map((x) => [x, x]));
  return `<div class="${clase}">
    <select name="tipo" aria-label="Tipo de animal">${opciones(T.tipo, valores.tipo, 'Tipo de animal')}</select>
    <select name="tamano" aria-label="Tamaño">${opciones(T.tamano, valores.tamano, 'Tamaño')}</select>
    <select name="sexo" aria-label="Sexo">${opciones(T.sexo, valores.sexo, 'Sexo')}</select>
    <select name="ubicacion" aria-label="Ubicación">${opciones(lista(f.ubicaciones), valores.ubicacion, 'Ubicación')}</select>
    <select name="edad" aria-label="Edad">${opciones(T.edad, valores.edad, 'Edad')}</select>
    <button class="btn" type="submit">Buscar 🐾</button></div>`;
}

function buscarDesde(formulario) {
  const datos = new URLSearchParams();
  new FormData(formulario).forEach((v, k) => { if (v) datos.set(k, v); });
  location.hash = '#/catalogo' + (datos.toString() ? '?' + datos : '');
}

// ---------- Carrusel grande (inicio), estilo "foto a la izquierda, datos a la derecha" ----------
function carruselGrande(mascotas) {
  const lista = mascotas.slice(0, 8);
  const slides = lista.map((m, i) => `<div class="slide ${i === 0 ? 'activa' : ''}" data-id="${m.id}">
      <div class="slide-foto" title="Ver a ${esc(m.nombre)}">${foto(m)}</div>
      <div class="slide-info">
        <h3>Soy ${esc(m.nombre)}</h3>
        <p class="sub">Un ${esc(T.tipo[m.tipo])} ${esc(T.edadCorta[m.edad_categoria])}</p>
        <p class="suave">📍 ${esc(m.ubicacion)}</p>
        <div class="etiquetas" style="margin-bottom:18px">${m.comportamiento.map((t) => `<span class="etq">${esc(t)}</span>`).join('')}</div>
        <a class="btn grande" href="#/mascota/${m.id}">¡Adóptame!</a>
      </div></div>`).join('');
  return `<div class="carrusel" id="cg">
    <button class="flecha-c prev" aria-label="Anterior">‹</button>${slides}<button class="flecha-c next" aria-label="Siguiente">›</button>
    <div class="puntos">${lista.map((_, i) => `<button class="punto ${i === 0 ? 'activo' : ''}" aria-label="Ir a la mascota ${i + 1}"></button>`).join('')}</div></div>`;
}

function activarCarruselGrande() {
  const raiz = $('#cg');
  if (!raiz) return;
  const slides = $$('.slide', raiz), puntos = $$('.punto', raiz);
  let actual = 0;
  const ir = (n) => {
    actual = (n + slides.length) % slides.length;
    slides.forEach((s, i) => s.classList.toggle('activa', i === actual));
    puntos.forEach((p, i) => p.classList.toggle('activo', i === actual));
  };
  $('.prev', raiz).onclick = () => ir(actual - 1);
  $('.next', raiz).onclick = () => ir(actual + 1);
  puntos.forEach((p, i) => { p.onclick = () => ir(i); });
  slides.forEach((s) => { $('.slide-foto', s).onclick = () => { location.hash = '#/mascota/' + s.dataset.id; }; });
  temporizador = setInterval(() => { if (!raiz.matches(':hover')) ir(actual + 1); }, 6000);
}

// ---------- Catálogo deslizante ----------
function deslizante(mascotas) {
  return `<div class="deslizante"><button class="flecha izq" aria-label="Anteriores">‹</button>
    <div class="pista-desl">${mascotas.map(tarjeta).join('')}</div>
    <button class="flecha der" aria-label="Siguientes">›</button></div>`;
}

function activarDeslizante() {
  $$('.deslizante').forEach((raiz) => {
    const pista = $('.pista-desl', raiz);
    $('.izq', raiz).onclick = () => pista.scrollBy({ left: -pista.clientWidth * 0.8, behavior: 'smooth' });
    $('.der', raiz).onclick = () => pista.scrollBy({ left: pista.clientWidth * 0.8, behavior: 'smooth' });
  });
}

// ---------- Páginas ----------
async function paginaInicio() {
  const [{ mascotas }, filtros] = await Promise.all([api('mascotas'), cargarFiltros()]);
  app().innerHTML = `
  <section class="hero"><div class="contenedor hero-in">
    <div><span class="pildora">🐾 Adopta, no compres</span>
      <h1>Encuentra al nuevo integrante de tu familia</h1>
      <p>Medimos qué tan compatible eres con cada mascota, para que la adopción dure toda la vida.</p></div>
    <div class="hero-emojis" aria-hidden="true">🐶🐱🐰</div>
    <div class="dual"><a class="dual-a" href="#/catalogo">🤲 Quiero adoptar</a><a class="dual-b" href="#/login">🔑 Ingresar</a></div>
  </div></section>
  <section class="contenedor"><form class="buscador" id="buscador">
    <h2>Encuentra al nuevo integrante de tu familia</h2>
    <div><small>Quiero adoptar un…</small>${formBuscador(filtros)}</div></form></section>
  <section class="contenedor seccion"><h2 class="centro">Ellos te esperan</h2>
    ${mascotas.length ? carruselGrande(mascotas) : '<div class="vacio"><div class="emoji">🎉</div><h3>¡Todas las mascotas encontraron hogar!</h3><p>Vuelve pronto: pronto llegarán nuevos amigos.</p></div>'}
  </section>
  <section class="contenedor seccion"><h2 class="centro">Así funciona</h2>${pasosHTML()}</section>`;
  $('#buscador').addEventListener('submit', (e) => { e.preventDefault(); buscarDesde(e.target); });
  activarCarruselGrande();
}

function pasosHTML() {
  const pasos = [
    ['📝', 'Regístrate', 'Cuéntanos sobre tu vivienda, tu horario y tus recursos.'],
    ['🔎', 'Elige una mascota', 'Filtra el catálogo y mira tu porcentaje de compatibilidad con cada una.'],
    ['✅', 'Haz el test', 'Un breve test de tenencia responsable y tus datos para la adopción.'],
    ['🎉', 'Recibe la respuesta', 'Nuestro equipo revisa tu solicitud y te avisa aquí mismo.']
  ];
  return `<div class="pasos-grid">${pasos.map(([e, t, d], i) => `<div class="paso-card"><div class="num">${e}</div><h3>${i + 1}. ${t}</h3><p class="suave">${d}</p></div>`).join('')}</div>`;
}

async function paginaComoFunciona() {
  app().innerHTML = `<div class="contenedor seccion"><h1 class="centro">Cómo funciona</h1>${pasosHTML()}
    <div class="panel" style="margin-top:26px"><h2>¿Qué es la compatibilidad?</h2>
    <p>Es un porcentaje que calculamos con tu vivienda, tu tiempo libre, tus ingresos, tu ubicación, tu alimentación disponible, si tienes otras mascotas y el tamaño y comportamiento de cada mascota. Te ayuda a elegir la que mejor encaja con tu vida.</p>
    <p class="suave">Después, el equipo del refugio revisa tu solicitud y decide. Si esta vez no es posible, te sugerimos otras mascotas compatibles: <b>¡no te rindas!</b></p></div></div>`;
}

async function paginaCatalogo(consulta) {
  const params = new URLSearchParams(consulta);
  const [filtros, { mascotas }] = await Promise.all([cargarFiltros(), api('mascotas?' + params)]);
  const valores = Object.fromEntries(params);
  const ordenadas = estado.usuario?.rol === 'adoptante';
  app().innerHTML = `<div class="contenedor"><div class="cabecera-pag"><h1>Catálogo de adopción</h1>
    <p class="suave">${mascotas.length} ${mascotas.length === 1 ? 'mascota espera' : 'mascotas esperan'} un hogar${ordenadas ? ' · ordenadas por tu compatibilidad' : ''}.
    ${ordenadas ? '' : '<a href="#/registro"><b>Regístrate</b></a> para ver tu porcentaje de compatibilidad.'}</p></div>
    <form id="buscador" class="filtros-cat">${formBuscador(filtros, valores, 'contents')}</form>
    ${mascotas.length ? deslizante(mascotas)
      : '<div class="vacio"><div class="emoji">🔍</div><h3>No encontramos mascotas con esos filtros</h3><p class="suave">Prueba quitando alguno: tu compañero ideal puede estar cerca.</p><a class="btn" href="#/catalogo">Ver todas</a></div>'}
  </div>`;
  $('#buscador').addEventListener('submit', (e) => { e.preventDefault(); buscarDesde(e.target); });
  activarDeslizante();
}

async function paginaMascota(id) {
  const { mascota: m } = await api('mascotas/' + id);
  const c = m.compatibilidad, u = estado.usuario;
  const energia = '●'.repeat(m.energia) + '○'.repeat(5 - m.energia);
  const datos = [
    ['Energía', `<span class="energia">${energia}</span>`], ['Puede quedarse sola', `hasta ${m.horas_solo_max} h al día`],
    ['Ejercicio diario', `${m.minutos_ejercicio} min`], ['Necesita patio', sino(m.requiere_patio)],
    ['Convive con niños', sino(m.apto_ninos)], ['Convive con otras mascotas', sino(m.apto_otras_mascotas)],
    ['Hipoalergénico', sino(m.hipoalergenico)], ['Vacunado', sino(m.vacunado)], ['Esterilizado', sino(m.esterilizado)],
    ['Gasto mensual estimado', dinero(m.gasto_mensual)], ['Alimentación', `${esc(m.alimentacion)} (${dinero(m.costo_alimentacion)}/mes)`],
    ['Salud', esc(m.salud)]
  ];
  const panelCompat = c
    ? `<div class="panel"><h2>Tu compatibilidad con ${esc(m.nombre)}</h2><div class="compat-panel">${gauge(c.total, c.nivel)}${barras(c.dimensiones.map((d) => ({ etiqueta: d.etiqueta, puntaje: d.puntaje })))}</div>
       <p class="suave" style="margin-bottom:0">Estimación con los datos de tu registro; se afina cuando llenas la solicitud.</p></div>`
    : u ? '' : `<div class="panel"><h2>¿Qué tan compatible eres?</h2><p><a href="#/login"><b>Inicia sesión</b></a> o <a href="#/registro"><b>regístrate</b></a> para ver tu porcentaje de compatibilidad con ${esc(m.nombre)}.</p></div>`;
  const boton = u?.rol === 'admin' ? '' : `<a class="btn verde grande" href="#/solicitar/${m.id}">💚 Quiero adoptar a ${esc(m.nombre)}</a>`;
  app().innerHTML = `<div class="contenedor seccion"><p><a href="#/catalogo">← Volver al catálogo</a></p>
    <div class="ficha"><div class="ficha-foto">${foto(m)}</div>
    <div><h1>${esc(m.nombre)}</h1>
      <div class="etiquetas"><span class="etq">${esc(T.tipo[m.tipo])}</span><span class="etq lila">${esc(m.raza)}</span><span class="etq verde">${esc(T.sexo[m.sexo])}</span>
        <span class="etq">${esc(T.tamano[m.tamano])}</span><span class="etq lila">${esc(m.edad_texto)}</span><span class="etq rojo">📍 ${esc(m.ubicacion)}</span>
        ${m.estado !== 'disponible' ? `<span class="etq rojo">${esc(T.estadoMascota[m.estado])}</span>` : ''}</div>
      <h3 style="margin-top:20px">Comportamiento</h3>
      <div class="etiquetas">${m.comportamiento.map((t) => `<span class="etq verde">${esc(t)}</span>`).join('')}</div>
      <p style="margin-top:16px">${esc(m.descripcion)}</p>
      <div class="datos">${datos.map(([k, v]) => `<div class="dato"><small>${k}</small><b>${v}</b></div>`).join('')}</div>
      ${panelCompat}${boton}</div></div></div>`;
}

// ---------- Registro e inicio de sesión ----------
function campo(etiqueta, control, ayuda = '') {
  return `<div class="campo"><span class="t">${etiqueta}</span>${control}${ayuda ? `<div class="ayuda">${ayuda}</div>` : ''}</div>`;
}
const siNo = (nombre, valor) => `<div class="radios">${[['si', 'Sí'], ['no', 'No']].map(([v, t]) =>
  `<label class="radio"><input type="radio" name="${nombre}" value="${v}" ${(valor ? 'si' : 'no') === v ? 'checked' : ''} required><span>${t}</span></label>`).join('')}</div>`;
const num = (nombre, valor, min = 0, max = 10000000) => `<input type="number" name="${nombre}" value="${valor}" min="${min}" max="${max}" required>`;

async function paginaRegistro() {
  const f = await cargarFiltros();
  app().innerHTML = `<div class="contenedor seccion"><div class="estrecho"><div class="cabecera-pag"><h1>Crea tu cuenta de adoptante</h1><p class="suave">Con estos datos calculamos tu compatibilidad con cada mascota.</p></div>
    <form class="panel" id="form-registro"><div id="error"></div>
    <div class="rejilla">
      ${campo('Nombre completo', '<input type="text" name="nombre" required maxlength="80" autocomplete="name">')}
      ${campo('Correo electrónico', '<input type="email" name="email" required autocomplete="email">')}
      ${campo('Contraseña', '<input type="password" name="password" required minlength="6" autocomplete="new-password">', 'Mínimo 6 caracteres')}
      ${campo('Edad', num('edad', 25, 1, 120))}
      ${campo('Ocupación', '<input type="text" name="ocupacion" maxlength="80" placeholder="Ej. Diseñadora, estudiante…">')}
      ${campo('Ingresos mensuales (MXN)', num('ingresos', 12000))}
      ${campo('Vivienda', `<select name="vivienda">${opciones(T.vivienda, 'depto_grande')}</select>`)}
      ${campo('Ciudad', `<input type="text" name="ciudad" required list="ciudades" placeholder="Ciudad de México"><datalist id="ciudades">${f.ubicaciones.map((c) => `<option value="${esc(c)}">`).join('')}</datalist>`)}
      ${campo('¿Tienes otras mascotas?', siNo('otras_mascotas', false))}
      ${campo('Horas fuera de casa al día', num('horas_fuera', 8, 0, 24), 'Trabajo, escuela, traslados…')}
      ${campo('Horas libres al día', num('horas_libres', 3, 0, 24))}
      ${campo('Horario en el que tienes tiempo libre', `<select name="horario">${opciones(T.horario, 'tardes')}</select>`)}
    </div>
    <div class="acciones"><span class="suave">¿Ya tienes cuenta? <a href="#/login"><b>Ingresa</b></a></span><button class="btn verde grande" type="submit">Crear cuenta 🐾</button></div></form></div></div>`;
  $('#form-registro').addEventListener('submit', async (e) => {
    e.preventDefault();
    await enviarSesion('registro', e.target);
  });
}

async function paginaLogin() {
  app().innerHTML = `<div class="contenedor seccion"><div class="estrecho"><div class="cabecera-pag"><h1>Ingresar</h1><p class="suave">Adoptantes y administradores entran por aquí.</p></div>
    <form class="panel" id="form-login"><div id="error"></div>
      <div class="rejilla">${campo('Correo electrónico', '<input type="email" name="email" required autocomplete="email">')}
      ${campo('Contraseña', '<input type="password" name="password" required autocomplete="current-password">')}</div>
      <div class="acciones"><span class="suave">¿Primera vez? <a href="#/registro"><b>Regístrate</b></a></span><button class="btn grande" type="submit">Ingresar</button></div></form></div></div>`;
  $('#form-login').addEventListener('submit', async (e) => {
    e.preventDefault();
    await enviarSesion('login', e.target);
  });
}

// Envía registro o login; al terminar vuelve a donde estaba la persona.
async function enviarSesion(ruta, formulario) {
  const boton = $('button[type=submit]', formulario);
  boton.disabled = true;
  try {
    estado.usuario = (await api(ruta, { metodo: 'POST', datos: new FormData(formulario) })).usuario;
    pintarMenu();
    toast(`¡Hola, ${estado.usuario.nombre.split(' ')[0]}! 🐾`, 'ok');
    const volver = sessionStorage.getItem('volver');
    sessionStorage.removeItem('volver');
    location.hash = volver || (estado.usuario.rol === 'admin' ? '#/admin' : '#/catalogo');
  } catch (error) {
    $('#error', formulario).innerHTML = `<div class="error">${esc(error.message)}</div>`;
    boton.disabled = false;
  }
}

// ---------- Solicitud de adopción: datos + test + envío (asistente de 3 pasos) ----------
async function paginaSolicitar(id) {
  if (!requiere('adoptante')) return;
  const [{ mascota: m }, { preguntas }, filtros] = await Promise.all([api('mascotas/' + id), api(`mascotas/${id}/test`), cargarFiltros()]);
  const p = estado.usuario.perfil;
  const preguntasHTML = preguntas.map((q, i) => `<div class="pregunta" data-q="${esc(q.id)}"><h4>${i + 1}. ${esc(q.texto)}</h4>
    ${q.opciones.map((o) => `<label class="opcion"><input type="radio" name="q_${esc(q.id)}" value="${esc(o.clave)}"><span>${esc(o.texto)}</span></label>`).join('')}</div>`).join('');

  app().innerHTML = `<div class="contenedor seccion"><div class="estrecho">
    <div class="cabecera-pag"><h1>Solicitud para adoptar a ${esc(m.nombre)}</h1><p class="suave">${esc(T.tipo[m.tipo])} · ${esc(m.raza)} · ${esc(m.ubicacion)}</p></div>
    <ol class="stepper"><li class="activo">1 · Tus datos</li><li>2 · Test</li><li>3 · Enviar</li></ol>
    <form id="solicitud"><input type="hidden" name="mascota_id" value="${m.id}"><div id="error"></div>

    <section class="paso"><div class="panel"><h2>🏠 Tu hogar</h2><div class="rejilla">
      ${campo('Tipo de vivienda', `<select name="vivienda">${opciones(T.vivienda, p.vivienda)}</select>`)}
      ${campo('La vivienda es…', `<select name="regimen" id="regimen">${opciones(T.regimen, p.regimen)}</select>`)}
      <div class="campo" id="campo-permiso" hidden>${campo('¿Tu arrendador permite mascotas?', siNo('permiso', true))}</div>
      ${campo('Ciudad', `<input type="text" name="ciudad" required value="${esc(p.ciudad)}">`)}
      ${campo('¿Tienes otras mascotas?', siNo('otras_mascotas', p.otras_mascotas))}
      ${campo('¿Hay niños menores de 6 años?', siNo('ninos', false))}
      ${campo('¿Alguien en casa tiene alergia a mascotas?', siNo('alergias', false))}
      ${campo('¿Todos en casa están de acuerdo?', siNo('familia_acuerdo', true))}
    </div></div>
    <div class="panel"><h2>⏰ Tu rutina</h2><div class="rejilla">
      ${campo('Horas que la mascota estaría sola al día', num('horas_solo', p.horas_solo, 0, 24))}
      ${campo('Minutos diarios para pasear y jugar', num('minutos_ejercicio', p.minutos_ejercicio, 0, 600))}
      ${campo('Tu nivel de actividad: <b id="act-val">3</b>/5', `<input type="range" name="actividad" min="1" max="5" value="3" id="actividad">`, '1 = muy tranquilo · 5 = muy deportista')}
    </div></div>
    <div class="panel"><h2>💰 Tus recursos</h2><div class="rejilla">
      ${campo('Presupuesto mensual para la mascota (MXN)', num('presupuesto', p.presupuesto), `Gasto estimado de ${esc(m.nombre)}: ${dinero(m.gasto_mensual)}`)}
      ${campo('De ese presupuesto, para alimentación (MXN)', num('presupuesto_alimentacion', p.presupuesto_alimentacion), `Su alimentación cuesta unos ${dinero(m.costo_alimentacion)}/mes`)}
      ${campo('Ahorros para emergencias veterinarias (MXN)', num('ahorros', p.ahorros))}
      ${campo('¿Tus ingresos son estables?', siNo('ingreso_estable', true))}
    </div></div>
    <div class="panel"><h2>🎓 Tu experiencia</h2><div class="rejilla">
      ${campo('Experiencia cuidando mascotas', `<select name="experiencia">${opciones(T.experiencia, 0)}</select>`)}
      ${campo('¿Aceptas visitas de seguimiento tras la adopción?', siNo('acepta_seguimiento', true))}
    </div></div>
    <div class="acciones"><a class="btn ghost" href="#/mascota/${m.id}">Cancelar</a><button type="button" class="btn grande" data-ir="2">Siguiente: el test →</button></div></section>

    <section class="paso" hidden><div class="panel"><h2>✅ Test de adopción responsable</h2>
      <p class="suave">${preguntas.length} preguntas. Responde con sinceridad: nos ayuda a asegurar el bienestar de ${esc(m.nombre)}.</p>${preguntasHTML}</div>
      <div class="acciones"><button type="button" class="btn ghost" data-ir="1">← Atrás</button><button type="button" class="btn grande" data-ir="3">Siguiente →</button></div></section>

    <section class="paso" hidden><div class="panel"><h2>💌 Último paso</h2>
      ${campo('¿Por qué quieres adoptar a ' + esc(m.nombre) + '?', '<textarea name="motivo" maxlength="500" placeholder="Cuéntanos tu motivación (opcional)"></textarea>')}
      <label class="opcion" style="margin-top:14px"><input type="checkbox" id="confirmo" required><span>Confirmo que mis datos son verdaderos y me comprometo a cuidar a ${esc(m.nombre)} toda su vida.</span></label></div>
      <div class="acciones"><button type="button" class="btn ghost" data-ir="2">← Atrás</button><button type="submit" class="btn verde grande" id="enviar">Enviar solicitud 🐾</button></div></section>
    </form></div></div>`;

  const formulario = $('#solicitud'), secciones = $$('.paso', formulario), pasos = $$('.stepper li');
  const mostrar = (n) => {
    secciones.forEach((s, i) => { s.hidden = i + 1 !== n; });
    pasos.forEach((li, i) => { li.classList.toggle('activo', i + 1 === n); li.classList.toggle('hecho', i + 1 < n); });
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };
  // Valida solo los campos de la sección visible (las otras están ocultas).
  const validar = (n) => {
    if (n === 1) return $$('input,select', secciones[0]).every((el) => el.hidden || el.closest('[hidden]') || el.reportValidity());
    if (n === 2) {
      const falta = $$('.pregunta', secciones[1]).filter((q) => !$('input:checked', q));
      $$('.pregunta', secciones[1]).forEach((q) => q.classList.toggle('falta', falta.includes(q)));
      if (falta.length) { toast(`Te faltan ${falta.length} pregunta(s) por responder.`, 'mal'); falta[0].scrollIntoView({ behavior: 'smooth', block: 'center' }); return false; }
    }
    return true;
  };
  let actual = 1;
  $$('[data-ir]', formulario).forEach((b) => b.addEventListener('click', () => {
    const destino = Number(b.dataset.ir);
    if (destino > actual && !validar(actual)) return;
    actual = destino; mostrar(actual);
  }));
  $('#regimen').addEventListener('change', (e) => { $('#campo-permiso').hidden = e.target.value !== 'rentada'; });
  $('#actividad').addEventListener('input', (e) => { $('#act-val').textContent = e.target.value; });

  formulario.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!$('#confirmo').checked) return toast('Confirma el compromiso para enviar.', 'mal');
    const boton = $('#enviar');
    boton.disabled = true;
    try {
      const { solicitud } = await api('solicitudes', { metodo: 'POST', datos: new FormData(formulario) });
      toast('¡Solicitud enviada! Te avisaremos aquí mismo.', 'ok');
      location.hash = '#/solicitud/' + solicitud.id;
    } catch (error) {
      $('#error').innerHTML = `<div class="error">${esc(error.message)}</div>`;
      boton.disabled = false;
      window.scrollTo({ top: 0, behavior: 'smooth' });
    }
  });
}

// ---------- Mis solicitudes y estado de una solicitud ----------
async function paginaMisSolicitudes() {
  if (!requiere('adoptante')) return;
  const { solicitudes } = await api('solicitudes');
  const filas = solicitudes.map((s) => `<a class="sol-fila" href="#/solicitud/${s.id}" style="text-decoration:none">
    <div class="sol-foto">${foto(s.mascota)}</div>
    <div class="sol-info"><b>${esc(s.mascota.nombre)}</b><div class="suave">${esc(T.tipo[s.mascota.tipo])} · enviada el ${fechaCorta(s.creada)}</div></div>
    <span class="chip-compat ${nivelClase(s.compatibilidad.total)}" style="position:static">${s.compatibilidad.total}%</span>
    <span class="estado ${COLOR_ESTADO[s.estado]}">${esc(T.estadoSol[s.estado])}</span></a>`).join('');
  app().innerHTML = `<div class="contenedor seccion"><div class="estrecho"><div class="cabecera-pag"><h1>Mis solicitudes</h1></div>
    ${solicitudes.length ? `<div class="lista-sol">${filas}</div>`
      : '<div class="vacio"><div class="emoji">🐾</div><h3>Aún no has enviado solicitudes</h3><p class="suave">Explora el catálogo y encuentra a tu compañero ideal.</p><a class="btn" href="#/catalogo">Ver catálogo</a></div>'}</div></div>`;
}

async function paginaSolicitud(id) {
  if (!requiere('adoptante')) return;
  const { solicitud: s } = await api('solicitudes/' + id);
  const m = s.mascota;
  const resumen = `<div class="panel"><h2>Tu compatibilidad con ${esc(m.nombre)}</h2><div class="compat-panel">${gauge(s.compatibilidad.total, s.compatibilidad.nivel)}${barras(s.compatibilidad.dimensiones.map((d) => ({ etiqueta: d.etiqueta, puntaje: d.puntaje })))}</div></div>`;
  let cuerpo;

  if (s.estado === 'aceptada') {
    cuerpo = `<div class="banner banner-ok"><span class="emoji">🎉</span><h1>¡Felicidades! ${esc(m.nombre)} es tu nuevo compañero</h1>
      <p>Tu solicitud fue aceptada. Es momento de preparar su llegada a casa.</p>
      <div class="fecha-grande">Papeleo y entrega de la mascota<b>${esc(fechaLarga(s.fecha_papeleo))}</b></div>
      ${s.nota ? `<div class="cita">💬 ${esc(s.nota)}</div>` : ''}
      <p style="margin-top:20px"><button class="btn ghost" id="repetir">🎆 Repetir celebración</button></p></div>
      <div class="panel"><h2>Qué llevar el día de la entrega</h2><ul><li>Identificación oficial y comprobante de domicilio.</li><li>Transportadora o correa y collar con placa.</li><li>Tu compromiso para cuidar a ${esc(m.nombre)} toda su vida 💚</li></ul></div>${resumen}`;
  } else if (s.estado === 'rechazada') {
    cuerpo = `<div class="banner banner-no"><span class="emoji">🥺</span><h1>Esta vez no pudo ser…</h1>
      <p style="font-size:1.2rem"><b>Pero tu familia ideal sigue esperando. ¡No te rindas!</b></p>
      ${s.nota ? `<div class="cita">💬 ${esc(s.nota)}</div>` : ''}</div>
      <div class="panel"><h2>🐾 Busca otras opciones compatibles</h2>
      ${s.recomendaciones.length ? `<p class="suave">Estas mascotas encajan mejor con tu perfil. Cada una merece conocerte:</p>${deslizante(s.recomendaciones)}`
        : '<p>Por ahora no hay otras mascotas disponibles, pero llegan nuevas seguido. ¡Vuelve pronto!</p>'}
      <p style="text-align:center"><a class="btn verde grande" href="#/catalogo">Ver todo el catálogo</a></p></div>`;
  } else {
    cuerpo = `<div class="banner banner-pend"><span class="huellas">🐾</span><h1>Tu solicitud está en revisión</h1>
      <p>El equipo del refugio la está revisando. Esta página se actualiza sola cuando haya respuesta.</p></div>${resumen}`;
  }

  app().innerHTML = `<div class="contenedor seccion"><div class="estrecho"><p><a href="#/mis-solicitudes">← Mis solicitudes</a></p>
    <div class="panel" style="display:flex;gap:16px;align-items:center"><div class="sol-foto">${foto(m)}</div>
    <div style="flex:1"><h2 style="margin:0">${esc(m.nombre)}</h2><span class="suave">Solicitud #${s.id} · enviada el ${fechaCorta(s.creada)}</span></div>
    <span class="estado ${COLOR_ESTADO[s.estado]}">${esc(T.estadoSol[s.estado])}</span></div>${cuerpo}</div></div>`;

  if (s.estado === 'aceptada') { fuegos(); $('#repetir').addEventListener('click', () => fuegos()); }
  if (s.estado === 'rechazada') { tristes(); activarDeslizante(); }
  if (s.estado === 'pendiente') {
    // Sondeo cada 8 segundos: cuando llega la respuesta, la página se vuelve a pintar con la celebración o el ánimo.
    temporizador = setInterval(async () => {
      try { if ((await api('solicitudes/' + id)).solicitud.estado !== 'pendiente') render(); } catch (_) { /* reintenta */ }
    }, 8000);
  }
}

// ---------- Arranque ----------
window.addEventListener('hashchange', render);
cargarSesion().then(render).catch(() => render());
