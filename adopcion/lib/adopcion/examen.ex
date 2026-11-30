defmodule Adopcion.Examen do
  @moduledoc """
  Test de adopción (tipo examen de opción múltiple).

  Hay preguntas generales y preguntas específicas por tipo de animal. El test
  que ve el adoptante nunca incluye la respuesta correcta; la calificación se
  hace en el servidor.
  """

  # Cada pregunta: id, tipo (:general o el tipo de mascota), texto, opciones y clave correcta.
  @preguntas [
    %{id: "gen1", tipo: :general, texto: "¿Con qué frecuencia debe visitar al veterinario una mascota adulta sana?",
      opciones: [{"a", "Solo cuando se enferma"}, {"b", "Al menos una vez al año, para revisión y vacunas"}, {"c", "Una vez cada cinco años"}, {"d", "Nunca, si come bien"}],
      correcta: "b"},
    %{id: "gen2", tipo: :general, texto: "Tu mascota destruye cosas cuando se queda sola. ¿Qué haces?",
      opciones: [{"a", "La regaño fuerte al llegar"}, {"b", "La dejo todo el día en el patio"}, {"c", "Reviso si hay aburrimiento o ansiedad, aumento el ejercicio y le doy juegos"}, {"d", "Pienso en regalarla"}],
      correcta: "c"},
    %{id: "gen3", tipo: :general, texto: "Adoptar una mascota es un compromiso que dura…",
      opciones: [{"a", "Mientras sea cachorra y tierna"}, {"b", "Unos meses, hasta que me aburra"}, {"c", "Mientras no cause problemas"}, {"d", "Toda su vida, que puede ser de 10 a 20 años"}],
      correcta: "d"},
    %{id: "gen4", tipo: :general, texto: "¿Qué beneficio principal tiene esterilizar a una mascota?",
      opciones: [{"a", "Evita camadas no deseadas y previene algunas enfermedades"}, {"b", "Cambia por completo su personalidad"}, {"c", "Solo es un tema estético"}, {"d", "La hace vivir menos"}],
      correcta: "a"},
    %{id: "gen5", tipo: :general, texto: "¿Cuál de estos alimentos es tóxico para perros y gatos?",
      opciones: [{"a", "Arroz cocido sin sal"}, {"b", "Pollo cocido sin hueso"}, {"c", "Zanahoria cocida"}, {"d", "Chocolate"}],
      correcta: "d"},
    %{id: "gen6", tipo: :general, texto: "¿Qué ayuda más a recuperar a una mascota extraviada?",
      opciones: [{"a", "Microchip o placa de identificación con tus datos"}, {"b", "Que tenga un collar bonito"}, {"c", "Que sea muy obediente"}, {"d", "Nada, siempre regresan solas"}],
      correcta: "a"},
    %{id: "perro1", tipo: :perro, texto: "¿Cuántos paseos al día necesita, como mínimo, un perro adulto?",
      opciones: [{"a", "Uno a la semana"}, {"b", "Ninguno, si tengo patio"}, {"c", "Dos o más paseos diarios"}, {"d", "Solo cuando ladra"}],
      correcta: "c"},
    %{id: "perro2", tipo: :perro, texto: "¿Cuál es la forma más efectiva y respetuosa de educar a un perro?",
      opciones: [{"a", "Gritos y castigos físicos"}, {"b", "Refuerzo positivo: premiar la conducta deseada"}, {"c", "Ignorarlo siempre"}, {"d", "Encerrarlo"}],
      correcta: "b"},
    %{id: "gato1", tipo: :gato, texto: "¿Cuántos areneros se recomienda tener en casa?",
      opciones: [{"a", "Uno para toda la casa, sin importar cuántos gatos haya"}, {"b", "Ninguno, los gatos salen a la calle"}, {"c", "Uno por gato más uno extra"}, {"d", "Solo en invierno"}],
      correcta: "c"},
    %{id: "gato2", tipo: :gato, texto: "Tu gato arañó el sillón. Lo correcto es…",
      opciones: [{"a", "Quitarle las uñas (desungulado)"}, {"b", "Ofrecerle rascadores y guiarlo hacia ellos"}, {"c", "Gritarle"}, {"d", "Sacarlo de casa"}],
      correcta: "b"},
    %{id: "conejo1", tipo: :conejo, texto: "¿Cuál debe ser la base de la dieta de un conejo?",
      opciones: [{"a", "Zanahorias y lechuga todos los días"}, {"b", "Pan y galletas"}, {"c", "Solo alimento balanceado en pellets"}, {"d", "Heno a libre disposición"}],
      correcta: "d"},
    %{id: "conejo2", tipo: :conejo, texto: "¿Qué necesita un conejo para estar sano?",
      opciones: [{"a", "Vivir siempre en una jaula pequeña"}, {"b", "Espacio para correr y saltar varias horas al día"}, {"c", "Estar solo en el balcón"}, {"d", "Baño con agua cada semana"}],
      correcta: "b"}
  ]

  @doc "Preguntas aplicables a un tipo de mascota: las generales más las propias de su tipo."
  def preguntas_para(tipo), do: Enum.filter(@preguntas, &(&1.tipo in [:general, tipo]))

  @doc "Versión pública del test (sin la respuesta correcta)."
  def publicas(tipo) do
    for p <- preguntas_para(tipo) do
      %{id: p.id, texto: p.texto, opciones: for({clave, texto} <- p.opciones, do: %{clave: clave, texto: texto})}
    end
  end

  @doc "Extrae las respuestas (campos `q_<id>`) de los parámetros del formulario."
  def respuestas_desde_params(params), do: for({"q_" <> id, valor} <- params, into: %{}, do: {id, valor})

  @doc "¿Contestó todas las preguntas aplicables?"
  def completo?(respuestas, tipo), do: Enum.all?(preguntas_para(tipo), &Map.has_key?(respuestas, &1.id))

  @doc "Califica el test. Devuelve aciertos, porcentaje y el detalle por pregunta (para el administrador)."
  def calificar(respuestas, tipo) do
    detalle =
      for p <- preguntas_para(tipo) do
        elegida = Map.get(respuestas, p.id)
        %{
          pregunta: p.texto,
          respuesta: texto_opcion(p, elegida) || "Sin responder",
          correcta: texto_opcion(p, p.correcta),
          acierto: elegida == p.correcta
        }
      end

    correctas = Enum.count(detalle, & &1.acierto)
    total = length(detalle)
    %{correctas: correctas, total: total, porcentaje: if(total == 0, do: 0, else: round(correctas * 100 / total)), detalle: detalle}
  end

  defp texto_opcion(pregunta, clave) do
    case List.keyfind(pregunta.opciones, clave, 0) do
      {_, texto} -> texto
      nil -> nil
    end
  end
end
