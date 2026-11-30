defmodule Adopcion.Almacen do
  @moduledoc """
  Almacén de datos: un único estado inmutable guardado en un Agent y persistido en disco.

  El estado es un mapa `%{usuarios, mascotas, solicitudes, seq}` (cada colección es
  `%{id => mapa}`). Todas las modificaciones pasan por `transaccion/1`, que recibe
  una función pura `estado -> {resultado, nuevo_estado}`; así la lógica de negocio
  (ver `Adopcion.Ciclo`) queda libre de efectos y el Agent solo serializa los cambios.
  """
  use Agent

  alias Adopcion.{Cuentas, Mascotas}

  def dir_datos, do: System.get_env("ADOPCION_DATA", "data")
  def dir_subidas, do: Path.join(dir_datos(), "uploads")
  defp ruta_db, do: Path.join(dir_datos(), "db.etf")

  def start_link(_opciones) do
    File.mkdir_p!(dir_subidas())
    Agent.start_link(&cargar/0, name: __MODULE__)
  end

  # --- Lecturas ---
  def leer(fun), do: Agent.get(__MODULE__, fun)

  def mascotas, do: leer(&(&1.mascotas |> Map.values() |> Enum.sort_by(fn m -> m.id end)))
  def disponibles, do: Enum.filter(mascotas(), &(&1.estado == :disponible))
  def mascota(id), do: leer(&Map.get(&1.mascotas, id))
  def usuario(id), do: leer(&Map.get(&1.usuarios, id))
  def solicitudes, do: leer(&(&1.solicitudes |> Map.values() |> Enum.sort_by(fn s -> -s.id end)))
  def solicitud(id), do: leer(&Map.get(&1.solicitudes, id))

  # --- Escrituras ---
  @doc "Aplica `fun.(estado) :: {resultado, nuevo_estado}` y persiste si hubo cambios."
  def transaccion(fun) do
    Agent.get_and_update(__MODULE__, fn estado ->
      {resultado, nuevo} = fun.(estado)
      if nuevo != estado, do: guardar(nuevo)
      {resultado, nuevo}
    end)
  end

  @doc "Reserva el siguiente id de una colección. Función pura sobre el estado."
  def siguiente_id(estado, coleccion) do
    id = estado.seq[coleccion] + 1
    {id, put_in(estado, [:seq, coleccion], id)}
  end

  # --- Persistencia ---
  defp cargar do
    case File.read(ruta_db()) do
      {:ok, binario} -> :erlang.binary_to_term(binario)
      {:error, _} -> semilla() |> tap(&guardar/1)
    end
  end

  # Escribe en un archivo temporal y lo renombra, para no dejar la base a medias.
  defp guardar(estado) do
    temporal = ruta_db() <> ".tmp"
    File.write!(temporal, :erlang.term_to_binary(estado))
    File.rename!(temporal, ruta_db())
  end

  # Datos iniciales: el catálogo de ejemplo y una cuenta de administrador.
  defp semilla do
    admin = Cuentas.nuevo_admin("admin@hogarpeludo.mx", "admin123")
    mascotas = Mascotas.semilla()

    %{
      usuarios: %{admin.id => admin},
      mascotas: Map.new(mascotas, &{&1.id, &1}),
      solicitudes: %{},
      seq: %{usuarios: admin.id, mascotas: length(mascotas), solicitudes: 0}
    }
  end
end
