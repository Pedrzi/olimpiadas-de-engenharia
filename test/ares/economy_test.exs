defmodule Ares.EconomyTest do
  use Ares.DataCase, async: true

  import Ares.AccountsFixtures
  import Ares.TeamsFixtures
  import Ares.ToolsFixtures, only: [staff_scope_fixture: 0]

  alias Ares.Accounts.Scope
  alias Ares.Economy
  alias Ares.Teams.Team

  defp balance(team), do: Repo.get!(Team, team.id).saldo_olimpicos

  describe "credit_team/4" do
    test "adds to the balance and records a transaction" do
      team = team_fixture()
      staff = staff_scope_fixture()

      assert {:ok, transaction} = Economy.credit_team(staff, team, 50, description: "prize")
      assert transaction.value == 50
      assert transaction.description == "prize"
      assert transaction.team_id == team.id
      assert transaction.staff_id == staff.user.id
      assert balance(team) == 50
    end

    test "fails for a team that does not exist" do
      team = %Team{id: Ecto.UUID.generate()}

      assert {:error, :not_found} = Economy.credit_team(staff_scope_fixture(), team, 10)
    end
  end

  describe "debit_team/4" do
    test "subtracts from the balance and records a negative transaction" do
      team = team_fixture()
      staff = staff_scope_fixture()
      {:ok, _} = Economy.credit_team(staff, team, 100)

      assert {:ok, transaction} = Economy.debit_team(staff, team, 30, description: "25 - Arduino")
      assert transaction.value == -30
      assert balance(team) == 70
    end

    test "the balance can never go negative" do
      team = team_fixture()
      staff = staff_scope_fixture()
      {:ok, _} = Economy.credit_team(staff, team, 20)

      assert {:error, :insufficient_funds} = Economy.debit_team(staff, team, 21)
      assert balance(team) == 20
      assert length(Economy.list_team_transactions(team)) == 1
    end

    test "participants cannot change balances" do
      team = team_fixture()
      scope = Scope.for_user(user_fixture())

      assert {:error, :forbidden} = Economy.credit_team(scope, team, 10)
      assert {:error, :forbidden} = Economy.debit_team(scope, team, 10)
      assert balance(team) == 0
    end
  end
end
