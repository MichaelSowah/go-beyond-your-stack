defmodule PathfinderWeb.GapLive do
  @moduledoc "The skills a learner's goal requires, which are missing, and edits to that list."
  use PathfinderWeb, :live_view

  import PathfinderWeb.LearnerComponents

  alias Pathfinder.{Gaps, Learning, Profiles, Skills}
  alias Pathfinder.Paths.Planner
  alias Pathfinder.Skills.Level

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    profile = Profiles.get_profile!(id)

    {:ok,
     socket
     |> assign(:page_title, "#{profile.name} · Gap")
     |> assign(:profile, profile)
     |> assign(:changes, nil)
     |> assign(:skill_names, Enum.map(Skills.list_skills(), & &1.name))
     |> assign_add_form()
     |> load_gap()}
  end

  defp assign_add_form(socket, params \\ %{"name" => "", "target_level" => "3"}) do
    assign(socket, :add_form, to_form(params, as: :requirement))
  end

  defp load_gap(socket) do
    profile = socket.assigns.profile
    requirements = Gaps.list_requirements(profile)
    gap = Gaps.gap(profile)

    socket
    |> assign(:levels, Profiles.skill_levels(profile.id))
    |> assign(:gap_count, length(gap))
    |> assign(:required_count, Enum.count(requirements, &(not &1.excluded)))
    |> assign(
      :gap_hours,
      gap |> Enum.map(&Planner.estimate_hours(&1.current_level, &1.target_level)) |> Enum.sum()
    )
    |> stream(:requirements, requirements, reset: true)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.learner_nav profile={@profile} active={:gap} />

      <%= if @profile.goal_type do %>
        <.path_changes changes={@changes} profile={@profile} />

        <div class="grid gap-4 sm:grid-cols-3" id="gap-summary">
          <.stat label="Skills the goal needs" value={@required_count} id="stat-required" />
          <.stat label="Missing" value={@gap_count} id="stat-missing" highlight />
          <.stat label="Estimated hours" value={@gap_hours} id="stat-hours" />
        </div>

        <section class="rounded-xl border border-base-300">
          <div class="flex flex-wrap items-center justify-between gap-3 border-b border-base-300 px-5 py-3">
            <div>
              <h2 class="font-medium">Skills for this goal</h2>
              <p class="text-sm text-base-content/60">
                From the skill graph: the goal's skills plus their parent skills as prerequisites.
              </p>
            </div>
            <button
              type="button"
              id="refresh-goal"
              phx-click="refresh_goal"
              class="btn btn-ghost btn-sm"
            >
              <.icon name="hero-arrow-path-micro" class="size-4" /> Recompute from goal
            </button>
          </div>

          <ul id="requirements" phx-update="stream" class="divide-y divide-base-200">
            <li
              id="requirements-empty"
              class="hidden only:block px-5 py-6 text-sm text-base-content/60"
            >
              No skills found for this goal. Add some below.
            </li>
            <li
              :for={{id, requirement} <- @streams.requirements}
              id={id}
              class={[
                "flex flex-wrap items-center justify-between gap-3 px-5 py-3",
                requirement.excluded && "opacity-50"
              ]}
            >
              <span class="flex items-center gap-2 min-w-0">
                <.status_icon status={status(requirement, @levels)} />
                <span class={["font-medium", requirement.excluded && "line-through"]}>
                  {requirement.skill.name}
                </span>
                <.source_badge source={requirement.source} />
              </span>
              <span class="flex items-center gap-4 text-sm">
                <span class="hidden sm:flex items-center gap-2">
                  <.level level={Map.get(@levels, requirement.skill_id, 0)} />
                  <.icon name="hero-arrow-right-micro" class="size-4 text-base-content/40" />
                  <.level level={requirement.target_level} />
                </span>
                <%= if requirement.excluded do %>
                  <button
                    type="button"
                    id={"restore-#{requirement.skill_id}"}
                    phx-click="restore"
                    phx-value-skill-id={requirement.skill_id}
                    class="btn btn-ghost btn-xs"
                  >
                    Restore
                  </button>
                <% else %>
                  <button
                    type="button"
                    id={"exclude-#{requirement.skill_id}"}
                    phx-click="exclude"
                    phx-value-skill-id={requirement.skill_id}
                    class="btn btn-ghost btn-xs text-error"
                  >
                    Remove
                  </button>
                <% end %>
              </span>
            </li>
          </ul>

          <.form
            for={@add_form}
            id="add-requirement-form"
            phx-submit="add"
            class="grid grid-cols-6 items-end gap-2 border-t border-base-300 px-5 py-4"
          >
            <div class="col-span-6 sm:col-span-3">
              <.input
                field={@add_form[:name]}
                label="Add a skill to this goal"
                list="skill-names"
                placeholder="e.g. Docker"
                autocomplete="off"
              />
            </div>
            <div class="col-span-4 sm:col-span-2">
              <.input
                field={@add_form[:target_level]}
                type="select"
                label="Target level"
                options={Level.options()}
              />
            </div>
            <div class="col-span-2 sm:col-span-1">
              <.button class="btn btn-soft btn-primary w-full mb-2">Add</.button>
            </div>
          </.form>
          <.skill_datalist id="skill-names" names={@skill_names} />
        </section>
      <% else %>
        <div class="rounded-xl border border-dashed border-base-300 p-8 text-center" id="no-goal">
          <p class="text-base-content/70">Set a goal first to see which skills you are missing.</p>
          <.button navigate={~p"/profiles/#{@profile}"} variant="primary" class="btn btn-primary mt-4">
            Set a goal
          </.button>
        </div>
      <% end %>
    </Layouts.app>
    """
  end

  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :id, :string, required: true
  attr :highlight, :boolean, default: false

  defp stat(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "rounded-xl border p-4",
        if(@highlight, do: "border-primary/40 bg-primary/5", else: "border-base-300")
      ]}
    >
      <p class="text-sm text-base-content/60">{@label}</p>
      <p class="text-2xl font-semibold tabular-nums">{@value}</p>
    </div>
    """
  end

  attr :status, :atom, required: true

  defp status_icon(%{status: :met} = assigns),
    do: ~H|<.icon name="hero-check-circle-mini" class="size-5 text-success" />|

  defp status_icon(%{status: :missing} = assigns),
    do: ~H|<.icon name="hero-exclamation-circle-mini" class="size-5 text-warning" />|

  defp status_icon(assigns),
    do: ~H|<.icon name="hero-minus-circle-mini" class="size-5 text-base-content/40" />|

  defp status(%{excluded: true}, _levels), do: :removed

  defp status(requirement, levels) do
    if Map.get(levels, requirement.skill_id, 0) >= requirement.target_level,
      do: :met,
      else: :missing
  end

  @impl true
  def handle_event("exclude", %{"skill-id" => skill_id}, socket) do
    socket.assigns.profile
    |> Learning.remove_from_goal(String.to_integer(skill_id))
    |> after_edit(socket)
  end

  def handle_event("restore", %{"skill-id" => skill_id}, socket) do
    socket.assigns.profile
    |> Learning.restore_to_goal(String.to_integer(skill_id))
    |> after_edit(socket)
  end

  def handle_event("add", %{"requirement" => params}, socket) do
    case Learning.add_to_goal(socket.assigns.profile, params["name"], params["target_level"]) do
      {:ok, _} = result -> after_edit(result, assign_add_form(socket))
      error -> after_edit(error, assign_add_form(socket, params))
    end
  end

  def handle_event("refresh_goal", _params, socket) do
    socket.assigns.profile
    |> Learning.refresh_goal()
    |> after_edit(socket)
  end

  defp after_edit({:ok, %{changes: changes}}, socket) do
    {:noreply, socket |> assign(:changes, changes) |> load_gap()}
  end

  defp after_edit({:error, reason}, socket) do
    {:noreply, put_flash(socket, :error, error_message(reason))}
  end
end
