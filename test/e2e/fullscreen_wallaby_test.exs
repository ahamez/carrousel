if System.get_env("RUN_E2E") == "1" do
  defmodule Carrousel.E2E.FullscreenWallabyTest do
    use ExUnit.Case, async: false
    use Wallaby.Feature
    @moduletag :e2e

    alias Carrousel.PhotoStore

    setup do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")

      tmp =
        Path.join(
          System.tmp_dir!(),
          "carrousel_photos_e2e_" <> Integer.to_string(System.unique_integer([:positive]))
        )

      File.rm_rf!(tmp)
      File.mkdir_p!(tmp)
      System.put_env("CARROUSEL_PHOTOS_DIR", tmp)

      on_exit(fn ->
        File.rm_rf!(tmp)
      end)

      # seed a couple of images
      {:ok, _} = PhotoStore.save_upload!(make_file("a.jpg"), "a.jpg")
      {:ok, _} = PhotoStore.save_upload!(make_file("b.png"), "b.png")

      :ok
    end

    feature "fullscreen button toggles class", %{session: session} do
      session
      |> visit("/auth")
      |> fill_in(Wallaby.Query.css("input[name=code]"), with: "123456")
      |> click(Wallaby.Query.css("button[type=submit]"))
      |> assert_has(Wallaby.Query.css("#carousel"))

      # Assert not fullscreen initially
      refute_has(session, Wallaby.Query.css("#carousel.is-fullscreen"))

      # Click the Fullscreen button and check class presence
      session
      |> click(Wallaby.Query.css("button#fullscreen-btn"))
      |> assert_has(Wallaby.Query.css("#carousel.is-fullscreen"))
    end

    defp make_file(name) do
      dir =
        Path.join(
          System.tmp_dir!(),
          "carrousel_e2e_" <> Integer.to_string(System.unique_integer([:positive]))
        )

      File.mkdir_p!(dir)
      path = Path.join(dir, name)
      File.write!(path, :crypto.strong_rand_bytes(64))
      path
    end
  end
else
  defmodule Carrousel.E2E.FullscreenWallabyTest do
    use ExUnit.Case
    @moduletag :e2e
    test "skipped", do: :ok
  end
end
