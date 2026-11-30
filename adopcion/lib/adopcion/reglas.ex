defmodule Adopcion.Reglas do
  @moduledoc """
  Base de reglas de viabilidad, en dos estratos:

    1. **Derivaciones**: combinan hechos base en conclusiones intermedias
       (por ejemplo, `:hay_ninos_pequenos ∧ :mascota_no_apta_ninos ⟹ :conflicto_ninos`).
    2. **Conclusiones**: producen `{:rechazo, _}` (requisito eliminatorio),
       `{:condicion, _}` (se puede aprobar si cumple la condición) o
       `{:fortaleza, _}` (punto a favor).
  """

  def estratos, do: [derivaciones(), conclusiones()]

  defp regla(id, si, entonces), do: %{id: id, si: si, entonces: entonces}

  defp derivaciones do
    [
      regla(:d_ninos, [:hay_ninos_pequenos, :mascota_no_apta_ninos], :conflicto_ninos),
      regla(:d_alergia, [:alergia_declarada, :mascota_no_hipoalergenica], :conflicto_alergia),
      regla(:d_convivencia, [:convive_con_mascotas, :mascota_no_apta_otras], :conflicto_convivencia),
      regla(:d_patio, [:vivienda_sin_patio, :mascota_requiere_patio], :conflicto_patio),
      regla(:d_ansiedad, [:tiempo_solo_alto, :energia_desajustada], :riesgo_ansiedad),
      regla(:d_economico, [:presupuesto_justo, :sin_fondo_emergencia], :riesgo_economico),
      regla(:d_fragilidad, [:ingreso_inestable, :sin_fondo_emergencia], :fragilidad_economica),
      regla(:d_conducta, [:ejercicio_insuficiente, :mascota_energica], :riesgo_conducta),
      regla(:d_ideal, [:energia_compatible, :presupuesto_cubre, :fondo_emergencia, :conocimiento_alto, :experiencia_suficiente], :perfil_ideal)
    ]
  end

  defp conclusiones do
    [
      # --- Requisitos eliminatorios ---
      regla(:v_edad, [:menor_de_edad], {:rechazo, :edad}),
      regla(:v_permiso, [:sin_permiso_arrendador], {:rechazo, :permiso}),
      regla(:v_espacio, [:espacio_insuficiente], {:rechazo, :espacio}),
      regla(:v_patio, [:conflicto_patio], {:rechazo, :patio}),
      regla(:v_ninos, [:conflicto_ninos], {:rechazo, :ninos}),
      regla(:v_alergia, [:conflicto_alergia], {:rechazo, :alergia}),
      regla(:v_convivencia, [:conflicto_convivencia], {:rechazo, :convivencia}),
      regla(:v_familia, [:familia_en_desacuerdo], {:rechazo, :familia}),
      regla(:v_seguimiento, [:rechaza_seguimiento], {:rechazo, :seguimiento}),
      regla(:v_solo, [:tiempo_solo_excesivo], {:rechazo, :tiempo_solo}),
      regla(:v_energia, [:energia_muy_desajustada], {:rechazo, :energia}),
      regla(:v_conducta, [:riesgo_conducta], {:rechazo, :ejercicio_critico}),
      regla(:v_presupuesto, [:presupuesto_insuficiente], {:rechazo, :presupuesto}),
      regla(:v_riesgo_economico, [:riesgo_economico], {:rechazo, :riesgo_economico}),
      regla(:v_experiencia, [:experiencia_insuficiente], {:rechazo, :experiencia}),
      regla(:v_conocimiento, [:conocimiento_bajo], {:rechazo, :conocimiento}),
      # --- Condiciones (la negación solo consulta hechos del estrato anterior) ---
      regla(:c_paseador, [:tiempo_solo_alto, {:no, :riesgo_ansiedad}], {:condicion, :paseador}),
      regla(:c_ansiedad, [:riesgo_ansiedad], {:condicion, :ansiedad}),
      regla(:c_energia, [:energia_desajustada, {:no, :riesgo_ansiedad}], {:condicion, :energia}),
      regla(:c_ejercicio_parcial, [:ejercicio_parcial], {:condicion, :ejercicio}),
      regla(:c_ejercicio_insuficiente, [:ejercicio_insuficiente, {:no, :riesgo_conducta}], {:condicion, :ejercicio}),
      regla(:c_presupuesto, [:presupuesto_justo, {:no, :riesgo_economico}], {:condicion, :presupuesto}),
      regla(:c_fragilidad, [:fragilidad_economica], {:condicion, :fragilidad}),
      regla(:c_experiencia, [:experiencia_justa], {:condicion, :experiencia}),
      regla(:c_conocimiento, [:conocimiento_medio], {:condicion, :conocimiento}),
      # --- Fortalezas ---
      regla(:f_energia, [:energia_compatible], {:fortaleza, :energia}),
      regla(:f_fondo, [:fondo_emergencia], {:fortaleza, :fondo}),
      regla(:f_conocimiento, [:conocimiento_alto], {:fortaleza, :conocimiento}),
      regla(:f_espacio, [:espacio_holgado], {:fortaleza, :espacio}),
      regla(:f_tiempo, [:tiempo_solo_ok], {:fortaleza, :tiempo_solo}),
      regla(:f_ideal, [:perfil_ideal], {:fortaleza, :perfil_ideal})
    ]
  end
end
