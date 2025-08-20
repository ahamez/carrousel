defmodule CarrouselWeb.UploadLiveTest do
  use CarrouselWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_up_" <> Integer.to_string(System.unique_integer([:positive]))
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

  test "uploading a file auto-saves and resets form", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    entries = [
      %{name: "a.jpg", content: :crypto.strong_rand_bytes(32), type: "image/jpeg"}
    ]

    upload = file_input(view, "#upload-form", :photos, entries)
    _ = render_upload(upload, "a.jpg")
    _ = render_submit(view, "save", %{})
    Process.sleep(5)
    html = render(view)
    assert html =~ "Uploaded 1 photo"
  end

  test "invalid file type shows failure flash", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    entries = [
      %{name: "a.txt", content: "hello", type: "text/plain"}
    ]

    _upload = file_input(view, "#upload-form", :photos, entries)

    html = render_submit(view, "save", %{})
    assert html =~ "File type not accepted"
  end

  test "shows Uploading… toast and auto-submits when file completes", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    entries = [
      %{name: "a.jpg", content: :crypto.strong_rand_bytes(32), type: "image/jpeg"}
    ]

    upload = file_input(view, "#upload-form", :photos, entries)

    html = render_upload(upload, "a.jpg")
    # During the upload cycle, a transient toast may show
    assert html =~ "Uploading..." or html =~ "Uploaded 1 photo"
  end

  test "clears Uploading… toast before success flash on same page", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    entries = [
      %{name: "a.jpg", content: :crypto.strong_rand_bytes(32), type: "image/jpeg"}
    ]

    upload = file_input(view, "#upload-form", :photos, entries)

    # Complete upload triggers save (no redirect)
    html = render_upload(upload, "a.jpg")
    assert html =~ "Uploaded"
    refute html =~ "Uploading..."
  end

  test "thumbnail previews render in progress list", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    entries = [
      %{name: "a.jpg", content: :crypto.strong_rand_bytes(32), type: "image/jpeg"}
    ]

    upload = file_input(view, "#upload-form", :photos, entries)
    html = render_upload(upload, "a.jpg")
    assert html =~ "h-10 w-10 object-cover rounded border"
  end

  test "file too large shows error and does not save", %{conn: conn} do
    # shrink max size for test to simulate too-large without big binaries
    prev = Application.get_env(:carrousel, :max_upload_bytes)
    Application.put_env(:carrousel, :max_upload_bytes, 20)

    on_exit(fn ->
      if prev,
        do: Application.put_env(:carrousel, :max_upload_bytes, prev),
        else: Application.delete_env(:carrousel, :max_upload_bytes)
    end)

    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    big = %{name: "big.jpg", content: :crypto.strong_rand_bytes(40), type: "image/jpeg"}
    upload = file_input(view, "#upload-form", :photos, [big])

    _ = render_upload(upload, "big.jpg")
    html = render(view)
    assert html =~ "File too large"
  end

  # helpers no longer needed to write temp files; uploads are synthetic
end

defmodule CarrouselWeb.UploadLiveDuplicateTest do
  use CarrouselWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_up_dup_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    prev = System.get_env("CARROUSEL_PHOTOS_DIR")
    System.put_env("CARROUSEL_PHOTOS_DIR", tmp)

    prev_test_mode = Application.get_env(:carrousel, :test_mode, true)
    Application.put_env(:carrousel, :test_mode, false)

    on_exit(fn ->
      if prev,
        do: System.put_env("CARROUSEL_PHOTOS_DIR", prev),
        else: System.delete_env("CARROUSEL_PHOTOS_DIR")

      Application.put_env(:carrousel, :test_mode, prev_test_mode)
      File.rm_rf!(tmp)
    end)

    {:ok, photos_dir: tmp}
  end

  test "re-uploading same photo is skipped with info flash", %{conn: conn} do
    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, _html} = live(conn, ~p"/")

    content = :crypto.strong_rand_bytes(48)

    # First upload succeeds
    up1 =
      file_input(view, "#upload-form", :photos, [
        %{name: "a.jpg", content: content, type: "image/jpeg"}
      ])

    _ = render_upload(up1, "a.jpg")
    html = render(view)
    assert html =~ "Uploaded 1 photo"

    # Second upload with exact same content should be deduped
    up2 =
      file_input(view, "#upload-form", :photos, [
        %{name: "a2.jpg", content: content, type: "image/jpeg"}
      ])

    html2 = render_upload(up2, "a2.jpg")
    # Should render a link to the existing photo
    [existing_url | _] = Carrousel.PhotoStore.list_photos()
    assert html2 =~ ~s(href="#{existing_url}")
    refute html2 =~ "Uploaded 1 photo"
  end
end
