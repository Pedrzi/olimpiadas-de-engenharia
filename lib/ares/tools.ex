defmodule Ares.Tools do
  @moduledoc """
  The Tools context: the tool catalogue and the loan lifecycle.

  A tool has `stock` units. Lending a unit takes it out temporarily (it is back once the loan
  is returned), buying one removes it for good. A unit is *free* when it is neither lent
  (active loan) nor held by a request that has not lapsed yet.

  Participants (through their team) can request a tool, which holds a unit for a few minutes
  (`request_loan/2`). Staff hand the tool over, either by accepting that request
  (`approve_loan/2`) or straight at the bench (`checkout_tool/4`), and take it back
  (`return_tool/2`). Handing a tool over charges its price to the team and gives the loan a
  due time. Tools marked `buyable` can also be bought outright (`buy_tool/4`).

  Every operation that takes a unit locks the tool's row first, so concurrent requests,
  loans and purchases of the same tool can never hand out more units than there are.
  """

  import Ecto.Query, warn: false

  alias Ares.Accounts.{Scope, User}
  alias Ares.Economy
  alias Ares.Repo
  alias Ares.Teams.Team
  alias Ares.Tools.{Loan, Tool}
  alias Ecto.Multi

  # How long a request holds a unit before it is released.
  @hold_seconds 10 * 60
  # How long an active loan lasts before it is due back.
  @loan_seconds 10 * 60

  ## Catalogue

  @doc """
  Returns all tools ordered by name, with the virtual fields `:free_units` (units that are
  neither lent nor held) and `:free` (`true` when the tool is available and has a free unit).
  """
  def list_tools_with_status do
    now = now()

    from(t in Tool,
      left_join: l in Loan,
      on:
        l.tool_id == t.id and
          (l.status == :active or (l.status == :requested and l.expires_at > ^now)),
      group_by: t.id,
      order_by: t.name,
      select: {t, count(l.id)}
    )
    |> Repo.all()
    |> Enum.map(fn {tool, open_loans} ->
      free_units = if tool.available, do: max(tool.stock - open_loans, 0), else: 0
      %{tool | free_units: free_units, free: free_units > 0}
    end)
  end

  @doc "Returns all tools ordered by name."
  def list_tools, do: Repo.all(from t in Tool, order_by: t.name)

  @doc "Creates a tool."
  def create_tool(attrs) do
    %Tool{}
    |> Tool.changeset(attrs)
    |> Repo.insert()
  end

  ## Loans

  @doc """
  Returns the pending (`:requested`) loans, oldest first, with tool, team and user preloaded.
  """
  def list_pending_requests do
    from(l in Loan,
      where: l.status == :requested,
      order_by: l.inserted_at,
      preload: [:tool, :team, :user]
    )
    |> Repo.all()
  end

  @doc """
  Returns the active loans, newest first, with tool, team and user preloaded.
  """
  def list_active_loans do
    from(l in Loan,
      where: l.status == :active,
      order_by: [desc: l.start_time],
      preload: [:tool, :team, :user]
    )
    |> Repo.all()
  end

  @doc """
  Requests a tool for the caller's team, holding one unit for a few minutes.

  Returns `{:ok, loan}` or `{:error, reason}`, where reason is `:no_team`, `:not_found`,
  `:unavailable`, `:out_of_stock` or a changeset (for example when the team already has a
  pending request).
  """
  def request_loan(%Scope{user: %{team_id: nil}}, _tool_id), do: {:error, :no_team}

  def request_loan(%Scope{user: user}, tool_id) do
    now = now()

    Repo.transaction(fn ->
      expire_lapsed_holds(Repo, now)

      with {:ok, id} <- cast_id(tool_id),
           {:ok, tool} <- reserve_unit(Repo, id, now, nil),
           {:ok, loan} <- insert_request(tool, user, now) do
        loan
      else
        :error -> Repo.rollback(:not_found)
        {:error, reason} -> Repo.rollback(reason)
      end
    end)
  end

  @doc "Cancels the caller's team pending request."
  def cancel_request(%Scope{user: %{team_id: nil}}, _loan_id), do: {:error, :no_team}

  def cancel_request(%Scope{user: user}, loan_id) do
    {count, _} =
      Loan
      |> where([l], l.id == ^loan_id and l.status == :requested and l.team_id == ^user.team_id)
      |> Repo.update_all(set: [status: :cancelled, updated_at: now()])

    if count == 1, do: :ok, else: {:error, :not_found}
  end

  @doc """
  Staff only: turns a pending request into an active loan, charging the tool's price to the team.

  A request whose hold lapsed can still be approved as long as a unit is free.

  Returns `{:ok, loan}` or `{:error, reason}` with reason `:forbidden`, `:not_pending`,
  `:out_of_stock`, `:insufficient_funds` or a changeset.
  """
  def approve_loan(%Scope{user: staff}, loan_id) do
    if User.staff?(staff) do
      with {:ok, id} <- cast_id(loan_id),
           %Loan{} = loan <-
             Repo.one(
               from l in Loan, where: l.id == ^id and l.status == :requested, preload: :tool
             ) do
        activate(loan, staff)
      else
        _ -> {:error, :not_pending}
      end
    else
      {:error, :forbidden}
    end
  end

  @doc """
  Staff only: hands a tool to a participant at the bench.

  If the team already has a pending request for that tool it is fulfilled, otherwise a new
  active loan is created. The tool's price is charged to the team, so a team is required
  unless the tool is free. `tool_id` can be the raw value read from a QR code.

  Returns `{:ok, loan}` or `{:error, reason}` with reason `:forbidden`, `:not_found`,
  `:unavailable`, `:out_of_stock`, `:no_team`, `:insufficient_funds` or a changeset.
  """
  def checkout_tool(%Scope{user: staff}, tool_id, %User{} = user, team) do
    if User.staff?(staff) do
      with {:ok, tool} <- fetch_available_tool(tool_id),
           :ok <- ensure_team_can_pay(tool, team) do
        case pending_request(tool, team) do
          %Loan{} = pending -> activate(pending, staff)
          nil -> insert_active_loan(tool, user, team, staff)
        end
      end
    else
      {:error, :forbidden}
    end
  end

  @doc """
  Staff only: sells one unit of a `buyable` tool to a participant, charging its
  `purchase_price` to the team.

  The unit leaves the stock for good, so it must be one that is not lent or held.

  Returns `{:ok, %{tool: tool, transaction: transaction_or_nil}}` (the transaction is `nil`
  when the purchase price is zero) or `{:error, reason}` with reason `:forbidden`,
  `:not_found`, `:unavailable`, `:not_buyable`, `:out_of_stock`, `:insufficient_funds` or a
  changeset.
  """
  def buy_tool(%Scope{user: staff}, tool_id, %User{} = user, %Team{} = team) do
    if User.staff?(staff) do
      with {:ok, tool} <- fetch_available_tool(tool_id),
           :ok <- ensure_buyable(tool) do
        now = now()

        Multi.new()
        |> Multi.run(:reserve, fn repo, _changes -> reserve_unit(repo, tool.id, now, nil) end)
        |> Multi.update_all(
          :stock,
          from(t in Tool, where: t.id == ^tool.id and t.stock > 0),
          inc: [stock: -1]
        )
        |> Multi.run(:stock_check, fn _repo, %{stock: {count, _}} ->
          if count == 1, do: {:ok, :updated}, else: {:error, :out_of_stock}
        end)
        |> purchase_charge(tool, team, user, staff)
        |> Repo.transaction()
        |> case do
          {:ok, changes} ->
            {:ok, %{tool: Repo.get!(Tool, tool.id), transaction: changes[:purchase]}}

          {:error, _step, reason, _changes} ->
            {:error, reason}
        end
      end
    else
      {:error, :forbidden}
    end
  end

  @doc """
  Staff only: marks an active loan as returned, which frees its unit.
  """
  def return_tool(%Scope{user: staff}, loan_id) do
    if User.staff?(staff) do
      now = now()

      {count, _} =
        Loan
        |> where([l], l.id == ^loan_id and l.status == :active)
        |> Repo.update_all(set: [status: :returned, end_time: now, updated_at: now])

      if count == 1, do: :ok, else: {:error, :not_active}
    else
      {:error, :forbidden}
    end
  end

  ## Helpers

  defp insert_request(%Tool{} = tool, %User{} = user, now) do
    attrs = %{
      tool_id: tool.id,
      team_id: user.team_id,
      user_id: user.id,
      expires_at: DateTime.add(now, @hold_seconds)
    }

    %Loan{} |> Loan.request_changeset(attrs) |> Repo.insert()
  end

  defp activate(%Loan{tool: %Tool{} = tool} = loan, %User{} = staff) do
    now = now()

    Multi.new()
    |> Multi.run(:reserve, fn repo, _changes -> reserve_unit(repo, tool.id, now, loan.id) end)
    |> Multi.update_all(
      :loan,
      from(l in Loan, where: l.id == ^loan.id and l.status == :requested, select: l),
      set: [
        status: :active,
        start_time: now,
        expires_at: DateTime.add(now, @loan_seconds),
        staff_id: staff.id,
        price: tool.price,
        updated_at: now
      ]
    )
    |> Multi.run(:loan_check, fn _repo, %{loan: {count, _}} ->
      if count == 1, do: {:ok, :activated}, else: {:error, :not_pending}
    end)
    |> charge(loan.team_id, tool, staff, loan.user_id, fn %{loan: {_, [activated]}} ->
      activated.id
    end)
    |> Repo.transaction()
    |> loan_result()
  end

  defp insert_active_loan(%Tool{} = tool, %User{} = user, team, %User{} = staff) do
    now = now()
    team_id = team && team.id

    attrs = %{
      tool_id: tool.id,
      team_id: team_id,
      user_id: user.id,
      staff_id: staff.id,
      price: tool.price,
      start_time: now,
      expires_at: DateTime.add(now, @loan_seconds)
    }

    Multi.new()
    |> Multi.run(:expire, fn repo, _changes -> {:ok, expire_lapsed_holds(repo, now)} end)
    |> Multi.run(:reserve, fn repo, _changes -> reserve_unit(repo, tool.id, now, nil) end)
    |> Multi.insert(:loan, Loan.checkout_changeset(%Loan{}, attrs))
    |> charge(team_id, tool, staff, user.id, fn %{loan: loan} -> loan.id end)
    |> Repo.transaction()
    |> loan_result()
  end

  defp charge(multi, _team_id, %Tool{price: price}, _staff, _user_id, _loan_id_fun)
       when price <= 0,
       do: multi

  defp charge(multi, team_id, %Tool{} = tool, staff, user_id, loan_id_fun) do
    Economy.transaction_multi(multi, :charge, team_id, -tool.price, fn changes ->
      %{
        description: "Ferramenta: #{tool.name}",
        tool_loan_id: loan_id_fun.(changes),
        user_id: user_id,
        staff_id: staff.id
      }
    end)
  end

  defp purchase_charge(multi, %Tool{purchase_price: price}, _team, _user, _staff)
       when price in [nil, 0],
       do: multi

  defp purchase_charge(multi, %Tool{} = tool, %Team{id: team_id}, user, staff) do
    Economy.transaction_multi(multi, :purchase, team_id, -tool.purchase_price, %{
      description: "Compra: #{tool.name}",
      tool_id: tool.id,
      user_id: user.id,
      staff_id: staff.id
    })
  end

  defp ensure_buyable(%Tool{buyable: true, purchase_price: price}) when is_integer(price),
    do: :ok

  defp ensure_buyable(_tool), do: {:error, :not_buyable}

  defp loan_result({:ok, %{loan: {1, [loan]}}}), do: {:ok, loan}
  defp loan_result({:ok, %{loan: %Loan{} = loan}}), do: {:ok, loan}
  defp loan_result({:error, _step, reason, _changes}), do: {:error, reason}

  defp ensure_team_can_pay(%Tool{price: price}, nil) when price > 0, do: {:error, :no_team}
  defp ensure_team_can_pay(_tool, _team), do: :ok

  defp pending_request(_tool, nil), do: nil

  defp pending_request(%Tool{id: tool_id} = tool, %Team{id: team_id}) do
    from(l in Loan,
      where: l.tool_id == ^tool_id and l.team_id == ^team_id and l.status == :requested
    )
    |> Repo.one()
    |> case do
      nil -> nil
      loan -> %{loan | tool: tool}
    end
  end

  defp fetch_available_tool(raw_id) do
    with {:ok, id} <- cast_id(raw_id),
         %Tool{available: true} = tool <- Repo.get(Tool, id) do
      {:ok, tool}
    else
      %Tool{} -> {:error, :unavailable}
      _ -> {:error, :not_found}
    end
  end

  defp cast_id(raw_id) when is_binary(raw_id), do: Ecto.UUID.cast(raw_id)
  defp cast_id(_), do: :error

  # Locks the tool's row, so concurrent operations on the same tool run one at a time, and
  # checks that a unit is free: stock minus the loans that are active or still held.
  # `exclude_loan_id` ignores one loan (the request being approved already holds a unit).
  defp reserve_unit(repo, tool_id, now, exclude_loan_id) do
    tool = repo.one(from t in Tool, where: t.id == ^tool_id, lock: "FOR UPDATE")

    cond do
      is_nil(tool) -> {:error, :not_found}
      not tool.available -> {:error, :unavailable}
      tool.stock - open_loans(repo, tool_id, now, exclude_loan_id) <= 0 -> {:error, :out_of_stock}
      true -> {:ok, tool}
    end
  end

  defp open_loans(repo, tool_id, now, exclude_loan_id) do
    query =
      from l in Loan,
        where:
          l.tool_id == ^tool_id and
            (l.status == :active or (l.status == :requested and l.expires_at > ^now))

    query = if exclude_loan_id, do: where(query, [l], l.id != ^exclude_loan_id), else: query

    repo.aggregate(query, :count)
  end

  # Releases requests whose hold has lapsed, so they stop blocking their team's next request.
  defp expire_lapsed_holds(repo, now) do
    {count, _} =
      from(l in Loan, where: l.status == :requested and l.expires_at < ^now)
      |> repo.update_all(set: [status: :expired, updated_at: now])

    count
  end

  defp now, do: DateTime.utc_now() |> DateTime.truncate(:second)
end
