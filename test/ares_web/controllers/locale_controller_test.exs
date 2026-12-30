defmodule AresWeb.LocaleControllerTest do
  use AresWeb.ConnCase, async: false

  import Ares.AccountsFixtures
  import Phoenix.LiveViewTest

  alias Ares.Repo
  alias AresWeb.Plugs.Locale
  alias Phoenix.LiveView

  defp make_user_with_type(type) do
    user_fixture()
    |> Ecto.Changeset.change(type: type)
    |> Repo.update!()
  end

  describe "GET /locale/:locale" do
    test "stores valid locale in session and redirects to / by default", %{conn: conn} do
      conn = get(conn, ~p"/locale/en")
      assert redirected_to(conn) == "/"
      assert get_session(conn, :locale) == "en"

      conn = get(conn, ~p"/locale/pt")
      assert redirected_to(conn) == "/"
      assert get_session(conn, :locale) == "pt"
    end

    test "falls back to pt for unsupported locales", %{conn: conn} do
      conn = get(conn, ~p"/locale/fr")
      assert redirected_to(conn) == "/"
      assert get_session(conn, :locale) == "pt"
    end

    test "redirects back to same-host referer including query string", %{conn: conn} do
      conn =
        conn
        |> put_req_header("referer", "http://www.example.com/staff?tab=tools")
        |> get(~p"/locale/en")

      assert redirected_to(conn) == "/staff?tab=tools"
      assert get_session(conn, :locale) == "en"
    end

    test "falls back to / for cross-host, protocol-relative, or /locale/ referers", %{conn: conn} do
      for referer <- [
            "https://evil.example/phish",
            "//evil.example/phish",
            "http://www.example.com/locale/pt"
          ] do
        response_conn =
          conn
          |> put_req_header("referer", referer)
          |> get(~p"/locale/en")

        assert redirected_to(response_conn) == "/"
        assert get_session(response_conn, :locale) == "en"
      end
    end
  end

  describe "AresWeb.Plugs.Locale" do
    test "call/2 assigns locale and sets Gettext locale with pt default", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> Locale.call([])

      assert conn.assigns.locale == "pt"
      assert Gettext.get_locale(AresWeb.Gettext) == "pt"

      conn =
        conn
        |> put_session(:locale, "en")
        |> Locale.call([])

      assert conn.assigns.locale == "en"
      assert Gettext.get_locale(AresWeb.Gettext) == "en"
    end

    test "on_mount(:set_locale, ...) assigns locale and sets Gettext locale" do
      {:cont, socket} = Locale.on_mount(:set_locale, %{}, %{}, %LiveView.Socket{})
      assert socket.assigns.locale == "pt"
      assert Gettext.get_locale(AresWeb.Gettext) == "pt"

      {:cont, socket} = Locale.on_mount(:set_locale, %{}, %{"locale" => "en"}, %LiveView.Socket{})
      assert socket.assigns.locale == "en"
      assert Gettext.get_locale(AresWeb.Gettext) == "en"
    end
  end

  describe "LiveView locale rendering" do
    test "switches /staff between Portuguese and English", %{conn: conn} do
      staff = make_user_with_type(:staff)
      conn = log_in_user(conn, staff)

      {:ok, _view, pt_html} = live(conn, ~p"/staff")
      assert pt_html =~ "Painel da Organização"
      assert pt_html =~ ~s(href="/locale/pt" aria-current="true")

      conn = conn |> get(~p"/locale/en") |> recycle()
      {:ok, _view, en_html} = live(conn, ~p"/staff")
      assert en_html =~ "Staff Panel"
      assert en_html =~ ~s(href="/locale/en" aria-current="true")
    end

    test "switches /app/profile between Portuguese and English", %{conn: conn} do
      # The QR code only shows up for people in a team.
      team = Ares.TeamsFixtures.team_fixture()

      user =
        user_fixture() |> Ecto.Changeset.change(team_id: team.id) |> Ares.Repo.update!()

      conn = log_in_user(conn, user)

      {:ok, _view, pt_html} = live(conn, ~p"/app/profile")
      assert pt_html =~ "O Meu QR Code"

      conn = conn |> get(~p"/locale/en") |> recycle()
      {:ok, _view, en_html} = live(conn, ~p"/app/profile")
      assert en_html =~ "My QR Code"
    end
  end
end
