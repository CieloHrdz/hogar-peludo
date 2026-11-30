defmodule Adopcion.Ciclo do
  @moduledoc """
  Ciclo de adopción: reglas de negocio puras sobre el estado del almacén.

      solicitud pendiente --aceptar--> aceptada (fecha de papeleo y entrega) + mascota adoptada
                          --rechazar-> rechazada (con nota opcional)

  Cada función recibe el estado y devuelve `{resultado, nuevo_estado}`, listo
  para usarse con `Adopcion.Almacen.transaccion/1`.
  """

  alias Adopcion.Almacen

  @doc "Registra una solicitud nueva si la mascota está disponible y no hay otra pendiente del mismo usuario."
  def crear_solicitud(estado, %{usuario_id: uid, mascota_id: mid} = datos) do
    mascota = estado.mascotas[mid]

    duplicada? =
      Enum.any?(Map.values(estado.solicitudes), &(&1.usuario_id == uid and &1.mascota_id == mid and &1.estado == :pendiente))

    cond do
      is_nil(mascota) -> {{:error, "La mascota no existe."}, estado}
      mascota.estado != :disponible -> {{:error, "Esta mascota ya no está disponible."}, estado}
      duplicada? -> {{:error, "Ya tienes una solicitud pendiente para esta mascota."}, estado}
      true ->
        {id, estado} = Almacen.siguiente_id(estado, :solicitudes)
        base = %{id: id, estado: :pendiente, nota: nil, fecha_papeleo: nil, auto: false, creada: ahora(), decidida: nil}
        solicitud = Map.merge(datos, base)
        {{:ok, solicitud}, put_in(estado, [:solicitudes, id], solicitud)}
    end
  end

  @doc """
  Decisión del administrador.

  Al aceptar: fija fecha de papeleo/entrega, marca la mascota como adoptada
  (sale del catálogo) y rechaza automáticamente las otras solicitudes pendientes
  de esa mascota, para que sus solicitantes busquen otras opciones compatibles.
  """
  def decidir(estado, id, decision, nota, fecha) do
    solicitud = estado.solicitudes[id]
    mascota = solicitud && estado.mascotas[solicitud.mascota_id]

    cond do
      is_nil(solicitud) -> {{:error, "La solicitud no existe."}, estado}
      solicitud.estado != :pendiente -> {{:error, "Esta solicitud ya fue resuelta."}, estado}
      decision == :rechazar -> rechazar(estado, solicitud, nota)
      is_nil(mascota) or mascota.estado == :adoptada -> {{:error, "La mascota ya no está disponible."}, estado}
      not fecha_valida?(fecha) -> {{:error, "Indica una fecha y hora válidas para el papeleo y la entrega."}, estado}
      true -> aceptar(estado, solicitud, mascota, nota, fecha)
    end
  end

  defp rechazar(estado, solicitud, nota) do
    resuelta = %{solicitud | estado: :rechazada, nota: limpiar(nota), decidida: ahora()}
    {{:ok, resuelta}, put_in(estado, [:solicitudes, solicitud.id], resuelta)}
  end

  defp aceptar(estado, solicitud, mascota, nota, fecha) do
    momento = ahora()
    aceptada = %{solicitud | estado: :aceptada, nota: limpiar(nota), fecha_papeleo: fecha, decidida: momento}

    solicitudes =
      estado.solicitudes
      |> Map.put(solicitud.id, aceptada)
      |> Map.new(fn {id, s} -> {id, rechazar_competencia(s, aceptada, momento)} end)

    mascotas = Map.put(estado.mascotas, mascota.id, %{mascota | estado: :adoptada})
    {{:ok, aceptada}, %{estado | solicitudes: solicitudes, mascotas: mascotas}}
  end

  # Otras solicitudes pendientes por la misma mascota quedan rechazadas automáticamente.
  defp rechazar_competencia(%{id: id} = s, %{id: id}, _momento), do: s
  defp rechazar_competencia(%{mascota_id: m, estado: :pendiente} = s, %{mascota_id: m}, momento) do
    %{s | estado: :rechazada, auto: true, decidida: momento,
          nota: "Otra solicitud fue aceptada para esta mascota. ¡Pero hay más compañeros esperando tu cariño!"}
  end
  defp rechazar_competencia(s, _aceptada, _momento), do: s

  defp fecha_valida?(fecha) when is_binary(fecha) do
    fecha = if String.length(fecha) == 16, do: fecha <> ":00", else: fecha
    match?({:ok, _}, NaiveDateTime.from_iso8601(fecha))
  end

  defp fecha_valida?(_fecha), do: false

  defp limpiar(nil), do: nil
  defp limpiar(texto), do: texto |> String.trim() |> String.slice(0, 500) |> then(&if(&1 == "", do: nil, else: &1))

  defp ahora, do: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
end
