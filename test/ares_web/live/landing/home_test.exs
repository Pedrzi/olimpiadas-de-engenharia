defmodule AresWeb.LandingLive.HomeTest do
  use AresWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Olimpíadas da Engenharia"
  end
end
