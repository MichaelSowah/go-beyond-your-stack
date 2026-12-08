defmodule Pathfinder.LearningCoachTest do
  use Pathfinder.DataCase
  @moduletag :capture_log

  import Pathfinder.{CoachStub, ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.{Coach, Gaps, Learning, Paths, Profiles}

  setup {Req.Test, :set_req_test_from_context}

  setup do
    import_graph_fixture()
    on_exit(fn -> Coach.set_outage(false) end)
    :ok
  end

  test "importing from the bio adds new skills without overwriting existing ones" do
    profile = profile_fixture(%{bio: "Five years of JavaScript, some Docker."})

    {:ok, _} =
      Profiles.put_skill(profile, %{skill_id: skill_id("JavaScript"), level: 3, years: 5})

    reply_with(%{
      "skills" => [
        %{"name" => "JavaScript", "level" => 5, "years" => 5, "evidence" => "five years"},
        %{"name" => "Docker", "level" => 2, "years" => 1, "evidence" => "some Docker"}
      ]
    })

    assert {:ok, %{result: %{source: :agent}, added: ["Docker"]}} =
             Learning.import_skills_from_bio(profile)

    assert Profiles.skill_levels(profile.id) == %{
             skill_id("JavaScript") => 3,
             skill_id("Docker") => 2
           }
  end

  test "importing needs a bio" do
    assert Learning.import_skills_from_bio(profile_fixture(%{bio: ""})) == {:error, :no_bio}
  end

  test "coach suggestions join the gap as agent requirements and update the path" do
    profile = profile_with_goal_fixture(:stack, "Elixir")
    {:ok, _} = Learning.refresh_goal(profile)

    reply_with(%{
      "skills" => [%{"name" => "Docker", "target_level" => 2, "reason" => "for deploys"}]
    })

    assert {:ok, %{result: %{source: :agent}, changes: %{added: ["Docker"]}}} =
             Learning.suggest_goal_skills(profile)

    assert Enum.any?(Gaps.list_requirements(profile), &(&1.source == :agent))
  end

  describe "steps" do
    setup do
      profile = profile_with_goal_fixture(:stack, "Docker")
      {:ok, _} = Learning.refresh_goal(profile)
      [step] = Paths.list_steps(profile)
      %{profile: profile, step: step}
    end

    test "personalising saves the coach's text", %{profile: profile, step: step} do
      reply_with(%{
        "details" => "Like Flutter builds",
        "done_criteria" => "Done",
        "check_question" => "Why?"
      })

      assert {:ok, %{step: %{source: :agent, check_question: "Why?"}}} =
               Learning.personalise_step(profile, step)
    end

    test "personalising keeps the step when the coach is down", %{profile: profile, step: step} do
      Coach.set_outage(true)

      assert {:ok, %{result: %{source: :fallback}, step: %{source: :rules}}} =
               Learning.personalise_step(profile, step)
    end

    test "a passing answer completes the step", %{profile: profile, step: step} do
      reply_with(%{"passed" => true, "feedback" => "Good."})

      assert {:ok, %{completed: %{status: :done}, next: nil}} =
               Learning.check_answer(step, "Containers…")

      assert Profiles.skill_levels(profile.id) == %{step.skill_id => step.target_level}
    end

    test "a failing or unjudged answer leaves the step pending", %{step: step} do
      reply_with(%{"passed" => false, "feedback" => "Too vague."})

      assert {:ok, %{completed: nil, result: %{value: %{passed: false}}}} =
               Learning.check_answer(step, "Stuff")

      Coach.set_outage(true)

      assert {:ok, %{completed: nil, result: %{source: :fallback}}} =
               Learning.check_answer(step, "Stuff")

      assert [%{status: :pending}] = Paths.list_steps(step.profile_id)
    end

    test "a blank answer is rejected", %{step: step} do
      assert Learning.check_answer(step, "  ") == {:error, :blank_answer}
    end
  end
end
