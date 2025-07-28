defmodule CarrouselWeb.PhotoUploadLive do
  use CarrouselWeb, :live_view

  alias Carrousel.Photo

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:uploaded_files, [])
     |> allow_upload(:photos,
       accept: ~w(.jpg .jpeg .png .gif .webp),
       max_entries: 10,
       max_file_size: 10_000_000
     )}
  end

  @impl true
  def handle_event("validate", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("save", _params, socket) do
    uploaded_files =
      consume_uploaded_entries(socket, :photos, fn %{path: path}, entry ->
        # Create a temporary upload struct that matches what Photo.save_photo expects
        upload = %{path: path, client_name: entry.client_name}

        case Photo.save_photo(upload) do
          {:ok, photo} -> {:ok, photo}
          {:error, _reason} -> {:postpone, :error}
        end
      end)

    case uploaded_files do
      [] ->
        {:noreply, put_flash(socket, :error, "No files were uploaded")}

      files when is_list(files) ->
        success_count = Enum.count(files)
        message = "Successfully uploaded #{success_count} photo(s)"

        {:noreply,
         socket
         |> put_flash(:info, message)
         |> assign(:uploaded_files, files)}
    end
  end

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :photos, ref)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-2xl">
      <.header>
        Upload Photos
        <:subtitle>Select one or more photos to upload</:subtitle>
      </.header>

      <div class="mt-10">
        <.simple_form for={%{}} id="upload-form" phx-submit="save" phx-change="validate">
          <div class="space-y-6">
            <div>
              <.live_file_input upload={@uploads.photos} />
              <div class="mt-4">
                <label
                  class="flex flex-col items-center justify-center w-full h-64 border-2 border-gray-300 border-dashed rounded-lg cursor-pointer bg-gray-50 hover:bg-gray-100"
                  onclick="document.querySelector('input[type=file]').click()"
                >
                  <div class="flex flex-col items-center justify-center pt-5 pb-6">
                    <.icon name="hero-photo" class="w-10 h-10 mb-3 text-gray-400" />
                    <p class="mb-2 text-sm text-gray-500">
                      <span class="font-semibold">Click here to select</span> photos
                    </p>
                    <p class="text-xs text-gray-500">
                      PNG, JPG, GIF, WEBP up to 10MB each (max 10 files)
                    </p>
                    <p class="text-xs text-blue-600 mt-2 font-medium">
                      Step 1: Select photos → Step 2: Click upload button
                    </p>
                  </div>
                </label>
              </div>
            </div>

            <%= for entry <- @uploads.photos.entries do %>
              <div class="flex items-center justify-between p-4 bg-gray-50 rounded-lg">
                <div class="flex items-center space-x-3">
                  <.icon name="hero-photo" class="w-8 h-8 text-gray-400" />
                  <div>
                    <p class="text-sm font-medium text-gray-900">{entry.client_name}</p>
                    <p class="text-sm text-gray-500">
                      {Float.round(entry.client_size / 1_000_000, 2)} MB
                    </p>
                  </div>
                </div>
                <div class="flex items-center space-x-2">
                  <div class="w-32 bg-gray-200 rounded-full h-2">
                    <div
                      class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{entry.progress}%"}
                    >
                    </div>
                  </div>
                  <button
                    type="button"
                    phx-click="cancel-upload"
                    phx-value-ref={entry.ref}
                    class="text-red-600 hover:text-red-800"
                  >
                    <.icon name="hero-x-mark" class="w-5 h-5" />
                  </button>
                </div>
              </div>

              <%= for err <- upload_errors(@uploads.photos, entry) do %>
                <div class="text-red-600 text-sm">
                  {error_to_string(err)}
                </div>
              <% end %>
            <% end %>

            <%= for err <- upload_errors(@uploads.photos) do %>
              <div class="text-red-600 text-sm">
                {error_to_string(err)}
              </div>
            <% end %>
          </div>

          <:actions>
            <.button
              type="submit"
              disabled={@uploads.photos.entries == []}
              class={"w-full #{if @uploads.photos.entries == [], do: "opacity-50 cursor-not-allowed", else: ""}"}
            >
              <%= if @uploads.photos.entries == [] do %>
                Select Photos First
              <% else %>
                Upload Photos
              <% end %>
            </.button>
          </:actions>
        </.simple_form>

        <%= if @uploaded_files != [] do %>
          <div class="mt-8">
            <h3 class="text-lg font-medium text-gray-900 mb-4">Recently Uploaded</h3>
            <div class="grid grid-cols-2 md:grid-cols-3 gap-4">
              <%= for file <- @uploaded_files do %>
                <div class="aspect-square bg-gray-100 rounded-lg overflow-hidden">
                  <img src={file.path} alt={file.original_name} class="w-full h-full object-cover" />
                </div>
              <% end %>
            </div>
          </div>
        <% end %>

        <div class="mt-8 text-center">
          <.link navigate={~p"/"} class="text-blue-600 hover:text-blue-800">
            View Photo Carousel →
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp error_to_string(:too_large), do: "File too large (max 10MB)"
  defp error_to_string(:not_accepted), do: "File type not accepted"
  defp error_to_string(:too_many_files), do: "Too many files (max 10)"
  defp error_to_string(err), do: "Error: #{inspect(err)}"
end
