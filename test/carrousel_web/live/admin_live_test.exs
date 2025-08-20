defmodule CarrouselWeb.AdminLiveTest do
  use CarrouselWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  setup do
    # Create temporary directory for test
    tmp_dir =
      Path.join(
        System.tmp_dir!(),
        "carrousel_admin_live_test_" <> Integer.to_string(System.unique_integer([:positive]))
      )

    File.mkdir_p!(tmp_dir)

    # Store original photos dir and override for test
    original_dir = System.get_env("CARROUSEL_PHOTOS_DIR")
    System.put_env("CARROUSEL_PHOTOS_DIR", tmp_dir)

    # Clean up the temporary directory and rebuild index
    {:ok, _count} = Carrousel.PhotoIndex.reindex()

    on_exit(fn ->
      File.rm_rf!(tmp_dir)

      if original_dir do
        System.put_env("CARROUSEL_PHOTOS_DIR", original_dir)
      else
        System.delete_env("CARROUSEL_PHOTOS_DIR")
      end

      # Rebuild index with original directory
      {:ok, _count} = Carrousel.PhotoIndex.reindex()
    end)

    %{photos_dir: tmp_dir}
  end

  describe "mount/3" do
    test "renders admin page with initial state", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      assert html =~ "Admin"
      assert html =~ "Photos directory"
      assert html =~ "Index entries"
      assert html =~ "Files on disk"
      assert html =~ "Total size"
      assert html =~ "Reindex"

      # Check default page size selection
      assert html =~ ~s(option value="10" selected)
    end

    test "displays correct stats for empty directory", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      assert html =~ "Index entries"
      assert html =~ ">0<"
      assert html =~ "Files on disk"
      assert html =~ ">0<"
      assert html =~ "0 B"
    end

    test "displays correct stats with files", %{conn: conn, photos_dir: dir} do
      # Create test files and reindex
      _filename1 = create_test_file(dir, "content 1")
      _filename2 = create_test_file(dir, "content 2")
      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      # Index entries
      assert html =~ ">2<"
      # Files on disk
      assert html =~ ">2<"
      # Total size should be > 0
      refute html =~ "0 B"
    end
  end

  describe "reindex event" do
    test "reindexes and shows flash message", %{conn: conn, photos_dir: dir} do
      # Create test files and reindex
      create_test_file(dir, "content 1")
      create_test_file(dir, "content 2")
      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      # Trigger reindex
      html = render_click(view, "reindex")

      # Should show flash message
      assert html =~ "Reindexed 2 file(s)"
      # Stats should reflect 2
      assert html =~ ">2<"
    end

    test "reindex with no files shows zero count", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      html = render_click(view, "reindex")

      assert html =~ "Reindexed 0 file(s)"
    end
  end

  describe "deleting photos" do
    test "delete single photo", %{conn: conn, photos_dir: dir} do
      filename = create_test_file(dir, "to delete")
      {:ok, _} = Carrousel.PhotoIndex.reindex()

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      html = render_click(view, :delete_photo, %{"name" => filename})
      assert html =~ "Deleted 1 file"
      refute File.exists?(Path.join(dir, filename))
    end

    test "delete multiple photos via selection", %{conn: conn, photos_dir: dir} do
      names = for i <- 1..3, do: create_test_file(dir, "del #{i}")
      {:ok, _} = Carrousel.PhotoIndex.reindex()

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      form = element(view, "#photos-form")
      html = render_submit(form, %{"selected" => names})
      assert html =~ "Deleted 3 file(s)"
      Enum.each(names, fn n -> refute File.exists?(Path.join(dir, n)) end)
    end
  end

  describe "pagination events" do
    test "prev_page decreases page number", %{conn: conn, photos_dir: dir} do
      for i <- 1..30 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")
      # Advance to page 3
      _ = render_click(view, "next_page")
      _ = render_click(view, "next_page")
      html = render(view)
      assert html =~ ~s(phx-value-page=\"3\")
      # Now go back
      html2 = render_click(view, "prev_page")
      assert html2 =~ ~s(phx-value-page=\"2\")
    end

    test "prev_page does not go below 1", %{conn: conn, photos_dir: dir} do
      for i <- 1..20 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")
      html = render_click(view, "prev_page")
      assert html =~ ~s(phx-value-page=\"1\")
    end

    test "next_page increases page number", %{conn: conn, photos_dir: dir} do
      # Create enough files for multiple pages
      for i <- 1..20 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      # Should have multiple pages with page_size 8
      _html1 = render(view)
      html2 = render_click(view, "next_page")
      assert html2 =~ ~s(phx-value-page=\"2\")
    end

    test "next_page does not exceed total_pages", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")
      html = render_click(view, "next_page")
      refute html =~ "Prev"
    end

    test "go_page navigates to specific page", %{conn: conn, photos_dir: dir} do
      # Create enough files for multiple pages
      for i <- 1..20 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      html = render_click(view, "go_page", %{"page" => "2"})
      assert html =~ ~s(phx-value-page=\"2\")
    end

    test "go_page handles invalid page numbers", %{conn: conn, photos_dir: dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      # Seed to get multiple pages
      for i <- 1..20 do
        create_test_file(dir, "content x#{i}")
      end

      {:ok, view2, _} = live(conn, ~p"/admin")
      # Test invalid string keeps current page 1
      html_invalid = render_click(view2, "go_page", %{"page" => "invalid"})
      assert html_invalid =~ ~s(phx-value-page=\"1\")
      # Test page too high clamps to total_pages
      html_high = render_click(view2, "go_page", %{"page" => "999"})
      refute html_high =~ ~s(phx-value-page=\"100\")
      # Test page too low clamps to 1
      html_low = render_click(view2, "go_page", %{"page" => "0"})
      assert html_low =~ ~s(phx-value-page=\"1\")
    end
  end

  describe "page size events" do
    test "set_page_size changes page size and resets to page 1", %{conn: conn, photos_dir: dir} do
      # Create files
      for i <- 1..21 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      # Go to page 2 first
      _ = render_click(view, "next_page")
      assert render(view) =~ ~s(phx-value-page=\"2\")

      # Change page size
      _ = render_click(view, "set_page_size", %{"size" => "20"})
      assert render(view) =~ ~s(option value=\"20\" selected)
      # Should reset to page 1 (pagination visible since 21 items > 20)
      assert render(view) =~ ~s(phx-value-page=\"1\")
    end

    test "set_page_size validates allowed sizes", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, _html} = live(conn, ~p"/admin")

      # Test valid sizes
      html20 = render_click(view, "set_page_size", %{"size" => "20"})
      assert html20 =~ ~s(option value=\"20\" selected)

      html50 = render_click(view, "set_page_size", %{"size" => "50"})
      assert html50 =~ ~s(option value=\"50\" selected)

      # Test invalid size
      html_invalid = render_click(view, "set_page_size", %{"size" => "64"})
      # Should remain unchanged
      assert html_invalid =~ ~s(option value=\"50\" selected)

      # Test non-numeric
      html_non = render_click(view, "set_page_size", %{"size" => "invalid"})
      # Should remain unchanged
      assert html_non =~ ~s(option value=\"50\" selected)
    end
  end

  describe "photo display" do
    test "displays photos with correct information", %{conn: conn, photos_dir: dir} do
      # Create test file and reindex
      filename = create_test_file(dir, "test content")
      {:ok, _count} = Carrousel.PhotoIndex.reindex()
      hash = compute_sha1("test content")

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      # Should display the photo
      assert html =~ filename
      assert html =~ hash
      assert html =~ "/photos/#{filename}"
      assert html =~ "Copy"
    end

    test "paginates photos correctly", %{conn: conn, photos_dir: dir} do
      # Create 12 files and reindex (page size 10)
      _filenames =
        for i <- 1..12 do
          create_test_file(dir, "content #{i}")
        end

      {:ok, _count} = Carrousel.PhotoIndex.reindex()

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, view, html} = live(conn, ~p"/admin")

      # With page_size 10, page 1 should show 10 photos
      # Each photo renders two copy buttons with data-clipboard-value
      assert length(Regex.scan(~r/data-clipboard-value=/, html)) == 20

      # Go to page 2
      html = render_click(view, "next_page")

      # Should now show 2 photos on page 2
      assert length(Regex.scan(~r/data-clipboard-value=/, html)) == 4
    end
  end

  describe "human_size/1" do
    test "formats bytes correctly", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      # Test with empty directory (0 bytes)
      assert html =~ "0 B"
    end

    test "displays different size units", %{conn: conn, photos_dir: dir} do
      # Create a larger file to test size formatting
      # ~1MB
      large_content = String.duplicate("a", 1024 * 1024 + 100)
      create_test_file(dir, large_content)

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      # Should show size in MB
      assert html =~ " MB"
    end
  end

  describe "pagination controls" do
    test "shows pagination controls when there are multiple pages", %{conn: conn, photos_dir: dir} do
      # Create enough files for multiple pages
      for i <- 1..20 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      assert html =~ "Prev"
      assert html =~ "Next"
      # Should show page numbers (allowing whitespace inside tags)
      assert Regex.match?(~r/>\s*1\s*</, html)
      assert Regex.match?(~r/>\s*2\s*</, html)
    end

    test "hides pagination controls when there's only one page", %{conn: conn, photos_dir: _dir} do
      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin")

      refute html =~ "Prev"
      refute html =~ "Next"
    end
  end

  describe "handle_params parsing" do
    test "parses valid size and page from query", %{conn: conn, photos_dir: dir} do
      # Create 25 files so page 2 with size 20 has 5 items
      for i <- 1..25 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin?size=20&page=2")

      # Page size 20 is selected
      assert html =~ ~s(option value=\"20\" selected)
      # Page 2 is active
      assert html =~ ~s(phx-value-page=\"2\")
      # 5 photos on page 2 => 10 copy buttons
      assert length(Regex.scan(~r/data-clipboard-value=/, html)) == 10
    end

    test "clamps invalid size and page to defaults", %{conn: conn, photos_dir: dir} do
      # Seed enough files so pagination controls are visible
      for i <- 1..25 do
        create_test_file(dir, "content #{i}")
      end

      conn = Plug.Test.init_test_session(conn, authed: true)
      {:ok, _view, html} = live(conn, ~p"/admin?size=999&page=0")

      # Invalid size falls back to 10
      assert html =~ ~s(option value=\"10\" selected)
      # Invalid page falls back to 1; pagination shows page 1
      assert html =~ ~s(phx-value-page=\"1\")

      # Now reduce files to a single page and verify controls are hidden
      # Keep only first 5 files
      dir
      |> File.ls!()
      |> Enum.drop(5)
      |> Enum.each(fn name -> File.rm!(Path.join(dir, name)) end)

      {:ok, _view2, html2} = live(conn, ~p"/admin?size=999&page=0")
      refute html2 =~ "Prev"
      refute html2 =~ "Next"
    end
  end

  defp create_test_file(dir, content) do
    # Generate a valid filename pattern
    timestamp = "20240101120000000"
    hash = compute_sha1(content)
    filename = "#{timestamp}-#{hash}.jpg"
    path = Path.join(dir, filename)
    File.write!(path, content)
    filename
  end

  defp compute_sha1(content) do
    :crypto.hash(:sha, content) |> Base.encode16(case: :lower)
  end
end
