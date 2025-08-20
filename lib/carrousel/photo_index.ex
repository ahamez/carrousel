defmodule Carrousel.PhotoIndex do
  @moduledoc """
  ETS-backed SHA-1 index of stored photos to avoid rescanning the disk
  for duplicate detection. On startup, builds an index of existing files
  and then serves lookups/inserts for uploads.
  """

  use GenServer

  @table :carrousel_photo_index

  # Public API

  def start_link(_args) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Looks up a filename by SHA-1 hash. Returns {:ok, filename} or :not_found.
  """
  def lookup(hash) when is_binary(hash) do
    case :ets.lookup(@table, hash) do
      [{^hash, filename}] -> {:ok, filename}
      _ -> :not_found
    end
  end

  @doc """
  Inserts a hash->filename mapping if absent. Returns :ok or :exists.
  """
  def put(hash, filename) when is_binary(hash) and is_binary(filename) do
    case :ets.insert_new(@table, {hash, filename}) do
      true -> :ok
      false -> :exists
    end
  end

  @doc """
  Returns all entries in the index as a list of {hash, filename}.
  """
  def entries do
    :ets.tab2list(@table)
  end

  @doc """
  Returns the number of entries in the index.
  """
  def count do
    case :ets.info(@table, :size) do
      n when is_integer(n) -> n
      _ -> 0
    end
  end

  @doc """
  Rebuilds the index by rescanning the photos directory.
  Returns {:ok, count} with the number of indexed files.
  """
  def reindex do
    GenServer.call(__MODULE__, :reindex, :infinity)
  end

  @doc """
  Removes an entry for the given hash if it maps to the given filename.
  Returns :ok or :not_found.
  """
  @spec delete(String.t(), String.t()) :: :ok | :not_found
  def delete(hash, filename) when is_binary(hash) and is_binary(filename) do
    case :ets.lookup(@table, hash) do
      [{^hash, ^filename}] ->
        :ets.delete(@table, hash)
        :ok

      [] ->
        :not_found

      _other ->
        :ok
    end
  end

  # GenServer callbacks

  @impl true
  def init(state) do
    # Create ETS table
    _ = :ets.new(@table, [:set, :named_table, :public, read_concurrency: true])
    # Build initial index synchronously to ensure duplicate detection from the start
    _ = rebuild_table()
    {:ok, state}
  end

  @impl true
  def handle_call(:reindex, _from, state) do
    count = rebuild_table()
    {:reply, {:ok, count}, state}
  end

  # Local helpers
  defp sha1_file(path) do
    case File.read(path) do
      {:ok, data} ->
        :crypto.hash(:sha, data) |> Base.encode16(case: :lower)

      {:error, reason} ->
        require Logger
        Logger.warning("Failed to read file for indexing: #{path} - #{inspect(reason)}")
        # Return a consistent hash for unreadable files so they don't cause crashes
        :crypto.hash(:sha, "UNREADABLE_FILE_#{path}") |> Base.encode16(case: :lower)
    end
  end

  defp rebuild_table do
    dir = Carrousel.PhotoStore.photos_dir()
    File.mkdir_p!(dir)

    :ets.delete_all_objects(@table)

    files =
      dir
      |> File.ls!()
      |> Enum.filter(&Carrousel.PhotoName.valid?/1)

    Enum.reduce(files, 0, fn name, acc -> acc + maybe_index_file(dir, name) end)
  end

  defp maybe_index_file(dir, name) do
    path = Path.join(dir, name)

    if File.regular?(path) do
      hash = sha1_file(path)
      if :ets.insert_new(@table, {hash, name}), do: 1, else: 0
    else
      0
    end
  end
end
