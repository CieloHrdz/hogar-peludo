defmodule Adopcion.Servidor do
  @moduledoc """
  Servidor HTTP/1.1 mínimo sobre `:gen_tcp` (sin dependencias).

  Un proceso acepta conexiones y cada petición se atiende en su propia tarea
  supervisada. Se encarga de: leer la petición, interpretar cookies y
  formularios (urlencoded y multipart), identificar al usuario por su sesión,
  llamar al `Router` y escribir la respuesta.
  """
  use Task, restart: :permanent

  alias Adopcion.{Almacen, Multipart, Router, Sesiones}

  # Tamaño máximo del cuerpo (permite fotos de hasta 5 MB con margen).
  @limite_cuerpo 8_000_000

  def start_link(puerto), do: Task.start_link(__MODULE__, :iniciar, [puerto])

  def iniciar(puerto) do
    {:ok, escucha} = :gen_tcp.listen(puerto, [:binary, packet: :raw, active: false, reuseaddr: true, backlog: 128])
    IO.puts("\n🐾 Hogar Peludo en marcha: http://localhost:#{puerto}")
    IO.puts("   Administrador: admin@hogarpeludo.mx / admin123\n")
    aceptar(escucha)
  end

  defp aceptar(escucha) do
    {:ok, socket} = :gen_tcp.accept(escucha)
    {:ok, _pid} = Task.Supervisor.start_child(Adopcion.TareaSup, fn -> atender(socket) end)
    aceptar(escucha)
  end

  defp atender(socket) do
    respuesta =
      try do
        case leer_peticion(socket, <<>>) do
          {:ok, peticion} -> peticion |> construir_conexion() |> Router.manejar()
          {:error, :demasiado_grande} -> Router.error(413, "El archivo es demasiado grande.")
          {:error, _} -> nil
        end
      rescue
        excepcion ->
          IO.puts("Error atendiendo petición: " <> Exception.message(excepcion))
          Router.error(500, "Error interno del servidor.")
      end

    if respuesta, do: :gen_tcp.send(socket, formatear(respuesta))
    :gen_tcp.close(socket)
  end

  # ---------- Lectura de la petición ----------
  defp leer_peticion(socket, acumulado) do
    case :binary.split(acumulado, "\r\n\r\n") do
      [cabecera, resto] ->
        {metodo, destino, cabeceras} = analizar_cabecera(cabecera)
        largo = cabeceras |> Map.get("content-length", "0") |> String.to_integer()

        if largo > @limite_cuerpo do
          {:error, :demasiado_grande}
        else
          with {:ok, cuerpo} <- leer_cuerpo(socket, resto, largo) do
            {:ok, %{metodo: metodo, destino: destino, cabeceras: cabeceras, cuerpo: cuerpo}}
          end
        end

      [_] ->
        with {:ok, datos} <- :gen_tcp.recv(socket, 0, 10_000), do: leer_peticion(socket, acumulado <> datos)
    end
  end

  defp leer_cuerpo(_socket, cuerpo, largo) when byte_size(cuerpo) >= largo, do: {:ok, binary_part(cuerpo, 0, largo)}

  defp leer_cuerpo(socket, cuerpo, largo) do
    with {:ok, datos} <- :gen_tcp.recv(socket, 0, 15_000), do: leer_cuerpo(socket, cuerpo <> datos, largo)
  end

  defp analizar_cabecera(cabecera) do
    [linea | lineas] = String.split(cabecera, "\r\n")
    [metodo, destino | _] = String.split(linea, " ")

    cabeceras =
      for linea <- lineas, [clave, valor] <- [String.split(linea, ":", parts: 2)], into: %{} do
        {String.downcase(clave), String.trim(valor)}
      end

    {metodo, destino, cabeceras}
  end

  # ---------- Conexión: ruta, parámetros, cookies y usuario ----------
  defp construir_conexion(%{metodo: metodo, destino: destino, cabeceras: cabeceras, cuerpo: cuerpo}) do
    uri = URI.parse(destino)
    consulta = URI.decode_query(uri.query || "")
    {campos, archivos} = interpretar_cuerpo(cuerpo, Map.get(cabeceras, "content-type", ""))
    cookies = cabeceras |> Map.get("cookie", "") |> analizar_cookies()
    usuario = cookies["sid"] |> Sesiones.usuario_id() |> then(&(&1 && Almacen.usuario(&1)))

    %{
      metodo: metodo,
      ruta: String.split(uri.path || "/", "/", trim: true),
      params: Map.merge(consulta, campos),
      archivos: archivos,
      cookies: cookies,
      usuario: usuario
    }
  end

  defp interpretar_cuerpo("", _tipo), do: {%{}, %{}}

  defp interpretar_cuerpo(cuerpo, "multipart/form-data" <> _ = tipo) do
    case Regex.run(~r/boundary=([^;\s]+)/, tipo, capture: :all_but_first) do
      [limite] -> Multipart.parsear(cuerpo, String.trim(limite, "\""))
      _ -> {%{}, %{}}
    end
  end

  defp interpretar_cuerpo(cuerpo, _tipo), do: {URI.decode_query(cuerpo), %{}}

  defp analizar_cookies(texto) do
    for par <- String.split(texto, ";", trim: true), [clave, valor] <- [String.split(String.trim(par), "=", parts: 2)], into: %{} do
      {clave, valor}
    end
  end

  # ---------- Escritura de la respuesta ----------
  defp formatear(%{estado: estado, tipo: tipo, cuerpo: cuerpo, cabeceras: extra}) do
    cabeceras =
      [{"content-type", tipo}, {"content-length", byte_size(cuerpo)}, {"connection", "close"}, {"cache-control", "no-store"}] ++ extra

    # Si la ruta definió su propio cache-control, tiene prioridad sobre el valor por defecto.
    cabeceras = cabeceras |> Enum.reverse() |> Enum.uniq_by(fn {k, _} -> if k == "set-cookie", do: make_ref(), else: k end) |> Enum.reverse()

    [
      "HTTP/1.1 #{estado} #{texto_estado(estado)}\r\n",
      Enum.map(cabeceras, fn {clave, valor} -> "#{clave}: #{valor}\r\n" end),
      "\r\n",
      cuerpo
    ]
  end

  defp texto_estado(200), do: "OK"
  defp texto_estado(201), do: "Created"
  defp texto_estado(401), do: "Unauthorized"
  defp texto_estado(403), do: "Forbidden"
  defp texto_estado(404), do: "Not Found"
  defp texto_estado(413), do: "Payload Too Large"
  defp texto_estado(422), do: "Unprocessable Entity"
  defp texto_estado(_), do: "Internal Server Error"
end
