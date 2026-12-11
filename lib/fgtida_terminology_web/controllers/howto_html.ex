defmodule FgtidaTerminologyWeb.HowtoHTML do
  @moduledoc """
  How-to pages. Each feature's how-to page is written before the feature and is
  part of its requirements; when the feature changes, its page changes with it.
  """
  use FgtidaTerminologyWeb, :html

  embed_templates "howto_html/*"

  @pages [
    %{
      slug: "versioning",
      template: :versioning,
      title: "How the site is versioned",
      summary: "What the A.B.C version number means and when each part goes up.",
      status: "in use"
    },
    %{
      slug: "proposing-terms",
      template: :proposing_terms,
      title: "How to propose a new or changed term",
      summary: "The proposed process for adding and changing terms. Not yet agreed by WG0.",
      status: "proposed"
    },
    %{
      slug: "access",
      template: :access,
      title: "Who can read, propose and approve",
      summary: "Who may read the site, propose changes and approve them. Not yet agreed by WG0.",
      status: "proposed"
    },
    %{
      slug: "supply-chain",
      template: :supply_chain,
      title: "What the site is built from: the SBOM and AIBOM",
      summary:
        "The software and the AI the site is built with, in CycloneDX and SPDX, and how to check them.",
      status: "in use"
    },
    %{
      slug: "filters",
      template: :filters,
      title: "How the search filters work",
      summary: "Filtering by standards body and by the FG-TIDA work products that use a term.",
      status: "in use"
    },
    %{
      slug: "tr-and-ts",
      template: :tr_and_ts,
      title: "The two documents: Technical Report and Technical Specification",
      summary: "What goes into the TR and what goes into the TS glossary, and how to make each.",
      status: "in use"
    },
    %{
      slug: "multilingual",
      template: :multilingual,
      title: "A definition's source in other languages (multilingual)",
      summary: "Pointing a definition to where its source can be read in another language.",
      status: "in use"
    }
  ]

  @doc "The fixed list of how-to pages, in display order."
  def pages, do: @pages

  attr :page, :map, required: true
  slot :inner_block, required: true

  def howto_page(assigns) do
    ~H"""
    <p class="text-sm"><a href="/howto" class="link">← How-to</a></p>
    <h1 class="text-3xl font-bold">{@page.title}</h1>
    <div class="howto space-y-4 leading-relaxed">
      {render_slot(@inner_block)}
    </div>
    """
  end
end
