defmodule Pathfinder.Learning do
  @moduledoc """
  The use cases the UI calls. Each one changes the profile, its goal or its gap,
  then rebuilds the learning path so the three always agree, and returns what
  changed in the path.
  """
  alias Pathfinder.{Coach, Gaps, Paths, Profiles, Skills}
  alias Pathfinder.Coach.Result
  alias Pathfinder.Goals.Roles
  alias Pathfinder.Paths.Step
  alias Pathfinder.Profiles.Profile

  @type result ::
          {:ok, %{profile: Profile.t(), changes: Paths.named_changes()}} | {:error, term()}

  @doc "Sets the goal, recomputes the gap from it and rebuilds the path."
  @spec set_goal(Profile.t(), map()) :: result()
  def set_goal(%Profile{} = profile, attrs) do
    with {:ok, profile} <- Profiles.set_goal(profile, attrs),
         {:ok, _gap} <- Gaps.analyze(profile) do
      replan(profile)
    end
  end

  @doc "Recomputes the goal's requirements (keeping the user's edits) and rebuilds the path."
  @spec refresh_goal(Profile.t()) :: result()
  def refresh_goal(%Profile{} = profile) do
    with {:ok, _gap} <- Gaps.analyze(profile), do: replan(profile)
  end

  @doc """
  Adds or updates a skill on the profile by name. Names the graph does not know
  become custom skills.
  """
  @spec put_skill(Profile.t(), %{optional(String.t()) => term()}) :: result()
  def put_skill(%Profile{} = profile, %{"name" => name} = params) do
    with {:ok, skill} <- find_or_create(name),
         {:ok, _profile_skill} <-
           Profiles.put_skill(profile, %{
             skill_id: skill.id,
             level: params["level"],
             years: blank_to(params["years"], 0)
           }) do
      replan(profile)
    end
  end

  @spec remove_skill(Profile.t(), integer()) :: result()
  def remove_skill(%Profile{} = profile, skill_id) do
    :ok = Profiles.remove_skill(profile, skill_id)
    replan(profile)
  end

  @doc "Adds a skill to the goal by name, at a target level."
  @spec add_to_goal(Profile.t(), String.t(), integer() | String.t()) :: result()
  def add_to_goal(%Profile{} = profile, name, target_level) do
    with {:ok, skill} <- find_or_create(name),
         {:ok, _requirement} <- Gaps.add_requirement(profile, skill.id, target_level) do
      replan(profile)
    end
  end

  @spec remove_from_goal(Profile.t(), integer()) :: result()
  def remove_from_goal(%Profile{} = profile, skill_id) do
    with {:ok, _requirement} <- Gaps.exclude_requirement(profile, skill_id), do: replan(profile)
  end

  @spec restore_to_goal(Profile.t(), integer()) :: result()
  def restore_to_goal(%Profile{} = profile, skill_id) do
    with {:ok, _requirement} <- Gaps.restore_requirement(profile, skill_id), do: replan(profile)
  end

  defp replan(profile) do
    with {:ok, %{changes: changes}} <- Paths.rebuild_path(profile) do
      {:ok, %{profile: profile, changes: changes}}
    end
  end

  defp find_or_create(name) when is_binary(name) do
    case String.trim(name) do
      "" -> {:error, :blank_skill_name}
      trimmed -> Skills.find_or_create_skill(trimmed)
    end
  end

  defp find_or_create(_name), do: {:error, :blank_skill_name}

  defp blank_to(value, default) when value in [nil, ""], do: default
  defp blank_to(value, _default), do: value

  ## Coach features. Each returns the coach's `Result` so the UI can say whether
  ## the LLM or the rule-based fallback produced it.

  @doc """
  Lets the coach read the bio and adds the skills it finds. Skills already in the
  profile are left as the learner entered them.
  """
  @spec import_skills_from_bio(Profile.t()) ::
          {:ok, %{result: Result.t(), added: [String.t()], changes: Paths.named_changes()}}
          | {:error, term()}
  def import_skills_from_bio(%Profile{bio: bio}) when bio in [nil, ""], do: {:error, :no_bio}

  def import_skills_from_bio(%Profile{} = profile) do
    result = Coach.import_skills(profile.bio, Skills.graph())
    existing = Profiles.skill_levels(profile.id)
    new_skills = Enum.reject(result.value.skills, &Map.has_key?(existing, &1.skill_id))

    with :ok <- put_all(profile, new_skills),
         {:ok, %{changes: changes}} <- replan(profile) do
      {:ok, %{result: result, added: Enum.map(new_skills, & &1.name), changes: changes}}
    end
  end

  defp put_all(profile, skills) do
    Enum.reduce_while(skills, :ok, fn skill, :ok ->
      case Profiles.put_skill(profile, Map.take(skill, [:skill_id, :level, :years])) do
        {:ok, _} -> {:cont, :ok}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end

  @doc "Asks the coach which skills the goal needs beyond the graph-based ones, and adds them."
  @spec suggest_goal_skills(Profile.t()) ::
          {:ok, %{result: Result.t(), changes: Paths.named_changes()}} | {:error, term()}
  def suggest_goal_skills(%Profile{goal_type: nil}), do: {:error, :no_goal}

  def suggest_goal_skills(%Profile{} = profile) do
    graph = Skills.graph()
    required_ids = profile |> Gaps.list_requirements() |> Enum.map(& &1.skill_id)

    result =
      Coach.suggest_goal_skills(goal_text(profile), known_skills(profile), required_ids, graph)

    with :ok <- add_suggestions(profile, result.value),
         {:ok, %{changes: changes}} <- replan(profile) do
      {:ok, %{result: result, changes: changes}}
    end
  end

  defp add_suggestions(profile, suggestions) do
    Enum.reduce_while(suggestions, :ok, fn suggestion, :ok ->
      case Gaps.add_requirement(profile, suggestion.skill_id, suggestion.target_level, :agent) do
        {:ok, _} -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  @doc "Lets the coach rewrite a pending step for this learner."
  @spec personalise_step(Profile.t(), Step.t()) ::
          {:ok, %{result: Result.t(), step: Step.t()}} | {:error, term()}
  def personalise_step(%Profile{} = profile, %Step{} = step) do
    result = Coach.write_step(step, goal_text(profile), known_skills(profile))

    case result do
      %Result{source: :agent, value: content} ->
        with {:ok, step} <- Paths.update_step_content(step, content),
             do: {:ok, %{result: result, step: step}}

      %Result{source: :fallback} ->
        {:ok, %{result: result, step: step}}
    end
  end

  @doc """
  Has the coach check an answer to the step's question. A passing answer
  completes the step; otherwise the learner gets feedback.
  """
  @spec check_answer(Step.t(), String.t()) ::
          {:ok, %{result: Result.t(), completed: Step.t() | nil, next: Step.t() | nil}}
          | {:error, term()}
  def check_answer(%Step{} = step, answer) do
    case String.trim(answer || "") do
      "" ->
        {:error, :blank_answer}

      answer ->
        result = Coach.grade_answer(step, answer)

        if result.value.passed == true do
          with {:ok, %{step: done, next: next}} <- Paths.complete_step(step),
               do: {:ok, %{result: result, completed: done, next: next}}
        else
          {:ok, %{result: result, completed: nil, next: nil}}
        end
    end
  end

  @doc "A plain-language description of the goal, for prompts."
  @spec goal_text(Profile.t()) :: String.t()
  def goal_text(%Profile{goal_type: :role, goal_target: key}) do
    case Roles.fetch(key) do
      {:ok, role} -> "Become a #{role.title}"
      {:error, _} -> "Become a #{key}"
    end
  end

  def goal_text(%Profile{goal_type: :stack, goal_target: name}), do: "Learn #{name}"

  def goal_text(%Profile{goal_type: :project, goal_target: text}),
    do: "Build this project: #{text}"

  def goal_text(%Profile{}), do: "No goal set"

  defp known_skills(%Profile{} = profile) do
    graph = Skills.graph()

    profile.id
    |> Profiles.skill_levels()
    |> Enum.map(fn {skill_id, level} ->
      {Pathfinder.Skills.Graph.name(graph, skill_id), level}
    end)
    |> Enum.sort_by(fn {_name, level} -> -level end)
  end
end
