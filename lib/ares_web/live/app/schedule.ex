defmodule AresWeb.AppLive.Schedule do
  use AresWeb, :app_view

  on_mount {AresWeb.UserAuth, :require_authenticated}

  alias Ares.Schedule

  @weekdays ~w(Seg Ter Qua Qui Sex Sáb Dom)
  @months ~w(jan fev mar abr mai jun jul ago set out nov dez)

  @filters ~w(all oe fair)

  @impl true
  def mount(_params, _session, socket) do
    events = Schedule.list_events()

    days =
      events
      |> Enum.map(&DateTime.to_date(&1.starts_at))
      |> Enum.uniq()
      |> Enum.sort(Date)

    selected_day = Enum.find(days, &(&1 == Date.utc_today())) || List.first(days)

    {:ok,
     socket
     |> assign(:current_path, "/app/cronograma")
     |> assign(:events, events)
     |> assign(:days, days)
     |> assign(:selected_day, selected_day)
     |> assign(:filter, "all")
     |> assign(:highlight, highlight(events, DateTime.utc_now()))
     |> assign_day_events()}
  end

  @impl true
  def handle_event("select_day", %{"date" => date}, socket) do
    with {:ok, day} <- Date.from_iso8601(date),
         true <- day in socket.assigns.days do
      {:noreply, socket |> assign(:selected_day, day) |> assign_day_events()}
    else
      _ -> {:noreply, socket}
    end
  end

  def handle_event("select_filter", %{"filter" => filter}, socket) when filter in @filters do
    {:noreply,
     socket |> assign(:filter, filter) |> move_to_day_with_events() |> assign_day_events()}
  end

  def handle_event("select_filter", _params, socket), do: {:noreply, socket}

  defp assign_day_events(socket) do
    day_events =
      Enum.filter(
        filtered_events(socket),
        &(DateTime.to_date(&1.starts_at) == socket.assigns.selected_day)
      )

    assign(socket, :day_events, day_events)
  end

  # Keeps the chosen day, unless it has nothing to show with the current filter.
  defp move_to_day_with_events(socket) do
    days = socket |> filtered_events() |> Enum.map(&DateTime.to_date(&1.starts_at))

    if days == [] or socket.assigns.selected_day in days do
      socket
    else
      assign(socket, :selected_day, hd(days))
    end
  end

  defp filtered_events(%{assigns: %{events: events, filter: filter}}) do
    Enum.filter(events, &matches_filter?(&1, filter))
  end

  defp matches_filter?(_event, "all"), do: true
  defp matches_filter?(event, "fair"), do: event.category == :fair
  defp matches_filter?(event, "oe"), do: event.category != :fair

  defp filters do
    [{"all", gettext("Tudo")}, {"oe", gettext("Olimpíadas")}, {"fair", gettext("Dia do Emprego")}]
  end

  # The activity happening right now, or else the next one to come.
  defp highlight(events, now) do
    running =
      Enum.find(events, fn e ->
        e.ends_at != nil and DateTime.compare(now, e.starts_at) != :lt and
          DateTime.compare(now, e.ends_at) == :lt
      end)

    upcoming = Enum.find(events, fn e -> DateTime.compare(e.starts_at, now) == :gt end)

    cond do
      running -> {:now, running}
      upcoming -> {:next, upcoming}
      true -> nil
    end
  end

  defp highlight_label({:now, _event}), do: "A decorrer agora"
  defp highlight_label({:next, _event}), do: "A seguir"

  defp highlighted?({_kind, highlighted}, event), do: highlighted.id == event.id
  defp highlighted?(nil, _event), do: false

  defp format_time(datetime), do: Calendar.strftime(datetime, "%H:%M")

  defp time_range(event) do
    if event.ends_at do
      "#{format_time(event.starts_at)}–#{format_time(event.ends_at)}"
    else
      format_time(event.starts_at)
    end
  end

  defp day_label(date) do
    month = Enum.at(@months, date.month - 1)
    weekday = Enum.at(@weekdays, Date.day_of_week(date) - 1)
    "#{date.day} #{month} · #{weekday}"
  end

  defp where_label(event) do
    [event.location, event.host]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  defp category_label(:talk), do: "Palestra"
  defp category_label(:challenge), do: "Desafio"
  defp category_label(:break), do: "Pausa"
  defp category_label(:workshop), do: "Workshop"
  defp category_label(:fair), do: gettext("Dia do Emprego")
  defp category_label(:other), do: "Evento"

  defp category_class(:talk), do: "bg-sky-100 text-sky-700"
  defp category_class(:challenge), do: "bg-violet-100 text-violet-700"
  defp category_class(:break), do: "bg-amber-100 text-amber-700"
  defp category_class(:workshop), do: "bg-emerald-100 text-emerald-700"
  defp category_class(:fair), do: "bg-cyan-100 text-cyan-700"
  defp category_class(:other), do: "bg-slate-100 text-slate-600"
end
