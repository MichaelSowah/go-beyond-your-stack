# Turns a raw Claude Code session log (JSONL) into a cleaned copy for the submission.
#
#     mix run --no-start scripts/clean_session_log.exs RAW.jsonl OUT_DIR [NAME]
#
# Writes OUT_DIR/NAME.jsonl (one message per line) and OUT_DIR/NAME.md (readable transcript).
#
# What it keeps: the user's prompts, the agent's replies, and each tool call with a shortened result.
# What it drops: harness metadata (account and organization ids, request ids, classifier data),
# injected <system-reminder> context, the model's thinking, images, and the results of any tool
# call that read a personal account page (the browser extension, or any proxify.io page) or that
# read the session log itself.
#
# What it redacts, everywhere: the home directory, the local user name, the git author's name and
# email, the host name, and any extra terms in REDACT_TERMS (comma-separated). None of these are
# written in this file: they are read from the machine, so the script holds no personal data.
#
# DROP_MESSAGES (comma-separated timestamps) replaces whole messages with a note, for replies that
# summarise personal pages.

defmodule SessionLogCleaner do
  @result_limit 1_500
  @input_limit 1_500

  def run([raw, out_dir | rest]) do
    session_id = Path.basename(raw, ".jsonl")
    name = List.first(rest) || session_id
    terms = redaction_terms() ++ [uuid_term(session_id)]

    dropped =
      "DROP_MESSAGES" |> System.get_env("") |> String.split(",", trim: true) |> MapSet.new()

    messages =
      raw
      |> File.stream!()
      |> Stream.map(&Jason.decode!/1)
      |> Enum.reduce({[], MapSet.new()}, &collect/2)
      |> then(fn {acc, _hidden_ids} -> Enum.reverse(acc) end)
      |> Enum.map(&drop_if_listed(&1, dropped))
      |> Enum.map(&redact(&1, terms))

    File.mkdir_p!(out_dir)

    File.write!(
      Path.join(out_dir, name <> ".jsonl"),
      Enum.map_join(messages, "\n", &Jason.encode!/1) <> "\n"
    )

    File.write!(Path.join(out_dir, name <> ".md"), to_markdown(name, messages))
    IO.puts("Wrote #{length(messages)} messages to #{out_dir}/#{name}.{jsonl,md}")
  end

  def run(_args) do
    IO.puts(
      :stderr,
      "usage: mix run --no-start scripts/clean_session_log.exs RAW.jsonl OUT_DIR [NAME]"
    )

    System.halt(1)
  end

  # Builds the message list. The accumulator also carries the ids of tool calls whose results must
  # be hidden, because a result arrives in a later entry than the call that produced it.
  defp collect(%{"type" => role, "message" => %{"content" => content}} = entry, {acc, hidden})
       when role in ["user", "assistant"] do
    if entry["isMeta"] do
      {acc, hidden}
    else
      {blocks, hidden} = content |> List.wrap() |> Enum.flat_map_reduce(hidden, &block/2)

      case blocks do
        [] ->
          {acc, hidden}

        _ ->
          {[%{"role" => role, "timestamp" => entry["timestamp"], "content" => blocks} | acc],
           hidden}
      end
    end
  end

  defp collect(_entry, state), do: state

  defp drop_if_listed(%{"timestamp" => ts} = message, dropped) do
    if MapSet.member?(dropped, ts),
      do: %{
        message
        | "content" => [
            %{"type" => "text", "text" => "[removed: summary of the author's personal profile]"}
          ]
      },
      else: message
  end

  defp block(text, hidden) when is_binary(text),
    do: block(%{"type" => "text", "text" => text}, hidden)

  defp block(%{"type" => "text", "text" => text}, hidden) do
    case strip_reminders(text) do
      "" -> {[], hidden}
      text -> {[%{"type" => "text", "text" => text}], hidden}
    end
  end

  defp block(%{"type" => "tool_use", "id" => id, "name" => name, "input" => input}, hidden) do
    hidden = if personal_page?(name, input), do: MapSet.put(hidden, id), else: hidden
    {[%{"type" => "tool_use", "name" => name, "input" => shorten_input(input)}], hidden}
  end

  defp block(%{"type" => "tool_result", "tool_use_id" => id} = result, hidden) do
    text =
      if MapSet.member?(hidden, id),
        do: "[removed: personal page content, or output from reading the session log itself]",
        else:
          result
          |> Map.get("content")
          |> result_text()
          |> strip_reminders()
          |> truncate(@result_limit)

    {[%{"type" => "tool_result", "text" => text}], hidden}
  end

  defp block(%{"type" => "image"}, hidden),
    do: {[%{"type" => "text", "text" => "[image removed]"}], hidden}

  defp block(_thinking_or_other, hidden), do: {[], hidden}

  defp personal_page?("mcp__claude-in-chrome__" <> _, _input), do: true

  # Commands that read the session log print parts of the raw log back, so their output is hidden too.
  defp personal_page?(_name, input) do
    json = Jason.encode!(input)

    Enum.any?(
      ["proxify.io", "/.claude/projects/", "session-1.jsonl"],
      &String.contains?(json, &1)
    )
  end

  defp result_text(text) when is_binary(text), do: text

  defp result_text(parts) when is_list(parts) do
    Enum.map_join(parts, "\n", fn
      %{"type" => "text", "text" => text} -> text
      %{"type" => "image"} -> "[image removed]"
      _ -> ""
    end)
  end

  defp result_text(_), do: ""

  defp shorten_input(input) do
    Map.new(input, fn
      {key, value} when is_binary(value) -> {key, truncate(value, @input_limit)}
      pair -> pair
    end)
  end

  defp strip_reminders(text) do
    text
    |> String.replace(~r/<system-reminder>.*?<\/system-reminder>/s, "")
    |> String.trim()
  end

  defp truncate(text, limit) do
    if String.length(text) > limit,
      do: String.slice(text, 0, limit) <> "\n[… shortened]",
      else: text
  end

  # Redaction runs on the encoded JSON of each message, so it reaches every string field.
  defp redact(message, terms) do
    message
    |> Jason.encode!()
    |> then(fn json ->
      Enum.reduce(terms, json, fn {pattern, with}, acc -> String.replace(acc, pattern, with) end)
    end)
    |> Jason.decode!()
  end

  # UUIDs in paths and tool output can be account or workspace ids; only the session's own id stays.
  defp uuid_term(session_id) do
    {~r/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i,
     fn uuid -> if uuid == session_id, do: uuid, else: "[id]" end}
  end

  # Longest literal terms first, so a home path is replaced before the user name inside it.
  defp redaction_terms do
    {:ok, host} = :inet.gethostname()
    email = git_config("user.email")
    name_parts = "user.name" |> git_config() |> String.split(~r/\s+/, trim: true)

    extra =
      "REDACT_TERMS"
      |> System.get_env("")
      |> String.split(",", trim: true)
      |> Enum.map(&String.trim/1)

    literal =
      [{System.user_home!(), "~"}, {email, "[email]"}, {to_string(host), "[host]"}]
      |> Enum.reject(fn {term, _} -> term in [nil, ""] end)
      |> Enum.map(fn {term, with} -> {Regex.compile!(Regex.escape(term), "i"), with} end)

    words =
      [System.get_env("USER") | name_parts ++ extra]
      |> Enum.reject(&(&1 in [nil, ""] or String.length(&1) < 3))
      |> Enum.uniq()
      |> Enum.sort_by(&(-String.length(&1)))
      |> Enum.map(&{Regex.compile!(Regex.escape(&1), "iu"), "[redacted]"})

    literal ++ words
  end

  defp git_config(key) do
    case System.cmd("git", ["config", key], stderr_to_stdout: true) do
      {value, 0} -> String.trim(value)
      _ -> ""
    end
  end

  defp to_markdown(name, messages) do
    body =
      Enum.map_join(messages, "\n\n", fn %{"role" => role, "timestamp" => ts, "content" => blocks} ->
        "### #{role} · #{ts}\n\n" <> Enum.map_join(blocks, "\n\n", &markdown_block/1)
      end)

    "# Session log: #{name}\n\nCleaned with `scripts/clean_session_log.exs`.\n\n" <> body <> "\n"
  end

  defp markdown_block(%{"type" => "text", "text" => text}), do: text

  defp markdown_block(%{"type" => "tool_use", "name" => name, "input" => input}),
    do: "**Tool call:** `#{name}`\n\n```json\n#{Jason.encode!(input, pretty: true)}\n```"

  defp markdown_block(%{"type" => "tool_result", "text" => text}),
    do:
      "<details><summary>Result</summary>\n\n```\n#{String.replace(text, "```", "ˋˋˋ")}\n```\n\n</details>"
end

SessionLogCleaner.run(System.argv())
