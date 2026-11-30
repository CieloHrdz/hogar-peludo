'use strict';
/* ui.js · utilidades, componentes visuales, gráficas SVG y efectos
 * (fuegos artificiales para una adopción aceptada y caritas tristes para una rechazada).
 * No usa librerías externas: todo funciona sin conexión. */

// ---------- Utilidades básicas ----------
const $ = (selector, raiz = document) => raiz.querySelector(selector);
const $$ = (selector, raiz = document) => [...raiz.querySelectorAll(selector)];

// Escapa texto antes de insertarlo en HTML (evita inyección de código desde datos de usuarios).
const esc = (valor) =>
  String(valor ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const dinero = (n) =>
  new Intl.NumberFormat('es-MX', { style: 'currency', currency: 'MXN', maximumFractionDigits: 0 }).format(n || 0);

const fechaCorta = (iso) =>
  iso ? new Date(iso).toLocaleDateString('es-MX', { day: 'numeric', month: 'short', year: 'numeric' }) : '';

// El valor de <input type="datetime-local"> no lleva zona horaria: se interpreta como hora local.
const fechaLarga = (local) =>
  new Date(local).toLocaleString('es-MX', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric', hour: '2-digit', minute: '2-digit' });

// ---------- Etiquetas legibles ----------
const T = {
  tipo: { perro: 'Perro', gato: 'Gato', conejo: 'Conejo', otro: 'Otro' },
  tamano: { pequeno: 'Pequeño', mediano: 'Mediano', grande: 'Grande' },
  sexo: { macho: 'Macho', hembra: 'Hembra' },
  edad: { cachorro: 'Cachorro (menos de 1 año)', joven: 'Joven (1 a 3 años)', adulto: 'Adulto (3 a 7 años)', senior: 'Senior (7+ años)' },
  edadCorta: { cachorro: 'Cachorro', joven: 'Joven', adulto: 'Adulto', senior: 'Senior' },
  vivienda: { casa_patio: 'Casa con patio', casa_sin_patio: 'Casa sin patio', depto_grande: 'Departamento grande', depto_pequeno: 'Departamento pequeño' },
  horario: { mananas: 'Mañanas', tardes: 'Tardes', noches: 'Noches', fines_de_semana: 'Fines de semana', flexible: 'Flexible' },
  regimen: { propia: 'Propia', rentada: 'Rentada' },
  estadoMascota: { disponible: 'Disponible', en_proceso: 'En proceso', adoptada: 'Adoptada' },
  estadoSol: { pendiente: 'En revisión', aceptada: 'Aceptada', rechazada: 'Rechazada' },
  experiencia: { 0: 'Ninguna', 1: 'Poca (menos de 2 años)', 2: 'Amplia' },
  sugerencia: { aprobar: 'Sugerido: aprobar', aprobar_con_condiciones: 'Sugerido: aprobar con condiciones', rechazar: 'Sugerido: rechazar' }
};
const EMOJI = { perro: '🐶', gato: '🐱', conejo: '🐰', otro: '🐾' };
const COLOR_ESTADO = { pendiente: 'v-lila', aceptada: 'v-verde', rechazada: 'v-rojo' };

const sino = (valor) => (valor ? 'Sí' : 'No');

// Genera <option>s a partir de un mapa clave -> texto.
const opciones = (mapa, seleccionado, primera) =>
  (primera ? `<option value="">${esc(primera)}</option>` : '') +
  Object.entries(mapa).map(([k, v]) => `<option value="${esc(k)}" ${String(seleccionado) === k ? 'selected' : ''}>${esc(v)}</option>`).join('');

// ---------- Llamadas a la API ----------
async function api(ruta, { metodo = 'GET', datos = null } = {}) {
  const respuesta = await fetch('/api/' + ruta, { method: metodo, body: datos, credentials: 'same-origin' });
  let cuerpo = {};
  try { cuerpo = await respuesta.json(); } catch (_) { /* respuesta sin JSON */ }
  if (!respuesta.ok) {
    const error = new Error(cuerpo.error || 'Ocurrió un error inesperado.');
    error.estado = respuesta.status;
    throw error;
  }
  return cuerpo;
}

// ---------- Avisos ----------
function toast(mensaje, tipo = '') {
  const el = document.createElement('div');
  el.className = 'toast ' + tipo;
  el.textContent = mensaje;
  $('#avisos').appendChild(el);
  setTimeout(() => el.remove(), 4200);
}

// ---------- Componentes ----------
const nivelClase = (pct) => (pct >= 85 ? 'v-verde' : pct >= 70 ? 'v-azul' : pct >= 50 ? 'v-lila' : 'v-rojo');

// Foto de la mascota, o un recuadro de color con su emoji si aún no tiene foto.
function foto(m, clase = '') {
  if (m.foto) return `<img class="foto ${clase}" src="${esc(m.foto)}" alt="Foto de ${esc(m.nombre)}" loading="lazy">`;
  return `<div class="foto vacia c${m.id % 5} ${clase}" role="img" aria-label="${esc(m.nombre)} aún no tiene foto"><span>${EMOJI[m.tipo] || '🐾'}</span></div>`;
}

function tarjeta(m) {
  const compat = m.compatibilidad
    ? `<span class="chip-compat ${nivelClase(m.compatibilidad.total)}">${m.compatibilidad.total}% compatible</span>` : '';
  return `<article class="tarjeta" data-mascota="${m.id}" tabindex="0" role="link" aria-label="Ver a ${esc(m.nombre)}">
    <div class="tarjeta-foto">${foto(m)}${compat}</div>
    <div class="tarjeta-cuerpo">
      <h3>${esc(m.nombre)}</h3>
      <p class="suave">${esc(T.tipo[m.tipo] || m.tipo)} · ${esc(m.raza)}</p>
      <p class="suave">📍 ${esc(m.ubicacion)} · ${esc(m.edad_texto)}</p>
      <div class="etiquetas">${m.comportamiento.slice(0, 3).map((t) => `<span class="etq">${esc(t)}</span>`).join('')}</div>
    </div></article>`;
}

// ---------- Gráficas (SVG / HTML, sin librerías) ----------

// Medidor circular con el porcentaje en el centro.
function gauge(pct, etiqueta = '', tam = 150) {
  const r = 52, c = 2 * Math.PI * r;
  const valor = Math.max(0, Math.min(100, pct));
  return `<div class="gauge ${nivelClase(valor)}" style="width:${tam}px;height:${tam}px">
    <svg viewBox="0 0 120 120" aria-hidden="true"><circle class="g-fondo" cx="60" cy="60" r="${r}"/>
    <circle class="g-valor" cx="60" cy="60" r="${r}" style="stroke-dasharray:${c};stroke-dashoffset:${c * (1 - valor / 100)};--c:${c}"/></svg>
    <div class="g-texto"><strong>${Math.round(valor)}%</strong><small>${esc(etiqueta)}</small></div></div>`;
}

// Barras horizontales: [{etiqueta, puntaje}]
function barras(items) {
  return `<div class="barras">${items.map((d) => `<div class="barra">
    <div class="barra-t"><span>${esc(d.etiqueta)}</span><b>${d.puntaje}%</b></div>
    <div class="pista"><div class="relleno ${nivelClase(d.puntaje)}" style="width:${d.puntaje}%"></div></div></div>`).join('')}</div>`;
}

// Gráfica de dona: [{etiqueta, valor, color}] donde color es azul|verde|lila|rojo.
function donut(items) {
  const total = items.reduce((a, i) => a + i.valor, 0), r = 40, c = 2 * Math.PI * r;
  let acumulado = 0;
  const arcos = items.filter((i) => i.valor > 0).map((i) => {
    const largo = (i.valor / total) * c;
    const arco = `<circle class="d-arco" cx="60" cy="60" r="${r}" style="stroke:var(--${i.color});stroke-dasharray:${largo} ${c - largo};stroke-dashoffset:${-acumulado}"/>`;
    acumulado += largo;
    return arco;
  }).join('');
  const leyenda = items.map((i) => `<li><i style="background:var(--${i.color})"></i>${esc(i.etiqueta)}: ${i.valor}</li>`).join('');
  return `<div class="donut"><svg viewBox="0 0 120 120" role="img" aria-label="Gráfica de dona"><circle class="d-fondo" cx="60" cy="60" r="${r}"/>${arcos}</svg><ul class="leyenda">${leyenda}</ul></div>`;
}

// Gráfica de columnas: [{etiqueta, valor, color?}]
function columnas(items) {
  const maximo = Math.max(1, ...items.map((i) => i.valor));
  return `<div class="columnas">${items.map((i) => `<div class="col">
    <div class="col-barra" style="height:${Math.max(4, (i.valor / maximo) * 100)}%;background:var(--${i.color || 'azul'})">${i.valor}</div>
    <span>${esc(i.etiqueta)}</span></div>`).join('')}</div>`;
}

// ---------- Efectos ----------

// Fuegos artificiales en un lienzo a pantalla completa (se retira solo al terminar).
function fuegos(duracion = 7000) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  const lienzo = document.createElement('canvas');
  lienzo.className = 'fuegos';
  document.body.appendChild(lienzo);
  const ctx = lienzo.getContext('2d');
  const ajustar = () => { lienzo.width = innerWidth; lienzo.height = innerHeight; };
  ajustar();
  const colores = ['#2f5bea', '#1fb27a', '#8f6bf0', '#f0506e', '#ffd23f', '#ffffff'];
  let particulas = [], inicio = performance.now(), ultimo = 0;

  function explotar(x, y) {
    const color = colores[Math.floor(Math.random() * colores.length)];
    for (let i = 0; i < 80; i++) {
      const angulo = Math.random() * Math.PI * 2, velocidad = 1 + Math.random() * 5.5;
      particulas.push({ x, y, vx: Math.cos(angulo) * velocidad, vy: Math.sin(angulo) * velocidad, vida: 1, color, tam: 1.5 + Math.random() * 2.5 });
    }
  }

  function cuadro(t) {
    // Desvanece el cuadro anterior para dejar estela.
    ctx.globalCompositeOperation = 'destination-out';
    ctx.fillStyle = 'rgba(0,0,0,0.2)';
    ctx.fillRect(0, 0, lienzo.width, lienzo.height);
    ctx.globalCompositeOperation = 'lighter';
    if (t - inicio < duracion - 1800 && t - ultimo > 380) {
      explotar(innerWidth * (0.12 + Math.random() * 0.76), innerHeight * (0.1 + Math.random() * 0.5));
      ultimo = t;
    }
    particulas = particulas.filter((p) => p.vida > 0);
    for (const p of particulas) {
      p.x += p.vx; p.y += p.vy; p.vy += 0.05; p.vx *= 0.985; p.vida -= 0.012;
      ctx.globalAlpha = Math.max(p.vida, 0);
      ctx.fillStyle = p.color;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.tam, 0, Math.PI * 2); ctx.fill();
    }
    ctx.globalAlpha = 1;
    if (t - inicio < duracion) requestAnimationFrame(cuadro); else lienzo.remove();
  }
  requestAnimationFrame(cuadro);
}

// Lluvia suave de caritas tristes (animación CSS; se retira sola).
function tristes() {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  const capa = document.createElement('div');
  capa.className = 'tristes';
  const caras = ['😢', '🥺', '😿', '🐶💧', '😞'];
  for (let i = 0; i < 22; i++) {
    const cara = document.createElement('span');
    cara.className = 'triste';
    cara.textContent = caras[i % caras.length];
    cara.style.left = Math.random() * 96 + '%';
    cara.style.fontSize = 1.6 + Math.random() * 1.8 + 'rem';
    cara.style.animationDuration = 5 + Math.random() * 4 + 's';
    cara.style.animationDelay = Math.random() * 3 + 's';
    capa.appendChild(cara);
  }
  document.body.appendChild(capa);
  setTimeout(() => capa.remove(), 12000);
}

// ---------- Interacción global: abrir ficha con click o Enter sobre una tarjeta ----------
document.addEventListener('click', (e) => {
  const t = e.target.closest('[data-mascota]');
  if (t && !e.target.closest('a,button')) location.hash = '#/mascota/' + t.dataset.mascota;
});
document.addEventListener('keydown', (e) => {
  const t = e.target.closest?.('[data-mascota]');
  if (t && e.key === 'Enter') location.hash = '#/mascota/' + t.dataset.mascota;
});
