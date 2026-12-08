defmodule PathfinderWeb.ProfileLive.Index do
  @moduledoc "Lists learners and creates new ones."
  use PathfinderWeb, :live_view

  import PathfinderWeb.LearnerComponents, only: [goal_summary: 1]

  alias Pathfinder.Profiles
  alias Pathfinder.Profiles.Profile

  @impl true
  def mount(_params, _session, socket) do
    profiles = Profiles.list_profiles()

    {:ok,
     socket
     |> assign(:page_title, "Learners")
     |> assign(:form, to_form(Profiles.change_profile(%Profile{})))
     |> assign(:profiles_empty?, profiles == [])
     |> stream(:profiles, profiles)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} coach_status={@coach_status}>
      <section class="space-y-2">
        <h1 class="text-3xl font-semibold tracking-tight">Where do you want to go next?</h1>
        <p class="max-w-2xl text-base-content/70">
          Describe what you know and where you want to go: a role, a new stack or a project.
          Pathfinder finds the missing skills in the skill graph, orders them into a learning path,
          and keeps it up to date as you progress.
        </p>
      </section>

      <div class="grid gap-6 md:grid-cols-5">
        <div class="md:col-span-2 rounded-xl border border-base-300 p-5">
          <h2 class="mb-3 font-medium">New learner</h2>
          <.form for={@form} id="profile-form" phx-change="validate" phx-submit="save">
            <.input field={@form[:name]} label="Name" placeholder="e.g. Sam Rivera" />
            <.input
              field={@form[:bio]}
              type="textarea"
              label="About (optional)"
              placeholder="Your experience in a few sentences. The coach can read skills from it."
              rows="4"
            />
            <.button variant="primary" phx-disable-with="Creating…" class="btn btn-primary w-full">
              Create learner
            </.button>
          </.form>
        </div>

        <div class="md:col-span-3 space-y-3">
          <h2 class="font-medium">Learners</h2>
          <ul id="profiles" phx-update="stream" class="space-y-2">
            <li
              id="profiles-empty"
              class="hidden only:block rounded-xl border border-dashed border-base-300 p-6 text-center text-sm text-base-content/60"
            >
              No learners yet. Create one to start.
            </li>
            <li :for={{id, profile} <- @streams.profiles} id={id}>
              <.link
                navigate={~p"/profiles/#{profile}"}
                class="flex items-center justify-between rounded-xl border border-base-300 px-4 py-3 transition hover:border-primary hover:shadow-sm"
              >
                <span>
                  <span class="font-medium">{profile.name}</span>
                  <span class="block text-sm text-base-content/60">{goal_summary(profile)}</span>
                </span>
                <.icon name="hero-chevron-right" class="size-5 text-base-content/40" />
              </.link>
            </li>
          </ul>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("validate", %{"profile" => params}, socket) do
    changeset = Profiles.change_profile(%Profile{}, params)
    {:noreply, assign(socket, :form, to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"profile" => params}, socket) do
    case Profiles.create_profile(params) do
      {:ok, profile} ->
        {:noreply,
         socket
         |> put_flash(:info, "Learner created. Add your skills and a goal.")
         |> push_navigate(to: ~p"/profiles/#{profile}")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end
end
