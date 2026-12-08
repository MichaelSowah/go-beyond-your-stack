defmodule Pathfinder.CoachTest do
  use ExUnit.Case, async: false
  @moduletag :capture_log

  import Pathfinder.CoachStub
  import Pathfinder.SkillsFixtures, only: [challenge_graph: 0]

  alias Pathfinder.Coach
  alias Pathfinder.Coach.Result
  alias Pathfinder.Paths.Step
  alias Pathfinder.Skills.Skill

  setup {Req.Test, :set_req_test_from_context}

  setup do
    on_exit(fn -> Coach.set_outage(false) end)
    %{graph: challenge_graph()}
  end

  defp step do
    %Step{
      skill: %Skill{name: "Docker"},
      target_level: 2,
      details: "Rule details",
      done_criteria: "Rule criteria",
      check_question: "Rule question?"
    }
  end

  describe "import_skills/2" do
    test "keeps graph skills, drops unknown ones and clamps values", %{graph: graph} do
      reply_with(%{
        "skills" => [
          %{"name" => "javascript", "level" => 9, "years" => 5, "evidence" => "five years of JS"},
          %{"name" => "Flutter", "level" => 4, "years" => -1, "evidence" => "Flutter apps"},
          %{"name" => "Jetpack Compose", "level" => 2, "years" => 1, "evidence" => "a bit"},
          %{"name" => "Flutter", "level" => 1, "years" => 1, "evidence" => "duplicate"}
        ]
      })

      assert %Result{source: :agent, value: value} = Coach.import_skills("bio", graph)

      assert [
               %{name: "JavaScript", level: 5, years: 5.0},
               %{name: "Flutter", level: 4, years: +0.0}
             ] = value.skills

      assert value.ignored == ["Jetpack Compose"]
    end

    test "falls back to skills named in the bio when the API fails", %{graph: graph} do
      fail_with(500)

      assert %Result{source: :fallback, error: {:api_error, 500}, value: value} =
               Coach.import_skills("I build Flutter apps and use Docker.", graph)

      assert Enum.map(value.skills, & &1.name) == ["Flutter", "Docker"]
      assert Enum.all?(value.skills, &(&1.level == 2))
    end

    test "falls back when the reply has the wrong shape", %{graph: graph} do
      reply_with(%{"unexpected" => true})

      assert %Result{source: :fallback, error: :unexpected_shape} =
               Coach.import_skills("Docker", graph)
    end

    test "a simulated outage never calls the API", %{graph: graph} do
      forbid_calls()
      Coach.set_outage(true)

      assert Coach.status() == :outage

      assert %Result{source: :fallback, error: :simulated_outage} =
               Coach.import_skills("Docker", graph)
    end
  end

  test "suggest_goal_skills/4 skips skills already required and caps the list", %{graph: graph} do
    docker = Pathfinder.Skills.Graph.find_by_name(graph, "Docker") |> elem(1)

    reply_with(%{
      "skills" =>
        [%{"name" => "Docker", "target_level" => 3, "reason" => "already there"}] ++
          for(
            name <- ~w(Git Linux Bash Redis Kubernetes Terraform),
            do: %{"name" => name, "target_level" => 3, "reason" => "useful"}
          )
    })

    assert %Result{source: :agent, value: suggestions} =
             Coach.suggest_goal_skills("Learn Elixir", [{"Flutter", 4}], [docker.id], graph)

    assert Enum.map(suggestions, & &1.name) == ~w(Git Linux Bash Redis Kubernetes)
  end

  describe "write_step/3" do
    test "returns the coach's text when it is complete" do
      reply_with(%{
        "details" => " New details ",
        "done_criteria" => "Done",
        "check_question" => "Why?"
      })

      assert %Result{source: :agent, value: %{details: "New details", check_question: "Why?"}} =
               Coach.write_step(step(), "Learn Docker", [{"Flutter", 4}])
    end

    test "keeps the rule-based text when a field is blank" do
      reply_with(%{"details" => "", "done_criteria" => "Done", "check_question" => "Why?"})

      assert %Result{
               source: :fallback,
               value: %{details: "Rule details", check_question: "Rule question?"}
             } =
               Coach.write_step(step(), "Learn Docker", [])
    end
  end

  describe "grade_answer/2" do
    test "returns the verdict" do
      reply_with(%{"passed" => false, "feedback" => "Say what a container is."})

      assert %Result{
               source: :agent,
               value: %{passed: false, feedback: "Say what a container is."}
             } =
               Coach.grade_answer(step(), "It is a tool.")
    end

    test "gives no verdict when it cannot judge" do
      time_out()

      assert %Result{source: :fallback, value: %{passed: nil}} =
               Coach.grade_answer(step(), "Containers.")
    end
  end

  test "describe_error/1 explains every failure in plain words" do
    for reason <- [
          :simulated_outage,
          :not_configured,
          :unauthorized,
          :deadline_exceeded,
          :rate_limited,
          {:api_error, 529},
          {:transport, "timeout"},
          :refused,
          :invalid_json,
          :whatever
        ] do
      assert is_binary(Coach.describe_error(reason))
    end
  end
end
