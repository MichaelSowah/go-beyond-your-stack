defmodule Pathfinder.Learning do
  @moduledoc """
  The use cases the UI calls. Each one changes the profile, its goal or its gap,
  then rebuilds the learning path so the three always agree, and returns what
  changed in the path.
  """
  alias Pathfinder.{Gaps, Paths, Profiles, Skills}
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
end
