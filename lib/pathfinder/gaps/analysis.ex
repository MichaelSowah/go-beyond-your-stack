defmodule Pathfinder.Gaps.Analysis do
  @moduledoc "Pure gap computation: requirements minus current skills, ordered for learning."

  alias Pathfinder.Gaps.Item
  alias Pathfinder.Skills.Graph

  @doc """
  The requirements the learner does not meet yet, prerequisites first.

  `requirements` are maps or structs with `skill_id`, `target_level`, `source`,
  `position` and `excluded`; `levels` maps skill ids to the learner's levels.
  """
  @spec gap([map()], %{integer() => integer()}, Graph.t()) :: [Item.t()]
  def gap(requirements, levels, %Graph{} = graph) do
    missing =
      requirements
      |> Enum.reject(& &1.excluded)
      |> Enum.sort_by(& &1.position)
      |> Enum.filter(&(Map.get(levels, &1.skill_id, 0) < &1.target_level))

    by_skill = Map.new(missing, &{&1.skill_id, &1})

    graph
    |> Graph.order_prerequisites_first(Enum.map(missing, & &1.skill_id))
    |> Enum.map(fn skill_id ->
      requirement = Map.fetch!(by_skill, skill_id)

      %Item{
        skill_id: skill_id,
        name: Graph.name(graph, skill_id),
        current_level: Map.get(levels, skill_id, 0),
        target_level: requirement.target_level,
        source: requirement.source
      }
    end)
  end
end
