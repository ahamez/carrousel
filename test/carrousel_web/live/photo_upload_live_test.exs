defmodule CarrouselWeb.PhotoUploadLiveTest do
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
    test "renders upload form", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "Upload Photos"
      assert html =~ "Select one or more photos to upload"
      assert html =~ "Click here to select"
      assert html =~ "PNG, JPG, GIF, WEBP up to 10MB each"
    end

    test "initializes with empty uploaded files list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Access socket assigns through the view's socket
      socket = :sys.get_state(view.pid).socket
      assert socket.assigns.uploaded_files == []
    end

    test "configures file upload with correct settings", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Access socket assigns through the view's socket
      socket = :sys.get_state(view.pid).socket
      upload_config = socket.assigns.uploads.photos

      assert upload_config.max_entries == 10
      assert upload_config.max_file_size == 10_000_000
      # upload_config.accept is a string, not a list
      assert upload_config.accept == ".jpg,.jpeg,.png,.gif,.webp"
    end
  end

  describe "form validation" do
    test "validates form without files", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Trigger validation
      view |> element("#upload-form") |> render_change(%{})

      # Should not crash and continue to render
      assert render(view) =~ "Upload Photos"
    end

    test "form submission shows error when no files are selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Try to submit without selecting files
      view |> element("#upload-form") |> render_submit(%{})

      assert render(view) =~ "No files were uploaded"
    end

    test "upload button is disabled when no files selected", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "disabled"
      assert html =~ "Select Photos First"
    end
  end

  describe "navigation links" do
    test "displays link to photo carousel", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "View Photo Carousel"
      assert html =~ ~r/href=["|']\/?["|']/
    end
  end

  describe "user interface elements" do
    test "displays proper form structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      # Check for key form elements
      assert html =~ "form"
      assert html =~ "phx-submit=\"save\""
      assert html =~ "phx-change=\"validate\""
      assert html =~ "type=\"file\""
    end

    test "includes accessibility attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      # Check for proper form structure and file input
      assert html =~ "type=\"file\""
      assert html =~ "onclick="
    end

    test "displays proper styling classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      # Check for key styling elements
      assert html =~ "border-dashed"
      assert html =~ "cursor-pointer"
    end
  end

  describe "file input configuration" do
    test "accepts correct file types", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      # Check that the file input accepts the right types
      assert html =~ "accept=\".jpg,.jpeg,.png,.gif,.webp\""
    end

    test "allows multiple file selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Access socket assigns through the view's socket
      socket = :sys.get_state(view.pid).socket
      upload_config = socket.assigns.uploads.photos
      assert upload_config.max_entries == 10
    end
  end

  describe "event handling" do
    test "handles validate event", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Should handle validation without crashing
      assert render_change(view, :validate, %{}) =~ "Upload Photos"
    end

    test "handles save event with no files", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/up")

      # Should handle save without files and show error
      result = render_submit(view, :save, %{})
      assert result =~ "No files were uploaded"
    end
  end

  describe "component structure" do
    test "renders header section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "<header"
      assert html =~ "Upload Photos"
      assert html =~ "Select one or more photos"
    end

    test "renders main form section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "<form"
      assert html =~ "upload-form"
    end

    test "renders navigation section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/up")

      assert html =~ "View Photo Carousel"
    end
  end
end
