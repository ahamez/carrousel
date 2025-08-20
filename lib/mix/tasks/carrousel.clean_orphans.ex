defmodule Mix.Tasks.Carrousel.CleanOrphans do
  @moduledoc """
  Finds index entries without files (index orphans) and files without index (unindexed).

      mix carrousel.clean_orphans

  This task is read-only; it reports findings and suggests running reindex.
  """
  @shortdoc "Report index orphans and unindexed files"
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Task.run("app.start")
    dir = Carrousel.PhotoStore.photos_dir()
    IO.puts("Scanning photos in #{dir}…")

    index_entries = Carrousel.PhotoIndex.entries()

    index_orphans =
      for {hash, filename} <- index_entries,
          file_missing?(dir, filename),
          do: {hash, filename}

    files = list_photo_files(dir)

    unindexed =
      for name <- files,
          :not_found <- [Carrousel.PhotoIndex.lookup(sha1_file(Path.join(dir, name)))],
          do: name

    IO.puts("Index entries: #{length(index_entries)}")
    IO.puts("Files on disk: #{length(files)}")
    IO.puts("Index orphans: #{length(index_orphans)}")
    IO.puts("Unindexed files: #{length(unindexed)}")

    if index_orphans != [] do
      IO.puts("\nIndex orphans (first 20):")

      Enum.take(index_orphans, 20)
      |> Enum.each(fn {hash, filename} -> IO.puts("  #{filename} (#{hash})") end)
    end

    if unindexed != [] do
      IO.puts("\nUnindexed files (first 20):")

      Enum.take(unindexed, 20)
      |> Enum.each(&IO.puts("  " <> &1))
    end

    if index_orphans != [] or unindexed != [] do
      IO.puts("\nConsider running: mix carrousel.reindex")
    else
      IO.puts("\nIndex is in sync with disk.")
    end
  end

  defp file_missing?(dir, filename), do: not File.exists?(Path.join(dir, filename))

  defp list_photo_files(dir) do
    File.mkdir_p!(dir)

    dir
    |> File.ls!()
    |> Enum.filter(&Carrousel.PhotoName.valid?/1)
  end

  defp sha1_file(path) do
    data = File.read!(path)
    :crypto.hash(:sha, data) |> Base.encode16(case: :lower)
  end
end
