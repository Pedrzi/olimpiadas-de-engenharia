defmodule Ares.Repo.Migrations.CreateEventEconomy do
  use Ecto.Migration

  def change do
    # Possible answers to the companies' questions.
    create table(:answers) do
      add :answer, :text, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:answers, [:answer])

    # Extra profile fields and the judge -> company link.
    alter table(:users) do
      add :display_name, :string
      add :consent_rgpd, :boolean, null: false, default: false
      add :company_id, references(:companies, type: :binary_id, on_delete: :nilify_all)
    end

    create index(:users, [:company_id])

    # Team balance ("saldo de Olímpicos"). It can never go negative.
    alter table(:teams) do
      add :saldo_olimpicos, :integer, null: false, default: 0
    end

    create constraint(:teams, :saldo_olimpicos_non_negative, check: "saldo_olimpicos >= 0")

    # Companies: the code printed in their QR, the reward for visiting and the quiz answer.
    alter table(:companies) do
      add :qr_secret, :uuid, null: false, default: fragment("gen_random_uuid()")
      add :reward_olimpicos, :integer, null: false, default: 15
      add :correct_answer_id, references(:answers, on_delete: :nilify_all)
    end

    create unique_index(:companies, [:qr_secret])
    create constraint(:companies, :reward_olimpicos_non_negative, check: "reward_olimpicos >= 0")

    # Materials sold at the bench for Olímpicos.
    create table(:materials, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :price, :integer, null: false, default: 0
      add :stock, :integer, null: false, default: 0

      timestamps(type: :utc_datetime)
    end

    create constraint(:materials, :price_non_negative, check: "price >= 0")
    create constraint(:materials, :stock_non_negative, check: "stock >= 0")

    # Tools lent at the bench (the price is charged to the team on each loan).
    create table(:tools, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :description, :text
      add :instructions, :text
      add :category, :string
      add :icon, :string
      add :price, :integer, null: false, default: 0
      add :available, :boolean, null: false, default: true
      add :buyable, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create constraint(:tools, :price_non_negative, check: "price >= 0")

    create table(:tool_loans, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :status, :string, null: false, default: "requested"
      # Requested: end of the hold. Active: when the loan is due.
      add :expires_at, :utc_datetime
      add :start_time, :utc_datetime
      add :end_time, :utc_datetime
      add :price, :integer, null: false, default: 0
      add :tool_id, references(:tools, type: :binary_id, on_delete: :restrict), null: false
      add :team_id, references(:teams, type: :binary_id, on_delete: :restrict)
      add :user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :staff_id, references(:users, type: :binary_id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:tool_loans, [:team_id])
    create index(:tool_loans, [:user_id])

    # The lock: at most one pending-or-active loan per tool...
    create unique_index(:tool_loans, [:tool_id],
             where: "status IN ('requested', 'active')",
             name: :tool_loans_one_open_per_tool
           )

    # ...and at most one pending request per team.
    create unique_index(:tool_loans, [:team_id],
             where: "status = 'requested'",
             name: :tool_loans_one_pending_per_team
           )

    # Every change to a team balance. Positive credits, negative debits.
    create table(:transactions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :value, :integer, null: false
      add :description, :string
      add :team_id, references(:teams, type: :binary_id, on_delete: :restrict), null: false
      add :user_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :staff_id, references(:users, type: :binary_id, on_delete: :nilify_all)
      add :material_id, references(:materials, type: :binary_id, on_delete: :nilify_all)
      add :tool_loan_id, references(:tool_loans, type: :binary_id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:transactions, [:team_id])
    create index(:transactions, [:material_id])

    # Recorded when a participant shares their CV with a company (by visiting its QR).
    create table(:cv_shares, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :company_id, references(:companies, type: :binary_id, on_delete: :delete_all),
        null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:cv_shares, [:user_id, :company_id])
  end
end
