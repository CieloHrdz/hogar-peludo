defmodule Adopcion.Viabilidad do
  @moduledoc """
  Viabilidad de la adopción: ¿la persona puede mantener a la mascota en buen estado?

  **Solo la ven los administradores.** Combina:

    * Programación lógica: hechos + reglas con el motor de inferencia, que
      producen requisitos eliminatorios, condiciones y fortalezas explicables.
    * Programación funcional: puntajes por dimensión (funciones puras) y un
      veredicto sugerido por coincidencia de patrones.

  El sistema solo *sugiere*; quien acepta o rechaza es el administrador.
  """

  alias Adopcion.{Hechos, Mensajes, Motor, Reglas}

  @pesos %{rutina: 0.30, economia: 0.25, conocimientos: 0.25, entorno: 0.20}

  def evaluar(perfil, mascota, test) do
    {_hechos, traza} = perfil |> Hechos.base(mascota, test.porcentaje) |> Motor.inferir(Reglas.estratos())

    rechazos = conclusiones(traza, :rechazo, perfil, mascota)
    condiciones = conclusiones(traza, :condicion, perfil, mascota)

    puntajes = %{
      rutina: rutina(perfil, mascota),
      economia: economia(perfil, mascota),
      conocimientos: test.porcentaje,
      entorno: entorno(perfil, mascota)
    }

    total = @pesos |> Enum.map(fn {clave, peso} -> puntajes[clave] * peso end) |> Enum.sum() |> round()

    %{
      porcentaje: total,
      sugerencia: sugerir(rechazos, total, condiciones),
      puntajes: puntajes,
      rechazos: rechazos,
      condiciones: condiciones,
      fortalezas: conclusiones(traza, :fortaleza, perfil, mascota),
      traza: Enum.map(traza, &Motor.describir/1)
    }
  end

  # Textos de las conclusiones de un tipo, en el orden en que se dedujeron y sin repetir.
  defp conclusiones(traza, tipo, perfil, mascota) do
    for %{entonces: {^tipo, clave}} <- traza, uniq: true, do: Mensajes.texto({tipo, clave}, perfil, mascota)
  end

  # Veredicto sugerido: coincidencia de patrones sobre rechazos, puntaje y condiciones.
  defp sugerir([_ | _], _total, _condiciones), do: :rechazar
  defp sugerir([], total, _condiciones) when total < 60, do: :rechazar
  defp sugerir([], total, []) when total >= 75, do: :aprobar
  defp sugerir([], _total, _condiciones), do: :aprobar_con_condiciones

  # --- Puntajes por dimensión (0-100) ---

  defp rutina(p, m) do
    solo = clamp(100 - 35 * max(p.horas_solo - m.horas_solo_max, 0))
    energia = Enum.at([100, 85, 55, 25, 0], abs(p.actividad - m.energia))
    ejercicio = clamp(p.minutos_ejercicio / max(m.minutos_ejercicio, 1) * 100)
    redondear(0.4 * solo + 0.3 * energia + 0.3 * ejercicio)
  end

  defp economia(p, m) do
    ratio = p.presupuesto / max(m.gasto_mensual, 1)

    presupuesto =
      cond do
        ratio >= 1.25 -> 100
        ratio >= 1.0 -> 70 + (ratio - 1.0) / 0.25 * 30
        true -> ratio * 70
      end

    fondo = clamp(p.ahorros / max(3 * m.gasto_mensual, 1) * 100)
    estabilidad = if p.ingreso_estable, do: 100, else: 60
    redondear(0.5 * presupuesto + 0.3 * fondo + 0.2 * estabilidad)
  end

  defp entorno(p, m) do
    espacio = espacio(Hechos.holgura(p, m))
    experiencia = experiencia(Hechos.brecha_experiencia(p, m))
    seguimiento = if p.acepta_seguimiento, do: 100, else: 0
    familia = if p.familia_acuerdo, do: 100, else: 0
    redondear(0.35 * espacio + 0.35 * experiencia + 0.15 * seguimiento + 0.15 * familia)
  end

  defp espacio(holgura) when holgura >= 1, do: 100
  defp espacio(0), do: 80
  defp espacio(_holgura), do: 0

  defp experiencia(brecha) when brecha <= 0, do: 100
  defp experiencia(1), do: 55
  defp experiencia(_brecha), do: 20

  defp clamp(valor), do: valor |> max(0) |> min(100)
  defp redondear(valor), do: round(valor)
end
