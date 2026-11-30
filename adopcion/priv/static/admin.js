'use strict';
/* admin.js · páginas del administrador: panel con gráficas, revisión de solicitudes
 * (con la viabilidad, que solo ve el administrador) y gestión del catálogo con subida de fotos. */

// ---------- Panel con estadísticas ----------
async function paginaAdminPanel() {
  if (!requiere('admin')) return;
  const [e, { solicitudes }] = await Promise.all([api('admin/estadisticas'), api('admin/solicitudes')]);
  const t = e.totales;
  const pendientes = solicitudes.filter((s) => s.estado === 'pendiente').slice(0, 5);
  const colores = ['azul', 'verde', 'lila', 'rojo'];

  app().innerHTML = `<div class="contenedor seccion"><div class="cabecera-pag"><h1>Panel de administración</h1><p class="suave">Resumen del refugio y de las solicitudes de adopción.</p></div>
    <div class="stats">
      <div class="stat"><b>${t.disponibles}</b>Mascotas disponibles</div>
      <div class="stat"><b>${t.pendientes}</b>Solicitudes por revisar</div>
      <div class="stat"><b>${t.adoptadas}</b>Adopciones logradas</div>
      <div class="stat"><b>${t.adoptantes}</b>Adoptantes registrados</div></div>
    <div class="graficas">
      <div class="panel"><h2>Solicitudes por estado</h2>${donut(e.solicitudes_por_estado)}</div>
      <div class="panel"><h2>Estado del catálogo</h2>${donut(e.mascotas_por_estado)}</div>
      <div class="panel"><h2>Distribución de la viabilidad</h2>${columnas(e.viabilidad_histograma)}<p class="suave">Número de solicitudes por rango de viabilidad (%).</p></div>
      <div class="panel"><h2>Solicitudes por tipo de animal</h2>${e.solicitudes_por_tipo.length ? columnas(e.solicitudes_por_tipo.map((x, i) => ({ ...x, color: colores[i % 4] }))) : '<p class="suave">Aún no hay solicitudes.</p>'}</div>
      <div class="panel"><h2>Promedios</h2><div class="compat-panel">${gauge(e.promedios.compatibilidad, 'Compatibilidad', 130)}${gauge(e.promedios.viabilidad, 'Viabilidad', 130)}</div></div>
      <div class="panel"><h2>Por revisar</h2>${pendientes.length ? pendientes.map((s) => `<a class="sol-fila" href="#/admin/solicitudes?id=${s.id}" style="text-decoration:none;margin-bottom:8px">
        <div class="sol-foto">${foto(s.mascota)}</div><div class="sol-info"><b>${esc(s.usuario.nombre)}</b><div class="suave">quiere adoptar a ${esc(s.mascota.nombre)}</div></div></a>`).join('')
        : '<p class="suave">🎉 No hay solicitudes pendientes.</p>'}</div>
    </div></div>`;
}

// ---------- Solicitudes: lista + detalle con viabilidad y decisión ----------
async function paginaAdminSolicitudes(consulta) {
  if (!requiere('admin')) return;
  const { solicitudes } = await api('admin/solicitudes');
  let filtro = 'todas';
  let seleccionada = Number(new URLSearchParams(consulta).get('id')) || null;

  const pestanas = { todas: 'Todas', pendiente: 'Pendientes', aceptada: 'Aceptadas', rechazada: 'Rechazadas' };
  app().innerHTML = `<div class="contenedor seccion"><div class="cabecera-pag"><h1>Solicitudes de adopción</h1></div>
    <div class="pestanas" id="pestanas">${Object.entries(pestanas).map(([k, v]) => `<button class="pestana" data-f="${k}">${v}</button>`).join('')}</div>
    <div class="admin-split"><div class="lista-sol" id="lista"></div><div id="detalle"></div></div></div>`;

  function pintar() {
    $$('.pestana').forEach((b) => b.classList.toggle('activa', b.dataset.f === filtro));
    const visibles = solicitudes.filter((s) => filtro === 'todas' || s.estado === filtro);
    $('#lista').innerHTML = visibles.length ? visibles.map((s) => `<div class="sol-fila ${s.id === seleccionada ? 'sel' : ''}" data-s="${s.id}">
      <div class="sol-foto">${foto(s.mascota)}</div>
      <div class="sol-info"><b>${esc(s.usuario.nombre)}</b><div class="suave">→ ${esc(s.mascota.nombre)} · viabilidad ${s.viabilidad.porcentaje}%</div></div>
      <span class="estado ${COLOR_ESTADO[s.estado]}">${esc(T.estadoSol[s.estado])}</span></div>`).join('')
      : '<div class="vacio"><div class="emoji">📭</div><p class="suave">No hay solicitudes en esta categoría.</p></div>';
    const actual = solicitudes.find((s) => s.id === seleccionada);
    $('#detalle').innerHTML = actual ? detalleAdmin(actual) : '<div class="vacio"><div class="emoji">👈</div><p class="suave">Selecciona una solicitud para ver su viabilidad y decidir.</p></div>';
    if (actual) activarDecision(actual);
  }

  $('#pestanas').addEventListener('click', (e) => { const b = e.target.closest('.pestana'); if (b) { filtro = b.dataset.f; pintar(); } });
  $('#lista').addEventListener('click', (e) => { const f = e.target.closest('[data-s]'); if (f) { seleccionada = Number(f.dataset.s); pintar(); } });
  pintar();

  // Vincula el formulario de decisión; al terminar se actualiza la solicitud en pantalla.
  function activarDecision(s) {
    const f = $('#decision');
    if (!f) return;
    const alternar = () => {
      const aceptar = f.elements.decision.value === 'aceptar';
      $('#bloque-fecha').hidden = !aceptar;
      f.elements.fecha_papeleo.required = aceptar;
    };
    $$('input[name=decision]', f).forEach((r) => r.addEventListener('change', alternar));
    alternar();
    f.addEventListener('submit', async (e) => {
      e.preventDefault();
      const boton = $('button[type=submit]', f);
      boton.disabled = true;
      try {
        const { solicitud } = await api(`admin/solicitudes/${s.id}/decision`, { metodo: 'POST', datos: new FormData(f) });
        // Recarga la lista completa: al aceptar, las otras solicitudes de esa mascota se rechazan solas.
        const nuevas = (await api('admin/solicitudes')).solicitudes;
        solicitudes.splice(0, solicitudes.length, ...nuevas);
        toast(solicitud.estado === 'aceptada' ? '✅ Adopción aceptada. La mascota salió del catálogo.' : 'Solicitud rechazada.', 'ok');
        pintar();
      } catch (error) {
        toast(error.message, 'mal');
        boton.disabled = false;
      }
    });
  }
}

function detalleAdmin(s) {
  const v = s.viabilidad, c = s.compatibilidad, p = s.perfil;
  const colorSug = v.sugerencia === 'aprobar' ? 'v-verde' : v.sugerencia === 'rechazar' ? 'v-rojo' : 'v-lila';
  const lista = (items, clase) => (items.length ? `<ul class="lista-razones">${items.map((t) => `<li class="${clase}">${esc(t)}</li>`).join('')}</ul>` : '');
  const filas = [
    ['Nombre', p.nombre], ['Edad', p.edad + ' años'], ['Ocupación', p.ocupacion || '—'], ['Ingresos mensuales', dinero(p.ingresos)],
    ['Vivienda', `${T.vivienda[p.vivienda]} (${T.regimen[p.regimen]}${p.regimen === 'rentada' ? ', permiso: ' + sino(p.permiso) : ''})`],
    ['Ciudad', p.ciudad], ['Otras mascotas', sino(p.otras_mascotas)], ['Niños menores de 6', sino(p.ninos)], ['Alergias', sino(p.alergias)],
    ['Familia de acuerdo', sino(p.familia_acuerdo)], ['Horas sola la mascota', p.horas_solo + ' h'], ['Minutos de paseo/juego', p.minutos_ejercicio + ' min'],
    ['Horario libre', T.horario[p.horario]], ['Actividad', p.actividad + '/5'], ['Ingresos estables', sino(p.ingreso_estable)],
    ['Presupuesto mensual', dinero(p.presupuesto)], ['Para alimentación', dinero(p.presupuesto_alimentacion)], ['Ahorros', dinero(p.ahorros)],
    ['Experiencia', T.experiencia[p.experiencia]], ['Acepta seguimiento', sino(p.acepta_seguimiento)]
  ];

  const decision = s.estado === 'pendiente'
    ? `<form id="decision" class="panel"><h2>Tu decisión</h2>
        <div class="radios" style="margin-bottom:14px">
          <label class="radio"><input type="radio" name="decision" value="aceptar" ${v.sugerencia !== 'rechazar' ? 'checked' : ''}><span>✅ Aceptar</span></label>
          <label class="radio"><input type="radio" name="decision" value="rechazar" ${v.sugerencia === 'rechazar' ? 'checked' : ''}><span>❌ Rechazar</span></label></div>
        <div id="bloque-fecha" class="campo" style="margin-bottom:12px"><span class="t">Fecha y hora del papeleo y la entrega</span><input type="datetime-local" name="fecha_papeleo"></div>
        <div class="campo"><span class="t">Nota para el adoptante (opcional)</span><textarea name="nota" maxlength="500" placeholder="Un mensaje amable, qué llevar, o por qué no se aprobó…"></textarea></div>
        <div class="acciones"><span class="suave">El sistema solo sugiere: tú decides.</span><button class="btn verde" type="submit">Enviar decisión</button></div></form>`
    : `<div class="panel"><h2>Decisión tomada</h2><p><span class="estado ${COLOR_ESTADO[s.estado]}">${esc(T.estadoSol[s.estado])}</span>${s.auto ? ' <span class="etq">automática</span>' : ''}</p>
        ${s.fecha_papeleo ? `<p>📅 Papeleo y entrega: <b>${esc(fechaLarga(s.fecha_papeleo))}</b></p>` : ''}${s.nota ? `<p>💬 ${esc(s.nota)}</p>` : ''}</div>`;

  return `<div class="panel"><h2>${esc(s.usuario.nombre)} → ${esc(s.mascota.nombre)}</h2>
    <p class="suave">${esc(s.usuario.email)} · solicitud #${s.id} · ${fechaCorta(s.creada)}${s.motivo ? `<br>💭 “${esc(s.motivo)}”` : ''}</p>
    <div class="compat-panel">${gauge(v.porcentaje, 'Viabilidad')}${gauge(c.total, 'Compatibilidad', 120)}
      <div><span class="sugerencia ${colorSug}">${esc(T.sugerencia[v.sugerencia])}</span>
      <p class="suave" style="margin:8px 0 0">La viabilidad solo es visible para administradores.</p></div></div>
    <h3 style="margin-top:18px">Viabilidad por área</h3>
    ${barras([{ etiqueta: 'Rutina', puntaje: v.puntajes.rutina }, { etiqueta: 'Economía', puntaje: v.puntajes.economia }, { etiqueta: 'Conocimientos (test)', puntaje: v.puntajes.conocimientos }, { etiqueta: 'Entorno y experiencia', puntaje: v.puntajes.entorno }])}
    ${v.rechazos.length ? '<h3 style="margin-top:18px">Requisitos que no cumple</h3>' + lista(v.rechazos, 'no') : ''}
    ${v.condiciones.length ? '<h3>Condiciones sugeridas</h3>' + lista(v.condiciones, 'cond') : ''}
    ${v.fortalezas.length ? '<h3>Puntos a favor</h3>' + lista(v.fortalezas, 'si') : ''}
    <details><summary>Datos del solicitante</summary><table class="tabla">${filas.map(([k, val]) => `<tr><td>${k}</td><td>${esc(val)}</td></tr>`).join('')}</table></details>
    <details><summary>Test: ${s.test.correctas} de ${s.test.total} correctas (${s.test.porcentaje}%)</summary>
      ${s.test.detalle.map((d) => `<p style="margin:8px 0"><b>${d.acierto ? '✅' : '❌'} ${esc(d.pregunta)}</b><br><span class="suave">Respondió: ${esc(d.respuesta)}${d.acierto ? '' : ` · Correcta: ${esc(d.correcta)}`}</span></p>`).join('')}</details>
    <details><summary>Razonamiento del motor lógico (${v.traza.length} reglas aplicadas)</summary><div class="traza">${esc(v.traza.join('\n'))}</div></details></div>${decision}`;
}

// ---------- Gestión del catálogo (crear, editar, subir foto, eliminar) ----------
async function paginaAdminCatalogo() {
  if (!requiere('admin')) return;
  let { mascotas } = await api('admin/mascotas');

  function pintar() {
    app().innerHTML = `<div class="contenedor seccion"><div class="cabecera-pag" style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:12px">
      <h1>Gestionar catálogo</h1><button class="btn verde grande" id="nueva">➕ Nueva mascota</button></div>
      <div class="rejilla" style="grid-template-columns:repeat(auto-fill,minmax(240px,1fr))">${mascotas.map((m) => `<article class="tarjeta-admin">
        <div class="tarjeta-foto">${foto(m)}<span class="chip-compat ${m.estado === 'disponible' ? 'v-verde' : m.estado === 'adoptada' ? 'v-lila' : 'v-azul'}">${esc(T.estadoMascota[m.estado])}</span></div>
        <div class="tarjeta-cuerpo"><h3>${esc(m.nombre)}</h3><p class="suave">${esc(T.tipo[m.tipo])} · ${esc(m.raza)} · ${esc(m.ubicacion)}</p>
        <div class="acciones" style="margin-top:10px;justify-content:flex-start"><button class="btn mini ghost" data-editar="${m.id}">✏️ Editar</button><button class="btn mini rojo" data-borrar="${m.id}">🗑</button></div></div></article>`).join('')}</div></div>`;
    $('#nueva').onclick = () => abrirFormulario(null);
    $$('[data-editar]').forEach((b) => { b.onclick = () => abrirFormulario(mascotas.find((m) => m.id === Number(b.dataset.editar))); });
    $$('[data-borrar]').forEach((b) => { b.onclick = () => borrar(Number(b.dataset.borrar)); });
  }

  async function recargar() { mascotas = (await api('admin/mascotas')).mascotas; pintar(); }

  async function borrar(id) {
    const m = mascotas.find((x) => x.id === id);
    if (!confirm(`¿Eliminar a ${m.nombre} del catálogo? Esta acción no se puede deshacer.`)) return;
    try { await api(`admin/mascotas/${id}/eliminar`, { metodo: 'POST' }); toast('Mascota eliminada.'); await recargar(); }
    catch (error) { toast(error.message, 'mal'); }
  }

  function abrirFormulario(m) {
    const x = m || { nombre: '', tipo: 'perro', raza: 'Mestizo', tamano: 'mediano', sexo: 'macho', edad_meses: 12, comportamiento: [], energia: 3, ubicacion: '',
      descripcion: '', estado: 'disponible', requiere_patio: false, horas_solo_max: 6, minutos_ejercicio: 40, apto_ninos: true, apto_otras_mascotas: true,
      hipoalergenico: false, gasto_mensual: 1500, costo_alimentacion: 700, alimentacion: '', nivel_cuidados: 2, vacunado: true, esterilizado: false, salud: 'Sano.' };
    const sn = (n, v) => `<select name="${n}"><option value="si" ${v ? 'selected' : ''}>Sí</option><option value="no" ${v ? '' : 'selected'}>No</option></select>`;
    const n = (nombre, valor, min = 0, max = 10000000) => `<input type="number" name="${nombre}" value="${valor}" min="${min}" max="${max}" required>`;
    const fondo = document.createElement('div');
    fondo.className = 'modal-fondo';
    fondo.innerHTML = `<form class="modal" id="form-mascota"><h2>${m ? 'Editar a ' + esc(m.nombre) : 'Nueva mascota'}</h2><div id="error"></div>
      <div style="display:flex;gap:18px;align-items:center;margin-bottom:16px;flex-wrap:wrap">
        <div class="vista-previa" id="previa">${m ? foto(m) : '<div class="foto vacia c0"><span>📷</span></div>'}</div>
        <div class="campo" style="flex:1;min-width:220px"><span class="t">Foto de la mascota</span><input type="file" name="foto" id="archivo" accept="image/jpeg,image/png,image/webp,image/gif"><div class="ayuda">JPG, PNG, WEBP o GIF · máximo 5 MB</div></div></div>
      <div class="rejilla">
        ${campo('Nombre', `<input type="text" name="nombre" value="${esc(x.nombre)}" required maxlength="40">`)}
        ${campo('Tipo de animal', `<select name="tipo">${opciones(T.tipo, x.tipo)}</select>`)}
        ${campo('Raza', `<input type="text" name="raza" value="${esc(x.raza)}" maxlength="60">`)}
        ${campo('Tamaño', `<select name="tamano">${opciones(T.tamano, x.tamano)}</select>`)}
        ${campo('Sexo', `<select name="sexo">${opciones(T.sexo, x.sexo)}</select>`)}
        ${campo('Edad (meses)', n('edad_meses', x.edad_meses, 0, 360))}
        ${campo('Ubicación (ciudad)', `<input type="text" name="ubicacion" value="${esc(x.ubicacion)}" required maxlength="60" placeholder="Ciudad de México">`)}
        ${campo('Estado en el catálogo', `<select name="estado">${opciones(T.estadoMascota, x.estado)}</select>`)}
        ${campo('Comportamiento', `<input type="text" name="comportamiento" value="${esc(x.comportamiento.join(', '))}" placeholder="juguetón, cariñoso, tranquilo">`, 'Separa con comas (máx. 8)')}
        ${campo('Energía (1-5)', n('energia', x.energia, 1, 5))}
        ${campo('Dificultad de cuidados (1-5)', n('nivel_cuidados', x.nivel_cuidados, 1, 5))}
        ${campo('Horas que puede estar sola', n('horas_solo_max', x.horas_solo_max, 0, 24))}
        ${campo('Minutos de ejercicio al día', n('minutos_ejercicio', x.minutos_ejercicio, 0, 600))}
        ${campo('Gasto mensual total (MXN)', n('gasto_mensual', x.gasto_mensual))}
        ${campo('Costo mensual de alimentación (MXN)', n('costo_alimentacion', x.costo_alimentacion))}
        ${campo('Necesita patio', sn('requiere_patio', x.requiere_patio))}
        ${campo('Apta para niños', sn('apto_ninos', x.apto_ninos))}
        ${campo('Convive con otras mascotas', sn('apto_otras_mascotas', x.apto_otras_mascotas))}
        ${campo('Hipoalergénica', sn('hipoalergenico', x.hipoalergenico))}
        ${campo('Vacunada', sn('vacunado', x.vacunado))}
        ${campo('Esterilizada', sn('esterilizado', x.esterilizado))}
      </div>
      <div class="campo" style="margin-top:14px"><span class="t">Alimentación</span><input type="text" name="alimentacion" value="${esc(x.alimentacion)}" maxlength="200"></div>
      <div class="campo" style="margin-top:14px"><span class="t">Salud</span><input type="text" name="salud" value="${esc(x.salud)}" maxlength="200"></div>
      <div class="campo" style="margin-top:14px"><span class="t">Descripción / historia</span><textarea name="descripcion" maxlength="500">${esc(x.descripcion)}</textarea></div>
      <div class="acciones"><button type="button" class="btn ghost" id="cancelar">Cancelar</button><button type="submit" class="btn verde">${m ? 'Guardar cambios' : 'Agregar al catálogo'}</button></div></form>`;
    document.body.appendChild(fondo);

    const cerrar = () => fondo.remove();
    $('#cancelar', fondo).onclick = cerrar;
    fondo.addEventListener('mousedown', (e) => { if (e.target === fondo) cerrar(); });
    // Vista previa de la foto antes de subirla.
    $('#archivo', fondo).addEventListener('change', (e) => {
      const archivo = e.target.files[0];
      if (archivo) $('#previa', fondo).innerHTML = `<img class="foto" alt="Vista previa" src="${URL.createObjectURL(archivo)}">`;
    });
    $('#form-mascota', fondo).addEventListener('submit', async (e) => {
      e.preventDefault();
      const boton = $('button[type=submit]', e.target);
      boton.disabled = true;
      try {
        await api(m ? `admin/mascotas/${m.id}` : 'admin/mascotas', { metodo: 'POST', datos: new FormData(e.target) });
        toast(m ? 'Cambios guardados.' : '¡Mascota agregada al catálogo!', 'ok');
        cerrar();
        await recargar();
      } catch (error) {
        $('#error', fondo).innerHTML = `<div class="error">${esc(error.message)}</div>`;
        boton.disabled = false;
        fondo.scrollTo({ top: 0, behavior: 'smooth' });
      }
    });
  }

  pintar();
}
