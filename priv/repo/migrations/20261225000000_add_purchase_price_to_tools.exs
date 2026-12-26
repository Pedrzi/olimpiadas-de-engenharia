defmodule Ares.Repo.Migrations.AddPurchasePriceToTools do
  use Ecto.Migration

  def change do
    # Price (in Olímpicos) to buy a tool outright. Only meaningful for `buyable` tools;
    # `tools.price` stays the price of a loan.
    alter table(:tools) do
      add :purchase_price, :integer
    end

    create constraint(:tools, :purchase_price_non_negative,
             check: "purchase_price IS NULL OR purchase_price >= 0"
           )

    # Lets a purchase transaction point to the tool that was bought.
    alter table(:transactions) do
      add :tool_id, references(:tools, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:transactions, [:tool_id])
  end
end
