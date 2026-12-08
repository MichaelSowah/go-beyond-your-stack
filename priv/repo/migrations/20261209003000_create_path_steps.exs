defmodule Pathfinder.Repo.Migrations.CreatePathSteps do
  use Ecto.Migration

  def change do
    create table(:path_steps) do
      add :profile_id, references(:profiles, on_delete: :delete_all), null: false
      add :skill_id, references(:skills, on_delete: :delete_all), null: false
      add :position, :integer, null: false
      add :target_level, :integer, null: false
      add :status, :string, null: false, default: "pending"
      add :est_hours, :integer, null: false
      add :title, :string, null: false
      add :details, :text, null: false
      add :done_criteria, :text, null: false
      add :source, :string, null: false, default: "rules"
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:path_steps, [:profile_id, :position])
  end
end
