defmodule FgtidaTerminologyWeb.SearchLive do
  @moduledoc "The home page: search every candidate definition, filters combined, state in the URL."
  use FgtidaTerminologyWeb, :live_view

  alias FgtidaTerminology.{Catalog, Search}
  import FgtidaTerminologyWeb.TermComponents

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: "Search")}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    c = Catalog.get()
    # Live patches carry flat params (?q=…); the no-JS form GET carries s[q]=….
    spec = Search.params(if(is_map(params["s"]), do: params["s"], else: params))
    results = if Search.active?(spec), do: Search.run(c, spec), else: []

    {:noreply,
     assign(socket,
       catalog: c,
       spec: spec,
       form: to_form(spec, as: :s),
       active?: Search.active?(spec),
       results: results,
       entry_count: Search.count_entries(results)
     )}
  end

  @impl true
  def handle_event("search", %{"s" => s}, socket) do
    spec = Search.params(s)
    query = spec |> Enum.reject(fn {_k, v} -> v == "" end) |> Map.new()
    {:noreply, push_patch(socket, to: ~p"/search?#{query}", replace: true)}
  end

  def handle_event("clear", _, socket), do: {:noreply, push_patch(socket, to: ~p"/search")}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <section>
        <h1 class="text-2xl font-bold">Terms and candidate definitions</h1>
        <p class="text-sm opacity-70">
          {length(@catalog.terms)} terms · {Enum.sum(Enum.map(@catalog.terms, &visible_count/1))} entries in the default view · {@catalog.group[
            "title"
          ]}
        </p>
      </section>

      <.form
        for={@form}
        id="search-form"
        phx-change="search"
        phx-submit="search"
        action={~p"/search"}
        method="get"
        class="space-y-3"
      >
        <input
          type="search"
          name="s[q]"
          id="q"
          value={@spec["q"]}
          placeholder="Search terms"
          aria-label="Search terms"
          maxlength={Search.max_query()}
          autocomplete="off"
          phx-debounce="200"
          class="input input-bordered w-full text-base"
        />
        <div class="grid grid-cols-2 sm:grid-cols-3 gap-2">
          <.filter
            name="status"
            label="Status"
            value={@spec["status"]}
            options={
              [{"Current (default)", ""}] ++
                Enum.map(Catalog.statuses(@catalog), &{&1, &1}) ++ [{"All, incl. hidden", "all"}]
            }
          />
          <.filter
            name="source"
            label="Source"
            value={@spec["source"]}
            options={[{"Any source", ""}] ++ Enum.map(Catalog.sources(@catalog), &{&1, &1})}
          />
          <.filter
            name="body"
            label="Issuing body"
            value={@spec["body"]}
            options={[{"Any body", ""}] ++ Catalog.body_options(@catalog)}
          />
          <.filter
            name="used_in"
            label="Used in"
            value={@spec["used_in"]}
            options={
              [{"Any document", ""}] ++
                Enum.map(Catalog.scanned_work_products(@catalog), &{&1.title, &1.id})
            }
          />
          <.filter
            name="contributor"
            label="Contributor"
            value={@spec["contributor"]}
            options={[{"Anyone", ""}] ++ Enum.map(Catalog.contributors(@catalog), &{&1, &1})}
          />
          <.filter
            name="contribution"
            label="Contribution"
            value={@spec["contribution"]}
            options={
              [{"Any contribution", ""}] ++ Enum.map(Catalog.contributions(@catalog), &{&1, &1})
            }
          />
        </div>
        <div id="filter-toggles" class="flex flex-wrap items-end gap-x-6 gap-y-2">
          <.choice
            name="a5"
            label="ITU-T A.5"
            value={@spec["a5"]}
            options={[{"Any", ""}, {"Qualified", "yes"}, {"Not qualified", "no"}]}
          />
          <.choice
            name="use"
            label="In use"
            value={@spec["use"]}
            options={[{"Any", ""}, {"Used", "used"}, {"Unused", "unused"}]}
          />
          <label class="flex items-center gap-2 text-sm cursor-pointer h-8" for="filter-legal">
            <input type="hidden" name="s[legal]" value="" />
            <input
              type="checkbox"
              id="filter-legal"
              name="s[legal]"
              value="yes"
              checked={@spec["legal"] == "yes"}
              class="checkbox checkbox-sm"
            /> Legal texts only
          </label>
        </div>
        <noscript><button type="submit" class="btn btn-sm">Search</button></noscript>
        <p class="text-xs opacity-70">
          <a href={~p"/howto/filters"} class="link">How the filters work</a>
        </p>
      </.form>

      <section :if={@active?} id="results" class="space-y-6">
        <p class="text-sm opacity-70" id="result-count">
          {@entry_count} {if @entry_count == 1, do: "entry", else: "entries"} in {length(@results)} {if length(
                                                                                                          @results
                                                                                                        ) ==
                                                                                                          1,
                                                                                                        do:
                                                                                                          "term",
                                                                                                        else:
                                                                                                          "terms"}
          <button type="button" phx-click="clear" class="link ml-2">Clear</button>
        </p>
        <p :if={@results == []} class="opacity-70">
          Nothing matches. Try fewer words, or set Status to "All, incl. hidden".
        </p>
        <div :for={r <- @results} class="term-result space-y-2">
          <h2 class="text-xl font-semibold">
            <.term_title term={r.term} /> <.use_mark term={r.term} catalog={@catalog} />
          </h2>
          <div class="grid gap-3 md:grid-cols-2">
            <.entry_card :for={e <- r.entries} entry={e} catalog={@catalog} self={r.term.slug} />
          </div>
        </div>
      </section>

      <section :if={!@active?} id="all-terms">
        <h2 class="text-lg font-semibold mb-2">All terms</h2>
        <ul class="columns-1 sm:columns-2 md:columns-3 gap-6 text-sm">
          <li :for={t <- @catalog.terms} class="break-inside-avoid py-0.5">
            <.term_title term={t} /> <span class="opacity-50">{visible_count(t)}</span>
          </li>
        </ul>
      </section>
    </Layouts.app>
    """
  end

  attr :name, :string, required: true
  attr :label, :string, required: true
  attr :value, :string, default: ""
  attr :options, :list, required: true

  defp choice(assigns) do
    ~H"""
    <div class="flex flex-col">
      <span class="label-text text-xs opacity-70" id={"choice-#{@name}"}>{@label}</span>
      <div class="join" role="radiogroup" aria-label={@label}>
        <input
          :for={{text, v} <- @options}
          type="radio"
          name={"s[#{@name}]"}
          value={v}
          checked={v == (@value || "")}
          aria-label={text}
          class="join-item btn btn-sm"
        />
      </div>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :label, :string, required: true
  attr :value, :string, default: ""
  attr :options, :list, required: true

  defp filter(assigns) do
    ~H"""
    <label class="form-control w-full">
      <span class="label-text text-xs opacity-70">{@label}</span>
      <select name={"s[#{@name}]"} class="select select-bordered select-sm w-full" aria-label={@label}>
        <option :for={{text, v} <- @options} value={v} selected={v == @value}>{text}</option>
      </select>
    </label>
    """
  end
end
