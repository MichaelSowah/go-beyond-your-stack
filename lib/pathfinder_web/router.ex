defmodule PathfinderWeb.Router do
  use PathfinderWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PathfinderWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PathfinderWeb do
    pipe_through :browser

    live_session :default, on_mount: [PathfinderWeb.CoachHook] do
      live "/", ProfileLive.Index, :index
      live "/profiles/:id", ProfileLive.Show, :show
      live "/profiles/:id/gap", GapLive, :show
      live "/profiles/:id/path", PathLive, :show
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", PathfinderWeb do
  #   pipe_through :api
  # end
end
