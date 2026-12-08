defmodule FgtidaTerminologyWeb.TermHTML do
  use FgtidaTerminologyWeb, :html

  alias FgtidaTerminology.Catalog
  alias FgtidaTerminologyWeb.Rst
  import FgtidaTerminologyWeb.TermComponents

  def show(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <p class="text-sm"><a href="/search" class="link">← Search</a></p>
      <h1 class="text-3xl font-bold"><.term_title term={@term} link={false} /></h1>
      <p class="text-sm opacity-70">
        {length(@visible)} {if length(@visible) == 1, do: "entry", else: "entries"} in the default view
      </p>
      <p id="term-use" class="text-sm">
        <span :if={@used_by == []}>Unused</span>
        <span :if={@used_by != []}>
          Used in
          <span :for={{wp, i} <- Enum.with_index(@used_by)}><span :if={i > 0}>, </span><a
            href={"/search?used_in=#{wp.id}"}
            class="link"
          >{wp.title}</a></span>
        </span>
      </p>
      <div class="grid gap-3 md:grid-cols-2">
        <.entry_card :for={e <- @visible} entry={e} catalog={@catalog} self={@term.slug} />
      </div>
      <details :if={@hidden != []} id="hidden-entries" class="border border-base-300 rounded-box p-3">
        <summary class="cursor-pointer text-sm">
          Rejected, withdrawn or superseded ({length(@hidden)})
        </summary>
        <div class="grid gap-3 md:grid-cols-2 mt-3">
          <.entry_card :for={e <- @hidden} entry={e} catalog={@catalog} self={@term.slug} />
        </div>
      </details>
    </Layouts.app>
    """
  end

  def licences(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-3xl font-bold">Licences</h1>
      <p class="text-sm opacity-70">
        The licence each source body gives its text. Once a body's licence is recorded here,
        every candidate definition from that body shows it.
      </p>
      <p :if={@catalog.licence_list == []} class="opacity-70">No licence is recorded yet.</p>
      <ol class="space-y-3">
        <li
          :for={l <- @catalog.licence_list}
          id={l.anchor}
          class="licence-entry scroll-mt-20 border-b border-base-300 pb-3"
        >
          <p class="font-semibold">{l.name}</p>
          <p :if={l.allows}>{l.allows}</p>
          <p :if={safe_url(l.url)} class="text-sm break-all">
            <a href={safe_url(l.url)} class="link" rel="noopener noreferrer" target="_blank">{l.url}</a>
          </p>
        </li>
      </ol>
    </Layouts.app>
    """
  end

  def bibliography(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-3xl font-bold">Bibliography</h1>
      <p class="text-sm opacity-70">{length(@catalog.bib_list)} sources</p>
      <ol class="space-y-3">
        <li
          :for={b <- @catalog.bib_list}
          id={b.anchor}
          class="bib-entry scroll-mt-20 border-b border-base-300 pb-3"
        >
          <p>
            <span class="font-mono font-semibold">[{b.key}]</span>
            <span :if={b.draft?} class="badge badge-warning badge-sm ml-1">draft</span>
            <span :if={b.missing?} class="badge badge-error badge-sm ml-1 missing">citation missing</span>
          </p>
          <p>{Rst.plain(b.citation)}</p>
          <p :if={b.body} class="text-sm opacity-70">
            <span class="body-path">{Enum.join(Catalog.body_path(@catalog, b.body), " › ")}</span>
            <a
              :if={legal = Catalog.legal_of(@catalog, b)}
              href="/howto/filters#legal"
              class="badge badge-sm badge-outline legal ml-1"
            >{Catalog.legal_label(legal)}</a>
          </p>
          <p :if={safe_url(b.url)} class="text-sm break-all">
            <a href={safe_url(b.url)} class="link" rel="noopener noreferrer" target="_blank">{b.url}</a>
          </p>
          <p :if={b.url && !safe_url(b.url)} class="text-sm break-all opacity-70">{b.url}</p>
          <p :if={(cited = Catalog.cited_by(@catalog, b.key)) != []} class="text-xs opacity-80">
            Cited by:
            <span :for={{t, i} <- Enum.with_index(cited)}><span :if={i > 0}>, </span><a
              href={"/terms/#{t.slug}"}
              class="link"
            >{t.term}</a></span>
          </p>
        </li>
      </ol>
    </Layouts.app>
    """
  end

  @doc "The URL as an href only when it is http(s); anything else is shown as text."
  def safe_url(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{scheme: s, host: h} when s in ["http", "https"] and is_binary(h) and h != "" -> url
      _ -> nil
    end
  end

  def safe_url(_), do: nil
end
