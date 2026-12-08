defmodule PathfinderWeb.PathLive do
  @moduledoc "A learner's path: progress, the next step, and marking steps done."
  use PathfinderWeb, :live_view

  import PathfinderWeb.LearnerComponents

  alias Pathfinder.{Paths, Profiles}
  alias Pathfinder.Skills.Level

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    profile = Profiles.get_profile!(id)

    {:ok,
     socket
     |> assign(:page_title, "#{profile.name} · Path")
     |> assign(:profile, profile)
     |> assign(:changes, nil)
     |> load_path()}
  end

  defp load_path(socket) do
    steps = Paths.list_steps(socket.assigns.profile)
    next = Enum.find(steps, &(&1.status == :pending))

    socket
    |> assign(:progress, Paths.progress(steps))
    |> assign(:next_step, next)
    |> stream(:steps, steps, reset: true)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.learner_nav profile={@profile} active={:path} />
      <.path_changes changes={@changes} />

      <section class="rounded-xl border border-base-300 p-5 space-y-3" id="progress">
        <div class="flex flex-wrap items-end justify-between gap-2">
          <div>
            <p class="text-sm text-base-content/60">Progress</p>
            <p class="text-2xl font-semibold tabular-nums" id="progress-count">
              {@progress.done} of {@progress.total} steps
            </p>
          </div>
          <p class="text-sm text-base-content/60" id="progress-hours">
            about {@progress.hours_left} hours to go
          </p>
        </div>
        <div class="h-2 overflow-hidden rounded-full bg-base-200">
          <div
            class="h-full rounded-full bg-primary transition-all duration-500"
            style={"width: #{@progress.percent}%"}
          />
        </div>
      </section>

      <%= cond do %>
        <% @next_step -> %>
          <section
            class="rounded-xl border-2 border-primary/50 bg-primary/5 p-5 space-y-3"
            id="next-step"
          >
            <p class="text-xs font-semibold uppercase tracking-wide text-primary">Next up</p>
            <h2 class="text-xl font-semibold">{@next_step.title}</h2>
            <p class="text-base-content/80">{@next_step.details}</p>
            <div class="rounded-lg bg-base-100 p-3 text-sm">
              <p class="font-medium">
                <.icon name="hero-check-badge-micro" class="size-4 text-primary" /> Done when
              </p>
              <p class="text-base-content/80">{@next_step.done_criteria}</p>
            </div>
            <div class="flex flex-wrap items-center justify-between gap-3">
              <span class="text-sm text-base-content/60">
                About {@next_step.est_hours} hours · reach {Level.label(@next_step.target_level)}
              </span>
              <button
                type="button"
                id="complete-next"
                phx-click="complete"
                phx-value-id={@next_step.id}
                class="btn btn-primary"
              >
                <.icon name="hero-check-micro" class="size-4" /> Mark as done
              </button>
            </div>
          </section>
        <% @progress.total > 0 -> %>
          <section
            class="rounded-xl border-2 border-success/50 bg-success/5 p-6 text-center"
            id="path-complete"
          >
            <.icon name="hero-trophy" class="size-8 text-success" />
            <p class="mt-2 text-lg font-semibold">Path complete</p>
            <p class="text-base-content/70">Every skill your goal needs is at its target level.</p>
          </section>
        <% true -> %>
          <section
            class="rounded-xl border border-dashed border-base-300 p-8 text-center"
            id="no-path"
          >
            <p class="text-base-content/70">
              No steps yet. Set a goal, or rebuild if you just changed your skills.
            </p>
            <.button navigate={~p"/profiles/#{@profile}"} class="btn btn-soft btn-primary mt-4">
              Go to goal
            </.button>
          </section>
      <% end %>

      <section class="rounded-xl border border-base-300">
        <div class="flex items-center justify-between border-b border-base-300 px-5 py-3">
          <h2 class="font-medium">All steps</h2>
          <button type="button" id="rebuild-path" phx-click="rebuild" class="btn btn-ghost btn-sm">
            <.icon name="hero-arrow-path-micro" class="size-4" /> Rebuild path
          </button>
        </div>
        <ol id="steps" phx-update="stream" class="divide-y divide-base-200">
          <li id="steps-empty" class="hidden only:block px-5 py-6 text-sm text-base-content/60">
            No steps.
          </li>
          <li
            :for={{id, step} <- @streams.steps}
            id={id}
            class={[
              "flex items-start gap-4 px-5 py-3",
              @next_step && step.id == @next_step.id && "bg-primary/5"
            ]}
          >
            <span class={[
              "mt-0.5 grid size-7 shrink-0 place-items-center rounded-full text-xs font-semibold",
              if(step.status == :done,
                do: "bg-success text-success-content",
                else: "bg-base-200 text-base-content/70"
              )
            ]}>
              <%= if step.status == :done do %>
                <.icon name="hero-check-micro" class="size-4" />
              <% else %>
                {step.position}
              <% end %>
            </span>
            <div class="min-w-0 flex-1">
              <p class={["font-medium", step.status == :done && "text-base-content/60 line-through"]}>
                {step.title}
              </p>
              <p class="text-xs text-base-content/60">
                {step.skill.name} · {step.est_hours} h
                <span :if={step.source == :agent} class="ml-1 text-accent">· written by coach</span>
              </p>
            </div>
            <button
              :if={step.status == :pending}
              type="button"
              id={"complete-step-#{step.id}"}
              phx-click="complete"
              phx-value-id={step.id}
              class="btn btn-ghost btn-xs"
            >
              Done
            </button>
          </li>
        </ol>
      </section>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("complete", %{"id" => id}, socket) do
    step = Paths.get_step!(id)
    profile = socket.assigns.profile

    with true <- step.profile_id == profile.id,
         {:ok, %{step: done, next: next}} <- Paths.complete_step(step) do
      message =
        case next do
          nil ->
            "Done: #{step.skill.name} is now #{Level.label(done.target_level)}. Path complete!"

          next ->
            "Done: #{step.skill.name} is now #{Level.label(done.target_level)}. Next: #{next.title}."
        end

      {:noreply, socket |> put_flash(:info, message) |> assign(:changes, nil) |> load_path()}
    else
      false ->
        {:noreply, put_flash(socket, :error, "That step belongs to another learner.")}

      {:error, :already_done} ->
        {:noreply, socket |> put_flash(:info, "Already done.") |> load_path()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  def handle_event("rebuild", _params, socket) do
    case Paths.rebuild_path(socket.assigns.profile) do
      {:ok, %{changes: changes}} -> {:noreply, socket |> assign(:changes, changes) |> load_path()}
      {:error, reason} -> {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end
end
