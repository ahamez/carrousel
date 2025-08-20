defmodule CarrouselWeb.PhotosControllerTest do
  use CarrouselWeb.ConnCase, async: false

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_ctrl_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    prev = System.get_env("CARROUSEL_PHOTOS_DIR")
    System.put_env("CARROUSEL_PHOTOS_DIR", tmp)

    on_exit(fn ->
      if prev,
        do: System.put_env("CARROUSEL_PHOTOS_DIR", prev),
        else: System.delete_env("CARROUSEL_PHOTOS_DIR")

      File.rm_rf!(tmp)
    end)

    {:ok, photos_dir: tmp}
  end

  test "rejects names that do not match storage pattern", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    conn = get(conn, "/photos/not-a-valid-name.jpg")
    assert response(conn, 404) =~ "Not Found"
  end

  test "404 for missing file even if pattern matches", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    good_name = "20240101120000000-" <> String.duplicate("a", 40) <> ".jpg"
    conn = get(conn, "/photos/" <> good_name)
    assert response(conn, 404) =~ "Not Found"
  end

  test "serves existing file when name matches pattern", %{conn: conn, photos_dir: dir} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    good_name = "20240101120000000-" <> String.duplicate("b", 40) <> ".jpg"
    path = Path.join(dir, good_name)
    File.write!(path, "abc")

    conn = get(conn, "/photos/" <> good_name)
    assert conn.status == 200
    [ctype] = get_resp_header(conn, "content-type")
    assert String.starts_with?(ctype, MIME.from_path(path))
    assert response(conn, 200) == "abc"
  end

  test "unauthenticated access to /photos redirects to /auth", %{conn: conn} do
    # no session set
    good_name = "20240101120000000-" <> String.duplicate("c", 40) <> ".jpg"
    conn = get(conn, "/photos/" <> good_name)
    assert redirected_to(conn, 302) == "/auth"
  end
end
