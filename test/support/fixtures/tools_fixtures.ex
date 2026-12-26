defmodule Ares.ToolsFixtures do
  @moduledoc """
  Test helpers for the tools, materials and economy contexts.
  """

  alias Ares.Accounts.Scope
  alias Ares.AccountsFixtures
  alias Ares.Economy
  alias Ares.Repo
  alias Ares.TeamsFixtures

  @doc "Generate a tool."
  def tool_fixture(attrs \\ %{}) do
    {:ok, tool} =
      attrs
      |> Enum.into(%{
        name: "tool #{System.unique_integer([:positive])}",
        category: "some category",
        instructions: "some instructions"
      })
      |> Ares.Tools.create_tool()

    tool
  end

  @doc "Generate a material."
  def material_fixture(attrs \\ %{}) do
    {:ok, material} =
      attrs
      |> Enum.into(%{
        name: "material #{System.unique_integer([:positive])}",
        price: 10,
        stock: 5
      })
      |> Ares.Materials.create_material()

    material
  end

  @doc "Generate a user that belongs to a (new or given) team. Returns `{user, team}`."
  def team_member_fixture(team \\ nil) do
    team = team || TeamsFixtures.team_fixture()

    user =
      AccountsFixtures.user_fixture()
      |> Ecto.Changeset.change(team_id: team.id)
      |> Repo.update!()

    {user, team}
  end

  @doc "Generate a scope for a staff user."
  def staff_scope_fixture do
    AccountsFixtures.user_fixture()
    |> Ecto.Changeset.change(type: :staff)
    |> Repo.update!()
    |> Scope.for_user()
  end

  @doc "Gives a team `value` Olímpicos (through a staff credit)."
  def fund_team!(team, value) do
    {:ok, _} = Economy.credit_team(staff_scope_fixture(), team, value, description: "test")
    Repo.get!(Ares.Teams.Team, team.id)
  end
end
