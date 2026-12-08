defmodule Pathfinder.SkillsFixtures do
  @moduledoc "Test helpers for the skill graph."

  alias Pathfinder.Skills

  @doc "Imports the real challenge graph into the test sandbox and returns it."
  def import_graph_fixture do
    {:ok, _count} = Skills.import_graph()
    Skills.graph()
  end

  @doc "Looks up a graph skill id by name."
  def skill_id(name), do: Skills.get_skill_by_name(name).id

  @doc "The real challenge graph as a pure `Graph`, without touching the database."
  def challenge_graph do
    Skills.default_graph_path()
    |> File.read!()
    |> JSON.decode!()
    |> Enum.map(fn %{"id" => id, "name" => name, "parent_id" => parent_id} ->
      %Pathfinder.Skills.Skill{id: id, name: name, parent_id: parent_id}
    end)
    |> Pathfinder.Skills.Graph.new()
  end
end
