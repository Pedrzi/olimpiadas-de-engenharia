defmodule AresWeb.StaffLive.Index do
  @moduledoc """
  Staff bench screen for debiting Olímpicos and managing tool checkouts/returns.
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
    {:ok, reset_state(socket)}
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
     |> assign(:tool_step, :scan_tool)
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
      |> assign(:tool_step, if(mode == :tools, do: :scan_tool, else: nil))
      |> push_event("qr_scanner_reset", %{})

    {:noreply, socket}
  end

  def handle_event("qr_scanned", %{"code" => code}, %{assigns: %{mode: :debit}} = socket) do
    case decode_participant(code) do
      {:ok, user, team} ->
        {:noreply,
         socket
         |> assign(:scanned_user, user)
         |> assign(:scanned_team, team)
         |> put_flash(:info, "Participante identificado: #{user.name}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, format_scan_error(reason))
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event(
        "qr_scanned",
        %{"code" => code},
        %{assigns: %{mode: :tools, tool_step: :scan_tool}} = socket
      ) do
    case QrCodes.decode_qr(code) do
      {:ok, {:tool, %{tool_id: tool_id}}} ->
        {:noreply,
         socket
         |> assign(:scanned_tool_id, to_string(tool_id))
         |> assign(:tool_step, :scan_participant)
         |> put_flash(:info, "Ferramenta lida (#{tool_id}). Agora lê o QR do aluno.")
         |> push_event("qr_scanner_reset", %{})}

      {:ok, {:raw, raw_id}} ->
        {:noreply,
         socket
         |> assign(:scanned_tool_id, raw_id)
         |> assign(:tool_step, :scan_participant)
         |> put_flash(:info, "Ferramenta lida (#{raw_id}). Agora lê o QR do aluno.")
         |> push_event("qr_scanner_reset", %{})}

      {:ok, _other} ->
        {:noreply,
         socket
         |> put_flash(:error, "Esse QR não pertence a uma ferramenta.")
         |> push_event("qr_scanner_reset", %{})}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, format_scan_error(reason))
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event(
        "qr_scanned",
        %{"code" => code},
        %{assigns: %{mode: :tools, tool_step: :scan_participant}} = socket
      ) do
    case decode_participant(code) do
      {:ok, user, team} ->
        {:noreply,
         socket
         |> assign(:scanned_user, user)
         |> assign(:scanned_team, team)
         |> assign(:tool_step, :ready)
         |> put_flash(:info, "Aluno identificado: #{user.name}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, format_scan_error(reason))
         |> push_event("qr_scanner_reset", %{})}
    end
  end

  def handle_event(
        "confirm_debit",
        %{"debit" => %{"valor" => valor_str, "descricao" => desc}},
        socket
      ) do
    team = socket.assigns.scanned_team
    descricao = String.trim(desc)

    with {valor, ""} when valor > 0 <- Integer.parse(String.trim(valor_str)),
         true <- descricao != "",
         %Team{} <- team do
      case apply_team_debit(team, valor, descricao) do
        {:ok, message} ->
          {:noreply,
           socket
           |> reset_state()
           |> assign(:mode, :debit)
           |> put_flash(:info, message)
           |> push_event("qr_scanner_reset", %{})}

        {:error, message} ->
          {:noreply, put_flash(socket, :error, message)}
      end
    else
      nil ->
        {:noreply, put_flash(socket, :error, "O participante não pertence a nenhuma equipa.")}

      false ->
        {:noreply, put_flash(socket, :error, "Indica uma descrição válida (ex.: 25 - Arduíno).")}

      _ ->
        {:noreply,
         put_flash(socket, :error, "O valor em Olímpicos tem de ser um número inteiro positivo.")}
    end
  end

  def handle_event("confirm_tool_action", _params, socket) do
    tool_id = socket.assigns.scanned_tool_id
    user = socket.assigns.scanned_user
    team = socket.assigns.scanned_team

    if tool_id && user do
      team_label = if team, do: team.name, else: "Sem equipa"

      {:noreply,
       socket
       |> reset_state()
       |> assign(:mode, :tools)
       |> assign(:tool_step, :scan_tool)
       |> put_flash(
         :info,
         "Validação pronta: ferramenta #{tool_id} para #{user.name} (#{team_label}). Falta ligar às tabelas tools/tool_loans."
       )
       |> push_event("qr_scanner_reset", %{})}
    else
      {:noreply, put_flash(socket, :error, "Lê primeiro a ferramenta e o aluno.")}
    end
  end

  defp reset_state(socket) do
    socket
    |> assign(:mode, nil)
    |> assign(:tool_step, nil)
    |> assign(:scanned_user, nil)
    |> assign(:scanned_team, nil)
    |> assign(:scanned_tool_id, nil)
    |> assign(:debit_form, to_form(%{"valor" => "", "descricao" => ""}, as: :debit))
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

  # Persists the debit once the `transactions` table and `teams.saldo_olimpicos`
  # column are added to the database schema.
  defp apply_team_debit(%Team{} = team, valor, descricao) do
    {:ok,
     "Validação OK para #{team.name}: -#{valor} Olímpicos (#{descricao}). Aguarda criação da tabela transactions."}
  end

  defp format_scan_error(:empty), do: "O código não pode estar vazio."
  defp format_scan_error(:not_participant), do: "Esse QR Code não pertence a um participante."
  defp format_scan_error(:not_found), do: "Participante não encontrado na base de dados."
  defp format_scan_error(_), do: "Código QR inválido."
end
