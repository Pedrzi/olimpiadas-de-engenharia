defmodule Ares.Repo.Seeds.Materials do
  @moduledoc false
  alias Ares.Materials

  def run do
    case Materials.list_materials() do
      [] ->
        seed_materials()

      _ ->
        Mix.shell().error("Found materials, aborting seeding materials.")
    end
  end

  defp seed_materials do
    for attrs <- materials() do
      case Materials.create_material(attrs) do
        {:ok, material} ->
          Mix.shell().info("Created material #{material.name}")

        {:error, changeset} ->
          Mix.shell().error("Error creating material: " <> Kernel.inspect(changeset.errors))
      end
    end
  end

  # Sample data for development. Replace with the real catalogue.
  defp materials do
    [
      %{name: "Resistências (pack)", price: 2, stock: 50},
      %{name: "LEDs (pack)", price: 2, stock: 50},
      %{name: "Fio de cobre (1 m)", price: 1, stock: 100},
      %{name: "Placa de prototipagem", price: 6, stock: 20}
    ]
  end
end

Ares.Repo.Seeds.Materials.run()
