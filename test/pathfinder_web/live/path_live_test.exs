defmodule PathfinderWeb.PathLiveTest do
  use PathfinderWeb.ConnCase

  import Phoenix.LiveViewTest
  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.{Learning, Paths}

  setup do
    import_graph_fixture()
    profile = profile_fixture()

    {:ok, %{profile: profile}} =
      Learning.set_goal(profile, %{goal_type: :stack, goal_target: "Angular"})

    %{profile: profile}
  end

  test "shows the next step and moves on when it is done", %{conn: conn, profile: profile} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/path")

    assert has_element?(view, "#next-step", "JavaScript")
    assert has_element?(view, "#progress-count", "0 of 3")

    assert view |> element("#complete-next") |> render_click() =~ "Next: Learn TypeScript"

    assert has_element?(view, "#next-step", "TypeScript")
    assert has_element?(view, "#progress-count", "1 of 3")
  end

  test "shows when the path is complete", %{conn: conn, profile: profile} do
    profile |> Paths.list_steps() |> Enum.each(&Paths.complete_step/1)
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/path")

    assert has_element?(view, "#path-complete")
    refute has_element?(view, "#next-step")
  end

  test "rebuilding reports what changed", %{conn: conn, profile: profile} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/path")
    {:ok, _} = Learning.remove_from_goal(profile, skill_id("TypeScript"))
    {:ok, _} = Pathfinder.Gaps.add_requirement(profile, skill_id("Docker"), 2)

    view |> element("#rebuild-path") |> render_click()

    assert has_element?(view, "#path-changes", "Docker")
    assert has_element?(view, "#progress-count", "0 of 3")
  end

  test "ignores steps of another learner", %{conn: conn, profile: profile} do
    other = profile_with_goal_fixture(:stack, "Docker")
    {:ok, _} = Learning.refresh_goal(other)
    [other_step] = Paths.list_steps(other)

    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/path")
    assert render_click(view, "complete", %{"id" => other_step.id}) =~ "another learner"
  end
end
