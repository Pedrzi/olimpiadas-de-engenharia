defmodule AresWeb.StaffLive.Index do
  @moduledoc """
  Staff bench screen for debiting Olímpicos (material sales) and managing tool checkouts/returns.
  """
  use AresWeb, :app_view

  on_mount {AresWeb.UserAuth, :require_staff}

  import AresWeb.Components.QrCode

  alias Ares.Accounts.User
  alias Ares.QrCodes
  alias Ares.Repo
  alias Ares.Teams.Team

  @impl true
  def mount(_params, _session, socket) do
    current_user = socket.assigns.current_scope.user

    {:ok,
     socket
     |> assign(:current_user, current_user)
     |> assign(:current_path, "/staff")
     |> assign(:materials, mock_materials())
     |> assign(:recent_sales, [])
     |> assign(:tools, mock_tools())
     |> assign(:active_loans, [])
     |> reset_state()}
  end

  @impl true
  def handle_event("select_mode", %{"mode" => "debit"}, socket) do
    {:noreply,
     socket
     |> reset_state()
     |> assign(:mode, :debit)
     |> push_event("qr_scanner_reset", %{})}
  end

  def handle_event("select_mode", %{"mode" => "tools"}, socket) do
    {:noreply,
     socket
     |> reset_state()
     |> assign(:mode, :tools)
     |> push_event("qr_scanner_reset", %{})}
  end

  def handle_event("reset", _params, socket) do
    {:noreply,
     socket
     |> reset_state()
     |> push_event("qr_scanner_reset", %{})}
  end

  def handle_event("restart_scan", _params, socket) do
    mode = socket.assigns.mode

    socket =
      socket
      |> reset_state()
      |> assign(:mode, mode)
      |> push_event("qr_scanner_reset", %{})

    {:noreply, socket}
  end

  def handle_event("qr_scanned", %{"code" => code}, %{assigns: %{mode: mode}} = socket)
      when mode in [:debit, :tools] do
    case decode_participant(code) do
      {:ok, user, team} ->
        {:noreply,
         socket
         |> assign(:scanned_user, user)
         |> assign(:scanned_team, team)
         |> put_flash(:info, gettext("Participante identificado: %{name}", name: user.name))}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, format_scan_error(reason))
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event("confirm_debit", %{"debit" => %{"material_id" => material_id}}, socket) do
    team = socket.assigns.scanned_team
    user = socket.assigns.scanned_user

    material =
      Enum.find(socket.assigns.materials, &(&1.id == material_id and &1.stock > 0))

    cond do
      is_nil(team) ->
        {:noreply,
         put_flash(socket, :error, gettext("O participante não pertence a nenhuma equipa."))}

      is_nil(material) ->
        {:noreply,
         put_flash(socket, :error, gettext("Seleciona um material disponível em stock."))}

      true ->
        staff_id = socket.assigns.current_user.id

        # credo:disable-for-next-line
        # TODO(DB): substituir por Ecto.Multi quando o Pedro criar materials, transactions e saldo_olimpicos
        updated_materials =
          Enum.map(socket.assigns.materials, fn item ->
            if item.id == material.id, do: %{item | stock: item.stock - 1}, else: item
          end)

        sale = %{
          id: System.unique_integer([:positive]),
          material_id: material.id,
          material_name: material.name,
          price: material.price,
          user_id: user && user.id,
          user_name: user && user.name,
          team_name: team.name,
          staff_id: staff_id
        }

        {:noreply,
         socket
         |> assign(:materials, updated_materials)
         |> assign(:recent_sales, [sale | socket.assigns.recent_sales])
         |> reset_state()
         |> assign(:mode, :debit)
         |> put_flash(
           :info,
           gettext(
             "Venda registada: %{material} para %{team} (-%{price} Olímpicos). Stock restante: %{stock}.",
             material: material.name,
             team: team.name,
             price: material.price,
             stock: material.stock - 1
           )
         )
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event("confirm_tool_loan", %{"loan" => %{"tool_id" => tool_id}}, socket) do
    user = socket.assigns.scanned_user
    team = socket.assigns.scanned_team
    tool = Enum.find(socket.assigns.tools, &(&1.id == tool_id and &1.available))

    cond do
      is_nil(user) ->
        {:noreply, put_flash(socket, :error, gettext("Lê primeiro o QR Code do aluno."))}

      is_nil(tool) ->
        {:noreply, put_flash(socket, :error, gettext("Seleciona uma ferramenta disponível."))}

      true ->
        expires_at =
          DateTime.utc_now()
          |> DateTime.add(10, :minute)
          |> DateTime.truncate(:second)

        staff_id = socket.assigns.current_user.id
        team_label = if team, do: team.name, else: gettext("Sem equipa")

        # credo:disable-for-next-line
        # TODO(DB): substituir por Ecto.Multi quando o Pedro criar tools, tool_loans e saldo_olimpicos
        updated_tools =
          Enum.map(socket.assigns.tools, fn item ->
            if item.id == tool.id, do: %{item | available: false}, else: item
          end)

        loan = %{
          id: System.unique_integer([:positive]),
          tool_id: tool.id,
          tool_name: tool.name,
          price: tool.price,
          user_id: user.id,
          user_name: user.name,
          team_name: team_label,
          staff_id: staff_id,
          expires_at: expires_at
        }

        expires_at_label = Calendar.strftime(expires_at, "%H:%M:%S UTC")

        {:noreply,
         socket
         |> assign(:tools, updated_tools)
         |> assign(:active_loans, [loan | socket.assigns.active_loans])
         |> reset_state()
         |> assign(:mode, :tools)
         |> put_flash(
           :info,
           gettext(
             "Empréstimo registado: %{tool} para %{user} (-%{price} Olímpicos). Expira às %{expires_at}.",
             tool: tool.name,
             user: user.name,
             price: tool.price,
             expires_at: expires_at_label
           )
         )
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event("return_tool", %{"loan-id" => loan_id_str}, socket) do
    with {loan_id, ""} <- Integer.parse(loan_id_str),
         %{} = loan <- Enum.find(socket.assigns.active_loans, &(&1.id == loan_id)) do
      # credo:disable-for-next-line
      # TODO(DB): substituir por Ecto.Multi quando o Pedro criar tools e tool_loans
      updated_loans = Enum.reject(socket.assigns.active_loans, &(&1.id == loan.id))

      updated_tools =
        Enum.map(socket.assigns.tools, fn item ->
          if item.id == loan.tool_id, do: %{item | available: true}, else: item
        end)

      {:noreply,
       socket
       |> assign(:active_loans, updated_loans)
       |> assign(:tools, updated_tools)
       |> put_flash(
         :info,
         gettext(
           "Ferramenta devolvida: %{tool} (%{user}).",
           tool: loan.tool_name,
           user: loan.user_name
         )
       )}
    else
      _ ->
        {:noreply, put_flash(socket, :error, gettext("Empréstimo não encontrado."))}
    end
  end

  defp available_materials(materials), do: Enum.filter(materials, &(&1.stock > 0))

  defp available_tools(tools), do: Enum.filter(tools, & &1.available)

  defp mock_materials do
    # credo:disable-for-next-line
    # TODO(DB): substituir por query à tabela materials quando o Pedro criar as migrações
    [
      %{id: "mat-1", name: "Kit Arduíno Uno + Cabo USB", price: 25, stock: 6},
      %{id: "mat-2", name: "Pack de Jumpers (20 un.)", price: 5, stock: 12},
      %{id: "mat-3", name: "Pack de Resistências (50 un.)", price: 3, stock: 8},
      %{id: "mat-4", name: "Sensor Ultrassónico HC-SR04", price: 8, stock: 0}
    ]
  end

  defp mock_tools do
    # credo:disable-for-next-line
    # TODO(DB): substituir por Ecto.Multi quando o Pedro criar tools, tool_loans e saldo_olimpicos
    [
      %{id: "tool-1", name: "Multímetro Digital", price: 5, available: true},
      %{id: "tool-2", name: "Estação de Soldadura + Estanho", price: 10, available: false},
      %{id: "tool-3", name: "Pistola de Cola Quente", price: 5, available: true},
      %{id: "tool-4", name: "Paquímetro Digital", price: 5, available: true},
      %{id: "tool-5", name: "Osciloscópio Portátil", price: 15, available: true}
    ]
  end

  defp reset_state(socket) do
    socket
    |> assign(:mode, nil)
    |> assign(:scanned_user, nil)
    |> assign(:scanned_team, nil)
    |> assign(:debit_form, to_form(%{"material_id" => ""}, as: :debit))
    |> assign(:tool_form, to_form(%{"tool_id" => ""}, as: :loan))
  end

  defp decode_participant(code) do
    case QrCodes.decode_qr(code) do
      {:ok, {:participant, %{user_id: user_id}}} ->
        fetch_participant(user_id)

      {:ok, _other} ->
        {:error, :not_participant}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_participant(user_id) do
    with {:ok, uuid} <- Ecto.UUID.cast(user_id),
         %User{} = user <- Repo.get(User, uuid) do
      team =
        case user.team_id do
          nil -> nil
          team_id -> Repo.get(Team, team_id)
        end

      {:ok, user, team}
    else
      _ -> {:error, :not_found}
    end
  end

  defp format_scan_error(:empty), do: gettext("O código não pode estar vazio.")

  defp format_scan_error(:not_participant),
    do: gettext("Esse QR Code não pertence a um participante.")

  defp format_scan_error(:not_found),
    do: gettext("Participante não encontrado na base de dados.")

  defp format_scan_error(_), do: gettext("Código QR inválido.")
end
