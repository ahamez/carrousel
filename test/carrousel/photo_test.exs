defmodule Carrousel.PhotoTest do
  use ExUnit.Case

  alias Carrousel.Photo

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

  describe "list_photos/0" do
    test "returns empty list when no photos exist" do
      assert Photo.list_photos() == []
    end

    test "returns list of photos sorted by upload time" do
      # Create test image files with different timestamps
      create_test_image("1640995200_older.jpg")
      # Small delay to ensure different timestamps
      :timer.sleep(10)
      create_test_image("1640995260_newer.jpg")

      photos = Photo.list_photos()

      assert length(photos) == 2
      assert Enum.at(photos, 0).filename == "1640995200_older.jpg"
      assert Enum.at(photos, 1).filename == "1640995260_newer.jpg"

      # Check that all photos have required fields
      for photo <- photos do
        assert Map.has_key?(photo, :filename)
        assert Map.has_key?(photo, :path)
        assert Map.has_key?(photo, :uploaded_at)
        assert photo.path =~ "/uploads/photos/"
      end
    end

    test "filters out non-image files" do
      create_test_file("document.txt", "Not an image")
      create_test_image("photo.jpg")

      photos = Photo.list_photos()

      assert length(photos) == 1
      assert Enum.at(photos, 0).filename == "photo.jpg"
    end

    test "handles various image extensions" do
      extensions = [".jpg", ".jpeg", ".png", ".gif", ".webp"]

      for {ext, index} <- Enum.with_index(extensions) do
        create_test_image("photo#{index}#{ext}")
      end

      photos = Photo.list_photos()
      assert length(photos) == length(extensions)
    end
  end

  describe "save_photo/1" do
    test "saves photo successfully" do
      source_path = create_temp_image()
      upload = %{path: source_path, client_name: "test_photo.jpg"}

      assert {:ok, photo} = Photo.save_photo(upload)
      assert photo.original_name == "test_photo.jpg"
      assert photo.path =~ "/uploads/photos/"
      assert photo.filename =~ "_test_photo.jpg"
      assert %DateTime{} = photo.uploaded_at

      # Verify file was actually copied
      destination = Path.join(@test_photos_dir, photo.filename)
      assert File.exists?(destination)

      # Clean up temp file
      File.rm!(source_path)
    end

    test "returns error when source file doesn't exist" do
      upload = %{path: "/nonexistent/file.jpg", client_name: "test.jpg"}

      assert {:error, _reason} = Photo.save_photo(upload)
    end

    test "creates unique filenames with timestamps" do
      source_path1 = create_temp_image()
      source_path2 = create_temp_image()

      upload1 = %{path: source_path1, client_name: "same_name.jpg"}
      upload2 = %{path: source_path2, client_name: "same_name.jpg"}

      {:ok, photo1} = Photo.save_photo(upload1)
      # Ensure different timestamp
      :timer.sleep(1000)
      {:ok, photo2} = Photo.save_photo(upload2)

      assert photo1.filename != photo2.filename
      assert photo1.filename =~ "_same_name.jpg"
      assert photo2.filename =~ "_same_name.jpg"

      # Clean up temp files
      File.rm!(source_path1)
      File.rm!(source_path2)
    end
  end

  # Helper functions

  defp create_test_image(filename) do
    path = Path.join(@test_photos_dir, filename)
    # Create a minimal valid JPEG file (just a placeholder)
    File.write!(path, <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46>>)
    path
  end

  defp create_test_file(filename, content) do
    path = Path.join(@test_photos_dir, filename)
    File.write!(path, content)
    path
  end

  defp create_temp_image do
    temp_dir = System.tmp_dir!()
    temp_path = Path.join(temp_dir, "temp_image_#{:rand.uniform(10000)}.jpg")
    # Create a minimal valid JPEG file
    File.write!(temp_path, <<0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46>>)
    temp_path
  end
end
