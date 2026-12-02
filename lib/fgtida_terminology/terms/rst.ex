defmodule FgtidaTerminology.Terms.Rst do
  @moduledoc """
  Parses the RST chapters of an FG-TIDA terminology contribution.

  `definitions/1` reads `02_definitions.rst`: each entry is
  `**term** [source]: text`, continued on following unindented lines, followed by
  indented note paragraphs. `references/1` reads `07_references.rst` in either form the
  contributions use: keyed (`[b-key]` then an indented citation) or bulleted by publisher.

  Nothing is guessed: every non-blank line is accounted for as an entry, a note, a heading,
  section prose, or returned in `:unparsed` with its line number.
  """

  @entry ~r/^\*\*(?<term>[^*]+)\*\* \[/

  def definitions(text) do
    lines = text |> String.split(["\r\n", "\n"]) |> Enum.with_index(1)

    state = %{
      entries: [],
      unparsed: [],
      prose: [],
      section: nil,
      cur: nil,
      mode: :preamble,
      para: nil
    }

    state =
      lines
      |> Enum.with_index()
      |> Enum.reduce(state, fn {{line, n}, i}, st ->
        next = Enum.at(lines, i + 1)
        step(line, n, next, st)
      end)
      |> flush()

    %{
      entries: Enum.reverse(state.entries),
      unparsed: Enum.reverse(state.unparsed),
      prose: Enum.reverse(state.prose)
    }
  end

  # A heading is a text line whose next line is an underline of = or -.
  defp heading?(line, {next, _}) do
    String.trim(line) != "" and Regex.match?(~r/^(=+|-+)\s*$/, next) and
      String.length(String.trim(next)) >= 3
  end

  defp heading?(_, _), do: false

  defp step(line, n, next, st) do
    cond do
      Regex.match?(~r/^(=+|-+)\s*$/, line) and st.mode == :heading_seen ->
        %{st | mode: :section}

      heading?(line, next) ->
        st = flush(st)
        %{st | section: String.trim(line), mode: :heading_seen}

      String.starts_with?(line, "..") ->
        st

      String.trim(line) == "" ->
        close_para(st)

      Regex.match?(@entry, line) ->
        st = flush(st)
        start_entry(line, n, st)

      String.starts_with?(line, "    ") and st.cur != nil ->
        add_note_line(st, String.trim(line))

      st.cur != nil and st.para == :text ->
        put_in(st.cur.text, st.cur.text <> " " <> String.trim(line))

      st.cur == nil ->
        %{st | prose: [{n, line} | st.prose]}

      true ->
        %{st | unparsed: [{n, line} | st.unparsed]}
    end
  end

  defp start_entry(line, n, st) do
    %{"term" => term} = Regex.named_captures(@entry, line)
    rest = String.replace_prefix(line, "**#{term}** [", "")

    case split_source(rest) do
      {:ok, source, text} ->
        entry = %{
          line: n,
          term: term,
          source: source,
          text: String.trim(text),
          notes: [],
          section: st.section
        }

        %{st | cur: entry, para: :text}

      :error ->
        %{st | unparsed: [{n, line} | st.unparsed], cur: nil, para: nil}
    end
  end

  # Source runs to the `]` that balances the opening `[`, then `:`.
  defp split_source(s), do: split_source(String.graphemes(s), 1, [])

  defp split_source(["]" | rest], 1, acc) do
    case rest do
      [":" | text] -> {:ok, acc |> Enum.reverse() |> Enum.join(), Enum.join(text)}
      _ -> :error
    end
  end

  defp split_source(["]" | rest], d, acc), do: split_source(rest, d - 1, ["]" | acc])
  defp split_source(["[" | rest], d, acc), do: split_source(rest, d + 1, ["[" | acc])
  defp split_source([c | rest], d, acc), do: split_source(rest, d, [c | acc])
  defp split_source([], _, _), do: :error

  defp add_note_line(%{para: :note} = st, text) do
    [last | rest] = st.cur.notes
    put_in(st.cur.notes, [last <> " " <> text | rest])
  end

  defp add_note_line(st, text),
    do: %{st | cur: %{st.cur | notes: [text | st.cur.notes]}, para: :note}

  defp close_para(st), do: %{st | para: nil}

  defp flush(%{cur: nil} = st), do: st

  defp flush(st) do
    e = %{st.cur | notes: Enum.reverse(st.cur.notes)}
    %{st | entries: [e | st.entries], cur: nil, para: nil}
  end

  @doc "Parse a bibliography chapter. Returns `%{keyed: [...], bullets: [...], unparsed: [...]}`."
  def references(text) do
    lines = text |> String.split(["\r\n", "\n"]) |> Enum.with_index(1)

    {keyed, bullets, unparsed, cur, _section} =
      Enum.reduce(lines, {[], [], [], nil, nil}, fn {line, n}, {k, b, u, cur, sec} ->
        cond do
          m = Regex.run(~r/^\[(b-[^\]]+)\]\s*$/, line) ->
            {push(k, cur), b, u, %{key: Enum.at(m, 1), lines: [], line: n}, sec}

          String.starts_with?(line, "    ") and cur != nil ->
            {k, b, u, %{cur | lines: cur.lines ++ [String.trim(line)]}, sec}

          m = Regex.run(~r/^\* (.+)$/, line) ->
            {push(k, cur), [%{text: Enum.at(m, 1), section: sec, line: n} | b], u, nil, sec}

          Regex.match?(~r/^(=+|-+)\s*$/, line) or String.trim(line) == "" or
              String.starts_with?(line, "..") ->
            {k, b, u, cur, sec}

          true ->
            # A line followed by an underline is a section heading; other prose is kept as unparsed-prose.
            {push(k, cur), b, [{n, line} | u], nil, String.trim(line)}
        end
      end)

    keyed = push(keyed, cur) |> Enum.reverse() |> Enum.map(&keyed_entry/1)
    %{keyed: keyed, bullets: Enum.reverse(bullets), headings_and_prose: Enum.reverse(unparsed)}
  end

  defp push(list, nil), do: list
  defp push(list, cur), do: [cur | list]

  defp keyed_entry(%{key: key, lines: lines, line: n}) do
    {urls, text} = Enum.split_with(lines, &String.starts_with?(&1, "http"))
    citation = text |> Enum.join(" ") |> String.trim() |> String.trim_trailing(",")
    %{key: key, citation: citation, url: List.first(urls), line: n}
  end
end
