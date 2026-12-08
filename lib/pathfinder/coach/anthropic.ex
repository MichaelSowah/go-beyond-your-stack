defmodule Pathfinder.Coach.Anthropic do
  @moduledoc """
  Minimal client for the Claude Messages API, using Req (there is no official
  Elixir SDK).

  Every call asks for JSON matching a schema (structured outputs), so a
  successful reply always decodes into a map. Anything else becomes a tagged
  `{:error, reason}` that the coach turns into a rule-based fallback:

    * transient failures (429, 5xx, 529, transport errors) are retried twice
      with exponential backoff, honouring `retry-after`
    * a refusal or a reply cut off at `max_tokens` is an error, never partial data
    * the API key is read from config at call time and never logged
  """
  @url "https://api.anthropic.com/v1/messages"
  @api_version "2026-10-21"
  # Server-side fallbacks: if a safety classifier declines, the API retries on a
  # fallback model inside the same call instead of returning a refusal.
  @fallback_beta "server-side-fallback-2026-07-01"
  @retry_statuses [408, 429, 500, 502, 503, 504, 529]

  @type error ::
          :not_configured
          | :refused
          | :truncated
          | :invalid_json
          | :empty_reply
          | :unauthorized
          | :rate_limited
          | {:api_error, pos_integer()}
          | {:http_error, pos_integer(), String.t() | nil}
          | {:transport, String.t()}

  @doc """
  Sends one system prompt and one user message and returns the JSON object the
  model produced.

  Options: `:effort` (`"low"` by default) and `:max_tokens`.
  """
  @spec complete_json(String.t(), String.t(), map(), keyword()) ::
          {:ok, map()} | {:error, error()}
  def complete_json(system, prompt, schema, opts \\ []) do
    config = Application.get_env(:pathfinder, Pathfinder.Coach, [])

    with {:ok, api_key} <- fetch_api_key(config) do
      body = %{
        model: Keyword.fetch!(config, :model),
        max_tokens: Keyword.get(opts, :max_tokens, 16_000),
        system: system,
        messages: [%{role: "user", content: prompt}],
        output_config: %{
          effort: Keyword.get(opts, :effort, "low"),
          format: %{type: "json_schema", schema: schema}
        },
        fallbacks: "default"
      }

      [
        url: @url,
        json: body,
        headers: [
          {"x-api-key", api_key},
          {"anthropic-version", @api_version},
          {"anthropic-beta", @fallback_beta}
        ],
        receive_timeout: Keyword.get(config, :receive_timeout, 40_000),
        retry: &retry?/2,
        max_retries: 2,
        retry_log_level: :warning
      ]
      |> Keyword.merge(Keyword.get(config, :req_options, []))
      |> Req.post()
      |> handle_response()
    end
  end

  defp fetch_api_key(config) do
    case Keyword.get(config, :api_key) do
      key when is_binary(key) and key != "" -> {:ok, key}
      _ -> {:error, :not_configured}
    end
  end

  @doc false
  def retry?(_request, %Req.Response{status: status}), do: status in @retry_statuses
  def retry?(_request, %Req.TransportError{}), do: true
  def retry?(_request, _other), do: false

  defp handle_response({:ok, %Req.Response{status: 200, body: %{"stop_reason" => "refusal"}}}),
    do: {:error, :refused}

  defp handle_response({:ok, %Req.Response{status: 200, body: %{"stop_reason" => "max_tokens"}}}),
    do: {:error, :truncated}

  defp handle_response({:ok, %Req.Response{status: 200, body: %{"content" => content}}})
       when is_list(content) do
    case Enum.find(content, &match?(%{"type" => "text"}, &1)) do
      %{"text" => text} -> decode_object(text)
      nil -> {:error, :empty_reply}
    end
  end

  defp handle_response({:ok, %Req.Response{status: 200}}), do: {:error, :empty_reply}
  defp handle_response({:ok, %Req.Response{status: 401}}), do: {:error, :unauthorized}
  defp handle_response({:ok, %Req.Response{status: 429}}), do: {:error, :rate_limited}

  defp handle_response({:ok, %Req.Response{status: status}}) when status >= 500,
    do: {:error, {:api_error, status}}

  defp handle_response({:ok, %Req.Response{status: status, body: body}}),
    do: {:error, {:http_error, status, error_type(body)}}

  defp handle_response({:error, exception}),
    do: {:error, {:transport, Exception.message(exception)}}

  defp decode_object(text) do
    case JSON.decode(text) do
      {:ok, %{} = object} -> {:ok, object}
      _ -> {:error, :invalid_json}
    end
  end

  defp error_type(%{"error" => %{"type" => type}}), do: type
  defp error_type(_body), do: nil
end
