defmodule Pathfinder.Repo.Migrations.AddCheckQuestionToPathSteps do
  use Ecto.Migration

  def change do
    alter table(:path_steps) do
      add :check_question, :text
    end
  end
end
