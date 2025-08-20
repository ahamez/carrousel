defmodule Carrousel.PhotoStoreDuplicateTest do
  use ExUnit.Case, async: false
  alias Carrousel.PhotoStore

  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "carrousel_photos_dup_" <> Integer.to_string(System.unique_integer([:positive]))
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

  test "save_upload! skips duplicates by SHA-1" do
    data = :crypto.strong_rand_bytes(64)
    p1 = temp_file("one.jpg", data)
    p2 = temp_file("two.jpg", data)

    assert {:ok, fname1} = PhotoStore.save_upload!(p1, "one.jpg")
    assert {:skipped_duplicate, ^fname1} = PhotoStore.save_upload!(p2, "two.jpg")
  end

  defp temp_file(name, content) do
    dir =
      Path.join(
        System.tmp_dir!(),
        "carrousel_dup_src_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(dir)
    path = Path.join(dir, name)
    File.write!(path, content)
    path
  end
end
