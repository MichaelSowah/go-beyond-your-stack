defmodule Pathfinder.Skills.Graph do
  @moduledoc """
  An in-memory, read-only view of the skill graph.

  The graph is a forest: every skill has at most one parent (`parent_id`). All
  functions here are pure, so gap analysis and path planning can be tested without
  a database.
  """
  alias Pathfinder.Skills.Skill

  defstruct skills: %{}

  @type id :: integer()
  @type t :: %__MODULE__{skills: %{id() => Skill.t()}}

  @doc "Builds a graph from a list of skills."
  @spec new([Skill.t()]) :: t()
  def new(skills), do: %__MODULE__{skills: Map.new(skills, &{&1.id, &1})}

  @spec fetch(t(), id()) :: {:ok, Skill.t()} | :error
  def fetch(%__MODULE__{skills: skills}, id), do: Map.fetch(skills, id)

  @spec name(t(), id()) :: String.t() | nil
  def name(%__MODULE__{skills: skills}, id) do
    case skills do
      %{^id => %Skill{name: name}} -> name
      _ -> nil
    end
  end

  @doc "Finds a skill by name, ignoring case and surrounding whitespace."
  @spec find_by_name(t(), String.t()) :: {:ok, Skill.t()} | :error
  def find_by_name(%__MODULE__{skills: skills}, name) do
    wanted = normalize(name)

    case Enum.find(Map.values(skills), &(normalize(&1.name) == wanted)) do
      nil -> :error
      skill -> {:ok, skill}
    end
  end

  @doc """
  Ancestor ids of a skill, root first and excluding the skill itself.

  Unknown parents and cycles stop the walk instead of raising, so a bad custom
  skill can never hang the planner.
  """
  @spec ancestors(t(), id()) :: [id()]
  def ancestors(%__MODULE__{} = graph, id) do
    collect_ancestors(graph, parent_id(graph, id), [], MapSet.new([id]))
  end

  defp collect_ancestors(_graph, nil, acc, _seen), do: acc

  defp collect_ancestors(graph, id, acc, seen) do
    if MapSet.member?(seen, id) or not Map.has_key?(graph.skills, id) do
      acc
    else
      collect_ancestors(graph, parent_id(graph, id), [id | acc], MapSet.put(seen, id))
    end
  end

  defp parent_id(%__MODULE__{skills: skills}, id) do
    case skills do
      %{^id => %Skill{parent_id: parent_id}} -> parent_id
      _ -> nil
    end
  end

  @doc """
  Orders `ids` so that any ancestor that is also in `ids` comes before its
  descendants. Otherwise the input order (the priority) is kept, and prerequisites
  are pulled in just before the first skill that needs them.
  """
  @spec order_prerequisites_first(t(), [id()]) :: [id()]
  def order_prerequisites_first(%__MODULE__{} = graph, ids) do
    wanted = MapSet.new(ids)

    {ordered, _seen} =
      Enum.reduce(ids, {[], MapSet.new()}, fn id, acc ->
        graph
        |> ancestors(id)
        |> Enum.filter(&MapSet.member?(wanted, &1))
        |> Enum.concat([id])
        |> Enum.reduce(acc, fn chain_id, {ordered, seen} ->
          if MapSet.member?(seen, chain_id),
            do: {ordered, seen},
            else: {[chain_id | ordered], MapSet.put(seen, chain_id)}
        end)
      end)

    Enum.reverse(ordered)
  end

  defp normalize(name), do: name |> String.trim() |> String.downcase()
end
