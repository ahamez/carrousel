defmodule CarrouselWeb.RouterAuthTest do
  use CarrouselWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  test "unauthenticated / redirects to /auth", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert redirected_to(conn, 302) == "/auth"
  end

  test "authenticated / renders", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, _view, html} = live(conn, ~p"/")
    assert html =~ ~s/id="carousel"/
    assert html =~ "Upload photo"
  end
end
