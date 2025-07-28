defmodule CarrouselWeb.PhotoCarouselLiveTest do
  use CarrouselWeb.ConnCase
  import Phoenix.LiveViewTest

  @test_photos_dir "test/support/uploads/photos"

  setup do
    # Clean up test directory before each test
    File.rm_rf!(@test_photos_dir)
    File.mkdir_p!(@test_photos_dir)

    # Mock the photos directory
    Application.put_env(:carrousel, :photos_dir, @test_photos_dir)

    on_exit(fn ->
      File.rm_rf!(@test_photos_dir)
      Application.delete_env(:carrousel, :photos_dir)
    end)
  end

  describe "mount" do
    test "displays empty state when no photos exist", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "No Photos Yet"
      assert html =~ "Upload photos to start the carousel"
      assert html =~ "Upload Photos"
    end

    test "displays photos when they exist", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")

      {:ok, _view, html} = live(conn, "/")

      refute html =~ "No Photos Yet"
      assert html =~ "/uploads/photos/photo1.jpg"
      assert html =~ "/uploads/photos/photo2.jpg"
    end

    test "starts with first photo selected", %{conn: conn} do
      create_test_image("first.jpg")
      create_test_image("second.jpg")

      {:ok, view, _html} = live(conn, "/")

      assert render(view) =~ "/uploads/photos/first.jpg"
      assert has_element?(view, "img[src*='first.jpg']")
    end
  end

  describe "navigation" do
    test "can navigate to next photo", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Should start with first photo
      assert render(view) =~ "/uploads/photos/photo1.jpg"

      # Click next button
      view |> element("button[phx-click='next']") |> render_click()

      # Should now show second photo
      assert render(view) =~ "/uploads/photos/photo2.jpg"
    end

    test "can navigate to previous photo", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Start with first photo, go to second
      view |> element("button[phx-click='next']") |> render_click()
      assert render(view) =~ "/uploads/photos/photo2.jpg"

      # Go back to first
      view |> element("button[phx-click='prev']") |> render_click()
      assert render(view) =~ "/uploads/photos/photo1.jpg"
    end

    test "loops back to start when reaching end", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Go to second photo
      view |> element("button[phx-click='next']") |> render_click()
      assert render(view) =~ "/uploads/photos/photo2.jpg"

      # Go past end - should loop back to first
      view |> element("button[phx-click='next']") |> render_click()
      assert render(view) =~ "/uploads/photos/photo1.jpg"
    end

    test "loops to end when going back from start", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Should start with first photo
      assert render(view) =~ "/uploads/photos/photo1.jpg"

      # Go back from first - should loop to last
      view |> element("button[phx-click='prev']") |> render_click()
      assert render(view) =~ "/uploads/photos/photo2.jpg"
    end

    test "can jump to specific photo using thumbnails", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")
      create_test_image("photo3.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Should start with first photo
      assert render(view) =~ "/uploads/photos/photo1.jpg"

      # Click on third photo thumbnail (index 2)
      view |> element("button[phx-value-index='2']") |> render_click()

      # Should now show third photo
      assert render(view) =~ "/uploads/photos/photo3.jpg"
    end
  end

  describe "auto-advance functionality" do
    test "can toggle auto-advance on and off", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, html} = live(conn, "/")

      # Should start with auto-advance enabled
      assert html =~ "Pause"

      # Toggle auto-advance off
      view |> element("button", "Pause") |> render_click()

      # Should now show Play button
      assert render(view) =~ "Play"

      # Toggle auto-advance back on
      view |> element("button", "Play") |> render_click()

      # Should now show Pause button again
      assert render(view) =~ "Pause"
    end

    test "auto-advance is disabled when no photos", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Should not show auto-advance controls in empty state
      refute html =~ "Pause"
      refute html =~ "Play"
    end
  end

  describe "photo counter" do
    test "displays correct photo count", %{conn: conn} do
      create_test_image("photo1.jpg")
      create_test_image("photo2.jpg")
      create_test_image("photo3.jpg")

      {:ok, view, html} = live(conn, "/")

      # Should show "1 / 3" initially
      assert html =~ "1 / 3"

      # Navigate to second photo
      view |> element("button[phx-click='next']") |> render_click()

      # Should show "2 / 3"
      assert render(view) =~ "2 / 3"

      # Navigate to third photo
      view |> element("button[phx-click='next']") |> render_click()

      # Should show "3 / 3"
      assert render(view) =~ "3 / 3"
    end
  end

  describe "navigation links" do
    test "displays link to upload page when photos exist", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Upload More"
      assert html =~ "href=\"/up\""
    end

    test "displays link to upload page in empty state", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Upload Photos"
      assert html =~ "href=\"/up\""
    end
  end

  describe "photo information display" do
    test "displays photo filename and upload date", %{conn: conn} do
      create_test_image("my_carrousel_photo.jpg")

      {:ok, _view, html} = live(conn, "/")

      # Should display filename without extension
      assert html =~ "my_carrousel_photo"

      # Should display upload timestamp
      assert html =~ "Uploaded"
    end
  end

  describe "fullscreen functionality" do
    test "initializes with fullscreen disabled", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, _html} = live(conn, "/")

      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == false
    end

    test "can toggle fullscreen mode", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Should start with fullscreen disabled
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == false

      # Toggle fullscreen on
      view |> element("button[phx-click='toggle_fullscreen']") |> render_click()

      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == true

      # Toggle fullscreen off
      view |> element("button[phx-click='toggle_fullscreen']") |> render_click()

      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == false
    end

    test "displays fullscreen button and controls", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Full Screen"
      assert html =~ "phx-click=\"toggle_fullscreen\""
    end

    test "shows keyboard shortcut hints", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Press F for fullscreen"
      assert html =~ "P to pause/play"
      assert html =~ "ESC to exit"
    end

    test "handles keyboard shortcuts for fullscreen", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Test 'f' key toggles fullscreen
      render_hook(view, "keydown", %{"key" => "f"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == true

      # Test 'F' key toggles fullscreen
      render_hook(view, "keydown", %{"key" => "F"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == false

      # Enable fullscreen first
      render_hook(view, "keydown", %{"key" => "f"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == true

      # Test 'Escape' key exits fullscreen
      render_hook(view, "keydown", %{"key" => "Escape"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.fullscreen == false
    end

    test "handles P key for pause/play toggle", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Should start with auto_advance enabled (playing)
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == true

      # When carousel is playing, pressing P should pause it
      render_hook(view, "keydown", %{"key" => "p"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == false

      # When carousel is paused, pressing P should start it
      render_hook(view, "keydown", %{"key" => "P"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == true

      # Verify both lowercase and uppercase P work for both states
      render_hook(view, "keydown", %{"key" => "P"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == false

      render_hook(view, "keydown", %{"key" => "p"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == true
    end

    test "P key behavior matches pause/play button functionality", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, _html} = live(conn, "/")

      # Start with carousel playing
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == true

      # Pause with P key
      render_hook(view, "keydown", %{"key" => "p"})
      socket = :sys.get_state(view.pid).socket
      paused_state = socket.assigns.auto_advance
      assert paused_state == false

      # Pause with button should have same effect (toggle back to play)
      view |> element("button[phx-click='toggle_auto']") |> render_click()
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == true

      # Play with P key
      render_hook(view, "keydown", %{"key" => "P"})
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auto_advance == false
    end

    test "applies correct CSS classes in fullscreen mode", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, html} = live(conn, "/")

      # Should not have fullscreen classes initially
      refute html =~ "fixed inset-0 z-50"

      # Toggle fullscreen
      view |> element("button[phx-click='toggle_fullscreen']") |> render_click()

      # Should now have fullscreen classes
      html = render(view)
      assert html =~ "fixed inset-0 z-50"
    end

    test "shows different button text in fullscreen mode", %{conn: conn} do
      create_test_image("photo1.jpg")

      {:ok, view, html} = live(conn, "/")

      # Should show "Full Screen" initially
      assert html =~ "Full Screen"
      refute html =~ "Exit Full Screen"

      # Toggle fullscreen
      view |> element("button[phx-click='toggle_fullscreen']") |> render_click()

      # Should now show "Exit Full Screen"
      html = render(view)
      refute html =~ ">Full Screen<"
      assert html =~ "Exit Full Screen"
    end
  end

  # Helper functions

  defp create_test_image(filename) do
    path = Path.join(@test_photos_dir, filename)
    # Create a minimal valid JPEG file
    File.write!(path, <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46>>)
    path
  end
end
