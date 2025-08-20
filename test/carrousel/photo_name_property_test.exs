defmodule Carrousel.PhotoNamePropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Carrousel.PhotoName

  property "parse(build(ts, hash, ext)) round-trips" do
    # timestamps with 14-20 digits
    gen_ts =
      one_of([
        map(integer(10_000_000_000_000..9_999_999_999_999_999_999), & &1),
        map(integer(10_000_000_000_000..99_999_999_999_999), &Integer.to_string/1)
      ])

    gen_hex =
      bind(constant(40), fn len ->
        string(:alphanumeric, length: len)
        |> map(fn s ->
          s
          |> String.downcase()
          |> String.replace(~r/[^a-f0-9]/, "a")
          |> String.slice(0, 40)
        end)
      end)

    gen_ext = string([?A..?Z, ?a..?z, ?0..?9], min_length: 1, max_length: 8)

    check all(
            ts <- gen_ts,
            hash <- gen_hex,
            ext <- gen_ext
          ) do
      name = PhotoName.build(ts, hash, ext)
      assert PhotoName.valid?(name)

      ts_int = if is_integer(ts), do: ts, else: String.to_integer(ts)

      assert {:ok, %{timestamp: ^ts_int, hash: ^hash, ext: ^ext}} = PhotoName.parse(name)
      assert PhotoName.hash(name) == hash
      assert PhotoName.timestamp(name) == ts_int
    end
  end

  test "build/3 normalizes leading dot in extension" do
    name = PhotoName.build(20_240_101_123_456, String.duplicate("a", 40), ".JpG")
    assert PhotoName.valid?(name)
    assert {:ok, %{ext: ext}} = PhotoName.parse(name)
    assert ext == "JpG"
  end

  test "invalid names are rejected by valid?/1 and parse/1" do
    for invalid <- [
          # timestamp too short
          "123-#{String.duplicate("a", 40)}.jpg",
          # non-hex hash
          "#{String.duplicate("1", 14)}-#{String.duplicate("G", 40)}.jpg",
          # short hash
          "#{String.duplicate("1", 14)}-#{String.duplicate("a", 39)}.jpg",
          # empty ext
          "#{String.duplicate("1", 14)}-#{String.duplicate("a", 40)}.",
          # no ext
          "#{String.duplicate("1", 14)}-#{String.duplicate("a", 40)}"
        ] do
      refute PhotoName.valid?(invalid)
      assert :error == PhotoName.parse(invalid)
    end
  end
end
