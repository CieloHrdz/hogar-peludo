defmodule Adopcion.Mascotas do
  @moduledoc """
  Catálogo de mascotas: datos semilla, opciones válidas y filtros (funciones puras).

  Cada mascota es un mapa con estos campos:

    * Datos del catálogo: id, nombre, tipo, raza, tamano, sexo, edad_meses,
      comportamiento (etiquetas), ubicacion, descripcion, foto, estado.
    * Datos para evaluar compatibilidad: energia (1-5), requiere_patio,
      horas_solo_max, minutos_ejercicio, apto_ninos, apto_otras_mascotas,
      hipoalergenico, gasto_mensual, costo_alimentacion, alimentacion,
      nivel_cuidados (1-5), vacunado, esterilizado, salud.

  Los montos están en pesos y se pueden ajustar libremente.
  """

  @tipos [:perro, :gato, :conejo, :otro]
  @tamanos [:pequeno, :mediano, :grande]
  @sexos [:macho, :hembra]
  @estados [:disponible, :en_proceso, :adoptada]

  def tipos, do: @tipos
  def tamanos, do: @tamanos
  def sexos, do: @sexos
  def estados, do: @estados

  # Especificación del formulario de administración (ver Adopcion.Campos).
  def especificacion_formulario do
    [
      nombre: :texto, tipo: {:op, @tipos}, raza: :texto, tamano: {:op, @tamanos}, sexo: {:op, @sexos},
      edad_meses: {:rango, 0, 360}, comportamiento: :lista, energia: {:rango, 1, 5}, ubicacion: :texto,
      descripcion: :texto, estado: {:op, @estados}, requiere_patio: :bool, horas_solo_max: {:rango, 0, 24},
      minutos_ejercicio: {:rango, 0, 600}, apto_ninos: :bool, apto_otras_mascotas: :bool,
      hipoalergenico: :bool, gasto_mensual: :int, costo_alimentacion: :int, alimentacion: :texto,
      nivel_cuidados: {:rango, 1, 5}, vacunado: :bool, esterilizado: :bool, salud: :texto
    ]
  end

  # Valores por defecto al crear una mascota nueva desde el panel de administración.
  def plantilla do
    %{
      nombre: "", tipo: :perro, raza: "Mestizo", tamano: :mediano, sexo: :macho, edad_meses: 12,
      comportamiento: [], energia: 3, ubicacion: "", descripcion: "", foto: nil, estado: :disponible,
      requiere_patio: false, horas_solo_max: 6, minutos_ejercicio: 40, apto_ninos: true,
      apto_otras_mascotas: true, hipoalergenico: false, gasto_mensual: 1500, costo_alimentacion: 700,
      alimentacion: "", nivel_cuidados: 2, vacunado: true, esterilizado: false, salud: "Sano."
    }
  end

  # Categorías de edad usadas por el buscador.
  def categoria_edad(meses) when meses < 12, do: :cachorro
  def categoria_edad(meses) when meses < 36, do: :joven
  def categoria_edad(meses) when meses < 84, do: :adulto
  def categoria_edad(_meses), do: :senior

  def edad_texto(meses) when meses < 12, do: "#{meses} meses"
  def edad_texto(meses) when meses < 24, do: "1 año"
  def edad_texto(meses), do: "#{div(meses, 12)} años"

  @doc "Filtra por los criterios del buscador (tipo, tamano, sexo, edad, ubicacion). Vacío = sin filtro."
  def filtrar(mascotas, params) do
    Enum.filter(mascotas, fn m ->
      coincide?(params["tipo"], to_string(m.tipo)) and
        coincide?(params["tamano"], to_string(m.tamano)) and
        coincide?(params["sexo"], to_string(m.sexo)) and
        coincide?(params["edad"], to_string(categoria_edad(m.edad_meses))) and
        coincide?(params["ubicacion"], m.ubicacion)
    end)
  end

  defp coincide?(nil, _valor), do: true
  defp coincide?("", _valor), do: true
  defp coincide?("todos", _valor), do: true
  defp coincide?(buscado, valor), do: buscado == valor

  @doc "Ubicaciones distintas presentes en el catálogo (para el filtro)."
  def ubicaciones(mascotas), do: mascotas |> Enum.map(& &1.ubicacion) |> Enum.reject(&(&1 == "")) |> Enum.uniq() |> Enum.sort()

  @doc "Catálogo inicial (se carga solo la primera vez que arranca el sistema)."
  def semilla do
    [
      %{
        id: 1, nombre: "Max", tipo: :perro, raza: "Labrador mestizo", tamano: :grande, sexo: :macho,
        edad_meses: 24, comportamiento: ["juguetón", "cariñoso", "sociable"], energia: 5,
        ubicacion: "Ciudad de México", foto: nil, estado: :disponible,
        descripcion: "Rescatado de la calle a los 6 meses. Adora correr, buscar la pelota y estar con personas.",
        requiere_patio: true, horas_solo_max: 4, minutos_ejercicio: 90, apto_ninos: true,
        apto_otras_mascotas: true, hipoalergenico: false, gasto_mensual: 2200, costo_alimentacion: 1100,
        alimentacion: "Croquetas para raza grande, 2 porciones al día", nivel_cuidados: 3,
        vacunado: true, esterilizado: true, salud: "Sano. Desparasitación al día."
      },
      %{
        id: 2, nombre: "Luna", tipo: :perro, raza: "Chihuahua mestiza", tamano: :pequeno, sexo: :hembra,
        edad_meses: 60, comportamiento: ["tranquila", "leal", "algo tímida"], energia: 2,
        ubicacion: "Guadalajara", foto: nil, estado: :disponible,
        descripcion: "Su familia anterior se mudó al extranjero. Prefiere un hogar sin niños pequeños ni otras mascotas.",
        requiere_patio: false, horas_solo_max: 6, minutos_ejercicio: 30, apto_ninos: false,
        apto_otras_mascotas: false, hipoalergenico: false, gasto_mensual: 1200, costo_alimentacion: 500,
        alimentacion: "Croquetas para raza pequeña, 2 tomas al día", nivel_cuidados: 2,
        vacunado: true, esterilizado: true, salud: "Sana. Requiere limpieza dental periódica."
      },
      %{
        id: 3, nombre: "Rocky", tipo: :perro, raza: "Pastor Alemán", tamano: :grande, sexo: :macho,
        edad_meses: 36, comportamiento: ["protector", "inteligente", "enérgico"], energia: 4,
        ubicacion: "Monterrey", foto: nil, estado: :disponible,
        descripcion: "Fue entregado por exceso de energía. Necesita adiestramiento constante y un guía firme y paciente.",
        requiere_patio: true, horas_solo_max: 5, minutos_ejercicio: 75, apto_ninos: true,
        apto_otras_mascotas: false, hipoalergenico: false, gasto_mensual: 2500, costo_alimentacion: 1300,
        alimentacion: "Croquetas premium para raza grande", nivel_cuidados: 4,
        vacunado: true, esterilizado: false, salud: "Sano. Predisposición a displasia de cadera: revisión anual."
      },
      %{
        id: 4, nombre: "Copito", tipo: :perro, raza: "Poodle mini", tamano: :pequeno, sexo: :macho,
        edad_meses: 48, comportamiento: ["alegre", "inteligente", "apegado"], energia: 3,
        ubicacion: "Ciudad de México", foto: nil, estado: :disponible,
        descripcion: "Encontrado en un parque. Aprende trucos rápido y se adapta muy bien a departamentos.",
        requiere_patio: false, horas_solo_max: 5, minutos_ejercicio: 45, apto_ninos: true,
        apto_otras_mascotas: true, hipoalergenico: true, gasto_mensual: 1800, costo_alimentacion: 600,
        alimentacion: "Croquetas para raza pequeña", nivel_cuidados: 3,
        vacunado: true, esterilizado: true, salud: "Sano. Peluquería cada 6 a 8 semanas."
      },
      %{
        id: 5, nombre: "Michi", tipo: :gato, raza: "Doméstico de pelo corto", tamano: :pequeno, sexo: :macho,
        edad_meses: 36, comportamiento: ["independiente", "tranquilo", "cariñoso"], energia: 2,
        ubicacion: "Puebla", foto: nil, estado: :disponible,
        descripcion: "Gato de casa ideal para quien trabaja fuera muchas horas. Disfruta de las ventanas y las siestas.",
        requiere_patio: false, horas_solo_max: 10, minutos_ejercicio: 20, apto_ninos: true,
        apto_otras_mascotas: true, hipoalergenico: false, gasto_mensual: 900, costo_alimentacion: 450,
        alimentacion: "Croquetas para gato adulto y arena sanitaria", nivel_cuidados: 1,
        vacunado: true, esterilizado: true, salud: "Sano."
      },
      %{
        id: 6, nombre: "Nube", tipo: :gato, raza: "Siamés mestizo", tamano: :pequeno, sexo: :hembra,
        edad_meses: 12, comportamiento: ["curiosa", "vocal", "juguetona"], energia: 4,
        ubicacion: "Ciudad de México", foto: nil, estado: :disponible,
        descripcion: "Muy activa y platicadora. Necesita juegos diarios, rascadores y torres para trepar.",
        requiere_patio: false, horas_solo_max: 8, minutos_ejercicio: 40, apto_ninos: true,
        apto_otras_mascotas: true, hipoalergenico: false, gasto_mensual: 1000, costo_alimentacion: 500,
        alimentacion: "Croquetas para gato joven y juguetes de enriquecimiento", nivel_cuidados: 2,
        vacunado: true, esterilizado: true, salud: "Sana."
      },
      %{
        id: 7, nombre: "Simba", tipo: :gato, raza: "Doméstico naranja (senior)", tamano: :mediano, sexo: :macho,
        edad_meses: 120, comportamiento: ["sereno", "dormilón", "muy dulce"], energia: 1,
        ubicacion: "Querétaro", foto: nil, estado: :disponible,
        descripcion: "Vivió 10 años con una señora que falleció. Busca un hogar tranquilo y con compromiso médico.",
        requiere_patio: false, horas_solo_max: 8, minutos_ejercicio: 15, apto_ninos: true,
        apto_otras_mascotas: false, hipoalergenico: false, gasto_mensual: 1600, costo_alimentacion: 800,
        alimentacion: "Dieta renal prescrita por el veterinario", nivel_cuidados: 4,
        vacunado: true, esterilizado: true, salud: "Insuficiencia renal leve: dieta especial y control trimestral."
      },
      %{
        id: 8, nombre: "Bunny", tipo: :conejo, raza: "Conejo enano", tamano: :pequeno, sexo: :hembra,
        edad_meses: 24, comportamiento: ["curiosa", "tímida al inicio", "limpia"], energia: 3,
        ubicacion: "Guadalajara", foto: nil, estado: :disponible,
        descripcion: "Rescatada de una tienda. Necesita salir de su jaula varias horas y un espacio seguro sin cables.",
        requiere_patio: false, horas_solo_max: 8, minutos_ejercicio: 60, apto_ninos: true,
        apto_otras_mascotas: false, hipoalergenico: false, gasto_mensual: 700, costo_alimentacion: 350,
        alimentacion: "Heno ilimitado, verduras frescas y poco alimento en pellets", nivel_cuidados: 3,
        vacunado: true, esterilizado: false, salud: "Sana. Revisión dental periódica."
      }
    ]
  end
end
