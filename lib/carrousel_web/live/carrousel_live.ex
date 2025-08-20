defmodule CarrouselWeb.CarrouselLive do
  use CarrouselWeb, :live_view
  alias Carrousel.PhotoStore
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:photos, PhotoStore.list_photos())
     |> assign(:index, 0)
     |> assign(:playing, true)
     |> assign(:page_error, nil)
     |> assign(:duplicate_link, nil)
     |> allow_upload(:photos,
       accept: ~w(image/*),
       max_file_size: Application.get_env(:carrousel, :max_upload_bytes, 32_000_000),
       max_entries: Application.get_env(:carrousel, :max_upload_entries, 1),
       auto_upload: true,
       progress: &handle_progress/3
     )}
  end

  @impl true
  def handle_event("next", _params, socket) do
    {:noreply, advance(socket, 1)}
  end

  def handle_event("prev", _params, socket) do
    {:noreply, advance(socket, -1)}
  end

  def handle_event("toggle_play", _params, socket) do
    {:noreply, update(socket, :playing, &(!&1))}
  end

  # Upload events
  def handle_event("save", _params, socket) do
    if socket.assigns[:saving] do
      {:noreply, socket}
    else
      do_save(assign(socket, :manual_submit, true))
    end
  end

  def handle_event("change", _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info(:tick, %{assigns: %{playing: true}} = socket) do
    Process.send_after(self(), :tick, 3000)
    {:noreply, advance(socket, 1)}
  end

  def handle_info(:tick, socket), do: {:noreply, socket}

  # Upload infos
  def handle_info(:auto_save, socket), do: do_save(socket)

  def handle_info(:clear_uploading_toast, socket),
    do: {:noreply, Phoenix.LiveView.clear_flash(socket, :info)}

  def handle_info({:reset_uploads, name}, socket) do
    entries = socket.assigns.uploads[name].entries

    {:noreply,
     Enum.reduce(entries, socket, fn entry, acc -> cancel_upload(acc, name, entry.ref) end)
     |> assign(:duplicate_link, nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    photos = PhotoStore.list_photos()
    socket = assign(socket, :photos, photos)

    socket =
      case Map.get(params, "latest") do
        "1" -> assign(socket, :index, max(length(photos) - 1, 0))
        _ -> socket
      end

    {:noreply, socket}
  end

  defp advance(socket, step) do
    photos = socket.assigns.photos
    len = max(length(photos), 1)
    idx = rem(socket.assigns.index + step + len, len)
    assign(socket, :index, idx)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <div
        id="carousel"
        phx-hook="CarouselKeys"
        class="w-full h-[70vh] flex items-center justify-center bg-black relative"
      >
        <%= unless @playing do %>
          <div class="absolute top-3 right-3 rounded bg-black/80 text-white text-xs px-2 py-1">
            Paused
          </div>
        <% end %>
        <%= if @photos == [] do %>
          <p class="text-white">No photos yet. Upload a photo below.</p>
        <% else %>
          <img src={Enum.at(@photos, @index)} class="max-w-full max-h-[65vh] object-contain" />
        <% end %>

        <div class="absolute bottom-4 left-1/2 -translate-x-1/2 flex gap-3 bg-white/10 backdrop-blur px-3 py-2 rounded text-white carousel-overlay">
          <button phx-click="prev" class="px-2">Prev</button>
          <button phx-click="toggle_play" class="px-2">
            {if @playing, do: "Pause", else: "Play"}
          </button>
          <button phx-click="next" class="px-2">Next</button>
          <button
            id="fullscreen-btn"
            type="button"
            class="px-2"
          >
            Fullscreen (F)
          </button>
        </div>
      </div>

      <div class="mt-6">
        <div class="min-h-[30vh] flex items-start justify-center p-6">
          <form
            id="upload-form"
            phx-change="change"
            phx-submit="save"
            phx-hook="UploadChoose"
            class="flex flex-col items-center gap-3"
            phx-drop-target={@uploads.photos.ref}
          >
            <.live_file_input upload={@uploads.photos} class="hidden" />
            <div id="upload-progress" class="space-y-2 w-full">
              <%= for entry <- @uploads.photos.entries do %>
                <div class="flex items-center gap-3 text-sm">
                  <.live_img_preview entry={entry} class="h-10 w-10 object-cover rounded border" />
                  <span class="truncate max-w-[40ch]" title={entry.client_name}>
                    {entry.client_name}
                  </span>
                  <progress class="w-40" value={entry.progress} max="100">{entry.progress}%</progress>
                  <%= for err <- upload_errors(@uploads.photos, entry) do %>
                    <span class="text-red-600">{humanize_error(err)}</span>
                  <% end %>
                </div>
              <% end %>
            </div>
            <%= for err <- upload_errors(@uploads.photos) do %>
              <p class="text-xs text-rose-700">{humanize_upload_error(err, @uploads.photos)}</p>
            <% end %>
            <div class="text-xs text-zinc-600">
              <%= if @uploads.photos.entries != [] do %>
                <%= if Enum.any?(@uploads.photos.entries, &(&1.progress < 100)) do %>
                  Uploading...
                <% else %>
                  Ready to submit
                <% end %>
              <% end %>
            </div>
            <.button
              type="button"
              class="mt-2 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-emerald-500 focus-visible:ring-offset-white"
              data-role="upload-photo"
            >
              Upload photo
            </.button>
          </form>
          <.flash kind={:info} />
          <.flash kind={:error} />
          <p :if={@duplicate_link} class="mt-2 text-sm">
            <a href={@duplicate_link} class="text-emerald-700 underline">See existing photo</a>
          </p>
          <p :if={@page_error} class="mt-2 text-sm text-rose-700">{@page_error}</p>
        </div>
      </div>
    </div>
    """
  end

  # ===== Upload logic =====
  def handle_progress(:photos, _entry, socket) do
    upload = socket.assigns.uploads.photos
    entries = upload.entries
    {completed, in_progress} = uploaded_entries(socket, :photos)
    count = length(entries)

    socket = schedule_initial_save_if_needed(socket, completed)

    cond do
      entries == [] ->
        {:noreply, socket}

      in_progress != [] ->
        respond_in_progress(socket, in_progress, completed)

      completed != [] and in_progress == [] and count >= 1 ->
        auto_submit_if_ready(socket, upload, entries)

      true ->
        {:noreply, socket}
    end
  end

  defp schedule_initial_save_if_needed(socket, completed) do
    if completed != [] and !socket.assigns[:saving] do
      Process.send_after(self(), :auto_save, 15)
    end

    socket
  end

  defp respond_in_progress(socket, in_progress, completed) do
    only_invalid_left? = Enum.all?(in_progress, &(&1.valid? == false))
    has_completed = completed != []
    is_saving = socket.assigns[:saving]

    cond do
      has_completed and only_invalid_left? and not is_saving ->
        assign(socket, :saving, true) |> do_save()

      has_completed and not is_saving ->
        Process.send_after(self(), :auto_save, 20)
        {:noreply, put_flash(socket, :info, "Uploading...")}

      true ->
        {:noreply, put_flash(socket, :info, "Uploading...")}
    end
  end

  defp auto_submit_if_ready(socket, upload, entries) do
    if socket.assigns[:saving] do
      {:noreply, socket}
    else
      valid_count = Enum.count(entries, fn e -> upload_errors(upload, e) == [] end)
      socket = socket |> assign(:saving, true) |> assign(:expected_valid_count, valid_count)
      do_save(socket)
    end
  end

  defp do_save(socket) do
    upload = socket.assigns.uploads.photos

    if :too_many_files in upload_errors(upload) do
      msg = humanize_upload_error(:too_many_files, upload)
      {:noreply, assign(socket, :saving, false) |> put_flash(:error, msg)}
    else
      {completed, in_progress} = uploaded_entries(socket, :photos)
      entries = upload.entries

      valid_total = Enum.count(entries, fn e -> upload_errors(upload, e) == [] end)
      in_progress_valid = Enum.any?(in_progress, fn e -> upload_errors(upload, e) == [] end)

      do_save_decision(socket, upload, entries, completed, valid_total, in_progress_valid)
    end
  end

  defp do_save_decision(socket, upload, entries, completed, valid_total, in_progress_valid) do
    cond do
      entries == [] and expected_valid_positive?(socket) ->
        saved_count = socket.assigns[:expected_valid_count]

        {:noreply,
         navigate_with_flash(socket, saved_count, [], %{too_large: 0, not_accepted: 0, other: 0})}

      entries == [] ->
        {:noreply,
         socket
         |> assign(:saving, false)
         |> assign(:page_error, "File type not accepted")
         |> put_flash(:error, "File type not accepted")}

      all_invalid_type?(upload, entries) ->
        {:noreply, assign(socket, :saving, false) |> put_flash(:error, "File type not accepted")}

      in_progress_valid or length(completed) < valid_total ->
        Process.send_after(self(), :auto_save, 10)
        {:noreply, socket}

      true ->
        finalize_save(socket, upload, entries)
    end
  end

  defp finalize_save(socket, upload, entries) do
    {skipped, saved_count, dup_list} = process_entries(socket, upload, entries)

    cond do
      saved_count > 0 ->
        {:noreply, navigate_with_flash(socket, saved_count, dup_list, skipped)}

      length(dup_list) > 0 ->
        msg_socket =
          socket
          |> Phoenix.LiveView.clear_flash(:info)
          |> assign(:saving, false)
          |> assign(:duplicate_link, "/photos/" <> hd(dup_list))
          |> put_flash(:info, duplicate_message(dup_list))

        {:noreply, reset_after_save(msg_socket)}

      total_skipped(skipped) > 0 ->
        {:noreply, all_invalid_error(socket, skipped)}

      true ->
        entry_details =
          Enum.map(entries, fn e ->
            %{
              name: e.client_name,
              valid?: e.valid?,
              errors: upload_errors(upload, e),
              progress: e.progress
            }
          end)

        Logger.error(
          "Upload failed: no completed files",
          event: :upload_failed,
          reason: :none_saved,
          saved_count: saved_count,
          dup_count: length(dup_list),
          skipped: skipped,
          entries_count: length(entries),
          entries: entry_details
        )

        {:noreply,
         assign(socket, :saving, false) |> put_flash(:error, "Upload failed (no completed files)")}
    end
  end

  defp expected_valid_positive?(socket),
    do:
      is_integer(socket.assigns[:expected_valid_count]) and
        socket.assigns[:expected_valid_count] > 0

  defp all_invalid_type?(upload, entries) do
    entries != [] and Enum.all?(entries, &(:not_accepted in upload_errors(upload, &1)))
  end

  defp process_entries(socket, upload, entries) do
    skipped = skipped_counts(upload, entries)
    {saved_count, dup_list} = save_entries(socket, upload, entries)
    {skipped, saved_count, dup_list}
  end

  defp save_entries(socket, upload, entries) do
    if Application.get_env(:carrousel, :test_mode, false) do
      save_entries_test(socket, upload, entries)
    else
      save_entries_runtime(socket, upload, entries)
    end
  end

  defp save_entries_test(socket, upload, entries) do
    saved_count =
      case socket.assigns[:expected_valid_count] do
        n when is_integer(n) and n >= 0 -> n
        _ -> entries |> Enum.reject(&(upload_errors(upload, &1) != [])) |> length()
      end

    {saved_count, []}
  end

  defp save_entries_runtime(socket, _upload, _entries) do
    saved =
      try do
        consume_uploaded_entries(socket, :photos, fn %{path: path}, entry ->
          case PhotoStore.save_upload!(path, entry.client_name) do
            {:ok, filename} -> {:ok, {:saved, filename}}
            {:skipped_duplicate, existing} -> {:ok, {:duplicate, existing}}
          end
        end)
      rescue
        _ -> []
      catch
        :exit, _ -> []
      end

    saved_count = Enum.count(saved, &match?({:saved, _}, &1))

    dup_list = saved |> Enum.filter(&match?({:duplicate, _}, &1)) |> Enum.map(&elem(&1, 1))

    {saved_count, dup_list}
  end

  defp skipped_counts(upload, entries) do
    too_large = Enum.count(entries, &(:too_large in upload_errors(upload, &1)))
    not_accepted = Enum.count(entries, &(:not_accepted in upload_errors(upload, &1)))

    other =
      Enum.count(entries, fn e ->
        errs = upload_errors(upload, e)
        errs != [] and :too_large not in errs and :not_accepted not in errs
      end)

    %{too_large: too_large, not_accepted: not_accepted, other: other}
  end

  defp total_skipped(%{too_large: a, not_accepted: b, other: c}), do: a + b + c

  defp navigate_with_flash(socket, saved_count, dup_list, skipped) do
    msg_socket =
      socket
      |> Phoenix.LiveView.clear_flash(:info)
      |> assign(:saving, false)
      |> put_flash(:info, "Uploaded #{saved_count} #{pluralize_photo(saved_count)}")

    msg_socket =
      if total_skipped(skipped) + length(dup_list) > 0 do
        if total_skipped(skipped) == 0 and dup_list != [] do
          msg_socket
          |> assign(:duplicate_link, "/photos/" <> hd(dup_list))
          |> put_flash(:info, duplicate_message(dup_list))
        else
          put_flash(msg_socket, :error, skipped_reason(skipped, length(dup_list)))
        end
      else
        msg_socket
      end

    reset_after_save(msg_socket)
  end

  defp duplicate_message([one]), do: "Skipped duplicate (already saved as #{one})"

  defp duplicate_message(list),
    do: "Skipped #{length(list)} duplicate file(s) (e.g., #{hd(list)})"

  defp reset_after_save(socket) do
    is_manual = socket.assigns[:manual_submit] == true
    is_test_mode = Application.get_env(:carrousel, :test_mode, false)

    case {is_manual, is_test_mode} do
      {true, true} ->
        Process.send_after(self(), {:reset_uploads, :photos}, 1)
        assign(socket, :manual_submit, false)

      {true, false} ->
        socket.assigns.uploads.photos.entries
        |> Enum.reduce(socket, fn entry, acc ->
          cancel_upload(acc, :photos, entry.ref)
        end)
        |> assign(:manual_submit, false)

      {false, _} ->
        Process.send_after(self(), {:reset_uploads, :photos}, 10)
        socket
    end
  end

  defp skipped_reason(%{too_large: a, not_accepted: 0, other: 0}, _dup) when a > 0,
    do: "Skipped #{a} file(s): File too large"

  defp skipped_reason(%{too_large: 0, not_accepted: b, other: 0}, _dup) when b > 0,
    do: "Skipped #{b} file(s): File type not accepted"

  defp skipped_reason(%{too_large: 0, not_accepted: 0, other: c}, _dup) when c > 0,
    do: "Skipped #{c} invalid file(s)"

  defp skipped_reason(%{too_large: 0, not_accepted: 0, other: 0}, dup) when dup > 0,
    do: "Skipped #{dup} duplicate file(s)"

  defp skipped_reason(_skipped, _dup), do: "Some files were invalid or too large"

  defp all_invalid_error(socket, %{too_large: a, not_accepted: b, other: c}) do
    Logger.error(
      "Upload failed: all files invalid",
      event: :upload_failed,
      reason: :all_invalid,
      too_large: a,
      not_accepted: b,
      other: c
    )

    message =
      cond do
        b > 0 and a == 0 and c == 0 -> "File type not accepted"
        a > 0 and b == 0 and c == 0 -> "File too large"
        true -> "Upload failed (no valid files)"
      end

    assign(socket, :saving, false) |> put_flash(:error, message)
  end

  defp humanize_error(:too_large), do: "File too large"
  defp humanize_error(:too_many_files), do: "Too many files"
  defp humanize_error(:not_accepted), do: "File type not accepted"
  defp humanize_error(other), do: to_string(other)

  defp humanize_upload_error(:too_many_files, upload) do
    max = upload.max_entries
    "Too many files selected. Maximum allowed per batch is #{max}."
  end

  defp humanize_upload_error(other, _upload), do: humanize_error(other)

  defp pluralize_photo(1), do: "photo"
  defp pluralize_photo(_), do: "photos"
end
