defmodule Ares.Materials.Material do
  @moduledoc """
  A material sold at the bench for Olímpicos.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "materials" do
    field :name, :string
    field :price, :integer, default: 0
    field :stock, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(material, attrs) do
    material
    |> cast(attrs, [:name, :price, :stock])
    |> validate_required([:name, :price, :stock])
    |> validate_length(:name, max: 150)
    |> validate_number(:price, greater_than_or_equal_to: 0)
    |> validate_number(:stock, greater_than_or_equal_to: 0)
  end
end
