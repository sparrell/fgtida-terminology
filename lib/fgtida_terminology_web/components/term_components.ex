defmodule FgtidaTerminologyWeb.TermComponents do
  @moduledoc "Function components shared by the search and term pages."
  use Phoenix.Component

  alias FgtidaTerminology.Catalog
  alias FgtidaTerminologyWeb.Rst

  attr :entry, :map, required: true
  attr :catalog, :map, required: true
  attr :self, :string, required: true, doc: "slug of the term the entry belongs to"

  def entry_card(assigns) do
    e = assigns.entry
    bib = e.origin && assigns.catalog.bib[e.origin]

    assigns =
      assign(assigns,
        bib: bib,
        a5: Catalog.a5(assigns.catalog, e),
        legal: Catalog.legal(assigns.catalog, e),
        licence: Catalog.licence_of(assigns.catalog, e),
        replaced_by: e.superseded_by && Catalog.see_href(assigns.catalog, e.superseded_by),
        draft?: (bib && bib.draft?) || String.contains?(e.text, "[DRAFT]")
      )

    ~H"""
    <article id={@entry.id} class="entry card bg-base-100 border border-base-300 scroll-mt-20">
      <div class="card-body p-4 gap-2 [&_p]:grow-0">
        <div class="flex flex-wrap items-center gap-1.5 text-xs">
          <.origin_badge entry={@entry} bib={@bib} />
          <span
            :if={@entry.clause}
            class="badge badge-ghost badge-sm"
            title={"Clause: " <> @entry.clause}
          >{clause_label(@entry.clause)}</span>
          <span :if={@draft?} class="badge badge-warning badge-sm">draft source</span>
          <span :if={@entry.kind != "definition"} class="badge badge-outline badge-sm">{kind_label(
            @entry.kind
          )}</span>
          <span class={["badge badge-sm entry-status", status_class(@entry.status)]}>{@entry.status}</span>
          <a
            :if={@a5 != nil}
            href="/howto/filters#a5"
            class={[
              "badge badge-sm badge-outline a5",
              if(@a5, do: "badge-success", else: "opacity-60")
            ]}
            title="Whether ITU-T may already reference this source's body under Recommendation ITU-T A.5"
          >A.5: {if @a5, do: "yes", else: "no"}</a>
          <a
            :if={@legal}
            href="/howto/filters#legal"
            class="badge badge-sm badge-outline legal"
            title="This source is a law or regulation"
          >{Catalog.legal_label(@legal)}</a>
        </div>

        <p :if={@replaced_by} class="superseded-by text-sm">
          Superseded by <a href={@replaced_by} class="link">#{@entry.superseded_by}</a>
        </p>

        <p :if={@entry.text != ""} class="definition whitespace-pre-line leading-relaxed">
          {Rst.render(@entry.text, catalog: @catalog, self: @self, see: @entry.see)}
        </p>
        <p :if={@entry.text == "" and @entry.kind != "provision"} class="italic opacity-70">
          No definition given in the source.
        </p>
        <p :if={@entry.text == "" and @entry.kind == "provision"} class="italic opacity-70">
          Text not quoted; see the linked source.
        </p>

        <ul :if={@entry.source_notes != []} class="notes text-sm space-y-1 opacity-90">
          <li :for={n <- @entry.source_notes} class="whitespace-pre-line">
            {Rst.render(n, catalog: @catalog, self: @self, see: @entry.see)}
          </li>
        </ul>
        <ul
          :if={@entry.editor_notes != []}
          class="notes text-sm space-y-1 border-l-2 border-info pl-2"
        >
          <li :for={n <- @entry.editor_notes} class="whitespace-pre-line">
            <span class="font-semibold">Editor's note:</span> {Rst.render(strip_editor_marker(n),
              catalog: @catalog,
              self: @self,
              see: @entry.see
            )}
          </li>
        </ul>

        <p :if={@entry.citation} class="citation text-xs opacity-70">
          Source: {Rst.plain(@entry.citation, catalog: @catalog)}
        </p>

        <p :if={@licence} class="text-xs opacity-70">
          Licence: <a href={"/licences#" <> @licence.anchor} class="link licence">{@licence.name}</a>
        </p>

        <ul :if={@entry[:multilingual] not in [nil, []]} class="multilingual text-sm space-y-1">
          <li :for={m <- @entry.multilingual} :if={https?(m["link"])}>
            <span class="font-semibold">{language_name(m["lang"])}:</span>
            <a href={m["link"]} class="link" target="_blank" rel="noopener">{m["label"] ||
              "version in " <> language_name(m["lang"])}</a>
            <span class="text-xs opacity-70">({m["source"]}<span :if={is_binary(m["contributor"])}>, added by {m["contributor"]}</span>)</span>
          </li>
        </ul>

        <p :for={a <- @entry.attributions} class="attribution text-xs opacity-80">
          {attribution(a)}
        </p>
        <a href={"/terms/#{@self}##{@entry.id}"} class="text-xs link link-hover opacity-50 w-fit">#{@entry.id}</a>
      </div>
    </article>
    """
  end

  attr :entry, :map, required: true
  attr :bib, :map, default: nil

  defp origin_badge(assigns) do
    ~H"""
    <a
      :if={@bib}
      href={"/bibliography##{@bib.anchor}"}
      class="badge badge-primary badge-sm origin"
      title={plain_text(@bib.citation)}
    >
      [{@bib.key}]
    </a>
    <span :if={!@bib && @entry.origin in [nil, "new"]} class="badge badge-accent badge-sm origin">[new]</span>
    <span :if={!@bib && @entry.origin not in [nil, "new"]} class="badge badge-sm origin">[{@entry.origin}]</span>
    """
  end

  @doc ~S|The note text without its own leading "[Editor's Note]" or "Editor's note:", since the card adds that label.|
  def strip_editor_marker(n),
    do: String.replace(n, ~r/^\s*\[?\s*editor['’]s\s+note\s*\]?\s*:?\s*/iu, "")

  @doc "Citation text without RST inline markup, for attributes such as title."
  def plain_text(s) when is_binary(s), do: String.replace(s, ~r/\*\*|\*|``/, "")
  def plain_text(_), do: nil

  def attribution(a) when is_map(a) do
    [a["contributor"], a["organization"], a["contribution"]]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join(", ")
    |> then(fn s -> if a["date"], do: "#{s} (#{a["date"]})", else: s end)
  end

  def attribution(_), do: ""

  @languages %{
    "ar" => "Arabic",
    "es" => "Spanish",
    "fr" => "French",
    "ru" => "Russian",
    "zh" => "Chinese"
  }

  @doc "The English name of a language code used in `multilingual`."
  def https?(s) when is_binary(s), do: String.starts_with?(s, "https://")
  def https?(_), do: false

  def language_name(code), do: Map.get(@languages, code, to_string(code))

  defp clause_label(c) do
    if String.length(c) <= 12, do: "clause #{c}", else: String.slice(c, 0, 40) <> "…"
  end

  defp kind_label("provision"), do: "related provision"
  defp kind_label("undefined"), do: "no definition"
  defp kind_label(k), do: k

  defp status_class("fg"), do: "badge-success"
  defp status_class("wg0"), do: "badge-info"
  defp status_class("maintainer-approved"), do: "badge-warning"
  defp status_class("contributed"), do: "badge-neutral"
  defp status_class(_), do: "badge-error"

  @doc "The term heading line: display form plus abbreviation."
  attr :term, :map, required: true
  attr :link, :boolean, default: true

  def term_title(assigns) do
    ~H"""
    <a :if={@link} href={"/terms/#{@term.slug}"} class="link link-hover">{@term.term}</a><span :if={
      !@link
    }>{@term.term}</span><span
      :if={@term.abbreviation}
      class="opacity-60 font-normal"
    > ({@term.abbreviation})</span>
    """
  end

  def visible_count(t), do: length(Catalog.visible(t.entries))

  @doc "A small mark on a term heading: used by some scanned work product, or unused."
  attr :term, :map, required: true
  attr :catalog, :map, required: true

  def use_mark(assigns) do
    assigns = assign(assigns, used?: Catalog.used_by(assigns.catalog, assigns.term.slug) != [])

    ~H"""
    <span class={[
      "term-use badge badge-sm badge-ghost align-middle font-normal",
      !@used? && "opacity-70"
    ]}>{if @used?,
      do: "used",
      else: "unused"}</span>
    """
  end
end
