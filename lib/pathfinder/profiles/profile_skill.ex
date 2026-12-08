defmodule Pathfinder.Profiles.ProfileSkill do
  @moduledoc "A skill a learner already has, with a level (1–5) and years of experience."
  use Ecto.Schema
  import Ecto.Changeset

  alias Pathfinder.Profiles.Profile
  alias Pathfinder.Skills.{Level, Skill}

  schema "profile_skills" do
    field :level, :integer
    field :years, :float, default: 0.0

    belongs_to :profile, Profile
    belongs_to :skill, Skill

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(profile_skill, attrs) do
    profile_skill
    |> cast(attrs, [:skill_id, :level, :years])
    |> validate_required([:skill_id, :level, :years])
    |> validate_number(:level,
      greater_than_or_equal_to: Level.min(),
      less_than_or_equal_to: Level.max()
    )
    |> validate_number(:years, greater_than_or_equal_to: 0, less_than_or_equal_to: 50)
    |> foreign_key_constraint(:skill_id)
    |> unique_constraint([:profile_id, :skill_id])
  end
end
