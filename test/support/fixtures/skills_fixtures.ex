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
end
