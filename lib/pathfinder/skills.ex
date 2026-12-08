defmodule Pathfinder.Skills do
  @moduledoc """
  The skill graph: importing it from `priv/skills.json`, reading it, and adding
  custom skills that the graph does not know.
  """
  import Ecto.Query, warn: false

  alias Pathfinder.Repo
  alias Pathfinder.Skills.{Graph, Skill}

  @doc "Path to the skill graph shipped with the challenge."
  def default_graph_path, do: Application.app_dir(:pathfinder, ["priv", "skills.json"])

  @doc """
  Imports the skill graph from a JSON file of `%{"id", "name", "parent_id"}` entries.

  Idempotent: skills that already exist are left untouched. Returns the number of
  newly inserted skills.
  """
  @spec import_graph(Path.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def import_graph(path \\ default_graph_path()) do
    with {:ok, body} <- File.read(path),
         {:ok, entries} <- JSON.decode(body),
         {:ok, skills} <- parse_entries(entries),
         :ok <- check_parents(skills) do
      graph = Graph.new(skills)

      rows =
        graph
        |> Graph.order_prerequisites_first(Enum.map(skills, & &1.id))
        |> Enum.map(fn id ->
          {:ok, skill} = Graph.fetch(graph, id)
          %{id: skill.id, name: skill.name, parent_id: skill.parent_id, custom: false}
        end)

      {count, _} = Repo.insert_all(Skill, rows, on_conflict: :nothing, conflict_target: :id)
      {:ok, count}
    end
  end

  defp parse_entries(entries) when is_list(entries) do
    Enum.reduce_while(entries, {:ok, []}, fn
      %{"id" => id, "name" => name, "parent_id" => parent_id}, {:ok, acc}
      when is_integer(id) and is_binary(name) and (is_integer(parent_id) or is_nil(parent_id)) ->
        {:cont, {:ok, [%Skill{id: id, name: name, parent_id: parent_id} | acc]}}

      entry, _acc ->
        {:halt, {:error, {:invalid_entry, entry}}}
    end)
    |> case do
      {:ok, skills} -> {:ok, Enum.reverse(skills)}
      error -> error
    end
  end

  defp parse_entries(_other), do: {:error, :not_a_list}

  defp check_parents(skills) do
    ids = MapSet.new(skills, & &1.id)

    case Enum.find(skills, &(&1.parent_id && not MapSet.member?(ids, &1.parent_id))) do
      nil -> :ok
      skill -> {:error, {:unknown_parent, skill.id, skill.parent_id}}
    end
  end

  @doc "Loads every skill, imported and custom, into a `Graph`."
  @spec graph() :: Graph.t()
  def graph, do: Skill |> Repo.all() |> Graph.new()

  @doc "All skills, sorted by name."
  def list_skills, do: Repo.all(from s in Skill, order_by: fragment("? COLLATE NOCASE", s.name))

  def get_skill!(id), do: Repo.get!(Skill, id)

  @doc "Finds a skill by name, ignoring case."
  @spec get_skill_by_name(String.t()) :: Skill.t() | nil
  def get_skill_by_name(name) when is_binary(name) do
    normalized = name |> String.trim() |> String.downcase()
    Repo.one(from s in Skill, where: fragment("lower(?)", s.name) == ^normalized)
  end

  @doc "Creates a skill that is not in the imported graph."
  @spec create_custom_skill(map()) :: {:ok, Skill.t()} | {:error, Ecto.Changeset.t()}
  def create_custom_skill(attrs) do
    %Skill{}
    |> Skill.custom_changeset(attrs)
    |> Repo.insert()
  end

  @doc "Returns the skill with this name, creating a custom one if none exists."
  @spec find_or_create_skill(String.t()) :: {:ok, Skill.t()} | {:error, Ecto.Changeset.t()}
  def find_or_create_skill(name) do
    case get_skill_by_name(name) do
      %Skill{} = skill -> {:ok, skill}
      nil -> create_custom_skill(%{name: name})
    end
  end
end
