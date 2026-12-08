defmodule Pathfinder.Skills.Level do
  @moduledoc "Skill levels on a 1–5 scale, shared by profiles, goals and learning paths."

  @labels %{1 => "Novice", 2 => "Beginner", 3 => "Intermediate", 4 => "Advanced", 5 => "Expert"}

  @type t :: 1..5

  @doc "Lowest and highest valid level."
  def min, do: 1
  def max, do: 5

  @doc "Human label for a level; `0` means the skill is not in the profile yet."
  @spec label(0..5) :: String.t()
  def label(0), do: "None"
  def label(level) when is_map_key(@labels, level), do: Map.fetch!(@labels, level)

  @doc "`{label, value}` pairs for select inputs."
  def options, do: Enum.map(min()..max(), &{"#{&1} · #{label(&1)}", &1})
end
