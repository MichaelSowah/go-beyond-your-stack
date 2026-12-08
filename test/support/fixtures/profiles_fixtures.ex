defmodule Pathfinder.ProfilesFixtures do
  @moduledoc "Test helpers for profiles. Names and data are fictional."

  alias Pathfinder.Profiles

  def profile_fixture(attrs \\ %{}) do
    {:ok, profile} =
      attrs
      |> Enum.into(%{name: "Ada Example", bio: "Mobile developer exploring backends."})
      |> Profiles.create_profile()

    profile
  end

  def profile_with_goal_fixture(goal_type, goal_target, attrs \\ %{}) do
    {:ok, profile} =
      attrs
      |> profile_fixture()
      |> Profiles.set_goal(%{goal_type: goal_type, goal_target: goal_target})

    profile
  end
end
