defmodule CarrouselWeb.Router do
  use CarrouselWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CarrouselWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :auth do
    plug CarrouselWeb.AuthPlug
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", CarrouselWeb do
    pipe_through :browser

    get "/auth", AuthController, :new
    post "/auth", AuthController, :create
  end

  scope "/", CarrouselWeb do
    pipe_through [:browser, :auth]
    live "/", CarrouselLive
    # Serve photos from the configured directory via controller (auth-protected)
    get "/photos/:name", PhotosController, :show
    live "/admin", AdminLive
  end

  # Other scopes may use custom stacks.
  # scope "/api", CarrouselWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard in development
  if Application.compile_env(:carrousel, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through [:browser, :auth]

      live_dashboard "/dashboard", metrics: CarrouselWeb.Telemetry
    end
  end
end
