defmodule AresWeb.AppLive.Tools do
  use AresWeb, :app_view

  on_mount {AresWeb.UserAuth, :require_team}

  @impl true
  def mount(_params, _session, socket) do
    # Empréstimo de teste iniciado há 2 min (countdown de 10 min = 600 s)
    started_at_demo =
      DateTime.utc_now()
      |> DateTime.add(-120, :second)
      |> DateTime.truncate(:second)
      |> DateTime.to_iso8601()

    emprestimos_ativos = [
      %{
        id: 1,
        nome: "Estação de Soldadura + Estanho",
        started_at: started_at_demo,
        duration_seconds: 600
      }
    ]

    #dados de teste até ligar às tabelas reais
    ferramentas = [
      %{
        id: 1,
        nome: "Multímetro Digital",
        categoria: "Medição",
        estado: :disponivel,
        instrucoes:
          "1. Seleciona a grandeza e a escala adequadas antes de encostar as pontas de prova.\n2. Nunca meças resistência ou continuidade com o circuito ligado à corrente.\n3. Desliga o seletor no final da utilização."
      },
      %{
        id: 2,
        nome: "Estação de Soldadura + Estanho",
        categoria: "Eletrónica",
        estado: :em_uso,
        instrucoes:
          "1. Usa óculos de proteção e trabalha numa zona ventilada.\n2. Pousa sempre o ferro no suporte metálico quando não estiveres a soldar.\n3. Não toques na ponta (atinge 350°C) e desliga a estação antes de devolver."
      },
      %{
        id: 3,
        nome: "Pistola de Cola Quente",
        categoria: "Montagem",
        estado: :disponivel,
        instrucoes:
          "1. Apoia a pistola no suporte próprio enquanto aquece.\n2. Evita o contacto direto da cola fundida com a pele.\n3. Desliga da tomada assim que terminares."
      },
      %{
        id: 4,
        nome: "Paquímetro Digital",
        categoria: "Medição",
        estado: :disponivel,
        instrucoes:
          "1. Limpa as faces de medição antes de ligar.\n2. Prime ZERO com as maxilas fechadas para calibrar.\n3. Guarda na caixa protetora após o uso."
      }
    ]

    materiais = [
      %{id: 1, nome: "Kit Arduíno Uno + Cabo USB", preco: 25, stock: 6},
      %{id: 2, nome: "Sensor Ultrassónico HC-SR04", preco: 8, stock: 0},
      %{id: 3, nome: "Pack de Jumpers (20 un.)", preco: 5, stock: 12},
      %{id: 4, nome: "Servo Motor SG90", preco: 10, stock: 0}
    ]

    {:ok,
     assign(socket,
       current_path: "/app/ferramentas",
       emprestimos_ativos: emprestimos_ativos,
       ferramentas: ferramentas,
       materiais: materiais,
       selected_tool: nil
     )}
  end

  @impl true
  def handle_event("open_instructions", %{"id" => id}, socket) do
    tool_id = String.to_integer(id)
    tool = Enum.find(socket.assigns.ferramentas, &(&1.id == tool_id))
    {:noreply, assign(socket, selected_tool: tool)}
  end

  def handle_event("close_instructions", _params, socket) do
    {:noreply, assign(socket, selected_tool: nil)}
  end
end

