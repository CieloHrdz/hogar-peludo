defmodule Adopcion.Hechos do
  @moduledoc """
  Base de hechos para el motor lógico.

  Traduce los datos numéricos del adoptante y de la mascota a hechos
  cualitativos (átomos) como `:energia_compatible` o `:presupuesto_justo`.
  Sobre estos hechos trabajan las reglas de `Adopcion.Reglas`.
  """

  @nivel_vivienda %{casa_patio: 4, casa_sin_patio: 3, depto_grande: 2, depto_pequeno: 1}
  @requerido_tamano %{pequeno: 1, mediano: 2, grande: 3}

  @doc "Holgura entre el espacio de la vivienda y el que exige el tamaño de la mascota."
  def holgura(p, m), do: Map.fetch!(@nivel_vivienda, p.vivienda) - Map.fetch!(@requerido_tamano, m.tamano)

  @doc "Brecha entre la experiencia que exige la mascota y la que tiene la persona (<= 0 es suficiente)."
  def brecha_experiencia(p, m), do: experiencia_necesaria(m.nivel_cuidados) - p.experiencia

  defp experiencia_necesaria(nivel) when nivel >= 4, do: 2
  defp experiencia_necesaria(3), do: 1
  defp experiencia_necesaria(_nivel), do: 0

  @doc "Conjunto de hechos base para un adoptante, una mascota y el porcentaje obtenido en el test."
  def base(p, m, porcentaje_test) do
    [
      edad(p), regimen(p), espacio(p, m), ninos(p, m), alergia(p, m), convivencia(p, m), familia(p),
      seguimiento(p), tiempo_solo(p, m), energia(p, m), ejercicio(p, m), presupuesto(p, m), ahorro(p, m),
      ingreso(p), experiencia(p, m), conocimiento(porcentaje_test)
    ]
    |> List.flatten()
    |> MapSet.new()
  end

  # Cada función devuelve una lista de hechos. `si/2` devuelve [] cuando la condición no se cumple.
  defp si(condicion, hecho), do: if(condicion, do: [hecho], else: [])

  defp edad(p), do: [if(p.edad >= 18, do: :mayor_de_edad, else: :menor_de_edad)]

  # Coincidencia de patrones sobre el régimen de vivienda y el permiso del arrendador.
  defp regimen(%{regimen: :propia}), do: [:vivienda_propia]
  defp regimen(%{regimen: :rentada, permiso: true}), do: [:vivienda_rentada, :permiso_arrendador]
  defp regimen(%{regimen: :rentada}), do: [:vivienda_rentada, :sin_permiso_arrendador]

  defp espacio(p, m) do
    nivel =
      case holgura(p, m) do
        h when h >= 1 -> :espacio_holgado
        0 -> :espacio_justo
        _ -> :espacio_insuficiente
      end

    [nivel] ++ si(p.vivienda != :casa_patio, :vivienda_sin_patio) ++ si(m.requiere_patio, :mascota_requiere_patio)
  end

  defp ninos(p, m), do: si(p.ninos, :hay_ninos_pequenos) ++ si(not m.apto_ninos, :mascota_no_apta_ninos)
  defp alergia(p, m), do: si(p.alergias, :alergia_declarada) ++ si(not m.hipoalergenico, :mascota_no_hipoalergenica)

  defp convivencia(p, m),
    do: si(p.otras_mascotas, :convive_con_mascotas) ++ si(not m.apto_otras_mascotas, :mascota_no_apta_otras)

  defp familia(p), do: [if(p.familia_acuerdo, do: :familia_de_acuerdo, else: :familia_en_desacuerdo)]
  defp seguimiento(p), do: [if(p.acepta_seguimiento, do: :acepta_seguimiento, else: :rechaza_seguimiento)]

  defp tiempo_solo(p, m) do
    exceso = p.horas_solo - m.horas_solo_max

    [
      cond do
        exceso <= 0 -> :tiempo_solo_ok
        exceso <= 2 -> :tiempo_solo_alto
        true -> :tiempo_solo_excesivo
      end
    ]
  end

  defp energia(p, m) do
    nivel =
      case abs(p.actividad - m.energia) do
        d when d <= 1 -> :energia_compatible
        2 -> :energia_desajustada
        _ -> :energia_muy_desajustada
      end

    [nivel] ++ si(m.energia >= 4, :mascota_energica)
  end

  defp ejercicio(p, m) do
    [
      cond do
        p.minutos_ejercicio >= m.minutos_ejercicio -> :ejercicio_suficiente
        p.minutos_ejercicio * 2 >= m.minutos_ejercicio -> :ejercicio_parcial
        true -> :ejercicio_insuficiente
      end
    ]
  end

  defp presupuesto(p, m) do
    ratio = p.presupuesto / max(m.gasto_mensual, 1)

    [
      cond do
        ratio >= 1.0 -> :presupuesto_cubre
        ratio >= 0.8 -> :presupuesto_justo
        true -> :presupuesto_insuficiente
      end
    ]
  end

  # Fondo de emergencia: al menos tres meses del gasto de la mascota.
  defp ahorro(p, m), do: [if(p.ahorros >= 3 * m.gasto_mensual, do: :fondo_emergencia, else: :sin_fondo_emergencia)]
  defp ingreso(p), do: [if(p.ingreso_estable, do: :ingreso_estable, else: :ingreso_inestable)]

  defp experiencia(p, m) do
    [
      case brecha_experiencia(p, m) do
        b when b <= 0 -> :experiencia_suficiente
        1 -> :experiencia_justa
        _ -> :experiencia_insuficiente
      end
    ]
  end

  defp conocimiento(pct) when pct >= 75, do: [:conocimiento_alto]
  defp conocimiento(pct) when pct >= 50, do: [:conocimiento_medio]
  defp conocimiento(_pct), do: [:conocimiento_bajo]
end
