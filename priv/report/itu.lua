-- ITU Technical Report conventions for pandoc output of the terms clause.
--
-- * The Bibliography is an unnumbered clause, centred, starting a new page (template style
--   "Heading 1 Centered").
-- * Each bibliography entry is one "Reftext" paragraph: the key, then the citation at a 4 cm
--   hanging indent. A key too wide for that column (measured in Times New Roman 12 pt with a
--   minimum gap) puts its citation on the next line, at the indent.
-- * An ordered list quoted in a definition keeps its source labels ("(a)", "1)") as text, in
--   ITU "enumlev1" layout (label at the margin, text at 1.4 cm), in both outputs.

local in_bibliography = false

-- Advance widths of Times New Roman at 12 pt, in cm (approximate, from the font's metrics).
local WIDTH = {
  [" "] = 0.106, ["."] = 0.106, [","] = 0.106, [":"] = 0.118, ["/"] = 0.118,
  ["-"] = 0.141, ["["] = 0.141, ["]"] = 0.141, ["("] = 0.141, [")"] = 0.141,
  I = 0.141, J = 0.165, F = 0.236, P = 0.236, S = 0.236, L = 0.259, T = 0.259, E = 0.259,
  Z = 0.259, B = 0.282, C = 0.282, R = 0.282, A = 0.306, D = 0.306, G = 0.306, H = 0.306,
  K = 0.306, N = 0.306, O = 0.306, Q = 0.306, U = 0.306, V = 0.306, X = 0.306, Y = 0.306,
  M = 0.377, W = 0.401,
  f = 0.141, i = 0.118, j = 0.118, l = 0.118, r = 0.141, t = 0.118, m = 0.33, w = 0.306,
}
local KEY_COLUMN_CM = 4.0
local MIN_GAP_CM = 0.3

local function width_cm(s)
  local w = 0
  for _, c in utf8.codes(s) do
    local ch = utf8.char(c)
    w = w + (WIDTH[ch] or (ch:match("%d") and 0.212) or (ch:match("%u") and 0.282) or 0.188)
  end
  return w
end

local function long_key(key)
  return width_cm(key) > KEY_COLUMN_CM - MIN_GAP_CM
end

local function is_html()
  return FORMAT == "html" or FORMAT == "html5"
end

local function is_bib_header(h)
  return pandoc.utils.stringify(h.content) == "Bibliography"
end

local function citation_inlines(defs)
  local inlines = pandoc.List()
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
  return inlines
end

local function reftext(term, defs)
  local long = long_key(pandoc.utils.stringify(term))
  local cite = citation_inlines(defs)

  if FORMAT == "docx" then
    local inlines = pandoc.List()
    inlines:extend(term)
    -- After a line break the text already starts at the hanging indent, so no tab.
    if long then
      inlines:insert(pandoc.LineBreak())
    else
      inlines:insert(pandoc.RawInline("openxml", "<w:r><w:tab/></w:r>"))
    end
    inlines:extend(cite)
    return pandoc.Div({ pandoc.Para(inlines) }, { ["custom-style"] = "Reftext" })
  end

  local inlines = pandoc.List({ pandoc.Span(term, { class = "key" }) })
  inlines:extend(cite)
  return pandoc.Div({ pandoc.Para(inlines) }, { class = long and "reftext long" or "reftext" })
end

local function label(n, style, delim)
  local s
  if style == "LowerAlpha" then
    s = string.char(96 + n)
  elseif style == "UpperAlpha" then
    s = string.char(64 + n)
  elseif style == "LowerRoman" or style == "UpperRoman" then
    local romans = { "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x", "xi", "xii", "xiii", "xiv", "xv" }
    s = romans[n] or tostring(n)
    if style == "UpperRoman" then s = s:upper() end
  else
    s = tostring(n)
  end
  if delim == "TwoParens" then return "(" .. s .. ")" end
  if delim == "OneParen" then return s .. ")" end
  return s .. "."
end

function OrderedList(ol)
  local start = ol.listAttributes.start or 1
  local style = ol.listAttributes.style
  local delim = ol.listAttributes.delimiter
  local out = pandoc.List()
  for i, item in ipairs(ol.content) do
    local text = label(start + i - 1, style, delim)
    local lead
    if FORMAT == "docx" then
      lead = { pandoc.Str(text), pandoc.RawInline("openxml", "<w:r><w:tab/></w:r>") }
    else
      lead = { pandoc.Span({ pandoc.Str(text) }, { class = "label" }) }
    end
    for j, b in ipairs(item) do
      local inlines = pandoc.List()
      if j == 1 then inlines:extend(lead) end
      if b.content and (b.t == "Plain" or b.t == "Para") then
        inlines:extend(b.content)
        local para = pandoc.Para(inlines)
        if FORMAT == "docx" then
          out:insert(pandoc.Div({ para }, { ["custom-style"] = "enumlev1" }))
        else
          out:insert(pandoc.Div({ para }, { class = "enumlev1" }))
        end
      else
        out:insert(b)
      end
    end
  end
  return out
end

local function bib_heading(h)
  if FORMAT == "docx" then
    local text = pandoc.utils.stringify(h.content)
    return pandoc.RawBlock(
      "openxml",
      '<w:p><w:pPr><w:pStyle w:val="Heading1Centered"/></w:pPr><w:r><w:t>' .. text .. "</w:t></w:r></w:p>"
    )
  end
  h.classes:insert("unnumbered")
  h.classes:insert("centered")
  return h
end

function Pandoc(doc)
  local out = pandoc.List()
  for _, b in ipairs(doc.blocks) do
    if b.t == "Header" then
      if is_bib_header(b) then
        in_bibliography = b.level
        out:insert(bib_heading(b))
      else
        if in_bibliography and b.level <= in_bibliography then in_bibliography = false end
        out:insert(b)
      end
    elseif in_bibliography and b.t == "DefinitionList" then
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
