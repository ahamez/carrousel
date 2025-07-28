defmodule Carrousel.Auth do
  @moduledoc """
  Handles authentication for photo uploads using a 6-digit code.
  """

  @doc """
  Validates the provided code against the configured upload authorization code.
  """
  def valid_code?(code) when is_binary(code) do
    configured_code = Application.get_env(:carrousel, :upload_auth_code)
    code == configured_code
  end

  def valid_code?(_), do: false

  @doc """
  Gets the configured upload authorization code.
  """
  def get_auth_code do
    Application.get_env(:carrousel, :upload_auth_code)
  end

  @doc """
  Validates that a code is exactly 6 digits.
  """
  def valid_format?(code) when is_binary(code) do
    String.match?(code, ~r/^\d{6}$/)
  end

  def valid_format?(_), do: false
end
