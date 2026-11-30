defmodule Adopcion.Application do
  @moduledoc "Árbol de supervisión: almacén, sesiones, supervisor de tareas y servidor web."
  use Application

  # Al correr `mix test` no se levanta el servidor ni se toca el disco: solo se prueban funciones puras.
  @en_pruebas Mix.env() == :test

  @impl true
  def start(_tipo, _args) do
    puerto = "PORT" |> System.get_env("4000") |> String.to_integer()

    hijos =
      if @en_pruebas do
        []
      else
        [Adopcion.Almacen, Adopcion.Sesiones, {Task.Supervisor, name: Adopcion.TareaSup}, {Adopcion.Servidor, puerto}]
      end

    Supervisor.start_link(hijos, strategy: :one_for_one, name: Adopcion.Supervisor)
  end
end
