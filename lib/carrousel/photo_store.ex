defmodule Carrousel.PhotoStore do
  require Logger

  @moduledoc """
  Handles reading and writing photos to the local filesystem.

  Config:
  - Reads directory from `CARROUSEL_PHOTOS_DIR`, defaults to `./priv/static/photos`.
  - Filenames: <TIMESTAMP>-<SHA-1>.<EXT>
  """

  @default_dir Path.expand("priv/static/photos")

  @spec photos_dir() :: String.t()
  def photos_dir do
    System.get_env("CARROUSEL_PHOTOS_DIR") || @default_dir
  end

  @spec ensure_dir!() :: :ok
  def ensure_dir! do
    dir = photos_dir()
    File.mkdir_p!(dir)
    :ok
  end

  @doc """
  Verifies the photos dir exists and is writable; logs an error if not.
  Intended to be called at app startup (FR-25).
  """
  def verify_writable_log do
    ensure_dir!()
    dir = photos_dir()

    tmp =
      Path.join(
        dir,
        ".carrousel_write_check_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    writable =
      case File.write(tmp, "ok") do
        :ok ->
          _ = File.rm(tmp)
          true

        {:error, reason} ->
          Logger.error("CARROUSEL_PHOTOS_DIR not writable: #{dir} reason=#{inspect(reason)}")
          false
      end

    Application.put_env(:carrousel, :photos_dir_writable, writable)

    unless writable do
      Application.put_env(:carrousel, :photos_dir_path, dir)
    end

    :ok
  rescue
    e ->
      Logger.error(
        "CARROUSEL_PHOTOS_DIR check failed: #{photos_dir()} error=#{Exception.message(e)}"
      )

      Application.put_env(:carrousel, :photos_dir_writable, false)
      :ok
  end

  def photos_dir_writable? do
    Application.get_env(:carrousel, :photos_dir_writable, true)
  end

  @spec list_photos() :: [String.t()]
  def list_photos do
    ensure_dir!()
    dir = photos_dir()

    dir
    |> File.ls!()
    |> Enum.filter(&valid_photo_filename?/1)
    |> Enum.map(&extract_photo_info(dir, &1))
    |> Enum.sort_by(fn {_name, ts, mtime} -> {ts, mtime} end)
    |> Enum.map(fn {name, _ts, _mtime} -> "/photos/" <> name end)
  end

  @spec save_upload!(binary(), String.t()) :: {:ok, String.t()} | {:skipped_duplicate, String.t()}
  def save_upload!(src_path, client_name) do
    ensure_dir!()
    ext = Path.extname(client_name) |> String.trim_leading(".")
    dir = photos_dir()

    # FR-35: skip duplicate files by SHA-1, keeping the first uploaded
    src_hash = sha1_file(src_path)

    case Carrousel.PhotoIndex.lookup(src_hash) do
      {:ok, existing_name} ->
        Logger.info(
          "Upload skipped as duplicate",
          event: :duplicate,
          existing: existing_name
        )

        {:skipped_duplicate, existing_name}

      :not_found ->
        ts = next_timestamp_ms()
        filename = Carrousel.PhotoName.build(ts, src_hash, ext)
        dest = Path.join(dir, filename)
        File.cp!(src_path, dest)
        handle_index_insert(src_hash, filename, dest)
    end
  end

  @doc """
  Deletes a stored photo by filename and removes its index entry.
  Returns :ok or :not_found if the file does not exist.
  """
  @spec delete!(String.t()) :: :ok | :not_found
  def delete!(filename) when is_binary(filename) do
    ensure_dir!()
    dir = photos_dir()
    path = Path.join(dir, filename)

    case File.rm(path) do
      :ok ->
        case Carrousel.PhotoName.hash(filename) do
          nil ->
            :ok

          hash ->
            _ = Carrousel.PhotoIndex.delete(hash, filename)
            :ok
        end

      {:error, :enoent} ->
        :not_found

      {:error, _reason} ->
        :not_found
    end
  end

  defp handle_index_insert(hash, filename, dest) do
    case Carrousel.PhotoIndex.put(hash, filename) do
      :ok ->
        {:ok, filename}

      :exists ->
        existing =
          case Carrousel.PhotoIndex.lookup(hash) do
            {:ok, name} -> name
            :not_found -> filename
          end

        if existing != filename do
          _ = File.rm(dest)

          Logger.info(
            "Upload skipped as duplicate on index insert",
            event: :duplicate,
            existing: existing
          )

          {:skipped_duplicate, existing}
        else
          {:ok, filename}
        end
    end
  end

  defp valid_photo_filename?(name), do: Carrousel.PhotoName.valid?(name)

  defp extract_photo_info(dir, name) do
    ts = Carrousel.PhotoName.timestamp(name) || 0

    mtime =
      case File.stat(Path.join(dir, name)) do
        {:ok, %File.Stat{mtime: m}} -> m
        _ -> {0, 0, 0}
      end

    {name, ts, mtime}
  end

  defp sha1_file(path) do
    data = File.read!(path)
    :crypto.hash(:sha, data) |> Base.encode16(case: :lower)
  end

  defp timestamp_ms do
    now = DateTime.utc_now()

    ms =
      now.microsecond |> elem(0) |> div(1000) |> Integer.to_string() |> String.pad_leading(3, "0")

    Calendar.strftime(now, "%Y%m%d%H%M%S") <> ms
  end

  defp next_timestamp_ms do
    ts_int = timestamp_ms() |> String.to_integer()
    last = Application.get_env(:carrousel, :last_upload_ts)
    next = if is_integer(last) and ts_int <= last, do: last + 1, else: ts_int
    Application.put_env(:carrousel, :last_upload_ts, next)
    Integer.to_string(next)
  end
end
