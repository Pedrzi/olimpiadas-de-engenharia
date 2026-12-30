defmodule AresWeb.AppLive.ScheduleTest do
  use AresWeb.ConnCase, async: true

  import Ares.AccountsFixtures
  import Phoenix.LiveViewTest

  setup %{conn: conn} do
    for {title, category, starts_at} <- [
          {"Abertura", :talk, ~U[2027-02-02 10:00:00Z]},
          {"Feira das empresas", :fair, ~U[2027-02-02 15:00:00Z]},
          {"Entrega das soluções", :challenge, ~U[2027-02-03 13:30:00Z]}
        ] do
      {:ok, _event} =
        Ares.Schedule.create_event(%{title: title, category: category, starts_at: starts_at})
    end

    {:ok, view, _html} = conn |> log_in_user(user_fixture()) |> live(~p"/app/cronograma")
    select_day(view, "2027-02-02")

    %{view: view}
  end

  defp select_day(view, date),
    do: view |> element("button[phx-value-date='#{date}']") |> render_click()

  defp select_filter(view, filter),
    do: view |> element("#schedule-filter button[phx-value-filter='#{filter}']") |> render_click()

  test "shows everything by default and filters by type", %{view: view} do
    assert has_element?(view, "ol h2", "Abertura")
    assert has_element?(view, "ol h2", "Feira das empresas")

    select_filter(view, "fair")
    refute has_element?(view, "ol h2", "Abertura")
    assert has_element?(view, "ol h2", "Feira das empresas")

    select_filter(view, "oe")
    assert has_element?(view, "ol h2", "Abertura")
    refute has_element?(view, "ol h2", "Feira das empresas")
  end

  test "keeps the filter when changing day", %{view: view} do
    select_filter(view, "fair")

    assert select_day(view, "2027-02-03") =~ "Não há atividades deste tipo neste dia."
    refute has_element?(view, "ol h2", "Entrega das soluções")
  end

  test "moves to a day with activities when the chosen one has none", %{view: view} do
    select_day(view, "2027-02-03")
    select_filter(view, "fair")

    assert has_element?(view, "ol h2", "Feira das empresas")
  end
end
