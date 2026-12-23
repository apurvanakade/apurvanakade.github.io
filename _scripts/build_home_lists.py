#!/usr/bin/env python3
"""AI-owned pre-render step. Generates _includes/home-lists.html.

Emits two lists for the home page, below the intro, in the blog index's row
style (_includes/post-list.ejs): a title with its one-line `description:`,
and the page's `image:` as a small thumbnail on the right.

  1. "Selected projects" -- the projects named in PINNED, in that order.
  2. "Writing" -- the RECENT newest posts in blog/*.qmd, by `date:`, each with
     its date above the title. Drafts (blog/drafts/, or `draft: true`) are
     left out.

No cards and no JavaScript of the lists' own. (Hovering a title shows the
site-wide link preview, CLAUDE.md §6.) Both lists are read straight off disk
at render time, so they work offline and in `quarto preview`.

Never edit _includes/home-lists.html by hand -- it is overwritten on every
render. See CLAUDE.md.
"""
import datetime
import html
import pathlib
import posixpath
import re
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
PROJECTS = ROOT / "projects"
BLOG = ROOT / "blog"
OUT = ROOT / "_includes" / "home-lists.html"

# Slugs of projects/<slug>.qmd listed, in this order, under "Selected projects".
PINNED = ["gaussian-periods", "visual-math-lab", "monte-carlo-methods", "lean-mc2020", "ams-courses"]

# How many posts "Writing" shows.
RECENT = 4


def parse_frontmatter(path):
    text = path.read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        return None
    out = {}
    for line in m.group(1).splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        m2 = re.match(r"^(\w[\w-]*):\s*(.*)$", line)
        if m2 and m2.group(2).strip():
            out[m2.group(1)] = m2.group(2).strip().strip('"').strip("'")
    return out


def url(path_str):
    """Percent-encode a site-relative path, in case a filename ever contains a
    space, while leaving the separators alone."""
    return urllib.parse.quote(path_str, safe="/-_.~")


def image_url(fm, folder):
    """A page's `image:` (written relative to its own folder) as a path from
    the site root, where the home page is; '' if it has none or it is remote."""
    image = fm.get("image", "")
    if not image or "://" in image:
        return ""
    return url(posixpath.normpath(posixpath.join(folder, image)))


def parse_date(raw):
    """'2023-10-26' (or '10/26/2023', '26-10-2023') -> date; None if unrecognised."""
    if not raw:
        return None
    head = raw.strip().strip('"').split()[0]
    for fmt in ("%Y-%m-%d", "%m/%d/%Y", "%d-%m-%Y"):
        try:
            return datetime.datetime.strptime(head, fmt).date()
        except ValueError:
            continue
    return None


def collect_posts_all():
    """Every listed post (slug, title, href, date), in no particular order."""
    posts = []
    for path in BLOG.glob("*.qmd"):
        if path.name.startswith("_") or path.name == "index.qmd":
            continue
        fm = parse_frontmatter(path)
        if not fm or "title" not in fm or fm.get("draft") == "true":
            continue
        date = parse_date(fm.get("date", ""))
        if date is None:
            print(f"build_home_lists: {path.name}: no usable date; skipping")
            continue
        posts.append({
            "slug": path.stem,
            "title": fm["title"],
            "href": url(f"blog/{path.stem}.html"),
            "date": date,
            "desc": fm.get("description", ""),
            "image": image_url(fm, "blog"),
        })
    return posts


def collect_posts():
    posts = sorted(collect_posts_all(), key=lambda p: p["date"], reverse=True)
    return posts[:RECENT]


def collect_projects():
    projects = []
    for slug in PINNED:
        path = PROJECTS / f"{slug}.qmd"
        fm = parse_frontmatter(path) if path.exists() else None
        if not fm or "title" not in fm:
            print(f"build_home_lists: pinned project {slug!r} not found; skipping")
            continue
        projects.append({
            "title": fm["title"],
            "href": url(f"projects/{slug}.html"),
            "desc": fm.get("description", ""),
            "image": image_url(fm, "projects"),
        })
    return projects


def row(p):
    """One row in the blog index's markup (_includes/post-list.ejs), so
    base.scss styles both with the same rules. A post has a date, a project
    none; a page with no image leaves the thumbnail cell empty."""
    href = html.escape(p["href"])
    date = p.get("date")
    parts = ['<article class="post-list__item">']
    if date:
        parts.append(
            f'<time class="post-list__date" datetime="{date.isoformat()}">'
            f'{date.strftime("%b")} {date.day}, {date.year}</time>'
        )
    parts.append(
        f'<div class="post-list__body">'
        f'<h3 class="post-list__title"><a href="{href}">{html.escape(p["title"])}</a></h3>'
    )
    if p["desc"]:
        parts.append(f'<p class="post-list__desc">{html.escape(p["desc"])}</p>')
    parts.append("</div>")
    if p["image"]:
        parts.append(
            f'<a class="post-list__thumb" href="{href}" tabindex="-1" aria-hidden="true">'
            f'<img src="{html.escape(p["image"])}" alt="" loading="lazy"></a>'
        )
    parts.append("</article>")
    return "".join(parts)


TEMPLATE = """<!-- GENERATED by _scripts/build_home_lists.py -- do not edit. See CLAUDE.md. -->
<section class="home-list">
<h2 class="home-list__title">Selected projects</h2>
<div class="post-list post-list--compact">
{projects}
</div>
<a class="home-list__more" href="projects/">All projects &#8594;</a>
</section>

<section class="home-list">
<h2 class="home-list__title">Writing</h2>
<div class="post-list post-list--compact">
{posts}
</div>
<a class="home-list__more" href="blog/">All posts &#8594;</a>
</section>
"""


def main():
    posts = collect_posts()
    projects = collect_projects()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        TEMPLATE.format(
            posts="\n".join(row(p) for p in posts),
            projects="\n".join(row(p) for p in projects),
        ),
        encoding="utf-8",
    )
    print(
        f"build_home_lists: wrote {OUT.relative_to(ROOT)} -- "
        f"{len(posts)} posts, {len(projects)} projects"
    )


if __name__ == "__main__":
    main()
