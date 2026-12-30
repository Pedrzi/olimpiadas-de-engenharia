defmodule AresWeb.AppLive.Profile do
  use AresWeb, :app_view

  on_mount {AresWeb.UserAuth, :require_authenticated}

  alias Ares.Accounts
  alias Ares.Accounts.User
  alias Ares.Teams
  alias AresWeb.Components.CVUploader
  import AresWeb.Components.QrCode

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    team =
      if user.team_id do
        Teams.get_team!(user.team_id)
      else
        nil
      end

    changeset = Accounts.change_user(%User{}, %{}, validate_unique: false)

    {:ok,
     socket
     |> assign(user: Map.put(user, :team, team))
     |> assign(:current_path, "/app/profile")
     |> assign_form(changeset)
     |> assign(:rgpd_accepted, false)
     |> allow_upload(:cv,
       accept: ~w(.pdf),
       max_entries: 1,
       max_file_size: 5_000_000,
       auto_upload: true
     )}
  end

  def handle_event("remove-cv", _params, socket) do
    user = socket.assigns.user

    case Accounts.update_user_cv(user, %{"cv" => nil}) do
      {:ok, %Accounts.User{} = updated_user} ->
        {:noreply,
         socket
         |> assign(user: updated_user)
         |> put_flash(:info, gettext("CV removido."))}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, gettext("Não foi possível remover o CV."))}
    end
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :cv, ref)}
  end

  @impl true
  def handle_event("validate", params, socket) do
    {:noreply, assign(socket, :rgpd_accepted, params["rgpd_accepted"] == "true")}
  end

  def handle_event("save", params, socket) do
    upload = socket.assigns.uploads.cv

    cond do
      params["rgpd_accepted"] != "true" ->
        {:noreply,
         put_flash(socket, :error, gettext("Aceita a autorização RGPD antes de guardar o CV."))}

      upload.entries == [] ->
        {:noreply, put_flash(socket, :error, gettext("Seleciona primeiro um ficheiro PDF."))}

      not cv_valid?(upload) ->
        {:noreply,
         put_flash(socket, :error, gettext("O CV tem de ser um PDF com 5 MB no máximo."))}

      cv_uploading?(upload) ->
        {:noreply,
         put_flash(
           socket,
           :error,
           gettext("O carregamento do CV ainda está em curso. Por favor aguarda.")
         )}

      true ->
        save_cv(socket)
    end
  end

  defp save_cv(socket) do
    user = socket.assigns.user

    results =
      consume_uploaded_entries(socket, :cv, fn %{path: path}, entry ->
        {:ok,
         Accounts.update_user_cv(user, %{
           "cv" => %Plug.Upload{
             content_type: entry.client_type,
             filename: entry.client_name,
             path: path
           }
         })}
      end)

    case results do
      [{:ok, %User{} = updated_user}] ->
        {:noreply,
         socket
         |> assign(user: updated_user, rgpd_accepted: false)
         |> put_flash(:info, gettext("CV carregado com sucesso."))}

      _ ->
        {:noreply,
         put_flash(socket, :error, gettext("Não foi possível guardar o CV. Tenta novamente."))}
    end
  end

  defp cv_ready?(upload),
    do: upload.entries != [] and cv_valid?(upload) and not cv_uploading?(upload)

  defp cv_uploading?(upload), do: Enum.any?(upload.entries, &(&1.progress < 100))

  defp cv_valid?(upload) do
    upload_errors(upload) == [] and
      Enum.all?(upload.entries, &(upload_errors(upload, &1) == []))
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    form = to_form(changeset, as: "user")
    assign(socket, form: form)
  end
end
