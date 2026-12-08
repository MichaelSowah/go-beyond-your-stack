# Imports the challenge's skill graph. Safe to run more than once.
#
#     mix run priv/repo/seeds.exs
{:ok, count} = Pathfinder.Skills.import_graph()
IO.puts("Skill graph: #{count} new skills imported")
