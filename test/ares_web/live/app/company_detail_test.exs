defmodule AresWeb.AppLive.CompanyDetailTest do
  use AresWeb.ConnCase, async: true

  import Ares.AccountsFixtures
  import Ares.CompaniesFixtures
  import Ares.TeamsFixtures
  import Phoenix.LiveViewTest

  alias Ares.Accounts.User
  alias Ares.Repo

  describe "company QR quiz flow" do
    setup do
      company = company_fixture(%{name: "Acme Corp"})
      %{company: company}
    end

    test "validates QR, handles wrong answer retry, and awards Olímpicos for team member", %{
      conn: conn,
      company: company
    } do
      leader = user_fixture()
      team = team_fixture(%{leader_id: leader.id})
      member = leader |> Ecto.Changeset.change(team_id: team.id) |> Repo.update!()
      conn = log_in_user(conn, member)

      {:ok, view, html} = live(conn, ~p"/app/empresas/#{company.id}")
      assert html =~ "Confirmar Visita à Empresa"

      # Wrong company QR shows error
      wrong_qr = ~s({"type":"oe_company","qr_secret":"other-company"})

      html =
        view
        |> form("#company-quiz-#{company.id}-scanner + form", code: wrong_qr)
        |> render_submit()

      assert html =~ "Este QR Code pertence a outra empresa."

      # Valid company QR opens quiz modal
      valid_qr = ~s({"type":"oe_company","qr_secret":"company-#{company.id}"})

      html =
        view
        |> form("#company-quiz-#{company.id}-scanner + form", code: valid_qr)
        |> render_submit()

      assert html =~ "Pergunta da Empresa"

      # Wrong answer shows feedback and allows retry
      html =
        view
        |> form("#company-quiz-#{company.id}-quiz-form", quiz: %{option: "b"})
        |> render_submit()

      assert html =~ "Resposta incorreta. Tenta novamente!"
      assert html =~ "Pergunta da Empresa"

      # Correct answer confirms visit and shows awarded Olímpicos
      html =
        view
        |> form("#company-quiz-#{company.id}-quiz-form", quiz: %{option: "a"})
        |> render_submit()

      assert html =~ "Visita confirmada"
      assert html =~ "+15 Olímpicos"
    end

    test "confirms visit without Olímpicos when user has no team", %{
      conn: conn,
      company: company
    } do
      %User{} = user = user_fixture()
      conn = log_in_user(conn, user)

      {:ok, view, _html} = live(conn, ~p"/app/empresas/#{company.id}")
      valid_qr = ~s({"type":"oe_company","qr_secret":"company-#{company.id}"})

      view
      |> form("#company-quiz-#{company.id}-scanner + form", code: valid_qr)
      |> render_submit()

      html =
        view
        |> form("#company-quiz-#{company.id}-quiz-form", quiz: %{option: "a"})
        |> render_submit()

      assert html =~ "Visita confirmada"
      assert html =~ "não foram creditados Olímpicos"
    end
  end
end
