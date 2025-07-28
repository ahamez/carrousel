defmodule Carrousel.Photo do
  @moduledoc """
  Context for managing photo uploads and storage.
  """

  defp photos_dir do
    Application.get_env(:carrousel, :photos_dir, "priv/static/uploads/photos")
  end

  def list_photos do
    dir = photos_dir()
    ensure_photos_dir(dir)

    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&is_image_file?/1)
        |> Enum.map(&get_photo_info/1)
        |> Enum.sort_by(& &1.uploaded_at, DateTime)

      {:error, _} ->
        []
    end
  end

  def save_photo(upload) do
    dir = photos_dir()
    ensure_photos_dir(dir)

    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    filename = "#{timestamp}_#{upload.client_name}"
    destination = Path.join(dir, filename)

    case File.cp(upload.path, destination) do
      :ok ->
        {:ok,
         %{
           filename: filename,
           original_name: upload.client_name,
           path: "/uploads/photos/#{filename}",
           uploaded_at: DateTime.utc_now()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp ensure_photos_dir(dir) do
    File.mkdir_p!(dir)
  end

  defp is_image_file?(filename) do
    extension = filename |> Path.extname() |> String.downcase()
    extension in [".jpg", ".jpeg", ".png", ".gif", ".webp"]
  end

  defp get_photo_info(filename) do
    dir = photos_dir()
    path = Path.join(dir, filename)
    {:ok, stat} = File.stat(path)

    %{
      filename: filename,
      path: "/uploads/photos/#{filename}",
      uploaded_at: stat.mtime |> NaiveDateTime.from_erl!() |> DateTime.from_naive!("Etc/UTC")
    }
  end
end
