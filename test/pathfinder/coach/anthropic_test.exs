defmodule Pathfinder.Coach.AnthropicTest do
  use ExUnit.Case, async: true

  import Pathfinder.CoachStub

  alias Pathfinder.Coach.Anthropic

  @schema %{
    type: "object",
    additionalProperties: false,
    required: ["ok"],
    properties: %{ok: %{type: "boolean"}}
  }

  defp call, do: Anthropic.complete_json("system", "prompt", @schema)

  test "sends a structured-output request and decodes the JSON reply" do
    Req.Test.stub(Anthropic, fn conn ->
      assert ["test-key"] = Plug.Conn.get_req_header(conn, "x-api-key")
      assert ["2026-10-21"] = Plug.Conn.get_req_header(conn, "anthropic-version")
      {:ok, raw, conn} = Plug.Conn.read_body(conn)
      body = JSON.decode!(raw)

      assert body["model"] == "claude-opus-5-5"
      assert body["system"] == "system"
      assert body["fallbacks"] == "default"
      assert body["output_config"]["format"]["type"] == "json_schema"
      assert [%{"role" => "user", "content" => "prompt"}] = body["messages"]

      Req.Test.json(conn, message(%{"ok" => true}))
    end)

    assert call() == {:ok, %{"ok" => true}}
  end

  test "a refusal or a truncated reply is an error, never partial data" do
    Req.Test.stub(Anthropic, fn conn -> Req.Test.json(conn, message(%{}, "refusal")) end)
    assert call() == {:error, :refused}

    Req.Test.stub(Anthropic, fn conn -> Req.Test.json(conn, message(%{}, "max_tokens")) end)
    assert call() == {:error, :truncated}
  end

  test "text that is not a JSON object is rejected" do
    Req.Test.stub(Anthropic, fn conn ->
      Req.Test.json(conn, %{
        "stop_reason" => "end_turn",
        "content" => [%{"type" => "text", "text" => "sure!"}]
      })
    end)

    assert call() == {:error, :invalid_json}
  end

  test "HTTP and transport errors become tagged errors" do
    fail_with(401, "authentication_error")
    assert call() == {:error, :unauthorized}

    fail_with(429, "rate_limit_error")
    assert call() == {:error, :rate_limited}

    fail_with(529, "overloaded_error")
    assert call() == {:error, {:api_error, 529}}

    fail_with(400, "invalid_request_error")
    assert call() == {:error, {:http_error, 400, "invalid_request_error"}}

    time_out()
    assert {:error, {:transport, _message}} = call()
  end

  test "transient failures are retried, others are not" do
    for status <- [429, 500, 503, 529],
        do: assert(Anthropic.retry?(nil, %Req.Response{status: status}))

    for status <- [400, 401, 404],
        do: refute(Anthropic.retry?(nil, %Req.Response{status: status}))

    assert Anthropic.retry?(nil, %Req.TransportError{reason: :timeout})
  end
end
