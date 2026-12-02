--[[
  Render Markdown headings as moderncv's own sectioning: `#` as \section,
  which every style already defines, and `##` as \cvsubsection, the run-in
  heading moderncv-preamble.tex adds since upstream has no second level of its
  own. Only these two levels are remapped; level 3 and below fall through to
  the article-like base class's own \subsubsection.
]]

local function raw(s)
  return pandoc.RawInline("latex", s)
end

local function heading_command(level)
  if level == 1 then
    return "\\section"
  elseif level == 2 then
    return "\\cvsubsection"
  end
end

-- The \section{...}/\cvsubsection{...}<label> inlines for one heading. Built
-- around the heading's own inlines rather than stringifying them, so
-- emphasis, links and inline code in a heading survive.
local function header_inlines(el)
  local cmd = heading_command(el.level)
  if not cmd then
    return nil
  end

  local inlines = pandoc.List({ raw(cmd .. "{") })
  inlines:extend(el.content)
  inlines:insert(raw("}"))

  -- \label after the heading, so `@sec-education` resolves to the right page.
  if el.identifier and el.identifier ~= "" then
    inlines:insert(raw("\\label{" .. el.identifier .. "}"))
  end

  return inlines
end

-- \cvitem{}{...} around a paragraph's own inlines, so it lands in the main
-- column of moderncv's hint-column layout (fancy) rather than breaking out
-- to the left, full-width, underneath it.
local function cvitem_inlines(el)
  local inlines = pandoc.List({ raw("\\cvitem{}{") })
  inlines:extend(el.content)
  inlines:insert(raw("}"))
  return inlines
end

function Pandoc(doc)
  if not FORMAT:match("latex") then
    return nil
  end

  -- Only moderncv's "fancy" style lays out \section (and \cvitem, \cventry,
  -- ...) as a row of a table with a vertical rule between the hint and main
  -- columns.
  local hint_column = doc.meta["moderncv-hint-column"] == true

  local blocks = doc.blocks
  local result = pandoc.List({})
  local i = 1
  while i <= #blocks do
    local block = blocks[i]

    if block.t == "Header" then
      local inlines = header_inlines(block)
      if not inlines then
        result:insert(block)
      else
        -- \section draws its row with \rlap, so it takes no room of its
        -- own and instead floats beside whatever comes right after it --
        -- that only lines up, though, if nothing between them forces a new
        -- paragraph. Pandoc's LaTeX writer always puts a blank line (an
        -- implicit \par) between two top-level blocks, which is exactly
        -- such a break, so the section's first block of content is folded
        -- into the same Plain block as the heading instead of left to
        -- follow it as a block of its own. Later blocks in the section
        -- (further paragraphs, the entries listing) don't need this: each
        -- of moderncv's own row commands ends with its own \par regardless,
        -- and the row after that already compensates for one with a small
        -- negative \vspace of its own.
        if block.level == 1 and hint_column and i < #blocks then
          local nxt = blocks[i + 1]
          if nxt.t == "Para" then
            inlines:extend(cvitem_inlines(nxt))
            i = i + 1
          elseif nxt.t == "RawBlock" and nxt.format == "latex" then
            inlines:insert(raw(nxt.text))
            i = i + 1
          end
        end
        result:insert(pandoc.Plain(inlines))
      end
    elseif hint_column and block.t == "Para" then
      result:insert(pandoc.Plain(cvitem_inlines(block)))
    else
      result:insert(block)
    end

    i = i + 1
  end

  doc.blocks = result
  return doc
end
