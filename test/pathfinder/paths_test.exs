defmodule Pathfinder.PathsTest do
  use Pathfinder.DataCase

  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.{Gaps, Paths, Profiles}

  setup do
    import_graph_fixture()
    profile = profile_with_goal_fixture(:stack, "Angular")
    {:ok, _gap} = Gaps.analyze(profile)
    %{profile: profile}
  end

  defp step_names(steps), do: Enum.map(steps, & &1.skill.name)

  test "rebuild_path/1 builds a path from the gap, prerequisites first", %{profile: profile} do
    assert {:ok, %{steps: steps, changes: changes}} = Paths.rebuild_path(profile)

    assert step_names(steps) == ["JavaScript", "TypeScript", "Angular"]
    assert Enum.map(steps, & &1.position) == [1, 2, 3]
    assert changes.added == ["JavaScript", "TypeScript", "Angular"]
  end

  test "complete_step/1 raises the skill level and returns the next step", %{profile: profile} do
    {:ok, %{steps: [first | _]}} = Paths.rebuild_path(profile)

    assert {:ok, %{step: done, next: next}} = Paths.complete_step(first)
    assert done.status == :done and done.completed_at
    assert next.skill.name == "TypeScript"
    assert Profiles.skill_levels(profile.id) == %{first.skill_id => first.target_level}

    assert Paths.complete_step(done) == {:error, :already_done}
  end

  test "the last step has no next step", %{profile: profile} do
    {:ok, %{steps: steps}} = Paths.rebuild_path(profile)

    results = Enum.map(steps, &Paths.complete_step/1)
    assert {:ok, %{next: nil}} = List.last(results)

    assert %{done: 3, total: 3, percent: 100, hours_left: 0} =
             Paths.progress(Paths.list_steps(profile))
  end

  test "a rebuild keeps finished steps and reports what changed", %{profile: profile} do
    {:ok, %{steps: [js | _]}} = Paths.rebuild_path(profile)
    {:ok, _} = Paths.complete_step(js)

    {:ok, _} = Gaps.exclude_requirement(profile, skill_id("TypeScript"))
    {:ok, _} = Gaps.add_requirement(profile, skill_id("Docker"), 2)

    assert {:ok, %{steps: steps, changes: changes}} = Paths.rebuild_path(profile)

    assert step_names(steps) == ["JavaScript", "Angular", "Docker"]
    assert [%{status: :done} | _] = steps
    assert changes == %{added: ["Docker"], removed: ["TypeScript"], moved: [], kept: ["Angular"]}
  end

  test "skills learned outside the path drop out on rebuild", %{profile: profile} do
    {:ok, _} = Paths.rebuild_path(profile)

    {:ok, _} =
      Profiles.put_skill(profile, %{skill_id: skill_id("TypeScript"), level: 4, years: 2})

    assert {:ok, %{steps: steps, changes: %{removed: ["TypeScript"]}}} =
             Paths.rebuild_path(profile)

    assert step_names(steps) == ["JavaScript", "Angular"]
  end

  test "a goal change replaces pending steps", %{profile: profile} do
    {:ok, _} = Paths.rebuild_path(profile)
    {:ok, profile} = Profiles.set_goal(profile, %{goal_type: :stack, goal_target: "Elixir"})
    {:ok, _} = Gaps.analyze(profile)

    assert {:ok, %{steps: steps, changes: changes}} = Paths.rebuild_path(profile)
    assert step_names(steps) == ["Elixir"]
    assert changes.removed == ["JavaScript", "TypeScript", "Angular"]
    assert changes.added == ["Elixir"]
  end
end
