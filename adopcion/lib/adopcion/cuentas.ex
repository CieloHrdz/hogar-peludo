defmodule Adopcion.Cuentas do
  @moduledoc "Registro e inicio de sesión de usuarios (adoptantes) y administrador."

  alias Adopcion.{Almacen, Perfil}

  @correo ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/

  # Valores por defecto para los campos del registro que la persona deje vacíos.
  @defecto %{
    ocupacion: "", ingresos: 0, vivienda: :depto_pequeno, otras_mascotas: false,
    horas_fuera: 8, horas_libres: 3, horario: :flexible
  }

  @doc "Crea la cuenta de administrador inicial (id 1)."
  def nuevo_admin(correo, clave) do
    %{id: 1, rol: :admin, email: correo, nombre: "Administrador"} |> Map.merge(credenciales(clave))
  end

  @doc "Registra a un adoptante. Devuelve `{:ok, usuario}` o `{:error, mensaje}`."
  def registrar(params) do
    datos = Map.merge(@defecto, Perfil.leer_registro(params))
    correo = params |> Map.get("email", "") |> String.trim() |> String.downcase()
    clave = Map.get(params, "password", "")

    cond do
      Map.get(datos, :nombre, "") == "" -> {:error, "Escribe tu nombre."}
      not Regex.match?(@correo, correo) -> {:error, "Escribe un correo válido."}
      String.length(clave) < 6 -> {:error, "La contraseña debe tener al menos 6 caracteres."}
      Map.get(datos, :edad, 0) < 1 -> {:error, "Indica tu edad."}
      Map.get(datos, :ciudad, "") == "" -> {:error, "Indica tu ciudad."}
      true -> crear(datos, correo, clave)
    end
  end

  defp crear(datos, correo, clave) do
    Almacen.transaccion(fn estado ->
      if Enum.any?(Map.values(estado.usuarios), &(&1.email == correo)) do
        {{:error, "Ya existe una cuenta con ese correo."}, estado}
      else
        {id, estado} = Almacen.siguiente_id(estado, :usuarios)
        usuario = datos |> Map.merge(%{id: id, rol: :adoptante, email: correo}) |> Map.merge(credenciales(clave))
        {{:ok, usuario}, put_in(estado, [:usuarios, id], usuario)}
      end
    end)
  end

  @doc "Valida correo y contraseña. Devuelve `{:ok, usuario}` o `{:error, mensaje}`."
  def entrar(correo, clave) do
    correo = correo |> to_string() |> String.trim() |> String.downcase()
    usuario = Almacen.leer(&Enum.find(Map.values(&1.usuarios), fn u -> u.email == correo end))

    if usuario && iguales?(usuario.hash, calcular_hash(usuario.sal, to_string(clave))) do
      {:ok, usuario}
    else
      # Mismo mensaje para correo inexistente o contraseña incorrecta.
      {:error, "Correo o contraseña incorrectos."}
    end
  end

  # --- Contraseñas: sal aleatoria + SHA-256 iterado ---
  defp credenciales(clave) do
    sal = :crypto.strong_rand_bytes(16) |> Base.encode16()
    %{sal: sal, hash: calcular_hash(sal, clave)}
  end

  defp calcular_hash(sal, clave) do
    1..20_000
    |> Enum.reduce(sal <> clave, fn _, acc -> :crypto.hash(:sha256, acc) end)
    |> Base.encode16()
  end

  # Comparación en tiempo constante (evita ataques por tiempo de respuesta).
  defp iguales?(a, b) when byte_size(a) == byte_size(b) do
    import Bitwise
    a |> :binary.bin_to_list() |> Enum.zip(:binary.bin_to_list(b)) |> Enum.reduce(0, fn {x, y}, acc -> acc ||| bxor(x, y) end) == 0
  end

  defp iguales?(_a, _b), do: false
end
