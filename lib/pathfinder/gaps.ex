defmodule Pathfinder.Gaps do
  @moduledoc """
  Gap analysis: which skills a profile's goal requires, and which of those are missing.

  Requirements are stored per profile so the user can add or remove skills. When
  the goal changes, goal-derived requirements are recomputed, while skills the
  user added (`:manual`) or removed (`excluded`) are kept as they are.
  """
  import Ecto.Query, warn: false

  alias Pathfinder.{Goals, Profiles, Repo, Skills}
  alias Pathfinder.Gaps.{Analysis, Item, Requirement}
  alias Pathfinder.Profiles.Profile

  @derived_sources [:goal, :prerequisite]

  @doc "Recomputes the requirements from the profile's goal and returns the gap."
  @spec analyze(Profile.t()) :: {:ok, [Item.t()]} | {:error, term()}
  def analyze(%Profile{} = profile) do
    with {:ok, _requirements} <- refresh_requirements(profile) do
      {:ok, gap(profile)}
    end
  end

  @doc """
  Replaces the goal-derived requirements with those of the current goal.

  A stack goal naming a skill the graph lacks (such as "Elixir") creates it as
  a custom skill.
  """
  @spec refresh_requirements(Profile.t()) :: {:ok, [Requirement.t()]} | {:error, term()}
  def refresh_requirements(%Profile{goal_type: nil}), do: {:error, :no_goal}

  def refresh_requirements(%Profile{} = profile) do
    with :ok <- ensure_stack_skill(profile),
         {:ok, required} <-
           Goals.required_skills(profile.goal_type, profile.goal_target, Skills.graph()) do
      replace_derived(profile, required)
    end
  end

  defp ensure_stack_skill(%Profile{goal_type: :stack, goal_target: name}) do
    case Skills.find_or_create_skill(name) do
      {:ok, _skill} -> :ok
      {:error, changeset} -> {:error, changeset}
    end
  end

  defp ensure_stack_skill(_profile), do: :ok

  @doc """
  Replaces this profile's `:goal`/`:prerequisite` requirements with `required`,
  keeping `:manual` and `:agent` rows and each skill's `excluded` flag.
  """
  @spec replace_derived(Profile.t(), [map()], [atom()]) ::
          {:ok, [Requirement.t()]} | {:error, term()}
  def replace_derived(%Profile{id: profile_id} = profile, required, sources \\ @derived_sources) do
    Repo.transact(fn ->
      existing = Map.new(list_requirements(profile), &{&1.skill_id, &1})
      required_ids = MapSet.new(required, & &1.skill_id)

      {_count, _} =
        Repo.delete_all(
          from r in Requirement,
            where:
              r.profile_id == ^profile_id and r.source in ^sources and
                r.skill_id not in ^MapSet.to_list(required_ids)
        )

      required
      |> Enum.with_index(1)
      |> Enum.reduce_while(:ok, fn {attrs, position}, :ok ->
        case upsert_derived(existing[attrs.skill_id], profile_id, attrs, position) do
          {:ok, _} -> {:cont, :ok}
          {:error, changeset} -> {:halt, {:error, changeset}}
        end
      end)
      |> case do
        :ok -> {:ok, list_requirements(profile)}
        error -> error
      end
    end)
  end

  # A skill the user added by hand keeps its source and level; everything else
  # follows the goal. `excluded` is never touched here.
  defp upsert_derived(%Requirement{source: source} = requirement, _profile_id, _attrs, _position)
       when source in [:manual, :agent],
       do: {:ok, requirement}

  defp upsert_derived(existing, profile_id, attrs, position) do
    (existing || %Requirement{profile_id: profile_id})
    |> Requirement.changeset(Map.put(attrs, :position, position))
    |> Repo.insert_or_update()
  end

  @doc "All requirements of a profile, including excluded ones, in priority order."
  @spec list_requirements(Profile.t()) :: [Requirement.t()]
  def list_requirements(%Profile{id: profile_id}) do
    Repo.all(
      from r in Requirement,
        where: r.profile_id == ^profile_id,
        order_by: [asc: r.position, asc: r.id],
        preload: :skill
    )
  end

  @doc "The skills the profile is missing for its goal, prerequisites first."
  @spec gap(Profile.t()) :: [Item.t()]
  def gap(%Profile{id: profile_id} = profile) do
    Analysis.gap(list_requirements(profile), Profiles.skill_levels(profile_id), Skills.graph())
  end

  @doc """
  Adds a skill to the goal by hand. If it was removed before, it is restored at
  the new level.
  """
  @spec add_requirement(Profile.t(), integer(), 1..5, :manual | :agent) ::
          {:ok, Requirement.t()} | {:error, Ecto.Changeset.t()}
  def add_requirement(
        %Profile{id: profile_id} = profile,
        skill_id,
        target_level,
        source \\ :manual
      ) do
    case Repo.get_by(Requirement, profile_id: profile_id, skill_id: skill_id) do
      nil ->
        %Requirement{profile_id: profile_id}
        |> Requirement.changeset(%{
          skill_id: skill_id,
          target_level: target_level,
          source: source,
          position: next_position(profile)
        })
        |> Repo.insert()

      %Requirement{} = requirement ->
        requirement
        |> Requirement.changeset(%{target_level: target_level, excluded: false})
        |> Repo.update()
    end
  end

  @doc "Removes a skill from the goal; it stays listed as excluded so it can be restored."
  @spec exclude_requirement(Profile.t(), integer()) :: {:ok, Requirement.t()} | {:error, term()}
  def exclude_requirement(profile, skill_id), do: set_excluded(profile, skill_id, true)

  @doc "Restores a skill the user removed from the goal."
  @spec restore_requirement(Profile.t(), integer()) :: {:ok, Requirement.t()} | {:error, term()}
  def restore_requirement(profile, skill_id), do: set_excluded(profile, skill_id, false)

  defp set_excluded(%Profile{id: profile_id}, skill_id, excluded) do
    case Repo.get_by(Requirement, profile_id: profile_id, skill_id: skill_id) do
      nil -> {:error, :not_found}
      requirement -> requirement |> Requirement.changeset(%{excluded: excluded}) |> Repo.update()
    end
  end

  defp next_position(%Profile{id: profile_id}) do
    Repo.one(from r in Requirement, where: r.profile_id == ^profile_id, select: max(r.position))
    |> Kernel.||(0)
    |> Kernel.+(1)
  end
end
