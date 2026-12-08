defmodule Pathfinder.Repo.Migrations.CreateProfilesAndRequirements do
  use Ecto.Migration

  def change do
    create table(:profiles) do
      add :name, :string, null: false
      add :bio, :text
      add :goal_type, :string
      add :goal_target, :text

      timestamps(type: :utc_datetime)
    end

    create table(:profile_skills) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, references(:skills, on_delete: :delete_all), null: false
      add :level, :integer, null: false
      add :years, :float, null: false, default: 0.0

      timestamps(type: :utc_datetime)
    end

    create unique_index(:profile_skills, [:profile_id, :skill_id])

    # The skills a profile's goal requires. Rows the user removes stay with
    # `excluded: true`, so recomputing the goal does not bring them back.
    create table(:goal_requirements) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, references(:skills, on_delete: :delete_all), null: false
      add :target_level, :integer, null: false
      add :source, :string, null: false
      add :position, :integer, null: false
      add :excluded, :boolean, null: false, default: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:goal_requirements, [:profile_id, :skill_id])
  end
end
