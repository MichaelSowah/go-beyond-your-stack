defmodule PathfinderWeb.CoachHook do
  @moduledoc """
  Shared by every LiveView: assigns the coach's status and handles the header
  switch that simulates an LLM outage, so the fallback can be shown live.
  """
  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [attach_hook: 4, put_flash: 3]

  alias Pathfinder.Coach

  def on_mount(:default, _params, _session, socket) do
    {:cont,
     socket
     |> assign(:coach_status, Coach.status())
     |> attach_hook(:coach_outage, :handle_event, &handle_event/3)}
  end

  defp handle_event("toggle_coach_outage", _params, socket) do
    Coach.set_outage(not Coach.outage?())
    status = Coach.status()

    message =
      if status == :outage,
        do: "Simulated LLM outage on: the coach falls back to rules.",
        else: "Simulated LLM outage off."

    {:halt, socket |> assign(:coach_status, status) |> put_flash(:info, message)}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}
end
