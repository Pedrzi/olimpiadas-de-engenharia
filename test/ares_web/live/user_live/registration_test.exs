defmodule AresWeb.UserLive.RegistrationTest do
  use AresWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Ares.AccountsFixtures

  setup do
    Ares.Constants.set("registrations_open", "true")
    :ok
  end

  defp pick_course(lv, course) do
    lv |> element("#course-options button", course) |> render_click()
  end

  describe "Registration page" do
    test "renders registration page", %{conn: conn} do
      {:ok, _lv, html} = live(conn, ~p"/register")

      assert html =~ "Registo"
      assert html =~ "Iniciar sessão"
      refute html =~ "5,00€"
    end

    test "redirects if already logged in", %{conn: conn} do
      result =
        conn
        |> log_in_user(user_fixture())
        |> live(~p"/register")
        |> follow_redirect(conn, ~p"/")

      assert {:ok, _conn} = result
    end

    test "renders errors for invalid data", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")

      result =
        lv
        |> element("#registration_form")
        |> render_change(user: %{"email" => "with spaces"})

      assert result =~ "indica um email válido"
    end

    test "searches courses ignoring accents", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")

      html =
        lv
        |> element("#registration_form")
        |> render_change(%{"user" => %{"name" => "Ana"}, "course_query" => "mecanica"})

      assert html =~ "Licenciatura em Engenharia Mecânica"
      refute html =~ "Licenciatura em Engenharia Civil"
    end
  end

  describe "register user" do
    test "creates a visitor with name, email and course", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")
      email = unique_user_email()

      pick_course(lv, "Licenciatura em Engenharia Informática")

      {:ok, _lv, html} =
        lv
        |> form("#registration_form", user: %{name: "Ana", email: email})
        |> render_submit()
        |> follow_redirect(conn, ~p"/log-in")

      assert html =~ "Enviámos um email para"

      user = Ares.Accounts.get_user_by_email(email)
      assert user.course == "Licenciatura em Engenharia Informática"
      assert user.team_id == nil
    end

    test "saves the typed course when Outro is picked", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")
      email = unique_user_email()

      pick_course(lv, "Outro")

      lv
      |> form("#registration_form",
        user: %{name: "Ana", email: email, course_other: "Licenciatura em Física"}
      )
      |> render_submit()

      assert Ares.Accounts.get_user_by_email(email).course == "Licenciatura em Física"
    end

    test "requires a course", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")

      lv
      |> form("#registration_form", user: %{name: "Ana", email: unique_user_email()})
      |> render_submit()

      assert has_element?(lv, "#course-error")
    end

    test "renders errors for duplicated email", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")
      user = user_fixture(%{email: "test@email.com"})

      pick_course(lv, "Licenciatura em Engenharia Civil")

      result =
        lv
        |> form("#registration_form", user: %{name: "Ana", email: user.email})
        |> render_submit()

      assert result =~ "este email já está registado"
    end
  end

  describe "registration navigation" do
    test "redirects to login page when the login link is clicked", %{conn: conn} do
      {:ok, lv, _html} = live(conn, ~p"/register")

      {:ok, _login_live, login_html} =
        lv
        |> element("main a", "Iniciar sessão")
        |> render_click()
        |> follow_redirect(conn, ~p"/log-in")

      assert login_html =~ "Log in"
    end
  end
end
