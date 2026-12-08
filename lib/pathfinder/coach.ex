defmodule Pathfinder.Coach do
  @moduledoc """
  The LLM coach. Four features, each with a rule-based fallback:

    * `import_skills/2`: reads a bio and proposes skills, levels and years
      (fallback: skills named in the bio, at level 2)
    * `suggest_goal_skills/4`: proposes graph skills a goal needs beyond the
      template (fallback: none, the graph-based gap stands)
    * `write_step/3`: rewrites a path step for this learner, building on what
      they already know, with a check question (fallback: the rule-based step)
    * `grade_answer/2`: judges an answer to a step's check question
      (fallback: no verdict; the learner marks the step done themselves)

  Every call runs in a supervised task with a hard deadline, so a hung request
  can never block a LiveView for long. The LLM's output is validated against the
  skill graph before it is used: unknown skills are dropped, levels and years
  are clamped. `set_outage/1` simulates the API being down.
  """
  require Logger

  alias Pathfinder.Coach.{Anthropic, Result}
  alias Pathfinder.Goals
  alias Pathfinder.Paths.Step
  alias Pathfinder.Skills.{Graph, Level}

  @outage_key {__MODULE__, :outage}

  ## Status and outage switch

  @doc "`:ready`, `:outage` (simulated) or `:not_configured` (no API key)."
  @spec status() :: :ready | :outage | :not_configured
  def status do
    cond do
      outage?() -> :outage
      config(:api_key) in [nil, ""] -> :not_configured
      true -> :ready
    end
  end

  @doc "Whether a simulated outage is on. Starts from the `LLM_FORCE_FAIL` setting."
  def outage?, do: :persistent_term.get(@outage_key, config(:force_failure, false))

  @doc "Turns the simulated outage on or off for the whole app."
  def set_outage(on?) when is_boolean(on?), do: :persistent_term.put(@outage_key, on?)

  @doc "A short, user-facing explanation of why the coach fell back."
  @spec describe_error(term()) :: String.t()
  def describe_error(:simulated_outage), do: "the simulated outage is on"
  def describe_error(:not_configured), do: "no ANTHROPIC_API_KEY is set"
  def describe_error(:unauthorized), do: "the API key was rejected"
  def describe_error(:deadline_exceeded), do: "it took longer than the time limit"
  def describe_error(:rate_limited), do: "the API is rate limiting requests"
  def describe_error({:api_error, status}), do: "the API returned an error (#{status})"
  def describe_error({:transport, _message}), do: "the API could not be reached"
  def describe_error(:refused), do: "the model declined the request"

  def describe_error(reason)
      when reason in [:truncated, :invalid_json, :empty_reply, :unexpected_shape],
      do: "its reply did not pass validation"

  def describe_error(_reason), do: "something went wrong"

  ## Features

  @import_schema %{
    type: "object",
    additionalProperties: false,
    required: ["skills"],
    properties: %{
      skills: %{
        type: "array",
        items: %{
          type: "object",
          additionalProperties: false,
          required: ["name", "level", "years", "evidence"],
          properties: %{
            name: %{type: "string"},
            level: %{type: "integer"},
            years: %{type: "number"},
            evidence: %{type: "string"}
          }
        }
      }
    }
  }

  @doc """
  Proposes profile skills from a free-text bio. The value is
  `%{skills: [%{skill_id, name, level, years, evidence}], ignored: [String.t()]}`.
  """
  @spec import_skills(String.t(), Graph.t()) :: Result.t()
  def import_skills(bio, %Graph{} = graph) do
    system = """
    You extract a software developer's existing skills from their own description, for a \
    learning-path app. Use only skill names from the provided list, spelled exactly as listed. \
    Give each skill a level from 1 to 5 (#{level_scale()}) and years of experience. \
    Only include skills the text supports; estimate conservatively when it is vague. \
    In "evidence", quote or paraphrase the part of the text that supports the skill.
    """

    prompt = """
    Skill list:
    #{skill_names(graph)}

    Developer's description:
    <description>
    #{bio}
    </description>
    """

    system
    |> ask(prompt, @import_schema)
    |> with_fallback(&validate_import(&1, graph), fn -> fallback_import(bio, graph) end)
  end

  defp validate_import(%{"skills" => skills}, graph) when is_list(skills) do
    {known, ignored} =
      Enum.reduce(skills, {[], []}, fn
        %{"name" => name, "level" => level, "years" => years} = entry, {known, ignored}
        when is_binary(name) and is_number(level) and is_number(years) ->
          case Graph.find_by_name(graph, name) do
            {:ok, skill} ->
              item = %{
                skill_id: skill.id,
                name: skill.name,
                level: clamp_level(level),
                years: years |> max(0) |> min(50) |> Kernel.*(1.0),
                evidence: Map.get(entry, "evidence", "")
              }

              {[item | known], ignored}

            :error ->
              {known, [name | ignored]}
          end

        _malformed, acc ->
          acc
      end)

    {:ok,
     %{
       skills: known |> Enum.reverse() |> Enum.uniq_by(& &1.skill_id),
       ignored: Enum.reverse(ignored)
     }}
  end

  defp validate_import(_other, _graph), do: {:error, :unexpected_shape}

  defp fallback_import(bio, graph) do
    skills =
      graph
      |> Goals.mentioned_skills(bio)
      |> Enum.map(fn id ->
        %{
          skill_id: id,
          name: Graph.name(graph, id),
          level: 2,
          years: 0.0,
          evidence: "Named in the bio"
        }
      end)

    %{skills: skills, ignored: []}
  end

  @suggest_schema %{
    type: "object",
    additionalProperties: false,
    required: ["skills"],
    properties: %{
      skills: %{
        type: "array",
        items: %{
          type: "object",
          additionalProperties: false,
          required: ["name", "target_level", "reason"],
          properties: %{
            name: %{type: "string"},
            target_level: %{type: "integer"},
            reason: %{type: "string"}
          }
        }
      }
    }
  }

  @max_suggestions 5

  @doc """
  Proposes up to #{@max_suggestions} more graph skills the goal needs. `known` is
  `[{name, level}]` for the learner; `required_ids` are skills already in the goal.
  The value is `[%{skill_id, name, target_level, reason}]`.
  """
  @spec suggest_goal_skills(String.t(), [{String.t(), integer()}], [integer()], Graph.t()) ::
          Result.t()
  def suggest_goal_skills(goal, known, required_ids, %Graph{} = graph) do
    required = Enum.map_join(required_ids, ", ", &Graph.name(graph, &1))

    system = """
    You are a pragmatic engineering mentor. Given a learner's goal, the skills they already \
    have and the skills the goal already lists, suggest at most #{@max_suggestions} further \
    skills from the provided list that the goal clearly needs. Use only names from the list, \
    spelled exactly. Do not repeat skills the goal already lists. Target levels are 1 to 5 \
    (#{level_scale()}). Give a one-sentence reason for each. Suggest nothing if nothing is missing.
    """

    prompt = """
    Skill list:
    #{skill_names(graph)}

    Goal: #{goal}
    Learner's skills: #{format_known(known)}
    Skills the goal already lists: #{if required == "", do: "none", else: required}
    """

    system
    |> ask(prompt, @suggest_schema)
    |> with_fallback(&validate_suggestions(&1, required_ids, graph), fn -> [] end)
  end

  defp validate_suggestions(%{"skills" => skills}, required_ids, graph) when is_list(skills) do
    taken = MapSet.new(required_ids)

    suggestions =
      for %{"name" => name, "target_level" => level} = entry <- skills,
          is_binary(name) and is_number(level),
          {:ok, skill} <- [Graph.find_by_name(graph, name)],
          not MapSet.member?(taken, skill.id) do
        %{
          skill_id: skill.id,
          name: skill.name,
          target_level: clamp_level(level),
          reason: entry["reason"] || ""
        }
      end

    {:ok, suggestions |> Enum.uniq_by(& &1.skill_id) |> Enum.take(@max_suggestions)}
  end

  defp validate_suggestions(_other, _required_ids, _graph), do: {:error, :unexpected_shape}

  @step_schema %{
    type: "object",
    additionalProperties: false,
    required: ["details", "done_criteria", "check_question"],
    properties: %{
      details: %{type: "string"},
      done_criteria: %{type: "string"},
      check_question: %{type: "string"}
    }
  }

  @doc """
  Rewrites a step for this learner. `step` must have its skill preloaded. The value
  is `%{details, done_criteria, check_question}`.
  """
  @spec write_step(Step.t(), String.t(), [{String.t(), integer()}]) :: Result.t()
  def write_step(%Step{skill: %{name: skill_name}} = step, goal, known) do
    system = """
    You are a pragmatic engineering mentor writing one step of a learning path. Build on what \
    the learner already knows: name concrete similarities and differences with their existing \
    skills. Keep "details" to 3-5 sentences with one small, concrete exercise. "done_criteria" \
    is one sentence the learner can verify. "check_question" is one open question whose answer \
    shows the target level was reached; it must be answerable in a short paragraph.
    """

    prompt = """
    Goal: #{goal}
    Learner's skills: #{format_known(known)}
    Step: bring #{skill_name} to level #{step.target_level} (#{Level.label(step.target_level)}).
    """

    system
    |> ask(prompt, @step_schema)
    |> with_fallback(&validate_step/1, fn ->
      %{
        details: step.details,
        done_criteria: step.done_criteria,
        check_question: step.check_question
      }
    end)
  end

  defp validate_step(%{
         "details" => details,
         "done_criteria" => done,
         "check_question" => question
       }) do
    with {:ok, details} <- non_blank(details, 1_500),
         {:ok, done} <- non_blank(done, 400),
         {:ok, question} <- non_blank(question, 400) do
      {:ok, %{details: details, done_criteria: done, check_question: question}}
    end
  end

  defp validate_step(_other), do: {:error, :unexpected_shape}

  @grade_schema %{
    type: "object",
    additionalProperties: false,
    required: ["passed", "feedback"],
    properties: %{passed: %{type: "boolean"}, feedback: %{type: "string"}}
  }

  @doc """
  Judges an answer to a step's check question. The value is
  `%{passed: boolean() | nil, feedback: String.t()}`; `passed` is `nil` when the
  coach could not judge.
  """
  @spec grade_answer(Step.t(), String.t()) :: Result.t()
  def grade_answer(%Step{skill: %{name: skill_name}} = step, answer) do
    system = """
    You check a learner's answer to a learning-path question. Pass the answer if it shows the \
    understanding the target level needs, even if it is informal or brief; fail it if it is \
    wrong, vague, or does not address the question. Feedback is 1-3 sentences, addressed to the \
    learner, and says what to improve when the answer fails.
    """

    prompt = """
    Skill: #{skill_name}, target level #{step.target_level} (#{Level.label(step.target_level)})
    Question: #{step.check_question}
    Done when: #{step.done_criteria}

    Learner's answer:
    <answer>
    #{answer}
    </answer>
    """

    system
    |> ask(prompt, @grade_schema)
    |> with_fallback(&validate_grade/1, fn ->
      %{
        passed: nil,
        feedback:
          "The coach couldn't check this answer. Mark the step done yourself if you're confident."
      }
    end)
  end

  defp validate_grade(%{"passed" => passed, "feedback" => feedback}) when is_boolean(passed) do
    with {:ok, feedback} <- non_blank(feedback, 800),
         do: {:ok, %{passed: passed, feedback: feedback}}
  end

  defp validate_grade(_other), do: {:error, :unexpected_shape}

  ## Plumbing

  defp ask(system, prompt, schema) do
    if outage?() do
      {:error, :simulated_outage}
    else
      task =
        Task.Supervisor.async_nolink(Pathfinder.TaskSupervisor, fn ->
          Anthropic.complete_json(system, prompt, schema)
        end)

      case Task.yield(task, config(:deadline, 60_000)) || Task.shutdown(task, :brutal_kill) do
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:crashed, reason}}
        nil -> {:error, :deadline_exceeded}
      end
    end
  end

  defp with_fallback(llm_result, validate, fallback) do
    with {:ok, raw} <- llm_result,
         {:ok, value} <- validate.(raw) do
      %Result{source: :agent, value: value}
    else
      {:error, reason} ->
        Logger.warning("Coach fell back to rules: #{inspect(reason)}")
        %Result{source: :fallback, value: fallback.(), error: reason}
    end
  end

  defp non_blank(value, max) when is_binary(value) do
    case String.trim(value) do
      "" -> {:error, :unexpected_shape}
      trimmed -> {:ok, String.slice(trimmed, 0, max)}
    end
  end

  defp non_blank(_value, _max), do: {:error, :unexpected_shape}

  defp clamp_level(level), do: level |> round() |> max(Level.min()) |> min(Level.max())

  defp skill_names(%Graph{skills: skills}),
    do: skills |> Map.values() |> Enum.map(& &1.name) |> Enum.sort() |> Enum.join(", ")

  defp format_known([]), do: "none listed"

  defp format_known(known),
    do: Enum.map_join(known, ", ", fn {name, level} -> "#{name} (#{Level.label(level)})" end)

  defp level_scale, do: Enum.map_join(Level.min()..Level.max(), ", ", &"#{&1} #{Level.label(&1)}")

  defp config(key, default \\ nil),
    do: :pathfinder |> Application.get_env(__MODULE__, []) |> Keyword.get(key, default)
end
