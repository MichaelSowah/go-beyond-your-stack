defmodule PathfinderWeb.ProfileLive.Show do
  @moduledoc "A learner's skills and goal."
  use PathfinderWeb, :live_view

  import PathfinderWeb.LearnerComponents

  alias Pathfinder.{Learning, Profiles, Skills}
  alias Pathfinder.Goals.Roles
  alias Pathfinder.Skills.Level

  @goal_type_options [
    {"A role", "role"},
    {"A new stack", "stack"},
    {"A project", "project"}
  ]

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    profile = Profiles.get_profile!(id)

    {:ok,
     socket
     |> assign(:page_title, profile.name)
     |> assign(:skill_names, Enum.map(Skills.list_skills(), & &1.name))
     |> assign(:changes, nil)
     |> assign(:goal_form, to_form(Profiles.change_goal(profile)))
     |> assign(:details_form, to_form(Profiles.change_profile(profile)))
     |> assign(:importing, false)
     |> assign(:import_notice, nil)
     |> assign(:imported, [])
     |> assign_skill_form()
     |> assign_profile(profile)}
  end

  defp assign_profile(socket, profile) do
    socket
    |> assign(:profile, profile)
    |> assign(:skills_empty?, profile.skills == [])
    |> stream(:skills, profile.skills, reset: true)
  end

  defp assign_skill_form(socket, params \\ %{"name" => "", "level" => "3", "years" => ""}) do
    assign(socket, :skill_form, to_form(params, as: :skill))
  end

  defp reload(socket) do
    profile = Profiles.get_profile!(socket.assigns.profile.id)

    socket
    |> assign(:details_form, to_form(Profiles.change_profile(profile)))
    |> assign_profile(profile)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} coach_status={@coach_status}>
      <.learner_nav profile={@profile} active={:profile} />
      <.path_changes changes={@changes} profile={@profile} />

      <section class="rounded-xl border border-base-300 p-5 space-y-3" id="about-section">
        <div>
          <h2 class="font-medium">About you</h2>
          <p class="text-sm text-base-content/60">
            A few sentences about your experience. The coach can read your skills from it.
          </p>
        </div>
        <.form
          for={@details_form}
          id="details-form"
          phx-change="validate_details"
          phx-submit="save_details"
        >
          <.input
            field={@details_form[:bio]}
            type="textarea"
            rows="3"
            placeholder="e.g. Five years building Flutter apps, some Vue.js, comfortable with Git and REST APIs."
          />
          <div class="flex flex-wrap gap-2">
            <.button class="btn btn-soft btn-sm" phx-disable-with="Saving…">Save</.button>
            <button
              type="button"
              id="import-from-bio"
              phx-click="import_from_bio"
              disabled={@importing}
              class="btn btn-accent btn-sm"
            >
              <%= if @importing do %>
                <.coach_spinner /> The coach is reading…
              <% else %>
                <.icon name="hero-sparkles-micro" class="size-4" /> Import my skills with the coach
              <% end %>
            </button>
          </div>
        </.form>
        <.coach_notice result={@import_notice} id="import-notice">
          <%= if @imported == [] do %>
            No new skills found.
          <% else %>
            Added {Enum.join(@imported, ", ")}. Check the levels below and adjust them if needed.
          <% end %>
          <span :if={ignored(@import_notice) != []} class="block text-base-content/60">
            Not in the skill graph, so not added: {Enum.join(ignored(@import_notice), ", ")}.
          </span>
        </.coach_notice>
      </section>

      <div class="grid gap-6 lg:grid-cols-2">
        <section class="rounded-xl border border-base-300 p-5 space-y-4" id="skills-section">
          <div>
            <h2 class="font-medium">Skills you have</h2>
            <p class="text-sm text-base-content/60">
              Pick from the skill graph or type a new one. Level 1 is a novice, 5 an expert.
            </p>
          </div>

          <ul id="profile-skills" phx-update="stream" class="divide-y divide-base-200">
            <li id="skills-empty" class="hidden only:block py-4 text-sm text-base-content/60">
              No skills yet.
            </li>
            <li
              :for={{id, profile_skill} <- @streams.skills}
              id={id}
              class="flex items-center justify-between gap-3 py-2"
            >
              <span class="min-w-0">
                <span class="font-medium">{profile_skill.skill.name}</span>
                <span
                  :if={profile_skill.skill.custom}
                  class="ml-1 rounded bg-base-200 px-1.5 text-xs text-base-content/60"
                >
                  custom
                </span>
                <span class="block text-xs text-base-content/60">
                  {format_years(profile_skill.years)}
                </span>
              </span>
              <span class="flex items-center gap-3">
                <.level level={profile_skill.level} />
                <button
                  type="button"
                  id={"remove-skill-#{profile_skill.skill_id}"}
                  phx-click="remove_skill"
                  phx-value-skill-id={profile_skill.skill_id}
                  class="rounded p-1 text-base-content/40 transition hover:bg-error/10 hover:text-error"
                  aria-label={"Remove #{profile_skill.skill.name}"}
                >
                  <.icon name="hero-x-mark-micro" class="size-4" />
                </button>
              </span>
            </li>
          </ul>

          <.form
            for={@skill_form}
            id="skill-form"
            phx-change="change_skill"
            phx-submit="add_skill"
            class="grid grid-cols-6 gap-2 items-end"
          >
            <div class="col-span-6 sm:col-span-3">
              <.input
                field={@skill_form[:name]}
                label="Skill"
                list="skill-names"
                placeholder="e.g. JavaScript"
                autocomplete="off"
              />
            </div>
            <div class="col-span-3 sm:col-span-2">
              <.input
                field={@skill_form[:level]}
                type="select"
                label="Level"
                options={Level.options()}
              />
            </div>
            <div class="col-span-3 sm:col-span-1">
              <.input
                field={@skill_form[:years]}
                type="number"
                label="Years"
                min="0"
                max="50"
                step="0.5"
              />
            </div>
            <div class="col-span-6">
              <.button class="btn btn-soft btn-primary w-full" phx-disable-with="Saving…">
                <.icon name="hero-plus-micro" class="size-4" /> Add or update skill
              </.button>
            </div>
          </.form>
          <.skill_datalist id="skill-names" names={@skill_names} />
        </section>

        <section class="rounded-xl border border-base-300 p-5 space-y-4" id="goal-section">
          <div>
            <h2 class="font-medium">Your goal</h2>
            <p class="text-sm text-base-content/60">
              A role, a new stack (even one outside the graph, like Elixir) or a project you want to build.
            </p>
          </div>

          <.form for={@goal_form} id="goal-form" phx-change="validate_goal" phx-submit="save_goal">
            <.input
              field={@goal_form[:goal_type]}
              type="select"
              label="I want to reach"
              prompt="Choose a goal type"
              options={goal_type_options()}
            />
            <%= case goal_type(@goal_form) do %>
              <% "role" -> %>
                <.input
                  field={@goal_form[:goal_target]}
                  type="select"
                  label="Role"
                  prompt="Choose a role"
                  options={Roles.options()}
                />
              <% "stack" -> %>
                <.input
                  field={@goal_form[:goal_target]}
                  label="Stack or skill"
                  list="skill-names"
                  placeholder="e.g. Elixir, Golang, Kubernetes"
                  autocomplete="off"
                />
              <% "project" -> %>
                <.input
                  field={@goal_form[:goal_target]}
                  type="textarea"
                  label="Project"
                  rows="4"
                  placeholder="e.g. A React dashboard backed by Postgres, deployed with Docker on AWS."
                />
              <% _ -> %>
            <% end %>
            <.button
              :if={goal_type(@goal_form)}
              variant="primary"
              class="btn btn-primary w-full"
              phx-disable-with="Analysing…"
            >
              Save goal and find my gap
            </.button>
          </.form>
        </section>
      </div>
    </Layouts.app>
    """
  end

  defp goal_type_options, do: @goal_type_options

  defp goal_type(form) do
    case form[:goal_type].value do
      value when value in [nil, ""] -> nil
      value -> to_string(value)
    end
  end

  defp format_years(years) when years in [0, +0.0], do: "New to it"
  defp format_years(years) when years == 1, do: "1 year"

  defp format_years(years) do
    formatted = if years == trunc(years), do: trunc(years), else: years
    "#{formatted} years"
  end

  defp ignored(%{source: :agent, value: %{ignored: ignored}}), do: ignored
  defp ignored(_result), do: []

  @impl true
  # Tracking the typed values means that resetting the form after a save is a
  # real change, so LiveView clears the inputs in the browser.
  def handle_event("change_skill", %{"skill" => params}, socket) do
    {:noreply, assign_skill_form(socket, params)}
  end

  def handle_event("validate_details", %{"profile" => params}, socket) do
    form = socket.assigns.profile |> Profiles.change_profile(params) |> to_form(action: :validate)
    {:noreply, assign(socket, :details_form, form)}
  end

  def handle_event("save_details", %{"profile" => params}, socket) do
    case Profiles.update_profile(socket.assigns.profile, params) do
      {:ok, _profile} -> {:noreply, socket |> put_flash(:info, "Saved.") |> reload()}
      {:error, changeset} -> {:noreply, assign(socket, :details_form, to_form(changeset))}
    end
  end

  # Saves the bio as typed, then lets the coach read it in the background.
  def handle_event("import_from_bio", _params, socket) do
    bio = socket.assigns.details_form[:bio].value

    case Profiles.update_profile(socket.assigns.profile, %{bio: bio}) do
      {:ok, profile} ->
        {:noreply,
         socket
         |> assign(:importing, true)
         |> assign(:import_notice, nil)
         |> start_async(:import_bio, fn -> Learning.import_skills_from_bio(profile) end)}

      {:error, changeset} ->
        {:noreply, assign(socket, :details_form, to_form(changeset))}
    end
  end

  def handle_event("add_skill", %{"skill" => params}, socket) do
    case Learning.put_skill(socket.assigns.profile, params) do
      {:ok, %{changes: changes}} ->
        {:noreply,
         socket
         |> put_flash(:info, "Saved #{String.trim(params["name"])}.")
         |> assign(:changes, goal_changes(socket, changes))
         |> assign_skill_form()
         |> reload()}

      {:error, reason} ->
        {:noreply,
         socket |> put_flash(:error, error_message(reason)) |> assign_skill_form(params)}
    end
  end

  def handle_event("remove_skill", %{"skill-id" => skill_id}, socket) do
    {:ok, %{changes: changes}} =
      Learning.remove_skill(socket.assigns.profile, String.to_integer(skill_id))

    {:noreply, socket |> assign(:changes, goal_changes(socket, changes)) |> reload()}
  end

  def handle_event("validate_goal", %{"profile" => params}, socket) do
    # Switching the goal type clears the target, since a role key is not a stack name.
    # The cleared field is marked unused so its "can't be blank" error waits until
    # the learner types in it or submits.
    params =
      if params["goal_type"] != goal_type(socket.assigns.goal_form),
        do: Map.merge(params, %{"goal_target" => "", "_unused_goal_target" => ""}),
        else: params

    form =
      socket.assigns.profile
      |> Profiles.change_goal(params)
      |> to_form(action: :validate)

    {:noreply, assign(socket, :goal_form, form)}
  end

  def handle_event("save_goal", %{"profile" => params}, socket) do
    case Learning.set_goal(socket.assigns.profile, params) do
      {:ok, %{profile: profile}} ->
        {:noreply,
         socket
         |> put_flash(:info, "Goal saved: #{goal_summary(profile)}.")
         |> push_navigate(to: ~p"/profiles/#{profile}/gap")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :goal_form, to_form(changeset))}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  @impl true
  def handle_async(
        :import_bio,
        {:ok, {:ok, %{result: result, added: added, changes: changes}}},
        socket
      ) do
    {:noreply,
     socket
     |> assign(:importing, false)
     |> assign(:import_notice, result)
     |> assign(:imported, added)
     |> assign(:changes, goal_changes(socket, changes))
     |> reload()}
  end

  def handle_async(:import_bio, {:ok, {:error, reason}}, socket) do
    {:noreply, socket |> assign(:importing, false) |> put_flash(:error, error_message(reason))}
  end

  def handle_async(:import_bio, {:exit, _reason}, socket) do
    {:noreply,
     socket |> assign(:importing, false) |> put_flash(:error, "The import stopped unexpectedly.")}
  end

  # Skill edits only change the path when there is a goal to measure them against.
  defp goal_changes(socket, changes),
    do: if(socket.assigns.profile.goal_type, do: changes, else: nil)
end
