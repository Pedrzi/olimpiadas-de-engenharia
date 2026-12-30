defmodule AresWeb.AppLive.Team do
  use AresWeb, :app_view

  on_mount {AresWeb.UserAuth, :require_team}

  alias Ares.Accounts
  alias Ares.Accounts.User
  import AresWeb.Components.QrCode

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user

    user =
      case Map.get(user, :team) do
        %Ecto.Association.NotLoaded{} -> Ares.Repo.preload(user, team: :members)
        _ -> user
      end

    # Dados de teste até ligar às tabelas reais
    saldo_olimpicos = 130
    desafio = "Desafio #2 — Mobilidade Sustentável no Campus"

    raw_movimentos = [
      %{
        id: 1,
        tipo: :entrada,
        valor: 50,
        descricao: "Visita à banca — Empresa Exemplo",
        data: "Hoje, 14:30"
      },
      %{
        id: 2,
        tipo: :saida,
        valor: 20,
        descricao: "Banca de Materiais — Kit Arduíno",
        data: "Hoje, 13:15"
      },
      %{
        id: 3,
        tipo: :entrada,
        valor: 100,
        descricao: "Orçamento inicial da equipa",
        data: "Hoje, 10:00"
      }
    ]

    movimentos = Enum.map(raw_movimentos, &sanitize_movement/1)

    {:ok,
     socket
     |> assign(
       user: user,
       current_path: "/app/equipa",
       saldo_olimpicos: saldo_olimpicos,
       desafio: desafio,
       movimentos: movimentos,
       rgpd_accepted: false,
       cv_uploading: false,
       cv_upload_error: nil
     )
     |> allow_upload(:cv,
       accept: ~w(.pdf),
       max_entries: 1,
       max_file_size: 5_000_000,
       auto_upload: true,
       progress: &handle_progress/3
     )}
  end

  @impl true
  def handle_event("validate_cv", params, socket) do
    rgpd_accepted = params["rgpd_accepted"] == "true"
    errors = upload_errors(socket.assigns.uploads.cv)

    {:noreply,
     socket
     |> assign(:rgpd_accepted, rgpd_accepted)
     |> assign(:cv_upload_error, if(errors == [], do: nil, else: errors))}
  end

  @impl true
  def handle_event("cancel_cv", %{"ref" => ref}, socket) do
    {:noreply,
     socket
     |> cancel_upload(:cv, ref)
     |> assign(:cv_upload_error, nil)}
  end

  @impl true
  def handle_event("remove_cv", _params, socket) do
    user = socket.assigns.user
    team = user.team

    case Accounts.update_user_cv(user, %{"cv" => nil}) do
      {:ok, %User{} = updated_user} ->
        {:noreply,
         socket
         |> assign(user: Map.put(updated_user, :team, team), rgpd_accepted: false)
         |> put_flash(:info, "CV removido.")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Não foi possível remover o CV.")}
    end
  end

  @impl true
  def handle_event("save_cv", params, socket) do
    user = socket.assigns.user
    team = user.team
    rgpd_accepted = params["rgpd_accepted"] == "true" || socket.assigns.rgpd_accepted

    cond do
      !rgpd_accepted ->
        {:noreply,
         put_flash(socket, :error, "Aceita a autorização RGPD antes de guardar o CV.")}

      socket.assigns.cv_uploading ->
        {:noreply, put_flash(socket, :error, "O ficheiro ainda está a carregar. Aguarda um momento.")}

      socket.assigns.uploads.cv.entries == [] ->
        {:noreply, put_flash(socket, :error, "Seleciona primeiro um ficheiro PDF.")}

      true ->
        case consume_pdf_data(socket, user) do
          {:ok, %User{} = updated_user} ->
            {:noreply,
             socket
             |> assign(user: Map.put(updated_user, :team, team))
             |> put_flash(:info, "CV submetido com sucesso!")}

          {:error, _reason} ->
            {:noreply, put_flash(socket, :error, "Erro ao guardar o CV. Tenta novamente.")}
        end
    end
  end

  def handle_progress(:cv, entry, socket) do
    uploading = entry.progress < 100
    errors = upload_errors(socket.assigns.uploads.cv)

    {:noreply,
     socket
     |> assign(:cv_uploading, uploading)
     |> assign(:cv_upload_error, if(errors == [], do: nil, else: errors))}
  end

  defp consume_pdf_data(socket, user) do
    result =
      consume_uploaded_entries(socket, :cv, fn %{path: path}, entry ->
        Accounts.update_user_cv(user, %{
          "cv" => %Plug.Upload{
            content_type: entry.client_type,
            filename: entry.client_name,
            path: path
          }
        })
      end)

    case result do
      [%User{} = updated_user] -> {:ok, updated_user}
      [error: reason] -> {:error, reason}
      [] -> {:error, :no_file}
      other -> {:error, other}
    end
  end

  # Mantém apenas os campos visíveis para os participantes (nunca expõe o nome do staff)
  defp sanitize_movement(mov) do
    %{
      id: mov.id,
      tipo: mov.tipo,
      valor: mov.valor,
      descricao: mov.descricao,
      data: mov.data
    }
  end

  defp upload_error_to_string(:too_large), do: "O ficheiro ultrapassa o limite de 5 MB."
  defp upload_error_to_string(:not_accepted), do: "Apenas são aceites ficheiros em formato PDF."
  defp upload_error_to_string(:too_many_files), do: "Só podes carregar 1 ficheiro PDF."
  defp upload_error_to_string(_), do: "Não foi possível validar o ficheiro."
end
