#!/usr/bin/env python3
"""AI-owned pre-render step. Generates _includes/post-order.tsv.

One line per listed post in blog/*.qmd, oldest first: `slug<TAB>title`. Drafts
(blog/drafts/, or `draft: true`) are left out. _filters/post-nav.lua reads it
to give each post its previous / all posts / next links.

Never edit _includes/post-order.tsv by hand -- it is overwritten on every
render. See CLAUDE.md.
"""
import pathlib

from build_home_lists import BLOG, ROOT, collect_posts_all

OUT = ROOT / "_includes" / "post-order.tsv"


def main():
    posts = sorted(collect_posts_all(), key=lambda p: (p["date"], p["slug"]))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        "".join(f"{p['slug']}\t{p['title']}\n" for p in posts), encoding="utf-8"
    )
    print(f"build_post_order: wrote {OUT.relative_to(ROOT)} -- {len(posts)} posts")


if __name__ == "__main__":
    main()
