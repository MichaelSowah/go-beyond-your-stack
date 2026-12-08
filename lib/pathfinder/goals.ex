defmodule Pathfinder.Goals do
  @moduledoc """
  Turns a goal into the skills it requires, using the skill graph only (no LLM).

  This is also the fallback when the LLM coach is unavailable. Every result is
  expanded with the goal skills' ancestors in the graph as prerequisites, so
  "Angular" also requires "TypeScript" and "JavaScript".
  """
  alias Pathfinder.Goals.Roles
  alias Pathfinder.Skills.Graph

  @stack_target_level 3
  @project_target_level 3
  @prerequisite_level 2

  @type requirement :: %{
          skill_id: integer(),
          target_level: 1..5,
          source: :goal | :prerequisite
        }

  @doc "Skills required for a goal, in priority order, prerequisites included."
  @spec required_skills(:role | :stack | :project, String.t(), Graph.t()) ::
          {:ok, [requirement()]} | {:error, term()}
  def required_skills(goal_type, target, graph) do
    with {:ok, goal_skills} <- goal_skills(goal_type, target, graph) do
      {:ok, with_prerequisites(goal_skills, graph)}
    end
  end

  defp goal_skills(:role, key, graph) do
    with {:ok, role} <- Roles.fetch(key) do
      Enum.reduce_while(role.skills, {:ok, []}, fn {name, level}, {:ok, acc} ->
        case Graph.find_by_name(graph, name) do
          {:ok, skill} -> {:cont, {:ok, [goal(skill.id, level) | acc]}}
          :error -> {:halt, {:error, {:unknown_skill, name}}}
        end
      end)
      |> reverse_ok()
    end
  end

  defp goal_skills(:stack, name, graph) do
    case Graph.find_by_name(graph, name) do
      {:ok, skill} -> {:ok, [goal(skill.id, @stack_target_level)]}
      :error -> {:error, {:unknown_skill, name}}
    end
  end

  defp goal_skills(:project, text, graph) do
    {:ok, graph |> mentioned_skills(text) |> Enum.map(&goal(&1, @project_target_level))}
  end

  defp goal_skills(goal_type, _target, _graph), do: {:error, {:unknown_goal_type, goal_type}}

  defp goal(skill_id, level), do: %{skill_id: skill_id, target_level: level, source: :goal}

  defp reverse_ok({:ok, list}), do: {:ok, Enum.reverse(list)}
  defp reverse_ok(error), do: error

  @doc """
  Ids of graph skills named in free text, in order of first mention.

  Matches whole words, ignoring case. Names ending in ".js" also match without
  the suffix ("React" finds "React.js"), and "Postgres" finds "PostgreSQL".
  """
  @spec mentioned_skills(Graph.t(), String.t()) :: [integer()]
  def mentioned_skills(%Graph{skills: skills}, text) do
    skills
    |> Map.values()
    |> Enum.flat_map(fn skill ->
      case first_mention(text, aliases(skill.name)) do
        nil -> []
        index -> [{index, -String.length(skill.name), skill.id}]
      end
    end)
    |> Enum.sort()
    |> Enum.map(fn {_index, _longest_first, id} -> id end)
  end

  defp aliases(name) do
    extra =
      cond do
        String.ends_with?(name, ".js") and String.length(name) > 5 ->
          [String.replace_suffix(name, ".js", "")]

        name == "PostgreSQL" ->
          ["Postgres"]

        true ->
          []
      end

    [name | extra]
  end

  defp first_mention(text, aliases) do
    aliases
    |> Enum.flat_map(fn term ->
      regex = Regex.compile!("(?<![\\w.#+])" <> Regex.escape(term) <> "(?![\\w#+])", "iu")

      case Regex.run(regex, text, return: :index) do
        [{index, _length}] -> [index]
        nil -> []
      end
    end)
    |> Enum.min(fn -> nil end)
  end

  @doc "Adds the graph ancestors of each goal skill as prerequisites, just before it."
  @spec with_prerequisites([requirement()], Graph.t()) :: [requirement()]
  def with_prerequisites(goal_skills, graph) do
    goal_ids = MapSet.new(goal_skills, & &1.skill_id)

    {requirements, _seen} =
      Enum.reduce(goal_skills, {[], MapSet.new()}, fn requirement, {acc, seen} ->
        prerequisites =
          graph
          |> Graph.ancestors(requirement.skill_id)
          |> Enum.reject(&(MapSet.member?(goal_ids, &1) or MapSet.member?(seen, &1)))
          |> Enum.map(&%{skill_id: &1, target_level: @prerequisite_level, source: :prerequisite})

        if MapSet.member?(seen, requirement.skill_id) do
          {acc, seen}
        else
          new_ids = Enum.map(prerequisites, & &1.skill_id)

          {[requirement | Enum.reverse(prerequisites)] ++ acc,
           seen |> MapSet.union(MapSet.new(new_ids)) |> MapSet.put(requirement.skill_id)}
        end
      end)

    Enum.reverse(requirements)
  end
end
