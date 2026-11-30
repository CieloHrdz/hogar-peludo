# 🐾 Hogar Peludo — Plataforma de adopción de mascotas

Sistema web de adopción que evalúa la **compatibilidad** (la ve quien adopta) y la **viabilidad**
(solo la ven los administradores) de cada solicitud. Backend en **Elixir** (programación lógica y
funcional, sin dependencias externas) y frontend en **JavaScript** puro.

## Cómo ejecutarlo (VS Code)

1. Instala Elixir (incluye Erlang): Ubuntu `sudo apt install elixir` · macOS `brew install elixir` ·
   Windows: instalador de https://elixir-lang.org/install.html  (probado con Elixir 1.14).
2. En VS Code: *Archivo → Abrir carpeta…* y elige esta carpeta. Extensión recomendada: **ElixirLS**.
3. Terminal integrada (Ctrl + `): `mix run --no-halt`
4. Abre http://localhost:4000

No hay que instalar paquetes (`mix deps.get` no es necesario) ni base de datos.
Otro puerto: `PORT=4100 mix run --no-halt`.

**Administrador inicial:** `admin@hogarpeludo.mx` / `admin123` (cámbialo en `lib/adopcion/almacen.ex`, función `semilla/0`,
antes del primer arranque; o borra la carpeta `data/` para reiniciar todo).
Los adoptantes se registran desde la página.

Pruebas automáticas: `mix test` (19 pruebas).

## Flujo del ciclo

Registro → Catálogo (filtros: tipo, tamaño, sexo, edad, ubicación) → ficha con % de compatibilidad →
datos para la adopción + test → envío de la solicitud → el administrador revisa la viabilidad y
**acepta o rechaza** → el adoptante ve el estado:

* **Aceptada:** fuegos artificiales 🎆, fecha de papeleo y entrega, la mascota sale del catálogo.
* **Rechazada:** caritas tristes 🥺, mensaje de ánimo y un carrusel de **otras mascotas compatibles**.
* Si se acepta una solicitud, las demás pendientes de esa misma mascota se rechazan automáticamente (con alternativas) y el ciclo se repite.

## Programación lógica y funcional (dónde está cada cosa)

| Archivo | Paradigma | Qué hace |
|---|---|---|
| `hechos.ex` | Funcional | Convierte datos numéricos en hechos cualitativos (`:presupuesto_justo`, …) con coincidencia de patrones |
| `reglas.ex` | **Lógico** | Base de reglas "si A y B entonces C" en 2 estratos (derivaciones y conclusiones) |
| `motor.ex` | **Lógico** | Motor de inferencia por encadenamiento hacia adelante, punto fijo, negación por fallo estratificada y traza explicable |
| `viabilidad.ex` | Ambos | Reglas + puntajes + veredicto sugerido (**solo administrador**) |
| `compatibilidad.ex` | Funcional | 8 dimensiones puras ponderadas: vivienda, tamaño, tiempo libre, ingresos, alimentación, otras mascotas, ubicación, comportamiento (**visible al adoptante**) |
| `ciclo.ex` | Funcional | Reglas de negocio puras `estado -> {resultado, nuevo_estado}` |
| `almacen.ex` | Estado | Único proceso con estado (Agent) y persistencia en `data/db.etf` |

## Visibilidad por rol (se aplica en el servidor)

* La **viabilidad**, su explicación, el test detallado y la decisión final solo existen en `/api/admin/*` (exige rol administrador).
* Las respuestas al adoptante se construyen con `Vista.para_adoptante/3`, que **no contiene** la viabilidad.

## Estructura

```
lib/adopcion/   backend (JSON API, motor lógico, servidor HTTP sobre :gen_tcp)
priv/static/    frontend: index.html, styles.css, ui.js (gráficas y efectos), app.js, admin.js
data/           se crea sola: db.etf (datos) y uploads/ (fotos subidas)
test/           pruebas ExUnit
```

## Personalizar

* Catálogo inicial: `lib/adopcion/mascotas.ex` · Preguntas del test: `lib/adopcion/examen.ex`
* Pesos de compatibilidad: `@pesos` en `compatibilidad.ex` · Pesos y umbrales de viabilidad: `viabilidad.ex`
* Reglas: agrega una línea en `reglas.ex` y su texto en `mensajes.ex`
* Colores: variables al inicio de `priv/static/styles.css`
* Las mascotas y fotos se gestionan desde el panel de administrador (**Gestionar catálogo**).

> Proyecto académico: las contraseñas usan sal + SHA-256 iterado y las sesiones viven en memoria.
> Para producción real se recomienda HTTPS, un proxy inverso y una base de datos.
