defmodule AresWeb.AppLive.NavigationTest do
  use AresWeb.ConnCase, async: true

  import Ares.AccountsFixtures
  import Ares.TeamsFixtures
  import Phoenix.LiveViewTest

  alias Ares.Repo
  alias AresWeb.Navigation

  defp user_with(attrs), do: user_fixture() |> Ecto.Changeset.change(attrs) |> Repo.update!()
  defp keys(user), do: user |> Navigation.items() |> Enum.map(& &1.key)

  test "each kind of user has its own menu and home page" do
    visitor = user_fixture()
    participant = user_with(team_id: team_fixture().id)
    staff = user_with(type: :staff)

    assert keys(nil) == [:schedule, :companies]
    assert keys(visitor) == [:schedule, :companies, :profile]
    assert keys(participant) == [:team, :schedule, :companies, :tools]
    assert keys(staff) == [:staff, :schedule, :companies]

    assert Navigation.home_path(visitor) == ~p"/app/empresas"
    assert Navigation.home_path(participant) == ~p"/app/equipa"
    assert Navigation.home_path(staff) == ~p"/staff"
  end

  test "visitors do not see or open the team pages", %{conn: conn} do
    conn = log_in_user(conn, user_fixture())
    {:ok, view, _html} = live(conn, ~p"/app/empresas")

    assert has_element?(view, "#bottom-nav a", "Perfil")
    refute has_element?(view, "#bottom-nav a", "Ferramentas")

    assert {:error, {:redirect, %{to: "/app/empresas"}}} = live(conn, ~p"/app/equipa")
    assert {:error, {:redirect, %{to: "/app/empresas"}}} = live(conn, ~p"/app/ferramentas")
  end

  test "participants open the team pages", %{conn: conn} do
    conn = log_in_user(conn, user_with(team_id: team_fixture().id))

    assert {:ok, view, _html} = live(conn, ~p"/app/equipa")
    assert has_element?(view, "#bottom-nav a", "Ferramentas")
  end

  test "the profile of a participant shows the team and no payment or join code", %{conn: conn} do
    team = team_fixture(%{name: "Equipa Teste", code: "ABC123", payment_status: :none})
    conn = log_in_user(conn, user_with(team_id: team.id))

    {:ok, _view, html} = live(conn, ~p"/app/profile")
    assert html =~ "Equipa Teste"
    refute html =~ "ABC123"
    refute html =~ "pagamento"
  end

  test "team creation and payment pages no longer exist", %{conn: conn} do
    conn = log_in_user(conn, user_fixture())

    for path <- ["/app/team-formation", "/app/payment"] do
      assert conn |> get(path) |> response(404)
    end
  end

  test "the bottom menu is hidden when logged out", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/log-in")
    refute has_element?(view, "#bottom-nav")
  end
end
