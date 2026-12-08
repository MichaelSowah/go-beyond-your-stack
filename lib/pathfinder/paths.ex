defmodule Pathfinder.Paths do
  @moduledoc """
  Learning paths and progress.

  A path is rebuilt from the current gap whenever the goal, the requirements or
  the profile change. Finished steps are never touched by a rebuild; pending
  steps are added, removed or reordered, and the rebuild reports what changed.
  """
  import Ecto.Query, warn: false

  alias Pathfinder.{Gaps, Profiles, Repo}
  alias Pathfinder.Paths.{Planner, Step}
  alias Pathfinder.Profiles.Profile

  @type named_changes :: %{
          added: [String.t()],
          removed: [String.t()],
          moved: [String.t()],
          kept: [String.t()]
        }

  @doc "The steps of a profile's path, in order, with their skills."
  @spec list_steps(Profile.t() | integer()) :: [Step.t()]
  def list_steps(%Profile{id: profile_id}), do: list_steps(profile_id)

  def list_steps(profile_id) when is_integer(profile_id) do
    Repo.all(
      from s in Step,
        where: s.profile_id == ^profile_id,
        order_by: [asc: s.position, asc: s.id],
        preload: :skill
    )
  end

  def get_step!(id), do: Step |> Repo.get!(id) |> Repo.preload(:skill)

  @doc """
  Rebuilds the path from the current gap and returns the new steps plus the
  changes, by skill name.
  """
  @spec rebuild_path(Profile.t()) ::
          {:ok, %{steps: [Step.t()], changes: named_changes()}} | {:error, term()}
  def rebuild_path(%Profile{id: profile_id} = profile) do
    specs = profile |> Gaps.gap() |> Planner.plan()

    Repo.transact(fn ->
      {done, pending} = profile_id |> list_steps() |> Enum.split_with(&(&1.status == :done))
      changes = Planner.diff(Enum.map(pending, & &1.skill_id), Enum.map(specs, & &1.skill_id))

      with :ok <- delete_steps(pending, changes.removed),
           :ok <- renumber(done),
           :ok <- save_pending(profile_id, pending, specs, length(done)) do
        names =
          Map.new(pending, &{&1.skill_id, &1.skill.name})
          |> Map.merge(Map.new(specs, &{&1.skill_id, &1.name}))

        {:ok, %{steps: list_steps(profile_id), changes: name_changes(changes, names)}}
      end
    end)
  end

  defp delete_steps(pending, removed_ids) do
    ids = for step <- pending, step.skill_id in removed_ids, do: step.id
    {_count, _} = Repo.delete_all(from s in Step, where: s.id in ^ids)
    :ok
  end

  defp renumber(done) do
    done
    |> Enum.with_index(1)
    |> Enum.each(fn {step, position} ->
      if step.position != position,
        do: Repo.update!(Ecto.Changeset.change(step, position: position))
    end)
  end

  # Existing pending steps keep their content (which the coach may have written)
  # and only get a new position and level; new skills get a step from the spec.
  defp save_pending(profile_id, pending, specs, offset) do
    by_skill = Map.new(pending, &{&1.skill_id, &1})

    specs
    |> Enum.with_index(offset + 1)
    |> Enum.reduce_while(:ok, fn {spec, position}, :ok ->
      result =
        case Map.fetch(by_skill, spec.skill_id) do
          {:ok, step} ->
            step
            |> Step.changeset(%{
              position: position,
              target_level: spec.target_level,
              est_hours: spec.est_hours
            })
            |> Repo.update()

          :error ->
            %Step{profile_id: profile_id}
            |> Step.changeset(Map.put(spec, :position, position))
            |> Repo.insert()
        end

      case result do
        {:ok, _step} -> {:cont, :ok}
        {:error, changeset} -> {:halt, {:error, changeset}}
      end
    end)
  end

  defp name_changes(changes, names) do
    Map.new(changes, fn {kind, ids} -> {kind, Enum.map(ids, &Map.fetch!(names, &1))} end)
  end

  @doc "Saves the coach's rewrite of a step."
  @spec update_step_content(Step.t(), map()) :: {:ok, Step.t()} | {:error, Ecto.Changeset.t()}
  def update_step_content(%Step{} = step, attrs) do
    step
    |> Step.coach_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Marks a step done and raises the learner's skill to the step's level.
  Returns the completed step and the next pending step, if any.
  """
  @spec complete_step(Step.t()) ::
          {:ok, %{step: Step.t(), next: Step.t() | nil}} | {:error, term()}
  def complete_step(%Step{status: :done}), do: {:error, :already_done}

  def complete_step(%Step{} = step) do
    Repo.transact(fn ->
      with {:ok, step} <- step |> Step.complete_changeset() |> Repo.update(),
           {:ok, _skill} <-
             Profiles.raise_skill_level(step.profile_id, step.skill_id, step.target_level) do
        {:ok, %{step: step, next: next_step(step.profile_id)}}
      end
    end)
  end

  @doc "The first pending step of a profile's path, or `nil` when the path is finished."
  @spec next_step(integer()) :: Step.t() | nil
  def next_step(profile_id) do
    Repo.one(
      from s in Step,
        where: s.profile_id == ^profile_id and s.status == :pending,
        order_by: [asc: s.position, asc: s.id],
        limit: 1,
        preload: :skill
    )
  end

  @doc "Progress summary for a list of steps."
  @spec progress([Step.t()]) :: %{
          done: non_neg_integer(),
          total: non_neg_integer(),
          percent: 0..100,
          hours_left: non_neg_integer()
        }
  def progress(steps) do
    {done, pending} = Enum.split_with(steps, &(&1.status == :done))
    total = length(steps)

    %{
      done: length(done),
      total: total,
      percent: if(total == 0, do: 0, else: div(length(done) * 100, total)),
      hours_left: pending |> Enum.map(& &1.est_hours) |> Enum.sum()
    }
  end
end
