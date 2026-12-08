defmodule Pathfinder.GapsTest do
  use Pathfinder.DataCase

  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.{Gaps, Profiles, Skills}

  setup do
    import_graph_fixture()
    :ok
  end

  defp gap_names(profile), do: profile |> Gaps.gap() |> Enum.map(& &1.name)

  test "analyze/1 needs a goal" do
    assert Gaps.analyze(profile_fixture()) == {:error, :no_goal}
  end

  test "skills the learner already has at the target level are not in the gap" do
    profile = profile_with_goal_fixture(:stack, "Angular")

    {:ok, _} =
      Profiles.put_skill(profile, %{skill_id: skill_id("JavaScript"), level: 5, years: 5})

    {:ok, _} =
      Profiles.put_skill(profile, %{skill_id: skill_id("TypeScript"), level: 1, years: 0})

    assert {:ok, gap} = Gaps.analyze(profile)

    assert [
             %{name: "TypeScript", current_level: 1, target_level: 2, source: :prerequisite},
             %{name: "Angular", current_level: 0, target_level: 3, source: :goal}
           ] = gap
  end

  test "a stack goal outside the graph becomes a custom skill" do
    profile = profile_with_goal_fixture(:stack, "Elixir")

    assert {:ok, [%{name: "Elixir", target_level: 3}]} = Gaps.analyze(profile)
    assert %{custom: true} = Skills.get_skill_by_name("Elixir")
  end

  test "users can remove, restore and add skills" do
    profile = profile_with_goal_fixture(:stack, "Angular")
    {:ok, _} = Gaps.analyze(profile)

    {:ok, _} = Gaps.exclude_requirement(profile, skill_id("TypeScript"))
    {:ok, _} = Gaps.add_requirement(profile, skill_id("Docker"), 2)
    assert gap_names(profile) == ["JavaScript", "Angular", "Docker"]

    {:ok, _} = Gaps.restore_requirement(profile, skill_id("TypeScript"))
    assert gap_names(profile) == ["JavaScript", "TypeScript", "Angular", "Docker"]
  end

  test "changing the goal keeps manual additions and exclusions of skills still required" do
    profile = profile_with_goal_fixture(:stack, "Angular")
    {:ok, _} = Gaps.analyze(profile)
    {:ok, _} = Gaps.exclude_requirement(profile, skill_id("JavaScript"))
    {:ok, _} = Gaps.add_requirement(profile, skill_id("Docker"), 2)

    {:ok, profile} = Profiles.set_goal(profile, %{goal_type: :stack, goal_target: "Next.js"})
    {:ok, _} = Gaps.analyze(profile)

    # Next.js -> Node.js -> JavaScript. Angular and TypeScript are dropped,
    # JavaScript stays excluded and Docker stays because the user added it.
    assert gap_names(profile) == ["Node.js", "Next.js", "Docker"]
  end

  test "excluding a skill that is not required is an error" do
    profile = profile_with_goal_fixture(:stack, "Angular")
    assert Gaps.exclude_requirement(profile, skill_id("Docker")) == {:error, :not_found}
  end
end
