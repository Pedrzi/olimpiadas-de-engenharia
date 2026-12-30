defmodule Ares.Teams do
  @moduledoc """
  The Teams context.
  """

  import Ecto.Query, warn: false
  alias Ares.Repo

  alias Ares.Teams.Team

  @doc """
  Returns the list of teams.

  ## Examples

      iex> list_teams()
      [%Team{}, ...]

  """
  def list_teams do
    Repo.all(Team)
  end

  @doc """
  Returns the list of teams with their members preloaded.

  ## Examples

      iex> list_teams_with_members()
      [%Team{}, ...]

  """
  def list_teams_with_members do
    Team
    |> order_by([t], asc: t.name)
    |> Repo.all()
    |> Repo.preload(:members)
  end

  @doc """
  Returns the count of team members

  ## Examples

      iex> count_team_members(id)
      4

  """
  def count_team_members(id) do
    Team
    |> where([t], t.id == ^id)
    |> join(:left, [t], m in assoc(t, :members))
    |> select([_t, m], count(m.id))
    |> Repo.one()
  end

  @doc """
  Gets a single team.

  Raises `Ecto.NoResultsError` if the Team does not exist.

  ## Examples

      iex> get_team!(123)
      %Team{}

      iex> get_team!(456)
      ** (Ecto.NoResultsError)

  """
  def get_team!(id) do
    Team
    |> Repo.get!(id)
    |> Repo.preload(:members)
  end

  @doc """
  Creates a team.

  ## Examples

      iex> create_team(%{field: value})
      {:ok, %Team{}}

      iex> create_team(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_team(attrs) do
    %Team{}
    |> Team.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Registers a team.

  ## Examples

      iex> register_team(%{field: value})
      {:ok, %Team{}}

      iex> register_team(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def register_team(attrs) do
    %Team{}
    |> Team.registration_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a team.

  ## Examples

      iex> update_team(team, %{field: new_value})
      {:ok, %Team{}}

      iex> update_team(team, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_team(%Team{} = team, attrs) do
    team
    |> Team.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a team.

  ## Examples

      iex> delete_team(team)
      {:ok, %Team{}}

      iex> delete_team(team)
      {:error, %Ecto.Changeset{}}

  """
  def delete_team(%Team{} = team) do
    Repo.delete(team)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking team changes.

  ## Examples

      iex> change_team(team)
      %Ecto.Changeset{data: %Team{}}

  """
  def change_team(%Team{} = team, attrs \\ %{}) do
    Team.registration_changeset(team, attrs)
  end

  @doc """
  Marks a team as paid.

  ## Examples

      iex> mark_team_as_paid(team_id)
      {:ok, %Team{}}

      iex> mark_team_as_paid(invalid_team_id)
      {:error, %Ecto.Changeset{}}

  """
  def mark_team_as_paid(team_id) do
    update_team(get_team!(team_id), %{payment_status: :paid})
  end
end
