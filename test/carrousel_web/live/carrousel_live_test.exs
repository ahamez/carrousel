defmodule CarrouselWeb.CarrouselLiveTest do
  use CarrouselWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Carrousel.PhotoStore

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_lv_" <> Integer.to_string(System.unique_integer([:positive]))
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

    :ok
  end

  test "controls render and next/prev buttons change image", %{conn: conn} do
    # seed some files
    f1 = temp_file("one.jpg")
    f2 = temp_file("two.jpg")
    {:ok, n1} = PhotoStore.save_upload!(f1, "one.jpg")
    {:ok, n2} = PhotoStore.save_upload!(f2, "two.jpg")

    conn = Plug.Test.init_test_session(conn, authed: true)
    {:ok, view, html} = live(conn, ~p"/")

    assert html =~ ~s/id=\"carousel\"/
    assert html =~ "Fullscreen (F)"

    # initial image
    assert html =~ "/photos/#{n1}"

    # click next
    html = view |> element("button", "Next") |> render_click()
    assert html =~ "/photos/#{n2}"

    # click prev back to first
    html = view |> element("button", "Prev") |> render_click()
    assert html =~ "/photos/#{n1}"
  end

  defp temp_file(name) do
    dir =
      Path.join(
        System.tmp_dir!(),
        "carrousel_lv_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(dir)
    path = Path.join(dir, name)
    File.write!(path, :crypto.strong_rand_bytes(64))
    path
  end
end
