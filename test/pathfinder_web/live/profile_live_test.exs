defmodule PathfinderWeb.ProfileLiveTest do
  use PathfinderWeb.ConnCase

  import Phoenix.LiveViewTest
  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.Profiles

  setup do
    import_graph_fixture()
    :ok
  end

  test "creates a learner from the index", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    assert view
           |> form("#profile-form", profile: %{name: ""})
           |> render_change() =~ "can&#39;t be blank"

    {:ok, _show, html} =
      view
      |> form("#profile-form", profile: %{name: "Sam Rivera", bio: "Flutter developer"})
      |> render_submit()
      |> follow_redirect(conn)

    assert html =~ "Sam Rivera"
  end

  test "adds, updates and removes skills, including custom ones", %{conn: conn} do
    profile = profile_fixture()
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    view
    |> form("#skill-form", skill: %{name: "javascript", level: "4", years: "5"})
    |> render_submit()

    view
    |> form("#skill-form", skill: %{name: "Flutter", level: "4", years: "5"})
    |> render_submit()

    view
    |> form("#skill-form", skill: %{name: "Dart Frog", level: "2", years: ""})
    |> render_submit()

    assert %{} = levels = Profiles.skill_levels(profile.id)
    assert map_size(levels) == 3
    assert has_element?(view, "#remove-skill-#{skill_id("JavaScript")}")

    view |> element("#remove-skill-#{skill_id("JavaScript")}") |> render_click()
    refute has_element?(view, "#remove-skill-#{skill_id("JavaScript")}")
  end

  test "rejects a blank skill name", %{conn: conn} do
    profile = profile_fixture()
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    assert view |> form("#skill-form", skill: %{name: " ", level: "3"}) |> render_submit() =~
             "Enter a skill name."
  end

  test "saving a goal shows the gap", %{conn: conn} do
    profile = profile_fixture()
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    view |> form("#goal-form", profile: %{goal_type: "stack"}) |> render_change()
    assert has_element?(view, "#goal-form input[list=skill-names]")

    {:ok, gap, _html} =
      view
      |> form("#goal-form", profile: %{goal_type: "stack", goal_target: "Angular"})
      |> render_submit()
      |> follow_redirect(conn, ~p"/profiles/#{profile}/gap")

    assert has_element?(gap, "#stat-missing", "3")
    assert has_element?(gap, "#exclude-#{skill_id("Angular")}")
  end

  test "switching goal type to role shows the role picker", %{conn: conn} do
    profile = profile_fixture()
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    view |> form("#goal-form", profile: %{goal_type: "role"}) |> render_change()
    assert has_element?(view, "#goal-form select[name='profile[goal_target]']")
  end

  test "the goal target only shows an error once it is used", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile_fixture()}")

    view |> form("#goal-form", profile: %{goal_type: "stack"}) |> render_change()
    refute has_element?(view, "#goal-form .text-error")

    view
    |> form("#goal-form", profile: %{goal_type: "stack", goal_target: " "})
    |> render_change()

    assert has_element?(view, "#goal-form .text-error")
  end

  test "changing the type of a saved goal clears its target", %{conn: conn} do
    profile = profile_with_goal_fixture(:stack, "Elixir")
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    view
    |> form("#goal-form", profile: %{goal_type: "project", goal_target: "Elixir"})
    |> render_change()

    assert has_element?(view, "#goal-form textarea[name='profile[goal_target]']")
    refute has_element?(view, "#goal-form textarea", "Elixir")
    refute has_element?(view, "#goal-form .text-error")
  end
end
