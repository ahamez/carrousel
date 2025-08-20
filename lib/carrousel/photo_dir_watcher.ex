defmodule Carrousel.PhotoDirWatcher do
  @moduledoc """
  Watches the photos directory and triggers a reindex when files are added
  directly via the filesystem, per spec. Uses FileSystem to watch for changes
  and debounces rapid events.
  """
  use GenServer

  @debounce_ms 200

  def start_link(_args) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(state) do
    dir = Carrousel.PhotoStore.photos_dir()
    File.mkdir_p!(dir)

    {:ok, watcher_pid} = FileSystem.start_link(dirs: [dir])
    FileSystem.subscribe(watcher_pid)

    # Initial normalization + index build to pick up pre-existing files
    _ = normalize_and_reindex()

    {:ok, Map.put(state, :watcher, watcher_pid)}
  end

  @impl true
  def handle_info({:file_event, _watcher_pid, {_path, _events}}, state) do
    # Any change under the photos dir may add files; debounce reindexing
    schedule_reindex()
    {:noreply, state}
  end

  def handle_info({:file_event, _watcher_pid, :stop}, state), do: {:noreply, state}

  def handle_info(:debounced_reindex, state) do
    # Normalize any non-conforming files (rename + index), then reindex
    _ = normalize_and_reindex()
    {:noreply, state}
  end

  # All changes are driven by :file_system events; no polling fallback

  defp schedule_reindex do
    Process.send_after(self(), :debounced_reindex, @debounce_ms)
  end

  defp normalize_and_reindex do
    dir = Carrousel.PhotoStore.photos_dir()
    File.mkdir_p!(dir)
    entries = list_entries(dir)

    normalized_count =
      Enum.reduce(entries, 0, fn name, acc -> acc + normalize_entry(dir, name) end)

    log_reindex(normalized_count)
  end

  defp list_entries(dir) do
    case File.ls(dir) do
      {:ok, list} -> list
      _ -> []
    end
  end

  defp normalize_entry(dir, name) do
    if needs_normalization?(name) and image_ext?(name) do
      path = Path.join(dir, name)

      try do
        case Carrousel.PhotoStore.save_upload!(path, name) do
          {:ok, _filename} -> :ok
          {:skipped_duplicate, _existing} -> :ok
        end

        _ = File.rm(path)
        1
      rescue
        _ -> 0
      catch
        :exit, _ -> 0
      end
    else
      0
    end
  end

  defp log_reindex(normalized_count) do
    case Carrousel.PhotoIndex.reindex() do
      {:ok, count} ->
        require Logger

        Logger.info("Reindexed photos",
          event: :reindex,
          normalized: normalized_count,
          index_count: count
        )

        {:ok, count}

      other ->
        other
    end
  end

  defp needs_normalization?(name), do: not Carrousel.PhotoName.valid?(name)

  defp image_ext?(name) do
    ext = String.downcase(Path.extname(name))
    ext in [".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tiff"]
  end
end
