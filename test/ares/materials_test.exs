defmodule Ares.MaterialsTest do
  use Ares.DataCase, async: true

  import Ares.ToolsFixtures

  alias Ares.Accounts.Scope
  alias Ares.Materials
  alias Ares.Materials.Material
  alias Ares.Teams.Team

  defp balance(team), do: Repo.get!(Team, team.id).saldo_olimpicos
  defp stock(material), do: Repo.get!(Material, material.id).stock

  describe "sell_material/4" do
    test "takes one unit out of stock and charges the team" do
      material = material_fixture(%{price: 10, stock: 3})
      {user, team} = team_member_fixture()
      fund_team!(team, 25)
      staff = staff_scope_fixture()

      assert {:ok, %{material: updated, transaction: transaction}} =
               Materials.sell_material(staff, material.id, user, team)

      assert updated.stock == 2
      assert transaction.value == -10
      assert transaction.material_id == material.id
      assert transaction.user_id == user.id
      assert balance(team) == 15
    end

    test "fails and changes nothing when there is no stock" do
      material = material_fixture(%{stock: 0})
      {user, team} = team_member_fixture()
      fund_team!(team, 50)

      assert {:error, :out_of_stock} =
               Materials.sell_material(staff_scope_fixture(), material.id, user, team)

      assert balance(team) == 50
    end

    test "fails and keeps the stock when the team cannot pay" do
      material = material_fixture(%{price: 10, stock: 3})
      {user, team} = team_member_fixture()
      fund_team!(team, 5)

      assert {:error, :insufficient_funds} =
               Materials.sell_material(staff_scope_fixture(), material.id, user, team)

      assert stock(material) == 3
      assert balance(team) == 5
    end

    test "free materials only take stock out" do
      material = material_fixture(%{price: 0, stock: 2})
      {user, team} = team_member_fixture()

      assert {:ok, %{transaction: nil}} =
               Materials.sell_material(staff_scope_fixture(), material.id, user, team)

      assert stock(material) == 1
    end

    test "rejects unknown materials and non-staff callers" do
      material = material_fixture()
      {user, team} = team_member_fixture()
      staff = staff_scope_fixture()

      assert {:error, :not_found} = Materials.sell_material(staff, "nope", user, team)

      assert {:error, :not_found} =
               Materials.sell_material(staff, Ecto.UUID.generate(), user, team)

      assert {:error, :forbidden} =
               Materials.sell_material(Scope.for_user(user), material.id, user, team)
    end
  end

  describe "list_recent_sales/1" do
    test "returns sales newest first with associations preloaded" do
      material = material_fixture(%{price: 5, stock: 5})
      {user, team} = team_member_fixture()
      fund_team!(team, 50)
      staff = staff_scope_fixture()
      {:ok, _} = Materials.sell_material(staff, material.id, user, team)

      assert [sale] = Materials.list_recent_sales()
      assert sale.material.id == material.id
      assert sale.user.id == user.id
      assert sale.team.id == team.id
    end
  end
end
