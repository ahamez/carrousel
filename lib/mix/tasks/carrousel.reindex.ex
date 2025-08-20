defmodule Mix.Tasks.Carrousel.Reindex do
  @moduledoc """
  Rebuilds the ETS-backed SHA-1 index of stored photos.

      mix carrousel.reindex

  This task is useful if files under CARROUSEL_PHOTOS_DIR were added,
  removed, or modified outside the application.
  """
  @shortdoc "Rebuild photo hash index"
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Task.run("app.start")
    dir = Carrousel.PhotoStore.photos_dir()
    IO.puts("Reindexing photos in #{dir}…")

    case Carrousel.PhotoIndex.reindex() do
      {:ok, count} -> IO.puts("Indexed #{count} file(s)")
      other -> IO.puts("Unexpected response: #{inspect(other)}")
    end
  end
end
