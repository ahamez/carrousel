defmodule Carrousel.PhotoName do
  @moduledoc """
  Utilities for working with stored photo filenames.

  Filenames follow: `<TIMESTAMP>-<SHA-1>.<EXT>` where
  - `TIMESTAMP` is at least 14 digits (milliseconds resolution string)
  - `SHA-1` is 40 lowercase hex chars
  - `EXT` is one or more alphanumeric characters
  """

  @pattern ~r/^\d{14,}-[a-f0-9]{40}\.[A-Za-z0-9]+$/

  @type parsed :: %{timestamp: integer(), hash: String.t(), ext: String.t()}

  @doc """
  Returns true if the filename matches the expected storage pattern.
  """
  @spec valid?(String.t()) :: boolean()
  def valid?(name) when is_binary(name), do: String.match?(name, @pattern)

  @doc """
  Parses a stored photo filename into its components.

  Returns `{:ok, %{timestamp: integer, hash: binary, ext: binary}}` or `:error`.
  """
  @spec parse(String.t()) :: {:ok, parsed()} | :error
  def parse(name) when is_binary(name) do
    with true <- valid?(name),
         [ts_str, rest] <- String.split(name, "-", parts: 2),
         <<hash::binary-size(40), ".", ext::binary>> <- rest,
         {ts, ""} <- Integer.parse(ts_str) do
      {:ok, %{timestamp: ts, hash: hash, ext: ext}}
    else
      _ -> :error
    end
  end

  @doc """
  Extracts the 40-character SHA-1 from a valid filename or returns nil.
  """
  @spec hash(String.t()) :: String.t() | nil
  def hash(name) do
    case parse(name) do
      {:ok, %{hash: h}} -> h
      _ -> nil
    end
  end

  @doc """
  Extracts the timestamp from a valid filename or returns nil.
  """
  @spec timestamp(String.t()) :: integer() | nil
  def timestamp(name) do
    case parse(name) do
      {:ok, %{timestamp: ts}} -> ts
      _ -> nil
    end
  end

  @doc """
  Builds a stored filename from timestamp, SHA-1 hash, and extension.

  - `ts` may be an integer or a numeric string (at least 14 digits recommended)
  - `hash` should be a 40-character lowercase hex string
  - `ext` may include or omit a leading dot
  """
  @spec build(integer() | String.t(), String.t(), String.t()) :: String.t()
  def build(ts, hash, ext) do
    ts_str = if is_integer(ts), do: Integer.to_string(ts), else: ts
    ext_str = String.trim_leading(ext, ".")
    "#{ts_str}-#{String.downcase(hash)}.#{ext_str}"
  end
end
