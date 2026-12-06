--[[
  AI-owned Pandoc filter for blog/. See CLAUDE.md.

  Appends the navigation after a post: "previous | all posts | next", from
  _includes/post-order.tsv (generated, oldest first). A page not in that file
  (a draft) gets "all posts" alone; the blog index gets nothing.
--]]

local dir = PANDOC_SCRIPT_FILE:match("^(.*)[/\\][^/\\]*$") or "."

local function read_order()
  local order = {}
  local f = io.open(dir .. "/../_includes/post-order.tsv", "r")
  if not f then return order end
  for line in f:lines() do
    local slug, title = line:match("^([^\t]*)\t(.*)$")
    if slug then order[#order + 1] = { slug = slug, title = title } end
  end
  f:close()
  return order
end

local function esc(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

function Pandoc(doc)
  local input = (quarto and quarto.doc and quarto.doc.input_file) or ""
  local slug = input:match("([^/\\]+)%.qmd$")
  if not slug or slug == "index" then return doc end

  local order, idx = read_order(), nil
  for i, p in ipairs(order) do
    if p.slug == slug then idx = i end
  end

  local function side(p, cls, label)
    if not p then return '<span class="post-nav__side"></span>' end
    -- root-relative, as for drafts one folder deeper; Quarto rewrites it
    return string.format(
      '<a class="post-nav__side post-nav__side--%s" href="/blog/%s.html" rel="%s">' ..
      '<span class="post-nav__label">%s</span>' ..
      '<span class="post-nav__title">%s</span></a>',
      cls, esc(p.slug), cls == "prev" and "prev" or "next", label, esc(p.title))
  end

  local prev = idx and order[idx - 1]
  local nxt = idx and order[idx + 1]
  local html = '<nav class="post-nav" aria-label="Posts">' ..
    side(prev, "prev", "&#8592; Previous") ..
    '<a class="post-nav__all" href="/blog/">All posts</a>' ..
    side(nxt, "next", "Next &#8594;") .. '</nav>'
  table.insert(doc.blocks, pandoc.RawBlock("html", html))
  return doc
end
