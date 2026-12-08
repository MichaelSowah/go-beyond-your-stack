defmodule Pathfinder.Gaps.Requirement do
  @moduledoc """
  A skill a profile's goal requires, and at which level.

  `source` records where it came from: the goal itself, a graph prerequisite, the
  user (`:manual`) or the LLM coach (`:agent`). Removing a requirement sets
  `excluded` instead of deleting it, so recomputing the goal respects the choice.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Pathfinder.Profiles.Profile
  alias Pathfinder.Skills.{Level, Skill}

  @sources [:goal, :prerequisite, :manual, :agent]

  schema "goal_requirements" do
    field :target_level, :integer
    field :source, Ecto.Enum, values: @sources
    field :position, :integer
    field :excluded, :boolean, default: false

    belongs_to :profile, Profile
    belongs_to :skill, Skill

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(requirement, attrs) do
    requirement
    |> cast(attrs, [:skill_id, :target_level, :source, :position, :excluded])
    |> validate_required([:skill_id, :target_level, :source, :position])
    |> validate_number(:target_level,
      greater_than_or_equal_to: Level.min(),
      less_than_or_equal_to: Level.max()
    )
    |> foreign_key_constraint(:skill_id)
    |> unique_constraint([:profile_id, :skill_id])
  end
end
