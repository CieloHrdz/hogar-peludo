defmodule Adopcion.Multipart do
  @moduledoc """
  Analizador mínimo de `multipart/form-data` (formularios con subida de fotos).

  Devuelve `{campos, archivos}`: los campos de texto como `%{"nombre" => "valor"}`
  y los archivos como `%{"foto" => %{nombre: _, tipo: _, datos: binario}}`.
  """

  def parsear(cuerpo, limite) do
    partes =
      cuerpo
      |> :binary.split("--" <> limite, [:global])
      |> Enum.drop(1)
      |> Enum.map(&quitar_salto_inicial/1)
      |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "--")))
      |> Enum.map(&parsear_parte/1)
      |> Enum.reject(&is_nil/1)

    campos = for {:campo, nombre, valor} <- partes, into: %{}, do: {nombre, valor}
    archivos = for {:archivo, nombre, archivo} <- partes, into: %{}, do: {nombre, archivo}
    {campos, archivos}
  end

  defp quitar_salto_inicial("\r\n" <> resto), do: resto
  defp quitar_salto_inicial(resto), do: resto

  defp parsear_parte(parte) do
    with [cabecera, contenido] <- :binary.split(parte, "\r\n\r\n"),
         [_ | _] = [nombre | _] <- Regex.run(~r/name="([^"]*)"/, cabecera, capture: :all_but_first) do
      # El contenido termina con el salto de línea que precede al siguiente delimitador.
      datos = binary_part(contenido, 0, max(byte_size(contenido) - 2, 0))

      case Regex.run(~r/filename="([^"]*)"/, cabecera, capture: :all_but_first) do
        [archivo] when archivo != "" ->
          tipo =
            case Regex.run(~r/content-type:\s*([^\r\n]+)/i, cabecera, capture: :all_but_first) do
              [t] -> String.trim(t)
              _ -> "application/octet-stream"
            end

          {:archivo, nombre, %{nombre: archivo, tipo: tipo, datos: datos}}

        # Campo de archivo enviado vacío (sin foto seleccionada): se ignora.
        [""] -> nil
        _ -> {:campo, nombre, datos}
      end
    else
      _ -> nil
    end
  end
end
