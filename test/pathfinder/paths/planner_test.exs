defmodule Pathfinder.Paths.PlannerTest do
  use ExUnit.Case, async: true

  alias Pathfinder.Gaps.Item
  alias Pathfinder.Paths.Planner

  defp item(id, name, current, target),
    do: %Item{
      skill_id: id,
      name: name,
      current_level: current,
      target_level: target,
      source: :goal
    }

  test "plan/1 makes one step per gap item, in order" do
    [first, second] = Planner.plan([item(7, "JavaScript", 0, 2), item(26, "TypeScript", 2, 3)])

    assert %{skill_id: 7, title: "Learn JavaScript to Beginner", est_hours: 12, source: :rules} =
             first

    assert %{skill_id: 26, title: "Level up TypeScript to Intermediate", est_hours: 16} = second
    assert second.done_criteria =~ "TypeScript"
  end

  test "estimate_hours/2 adds up the hours for each level" do
    assert Planner.estimate_hours(0, 3) == 4 + 8 + 16
    assert Planner.estimate_hours(3, 3) == 0
  end

  describe "diff/2" do
    test "reports added and removed skills without moving the others" do
      assert Planner.diff([1, 2, 3], [1, 4, 3]) == %{
               added: [4],
               removed: [2],
               moved: [],
               kept: [1, 3]
             }
    end

    test "reports reordered skills as moved" do
      assert %{moved: [3, 1], kept: [2]} = Planner.diff([1, 2, 3], [3, 2, 1])
    end

    test "handles empty paths" do
      assert Planner.diff([], [5]) == %{added: [5], removed: [], moved: [], kept: []}
      assert Planner.diff([5], []) == %{added: [], removed: [5], moved: [], kept: []}
    end
  end
end
