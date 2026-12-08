defmodule PathfinderWeb.CoachLiveTest do
  use PathfinderWeb.ConnCase
  @moduletag :capture_log

  import Phoenix.LiveViewTest
  import Pathfinder.{CoachStub, ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.{Coach, Learning, Profiles}

  setup {Req.Test, :set_req_test_from_context}

  setup do
    import_graph_fixture()
    on_exit(fn -> Coach.set_outage(false) end)
    :ok
  end

  test "the header switch simulates an outage and the screens say so", %{conn: conn} do
    profile = profile_fixture(%{bio: "I build Flutter apps."})
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    assert has_element?(view, "#coach-status", "Coach online")
    view |> element("#coach-status") |> render_click()
    assert has_element?(view, "#coach-status", "offline")

    forbid_calls()
    view |> element("#import-from-bio") |> render_click()
    render_async(view)

    assert has_element?(view, "#import-notice-source", "Coach unavailable")
    assert has_element?(view, "#import-notice", "Flutter")
    assert Map.has_key?(Profiles.skill_levels(profile.id), skill_id("Flutter"))
  end

  test "importing skills from the bio with the coach", %{conn: conn} do
    profile = profile_fixture(%{bio: ""})
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}")

    reply_with(%{
      "skills" => [%{"name" => "Flutter", "level" => 4, "years" => 5, "evidence" => "apps"}]
    })

    view
    |> form("#details-form", profile: %{bio: "Five years of Flutter apps."})
    |> render_change()

    view |> element("#import-from-bio") |> render_click()
    render_async(view)

    assert has_element?(view, "#import-notice-source", "From the coach")
    assert has_element?(view, "#remove-skill-#{skill_id("Flutter")}")
    assert Profiles.get_profile!(profile.id).bio == "Five years of Flutter apps."
  end

  test "the skill form clears after a skill is added", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile_fixture()}")

    view |> form("#skill-form", skill: %{name: "CSS", level: "5", years: "2"}) |> render_change()
    view |> form("#skill-form", skill: %{name: "CSS", level: "5", years: "2"}) |> render_submit()

    assert has_element?(view, "#skill-form select option[selected][value='3']")
    refute has_element?(view, "#skill-form input[name='skill[years]'][value='2']")
  end

  test "asking the coach for missing skills on the gap screen", %{conn: conn} do
    profile = profile_with_goal_fixture(:stack, "Elixir")
    {:ok, _} = Learning.refresh_goal(profile)
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/gap")

    reply_with(%{
      "skills" => [%{"name" => "Docker", "target_level" => 2, "reason" => "for deploys"}]
    })

    view |> element("#ask-coach") |> render_click()
    render_async(view)

    assert has_element?(view, "#suggest-notice", "for deploys")
    assert has_element?(view, "#exclude-#{skill_id("Docker")}")
  end

  test "personalising a step and passing its check", %{conn: conn} do
    profile = profile_with_goal_fixture(:stack, "Docker")
    {:ok, _} = Learning.refresh_goal(profile)
    {:ok, view, _html} = live(conn, ~p"/profiles/#{profile}/path")

    reply_with(%{
      "details" => "Think of images like Flutter builds.",
      "done_criteria" => "Done",
      "check_question" => "What is an image?"
    })

    view |> element("#personalise-step") |> render_click()
    render_async(view)

    assert has_element?(view, "#next-step", "Flutter builds")
    assert has_element?(view, "#check", "What is an image?")

    reply_with(%{"passed" => false, "feedback" => "Mention layers."})
    view |> form("#answer-form", check: %{answer: "A file."}) |> render_submit()
    render_async(view)
    assert has_element?(view, "#grade-notice", "Mention layers.")

    reply_with(%{"passed" => true, "feedback" => "Right."})

    view
    |> form("#answer-form", check: %{answer: "A layered, read-only template."})
    |> render_submit()

    assert render_async(view) =~ "Path complete!"
    assert has_element?(view, "#path-complete")
  end
end
