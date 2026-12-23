defmodule AresWeb.Plugs.Locale do
  @moduledoc """
  Handles locale selection for both HTTP requests (Plug) and LiveView sessions (`on_mount`).
  """
  import Plug.Conn

  @supported_locales ~w(pt en)
  @default_locale "pt"

  @doc """
  Returns the list of supported locale codes.
  """
  def supported_locales, do: @supported_locales

  @doc """
  Returns the default locale code.
  """
  def default_locale, do: @default_locale

  @doc """
  Validates a locale value and falls back to the default locale when unsupported.
  """
  def normalize_locale(locale) when locale in @supported_locales, do: locale
  def normalize_locale(_locale), do: @default_locale

  @doc false
  def init(opts), do: opts

  @doc """
  Reads the locale from the HTTP session, configures Gettext, and assigns `:locale`.
  """
  def call(conn, _opts) do
    locale =
      conn
      |> get_session(:locale)
      |> normalize_locale()

    Gettext.put_locale(AresWeb.Gettext, locale)
    assign(conn, :locale, locale)
  end

  @doc """
  Reads the locale from the LiveView session, configures Gettext, and assigns `:locale`.
  """
  def on_mount(:set_locale, _params, session, socket) do
    locale =
      session["locale"]
      |> normalize_locale()

    Gettext.put_locale(AresWeb.Gettext, locale)
    {:cont, Phoenix.Component.assign(socket, :locale, locale)}
  end
end
