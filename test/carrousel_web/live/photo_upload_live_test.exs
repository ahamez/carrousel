defmodule CarrouselWeb.PhotoUploadLiveTest do
  use CarrouselWeb.ConnCase
  import Phoenix.LiveViewTest

  @test_photos_dir "test/support/uploads/photos"

  setup do
    # Set test auth code
    Application.put_env(:carrousel, :upload_auth_code, "123456")

    on_exit(fn ->
      Application.delete_env(:carrousel, :upload_auth_code)
    end)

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
    test "renders authentication form by default", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "Authentication Required"
      assert html =~ "Please enter the 6-digit authorization code"
      assert html =~ "Authorization Code"
      refute html =~ "Click here to select"
    end

    test "initializes with authenticated false", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Access socket assigns through the view's socket
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.authenticated == false
      assert socket.assigns.uploaded_files == []
    end
  end

  describe "authentication" do
    test "accepts valid 6-digit code", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Submit valid auth code
      view |> element("form") |> render_submit(%{"auth_code" => "123456"})

      # Should now be authenticated and show upload form
      html = render(view)
      assert html =~ "Click here to select"
      assert html =~ "PNG, JPG, GIF, WEBP up to 10MB each"
      refute html =~ "Authentication Required"
    end

    test "rejects invalid 6-digit code", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Submit invalid auth code
      view |> element("form") |> render_submit(%{"auth_code" => "654321"})

      # Should still show authentication form with error
      html = render(view)
      assert html =~ "Invalid authorization code"
      assert html =~ "Authentication Required"
      refute html =~ "Click here to select"
    end

    test "rejects non-6-digit code", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Submit code with wrong length
      view |> element("form") |> render_submit(%{"auth_code" => "12345"})

      # Should show format error
      html = render(view)
      assert html =~ "Code must be exactly 6 digits"
      assert html =~ "Authentication Required"
    end

    test "auth button is disabled for non-6-digit input", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      # Initially button should be disabled (empty code)
      assert html =~ "disabled"
      assert html =~ "opacity-50 cursor-not-allowed"
    end

    test "updates auth code input", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Update auth code input
      view |> render_change("update_auth_code", %{"auth_code" => "12345"})

      # Access socket assigns
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.auth_code == "12345"
    end
  end

  describe "upload functionality when authenticated" do
    setup %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Authenticate first
      view |> element("form") |> render_submit(%{"auth_code" => "123456"})

      %{view: view}
    end

    test "shows upload form after authentication", %{view: view} do
      html = render(view)
      assert html =~ "Click here to select"
      assert html =~ "PNG, JPG, GIF, WEBP up to 10MB each"
      assert html =~ "phx-submit=\"save\""
    end

    test "configures file upload with correct settings after auth", %{view: view} do
      # Access socket assigns through the view's socket
      socket = :sys.get_state(view.pid).socket
      upload_config = socket.assigns.uploads.photos

      assert upload_config.max_entries == 10
      assert upload_config.max_file_size == 10_000_000
      assert upload_config.accept == ".jpg,.jpeg,.png,.gif,.webp"
    end

    test "prevents save when not authenticated", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Try to save without authentication
      result = render_submit(view, :save, %{})
      assert result =~ "You must authenticate before uploading photos"
    end
  end

  describe "navigation links" do
    test "displays link to photo carousel in auth form", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "Back to Photo Carousel"
      assert html =~ ~r/href=["|']\/?["|']/
    end
  end
end
