defmodule Ares.Companies do
  @moduledoc """
  The Companies context.
  """

  import Ecto.Query, warn: false
  alias Ares.Accounts.User
  alias Ares.Companies.{Company, CvShare}
  alias Ares.Economy
  alias Ares.Repo
  alias Ecto.Multi

  @doc """
  Returns the list of companies.

  ## Examples

      iex> list_companies()
      [%Company{}, ...]

  """
  def list_companies do
    Repo.all(Company)
  end

  @doc """
  Gets a single company.

  Raises `Ecto.NoResultsError` if the Company does not exist.

  ## Examples

      iex> get_company!(123)
      %Company{}

      iex> get_company!(456)
      ** (Ecto.NoResultsError)

  """
  def get_company!(id), do: Repo.get!(Company, id)

  @doc """
  Gets a single company, or `nil` if it does not exist (or the id is not a valid UUID).
  """
  def get_company(id) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} -> Repo.get(Company, uuid)
      :error -> nil
    end
  end

  @doc """
  Creates a company.

  ## Examples

      iex> create_company(%{field: value})
      {:ok, %Company{}}

      iex> create_company(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_company(attrs) do
    %Company{}
    |> Company.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a company.

  ## Examples

      iex> update_company(company, %{field: new_value})
      {:ok, %Company{}}

      iex> update_company(company, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_company(%Company{} = company, attrs) do
    company
    |> Company.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Updates a company logo.

  ## Examples

      iex> update_company_logo(company, %{logo: image})
      {:ok, %Company{}}

      iex> update_company_logo(company, %{logo: bad_image})
      {:error, %Ecto.Changeset{}}

  """
  def update_company_logo(%Company{} = company, attrs) do
    company
    |> Company.image_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Creates or updates a company.

  ## Examples

      iex> create_or_update_company(%Company{}, %{field: value})
      {:ok, %Company{}}

      iex> create_or_update_company(%Company{}, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_or_update_company(%Company{} = company, attrs) do
    company
    |> Company.changeset(attrs)
    |> Repo.insert_or_update()
  end

  @doc """
  Deletes a company.

  ## Examples

      iex> delete_company(company)
      {:ok, %Company{}}

      iex> delete_company(company)
      {:error, %Ecto.Changeset{}}

  """
  def delete_company(%Company{} = company) do
    Repo.delete(company)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking company changes.

  ## Examples

      iex> change_company(company)
      %Ecto.Changeset{data: %Company{}}

  """
  def change_company(%Company{} = company, attrs \\ %{}) do
    Company.changeset(company, attrs)
  end

  @doc """
  Records that a participant visited a company (and so shares their CV with it), and credits
  the company's reward to the participant's team, if they have one.

  Visiting twice is harmless: the second time nothing is recorded or credited.

  Returns `{:ok, %{already_visited: boolean, awarded_olimpicos: integer}}`.
  """
  def register_visit(%User{} = user, %Company{} = company) do
    reward = if user.team_id, do: company.reward_olimpicos, else: 0

    Multi.new()
    |> Multi.insert(
      :cv_share,
      CvShare.changeset(%CvShare{}, %{user_id: user.id, company_id: company.id})
    )
    |> maybe_reward(user, company, reward)
    |> Repo.transaction()
    |> case do
      {:ok, _changes} ->
        {:ok, %{already_visited: false, awarded_olimpicos: reward}}

      {:error, :cv_share, %Ecto.Changeset{} = changeset, _changes} ->
        if Keyword.has_key?(changeset.errors, :user_id) do
          {:ok, %{already_visited: true, awarded_olimpicos: 0}}
        else
          {:error, changeset}
        end

      {:error, _step, reason, _changes} ->
        {:error, reason}
    end
  end

  defp maybe_reward(multi, _user, _company, 0), do: multi

  defp maybe_reward(multi, user, company, reward) do
    Economy.transaction_multi(multi, :reward, user.team_id, reward, %{
      description: "Visita: #{company.name}",
      user_id: user.id
    })
  end

  @doc """
  Returns the ids of the users who shared their CV with a company.
  """
  def list_cv_share_user_ids(%Company{id: company_id}) do
    Repo.all(from s in CvShare, where: s.company_id == ^company_id, select: s.user_id)
  end
end
