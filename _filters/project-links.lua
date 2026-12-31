--[[
  AI-owned Pandoc filter for projects/*.qmd.  See CLAUDE.md §5.

  Builds a project page's chrome from its frontmatter, so the .qmd stays
  frontmatter + prose:

      links:                      -> a row of ordinary links above the prose
        - text: "Course notes"
          href: "https://..."
      embeds:                     -> live apps, each in an <iframe>
        - src: "https://.../?embed=1"
          title: "Spirographs"    (the frame's title and its caption)
          href: "https://..."     (optional: the caption links here)
          height: 620             (pixels; default 620)
          phone-height: 900       (pixels, under 576px wide; default 760)
          wide: true              (optional: wider than the text column)
      screenshots:                -> framed pictures
        - src: ../images/...
          alt: "What it shows"
          href: "https://..."     (optional; defaults to the first link)

  The first embed, or else the first screenshot, is the lead: it sits under
  the buttons. Everything else follows the prose, embeds first (one per row),
  then screenshots (a two-column grid).

  A page with neither uses its cover (`image:`) as the lead when that cover
  is a PNG: PNG covers are screenshots or figures from the project itself,
  while SVG covers are card art drawn for the listing, which would only
  repeat the title here.
--]]

local DEFAULT_EMBED_HEIGHT = 620
local DEFAULT_PHONE_HEIGHT = 760

local links, embeds, screenshots, cover = nil, nil, nil, nil

function Meta(meta)
  links = meta.links
  embeds = meta.embeds
  screenshots = meta.screenshots
  cover = meta.image and pandoc.utils.stringify(meta.image) or nil
  return meta
end

local function str(v) return v and pandoc.utils.stringify(v) or nil end

local function esc(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

-- One framed image, linked to `href` when there is one.
local function shot(s, lead)
  local img = pandoc.Image({ pandoc.Str(s.alt) }, s.src, "",
    pandoc.Attr("", {}, { loading = lead and "eager" or "lazy" }))
  local classes = { "project-shot" }
  if lead then classes[#classes + 1] = "project-shot--lead" end
  local inner = img
  if s.href then inner = pandoc.Link({ img }, s.href) end
  return pandoc.Div({ pandoc.Plain({ inner }) }, pandoc.Attr("", classes))
end

-- One live app: the frame, and a caption when it has a title.
local function embed(e)
  local blocks = { pandoc.RawBlock("html", string.format(
    '<iframe src="%s" title="%s" height="%d" style="--phone-height: %dpx" loading="lazy" allow="fullscreen"></iframe>',
    esc(e.src), esc(e.title), e.height, e.phone_height)) }
  if e.title ~= "" then
    local caption = pandoc.Str(e.title)
    if e.href then caption = pandoc.Link({ caption }, e.href) end
    blocks[#blocks + 1] = pandoc.Div({ pandoc.Plain({ caption }) },
      pandoc.Attr("", { "project-embed__caption" }))
  end
  local classes = { "project-embed" }
  if e.wide then classes[#classes + 1] = "project-embed--wide" end
  return pandoc.Div(blocks, pandoc.Attr("", classes))
end

function Pandoc(doc)
  if not quarto.doc.is_format("html") then return doc end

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

  local frames = {}
  for _, e in ipairs(embeds or {}) do
    if e.src then
      frames[#frames + 1] = {
        src = str(e.src), title = str(e.title) or "", href = str(e.href),
        height = tonumber(str(e.height) or "") or DEFAULT_EMBED_HEIGHT,
        phone_height = tonumber(str(e["phone-height"]) or "") or DEFAULT_PHONE_HEIGHT,
        wide = str(e.wide) == "true" }
    end
  end

  local shots = {}
  for _, s in ipairs(screenshots or {}) do
    if s.src then
      shots[#shots + 1] = {
        src = str(s.src), alt = str(s.alt) or "", href = str(s.href) or first_href }
    end
  end
  if #frames == 0 and #shots == 0 and cover and cover:lower():match("%.png$") then
    shots[1] = { src = cover, alt = str(doc.meta.title) or "", href = first_href }
  end

  if #items == 0 and #frames == 0 and #shots == 0 then return doc end

  -- The lead, then what is left of each kind.
  local lead = nil
  if #frames > 0 then
    lead = embed(table.remove(frames, 1))
  elseif #shots > 0 then
    lead = shot(table.remove(shots, 1), true)
  end

  local blocks = {}
  if #items > 0 then
    blocks[#blocks + 1] = pandoc.Div(items, pandoc.Attr("", { "project-links" }))
  end
  if lead then blocks[#blocks + 1] = lead end
  for _, b in ipairs(doc.blocks) do blocks[#blocks + 1] = b end

  local after = {}
  for _, e in ipairs(frames) do after[#after + 1] = embed(e) end
  if #shots > 0 then
    local grid = {}
    for _, s in ipairs(shots) do grid[#grid + 1] = shot(s, false) end
    after[#after + 1] = pandoc.Div(grid, pandoc.Attr("", { "project-shots" }))
  end
  if #after > 0 then
    blocks[#blocks + 1] = pandoc.Div(after, pandoc.Attr("", { "project-media" }))
  end

  doc.blocks = pandoc.Blocks(blocks)
  return doc
end

return { { Meta = Meta }, { Pandoc = Pandoc } }
