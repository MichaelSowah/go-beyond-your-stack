defmodule Pathfinder.Gaps.Item do
  @moduledoc "One missing skill: where the learner is now and where the goal needs them."

  @enforce_keys [:skill_id, :name, :current_level, :target_level, :source]
  defstruct [:skill_id, :name, :current_level, :target_level, :source]

  @type t :: %__MODULE__{
          skill_id: integer(),
          name: String.t(),
          current_level: 0..5,
          target_level: 1..5,
          source: atom()
        }
end
