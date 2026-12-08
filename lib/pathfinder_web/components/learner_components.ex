defmodule PathfinderWeb.LearnerComponents do
  @moduledoc "Components shared by the profile, gap and path screens."
  use PathfinderWeb, :html

  alias Pathfinder.Goals.Roles
  alias Pathfinder.Profiles.Profile
  alias Pathfinder.Skills.Level

  @doc "Learner header with tabs for profile, gap and path."
  attr :profile, Profile, required: true
  attr :active, :atom, values: [:profile, :gap, :path], required: true

  def learner_nav(assigns) do
    ~H"""
    <div class="space-y-4">
      <.link navigate={~p"/"} class="text-sm text-base-content/60 hover:text-base-content">
        <.icon name="hero-arrow-left-micro" class="size-4" /> All learners
      </.link>
      <div class="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 class="text-2xl font-semibold tracking-tight" id="learner-name">{@profile.name}</h1>
          <p class="text-sm text-base-content/70" id="learner-goal">
            <.icon name="hero-flag-micro" class="size-4" /> {goal_summary(@profile)}
          </p>
        </div>
        <nav class="flex rounded-lg bg-base-200 p-1 text-sm" id="learner-tabs">
          <.tab navigate={~p"/profiles/#{@profile}"} active={@active == :profile} id="tab-profile">
            <.icon name="hero-user-micro" class="size-4" /> Profile
          </.tab>
          <.tab navigate={~p"/profiles/#{@profile}/gap"} active={@active == :gap} id="tab-gap">
            <.icon name="hero-puzzle-piece-micro" class="size-4" /> Gap
          </.tab>
          <.tab navigate={~p"/profiles/#{@profile}/path"} active={@active == :path} id="tab-path">
            <.icon name="hero-map-micro" class="size-4" /> Path
          </.tab>
        </nav>
      </div>
    </div>
    """
  end

  attr :navigate, :string, required: true
  attr :active, :boolean, default: false
  attr :id, :string, required: true
  slot :inner_block, required: true

  defp tab(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      id={@id}
      class={[
        "flex items-center gap-1.5 rounded-md px-3 py-1.5 transition",
        if(@active,
          do: "bg-base-100 font-medium shadow-sm",
          else: "text-base-content/70 hover:text-base-content"
        )
      ]}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  @doc "One-line description of a profile's goal."
  @spec goal_summary(Profile.t()) :: String.t()
  def goal_summary(%Profile{goal_type: nil}), do: "No goal yet"

  def goal_summary(%Profile{goal_type: :role, goal_target: key}) do
    case Roles.fetch(key) do
      {:ok, role} -> "Role: #{role.title}"
      {:error, _} -> "Role: #{key}"
    end
  end

  def goal_summary(%Profile{goal_type: :stack, goal_target: name}), do: "New stack: #{name}"

  def goal_summary(%Profile{goal_type: :project, goal_target: text}),
    do: "Project: #{truncate(text, 90)}"

  defp truncate(text, max) do
    if String.length(text) > max, do: String.slice(text, 0, max - 1) <> "…", else: text
  end

  @doc "A level shown as five dots plus its label."
  attr :level, :integer, required: true
  attr :id, :string, default: nil

  def level(assigns) do
    ~H"""
    <span
      class="inline-flex items-center gap-1.5 whitespace-nowrap"
      id={@id}
      title={Level.label(@level)}
    >
      <span class="flex gap-0.5">
        <span
          :for={n <- 1..5}
          class={["size-1.5 rounded-full", if(n <= @level, do: "bg-primary", else: "bg-base-300")]}
        />
      </span>
      <span class="text-xs text-base-content/70">{Level.label(@level)}</span>
    </span>
    """
  end

  @doc "Where a goal requirement came from."
  attr :source, :atom, required: true

  def source_badge(assigns) do
    ~H"""
    <span class={[
      "rounded-full px-2 py-0.5 text-xs font-medium",
      case @source do
        :goal -> "bg-primary/10 text-primary"
        :prerequisite -> "bg-base-200 text-base-content/70"
        :manual -> "bg-secondary/10 text-secondary"
        :agent -> "bg-accent/15 text-accent"
      end
    ]}>
      {source_label(@source)}
    </span>
    """
  end

  defp source_label(:goal), do: "goal"
  defp source_label(:prerequisite), do: "prerequisite"
  defp source_label(:manual), do: "added by you"
  defp source_label(:agent), do: "suggested by coach"

  @doc "What the last rebuild changed in the path."
  attr :changes, :map, default: nil
  attr :profile, Profile, default: nil

  def path_changes(assigns) do
    ~H"""
    <div
      :if={@changes}
      id="path-changes"
      class="rounded-xl border border-primary/30 bg-primary/5 p-4 text-sm"
    >
      <div class="flex items-center justify-between gap-4">
        <p class="font-medium">
          <.icon name="hero-arrow-path-micro" class="size-4" />
          {if unchanged?(@changes), do: "Your path did not change", else: "Your path changed"}
        </p>
        <.link
          :if={@profile}
          navigate={~p"/profiles/#{@profile}/path"}
          class="text-primary hover:underline"
        >
          See path →
        </.link>
      </div>
      <ul :if={not unchanged?(@changes)} class="mt-2 flex flex-wrap gap-2">
        <li :for={name <- @changes.added} class="rounded-md bg-success/15 px-2 py-0.5 text-success">
          + {name}
        </li>
        <li
          :for={name <- @changes.removed}
          class="rounded-md bg-error/10 px-2 py-0.5 text-error line-through"
        >
          {name}
        </li>
        <li :for={name <- @changes.moved} class="rounded-md bg-warning/15 px-2 py-0.5">
          ↕ {name}
        </li>
      </ul>
    </div>
    """
  end

  defp unchanged?(changes),
    do: changes.added == [] and changes.removed == [] and changes.moved == []

  @doc "A `<datalist>` of skill names for autocomplete."
  attr :id, :string, required: true
  attr :names, :list, required: true

  def skill_datalist(assigns) do
    ~H"""
    <datalist id={@id}>
      <option :for={name <- @names} value={name} />
    </datalist>
    """
  end

  @doc """
  Says who produced a coach result. When the rule-based fallback was used, it
  says so and why.
  """
  attr :result, Pathfinder.Coach.Result, default: nil
  attr :id, :string, default: "coach-notice"
  slot :inner_block, required: true

  def coach_notice(assigns) do
    ~H"""
    <div
      :if={@result}
      id={@id}
      class={[
        "rounded-xl border p-4 text-sm",
        if(@result.source == :agent,
          do: "border-accent/40 bg-accent/5",
          else: "border-warning/50 bg-warning/10"
        )
      ]}
    >
      <p class="font-medium" id={"#{@id}-source"}>
        <%= if @result.source == :agent do %>
          <.icon name="hero-sparkles-micro" class="size-4 text-accent" /> From the coach
        <% else %>
          <.icon name="hero-exclamation-triangle-micro" class="size-4 text-warning" />
          Coach unavailable ({Pathfinder.Coach.describe_error(@result.error)}), so this uses the built-in rules
        <% end %>
      </p>
      <div class="mt-1 text-base-content/80">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  @doc "A small spinner for buttons waiting on the coach."
  def coach_spinner(assigns) do
    ~H"""
    <.icon name="hero-arrow-path-micro" class="size-4 motion-safe:animate-spin" />
    """
  end

  @doc "Readable message for an error returned by `Pathfinder.Learning`."
  @spec error_message(term()) :: String.t()
  def error_message(:blank_skill_name), do: "Enter a skill name."
  def error_message(:no_goal), do: "Set a goal first."
  def error_message(:no_bio), do: "Write a few sentences about yourself first."
  def error_message(:blank_answer), do: "Write an answer first."
  def error_message(:not_found), do: "That skill is not part of the goal."
  def error_message({:unknown_role, _}), do: "Pick one of the listed roles."
  def error_message({:unknown_skill, name}), do: "Unknown skill: #{name}."

  def error_message(%Ecto.Changeset{} = changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(&PathfinderWeb.CoreComponents.translate_error/1)
    |> Enum.map_join("; ", fn {field, messages} -> "#{field} #{Enum.join(messages, ", ")}" end)
  end

  def error_message(_other), do: "Something went wrong. Please try again."
end
