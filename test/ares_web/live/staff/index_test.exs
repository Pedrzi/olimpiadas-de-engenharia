defmodule AresWeb.StaffLive.IndexTest do
  use AresWeb.ConnCase, async: true

  import Ares.AccountsFixtures
  import Phoenix.LiveViewTest

  alias Ares.QrCodes
  alias Ares.Repo

  defp make_user_with_type(type) do
    user_fixture()
    |> Ecto.Changeset.change(type: type)
    |> Repo.update!()
  end

  describe "GET /staff access control" do
    test "redirects unauthenticated user to /log-in", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/log-in"}}} = live(conn, ~p"/staff")
    end

    test "redirects attendee to /app/profile", %{conn: conn} do
      attendee = user_fixture()
      conn = log_in_user(conn, attendee)

      assert {:error, {:redirect, %{to: "/app/profile"}}} = live(conn, ~p"/staff")
    end

    test "allows staff and admin users and renders both bench buttons", %{conn: conn} do
      for role <- [:staff, :admin] do
        staff = make_user_with_type(role)
        conn = log_in_user(conn, staff)

        {:ok, _view, html} = live(conn, ~p"/staff")
        assert html =~ "Painel da Organização"
        assert html =~ "Descontar Olímpicos (Banca)"
        assert html =~ "Emprestar / Devolver Ferramenta"
      end
    end
  end

  describe "QR code bench workflows" do
    setup %{conn: conn} do
      staff = make_user_with_type(:staff)
      attendee = user_fixture(%{name: "Aluno Teste"})
      %{conn: log_in_user(conn, staff), attendee: attendee}
    end

    test "debit mode scans participant QR, hides out-of-stock materials, and decrements stock", %{
      conn: conn
    } do
      leader = user_fixture(%{name: "Aluno Teste"})
      team = Ares.TeamsFixtures.team_fixture(%{leader_id: leader.id})
      attendee = leader |> Ecto.Changeset.change(team_id: team.id) |> Repo.update!()
      staff = make_user_with_type(:staff)
      conn = log_in_user(conn, staff)

      {:ok, view, _html} = live(conn, ~p"/staff")

      view
      |> element("button[phx-value-mode='debit']")
      |> render_click()

      token = QrCodes.encode_participant_token(attendee)
      html = render_hook(view, "qr_scanned", %{"code" => token})

      assert html =~ attendee.name
      assert html =~ "Kit Arduíno Uno + Cabo USB"
      assert html =~ "stock: 6"
      refute html =~ "Sensor Ultrassónico HC-SR04"
      assert html =~ "Confirmar Desconto"

      html =
        view
        |> form("#staff-debit-form", debit: %{material_id: "mat-1"})
        |> render_submit()

      assert html =~ "Venda registada"
      assert html =~ "Stock restante: 5"

      render_hook(view, "qr_scanned", %{"code" => token})
      select_html = view |> element("#debit_material_id") |> render()
      assert select_html =~ "stock: 5"
    end

    test "tools mode scans participant QR, loans an available tool, and allows returning it", %{
      conn: conn,
      attendee: attendee
    } do
      {:ok, view, _html} = live(conn, ~p"/staff")

      view
      |> element("button[phx-value-mode='tools']")
      |> render_click()

      token = QrCodes.encode_participant_token(attendee)
      html = render_hook(view, "qr_scanned", %{"code" => token})

      assert html =~ attendee.name
      assert html =~ "Multímetro Digital"
      refute html =~ "Estação de Soldadura + Estanho"

      html =
        view
        |> form("#staff-tool-loan-form", loan: %{tool_id: "tool-1"})
        |> render_submit()

      assert html =~ "Multímetro Digital"
      assert html =~ "-5 Olímpicos"
      assert html =~ ~s(phx-hook="ToolTimer")
      assert html =~ "data-expires-at="
      assert html =~ "Devolver"

      html = render_hook(view, "qr_scanned", %{"code" => token})
      select_html = view |> element("#loan_tool_id") |> render()
      refute select_html =~ "Multímetro Digital"
      assert html =~ attendee.name

      html =
        view
        |> element("button[phx-click='return_tool']")
        |> render_click()

      assert html =~ "Ferramenta devolvida: Multímetro Digital"
      select_html = view |> element("#loan_tool_id") |> render()
      assert select_html =~ "Multímetro Digital"
    end
  end
end
