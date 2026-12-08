defmodule Pathfinder.ProfilesTest do
  use Pathfinder.DataCase

  import Pathfinder.{ProfilesFixtures, SkillsFixtures}

  alias Pathfinder.Profiles

  setup do
    import_graph_fixture()
    %{profile: profile_fixture()}
  end

  test "create_profile/1 requires a name" do
    assert {:error, changeset} = Profiles.create_profile(%{name: ""})
    assert "can't be blank" in errors_on(changeset).name
  end

  test "set_goal/2 validates the goal type and target", %{profile: profile} do
    assert {:error, changeset} =
             Profiles.set_goal(profile, %{goal_type: "astronaut", goal_target: ""})

    assert "is invalid" in errors_on(changeset).goal_type
    assert "can't be blank" in errors_on(changeset).goal_target

    assert {:ok, %{goal_type: :stack, goal_target: "Elixir"}} =
             Profiles.set_goal(profile, %{goal_type: "stack", goal_target: " Elixir "})
  end

  describe "skills" do
    test "put_skill/2 adds a skill and then updates it", %{profile: profile} do
      js = skill_id("JavaScript")

      assert {:ok, _} = Profiles.put_skill(profile, %{skill_id: js, level: 3, years: 5})

      assert {:ok, _} =
               Profiles.put_skill(profile, %{"skill_id" => js, "level" => "4", "years" => "5.5"})

      assert [%{level: 4, years: 5.5, skill: %{name: "JavaScript"}}] =
               Profiles.get_profile!(profile.id).skills
    end

    test "put_skill/2 rejects levels outside 1–5 and negative years", %{profile: profile} do
      assert {:error, changeset} =
               Profiles.put_skill(profile, %{skill_id: skill_id("CSS"), level: 6, years: -1})

      assert errors_on(changeset).level != []
      assert errors_on(changeset).years != []
    end

    test "raise_skill_level/3 adds a missing skill and never lowers a level", %{profile: profile} do
      css = skill_id("CSS")

      assert {:ok, %{level: 2}} = Profiles.raise_skill_level(profile.id, css, 2)
      assert {:ok, %{level: 4}} = Profiles.raise_skill_level(profile.id, css, 4)
      assert {:ok, %{level: 4}} = Profiles.raise_skill_level(profile.id, css, 3)
      assert Profiles.skill_levels(profile.id) == %{css => 4}
    end

    test "remove_skill/2 removes it", %{profile: profile} do
      css = skill_id("CSS")
      {:ok, _} = Profiles.put_skill(profile, %{skill_id: css, level: 2, years: 1})

      assert :ok = Profiles.remove_skill(profile, css)
      assert Profiles.skill_levels(profile.id) == %{}
    end
  end
end
