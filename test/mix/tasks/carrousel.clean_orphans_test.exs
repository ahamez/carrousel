defmodule Mix.Tasks.Carrousel.CleanOrphansTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO
  alias Mix.Tasks.Carrousel.CleanOrphans

  setup do
    # Create temporary directory for test
    tmp_dir =
      Path.join(
        System.tmp_dir!(),
        "carrousel_clean_orphans_test_" <>
          Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(tmp_dir)

    # Store original photos dir and override for test
    original_dir = System.get_env("CARROUSEL_PHOTOS_DIR")
    System.put_env("CARROUSEL_PHOTOS_DIR", tmp_dir)

    # Clean up the temporary directory and rebuild index
    {:ok, _count} = Carrousel.PhotoIndex.reindex()

    on_exit(fn ->
      File.rm_rf!(tmp_dir)

      if original_dir do
        System.put_env("CARROUSEL_PHOTOS_DIR", original_dir)
      else
        System.delete_env("CARROUSEL_PHOTOS_DIR")
      end

      # Rebuild index with original directory
      {:ok, _count} = Carrousel.PhotoIndex.reindex()
    end)

    %{photos_dir: tmp_dir}
  end

  describe "run/1" do
    test "reports clean state when index and files are in sync", %{photos_dir: dir} do
      # Create a file and reindex to sync
      _filename = create_test_file(dir, "test content")
      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 1"
      assert output =~ "Files on disk: 1"
      assert output =~ "Index orphans: 0"
      assert output =~ "Unindexed files: 0"
      assert output =~ "Index is in sync with disk."
      refute output =~ "Consider running: mix carrousel.reindex"
    end

    test "reports index orphans when index entry has no corresponding file", %{photos_dir: _dir} do
      # Create file, index it, then delete the file to create orphan
      orphan_filename = "20240101120000000-" <> String.duplicate("a", 40) <> ".jpg"
      path = Path.join(Carrousel.PhotoStore.photos_dir(), orphan_filename)
      File.write!(path, "orphan content")
      {:ok, _count} = Carrousel.PhotoIndex.reindex()
      File.rm!(path)

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 1"
      assert output =~ "Files on disk: 0"
      assert output =~ "Index orphans: 1"
      assert output =~ "Unindexed files: 0"
      assert output =~ "Index orphans (first 20):"
      assert output =~ orphan_filename
      assert output =~ "Consider running: mix carrousel.reindex"
    end

    test "reports unindexed files when file exists but not in index", %{photos_dir: dir} do
      # Create file without indexing it
      filename = create_test_file(dir, "unindexed content")

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 0"
      assert output =~ "Files on disk: 1"
      assert output =~ "Index orphans: 0"
      assert output =~ "Unindexed files: 1"
      assert output =~ "Unindexed files (first 20):"
      assert output =~ filename
      assert output =~ "Consider running: mix carrousel.reindex"
    end

    test "reports both orphans and unindexed files", %{photos_dir: dir} do
      # Create and index a file, then delete it to create orphan
      orphan_filename = "20240101120000000-" <> String.duplicate("b", 40) <> ".jpg"
      orphan_path = Path.join(dir, orphan_filename)
      File.write!(orphan_path, "orphan content")

      # Create indexed file
      _indexed_filename = create_test_file(dir, "indexed content")

      # Index both files
      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      # Delete orphan file and create unindexed file
      File.rm!(orphan_path)
      unindexed_filename = create_test_file(dir, "unindexed")

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 2"
      assert output =~ "Files on disk: 2"
      assert output =~ "Index orphans: 1"
      assert output =~ "Unindexed files: 1"
      assert output =~ "Index orphans (first 20):"
      assert output =~ orphan_filename
      assert output =~ "Unindexed files (first 20):"
      assert output =~ unindexed_filename
      assert output =~ "Consider running: mix carrousel.reindex"
    end

    test "limits output to first 20 orphans and unindexed files", %{photos_dir: dir} do
      # Create 25 files and index them
      indexed_files =
        for i <- 1..25 do
          filename = "20240101120000000-" <> String.pad_leading("#{i}", 40, "0") <> ".jpg"
          path = Path.join(dir, filename)
          File.write!(path, "content #{i}")
          {filename, path}
        end

      # Index all files
      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      # Delete the files to create orphans, then create new unindexed files
      for {_filename, path} <- indexed_files do
        File.rm!(path)
      end

      # Create 25 unindexed files
      _unindexed_files =
        for i <- 1..25 do
          create_test_file(dir, "new content #{i}")
        end

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 25"
      assert output =~ "Files on disk: 25"
      assert output =~ "Index orphans: 25"
      assert output =~ "Unindexed files: 25"

      # Split output into sections
      lines = String.split(output, "\n")

      # Find orphan section (after "Index orphans (first 20):")
      orphan_start = Enum.find_index(lines, &String.contains?(&1, "Index orphans (first 20):"))

      unindexed_start =
        Enum.find_index(lines, &String.contains?(&1, "Unindexed files (first 20):"))

      # Count orphan entries (between orphan_start and unindexed_start)
      orphan_lines =
        if orphan_start && unindexed_start do
          lines
          |> Enum.slice((orphan_start + 1)..(unindexed_start - 1))
          |> Enum.filter(&String.starts_with?(&1, "  "))
        else
          []
        end

      # Count unindexed entries (after unindexed_start)
      unindexed_lines =
        if unindexed_start do
          lines
          |> Enum.drop(unindexed_start + 1)
          |> Enum.filter(&String.starts_with?(&1, "  "))
        else
          []
        end

      # Should show exactly 20 of each (limited by the code)
      assert length(orphan_lines) == 20
      assert length(unindexed_lines) == 20

      # Check the output mentions the limit
      assert output =~ "first 20"
    end

    test "handles empty photos directory", %{photos_dir: _dir} do
      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Index entries: 0"
      assert output =~ "Files on disk: 0"
      assert output =~ "Index orphans: 0"
      assert output =~ "Unindexed files: 0"
      assert output =~ "Index is in sync with disk."
    end

    test "ignores files that don't match photo filename pattern", %{photos_dir: dir} do
      # Create files with invalid patterns
      File.write!(Path.join(dir, "invalid.jpg"), "content")
      File.write!(Path.join(dir, "not-a-photo.png"), "content")
      File.write!(Path.join(dir, "20240101-short.jpg"), "content")

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert output =~ "Files on disk: 0"
      assert output =~ "Index is in sync with disk."
    end

    test "creates photos directory if it doesn't exist" do
      non_existent_dir = Path.join(System.tmp_dir!(), "non_existent_photos")
      File.rm_rf!(non_existent_dir)

      original_dir = System.get_env("CARROUSEL_PHOTOS_DIR")
      System.put_env("CARROUSEL_PHOTOS_DIR", non_existent_dir)

      output =
        capture_io(fn ->
          CleanOrphans.run([])
        end)

      assert File.dir?(non_existent_dir)
      assert output =~ "Files on disk: 0"

      # Restore original directory and clean up
      if original_dir do
        System.put_env("CARROUSEL_PHOTOS_DIR", original_dir)
      else
        System.delete_env("CARROUSEL_PHOTOS_DIR")
      end

      File.rm_rf!(non_existent_dir)
      {:ok, _count} = Carrousel.PhotoIndex.reindex()
    end
  end

  defp create_test_file(dir, content) do
    # Generate a valid filename pattern
    timestamp = "20240101120000000"
    hash = compute_sha1(content)
    filename = "#{timestamp}-#{hash}.jpg"
    path = Path.join(dir, filename)
    File.write!(path, content)
    filename
  end

  defp compute_sha1(content) do
    :crypto.hash(:sha, content) |> Base.encode16(case: :lower)
  end
end
