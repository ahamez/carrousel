if System.get_env("RUN_E2E") == "1" do
  Application.ensure_all_started(:wallaby)
end

ExUnit.configure(exclude: [:e2e])
ExUnit.start()
