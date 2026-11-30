defmodule Adopcion.Estadisticas do
  @moduledoc "Datos agregados para las gráficas del panel de administración (funciones puras)."

  @doc "Calcula las estadísticas a partir del estado completo del almacén."
  def calcular(estado) do
    mascotas = Map.values(estado.mascotas)
    solicitudes = Map.values(estado.solicitudes)
    adoptantes = Enum.count(Map.values(estado.usuarios), &(&1.rol == :adoptante))

    %{
      totales: %{
        mascotas: length(mascotas),
        disponibles: Enum.count(mascotas, &(&1.estado == :disponible)),
        adoptadas: Enum.count(mascotas, &(&1.estado == :adoptada)),
        solicitudes: length(solicitudes),
        pendientes: Enum.count(solicitudes, &(&1.estado == :pendiente)),
        adoptantes: adoptantes
      },
      solicitudes_por_estado: [
        %{etiqueta: "Pendientes", valor: contar(solicitudes, :estado, :pendiente), color: "lila"},
        %{etiqueta: "Aceptadas", valor: contar(solicitudes, :estado, :aceptada), color: "verde"},
        %{etiqueta: "Rechazadas", valor: contar(solicitudes, :estado, :rechazada), color: "rojo"}
      ],
      mascotas_por_estado: [
        %{etiqueta: "Disponibles", valor: contar(mascotas, :estado, :disponible), color: "azul"},
        %{etiqueta: "En proceso", valor: contar(mascotas, :estado, :en_proceso), color: "lila"},
        %{etiqueta: "Adoptadas", valor: contar(mascotas, :estado, :adoptada), color: "verde"}
      ],
      solicitudes_por_tipo: por_tipo(solicitudes, estado.mascotas),
      viabilidad_histograma: histograma(solicitudes),
      promedios: %{
        compatibilidad: promedio(solicitudes, & &1.compat.total),
        viabilidad: promedio(solicitudes, & &1.viabilidad.porcentaje)
      }
    }
  end

  defp contar(lista, campo, valor), do: Enum.count(lista, &(Map.get(&1, campo) == valor))

  defp promedio([], _fun), do: 0
  defp promedio(lista, fun), do: lista |> Enum.map(fun) |> Enum.sum() |> Kernel./(length(lista)) |> round()

  # Solicitudes agrupadas por el tipo de animal solicitado.
  defp por_tipo(solicitudes, mascotas) do
    solicitudes
    |> Enum.frequencies_by(&(mascotas[&1.mascota_id] && mascotas[&1.mascota_id].tipo))
    |> Enum.reject(fn {tipo, _} -> is_nil(tipo) end)
    |> Enum.map(fn {tipo, n} -> %{etiqueta: tipo |> to_string() |> String.capitalize(), valor: n} end)
    |> Enum.sort_by(& &1.etiqueta)
  end

  # Distribución de la viabilidad en cuatro rangos.
  defp histograma(solicitudes) do
    rangos = [{"0-39", 0, 39, "rojo"}, {"40-59", 40, 59, "lila"}, {"60-74", 60, 74, "azul"}, {"75-100", 75, 100, "verde"}]

    for {etiqueta, minimo, maximo, color} <- rangos do
      n = Enum.count(solicitudes, &(&1.viabilidad.porcentaje in minimo..maximo))
      %{etiqueta: etiqueta, valor: n, color: color}
    end
  end
end
