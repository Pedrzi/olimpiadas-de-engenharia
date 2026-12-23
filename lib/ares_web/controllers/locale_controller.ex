defmodule AresWeb.LocaleController do
  @moduledoc """
  Persists the user's selected locale in the session and redirects back safely.
  """
  use AresWeb, :controller

  alias AresWeb.Plugs.Locale

  def update(conn, %{"locale" => locale_param}) do
    locale = Locale.normalize_locale(locale_param)

    conn
    |> put_session(:locale, locale)
    |> redirect(to: safe_return_to(conn))
  end

  defp safe_return_to(conn) do
    with [referer | _] <- get_req_header(conn, "referer"),
         %URI{scheme: scheme, host: host, path: raw_path, query: query} <- URI.parse(referer),
         true <- scheme in ["http", "https"] and host == conn.host,
         path <- raw_path || "/",
         true <-
           String.starts_with?(path, "/") and
             not String.starts_with?(path, "//") and
             not String.starts_with?(path, "/locale/") do
      if is_binary(query) and query != "" do
        "#{path}?#{query}"
      else
        path
      end
    else
      _ -> "/"
    end
  end
end
