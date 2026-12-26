defmodule Ares.Materials do
  @moduledoc """
  The Materials context: the catalogue of materials sold at the bench for Olímpicos.
  """

  import Ecto.Query, warn: false

  alias Ares.Accounts.{Scope, User}
  alias Ares.Economy
  alias Ares.Economy.Transaction
  alias Ares.Materials.Material
  alias Ares.Repo
  alias Ares.Teams.Team
  alias Ecto.Multi

  @doc "Returns all materials ordered by name."
  def list_materials, do: Repo.all(from m in Material, order_by: m.name)

  @doc "Creates a material."
  def create_material(attrs) do
    %Material{}
    |> Material.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Returns the latest material sales (transactions that point to a material), newest first,
  with material, participant, team and staff preloaded.
  """
  def list_recent_sales(limit \\ 20) do
    from(t in Transaction,
      where: not is_nil(t.material_id),
      order_by: [desc: t.inserted_at],
      limit: ^limit,
      preload: [:material, :user, :team, :staff]
    )
    |> Repo.all()
  end

  @doc """
  Staff only: sells one unit of a material to a participant, charging the team.

  Takes one unit out of stock and debits the price from the team's balance, atomically.
  `material_id` can be the raw value read from a QR code.

  Returns `{:ok, %{material: material, transaction: transaction_or_nil}}` (the transaction
  is `nil` for free materials) or `{:error, reason}` with reason `:forbidden`, `:not_found`,
  `:out_of_stock`, `:insufficient_funds` or a changeset.
  """
  def sell_material(%Scope{user: staff}, material_id, %User{} = user, %Team{} = team) do
    if User.staff?(staff) do
      with {:ok, material} <- fetch_material(material_id) do
        Multi.new()
        |> Multi.update_all(
          :stock,
          from(m in Material, where: m.id == ^material.id and m.stock > 0),
          inc: [stock: -1]
        )
        |> Multi.run(:stock_check, fn _repo, %{stock: {count, _}} ->
          if count == 1, do: {:ok, :updated}, else: {:error, :out_of_stock}
        end)
        |> charge(material, team, user, staff)
        |> Repo.transaction()
        |> case do
          {:ok, changes} ->
            {:ok,
             %{material: Repo.get!(Material, material.id), transaction: changes[:sale]}}

          {:error, _step, reason, _changes} ->
            {:error, reason}
        end
      end
    else
      {:error, :forbidden}
    end
  end

  defp charge(multi, %Material{price: price}, _team, _user, _staff) when price <= 0, do: multi

  defp charge(multi, %Material{} = material, %Team{id: team_id}, user, staff) do
    Economy.transaction_multi(multi, :sale, team_id, -material.price, %{
      description: "Material: #{material.name}",
      material_id: material.id,
      user_id: user.id,
      staff_id: staff.id
    })
  end

  defp fetch_material(raw_id) do
    with {:ok, id} <- Ecto.UUID.cast(raw_id),
         %Material{} = material <- Repo.get(Material, id) do
      {:ok, material}
    else
      _ -> {:error, :not_found}
    end
  end
end
