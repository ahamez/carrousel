defmodule Carrousel.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # FR-25: log if photos dir is not writable
    _ = Carrousel.PhotoStore.verify_writable_log()

    # Load access code at startup per SRS
    access_code = System.get_env("CARROUSEL_ACCESS_CODE")
    Application.put_env(:carrousel, :access_code, access_code)

    children = [
      CarrouselWeb.Telemetry,
      {Phoenix.PubSub, name: Carrousel.PubSub},
      Carrousel.PhotoIndex,
      Carrousel.PhotoDirWatcher,
      # Start a worker by calling: Carrousel.Worker.start_link(arg)
      # {Carrousel.Worker, arg},
      # Start to serve requests, typically the last entry
      CarrouselWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Carrousel.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    CarrouselWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
