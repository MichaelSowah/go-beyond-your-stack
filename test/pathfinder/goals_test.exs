defmodule Pathfinder.GoalsTest do
  use ExUnit.Case, async: true

  import Pathfinder.SkillsFixtures, only: [challenge_graph: 0]

  alias Pathfinder.Goals
  alias Pathfinder.Goals.Roles
  alias Pathfinder.Skills.Graph

  setup_all do
    %{graph: challenge_graph()}
  end

  defp names(requirements, graph), do: Enum.map(requirements, &Graph.name(graph, &1.skill_id))

  test "every role template only uses skills from the challenge graph", %{graph: graph} do
    for role <- Roles.all(), {name, level} <- role.skills do
      assert {:ok, _} = Graph.find_by_name(graph, name), "#{role.key}: unknown skill #{name}"
      assert level in 1..5
    end
  end

  test "a role goal lists its skills with their prerequisites just before them", %{graph: graph} do
    {:ok, requirements} = Goals.required_skills(:role, "backend_node", graph)

    assert names(requirements, graph) |> Enum.take(5) ==
             ["JavaScript", "TypeScript", "Node.js", "Express.js", "API"]

    assert %{source: :prerequisite, target_level: 2} =
             Enum.find(requirements, &(Graph.name(graph, &1.skill_id) == "API"))

    assert %{source: :goal, target_level: 4} =
             Enum.find(requirements, &(Graph.name(graph, &1.skill_id) == "Node.js"))
  end

  test "an unknown role is an error", %{graph: graph} do
    assert Goals.required_skills(:role, "astronaut", graph) ==
             {:error, {:unknown_role, "astronaut"}}
  end

  test "a stack goal requires the skill and its ancestors", %{graph: graph} do
    {:ok, requirements} = Goals.required_skills(:stack, "angular", graph)
    assert names(requirements, graph) == ["JavaScript", "TypeScript", "Angular"]
  end

  test "a stack goal for a skill the graph lacks is an error", %{graph: graph} do
    assert Goals.required_skills(:stack, "Elixir", graph) == {:error, {:unknown_skill, "Elixir"}}
  end

  test "a project goal finds skills mentioned in the text, in order", %{graph: graph} do
    text = "A React dashboard backed by Postgres, deployed with Docker on AWS Lambda."
    {:ok, requirements} = Goals.required_skills(:project, text, graph)

    goal_names =
      requirements |> Enum.filter(&(&1.source == :goal)) |> names(graph)

    assert goal_names == ["React.js", "PostgreSQL", "Docker", "AWS Lambda", "AWS"]
  end

  test "mentions match whole words only", %{graph: graph} do
    ids = Goals.mentioned_skills(graph, "I use JavaScript and GitHub daily")
    assert Enum.map(ids, &Graph.name(graph, &1)) == ["JavaScript"]
  end
end
