defmodule CarrouselWeb.AuthPlugTest do
  use CarrouselWeb.ConnCase, async: false

  alias CarrouselWeb.AuthPlug

  setup do
    # Store original env var
    original_code = System.get_env("CARROUSEL_ACCESS_CODE")

    on_exit(fn ->
      if original_code do
        System.put_env("CARROUSEL_ACCESS_CODE", original_code)
      else
        System.delete_env("CARROUSEL_ACCESS_CODE")
      end
    end)

    %{original_code: original_code}
  end

  describe "call/2" do
    test "allows authenticated users to pass through", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:authed, true)
        |> AuthPlug.call([])

      assert conn.assigns.authed == true
      refute conn.halted
    end

    test "redirects unauthenticated users to /auth", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> AuthPlug.call([])

      assert conn.assigns.authed == false
      assert redirected_to(conn) == "/auth"
      assert conn.halted
    end

    test "redirects users with nil session to /auth", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{authed: nil})
        |> AuthPlug.call([])

      assert conn.assigns.authed == false
      assert redirected_to(conn) == "/auth"
      assert conn.halted
    end

    test "redirects users with false session to /auth", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{authed: false})
        |> AuthPlug.call([])

      assert conn.assigns.authed == false
      assert redirected_to(conn) == "/auth"
      assert conn.halted
    end
  end

  describe "valid_code?/1" do
    test "returns true for valid 6-digit code when env is set" do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")
      Application.put_env(:carrousel, :access_code, "123456")
      assert AuthPlug.valid_code?("123456") == true
    end

    test "returns false for incorrect code when env is set" do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")
      Application.put_env(:carrousel, :access_code, "123456")
      assert AuthPlug.valid_code?("654321") == false
    end

    test "returns false when env is not set" do
      System.delete_env("CARROUSEL_ACCESS_CODE")
      Application.put_env(:carrousel, :access_code, nil)
      assert AuthPlug.valid_code?("123456") == false
    end

    test "returns false for non-6-digit codes" do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")
      Application.put_env(:carrousel, :access_code, "123456")
      assert AuthPlug.valid_code?("12345") == false
      assert AuthPlug.valid_code?("1234567") == false
      assert AuthPlug.valid_code?("") == false
    end

    test "returns false for codes with non-digits" do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")
      Application.put_env(:carrousel, :access_code, "123456")
      assert AuthPlug.valid_code?("12345a") == false
      assert AuthPlug.valid_code?("12 456") == false
      assert AuthPlug.valid_code?("123-56") == false
    end

    test "returns false for nil code" do
      System.put_env("CARROUSEL_ACCESS_CODE", "123456")
      Application.put_env(:carrousel, :access_code, "123456")

      assert_raise FunctionClauseError, fn ->
        AuthPlug.valid_code?(nil)
      end
    end

    test "handles empty string env var" do
      System.put_env("CARROUSEL_ACCESS_CODE", "")
      Application.put_env(:carrousel, :access_code, "")
      assert AuthPlug.valid_code?("123456") == false
      assert AuthPlug.valid_code?("") == false
    end

    test "handles malformed env var" do
      System.put_env("CARROUSEL_ACCESS_CODE", "abc123")
      Application.put_env(:carrousel, :access_code, "abc123")
      assert AuthPlug.valid_code?("123456") == false
      assert AuthPlug.valid_code?("abc123") == false
    end
  end

  describe "init/1" do
    test "returns options unchanged" do
      opts = [some: :option]
      assert AuthPlug.init(opts) == opts
    end

    test "returns empty list unchanged" do
      assert AuthPlug.init([]) == []
    end
  end
end
