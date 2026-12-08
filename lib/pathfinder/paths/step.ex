defmodule Pathfinder.Paths.Step do
  @moduledoc """
  One step of a learning path: bring one skill up to a target level.

  `source` is `:rules` for the built-in templates and `:agent` once the LLM coach
  has rewritten the step's content.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Pathfinder.Profiles.Profile
  alias Pathfinder.Skills.Skill

  schema "path_steps" do
    field :position, :integer
    field :target_level, :integer
    field :status, Ecto.Enum, values: [:pending, :done], default: :pending
    field :est_hours, :integer
    field :title, :string
    field :details, :string
    field :done_criteria, :string
    field :check_question, :string
    field :source, Ecto.Enum, values: [:rules, :agent], default: :rules
    field :completed_at, :utc_datetime

    belongs_to :profile, Profile
    belongs_to :skill, Skill

    timestamps(type: :utc_datetime)
  end

  @fields [
    :skill_id,
    :position,
    :target_level,
    :est_hours,
    :title,
    :details,
    :done_criteria,
    :source
  ]

  @doc false
  def changeset(step, attrs) do
    step
    |> cast(attrs, [:check_question | @fields])
    |> validate_required(@fields)
    |> validate_number(:position, greater_than: 0)
    |> validate_number(:est_hours, greater_than: 0)
    |> validate_length(:title, max: 200)
    |> foreign_key_constraint(:skill_id)
  end

  @doc "Replaces the step's text with the coach's version."
  def coach_changeset(step, attrs) do
    step
    |> cast(attrs, [:details, :done_criteria, :check_question])
    |> validate_required([:details, :done_criteria, :check_question])
    |> put_change(:source, :agent)
  end

  @doc "Marks a step done now."
  def complete_changeset(step) do
    change(step, status: :done, completed_at: DateTime.utc_now(:second))
  end
end
