defmodule Pathfinder.Repo.Migrations.CreateSkills do
  use Ecto.Migration

  def change do
    # Graph skills keep the ids from priv/skills.json; custom skills get the next free id.
    create table(:skills) do
      add :name, :string, null: false
      add :custom, :boolean, null: false, default: false
      add :parent_id, references(:skills, on_delete: :nilify_all)
    end

    create index(:skills, [:parent_id])

    execute "CREATE UNIQUE INDEX skills_name_index ON skills (name COLLATE NOCASE)",
            "DROP INDEX skills_name_index"
  end
end
