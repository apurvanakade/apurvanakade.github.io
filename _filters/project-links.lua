--[[
  AI-owned Pandoc filter for projects/*.qmd.  See CLAUDE.md §5.

  Builds a project page's chrome from its frontmatter, so the .qmd stays
  frontmatter + prose:

      links:                      -> a row of pill buttons above the prose
        - text: "Course notes"
          href: "https://..."
      screenshots:                -> the first one under the buttons (the lead
        - src: ../images/...         image), the rest in a grid after the prose
          alt: "What it shows"
          href: "https://..."     (optional; defaults to the first link)

  A page with no `screenshots:` uses its cover (`image:`) as the lead image
  when that cover is a PNG: PNG covers are screenshots or figures from the
  project itself, while SVG covers are card art drawn for the listing, which
  would only repeat the title here.
--]]

local links, screenshots, cover = nil, nil, nil

function Meta(meta)
  links = meta.links
  screenshots = meta.screenshots
  cover = meta.image and pandoc.utils.stringify(meta.image) or nil
  return meta
end

local function str(v) return v and pandoc.utils.stringify(v) or nil end

-- One framed image, linked to `href` when there is one.
local function shot(src, alt, href, lead)
  local img = pandoc.Image({ pandoc.Str(alt) }, src, "",
    pandoc.Attr("", {}, { loading = lead and "eager" or "lazy" }))
  local classes = { "project-shot" }
  if lead then classes[#classes + 1] = "project-shot--lead" end
  local inner = img
  if href then inner = pandoc.Link({ img }, href) end
  return pandoc.Div({ pandoc.Plain({ inner }) }, pandoc.Attr("", classes))
end

function Pandoc(doc)
  local first_href = nil
  local items = {}
  for _, l in ipairs(links or {}) do
    if l.href and l.text then
      local href = str(l.href)
      first_href = first_href or href
      local link = pandoc.Link(l.text, href, "",
        pandoc.Attr("", { "project-link" }))
      items[#items + 1] = pandoc.Plain({ link })
    end
  end

  local shots = {}
  for _, s in ipairs(screenshots or {}) do
    if s.src then
      shots[#shots + 1] = {
        src = str(s.src), alt = str(s.alt) or "", href = str(s.href) or first_href }
    end
  end
  if #shots == 0 and cover and cover:lower():match("%.png$") then
    local title = str(doc.meta.title) or ""
    shots[1] = { src = cover, alt = title, href = first_href }
  end

  if #items == 0 and #shots == 0 then return doc end

  local blocks = {}
  if #items > 0 then
    blocks[#blocks + 1] = pandoc.Div(items, pandoc.Attr("", { "project-links" }))
  end
  if shots[1] then
    blocks[#blocks + 1] = shot(shots[1].src, shots[1].alt, shots[1].href, true)
  end
  for _, b in ipairs(doc.blocks) do blocks[#blocks + 1] = b end
  if #shots > 1 then
    local rest = {}
    for i = 2, #shots do
      rest[#rest + 1] = shot(shots[i].src, shots[i].alt, shots[i].href, false)
    end
    blocks[#blocks + 1] = pandoc.Div(rest, pandoc.Attr("", { "project-shots" }))
  end
  doc.blocks = pandoc.Blocks(blocks)
  return doc
end

return { { Meta = Meta }, { Pandoc = Pandoc } }
