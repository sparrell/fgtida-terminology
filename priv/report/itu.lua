-- ITU Technical Report conventions for pandoc output of the terms clause.
--
-- * The Bibliography is an unnumbered clause.
-- * In .docx, each bibliography entry becomes one "Reftext" paragraph (hanging indent, tab
--   after the key) as in the ITU-T template, instead of a definition list. The HTML/PDF path
--   keeps the definition list, which its print CSS lays out in two columns.

local in_bibliography = false

local function is_bib_header(h)
  return pandoc.utils.stringify(h.content) == "Bibliography"
end

local function reftext(term, defs)
  local inlines = pandoc.List()
  inlines:extend(term)
  inlines:insert(pandoc.RawInline("openxml", "<w:r><w:tab/></w:r>"))
  local first = true
  for _, blocks in ipairs(defs) do
    for _, b in ipairs(blocks) do
      if b.content then
        if not first then inlines:insert(pandoc.LineBreak()) end
        inlines:extend(b.content)
        first = false
      end
    end
  end
  return pandoc.Div({ pandoc.Para(inlines) }, { ["custom-style"] = "Reftext" })
end

function Pandoc(doc)
  local out = pandoc.List()
  for _, b in ipairs(doc.blocks) do
    if b.t == "Header" then
      if is_bib_header(b) then
        b.classes:insert("unnumbered")
        in_bibliography = b.level
      elseif in_bibliography and b.level <= in_bibliography then
        in_bibliography = false
      end
      out:insert(b)
    elseif in_bibliography and b.t == "DefinitionList" and FORMAT == "docx" then
      for _, item in ipairs(b.content) do
        out:insert(reftext(item[1], item[2]))
      end
    else
      out:insert(b)
    end
  end
  doc.blocks = out
  return doc
end
