defmodule Ares.Repo.Migrations.AddStockToToolsAndDropJudgeLink do
  use Ecto.Migration

  def up do
    # Units owned of each tool. Loans temporarily take units out, purchases remove them.
    alter table(:tools) do
      add :stock, :integer, null: false, default: 1
    end

    create constraint(:tools, :stock_non_negative, check: "stock >= 0")

    # With several units per tool, many loans can be open for the same tool at once.
    # `Ares.Tools` now checks the free units under a row lock instead.
    drop_if_exists index(:tool_loans, [:tool_id], name: :tool_loans_one_open_per_tool)

    # Judges are not used: users no longer link to a company.
    alter table(:users) do
      remove :company_id
    end
  end

  def down do
    alter table(:users) do
      add :company_id, references(:companies, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:users, [:company_id])

    create unique_index(:tool_loans, [:tool_id],
             where: "status IN ('requested', 'active')",
             name: :tool_loans_one_open_per_tool
           )

    drop constraint(:tools, :stock_non_negative)

    alter table(:tools) do
      remove :stock
    end
  end
end
