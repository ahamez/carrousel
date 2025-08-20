defmodule CarrouselWeb.AuthPlug do
  @moduledoc """
  Simple session-based authentication using a 6-digit code from env `CARROUSEL_ACCESS_CODE`.
  Unauthenticated users are redirected to /auth.
  """
  import Plug.Conn
  import Phoenix.Controller, only: [redirect: 2]

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    case get_session(conn, :authed) do
      true ->
        assign(conn, :authed, true)

      _ ->
        conn
        |> assign(:authed, false)
        |> redirect(to: "/auth")
        |> halt()
    end
  end

  @doc """
  Verifies the submitted code against env. Returns true/false.
  """
  def valid_code?(code) when is_binary(code) do
    req = Application.get_env(:carrousel, :access_code)

    cond do
      not is_binary(req) -> false
      not String.match?(code, ~r/^\d{6}$/) -> false
      true -> code == req
    end
  end
end
