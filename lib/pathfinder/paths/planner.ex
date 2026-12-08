defmodule Pathfinder.Paths.Planner do
  @moduledoc """
  Pure learning-path planning: one step per missing skill, and the difference
  between an old and a new path.

  The step texts here are the rule-based defaults. The LLM coach can rewrite them
  per step, but the path always works without it.
  """
  alias Pathfinder.Gaps.Item
  alias Pathfinder.Skills.Level

  # Rough hours to go from the level below to this one.
  @hours_to_reach %{1 => 4, 2 => 8, 3 => 16, 4 => 32, 5 => 60}

  @type spec :: %{
          skill_id: integer(),
          name: String.t(),
          target_level: 1..5,
          est_hours: pos_integer(),
          title: String.t(),
          details: String.t(),
          done_criteria: String.t(),
          check_question: String.t(),
          source: :rules
        }

  @type changes :: %{
          added: [integer()],
          removed: [integer()],
          moved: [integer()],
          kept: [integer()]
        }

  @doc "Turns gap items, already in learning order, into step specs."
  @spec plan([Item.t()]) :: [spec()]
  def plan(gap_items), do: Enum.map(gap_items, &step_spec/1)

  defp step_spec(%Item{} = item) do
    %{
      skill_id: item.skill_id,
      name: item.name,
      target_level: item.target_level,
      est_hours: estimate_hours(item.current_level, item.target_level),
      title: title(item),
      details: details(item.name, item.target_level),
      done_criteria: done_criteria(item.name, item.target_level),
      check_question: check_question(item.name),
      source: :rules
    }
  end

  @doc "Estimated hours to go from `current` to `target`."
  @spec estimate_hours(0..5, 1..5) :: non_neg_integer()
  def estimate_hours(current, target) when current >= target, do: 0

  def estimate_hours(current, target),
    do: (current + 1)..target |> Enum.map(&Map.fetch!(@hours_to_reach, &1)) |> Enum.sum()

  defp title(%Item{current_level: 0, name: name, target_level: target}),
    do: "Learn #{name} to #{Level.label(target)}"

  defp title(%Item{name: name, target_level: target}),
    do: "Level up #{name} to #{Level.label(target)}"

  defp details(name, target) when target <= 2,
    do:
      "Work through the official getting-started material for #{name} and redo its first " <>
        "examples yourself. Focus on the core vocabulary and tooling."

  defp details(name, 3),
    do:
      "Build a small but complete feature with #{name}: set it up from scratch, cover the " <>
        "common cases, and read the docs for every concept you use."

  defp details(name, _target),
    do:
      "Use #{name} in a realistic project: handle errors, write tests, and study how " <>
        "experienced developers structure #{name} code in one open-source project."

  defp done_criteria(name, target) when target <= 2,
    do: "You can explain what #{name} is for and finish a small exercise with it without copying."

  defp done_criteria(name, 3),
    do:
      "You have built and pushed a small working project with #{name} and can explain each part."

  defp done_criteria(name, _target),
    do:
      "You can build a tested feature with #{name} on your own and review someone else's #{name} code."

  @doc "The rule-based check question for a skill."
  def check_question(name),
    do:
      "In a few sentences: what problem does #{name} solve, and what did you build or practise with it?"

  @doc """
  Compares the pending skills of the old path with the new path.

  A skill is `moved` when its order relative to the other kept skills changed;
  inserting or removing a step does not move the others.
  """
  @spec diff([integer()], [integer()]) :: changes()
  def diff(old_ids, new_ids) do
    old_set = MapSet.new(old_ids)
    new_set = MapSet.new(new_ids)
    common_old = Enum.filter(old_ids, &MapSet.member?(new_set, &1))
    common_new = Enum.filter(new_ids, &MapSet.member?(old_set, &1))

    moved =
      common_new
      |> Enum.zip(common_old)
      |> Enum.reject(fn {new, old} -> new == old end)
      |> Enum.map(fn {new, _old} -> new end)

    %{
      added: Enum.reject(new_ids, &MapSet.member?(old_set, &1)),
      removed: Enum.reject(old_ids, &MapSet.member?(new_set, &1)),
      moved: moved,
      kept: common_new -- moved
    }
  end
end
