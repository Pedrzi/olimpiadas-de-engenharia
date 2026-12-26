defmodule Ares.Tools.Tool do
  @moduledoc """
  A tool that teams can borrow from the bench. Each loan charges `price` Olímpicos.

  Some tools can also be bought outright: those have `buyable: true` and a `purchase_price`
  (also in Olímpicos), which is independent of the loan `price`.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "tools" do
    field :name, :string
    field :description, :string
    field :instructions, :string
    field :category, :string
    field :icon, :string
    # Olímpicos charged for each loan.
    field :price, :integer, default: 0
    # Olímpicos charged to buy the tool outright (only for `buyable` tools).
    field :purchase_price, :integer
    # Units owned. Lent units count (they come back); bought units leave the stock.
    field :stock, :integer, default: 1
    field :available, :boolean, default: true
    field :buyable, :boolean, default: false

    # Filled in by `Ares.Tools.list_tools_with_status/0`.
    field :free_units, :integer, virtual: true
    field :free, :boolean, virtual: true

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(tool, attrs) do
    tool
    |> cast(attrs, [
      :name,
      :description,
      :instructions,
      :category,
      :icon,
      :price,
      :purchase_price,
      :stock,
      :available,
      :buyable
    ])
    |> validate_required([:name])
    |> validate_length(:name, max: 150)
    |> validate_number(:price, greater_than_or_equal_to: 0)
    |> validate_number(:purchase_price, greater_than_or_equal_to: 0)
    |> validate_number(:stock, greater_than_or_equal_to: 0)
    |> validate_buyable()
  end

  defp validate_buyable(changeset) do
    if get_field(changeset, :buyable) do
      validate_required(changeset, [:purchase_price], message: "is required for buyable tools")
    else
      changeset
    end
  end
end
