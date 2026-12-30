defmodule AresWeb.UserLive.Registration do
  use AresWeb, :app_view

  alias Ares.Accounts
  alias Ares.Accounts.User
  alias Ares.Courses
  alias Ares.Event

  @impl true
  def mount(_params, _session, %{assigns: %{current_scope: %{user: user}}} = socket)
      when not is_nil(user) do
    {:ok, redirect(socket, to: AresWeb.UserAuth.signed_in_path(socket))}
  end

  def mount(_params, _session, socket) do
    if Event.registrations_open?() do
      {:ok,
       socket
       |> assign(:course, nil)
       |> assign(:course_query, "")
       |> assign(:courses, Courses.list())
       |> assign_form(Accounts.change_visitor(%User{}))}
    else
      {:ok, redirect(socket, to: "/log-in")}
    end
  end

  @impl true
  def handle_event("validate", %{"user" => user_params} = params, socket) do
    query = Map.get(params, "course_query", "")
    changeset = Accounts.change_visitor(%User{}, user_params)

    {:noreply,
     socket
     |> assign(:course_query, query)
     |> assign(:courses, Courses.search(query))
     |> assign_form(Map.put(changeset, :action, :validate))}
  end

  def handle_event("pick_course", %{"course" => course}, socket) do
    {:noreply, socket |> assign(:course, course) |> put_course(course)}
  end

  def handle_event("clear_course", _params, socket) do
    {:noreply,
     socket
     |> assign(:course, nil)
     |> assign(:course_query, "")
     |> assign(:courses, Courses.list())
     |> put_course("")}
  end

  def handle_event("save", %{"user" => user_params}, socket) do
    if Event.registrations_open?() do
      case Accounts.register_visitor(user_params) do
        {:ok, user} ->
          Accounts.deliver_login_instructions(user, &url(~p"/log-in/#{&1}"))

          {:noreply,
           socket
           |> put_flash(
             :info,
             gettext("Enviámos um email para %{email}. Abre o link para entrares na app.",
               email: user.email
             )
           )
           |> push_navigate(to: ~p"/log-in")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign_form(socket, changeset)}
      end
    else
      {:noreply,
       socket
       |> put_flash(:error, gettext("As inscrições estão fechadas."))
       |> assign_form(Accounts.change_visitor(%User{}, user_params))}
    end
  end

  # Keeps what was already typed in the other fields.
  defp put_course(socket, course) do
    params = Map.put(socket.assigns.form.params, "course", course)
    assign_form(socket, Accounts.change_visitor(%User{}, params))
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, form: to_form(changeset, as: "user"))
  end

  # The course is a hidden field, so its error only makes sense after trying to submit.
  defp course_errors(%{source: %{action: :insert}} = form) do
    Enum.map(form[:course].errors, &translate_error/1)
  end

  defp course_errors(_form), do: []
end
