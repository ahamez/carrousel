defmodule CarrouselWeb.PhotosController do
  use CarrouselWeb, :controller

  @doc """
  Serves files from the configured photos directory at /photos/:name.
  This enables runtime-configured `CARROUSEL_PHOTOS_DIR` to be honored.
  """
  def show(conn, %{"name" => name}) do
    dir = Carrousel.PhotoStore.photos_dir()

    # Allow only filenames that match our storage pattern to avoid traversal
    if Carrousel.PhotoName.valid?(name) do
      path = Path.join(dir, name)

      if File.regular?(path) do
        mime = MIME.from_path(path)

        conn
        |> put_resp_header("cache-control", "public, max-age=3600")
        |> put_resp_content_type(mime)
        |> send_file(200, path)
      else
        send_resp(conn, 404, "Not Found")
      end
    else
      send_resp(conn, 404, "Not Found")
    end
  end
end
