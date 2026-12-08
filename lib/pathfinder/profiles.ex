defmodule Pathfinder.Profiles do
  @moduledoc "Learner profiles: identity, current skills and goal."
  import Ecto.Query, warn: false

  alias Pathfinder.Repo
  alias Pathfinder.Profiles.{Profile, ProfileSkill}

  @doc "All profiles, newest first."
  def list_profiles, do: Repo.all(from p in Profile, order_by: [desc: p.inserted_at, desc: p.id])

  @doc "Gets a profile with its skills (and each skill's graph entry) preloaded."
  def get_profile!(id) do
    skills_query = from ps in ProfileSkill, order_by: [desc: ps.level, asc: ps.id]
    Profile |> Repo.get!(id) |> Repo.preload(skills: {skills_query, :skill})
  end

  def create_profile(attrs) do
    %Profile{}
    |> Profile.changeset(attrs)
    |> Repo.insert()
  end

  def update_profile(%Profile{} = profile, attrs) do
    profile
    |> Profile.changeset(attrs)
    |> Repo.update()
  end

  def change_profile(%Profile{} = profile, attrs \\ %{}), do: Profile.changeset(profile, attrs)

  @doc "Sets the goal. Call `Pathfinder.Gaps.analyze/1` afterwards to refresh the gap."
  def set_goal(%Profile{} = profile, attrs) do
    profile
    |> Profile.goal_changeset(attrs)
    |> Repo.update()
  end

  def change_goal(%Profile{} = profile, attrs \\ %{}), do: Profile.goal_changeset(profile, attrs)

  @doc "Adds a skill to the profile, or updates its level and years if it is already there."
  @spec put_skill(Profile.t(), map()) :: {:ok, ProfileSkill.t()} | {:error, Ecto.Changeset.t()}
  def put_skill(%Profile{id: profile_id}, attrs) do
    skill_id = attrs[:skill_id] || attrs["skill_id"]

    (get_profile_skill(profile_id, skill_id) || %ProfileSkill{profile_id: profile_id})
    |> ProfileSkill.changeset(attrs)
    |> Repo.insert_or_update()
  end

  @doc "Removes a skill from the profile. Removing a skill that is not there is a no-op."
  def remove_skill(%Profile{id: profile_id}, skill_id) do
    {_count, _} =
      Repo.delete_all(
        from ps in ProfileSkill, where: ps.profile_id == ^profile_id and ps.skill_id == ^skill_id
      )

    :ok
  end

  @doc """
  Raises a skill to at least `level`, adding it to the profile if needed.
  Never lowers a level: finishing an easier step must not undo a harder one.
  """
  @spec raise_skill_level(integer(), integer(), integer()) ::
          {:ok, ProfileSkill.t()} | {:error, Ecto.Changeset.t()}
  def raise_skill_level(profile_id, skill_id, level) do
    case get_profile_skill(profile_id, skill_id) do
      %ProfileSkill{level: current} = existing when current >= level ->
        {:ok, existing}

      existing ->
        (existing || %ProfileSkill{profile_id: profile_id})
        |> ProfileSkill.changeset(%{skill_id: skill_id, level: level})
        |> Repo.insert_or_update()
    end
  end

  @doc "`%{skill_id => level}` for a profile."
  @spec skill_levels(integer()) :: %{integer() => integer()}
  def skill_levels(profile_id) do
    from(ps in ProfileSkill, where: ps.profile_id == ^profile_id, select: {ps.skill_id, ps.level})
    |> Repo.all()
    |> Map.new()
  end

  defp get_profile_skill(_profile_id, nil), do: nil

  defp get_profile_skill(profile_id, skill_id),
    do: Repo.get_by(ProfileSkill, profile_id: profile_id, skill_id: skill_id)
end
