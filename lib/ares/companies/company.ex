defmodule Ares.Companies.Company do
  @moduledoc """
  Represents companies sponsoring the event.
  """
  use Ecto.Schema
  use Waffle.Ecto.Schema
  import Ecto.Changeset

  @required_fields ~w(name)a
  @optional_fields ~w(url type description area location fair_time reward_olimpicos)a

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "companies" do
    field :name, :string
    field :url, :string
    field :description, :string
    field :area, :string
    field :location, :string
    field :fair_time, :string
    field :logo, Ares.Uploaders.Company.Type
    field :type, Ecto.Enum, values: [:sponsor, :partner], default: :sponsor
    field :reward_olimpicos, :integer, default: 15
    # The code printed in the company's QR. Never cast it and never render it.
    field :qr_secret, Ecto.UUID, read_after_writes: true, redact: true

    belongs_to :correct_answer, Ares.Companies.Answer, type: :id

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(company, attrs) do
    company
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:reward_olimpicos, greater_than_or_equal_to: 0)
  end

  @doc """
  Sets the answer participants must give for this company (admin only).
  """
  def correct_answer_changeset(company, attrs) do
    company
    |> cast(attrs, [:correct_answer_id])
    |> foreign_key_constraint(:correct_answer_id)
  end

  @doc false
  def image_changeset(company, attrs) do
    company
    |> cast_attachments(attrs, [:logo])
  end
end
