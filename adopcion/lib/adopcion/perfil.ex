defmodule Adopcion.Perfil do
  @moduledoc """
  Perfil del adoptante usado por los motores de evaluación.

  Se construye en dos capas (composición funcional):

    1. `de_usuario/1`: datos del registro + valores por defecto razonables para
       lo que aún no se ha preguntado (se usa para estimar la compatibilidad
       en el catálogo).
    2. `con_extras/2`: encima se aplican los datos recolectados en la solicitud
       de adopción, que son más precisos.
  """

  alias Adopcion.Campos

  @viviendas [:casa_patio, :casa_sin_patio, :depto_grande, :depto_pequeno]
  @horarios [:mananas, :tardes, :noches, :fines_de_semana, :flexible]
  @regimenes [:propia, :rentada]

  def viviendas, do: @viviendas
  def horarios, do: @horarios

  # Campos del formulario de registro.
  @registro [
    nombre: :texto, edad: :int, ocupacion: :texto, ingresos: :int, vivienda: {:op, @viviendas},
    otras_mascotas: :bool, horas_fuera: {:rango, 0, 24}, horas_libres: {:rango, 0, 24},
    horario: {:op, @horarios}, ciudad: :texto
  ]

  # Campos adicionales del formulario de solicitud ("recolección de datos para la adopción").
  @solicitud [
    vivienda: {:op, @viviendas}, regimen: {:op, @regimenes}, permiso: :bool, ciudad: :texto,
    otras_mascotas: :bool, ninos: :bool, alergias: :bool, familia_acuerdo: :bool,
    horas_solo: {:rango, 0, 24}, minutos_ejercicio: {:rango, 0, 600}, actividad: {:rango, 1, 5},
    ingreso_estable: :bool, presupuesto: :int, presupuesto_alimentacion: :int, ahorros: :int,
    experiencia: {:rango, 0, 2}, acepta_seguimiento: :bool
  ]

  def leer_registro(params), do: Campos.leer(params, @registro)

  @doc "Perfil base a partir del usuario registrado, con valores por defecto estimados."
  def de_usuario(u) do
    %{
      nombre: u.nombre, edad: u.edad, ocupacion: u.ocupacion, ingresos: u.ingresos,
      vivienda: u.vivienda, otras_mascotas: u.otras_mascotas, horas_solo: u.horas_fuera,
      horas_libres: u.horas_libres, horario: u.horario, ciudad: u.ciudad,
      # Valores estimados hasta que la persona llene la solicitud:
      regimen: :propia, permiso: true, ninos: false, alergias: false, familia_acuerdo: true,
      actividad: 3, experiencia: 0, ingreso_estable: true, acepta_seguimiento: true,
      minutos_ejercicio: u.horas_libres * 30,
      presupuesto: div(u.ingresos * 15, 100),
      presupuesto_alimentacion: div(u.ingresos * 6, 100),
      ahorros: u.ingresos
    }
  end

  @doc "Aplica sobre el perfil los datos de la solicitud."
  def con_extras(perfil, params) do
    perfil = Map.merge(perfil, Campos.leer(params, @solicitud))
    # Quien vive en casa propia no necesita permiso del arrendador.
    if perfil.regimen == :propia, do: %{perfil | permiso: true}, else: perfil
  end
end
