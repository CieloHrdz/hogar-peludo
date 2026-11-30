defmodule Adopcion.Sesiones do
  @moduledoc "Sesiones en memoria: token aleatorio (cookie `sid`) -> id de usuario."
  use Agent

  def start_link(_opciones), do: Agent.start_link(fn -> %{} end, name: __MODULE__)

  def crear(usuario_id) do
    token = :crypto.strong_rand_bytes(24) |> Base.url_encode64(padding: false)
    Agent.update(__MODULE__, &Map.put(&1, token, usuario_id))
    token
  end

  def usuario_id(nil), do: nil
  def usuario_id(token), do: Agent.get(__MODULE__, &Map.get(&1, token))

  def cerrar(nil), do: :ok
  def cerrar(token), do: Agent.update(__MODULE__, &Map.delete(&1, token))
end
