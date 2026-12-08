defmodule Pathfinder.SkillsTest do
  use Pathfinder.DataCase

  alias Pathfinder.Skills
  alias Pathfinder.Skills.{Graph, Skill}

  describe "import_graph/1" do
    test "imports every skill from the challenge graph" do
      entries = Skills.default_graph_path() |> File.read!() |> JSON.decode!()

      assert {:ok, count} = Skills.import_graph()
      assert count == length(entries)

      graph = Skills.graph()
      assert {:ok, %Skill{name: "Angular", parent_id: 26}} = Graph.fetch(graph, 181)
      assert Graph.ancestors(graph, 181) == [7, 26]
    end

    test "is idempotent" do
      assert {:ok, _} = Skills.import_graph()
      assert {:ok, 0} = Skills.import_graph()
    end

    @tag :tmp_dir
    test "rejects entries with unknown parents", %{tmp_dir: dir} do
      path = Path.join(dir, "bad.json")
      File.write!(path, ~s([{"id": 1, "name": "Orphan", "parent_id": 42}]))

      assert Skills.import_graph(path) == {:error, {:unknown_parent, 1, 42}}
    end

    @tag :tmp_dir
    test "rejects malformed entries", %{tmp_dir: dir} do
      path = Path.join(dir, "bad.json")
      File.write!(path, ~s([{"id": "1", "name": "Bad id", "parent_id": null}]))

      assert {:error, {:invalid_entry, _}} = Skills.import_graph(path)
    end
  end

  describe "custom skills" do
    setup do
      {:ok, _} = Skills.import_graph()
      :ok
    end

    test "find_or_create_skill returns graph skills regardless of case" do
      assert {:ok, %Skill{id: 26, custom: false}} = Skills.find_or_create_skill("typescript")
    end

    test "find_or_create_skill creates a custom skill once" do
      assert {:ok, %Skill{custom: true} = elixir} = Skills.find_or_create_skill("Elixir")
      assert {:ok, ^elixir} = Skills.find_or_create_skill("elixir")
      assert elixir.id > 1628
    end

    test "custom skill names are unique ignoring case" do
      assert {:ok, _} = Skills.create_custom_skill(%{name: "Phoenix"})
      assert {:error, changeset} = Skills.create_custom_skill(%{name: "phoenix"})
      assert "has already been taken" in errors_on(changeset).name
    end

    test "custom skills need a name" do
      assert {:error, changeset} = Skills.create_custom_skill(%{name: "  "})
      assert "can't be blank" in errors_on(changeset).name
    end
  end
end
