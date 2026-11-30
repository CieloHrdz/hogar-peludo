defmodule Adopcion.Json do
  @moduledoc """
  Codificador JSON mínimo, sin dependencias externas.

  Solo se necesita *codificar*: el frontend envía formularios (urlencoded o
  multipart) y el backend responde siempre JSON.
  """

  # Los átomos especiales deben ir antes de la cláusula genérica de átomos.
  def codificar(nil), do: "null"
  def codificar(true), do: "true"
  def codificar(false), do: "false"
  def codificar(v) when is_atom(v), do: v |> Atom.to_string() |> codificar()
  def codificar(v) when is_binary(v), do: "\"" <> escapar(v, <<>>) <> "\""
  def codificar(v) when is_integer(v), do: Integer.to_string(v)
  def codificar(v) when is_float(v), do: v |> Float.round(2) |> Float.to_string()
  def codificar(v) when is_list(v), do: "[" <> Enum.map_join(v, ",", &codificar/1) <> "]"
  def codificar(%{__struct__: _} = s), do: s |> Map.from_struct() |> codificar()

  def codificar(v) when is_map(v) do
    "{" <> Enum.map_join(v, ",", fn {k, val} -> codificar(to_string(k)) <> ":" <> codificar(val) end) <> "}"
  end

  # Escapa carácter por carácter (a nivel de bytes; los bytes UTF-8 >= 0x80 pasan intactos).
  defp escapar(<<>>, acc), do: acc
  defp escapar(<<?", r::binary>>, acc), do: escapar(r, acc <> "\\\"")
  defp escapar(<<?\\, r::binary>>, acc), do: escapar(r, acc <> "\\\\")
  defp escapar(<<?\n, r::binary>>, acc), do: escapar(r, acc <> "\\n")
  defp escapar(<<?\r, r::binary>>, acc), do: escapar(r, acc <> "\\r")
  defp escapar(<<?\t, r::binary>>, acc), do: escapar(r, acc <> "\\t")

  defp escapar(<<c, r::binary>>, acc) when c < 0x20 do
    escapar(r, acc <> "\\u" <> String.pad_leading(Integer.to_string(c, 16), 4, "0"))
  end

  defp escapar(<<c, r::binary>>, acc), do: escapar(r, acc <> <<c>>)
end
