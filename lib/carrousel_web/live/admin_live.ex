defmodule CarrouselWeb.AdminLive do
  use CarrouselWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page, 1)
     |> assign(:page_size, 10)
     |> refresh_stats()}
  end

  @impl true
  def handle_event("reindex", _params, socket) do
    {:ok, count} = Carrousel.PhotoIndex.reindex()
    socket = put_flash(socket, :info, "Reindexed #{count} file(s)")
    {:noreply, refresh_stats(socket)}
  end

  @impl true
  def handle_event("prev_page", _params, socket) do
    page = max(socket.assigns.page - 1, 1)

    {:noreply,
     push_patch(socket,
       to: ~p"/admin?#{[size: socket.assigns.page_size, page: page]}"
     )}
  end

  @impl true
  def handle_event("next_page", _params, socket) do
    page = min(socket.assigns.page + 1, socket.assigns.total_pages)

    {:noreply,
     push_patch(socket,
       to: ~p"/admin?#{[size: socket.assigns.page_size, page: page]}"
     )}
  end

  @impl true
  def handle_event("go_page", %{"page" => page_str}, socket) do
    page =
      case Integer.parse(page_str) do
        {n, _} -> n
        :error -> socket.assigns.page
      end

    page = min(max(page, 1), socket.assigns.total_pages)

    {:noreply,
     push_patch(socket,
       to: ~p"/admin?#{[size: socket.assigns.page_size, page: page]}"
     )}
  end

  @impl true
  def handle_event("set_page_size", %{"size" => size_str}, socket) do
    page_size =
      case Integer.parse(size_str) do
        {n, _} when n in [10, 20, 50] -> n
        _ -> socket.assigns.page_size
      end

    {:noreply,
     push_patch(socket,
       to: ~p"/admin?#{[size: page_size, page: 1]}"
     )}
  end

  @impl true
  def handle_event("delete_photo", %{"name" => name}, socket) do
    case Carrousel.PhotoStore.delete!(name) do
      :ok ->
        {:noreply, socket |> put_flash(:info, "Deleted 1 file") |> refresh_stats()}

      :not_found ->
        {:noreply, socket |> put_flash(:error, "File already deleted") |> refresh_stats()}
    end
  end

  @impl true
  def handle_event("delete_selected", params, socket) do
    names = Map.get(params, "selected", [])
    {deleted, missing} = delete_many(names)

    socket =
      cond do
        deleted > 0 and missing == 0 ->
          put_flash(socket, :info, "Deleted #{deleted} file(s)")

        deleted > 0 and missing > 0 ->
          put_flash(socket, :info, "Deleted #{deleted} file(s), #{missing} missing")

        deleted == 0 and missing > 0 ->
          put_flash(socket, :error, "Nothing deleted (#{missing} missing)")

        true ->
          put_flash(socket, :info, "Nothing selected")
      end

    {:noreply, refresh_stats(socket)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    size = parse_page_size(params, socket.assigns[:page_size] || 10)
    page = parse_page(params, socket.assigns[:page] || 1)

    {:noreply,
     socket
     |> assign(:page_size, size)
     |> assign(:page, page)
     |> refresh_stats()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-4">
      <h1 class="text-lg font-semibold">Admin</h1>
      <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 text-sm">
        <div class="rounded border p-4">
          <p class="text-zinc-600">Photos directory</p>
          <p class="font-mono break-all">{@dir}</p>
        </div>
        <div class="rounded border p-4">
          <p class="text-zinc-600">Index entries</p>
          <p class="text-2xl font-semibold">{@index_count}</p>
        </div>
        <div class="rounded border p-4">
          <p class="text-zinc-600">Files on disk</p>
          <p class="text-2xl font-semibold">{@file_count}</p>
        </div>
        <div class="rounded border p-4">
          <p class="text-zinc-600">Total size</p>
          <p class="text-2xl font-semibold">{human_size(@total_size_bytes)}</p>
        </div>
      </div>
      <div class="flex gap-2">
        <.button phx-click="reindex">Reindex</.button>
      </div>
      <div class="flex items-center justify-between mt-2">
        <div class="text-sm">
          <label for="page-size" class="mr-2">Page size</label>
          <.form for={%{}} id="page-size-form" phx-change="set_page_size">
            <select
              id="page-size"
              name="size"
              class="rounded border px-2 pr-8 py-1 w-24"
            >
              <option value="10" selected={@page_size == 10}>10</option>
              <option value="20" selected={@page_size == 20}>20</option>
              <option value="50" selected={@page_size == 50}>50</option>
            </select>
          </.form>
        </div>
        <div :if={@total_pages && @total_pages > 1} class="flex items-center gap-2 text-sm">
          <button
            phx-click="prev_page"
            class="px-2 py-1 rounded border disabled:opacity-40"
            disabled={@page <= 1}
          >
            Prev
          </button>
          <div class="flex items-center gap-1">
            <%= for n <- @pages do %>
              <button
                phx-click="go_page"
                phx-value-page={n}
                class={
                  if n == @page,
                    do: "px-2 py-1 rounded border bg-zinc-900 text-white",
                    else: "px-2 py-1 rounded border bg-white"
                }
              >
                {n}
              </button>
            <% end %>
          </div>
          <button
            phx-click="next_page"
            class="px-2 py-1 rounded border disabled:opacity-40"
            disabled={@page >= @total_pages}
          >
            Next
          </button>
        </div>
      </div>

      <.form :if={@paged_photos != []} for={%{}} id="photos-form" phx-submit="delete_selected">
        <div class="mb-2">
          <.button type="submit" class="bg-rose-600 hover:bg-rose-700">Delete selected</.button>
          <span class="ml-2 text-xs text-zinc-600">This permanently deletes selected files.</span>
        </div>
        <ul class="mt-2 divide-y">
          <%= for p <- @paged_photos do %>
            <li class="py-3">
              <div class="flex items-start gap-4">
                <input type="checkbox" name="selected[]" value={p.name} class="mt-2" />
                <img src={p.url} alt={p.name} class="w-24 h-24 object-cover rounded border flex-none" />
                <div class="min-w-0 text-xs text-zinc-700 space-y-1">
                  <p class="truncate">
                    <button
                      id={"copy-path-" <> p.name}
                      type="button"
                      phx-hook="CopyClipboard"
                      data-clipboard-value={p.path}
                      class="mr-2 underline text-emerald-700"
                    >
                      Copy
                    </button>
                    <span class="font-medium">Path:</span>
                    <span class="font-mono break-all">{p.path}</span>
                  </p>
                  <p class="truncate">
                    <button
                      id={"copy-hash-" <> p.name}
                      type="button"
                      phx-hook="CopyClipboard"
                      data-clipboard-value={p.hash}
                      class="mr-2 underline text-emerald-700"
                    >
                      Copy
                    </button>
                    <span class="font-medium">SHA-1:</span>
                    <span class="font-mono break-all">{p.hash}</span>
                  </p>
                  <p>
                    <span class="font-medium">Size:</span>
                    {human_size(p.size)}
                  </p>
                </div>
                <div class="ml-auto">
                  <.button
                    type="button"
                    data-role="delete-photo"
                    phx-click="delete_photo"
                    phx-value-name={p.name}
                    class="bg-rose-600 hover:bg-rose-700"
                  >
                    Delete
                  </.button>
                </div>
              </div>
            </li>
          <% end %>
        </ul>
      </.form>

      <.flash kind={:info} />
      <.flash kind={:error} />
    </div>
    """
  end

  defp delete_many(names) when is_list(names) do
    Enum.reduce(names, {0, 0}, fn name, {d, m} ->
      case Carrousel.PhotoStore.delete!(name) do
        :ok -> {d + 1, m}
        :not_found -> {d, m + 1}
      end
    end)
  end

  defp refresh_stats(socket) do
    dir = Carrousel.PhotoStore.photos_dir()
    files = list_photo_files(dir)
    total = total_size(dir, files)
    photos_info = Enum.map(files, &photo_info(dir, &1))

    page_size = socket.assigns[:page_size] || 10
    denom = max(page_size, 1)
    total_pages = max(div(length(photos_info) + denom - 1, denom), 1)
    page = socket.assigns[:page] || 1
    page = min(max(page, 1), total_pages)
    offset = (page - 1) * page_size
    paged_photos = photos_info |> Enum.drop(offset) |> Enum.take(page_size)

    socket
    |> assign(:dir, dir)
    |> assign(:index_count, Carrousel.PhotoIndex.count())
    |> assign(:file_count, length(files))
    |> assign(:files, files)
    |> assign(:photos_info, photos_info)
    |> assign(:paged_photos, paged_photos)
    |> assign(:total_pages, total_pages)
    |> assign(:pages, Enum.to_list(1..total_pages))
    |> assign(:page, page)
    |> assign(:page_size, page_size)
    |> assign(:total_size_bytes, total)
  end

  defp list_photo_files(dir) do
    File.mkdir_p!(dir)

    dir
    |> File.ls!()
    |> Enum.filter(&Carrousel.PhotoName.valid?/1)
  end

  defp total_size(dir, files) do
    Enum.reduce(files, 0, fn f, acc ->
      case File.stat(Path.join(dir, f)) do
        {:ok, %File.Stat{size: size}} -> acc + size
        _ -> acc
      end
    end)
  end

  defp photo_info(dir, name) do
    path = Path.join(dir, name)
    hash = Carrousel.PhotoName.hash(name) || ""

    size =
      case File.stat(path) do
        {:ok, %File.Stat{size: s}} -> s
        _ -> 0
      end

    %{name: name, path: path, url: "/photos/" <> name, hash: hash, size: size}
  end

  defp parse_page_size(params, default) do
    case Map.get(params, "size") do
      s when is_binary(s) ->
        case Integer.parse(s) do
          {n, _} when n in [10, 20, 50] -> n
          _ -> default
        end

      _ ->
        default
    end
  end

  defp parse_page(params, default) do
    case Map.get(params, "page") do
      p when is_binary(p) ->
        case Integer.parse(p) do
          {n, _} -> n
          _ -> default
        end

      _ ->
        default
    end
  end

  defp human_size(bytes) when is_integer(bytes) do
    gb = 1024 * 1024 * 1024
    mb = 1024 * 1024
    kb = 1024

    cond do
      bytes >= gb -> :io_lib.format("~.2f GB", [bytes / gb]) |> IO.iodata_to_binary()
      bytes >= mb -> :io_lib.format("~.2f MB", [bytes / mb]) |> IO.iodata_to_binary()
      bytes >= kb -> :io_lib.format("~.2f KB", [bytes / kb]) |> IO.iodata_to_binary()
      true -> "#{bytes} B"
    end
  end
end
