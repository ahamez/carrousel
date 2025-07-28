defmodule Carrousel.AuthTest do
  use ExUnit.Case

  alias Carrousel.Auth

  describe "valid_code?/1" do
    test "returns true for correct 6-digit code" do
      # Mock the configured code
      Application.put_env(:carrousel, :upload_auth_code, "123456")

      assert Auth.valid_code?("123456")
    end

    test "returns false for incorrect 6-digit code" do
      Application.put_env(:carrousel, :upload_auth_code, "123456")

      refute Auth.valid_code?("654321")
    end

    test "returns false for non-string input" do
      refute Auth.valid_code?(123_456)
      refute Auth.valid_code?(nil)
      refute Auth.valid_code?(:invalid)
    end

    test "returns false for empty string" do
      refute Auth.valid_code?("")
    end

    test "returns false for codes with wrong length" do
      Application.put_env(:carrousel, :upload_auth_code, "123456")

      # too short
      refute Auth.valid_code?("12345")
      # too long
      refute Auth.valid_code?("1234567")
    end
  end

  describe "get_auth_code/0" do
    test "returns the configured auth code" do
      Application.put_env(:carrousel, :upload_auth_code, "987654")

      assert Auth.get_auth_code() == "987654"
    end
  end

  describe "valid_format?/1" do
    test "returns true for exactly 6 digits" do
      assert Auth.valid_format?("123456")
      assert Auth.valid_format?("000000")
      assert Auth.valid_format?("999999")
    end

    test "returns false for non-6-digit strings" do
      # too short
      refute Auth.valid_format?("12345")
      # too long
      refute Auth.valid_format?("1234567")
      # empty
      refute Auth.valid_format?("")
      # contains letter
      refute Auth.valid_format?("12345a")
      # contains space
      refute Auth.valid_format?("12 456")
      # contains dash
      refute Auth.valid_format?("12-456")
    end

    test "returns false for non-string input" do
      refute Auth.valid_format?(123_456)
      refute Auth.valid_format?(nil)
      refute Auth.valid_format?(:invalid)
      refute Auth.valid_format?([1, 2, 3, 4, 5, 6])
    end
  end
end
