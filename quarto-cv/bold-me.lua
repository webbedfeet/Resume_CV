--- bold-me.lua: bold the CV owner's name in citeproc-formatted bibliographies.
---
--- CSL cannot test the content of a name, so no citation style can do this
--- itself. This filter runs after citeproc (register it `at: post-quarto`) and
--- rewrites the formatted entries, so it works with any CSL style.
---
--- Names come from document metadata, the same key bold-author.lua used:
---
---   bold-auth-name:
---     - family: Dasgupta
---       given: Abhijit
---
--- For each name it matches, in either order and with or without a comma:
---   Dasgupta, Abhijit   Dasgupta, A.   Dasgupta, A   Dasgupta A
---   Abhijit Dasgupta    A. Dasgupta    A Dasgupta
--- Punctuation that follows the name (",", ";", ".") is left unbolded, and
--- other people sharing the surname (e.g. "Dasgupta, S.") are left alone.

local stringify = pandoc.utils.stringify

local function escape(s)
  return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

--- Lua patterns accepted as the given-name token: the full name, or its
--- initial with an optional period.
local function given_patterns(given)
  local initial = escape(given:sub(1, 1))
  return { "^" .. escape(given) .. "$", "^" .. initial .. "%.?$" }
end

local names = {}

local function matches_given(name, s)
  for _, p in ipairs(name.given) do
    if s:match(p) then return true end
  end
  return false
end

--- Try to match one name at position i. Returns the replacement inlines and
--- how many tokens it consumed, or nil.
local function match_at(inlines, i, name)
  local a, sp, b = inlines[i], inlines[i + 1], inlines[i + 2]
  if not (a and sp and b and a.t == "Str" and sp.t == "Space" and b.t == "Str") then
    return nil
  end
  local fam = escape(name.family)

  -- Given Family: "Abhijit Dasgupta", "A. Dasgupta", "A Dasgupta"
  local family, tail = b.text:match("^(" .. fam .. ")([,;.]*)$")
  if family and matches_given(name, a.text) then
    local out = { pandoc.Strong({ a, sp, pandoc.Str(family) }) }
    if tail ~= "" then out[#out + 1] = pandoc.Str(tail) end
    return out, 3
  end

  -- Family, Given: "Dasgupta, Abhijit", "Dasgupta, A.", "Dasgupta A"
  if a.text:match("^" .. fam .. ",?$") then
    -- Keep a trailing period when it belongs to an initial ("A."), but not a
    -- comma or semicolon separating this author from the next.
    local given, tail2 = b.text:match("^(.-)([,;]*)$")
    if matches_given(name, given) then
      local out = { pandoc.Strong({ a, sp, pandoc.Str(given) }) }
      if tail2 ~= "" then out[#out + 1] = pandoc.Str(tail2) end
      return out, 3
    end
    -- "Dasgupta, Abhijit." at the end of an author list in some styles
    local g3, t3 = b.text:match("^(.-)(%.)$")
    if g3 and matches_given(name, g3) and #g3 > 1 then
      return { pandoc.Strong({ a, sp, pandoc.Str(g3) }), pandoc.Str(t3) }, 3
    end
  end
  return nil
end

local function bold_names(inlines)
  local out, i = pandoc.List(), 1
  while i <= #inlines do
    local replaced, used
    for _, name in ipairs(names) do
      replaced, used = match_at(inlines, i, name)
      if replaced then break end
    end
    if replaced then
      out:extend(replaced)
      i = i + used
    else
      out:insert(inlines[i])
      i = i + 1
    end
  end
  return out
end

--- Only individual entries: the enclosing #refs / .references div holds the
--- same entries, and walking it too would bold each name a second time.
local function is_bibliography(el)
  return el.classes:includes("csl-entry")
end

return {
  {
    Meta = function(meta)
      local list = meta["bold-auth-name"]
      if not list then return end
      for _, v in ipairs(list) do
        names[#names + 1] = {
          family = stringify(v.family),
          given = given_patterns(stringify(v.given)),
        }
      end
    end,
  },
  {
    Div = function(el)
      if #names > 0 and is_bibliography(el) then
        return el:walk({ Inlines = bold_names })
      end
    end,
  },
}
