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

    test "debit mode scans participant QR and shows debit form", %{conn: conn, attendee: attendee} do
      {:ok, view, _html} = live(conn, ~p"/staff")

      view
      |> element("button[phx-value-mode='debit']")
      |> render_click()

      token = QrCodes.encode_participant_token(attendee)
      html = render_hook(view, "qr_scanned", %{"code" => token})

      assert html =~ attendee.name
      assert html =~ "Confirmar Desconto"
    end

    test "tools mode scans tool QR then participant QR", %{conn: conn, attendee: attendee} do
      {:ok, view, _html} = live(conn, ~p"/staff")

      view
      |> element("button[phx-value-mode='tools']")
      |> render_click()

      html =
        render_hook(view, "qr_scanned", %{
          "code" => ~s({"type":"oe_tool","tool_id":"multimetro-1"})
        })

      assert html =~ "multimetro-1"

      token = QrCodes.encode_participant_token(attendee)
      html = render_hook(view, "qr_scanned", %{"code" => token})
      assert html =~ "Confirmar Operação"
      assert html =~ attendee.name
    end
  end
end
