defmodule Ares.Repo.Seeds.Tools do
  @moduledoc false
  alias Ares.Tools

  def run do
    case Tools.list_tools() do
      [] ->
        seed_tools()

      _ ->
        Mix.shell().error("Found tools, aborting seeding tools.")
    end
  end

  defp seed_tools do
    for attrs <- tools() do
      case Tools.create_tool(attrs) do
        {:ok, tool} ->
          Mix.shell().info("Created tool #{tool.name}")

        {:error, changeset} ->
          Mix.shell().error("Error creating tool: " <> Kernel.inspect(changeset.errors))
      end
    end
  end

  # Sample data for development. Replace with the real catalogue.
  defp tools do
    [
      %{
        name: "Multímetro Digital",
        category: "Medição",
        price: 5,
        stock: 3,
        instructions:
          "1. Seleciona a grandeza e a escala adequadas antes de encostar as pontas de prova.\n2. Nunca meças resistência ou continuidade com o circuito ligado à corrente.\n3. Desliga o seletor no final da utilização."
      },
      %{
        name: "Estação de Soldadura",
        category: "Eletrónica",
        price: 10,
        stock: 3,
        instructions:
          "1. Usa óculos de proteção e trabalha numa zona ventilada.\n2. Pousa sempre o ferro no suporte metálico quando não estiveres a soldar.\n3. Não toques na ponta e desliga a estação antes de devolver."
      },
      %{
        name: "Pistola de Cola Quente",
        category: "Montagem",
        price: 5,
        stock: 3,
        buyable: true,
        purchase_price: 25,
        instructions:
          "1. Apoia a pistola no suporte próprio enquanto aquece.\n2. Evita o contacto direto da cola fundida com a pele.\n3. Desliga da tomada assim que terminares."
      },
      %{
        name: "Paquímetro Digital",
        category: "Medição",
        price: 5,
        stock: 3,
        instructions:
          "1. Limpa as faces de medição antes de ligar.\n2. Prime ZERO com as maxilas fechadas para calibrar.\n3. Guarda na caixa protetora após o uso."
      }
    ]
  end
end

Ares.Repo.Seeds.Tools.run()
