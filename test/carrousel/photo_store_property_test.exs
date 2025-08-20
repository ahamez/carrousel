defmodule Carrousel.PhotoStorePropertyTest do
  use ExUnit.Case, async: false
  use ExUnitProperties
  alias Carrousel.PhotoStore

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    # set env for this test run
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

  property "saved filename matches pattern" do
    check all(ext <- gen_extension()) do
      # isolate dir content per run
      File.rm_rf!(PhotoStore.photos_dir())
      File.mkdir_p!(PhotoStore.photos_dir())
      path = make_temp_file()
      on_exit(fn -> File.rm_rf!(Path.dirname(path)) end)
      {:ok, filename} = PhotoStore.save_upload!(path, "client#{ext}")
      assert filename =~ ~r/^\d{14,}-[a-f0-9]{40}\.[A-Za-z0-9]+$/
    end
  end

  property "list_photos returns insertion order" do
    check all(exts <- list_of(gen_extension(), min_length: 1, max_length: 15)) do
      # isolate dir content per run
      File.rm_rf!(PhotoStore.photos_dir())
      File.mkdir_p!(PhotoStore.photos_dir())
      # Save sequentially and capture file names
      names =
        for ext <- exts do
          path = make_temp_file()
          {:ok, filename} = PhotoStore.save_upload!(path, "client#{ext}")
          filename
        end

      listed = PhotoStore.list_photos() |> Enum.map(&Path.basename/1)
      assert listed == names
    end
  end

  defp make_temp_file do
    dir =
      Path.join(
        System.tmp_dir!(),
        "carrousel_upload_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(dir)
    path = Path.join(dir, "temp.bin")
    File.write!(path, :crypto.strong_rand_bytes(16))
    path
  end

  defp gen_extension do
    one_of([
      constant(".jpg"),
      constant(".jpeg"),
      constant(".png"),
      constant(".gif"),
      map(string(:alphanumeric, min_length: 1, max_length: 4), &("." <> &1))
    ])
  end
end
