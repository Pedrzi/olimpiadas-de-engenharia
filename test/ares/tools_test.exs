defmodule Ares.ToolsTest do
  use Ares.DataCase, async: true

  import Ares.AccountsFixtures
  import Ares.ToolsFixtures

  alias Ares.Accounts.Scope
  alias Ares.Teams.Team
  alias Ares.Tools
  alias Ares.Tools.Loan

  defp member_scope do
    {user, team} = team_member_fixture()
    {Scope.for_user(user), team}
  end

  defp free?(tool), do: Enum.find(Tools.list_tools_with_status(), &(&1.id == tool.id)).free
  defp balance(team), do: Repo.get!(Team, team.id).saldo_olimpicos

  defp lapse(loan) do
    loan
    |> Ecto.Changeset.change(expires_at: DateTime.add(DateTime.utc_now(:second), -60))
    |> Repo.update!()
  end

  describe "list_tools_with_status/0" do
    test "a tool with no loans is free" do
      assert free?(tool_fixture())
    end

    test "an unavailable tool is not free" do
      refute free?(tool_fixture(%{available: false}))
    end

    test "a pending request locks the tool until the hold lapses" do
      tool = tool_fixture()
      {scope, _team} = member_scope()
      {:ok, loan} = Tools.request_loan(scope, tool.id)

      refute free?(tool)
      lapse(loan)
      assert free?(tool)
    end
  end

  describe "request_loan/2" do
    test "creates a pending request that holds the tool for the team" do
      tool = tool_fixture()
      {scope, team} = member_scope()

      assert {:ok, %Loan{} = loan} = Tools.request_loan(scope, tool.id)
      assert loan.status == :requested
      assert loan.team_id == team.id
      assert loan.user_id == scope.user.id
      assert DateTime.compare(loan.expires_at, DateTime.utc_now()) == :gt
    end

    test "fails when the user has no team, or the tool is missing or unavailable" do
      tool = tool_fixture()
      {scope, _team} = member_scope()

      assert {:error, :no_team} = Tools.request_loan(Scope.for_user(user_fixture()), tool.id)
      assert {:error, :not_found} = Tools.request_loan(scope, Ecto.UUID.generate())

      assert {:error, :unavailable} =
               Tools.request_loan(scope, tool_fixture(%{available: false}).id)
    end

    test "two teams cannot hold the same single-unit tool" do
      tool = tool_fixture()
      {scope1, _} = member_scope()
      {scope2, _} = member_scope()

      assert {:ok, _} = Tools.request_loan(scope1, tool.id)
      assert {:error, :out_of_stock} = Tools.request_loan(scope2, tool.id)
    end

    test "a team cannot have two pending requests" do
      {scope, _} = member_scope()

      assert {:ok, _} = Tools.request_loan(scope, tool_fixture().id)
      assert {:error, changeset} = Tools.request_loan(scope, tool_fixture().id)
      assert "your team already has a pending request" in errors_on(changeset).team_id
    end

    test "another team can take the tool after the hold lapsed" do
      tool = tool_fixture()
      {scope1, _} = member_scope()
      {scope2, team2} = member_scope()
      {:ok, first} = Tools.request_loan(scope1, tool.id)
      lapse(first)

      assert {:ok, second} = Tools.request_loan(scope2, tool.id)
      assert second.team_id == team2.id
      assert Repo.get!(Loan, first.id).status == :expired
    end
  end

  describe "cancel_request/2" do
    test "cancels the team's pending request and frees the tool" do
      tool = tool_fixture()
      {scope, _} = member_scope()
      {:ok, loan} = Tools.request_loan(scope, tool.id)

      assert :ok = Tools.cancel_request(scope, loan.id)
      assert Repo.get!(Loan, loan.id).status == :cancelled
      assert free?(tool)
    end

    test "cannot cancel another team's request" do
      tool = tool_fixture()
      {scope1, _} = member_scope()
      {scope2, _} = member_scope()
      {:ok, loan} = Tools.request_loan(scope1, tool.id)

      assert {:error, :not_found} = Tools.cancel_request(scope2, loan.id)
      assert Repo.get!(Loan, loan.id).status == :requested
    end
  end

  describe "approve_loan/2" do
    test "staff turn a request into an active loan and the team is charged" do
      tool = tool_fixture(%{price: 5})
      {scope, team} = member_scope()
      fund_team!(team, 20)
      {:ok, request} = Tools.request_loan(scope, tool.id)
      staff = staff_scope_fixture()

      assert {:ok, loan} = Tools.approve_loan(staff, request.id)
      assert loan.status == :active
      assert loan.price == 5
      assert loan.staff_id == staff.user.id
      assert loan.start_time
      assert DateTime.compare(loan.expires_at, loan.start_time) == :gt
      assert balance(team) == 15
      refute free?(tool)
    end

    test "fails and keeps the request when the team cannot pay" do
      tool = tool_fixture(%{price: 5})
      {scope, team} = member_scope()
      {:ok, request} = Tools.request_loan(scope, tool.id)

      assert {:error, :insufficient_funds} = Tools.approve_loan(staff_scope_fixture(), request.id)
      assert Repo.get!(Loan, request.id).status == :requested
      assert balance(team) == 0
    end

    test "participants cannot approve, and only pending requests can be approved" do
      tool = tool_fixture()
      {scope, _} = member_scope()
      {:ok, request} = Tools.request_loan(scope, tool.id)
      staff = staff_scope_fixture()

      assert {:error, :forbidden} = Tools.approve_loan(scope, request.id)
      assert {:ok, _} = Tools.approve_loan(staff, request.id)
      assert {:error, :not_pending} = Tools.approve_loan(staff, request.id)
      assert {:error, :not_pending} = Tools.approve_loan(staff, "not-a-uuid")
    end
  end

  describe "checkout_tool/4" do
    test "staff hand a tool to a participant and the team is charged" do
      tool = tool_fixture(%{price: 5})
      {user, team} = team_member_fixture()
      fund_team!(team, 12)

      assert {:ok, loan} = Tools.checkout_tool(staff_scope_fixture(), tool.id, user, team)
      assert loan.status == :active
      assert loan.team_id == team.id
      assert loan.user_id == user.id
      assert loan.price == 5
      assert balance(team) == 7
      refute free?(tool)

      assert [active] = Tools.list_active_loans()
      assert active.id == loan.id
    end

    test "a free tool can go to a participant without a team" do
      tool = tool_fixture(%{price: 0})

      assert {:ok, loan} =
               Tools.checkout_tool(staff_scope_fixture(), tool.id, user_fixture(), nil)

      assert is_nil(loan.team_id)
    end

    test "a priced tool needs a team that can pay" do
      tool = tool_fixture(%{price: 5})
      {user, team} = team_member_fixture()
      staff = staff_scope_fixture()

      assert {:error, :no_team} = Tools.checkout_tool(staff, tool.id, user_fixture(), nil)
      assert {:error, :insufficient_funds} = Tools.checkout_tool(staff, tool.id, user, team)
      assert free?(tool)
    end

    test "fulfils the team's pending request instead of creating a second loan" do
      tool = tool_fixture()
      {scope, team} = member_scope()
      {:ok, request} = Tools.request_loan(scope, tool.id)

      assert {:ok, loan} = Tools.checkout_tool(staff_scope_fixture(), tool.id, scope.user, team)
      assert loan.id == request.id
      assert loan.status == :active
    end

    test "fails when the tool is already on loan to another team" do
      tool = tool_fixture()
      {user1, team1} = team_member_fixture()
      {user2, team2} = team_member_fixture()
      staff = staff_scope_fixture()

      assert {:ok, _} = Tools.checkout_tool(staff, tool.id, user1, team1)
      assert {:error, :out_of_stock} = Tools.checkout_tool(staff, tool.id, user2, team2)
    end

    test "rejects unknown tools, unavailable tools and non-staff callers" do
      {user, team} = team_member_fixture()
      staff = staff_scope_fixture()
      unavailable = tool_fixture(%{available: false})

      assert {:error, :not_found} = Tools.checkout_tool(staff, "not-a-uuid", user, team)
      assert {:error, :not_found} = Tools.checkout_tool(staff, Ecto.UUID.generate(), user, team)
      assert {:error, :unavailable} = Tools.checkout_tool(staff, unavailable.id, user, team)

      assert {:error, :forbidden} =
               Tools.checkout_tool(Scope.for_user(user), tool_fixture().id, user, team)
    end
  end

  describe "return_tool/2" do
    test "staff mark an active loan as returned and the tool is free again" do
      tool = tool_fixture()
      {user, team} = team_member_fixture()
      staff = staff_scope_fixture()
      {:ok, loan} = Tools.checkout_tool(staff, tool.id, user, team)

      assert :ok = Tools.return_tool(staff, loan.id)

      loan = Repo.get!(Loan, loan.id)
      assert loan.status == :returned
      assert loan.end_time
      assert free?(tool)
    end

    test "participants cannot return tools" do
      tool = tool_fixture()
      {user, team} = team_member_fixture()
      {:ok, loan} = Tools.checkout_tool(staff_scope_fixture(), tool.id, user, team)

      assert {:error, :forbidden} = Tools.return_tool(Scope.for_user(user), loan.id)
    end
  end

  describe "list_pending_requests/0" do
    test "returns pending requests with tool, team and user preloaded" do
      tool = tool_fixture()
      {scope, team} = member_scope()
      {:ok, loan} = Tools.request_loan(scope, tool.id)

      assert [pending] = Tools.list_pending_requests()
      assert pending.id == loan.id
      assert pending.tool.id == tool.id
      assert pending.team.id == team.id
      assert pending.user.id == scope.user.id
    end
  end

  describe "create_tool/1" do
    test "a buyable tool needs a purchase price, independent of the loan price" do
      assert {:error, changeset} = Tools.create_tool(%{name: "Torno", buyable: true})
      assert "is required for buyable tools" in errors_on(changeset).purchase_price

      assert {:ok, tool} = Tools.create_tool(%{name: "Torno", buyable: true, purchase_price: 30})
      assert tool.purchase_price == 30
      assert tool.price == 0
    end
  end

  describe "buy_tool/4" do
    test "charges the purchase price (not the loan price) and records the purchase" do
      tool = tool_fixture(%{price: 5, buyable: true, purchase_price: 30})
      {user, team} = team_member_fixture()
      fund_team!(team, 50)

      assert {:ok, %{tool: bought, transaction: transaction}} =
               Tools.buy_tool(staff_scope_fixture(), tool.id, user, team)

      assert bought.id == tool.id
      assert transaction.value == -30
      assert transaction.tool_id == tool.id
      assert transaction.user_id == user.id
      assert balance(team) == 20
    end

    test "a buyable tool with a zero purchase price records nothing" do
      tool = tool_fixture(%{buyable: true, purchase_price: 0})
      {user, team} = team_member_fixture()

      assert {:ok, %{transaction: nil}} =
               Tools.buy_tool(staff_scope_fixture(), tool.id, user, team)

      assert balance(team) == 0
    end

    test "fails and changes nothing when the team cannot pay" do
      tool = tool_fixture(%{buyable: true, purchase_price: 30})
      {user, team} = team_member_fixture()
      fund_team!(team, 10)

      assert {:error, :insufficient_funds} =
               Tools.buy_tool(staff_scope_fixture(), tool.id, user, team)

      assert balance(team) == 10
    end

    test "tools that are not buyable cannot be bought" do
      tool = tool_fixture(%{price: 5})
      {user, team} = team_member_fixture()

      assert {:error, :not_buyable} =
               Tools.buy_tool(staff_scope_fixture(), tool.id, user, team)
    end

    test "a tool whose only unit is on loan cannot be bought" do
      tool = tool_fixture(%{buyable: true, purchase_price: 10})
      {user1, team1} = team_member_fixture()
      {user2, team2} = team_member_fixture()
      fund_team!(team2, 50)
      staff = staff_scope_fixture()
      {:ok, _loan} = Tools.checkout_tool(staff, tool.id, user1, team1)

      assert {:error, :out_of_stock} = Tools.buy_tool(staff, tool.id, user2, team2)
      assert balance(team2) == 50
    end

    test "rejects unknown tools, unavailable tools and non-staff callers" do
      {user, team} = team_member_fixture()
      staff = staff_scope_fixture()
      unavailable = tool_fixture(%{available: false, buyable: true, purchase_price: 5})
      buyable = tool_fixture(%{buyable: true, purchase_price: 5})

      assert {:error, :not_found} = Tools.buy_tool(staff, Ecto.UUID.generate(), user, team)
      assert {:error, :unavailable} = Tools.buy_tool(staff, unavailable.id, user, team)

      assert {:error, :forbidden} =
               Tools.buy_tool(Scope.for_user(user), buyable.id, user, team)
    end
  end

  describe "stock" do
    test "free_units counts the units that are neither lent nor held" do
      tool = tool_fixture(%{stock: 3})
      {scope, _} = member_scope()
      {:ok, _} = Tools.request_loan(scope, tool.id)

      found = Enum.find(Tools.list_tools_with_status(), &(&1.id == tool.id))
      assert found.free_units == 2
      assert found.free
    end

    test "a tool with several units can be held by several teams, up to its stock" do
      tool = tool_fixture(%{stock: 2})
      {scope1, _} = member_scope()
      {scope2, _} = member_scope()
      {scope3, _} = member_scope()

      assert {:ok, _} = Tools.request_loan(scope1, tool.id)
      assert {:ok, _} = Tools.request_loan(scope2, tool.id)
      assert {:error, :out_of_stock} = Tools.request_loan(scope3, tool.id)
      refute free?(tool)
    end

    test "returning a loan frees its unit" do
      tool = tool_fixture(%{stock: 1})
      {user1, team1} = team_member_fixture()
      {user2, team2} = team_member_fixture()
      staff = staff_scope_fixture()
      {:ok, loan} = Tools.checkout_tool(staff, tool.id, user1, team1)

      assert {:error, :out_of_stock} = Tools.checkout_tool(staff, tool.id, user2, team2)
      assert :ok = Tools.return_tool(staff, loan.id)
      assert {:ok, _} = Tools.checkout_tool(staff, tool.id, user2, team2)
    end

    test "a lapsed request for one tool no longer blocks the team from requesting another" do
      {scope, _} = member_scope()
      {:ok, first} = Tools.request_loan(scope, tool_fixture().id)
      lapse(first)

      assert {:ok, _} = Tools.request_loan(scope, tool_fixture().id)
    end

    test "a lapsed request can still be approved while a unit is free" do
      tool = tool_fixture()
      {scope, _} = member_scope()
      {:ok, request} = Tools.request_loan(scope, tool.id)
      lapse(request)

      assert {:ok, loan} = Tools.approve_loan(staff_scope_fixture(), request.id)
      assert loan.status == :active
    end

    test "a lapsed request cannot be approved once its unit was taken by someone else" do
      tool = tool_fixture()
      {scope, _} = member_scope()
      {user2, team2} = team_member_fixture()
      {:ok, request} = Tools.request_loan(scope, tool.id)
      lapse(request)
      staff = staff_scope_fixture()
      {:ok, _} = Tools.checkout_tool(staff, tool.id, user2, team2)

      assert {:error, :out_of_stock} = Tools.approve_loan(staff, request.id)
    end

    test "buying a tool takes one unit out of stock for good" do
      tool = tool_fixture(%{stock: 2, buyable: true, purchase_price: 10})
      {user, team} = team_member_fixture()
      fund_team!(team, 30)

      assert {:ok, %{tool: bought}} = Tools.buy_tool(staff_scope_fixture(), tool.id, user, team)
      assert bought.stock == 1
    end

    test "units out on loan cannot be bought, the others can" do
      tool = tool_fixture(%{stock: 2, buyable: true, purchase_price: 10})
      {user1, team1} = team_member_fixture()
      {user2, team2} = team_member_fixture()
      fund_team!(team2, 50)
      staff = staff_scope_fixture()
      {:ok, _} = Tools.checkout_tool(staff, tool.id, user1, team1)

      assert {:ok, %{tool: bought}} = Tools.buy_tool(staff, tool.id, user2, team2)
      assert bought.stock == 1
      # the remaining unit is on loan, so there is none left to sell
      assert {:error, :out_of_stock} = Tools.buy_tool(staff, tool.id, user2, team2)
    end

    test "stock cannot be negative" do
      assert {:error, changeset} = Tools.create_tool(%{name: "x", stock: -1})
      assert "must be greater than or equal to 0" in errors_on(changeset).stock
    end
  end
end
