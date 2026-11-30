defmodule Adopcion.Vista do
  @moduledoc """
  Serializadores: deciden **qué datos salen** hacia cada rol.

  Hay dos versiones de la solicitud, `para_adoptante/3` y `para_admin/3`. La de
  adoptante nunca incluye la viabilidad: ese dato no sale del servidor para él.
  """

  alias Adopcion.{Mascotas, Perfil}

  def sesion(nil), do: nil

  def sesion(u) do
    base = Map.take(u, [:id, :email, :rol, :nombre])

    if u.rol == :adoptante do
      base
      |> Map.merge(Map.take(u, [:edad, :ocupacion, :ingresos, :vivienda, :otras_mascotas, :horas_fuera, :horas_libres, :horario, :ciudad]))
      |> Map.put(:perfil, Perfil.de_usuario(u))
    else
      base
    end
  end

  def mascota(m, compatibilidad \\ nil) do
    datos =
      m
      |> Map.drop([:foto])
      |> Map.merge(%{
        foto: foto_url(m.foto),
        edad_texto: Mascotas.edad_texto(m.edad_meses),
        edad_categoria: Mascotas.categoria_edad(m.edad_meses)
      })

    if compatibilidad, do: Map.put(datos, :compatibilidad, compatibilidad), else: datos
  end

  def foto_url(nil), do: nil
  def foto_url(archivo), do: "/uploads/" <> archivo

  @doc "Solicitud tal como la ve el adoptante: estado, compatibilidad y, si aplica, alternativas."
  def para_adoptante(s, mascota, recomendaciones \\ []) do
    %{
      id: s.id, estado: s.estado, nota: s.nota, fecha_papeleo: s.fecha_papeleo,
      creada: s.creada, decidida: s.decidida, auto: s.auto,
      mascota: mascota(mascota), compatibilidad: s.compat,
      recomendaciones: for({m, c} <- recomendaciones, do: mascota(m, c))
    }
  end

  @doc "Solicitud completa para el administrador (incluye viabilidad, test y datos del solicitante)."
  def para_admin(s, mascota, usuario) do
    %{
      id: s.id, estado: s.estado, nota: s.nota, fecha_papeleo: s.fecha_papeleo,
      creada: s.creada, decidida: s.decidida, auto: s.auto, motivo: s.motivo,
      mascota: mascota(mascota), usuario: Map.take(usuario, [:id, :nombre, :email]),
      perfil: s.perfil, test: s.test, compatibilidad: s.compat, viabilidad: s.viabilidad
    }
  end
end
