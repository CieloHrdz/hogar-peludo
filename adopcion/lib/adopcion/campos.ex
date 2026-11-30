defmodule Adopcion.Campos do
  @moduledoc """
  Lector genérico de formularios.

  Convierte parámetros (siempre strings) a tipos Elixir según una especificación
  `[campo: tipo]`. Solo se incluyen los campos presentes en el formulario, lo que
  permite aplicar actualizaciones parciales. Nunca se crean átomos desde la
  entrada del usuario: las opciones se validan contra una lista blanca.
  """

  def leer(params, especificacion) do
    especificacion
    |> Enum.filter(fn {clave, _tipo} -> Map.has_key?(params, Atom.to_string(clave)) end)
    |> Map.new(fn {clave, tipo} -> {clave, convertir(Map.fetch!(params, Atom.to_string(clave)), tipo)} end)
    # Una opción fuera de la lista blanca devuelve nil y simplemente se descarta.
    |> Map.reject(fn {_clave, valor} -> is_nil(valor) end)
  end

  def convertir(valor, :texto), do: valor |> to_string() |> String.trim() |> String.slice(0, 600)

  def convertir(valor, :int) do
    case Integer.parse(to_string(valor)) do
      {n, _} when n >= 0 -> min(n, 10_000_000)
      _ -> 0
    end
  end

  def convertir(valor, {:rango, minimo, maximo}) do
    valor |> convertir(:int) |> max(minimo) |> min(maximo)
  end

  def convertir(valor, :bool), do: to_string(valor) in ["si", "true", "on", "1"]

  def convertir(valor, {:op, permitidos}) do
    Enum.find(permitidos, &(Atom.to_string(&1) == to_string(valor)))
  end

  # Lista separada por comas (por ejemplo, etiquetas de comportamiento).
  def convertir(valor, :lista) do
    valor
    |> to_string()
    |> String.split(",")
    |> Enum.map(&(&1 |> String.trim() |> String.slice(0, 40)))
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(8)
  end
end
