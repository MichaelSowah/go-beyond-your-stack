defmodule Pathfinder.Coach.Result do
  @moduledoc """
  The outcome of a coach feature.

  `source` is `:agent` when the LLM answered and its answer passed validation,
  or `:fallback` when the rule-based result was used instead; `error` then says
  why, so the UI can be honest about it.
  """
  @enforce_keys [:source, :value]
  defstruct [:source, :value, :error]

  @type t :: %__MODULE__{source: :agent | :fallback, value: term(), error: term() | nil}
end
