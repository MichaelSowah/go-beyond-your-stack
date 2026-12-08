defmodule Pathfinder.Profiles.Profile do
  @moduledoc """
  A learner: who they are, the skills they have, and the goal they are working towards.

  The goal is one of:

    * `:role`: a role template key, see `Pathfinder.Goals.Roles`
    * `:stack`: the name of a skill to learn, such as "Elixir"
    * `:project`: a free-text description of something to build
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Pathfinder.Profiles.ProfileSkill

  @goal_types [:role, :stack, :project]

  schema "profiles" do
    field :name, :string
    field :bio, :string
    field :goal_type, Ecto.Enum, values: @goal_types
    field :goal_target, :string

    has_many :skills, ProfileSkill

    timestamps(type: :utc_datetime)
  end

  def goal_types, do: @goal_types

  @doc false
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, [:name, :bio])
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> validate_length(:bio, max: 5_000)
  end

  @doc false
  def goal_changeset(profile, attrs) do
    profile
    |> cast(attrs, [:goal_type, :goal_target])
    |> update_change(:goal_target, &trim/1)
    |> validate_required([:goal_type, :goal_target])
    |> validate_length(:goal_target, max: 2_000)
  end

  # Clearing a saved target casts "" to nil, so the change can be nil here.
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(nil), do: nil
end
