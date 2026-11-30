defmodule Adopcion.Compatibilidad do
  @moduledoc """
  Porcentaje de compatibilidad entre un adoptante y una mascota.

  Es **visible para quien adopta**. Se calcula con funciones puras: cada
  dimensión recibe (perfil, mascota) y devuelve un puntaje de 0 a 100; el total
  es el promedio ponderado. Dimensiones: vivienda, tamaño, tiempo libre,
  ingresos, alimentación, otras mascotas, ubicación y comportamiento.
  """

  alias Adopcion.Hechos

  @pesos [
    vivienda: 0.15, tamano: 0.10, tiempo_libre: 0.20, ingresos: 0.15,
    alimentacion: 0.10, mascotas: 0.10, ubicacion: 0.05, comportamiento: 0.15
  ]

  @etiquetas %{
    vivienda: "Vivienda", tamano: "Tamaño y espacio", tiempo_libre: "Tiempo libre", ingresos: "Ingresos",
    alimentacion: "Alimentación", mascotas: "Otras mascotas y hogar", ubicacion: "Ubicación",
    comportamiento: "Comportamiento"
  }

  @doc "Calcula la compatibilidad. Devuelve el total, su nivel y el desglose por dimensión."
  def calcular(perfil, mascota) do
    dimensiones =
      for {clave, peso} <- @pesos do
        %{clave: clave, etiqueta: @etiquetas[clave], peso: round(peso * 100), puntaje: round(puntaje(clave, perfil, mascota))}
      end

    total = dimensiones |> Enum.map(&(&1.puntaje * &1.peso / 100)) |> Enum.sum() |> round()
    %{total: total, nivel: nivel(total), dimensiones: dimensiones}
  end

  @doc "Las `n` mascotas más compatibles (excluyendo ids dados), de mayor a menor compatibilidad."
  def recomendar(perfil, mascotas, excluir_ids, n) do
    mascotas
    |> Enum.reject(&(&1.id in excluir_ids))
    |> Enum.map(&{&1, calcular(perfil, &1)})
    |> Enum.sort_by(fn {_m, c} -> -c.total end)
    |> Enum.take(n)
  end

  def nivel(total) when total >= 85, do: "Excelente"
  def nivel(total) when total >= 70, do: "Muy buena"
  def nivel(total) when total >= 50, do: "Aceptable"
  def nivel(_total), do: "Baja"

  # --- Dimensiones (funciones puras, una cláusula por dimensión) ---

  # Tipo de vivienda frente a si la mascota necesita patio; sin permiso del arrendador casi no hay compatibilidad.
  defp puntaje(:vivienda, p, m) do
    base = vivienda(p.vivienda, m.requiere_patio)
    if p.regimen == :rentada and not p.permiso, do: min(base, 20), else: base
  end

  # Holgura entre el espacio de la vivienda y el tamaño de la mascota.
  defp puntaje(:tamano, p, m) do
    case Hechos.holgura(p, m) do
      h when h >= 1 -> 100
      0 -> 75
      -1 -> 35
      _ -> 0
    end
  end

  # Horas que quedaría sola y tiempo diario de paseo/juego frente a lo que necesita.
  defp puntaje(:tiempo_libre, p, m) do
    solo = clamp(100 - 30 * max(p.horas_solo - m.horas_solo_max, 0))
    libre = clamp(p.minutos_ejercicio / max(m.minutos_ejercicio, 1) * 100)
    0.5 * solo + 0.5 * libre
  end

  # Presupuesto mensual frente al gasto total estimado de la mascota.
  defp puntaje(:ingresos, p, m) do
    ratio = p.presupuesto / max(m.gasto_mensual, 1)

    base =
      cond do
        ratio >= 1.25 -> 100
        ratio >= 1.0 -> 70 + (ratio - 1.0) / 0.25 * 30
        true -> ratio * 70
      end

    if p.ingreso_estable, do: base, else: base * 0.9
  end

  # Presupuesto de alimentación frente al costo de la dieta de la mascota.
  defp puntaje(:alimentacion, p, m), do: clamp(p.presupuesto_alimentacion / max(m.costo_alimentacion, 1) * 100)

  # Convivencia con niños, otras mascotas y alergias: promedio de tres comprobaciones.
  defp puntaje(:mascotas, p, m) do
    comprobaciones = [
      not (p.otras_mascotas and not m.apto_otras_mascotas),
      not (p.ninos and not m.apto_ninos),
      not (p.alergias and not m.hipoalergenico)
    ]

    Enum.count(comprobaciones, & &1) / length(comprobaciones) * 100
  end

  # Misma ciudad = 100; si no, habría que trasladarse (40).
  defp puntaje(:ubicacion, p, m), do: if(normalizar(p.ciudad) == normalizar(m.ubicacion), do: 100, else: 40)

  # Energía de la mascota frente a la actividad del adoptante, y experiencia frente a la dificultad de cuidados.
  defp puntaje(:comportamiento, p, m) do
    energia = Enum.at([100, 85, 55, 25, 0], abs(p.actividad - m.energia))
    experiencia = experiencia(Hechos.brecha_experiencia(p, m))
    0.6 * energia + 0.4 * experiencia
  end

  defp vivienda(:casa_patio, _requiere_patio), do: 100
  defp vivienda(:casa_sin_patio, true), do: 45
  defp vivienda(:casa_sin_patio, false), do: 90
  defp vivienda(:depto_grande, true), do: 20
  defp vivienda(:depto_grande, false), do: 80
  defp vivienda(:depto_pequeno, true), do: 5
  defp vivienda(:depto_pequeno, false), do: 65

  defp experiencia(brecha) when brecha <= 0, do: 100
  defp experiencia(1), do: 60
  defp experiencia(_brecha), do: 25

  defp clamp(valor), do: valor |> max(0) |> min(100)

  # Comparación de ciudades sin importar mayúsculas ni espacios.
  defp normalizar(texto), do: texto |> to_string() |> String.trim() |> String.downcase()
end
