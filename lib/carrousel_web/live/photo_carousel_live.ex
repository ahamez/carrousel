defmodule CarrouselWeb.PhotoCarouselLive do
  use CarrouselWeb, :live_view

  alias Carrousel.Photo

  @impl true
  def mount(_params, _session, socket) do
    photos = Photo.list_photos()

    {:ok,
     socket
     |> assign(:photos, photos)
     |> assign(:current_index, 0)
     |> assign(:auto_advance, true)
     |> assign(:fullscreen, false)
     |> schedule_next_photo()}
  end

  @impl true
  def handle_info(:next_photo, socket) do
    socket = advance_photo(socket)
    {:noreply, schedule_next_photo(socket)}
  end

  @impl true
  def handle_event("next", _params, socket) do
    {:noreply, advance_photo(socket)}
  end

  @impl true
  def handle_event("prev", _params, socket) do
    {:noreply, previous_photo(socket)}
  end

  @impl true
  def handle_event("toggle_auto", _params, socket) do
    auto_advance = !socket.assigns.auto_advance

    socket =
      socket
      |> assign(:auto_advance, auto_advance)
      |> then(fn socket ->
        if auto_advance do
          schedule_next_photo(socket)
        else
          socket
        end
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("go_to", %{"index" => index}, socket) do
    index = String.to_integer(index)
    {:noreply, assign(socket, :current_index, index)}
  end

  @impl true
  def handle_event("toggle_fullscreen", _params, socket) do
    {:noreply, assign(socket, :fullscreen, !socket.assigns.fullscreen)}
  end

  @impl true
  def handle_event("keydown", %{"key" => "f"}, socket) do
    {:noreply, assign(socket, :fullscreen, !socket.assigns.fullscreen)}
  end

  @impl true
  def handle_event("keydown", %{"key" => "F"}, socket) do
    {:noreply, assign(socket, :fullscreen, !socket.assigns.fullscreen)}
  end

  @impl true
  def handle_event("keydown", %{"key" => "Escape"}, socket) do
    {:noreply, assign(socket, :fullscreen, false)}
  end

  @impl true
  def handle_event("keydown", %{"key" => "p"}, socket) do
    auto_advance = !socket.assigns.auto_advance

    socket =
      socket
      |> assign(:auto_advance, auto_advance)
      |> then(fn socket ->
        if auto_advance do
          schedule_next_photo(socket)
        else
          socket
        end
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("keydown", %{"key" => "P"}, socket) do
    auto_advance = !socket.assigns.auto_advance

    socket =
      socket
      |> assign(:auto_advance, auto_advance)
      |> then(fn socket ->
        if auto_advance do
          schedule_next_photo(socket)
        else
          socket
        end
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("keydown", %{"key" => "ArrowLeft"}, socket) do
    {:noreply, previous_photo(socket)}
  end

  @impl true
  def handle_event("keydown", %{"key" => "ArrowRight"}, socket) do
    {:noreply, advance_photo(socket)}
  end

  @impl true
  def handle_event("keydown", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      class={["min-h-screen bg-black", if(@fullscreen, do: "fixed inset-0 z-50", else: "")]}
      phx-hook="KeyboardHandler"
      id="carousel-container"
    >
      <%= if @photos == [] do %>
        <div class="flex items-center justify-center min-h-screen text-white">
          <div class="text-center">
            <.icon name="hero-photo" class="w-16 h-16 mx-auto mb-4 text-gray-400" />
            <h2 class="text-2xl font-semibold mb-2">No Photos Yet</h2>
            <p class="text-gray-400 mb-6">Upload photos to start the carousel</p>
            <.link
              navigate={~p"/up"}
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-black bg-white hover:bg-gray-100"
            >
              Upload Photos
            </.link>
          </div>
        </div>
      <% else %>
        <!-- Main carousel container -->
        <div class={["relative w-full", if(@fullscreen, do: "h-screen", else: "h-screen")]}>
          <!-- Current photo -->
          <div class="absolute inset-0 flex items-center justify-center">
            <img
              src={Enum.at(@photos, @current_index).path}
              alt="Photo"
              class="max-w-full max-h-full object-contain"
            />
          </div>

    <!-- Navigation arrows -->
          <button
            phx-click="prev"
            class="absolute left-4 top-1/2 transform -translate-y-1/2 bg-black bg-opacity-50 text-white p-2 rounded-full hover:bg-opacity-75 transition-all"
          >
            <.icon name="hero-chevron-left" class="w-6 h-6" />
          </button>

          <button
            phx-click="next"
            class="absolute right-4 top-1/2 transform -translate-y-1/2 bg-black bg-opacity-50 text-white p-2 rounded-full hover:bg-opacity-75 transition-all"
          >
            <.icon name="hero-chevron-right" class="w-6 h-6" />
          </button>

    <!-- Top controls -->
          <div class="absolute top-4 left-4 right-4 flex justify-between items-center">
            <div class="flex items-center space-x-4">
              <.link
                navigate={~p"/up"}
                class="bg-black bg-opacity-50 text-white px-4 py-2 rounded-lg hover:bg-opacity-75 transition-all"
              >
                Upload More
              </.link>

              <button
                phx-click="toggle_auto"
                class="bg-black bg-opacity-50 text-white px-4 py-2 rounded-lg hover:bg-opacity-75 transition-all"
              >
                <%= if @auto_advance do %>
                  <.icon name="hero-pause" class="w-4 h-4 inline mr-2" /> Pause
                <% else %>
                  <.icon name="hero-play" class="w-4 h-4 inline mr-2" /> Play
                <% end %>
              </button>

              <button
                phx-click="toggle_fullscreen"
                class="bg-black bg-opacity-50 text-white px-4 py-2 rounded-lg hover:bg-opacity-75 transition-all"
              >
                <%= if @fullscreen do %>
                  <.icon name="hero-arrows-pointing-in" class="w-4 h-4 inline mr-2" />
                  Exit Full Screen
                <% else %>
                  <.icon name="hero-arrows-pointing-out" class="w-4 h-4 inline mr-2" /> Full Screen
                <% end %>
              </button>
            </div>

            <div class="text-white bg-black bg-opacity-50 px-3 py-1 rounded-lg">
              {@current_index + 1} / {length(@photos)}
            </div>

            <div class="text-white bg-black bg-opacity-50 px-3 py-1 rounded-lg text-xs font-medium">
              🔑 Press F for fullscreen • P to pause/play • ← → arrows to navigate • ESC to exit
            </div>
          </div>

    <!-- Bottom thumbnail strip -->
          <div class="absolute bottom-4 left-1/2 transform -translate-x-1/2">
            <div class="flex space-x-2 bg-black bg-opacity-50 p-2 rounded-lg max-w-screen-lg overflow-x-auto">
              <%= for {photo, index} <- Enum.with_index(@photos) do %>
                <button
                  phx-click="go_to"
                  phx-value-index={index}
                  class={[
                    "flex-shrink-0 w-12 h-12 rounded overflow-hidden border-2 transition-all",
                    index == @current_index && "border-white",
                    index != @current_index && "border-transparent opacity-60 hover:opacity-80"
                  ]}
                >
                  <img src={photo.path} alt="Thumbnail" class="w-full h-full object-cover" />
                </button>
              <% end %>
            </div>
          </div>

    <!-- Photo info overlay -->
          <div class="absolute bottom-20 left-4 bg-black bg-opacity-50 text-white p-3 rounded-lg max-w-sm">
            <p class="text-sm">
              <%= case Enum.at(@photos, @current_index) do %>
                <% %{filename: filename, uploaded_at: uploaded_at} -> %>
                  <span class="font-medium">{Path.basename(filename, Path.extname(filename))}</span>
                  <br />
                  <span class="text-gray-300 text-xs">
                    Uploaded {Calendar.strftime(uploaded_at, "%B %d, %Y at %I:%M %p")}
                  </span>
                <% _ -> %>
                  Photo
              <% end %>
            </p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  defp advance_photo(socket) do
    photos = socket.assigns.photos
    current_index = socket.assigns.current_index

    next_index =
      if current_index >= length(photos) - 1 do
        # Loop back to start
        0
      else
        current_index + 1
      end

    assign(socket, :current_index, next_index)
  end

  defp previous_photo(socket) do
    photos = socket.assigns.photos
    current_index = socket.assigns.current_index

    prev_index =
      if current_index <= 0 do
        # Loop to end
        length(photos) - 1
      else
        current_index - 1
      end

    assign(socket, :current_index, prev_index)
  end

  defp schedule_next_photo(socket) do
    if socket.assigns.auto_advance && socket.assigns.photos != [] do
      # 5 seconds
      Process.send_after(self(), :next_photo, 5000)
    end

    socket
  end
end
