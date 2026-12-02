defmodule FgtidaTerminologyWeb.Rst do
  @moduledoc """
  Renders the RST inline markup used inside text fields to safe HTML.

  Handled: `**strong**`, `*emphasis*`, ` ``literal`` `, `[b-key]` bibliography
  references, external hyperlinks (`` `text <url>`__ ``, linked only for http and https)
  and `:ref:` roles (shown as their text). Every piece of input text is HTML-escaped before it is placed, so markup
  in the data can never become a tag. Plain text runs also get term cross-links
  (`FgtidaTerminology.Catalog` builds the phrase index, longest phrase first); a
  mention of the term being rendered stays plain text.
  """

  alias FgtidaTerminology.Catalog
  import Phoenix.HTML, only: [html_escape: 1]

  @inline ~r/(:ref:`[^`\n]+`)|(`[^`\n]+?\s<[^>\s]+>`__?)|(\*\*[^*\n]+\*\*)|(``[^`\n]+``)|(\*[^*\s][^*\n]*?\*)|(\[b-[^\]\n]+\])/u

  @doc """
  Render `text`. Options: `:catalog` (for links; without it nothing is linked),
  `:self` (the slug of the term being rendered), `:see` (an entry's see overrides).
  """
  def render(text, opts \\ []) when is_binary(text) do
    c = opts[:catalog]
    ctx = if opts[:links] == false, do: nil, else: link_ctx(c, opts[:self], opts[:see] || %{})

    @inline
    |> Regex.split(text, include_captures: true, trim: false)
    |> Enum.with_index()
    |> Enum.map(fn
      {s, i} when rem(i, 2) == 1 -> segment(s, c, ctx)
      {s, _} -> link_text(s, c, ctx)
    end)
    |> then(&{:safe, &1})
  end

  @doc "Render markup and bibliography links, without term cross-links."
  def plain(text, opts \\ []), do: render(text, Keyword.put(opts, :links, false))

  defp segment(":ref:" <> rest, _c, _ctx) do
    inner = String.trim(rest, "`")

    case Regex.run(~r/^(.+?)\s<[^>]+>$/s, inner) do
      [_, text] -> esc(text)
      _ -> esc(inner)
    end
  end

  defp segment("`" <> rest = s, c, ctx) when binary_part(rest, 0, 1) != "`" do
    case Regex.run(~r/^(.+?)\s<([^>\s]+)>`__?$/s, rest) do
      [_, text, url] ->
        if Regex.match?(~r/^https?:\/\//i, url),
          do: [
            ~s(<a class="extlink" href="),
            esc(url),
            ~s(" rel="noopener noreferrer">),
            esc(text),
            "</a>"
          ],
          else: esc(text)

      _ ->
        link_text(s, c, ctx)
    end
  end

  defp segment("**" <> rest = s, c, ctx) do
    if String.ends_with?(rest, "**") and byte_size(rest) > 2,
      do: ["<strong>", link_text(String.slice(rest, 0..-3//1), c, ctx), "</strong>"],
      else: link_text(s, c, ctx)
  end

  defp segment("``" <> rest = s, c, ctx) do
    if String.ends_with?(rest, "``") and byte_size(rest) > 2,
      do: ["<code>", esc(String.slice(rest, 0..-3//1)), "</code>"],
      else: link_text(s, c, ctx)
  end

  defp segment("[b-" <> _ = s, c, ctx) do
    key = String.slice(s, 1..-2//1)

    case c && c.bib[key] do
      nil -> link_text(s, c, ctx)
      b -> [~s(<a class="bibref" href="/bibliography#), b.anchor, ~s(">), esc(s), "</a>"]
    end
  end

  defp segment("*" <> rest = s, c, ctx) do
    if String.ends_with?(rest, "*") and byte_size(rest) > 1,
      do: ["<em>", link_text(String.slice(rest, 0..-2//1), c, ctx), "</em>"],
      else: link_text(s, c, ctx)
  end

  defp segment(s, c, ctx), do: link_text(s, c, ctx)

  # ---------- cross-links

  defp link_ctx(nil, _self, _see), do: nil

  defp link_ctx(%Catalog{} = c, self, see) when map_size(see) == 0 do
    %{regex: c.link_regex, targets: c.link_targets, self: self}
  end

  defp link_ctx(%Catalog{} = c, self, see) do
    overrides =
      for {phrase, target} <- see,
          is_binary(phrase),
          href = Catalog.see_href(c, target),
          into: %{},
          do: {String.downcase(phrase), %{slug: nil, href: href}}

    targets = Map.merge(c.link_targets, overrides)
    %{regex: Catalog.phrase_regex(Map.keys(targets)), targets: targets, self: self}
  end

  defp link_text(s, _c, nil), do: esc(s)
  defp link_text(s, _c, %{regex: nil}), do: esc(s)

  defp link_text(s, _c, %{regex: re, targets: targets, self: self}) do
    re
    |> Regex.split(s, include_captures: true, trim: false)
    |> Enum.with_index()
    |> Enum.map(fn
      {part, i} when rem(i, 2) == 0 ->
        esc(part)

      {part, _} ->
        case Catalog.target_for(targets, part) do
          %{slug: ^self} when not is_nil(self) -> esc(part)
          %{href: href} -> [~s(<a class="termlink" href="), esc(href), ~s(">), esc(part), "</a>"]
          nil -> esc(part)
        end
    end)
  end

  defp esc(s), do: s |> html_escape() |> Phoenix.HTML.safe_to_string()
end
