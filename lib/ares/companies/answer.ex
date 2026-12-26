defmodule Ares.Companies.Answer do
  @moduledoc """
  A possible answer to a company question.
  """
  use Ecto.Schema
  import Ecto.Changeset

  schema "answers" do
    field :answer, :string

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(answer, attrs) do
    answer
    |> cast(attrs, [:answer])
    |> validate_required([:answer])
    |> unique_constraint(:answer)
  end
end
