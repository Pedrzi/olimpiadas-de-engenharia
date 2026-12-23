defmodule AresWeb.LandingLive.Home do
  use AresWeb, :landing_view

  alias Ares.{Companies, Schedule}
  import AresWeb.Components.{Companies, SquigglyEffect, LandingSection}

  @impl true
  def mount(_params, _session, socket) do
    companies = Companies.list_companies()
    sponsors = Enum.filter(companies, fn c -> c.type == :sponsor end)
    partners = Enum.filter(companies, fn c -> c.type == :partner end)

    socket =
      socket
      |> assign(:sponsors, sponsors)
      |> assign(:partners, partners)
      |> assign(:supporters, [])
      |> assign(:upcoming_events, upcoming_events())
      |> assign(:preview_companies, Enum.take(companies, 4))
      |> assign(:user, nil)

    {:ok, socket}
  end

  # The next three activities, for the schedule preview on the landing page.
  defp upcoming_events do
    now = DateTime.utc_now()

    Schedule.list_events()
    |> Enum.filter(&(DateTime.compare(&1.starts_at, now) == :gt))
    |> Enum.take(3)
  end

  defp event_when(event) do
    day = event.starts_at.day |> Integer.to_string() |> String.pad_leading(2, "0")
    month = month_abbr(event.starts_at.month)
    time = Calendar.strftime(event.starts_at, "%H:%M")
    "#{day} #{month} · #{time}"
  end

  defp month_abbr(1), do: gettext("jan")
  defp month_abbr(2), do: gettext("fev")
  defp month_abbr(3), do: gettext("mar")
  defp month_abbr(4), do: gettext("abr")
  defp month_abbr(5), do: gettext("mai")
  defp month_abbr(6), do: gettext("jun")
  defp month_abbr(7), do: gettext("jul")
  defp month_abbr(8), do: gettext("ago")
  defp month_abbr(9), do: gettext("set")
  defp month_abbr(10), do: gettext("out")
  defp month_abbr(11), do: gettext("nov")
  defp month_abbr(12), do: gettext("dez")

  @doc """
  A small stack of overlapping, rotated photos. Hover/focus brings one to the front.
  """
  attr :images, :list, required: true

  def photo_stack(assigns) do
    ~H"""
    <div class="relative w-full max-w-2xl aspect-[4/3]">
      <img
        :for={{src, i} <- Enum.with_index(@images)}
        src={src}
        alt=""
        tabindex="0"
        class={[
          "absolute w-2/3 aspect-[4/3] object-cover shadow-2xl border-4 border-background cursor-pointer outline-none transition-transform duration-300 ease-out hover:z-10 hover:scale-105 focus:z-10 focus:scale-105",
          photo_position(i)
        ]}
      />
    </div>
    """
  end

  defp photo_position(i) do
    Enum.at(
      [
        "top-2 left-2 rotate-[-6deg]",
        "top-0 right-2 rotate-[5deg]",
        "bottom-2 left-1/4 rotate-[-2deg]"
      ],
      rem(i, 3)
    )
  end
end
