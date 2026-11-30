defmodule Adopcion.Mensajes do
  @moduledoc """
  Texto legible de cada conclusión del motor (para el administrador).

  Una cláusula por conclusión `{tipo, clave}`: coincidencia de patrones pura.
  """

  @viviendas %{
    casa_patio: "casa con patio", casa_sin_patio: "casa sin patio",
    depto_grande: "departamento grande", depto_pequeno: "departamento pequeño"
  }

  # --- Rechazos (requisitos eliminatorios) ---
  def texto({:rechazo, :edad}, p, _m), do: "Es menor de edad (#{p.edad} años); se requieren al menos 18."
  def texto({:rechazo, :permiso}, p, m), do: "Vive en renta (#{p.nombre}) y no tiene permiso del arrendador para tener a #{m.nombre}."
  def texto({:rechazo, :espacio}, p, m), do: "Su vivienda (#{@viviendas[p.vivienda]}) es insuficiente para #{m.nombre} (tamaño #{m.tamano})."
  def texto({:rechazo, :patio}, p, m), do: "#{m.nombre} necesita patio o jardín y su vivienda (#{@viviendas[p.vivienda]}) no lo tiene."
  def texto({:rechazo, :ninos}, _p, m), do: "Hay niños pequeños en el hogar y #{m.nombre} no se recomienda para ellos."
  def texto({:rechazo, :alergia}, _p, m), do: "Declara alergias y #{m.nombre} no es hipoalergénico."
  def texto({:rechazo, :convivencia}, _p, m), do: "Tiene otras mascotas y #{m.nombre} no convive bien con ellas."
  def texto({:rechazo, :familia}, _p, _m), do: "Las personas del hogar no están todas de acuerdo con adoptar."
  def texto({:rechazo, :seguimiento}, _p, _m), do: "No acepta las visitas de seguimiento posteriores a la adopción."
  def texto({:rechazo, :tiempo_solo}, p, m), do: "Dejaría a #{m.nombre} sola #{p.horas_solo} h al día y su máximo es #{m.horas_solo_max} h."
  def texto({:rechazo, :energia}, p, m), do: "Su nivel de actividad (#{p.actividad}/5) no corresponde con la energía de #{m.nombre} (#{m.energia}/5)."
  def texto({:rechazo, :ejercicio_critico}, p, m), do: "#{m.nombre} es muy enérgica(o) y solo habría #{p.minutos_ejercicio} min diarios de ejercicio (necesita #{m.minutos_ejercicio})."
  def texto({:rechazo, :presupuesto}, p, m), do: "El presupuesto mensual ($#{p.presupuesto}) no alcanza para cubrir el gasto estimado ($#{m.gasto_mensual})."
  def texto({:rechazo, :riesgo_economico}, _p, _m), do: "Presupuesto muy justo y sin fondo de emergencia veterinaria (riesgo económico)."
  def texto({:rechazo, :experiencia}, _p, m), do: "#{m.nombre} exige experiencia amplia y la persona no tiene experiencia previa."
  def texto({:rechazo, :conocimiento}, _p, _m), do: "Resultado muy bajo en el test de adopción: debe reforzar sus conocimientos."

  # --- Condiciones para aprobar ---
  def texto({:condicion, :paseador}, p, m), do: "Contratar paseador o cuidador: #{m.nombre} quedaría sola #{p.horas_solo} h (máximo #{m.horas_solo_max} h)."
  def texto({:condicion, :ansiedad}, _p, m), do: "Plan contra la ansiedad por separación de #{m.nombre}: ausencias largas y energía desajustada."
  def texto({:condicion, :energia}, _p, m), do: "Ajustar la rutina de actividad a la energía de #{m.nombre}."
  def texto({:condicion, :ejercicio}, p, m), do: "Aumentar el tiempo de paseo y juego (#{p.minutos_ejercicio} min; necesita #{m.minutos_ejercicio} min)."
  def texto({:condicion, :presupuesto}, _p, _m), do: "Confirmar que podrá cubrir el gasto mensual (presupuesto ajustado)."
  def texto({:condicion, :fragilidad}, _p, _m), do: "Construir un fondo de emergencia: ingresos variables y sin ahorros suficientes."
  def texto({:condicion, :experiencia}, _p, m), do: "Tomar orientación o adiestramiento: #{m.nombre} requiere más experiencia."
  def texto({:condicion, :conocimiento}, _p, _m), do: "Completar la guía de tenencia responsable (test con resultado medio)."

  # --- Fortalezas ---
  def texto({:fortaleza, :energia}, _p, m), do: "Su nivel de actividad es compatible con la energía de #{m.nombre}."
  def texto({:fortaleza, :fondo}, _p, _m), do: "Cuenta con fondo de emergencia veterinaria."
  def texto({:fortaleza, :conocimiento}, _p, _m), do: "Excelente resultado en el test de adopción."
  def texto({:fortaleza, :espacio}, _p, _m), do: "Su vivienda ofrece espacio holgado."
  def texto({:fortaleza, :tiempo_solo}, _p, m), do: "Las horas de ausencia son compatibles con las necesidades de #{m.nombre}."
  def texto({:fortaleza, :perfil_ideal}, _p, _m), do: "Perfil ideal: energía, presupuesto, ahorros, conocimientos y experiencia en orden."
end
