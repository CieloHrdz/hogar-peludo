defmodule AdopcionTest do
  use ExUnit.Case, async: true

  alias Adopcion.{Almacen, Ciclo, Compatibilidad, Examen, Json, Mascotas, Motor, Multipart, Viabilidad}

  defp mascota(id), do: Enum.find(Mascotas.semilla(), &(&1.id == id))

  # Perfil muy compatible con Michi (gato tranquilo, id 5, en Puebla).
  defp perfil_ideal do
    %{
      nombre: "Ana", edad: 30, ocupacion: "Diseñadora", ingresos: 25_000, vivienda: :casa_patio, regimen: :propia,
      permiso: true, ciudad: "puebla", otras_mascotas: false, ninos: false, alergias: false, familia_acuerdo: true,
      horas_solo: 6, minutos_ejercicio: 30, actividad: 2, ingreso_estable: true, presupuesto: 1500,
      presupuesto_alimentacion: 700, ahorros: 5000, experiencia: 1, acepta_seguimiento: true, horas_libres: 4, horario: :tardes
    }
  end

  defp test_perfecto, do: %{porcentaje: 100, correctas: 8, total: 8, detalle: []}

  describe "Compatibilidad (funcional, visible al adoptante)" do
    test "un perfil ideal es excelente y suma 100" do
      c = Compatibilidad.calcular(perfil_ideal(), mascota(5))
      assert c.total == 100
      assert c.nivel == "Excelente"
      assert length(c.dimensiones) == 8
    end

    test "otra ciudad baja solo la dimensión de ubicación" do
      c = Compatibilidad.calcular(%{perfil_ideal() | ciudad: "Monterrey"}, mascota(5))
      assert Enum.find(c.dimensiones, &(&1.clave == :ubicacion)).puntaje == 40
      assert c.total == 97
    end

    test "un departamento pequeño es poco compatible con un perro grande y enérgico" do
      p = %{perfil_ideal() | vivienda: :depto_pequeno, actividad: 1, minutos_ejercicio: 10, presupuesto: 500}
      assert Compatibilidad.calcular(p, mascota(1)).total < 50
    end

    test "recomendar devuelve las más compatibles de mayor a menor" do
      recs = Compatibilidad.recomendar(perfil_ideal(), Mascotas.semilla(), [5], 3)
      totales = Enum.map(recs, fn {_m, c} -> c.total end)
      assert length(recs) == 3
      assert totales == Enum.sort(totales, :desc)
      refute Enum.any?(recs, fn {m, _} -> m.id == 5 end)
    end
  end

  describe "Viabilidad (lógica + funcional, solo administrador)" do
    test "perfil ideal: se sugiere aprobar y se deduce el perfil ideal" do
      v = Viabilidad.evaluar(perfil_ideal(), mascota(5), test_perfecto())
      assert v.sugerencia == :aprobar
      assert v.porcentaje == 100
      assert v.rechazos == []
      assert Enum.any?(v.fortalezas, &String.contains?(&1, "Perfil ideal"))
    end

    test "un menor de edad se rechaza aunque lo demás sea perfecto" do
      v = Viabilidad.evaluar(%{perfil_ideal() | edad: 16}, mascota(5), test_perfecto())
      assert v.sugerencia == :rechazar
      assert Enum.any?(v.rechazos, &String.contains?(&1, "menor de edad"))
    end

    test "conflicto derivado: niños pequeños + mascota no apta para niños" do
      v = Viabilidad.evaluar(%{perfil_ideal() | ninos: true, ciudad: "Guadalajara"}, mascota(2), test_perfecto())
      assert v.sugerencia == :rechazar
      assert Enum.any?(v.traza, &String.contains?(&1, "conflicto_ninos"))
    end

    test "presupuesto justo sin fondo de emergencia es rechazo; con fondo solo es condición" do
      justo = %{perfil_ideal() | presupuesto: 800}
      sin_fondo = Viabilidad.evaluar(%{justo | ahorros: 0}, mascota(5), test_perfecto())
      con_fondo = Viabilidad.evaluar(justo, mascota(5), test_perfecto())
      assert Enum.any?(sin_fondo.rechazos, &String.contains?(&1, "riesgo económico"))
      assert con_fondo.rechazos == []
      assert Enum.any?(con_fondo.condiciones, &String.contains?(&1, "presupuesto"))
      assert con_fondo.sugerencia == :aprobar_con_condiciones
    end

    test "un resultado bajo en el test es requisito eliminatorio" do
      v = Viabilidad.evaluar(perfil_ideal(), mascota(5), %{test_perfecto() | porcentaje: 25})
      assert v.sugerencia == :rechazar
    end
  end

  describe "Motor de inferencia" do
    test "encadena derivaciones y respeta la negación por estratos" do
      reglas = [
        [%{id: :r1, si: [:a, :b], entonces: :c}, %{id: :r2, si: [:c], entonces: :d}],
        [%{id: :r3, si: [:d, {:no, :z}], entonces: {:ok, :x}}, %{id: :r4, si: [{:no, :d}], entonces: {:ok, :y}}]
      ]

      {hechos, traza} = Motor.inferir(MapSet.new([:a, :b]), reglas)
      assert MapSet.member?(hechos, :d)
      assert MapSet.member?(hechos, {:ok, :x})
      refute MapSet.member?(hechos, {:ok, :y})
      assert Enum.map(traza, & &1.id) == [:r1, :r2, :r3]
    end
  end

  describe "Examen" do
    test "califica y expone el test sin la respuesta correcta" do
      resp = %{"gen1" => "b", "gen2" => "c", "gen3" => "x"}
      c = Examen.calificar(resp, :otro)
      assert c.correctas == 2 and c.total == 6
      refute Enum.any?(Examen.publicas(:perro), &Map.has_key?(&1, :correcta))
      assert length(Examen.preguntas_para(:perro)) == 8
      refute Examen.completo?(resp, :perro)
    end
  end

  describe "Ciclo de adopción" do
    defp estado_base do
      sol = fn id, uid -> %{id: id, usuario_id: uid, mascota_id: 5, estado: :pendiente, nota: nil, fecha_papeleo: nil, auto: false, decidida: nil} end

      %{
        usuarios: %{}, mascotas: %{5 => mascota(5)},
        solicitudes: %{1 => sol.(1, 10), 2 => sol.(2, 11)},
        seq: %{usuarios: 1, mascotas: 8, solicitudes: 2}
      }
    end

    test "aceptar: fija fecha, adopta la mascota y rechaza la competencia" do
      {{:ok, s}, e} = Ciclo.decidir(estado_base(), 1, :aceptar, "¡Felicidades!", "2026-12-05T10:30")
      assert s.estado == :aceptada and s.fecha_papeleo == "2026-12-05T10:30"
      assert e.mascotas[5].estado == :adoptada
      assert e.solicitudes[2].estado == :rechazada and e.solicitudes[2].auto
    end

    test "aceptar exige una fecha válida" do
      assert {{:error, _}, _} = Ciclo.decidir(estado_base(), 1, :aceptar, nil, "mañana")
    end

    test "rechazar no toca el estado de la mascota ni de otras solicitudes" do
      {{:ok, s}, e} = Ciclo.decidir(estado_base(), 1, :rechazar, "  ", nil)
      assert s.estado == :rechazada and s.nota == nil
      assert e.mascotas[5].estado == :disponible and e.solicitudes[2].estado == :pendiente
    end

    test "una solicitud resuelta no se puede volver a decidir" do
      {{:ok, _}, e} = Ciclo.decidir(estado_base(), 1, :rechazar, nil, nil)
      assert {{:error, _}, _} = Ciclo.decidir(e, 1, :aceptar, nil, "2026-12-05T10:30")
    end

    test "no se admite solicitud duplicada ni de una mascota adoptada" do
      datos = %{usuario_id: 10, mascota_id: 5}
      assert {{:error, _}, _} = Ciclo.crear_solicitud(estado_base(), datos)
      {{:ok, _}, e} = Ciclo.decidir(estado_base(), 1, :aceptar, nil, "2026-12-05T10:30")
      assert {{:error, _}, _} = Ciclo.crear_solicitud(e, %{usuario_id: 99, mascota_id: 5})
    end

    test "siguiente_id es puro y consecutivo" do
      {id, e} = Almacen.siguiente_id(estado_base(), :solicitudes)
      assert id == 3 and e.seq.solicitudes == 3
    end
  end

  describe "Json y Multipart" do
    test "codifica y escapa" do
      assert Json.codificar(%{a: "x\"y\n", b: [1, nil, true], c: :atomo}) |> then(&(&1 =~ ~s("a":"x\\"y\\n"))) 
      assert Json.codificar([1.5, "é"]) == ~s([1.5,"é"])
    end

    test "analiza campos y archivos" do
      cuerpo =
        "--XX\r\nContent-Disposition: form-data; name=\"nombre\"\r\n\r\nToby\r\n" <>
          "--XX\r\nContent-Disposition: form-data; name=\"foto\"; filename=\"a.png\"\r\nContent-Type: image/png\r\n\r\nBIN\r\nDATA\r\n--XX--\r\n"

      {campos, archivos} = Multipart.parsear(cuerpo, "XX")
      assert campos == %{"nombre" => "Toby"}
      assert archivos["foto"] == %{nombre: "a.png", tipo: "image/png", datos: "BIN\r\nDATA"}
    end
  end
end
