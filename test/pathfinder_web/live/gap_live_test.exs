defmodule PathfinderWeb.GapLiveTest do
  use PathfinderWeb.ConnCase

  import Phoenix.LiveViewTest
  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.Learning

  setup do
    import_graph_fixture()
    profile = profile_fixture()

    {:ok, %{profile: profile}} =
      Learning.set_goal(profile, %{goal_type: :stack, goal_target: "Angular"})

    %{profile: profile}
  end

  test "asks for a goal when there is none", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile_fixture()}/gap")
    assert has_element?(view, "#no-goal")
  end

  test "removing a skill updates the gap and shows the path change", %{
    conn: conn,
    profile: profile
  } do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/gap")
    assert has_element?(view, "#stat-missing", "3")

    view |> element("#exclude-#{skill_id("TypeScript")}") |> render_click()

    assert has_element?(view, "#stat-missing", "2")
    assert has_element?(view, "#path-changes", "TypeScript")
    assert has_element?(view, "#restore-#{skill_id("TypeScript")}")

    view |> element("#restore-#{skill_id("TypeScript")}") |> render_click()
    assert has_element?(view, "#stat-missing", "3")
  end

  test "adds a skill to the goal", %{conn: conn, profile: profile} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/gap")

    view
    |> form("#add-requirement-form", requirement: %{name: "Docker", target_level: "2"})
    |> render_submit()

    assert has_element?(view, "#stat-missing", "4")
    assert has_element?(view, "#path-changes", "Docker")
  end
end
