defmodule CarrouselWeb.BannerTest do
  use CarrouselWeb.ConnCase, async: true

  test "shows unwritable banner when flagged", %{conn: conn} do
    Application.put_env(:carrousel, :photos_dir_writable, false)
    Application.put_env(:carrousel, :photos_dir_path, "/unwritable")
    conn = get(conn, ~p"/auth")
    assert html_response(conn, 200) =~ "Photos directory is not writable"
  after
    Application.delete_env(:carrousel, :photos_dir_writable)
    Application.delete_env(:carrousel, :photos_dir_path)
  end
end
