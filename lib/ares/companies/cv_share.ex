defmodule Ares.Companies.CvShare do
  @moduledoc """
  Records that a participant decided to share their CV with a company.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "cv_shares" do
    belongs_to :user, Ares.Accounts.User
    belongs_to :company, Ares.Companies.Company

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc false
  def changeset(cv_share, attrs) do
    cv_share
    |> cast(attrs, [:user_id, :company_id])
    |> validate_required([:user_id, :company_id])
    |> foreign_key_constraint(:user_id)
    |> foreign_key_constraint(:company_id)
    |> unique_constraint([:user_id, :company_id])
  end
end
