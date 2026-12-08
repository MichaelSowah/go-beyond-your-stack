defmodule Pathfinder.Skills.Skill do
  @moduledoc """
  A node in the skill graph.

  Skills imported from `priv/skills.json` keep their original ids. Skills a user adds
  that the graph does not know (for example "Elixir") are stored with `custom: true`.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          name: String.t() | nil,
          custom: boolean(),
          parent_id: integer() | nil
        }

  schema "skills" do
    field :name, :string
    field :custom, :boolean, default: false
    belongs_to :parent, __MODULE__
  end

  @doc "Changeset for a user-defined skill that is not in the imported graph."
  def custom_changeset(skill, attrs) do
    skill
    |> cast(attrs, [:name, :parent_id])
    |> update_change(:name, &String.trim/1)
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> put_change(:custom, true)
    |> foreign_key_constraint(:parent_id)
    |> unique_constraint(:name, name: :skills_name_index)
  end
end
