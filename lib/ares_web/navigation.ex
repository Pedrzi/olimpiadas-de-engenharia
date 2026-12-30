defmodule AresWeb.Navigation do
  @moduledoc """
  Decides which pages each kind of user sees in the menus and where they land after logging in.

  Staff (and admins) get the staff panel, people in a team are participants, and everyone else
  who is logged in is a visitor.
  """
  use AresWeb, :verified_routes
  use Gettext, backend: AresWeb.Gettext

  alias Ares.Accounts.User

  @doc "Returns `:guest`, `:staff`, `:participant` or `:visitor`."
  def kind(nil), do: :guest

  def kind(user) do
    cond do
      User.staff?(user) -> :staff
      user.team_id -> :participant
      true -> :visitor
    end
  end

  @doc "The page a user lands on after logging in."
  def home_path(user) do
    case kind(user) do
      :staff -> ~p"/staff"
      :participant -> ~p"/app/equipa"
      _ -> ~p"/app/empresas"
    end
  end

  @doc "The menu entries for a user, in order. Guests only get them in the top bar."
  def items(user) do
    user |> kind() |> keys() |> Enum.map(&item/1)
  end

  defp keys(:guest), do: [:schedule, :companies]
  defp keys(:staff), do: [:staff, :schedule, :companies]
  defp keys(:participant), do: [:team, :schedule, :companies, :tools]
  defp keys(:visitor), do: [:schedule, :companies, :profile]

  defp item(:staff) do
    %{key: :staff, label: gettext("Staff"), icon: "hero-qr-code", path: ~p"/staff"}
  end

  defp item(:team) do
    %{key: :team, label: gettext("Equipa"), icon: "hero-user-group", path: ~p"/app/equipa"}
  end

  defp item(:schedule) do
    %{
      key: :schedule,
      label: gettext("Cronograma"),
      icon: "hero-calendar-days",
      path: ~p"/app/cronograma"
    }
  end

  defp item(:companies) do
    %{
      key: :companies,
      label: gettext("Empresas"),
      icon: "hero-building-office-2",
      path: ~p"/app/empresas"
    }
  end

  defp item(:tools) do
    %{
      key: :tools,
      label: gettext("Ferramentas"),
      icon: "hero-wrench-screwdriver",
      path: ~p"/app/ferramentas"
    }
  end

  defp item(:profile) do
    %{key: :profile, label: gettext("Perfil"), icon: "hero-user-circle", path: ~p"/app/profile"}
  end
end
