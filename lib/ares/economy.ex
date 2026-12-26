defmodule Ares.Economy do
  @moduledoc """
  The Economy context: teams' balances of Olímpicos and the transactions that change them.

  Every change to a balance is recorded as a `Ares.Economy.Transaction` in the same database
  transaction, and a balance can never go below zero.

  Staff can credit and debit teams directly (`credit_team/4`, `debit_team/4`). Other
  contexts (materials, tools, company visits) compose `transaction_multi/5` into their own
  `Ecto.Multi` so that everything succeeds or fails together.
  """

  import Ecto.Query, warn: false

  alias Ares.Accounts.{Scope, User}
  alias Ares.Economy.Transaction
  alias Ares.Repo
  alias Ares.Teams.Team
  alias Ecto.Multi

  @doc "Returns a team's transactions, newest first."
  def list_team_transactions(%Team{id: team_id}) do
    from(t in Transaction, where: t.team_id == ^team_id, order_by: [desc: t.inserted_at])
    |> Repo.all()
  end

  @doc """
  Staff only: credits `value` Olímpicos to the team.

  Options: `:description`, `:user_id`, `:material_id`, `:tool_id`, `:tool_loan_id`.

  Returns `{:ok, transaction}` or `{:error, reason}` (`:forbidden`, `:not_found` or a changeset).
  """
  def credit_team(%Scope{} = scope, %Team{} = team, value, opts \\ [])
      when is_integer(value) and value > 0 do
    apply_as_staff(scope, team, value, opts)
  end

  @doc """
  Staff only: debits `value` Olímpicos from the team.

  Options: `:description`, `:user_id`, `:material_id`, `:tool_id`, `:tool_loan_id`.

  Returns `{:ok, transaction}` or `{:error, reason}` (`:forbidden`, `:insufficient_funds`
  or a changeset).
  """
  def debit_team(%Scope{} = scope, %Team{} = team, value, opts \\ [])
      when is_integer(value) and value > 0 do
    apply_as_staff(scope, team, -value, opts)
  end

  @doc """
  Adds to `multi` the steps that change a team's balance by `value` (non-zero) and record
  the transaction under `name`.

  `attrs` are extra transaction attributes (`:description`, `:user_id`, `:staff_id`,
  `:material_id`, `:tool_id`, `:tool_loan_id`), either a map or a function that receives the changes
  made so far by the multi and returns the map.

  The multi fails with `:insufficient_funds` when a debit would take the balance below zero
  and with `:not_found` when the team does not exist. This function does not check who is
  calling: callers decide whether the operation is allowed.
  """
  def transaction_multi(%Multi{} = multi, name, team_id, value, attrs \\ %{})
      when is_integer(value) and value != 0 do
    multi
    |> Multi.update_all(
      {name, :balance},
      from(t in Team, where: t.id == ^team_id and t.saldo_olimpicos + ^value >= 0),
      inc: [saldo_olimpicos: value]
    )
    |> Multi.run({name, :balance_check}, fn _repo, changes ->
      {count, _} = Map.fetch!(changes, {name, :balance})

      cond do
        count == 1 -> {:ok, :updated}
        value < 0 -> {:error, :insufficient_funds}
        true -> {:error, :not_found}
      end
    end)
    |> Multi.insert(name, fn changes ->
      extra = if is_function(attrs, 1), do: attrs.(changes), else: attrs
      Transaction.changeset(%Transaction{}, Map.merge(extra, %{team_id: team_id, value: value}))
    end)
  end

  defp apply_as_staff(%Scope{user: user}, %Team{id: team_id}, value, opts) do
    if User.staff?(user) do
      attrs =
        opts
        |> Keyword.take([:description, :user_id, :material_id, :tool_id, :tool_loan_id])
        |> Map.new()
        |> Map.put(:staff_id, user.id)

      Multi.new()
      |> transaction_multi(:transaction, team_id, value, attrs)
      |> Repo.transaction()
      |> case do
        {:ok, %{transaction: transaction}} -> {:ok, transaction}
        {:error, _step, reason, _changes} -> {:error, reason}
      end
    else
      {:error, :forbidden}
    end
  end
end
