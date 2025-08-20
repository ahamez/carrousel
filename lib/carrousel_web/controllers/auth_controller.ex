defmodule CarrouselWeb.AuthController do
  use CarrouselWeb, :controller

  def new(conn, _params) do
    render(conn, :new)
  end

  def create(conn, %{"code" => code}) do
    if CarrouselWeb.AuthPlug.valid_code?(code) do
      conn
      |> put_session(:authed, true)
      |> configure_session(renew: true)
      |> put_flash(:info, "Authenticated")
      |> redirect(to: ~p"/")
    else
      conn
      |> put_flash(:error, "Invalid code")
      |> render(:new)
    end
  end
end
