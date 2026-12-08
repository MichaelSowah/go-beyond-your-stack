defmodule Pathfinder.CoachStub do
  @moduledoc """
  Test helpers that stand in for the Claude API through `Req.Test`, so the real
  HTTP client code (headers, decoding, error handling) runs in tests.
  """
  alias Pathfinder.Coach.Anthropic

  @doc "Every coach call answers with this JSON object."
  def reply_with(object) do
    Req.Test.stub(Anthropic, fn conn -> Req.Test.json(conn, message(object)) end)
  end

  @doc "Every coach call gets this HTTP status and error body."
  def fail_with(status, type \\ "api_error") do
    Req.Test.stub(Anthropic, fn conn ->
      conn
      |> Plug.Conn.put_status(status)
      |> Req.Test.json(%{"type" => "error", "error" => %{"type" => type, "message" => "stubbed"}})
    end)
  end

  @doc "Every coach call fails at the transport level, like a timeout."
  def time_out do
    Req.Test.stub(Anthropic, fn conn -> Req.Test.transport_error(conn, :timeout) end)
  end

  @doc "Fails the test if the coach makes any HTTP call."
  def forbid_calls do
    Req.Test.stub(Anthropic, fn _conn -> raise "the coach should not call the API here" end)
  end

  @doc "A Messages API response whose text block is `object` as JSON."
  def message(object, stop_reason \\ "end_turn") do
    %{
      "id" => "msg_test",
      "type" => "message",
      "role" => "assistant",
      "model" => "claude-opus-5-5",
      "stop_reason" => stop_reason,
      "content" => [%{"type" => "text", "text" => JSON.encode!(object)}]
    }
  end
end
