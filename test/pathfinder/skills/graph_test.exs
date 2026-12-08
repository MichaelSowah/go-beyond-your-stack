defmodule Pathfinder.Skills.GraphTest do
  use ExUnit.Case, async: true

  alias Pathfinder.Skills.{Graph, Skill}

  # JavaScript (7) -> TypeScript (26) -> Angular (181); Docker (13) is a root.
  @skills [
    %Skill{id: 7, name: "JavaScript", parent_id: nil},
    %Skill{id: 26, name: "TypeScript", parent_id: 7},
    %Skill{id: 181, name: "Angular", parent_id: 26},
    %Skill{id: 13, name: "Docker", parent_id: nil}
  ]

  setup do
    %{graph: Graph.new(@skills)}
  end

  test "ancestors are listed root first", %{graph: graph} do
    assert Graph.ancestors(graph, 181) == [7, 26]
    assert Graph.ancestors(graph, 7) == []
  end

  test "ancestors stop at unknown parents and cycles" do
    graph =
      Graph.new([
        %Skill{id: 1, name: "A", parent_id: 2},
        %Skill{id: 2, name: "B", parent_id: 1},
        %Skill{id: 3, name: "C", parent_id: 99}
      ])

    assert Graph.ancestors(graph, 1) == [2]
    assert Graph.ancestors(graph, 3) == []
  end

  test "find_by_name ignores case and whitespace", %{graph: graph} do
    assert {:ok, %Skill{id: 26}} = Graph.find_by_name(graph, "  typescript ")
    assert Graph.find_by_name(graph, "Elixir") == :error
  end

  test "prerequisites come just before the first skill that needs them", %{graph: graph} do
    assert Graph.order_prerequisites_first(graph, [13, 181, 7]) == [13, 7, 181]
  end

  test "only ancestors that are in the list are pulled forward", %{graph: graph} do
    assert Graph.order_prerequisites_first(graph, [181, 26]) == [26, 181]
  end
end
