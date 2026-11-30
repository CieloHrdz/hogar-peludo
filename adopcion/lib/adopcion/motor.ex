defmodule Adopcion.Motor do
  @moduledoc """
  Motor de inferencia por encadenamiento hacia adelante (programación lógica).

  Una regla tiene la forma `%{id, si: [premisas], entonces: hecho}`. Una premisa
  puede ser un hecho que debe existir, o `{:no, hecho}` (negación por fallo: el
  hecho no debe existir).

  Las reglas se agrupan en *estratos*. Dentro de cada estrato se aplican hasta
  alcanzar un punto fijo (ya no se deducen hechos nuevos). Como las negaciones
  solo consultan hechos de estratos anteriores, el resultado es determinista.
  También se devuelve la *traza*: las reglas que se dispararon, en orden, lo que
  permite explicar cada conclusión.
  """

  @doc "Aplica los estratos de reglas a los hechos base. Devuelve `{hechos, traza}`."
  def inferir(hechos, estratos) do
    Enum.reduce(estratos, {hechos, []}, fn reglas, acumulado -> punto_fijo(acumulado, reglas) end)
  end

  defp punto_fijo({hechos, traza}, reglas) do
    # Reglas aplicables cuya conclusión todavía no es un hecho conocido.
    disparadas = Enum.filter(reglas, &(aplicable?(&1, hechos) and not MapSet.member?(hechos, &1.entonces)))

    case disparadas do
      [] -> {hechos, traza}
      _ -> punto_fijo({MapSet.union(hechos, MapSet.new(disparadas, & &1.entonces)), traza ++ disparadas}, reglas)
    end
  end

  defp aplicable?(%{si: premisas}, hechos), do: Enum.all?(premisas, &cumple?(&1, hechos))

  defp cumple?({:no, hecho}, hechos), do: not MapSet.member?(hechos, hecho)
  defp cumple?(hecho, hechos), do: MapSet.member?(hechos, hecho)

  @doc "Texto legible de una regla disparada (para la explicación del administrador)."
  def describir(%{id: id, si: premisas, entonces: conclusion}) do
    si = Enum.map_join(premisas, " ∧ ", fn {:no, h} -> "no #{h}"; h -> to_string(h) end)
    "#{id}: #{si} ⟹ #{inspeccionar(conclusion)}"
  end

  defp inspeccionar({tipo, clave}), do: "#{tipo}(#{clave})"
  defp inspeccionar(hecho), do: to_string(hecho)
end
