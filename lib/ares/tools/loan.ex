defmodule Ares.Tools.Loan do
  @moduledoc """
  A tool loan.

  A loan starts as `:requested` (the tool is held for a few minutes), becomes `:active`
  once staff hand the tool over (`expires_at` is then when it is due back), and ends as
  `:returned`. A request can also be `:cancelled` or `:expired`.

  A tool can have several units (`stock`); `Ares.Tools` makes sure the loans that are active
  or still held never exceed them. The database enforces that a team has at most one pending
  request.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @statuses [:requested, :active, :returned, :cancelled, :expired]

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "tool_loans" do
    field :status, Ecto.Enum, values: @statuses, default: :requested
    field :expires_at, :utc_datetime
    field :start_time, :utc_datetime
    field :end_time, :utc_datetime
    # Olímpicos charged when the loan became active.
    field :price, :integer, default: 0

    belongs_to :tool, Ares.Tools.Tool
    belongs_to :team, Ares.Teams.Team
    belongs_to :user, Ares.Accounts.User
    belongs_to :staff, Ares.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for a participant's request. Requires `:expires_at` (end of the hold).
  """
  def request_changeset(loan, attrs) do
    loan
    |> cast(attrs, [:tool_id, :team_id, :user_id, :expires_at])
    |> validate_required([:tool_id, :team_id, :user_id, :expires_at])
    |> put_change(:status, :requested)
    |> loan_constraints()
  end

  @doc """
  Changeset for a loan handed out directly by staff. `:team_id` may be empty for
  participants without a team (only possible for free tools).
  """
  def checkout_changeset(loan, attrs) do
    loan
    |> cast(attrs, [:tool_id, :team_id, :user_id, :staff_id, :price, :start_time, :expires_at])
    |> validate_required([:tool_id, :user_id, :staff_id, :start_time, :expires_at])
    |> put_change(:status, :active)
    |> loan_constraints()
  end

  defp loan_constraints(changeset) do
    changeset
    |> foreign_key_constraint(:tool_id)
    |> foreign_key_constraint(:team_id)
    |> unique_constraint(:team_id,
      name: :tool_loans_one_pending_per_team,
      message: "your team already has a pending request"
    )
  end
end
