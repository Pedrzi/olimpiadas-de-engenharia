defmodule Ares.Economy.Transaction do
  @moduledoc """
  A change to a team's balance of Olímpicos. Positive values credit the team,
  negative values debit it.

  A transaction can point to what caused it: a material sale (`material_id`), a tool
  loan (`tool_loan_id`), a tool purchase (`tool_id`), the participant involved (`user_id`) and the staff member who
  recorded it (`staff_id`).
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "transactions" do
    field :value, :integer
    field :description, :string

    belongs_to :team, Ares.Teams.Team
    belongs_to :user, Ares.Accounts.User
    belongs_to :staff, Ares.Accounts.User
    belongs_to :material, Ares.Materials.Material
    belongs_to :tool, Ares.Tools.Tool
    belongs_to :tool_loan, Ares.Tools.Loan

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc false
  def changeset(transaction, attrs) do
    transaction
    |> cast(attrs, [
      :value,
      :description,
      :team_id,
      :user_id,
      :staff_id,
      :material_id,
      :tool_id,
      :tool_loan_id
    ])
    |> validate_required([:value, :team_id])
    |> validate_number(:value, not_equal_to: 0)
    |> validate_length(:description, max: 255)
    |> foreign_key_constraint(:team_id)
  end
end
