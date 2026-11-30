defmodule Adopcion.Router do
  @moduledoc """
  Rutas de la API JSON y de los archivos estáticos.

  `manejar/1` recibe una conexión (mapa) y devuelve una respuesta (mapa). Los
  permisos se aplican aquí, en el servidor: las rutas `/api/admin/*` exigen rol
  administrador y las respuestas al adoptante usan `Vista.para_adoptante/3`,
  que no contiene la viabilidad.
  """

  alias Adopcion.{Almacen, Campos, Ciclo, Compatibilidad, Cuentas, Estadisticas, Examen, Json, Mascotas, Perfil, Sesiones, Viabilidad, Vista}

  @tipos_foto %{"image/jpeg" => ".jpg", "image/png" => ".png", "image/webp" => ".webp", "image/gif" => ".gif"}
  @limite_foto 5_000_000
  @tipos_estaticos %{
    ".html" => "text/html; charset=utf-8", ".css" => "text/css; charset=utf-8",
    ".js" => "application/javascript; charset=utf-8", ".svg" => "image/svg+xml",
    ".jpg" => "image/jpeg", ".png" => "image/png", ".webp" => "image/webp", ".gif" => "image/gif",
    ".ico" => "image/x-icon"
  }

  def manejar(%{metodo: metodo, ruta: ruta} = conn), do: ruta(metodo, ruta, conn)

  # ---------- Respuestas ----------
  def json(datos, estado \\ 200, cabeceras \\ []) do
    %{estado: estado, tipo: "application/json; charset=utf-8", cuerpo: Json.codificar(datos), cabeceras: cabeceras}
  end

  def error(estado, mensaje), do: json(%{error: mensaje}, estado)

  # ---------- Sesión y cuentas ----------
  defp ruta("GET", ["api", "sesion"], conn), do: json(%{usuario: Vista.sesion(conn.usuario)})

  defp ruta("POST", ["api", "registro"], conn) do
    case Cuentas.registrar(conn.params) do
      {:ok, usuario} -> iniciar_sesion(usuario)
      {:error, mensaje} -> error(422, mensaje)
    end
  end

  defp ruta("POST", ["api", "login"], conn) do
    case Cuentas.entrar(conn.params["email"], conn.params["password"]) do
      {:ok, usuario} -> iniciar_sesion(usuario)
      {:error, mensaje} -> error(401, mensaje)
    end
  end

  defp ruta("POST", ["api", "logout"], conn) do
    Sesiones.cerrar(conn.cookies["sid"])
    json(%{ok: true}, 200, [{"set-cookie", "sid=; Path=/; HttpOnly; Max-Age=0"}])
  end

  # ---------- Catálogo (público; con compatibilidad si hay un adoptante en sesión) ----------
  defp ruta("GET", ["api", "filtros"], _conn) do
    json(%{
      tipos: Mascotas.tipos(), tamanos: Mascotas.tamanos(), sexos: Mascotas.sexos(),
      edades: [:cachorro, :joven, :adulto, :senior], ubicaciones: Mascotas.ubicaciones(Almacen.disponibles())
    })
  end

  defp ruta("GET", ["api", "mascotas"], conn) do
    lista =
      Almacen.disponibles()
      |> Mascotas.filtrar(conn.params)
      |> Enum.map(&{&1, compatibilidad(conn.usuario, &1)})
      |> ordenar_por_compatibilidad()
      |> Enum.map(fn {m, c} -> Vista.mascota(m, c) end)

    json(%{mascotas: lista})
  end

  defp ruta("GET", ["api", "mascotas", id], conn) do
    with_mascota(id, fn m ->
      if m.estado == :disponible or admin?(conn.usuario) do
        json(%{mascota: Vista.mascota(m, compatibilidad(conn.usuario, m))})
      else
        error(404, "Esta mascota ya no está disponible.")
      end
    end)
  end

  defp ruta("GET", ["api", "mascotas", id, "test"], _conn) do
    with_mascota(id, fn m -> json(%{preguntas: Examen.publicas(m.tipo)}) end)
  end

  # ---------- Solicitudes del adoptante ----------
  defp ruta("POST", ["api", "solicitudes"], conn) do
    adoptante(conn, fn usuario ->
      with_mascota(conn.params["mascota_id"] || "", fn m -> crear_solicitud(usuario, m, conn.params) end)
    end)
  end

  defp ruta("GET", ["api", "solicitudes"], conn) do
    adoptante(conn, fn usuario ->
      lista =
        for s <- Almacen.solicitudes(), s.usuario_id == usuario.id, do: Vista.para_adoptante(s, Almacen.mascota(s.mascota_id))

      json(%{solicitudes: lista})
    end)
  end

  defp ruta("GET", ["api", "solicitudes", id], conn) do
    adoptante(conn, fn usuario ->
      case entero(id) && Almacen.solicitud(entero(id)) do
        %{usuario_id: uid} = s when uid == usuario.id ->
          json(%{solicitud: Vista.para_adoptante(s, Almacen.mascota(s.mascota_id), alternativas(s))})

        _ ->
          error(404, "Solicitud no encontrada.")
      end
    end)
  end

  # ---------- Administración ----------
  defp ruta("GET", ["api", "admin", "solicitudes"], conn) do
    admin(conn, fn _ ->
      lista = for s <- Almacen.solicitudes(), do: Vista.para_admin(s, Almacen.mascota(s.mascota_id), Almacen.usuario(s.usuario_id))
      json(%{solicitudes: lista})
    end)
  end

  defp ruta("POST", ["api", "admin", "solicitudes", id, "decision"], conn) do
    admin(conn, fn _ ->
      decision = Campos.convertir(conn.params["decision"] || "", {:op, [:aceptar, :rechazar]})
      id = entero(id)

      if decision && id do
        case Almacen.transaccion(&Ciclo.decidir(&1, id, decision, conn.params["nota"], conn.params["fecha_papeleo"])) do
          {:ok, s} -> json(%{solicitud: Vista.para_admin(s, Almacen.mascota(s.mascota_id), Almacen.usuario(s.usuario_id))})
          {:error, mensaje} -> error(422, mensaje)
        end
      else
        error(422, "Decisión no válida.")
      end
    end)
  end

  defp ruta("GET", ["api", "admin", "mascotas"], conn) do
    admin(conn, fn _ -> json(%{mascotas: Enum.map(Almacen.mascotas(), &Vista.mascota/1)}) end)
  end

  defp ruta("POST", ["api", "admin", "mascotas"], conn), do: admin(conn, fn _ -> guardar_mascota(nil, conn) end)

  defp ruta("POST", ["api", "admin", "mascotas", id], conn) do
    admin(conn, fn _ -> with_mascota(id, fn m -> guardar_mascota(m, conn) end) end)
  end

  defp ruta("POST", ["api", "admin", "mascotas", id, "eliminar"], conn) do
    admin(conn, fn _ ->
      with_mascota(id, fn m ->
        tiene_solicitudes? = Enum.any?(Almacen.solicitudes(), &(&1.mascota_id == m.id))

        if tiene_solicitudes? do
          error(422, "Tiene solicitudes registradas; cambia su estado en lugar de eliminarla.")
        else
          Almacen.transaccion(fn estado -> {:ok, %{estado | mascotas: Map.delete(estado.mascotas, m.id)}} end)
          borrar_foto(m.foto)
          json(%{ok: true})
        end
      end)
    end)
  end

  defp ruta("GET", ["api", "admin", "estadisticas"], conn) do
    admin(conn, fn _ -> json(Almacen.leer(&Estadisticas.calcular/1)) end)
  end

  # ---------- Archivos subidos y estáticos ----------
  defp ruta("GET", ["uploads", archivo], _conn) do
    if Regex.match?(~r/^[a-f0-9]{16,}\.(jpg|png|webp|gif)$/, archivo) do
      archivo_respuesta(Path.join(Almacen.dir_subidas(), archivo), "public, max-age=86400")
    else
      error(404, "No encontrado.")
    end
  end

  defp ruta("GET", [], conn), do: ruta("GET", ["index.html"], conn)

  defp ruta("GET", [nombre], _conn) do
    if Regex.match?(~r/^[A-Za-z0-9_-]+\.[a-z]+$/, nombre) do
      archivo_respuesta(Path.join(Application.app_dir(:adopcion, "priv/static"), nombre), "no-cache")
    else
      error(404, "No encontrado.")
    end
  end

  defp ruta(_metodo, _ruta, _conn), do: error(404, "No encontrado.")

  defp iniciar_sesion(usuario) do
    token = Sesiones.crear(usuario.id)
    json(%{usuario: Vista.sesion(usuario)}, 200, [{"set-cookie", "sid=#{token}; Path=/; HttpOnly; SameSite=Lax; Max-Age=604800"}])
  end

  # ---------- Auxiliares de permisos ----------
  defp admin?(%{rol: :admin}), do: true
  defp admin?(_usuario), do: false

  defp admin(%{usuario: %{rol: :admin} = usuario}, fun), do: fun.(usuario)
  defp admin(%{usuario: nil}, _fun), do: error(401, "Inicia sesión.")
  defp admin(_conn, _fun), do: error(403, "Solo para administradores.")

  defp adoptante(%{usuario: %{rol: :adoptante} = usuario}, fun), do: fun.(usuario)
  defp adoptante(%{usuario: nil}, _fun), do: error(401, "Inicia sesión para continuar.")
  defp adoptante(_conn, _fun), do: error(403, "Esta acción es para adoptantes.")

  defp with_mascota(id, fun) do
    case entero(id) && Almacen.mascota(entero(id)) do
      %{} = mascota -> fun.(mascota)
      _ -> error(404, "Mascota no encontrada.")
    end
  end

  defp entero(texto) do
    case Integer.parse(to_string(texto)) do
      {n, ""} -> n
      _ -> nil
    end
  end

  # ---------- Compatibilidad ----------
  defp compatibilidad(%{rol: :adoptante} = usuario, mascota), do: Compatibilidad.calcular(Perfil.de_usuario(usuario), mascota)
  defp compatibilidad(_usuario, _mascota), do: nil

  # Con un adoptante en sesión, el catálogo se ordena de más a menos compatible.
  defp ordenar_por_compatibilidad([{_, nil} | _] = lista), do: lista
  defp ordenar_por_compatibilidad(lista), do: Enum.sort_by(lista, fn {_m, c} -> -c.total end)

  # Mascotas alternativas para una solicitud rechazada.
  defp alternativas(%{estado: :rechazada} = s), do: Compatibilidad.recomendar(s.perfil, Almacen.disponibles(), [s.mascota_id], 6)
  defp alternativas(_solicitud), do: []

  # ---------- Crear solicitud ----------
  defp crear_solicitud(usuario, mascota, params) do
    respuestas = Examen.respuestas_desde_params(params)

    if Examen.completo?(respuestas, mascota.tipo) do
      perfil = usuario |> Perfil.de_usuario() |> Perfil.con_extras(params)
      test = Examen.calificar(respuestas, mascota.tipo)

      datos = %{
        usuario_id: usuario.id, mascota_id: mascota.id, perfil: perfil,
        motivo: params |> Map.get("motivo", "") |> Campos.convertir(:texto),
        test: test, compat: Compatibilidad.calcular(perfil, mascota),
        viabilidad: Viabilidad.evaluar(perfil, mascota, test)
      }

      case Almacen.transaccion(&Ciclo.crear_solicitud(&1, datos)) do
        {:ok, solicitud} -> json(%{solicitud: %{id: solicitud.id}}, 201)
        {:error, mensaje} -> error(422, mensaje)
      end
    else
      error(422, "Responde todas las preguntas del test.")
    end
  end

  # ---------- Crear / editar mascota (con foto opcional) ----------
  defp guardar_mascota(existente, conn) do
    datos = Campos.leer(conn.params, Mascotas.especificacion_formulario())

    with {:ok, foto} <- guardar_foto(conn.archivos["foto"]) do
      base = existente || Mascotas.plantilla()
      mascota = Map.merge(base, datos)

      if mascota.nombre == "" or mascota.ubicacion == "" do
        if foto, do: borrar_foto(foto)
        error(422, "El nombre y la ubicación son obligatorios.")
      else
        mascota = if foto, do: %{mascota | foto: foto}, else: mascota
        if foto && existente, do: borrar_foto(existente.foto)

        guardada =
          Almacen.transaccion(fn estado ->
            {id, estado} = if existente, do: {existente.id, estado}, else: Almacen.siguiente_id(estado, :mascotas)
            mascota = Map.put(mascota, :id, id)
            {mascota, put_in(estado, [:mascotas, id], mascota)}
          end)

        json(%{mascota: Vista.mascota(guardada)}, if(existente, do: 200, else: 201))
      end
    else
      {:error, mensaje} -> error(422, mensaje)
    end
  end

  # Valida y guarda la foto en disco con un nombre aleatorio. `{:ok, nil}` si no se envió foto.
  defp guardar_foto(nil), do: {:ok, nil}

  defp guardar_foto(%{tipo: tipo, datos: datos}) do
    cond do
      not Map.has_key?(@tipos_foto, tipo) -> {:error, "La foto debe ser JPG, PNG, WEBP o GIF."}
      byte_size(datos) > @limite_foto -> {:error, "La foto no puede pesar más de 5 MB."}
      true ->
        archivo = (:crypto.strong_rand_bytes(10) |> Base.encode16(case: :lower)) <> @tipos_foto[tipo]
        File.write!(Path.join(Almacen.dir_subidas(), archivo), datos)
        {:ok, archivo}
    end
  end

  defp borrar_foto(nil), do: :ok
  defp borrar_foto(archivo), do: File.rm(Path.join(Almacen.dir_subidas(), Path.basename(archivo)))

  # ---------- Archivos ----------
  defp archivo_respuesta(ruta, cache) do
    case File.read(ruta) do
      {:ok, contenido} ->
        tipo = Map.get(@tipos_estaticos, Path.extname(ruta), "application/octet-stream")
        %{estado: 200, tipo: tipo, cuerpo: contenido, cabeceras: [{"cache-control", cache}]}

      {:error, _} ->
        error(404, "No encontrado.")
    end
  end
end
