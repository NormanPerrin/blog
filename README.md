# nperrin.io

Personal website and blog at [nperrin.io](https://nperrin.io). Static blog generated from Markdown via pandoc, plus a Node HTTP server for comments that is not currently deployed.

## Status

| Piece              | State                                                                  |
| ------------------ | ---------------------------------------------------------------------- |
| Static blog build  | Working — posts, category indexes, RSS feeds                           |
| Static deployment  | Working — `make deploy` pushes `blog/dist` to Cloudflare Pages         |
| Comment server     | Code present (`src/server`) but not deployed; no live runtime          |
| Comment HTML build | Code present (`src/build-comments`) but not wired into `make build-blog` |
| `systemctl` unit   | Removed (was at `systemctl/server.service`)                            |

Right now the only thing actually running in production is the static blog.

## Tech

- **Language:** TypeScript (compiled to CommonJS into `dist/`)
- **Renderer:** [pandoc](https://pandoc.org/) (`markdown -> html`, invoked via `child_process.spawn` in `src/build-posts/build-posts.ts:59`)
- **Runtime:** Node.js (uses built-in `http`, `fs`, `child_process` — no framework, no runtime deps beyond `@types/node`)
- **Build orchestration:** GNU Make (`makefile`)
- **Frontmatter:** YAML-ish key/value block between `---` fences, parsed by hand in `build-posts.ts`

## Repository layout

```
.
├── makefile              # build/deploy entry points
├── package.json          # only dep is @types/node
├── tsconfig.json         # strict, src -> dist
├── src/                  # TypeScript sources
│   ├── build-posts/      # md -> html per post (pandoc)
│   ├── list-posts/       # category index pages
│   ├── rss/              # per-category + global rss.xml
│   ├── build-comments/   # builds comment HTML fragments (not wired in)
│   ├── server/           # http server: comment GET/POST + dev static serving
│   ├── markdown.ts       # frontmatter parsing helpers
│   └── helpers.ts        # space(n), randomHash()
├── blog/
│   ├── content/          # source markdown, organized by category
│   │   ├── personal/     # *.md is public, *.private.md is hidden
│   │   ├── tech/
│   │   └── meetup/
│   ├── parts/            # CSS partials inlined at build time (list.css, post.css)
│   ├── static/           # files copied verbatim to dist (img, fonts, cv.pdf, ...)
│   └── dist/             # build output — what gets deployed
├── comments/             # comment storage + generated HTML fragments
│   ├── comments.json     # newline-delimited JSON of submitted comments
│   ├── possible-response-to.txt  # written by list-posts, read by build-comments
│   └── *.html            # generated per-post comment fragments
└── books/                # static "books I read" page (separate from blog)
```

## Content model

Each post is a Markdown file with a YAML-style frontmatter block. Required keys (`src/build-posts/build-posts.ts:121`):

```
---
title: ...
description: ...
published: YYYY-MM-DD
category: tech | personal | meetup
lang: es | en          # optional, defaults to es
type: public | private # optional, defaults to private
keywords: a, b, c      # optional, defaults to []
---
```

Categories are inferred from the directory under `blog/content/`. A post named `*.private.md` is published to a URL containing a random 16-byte hex hash, so it is only reachable if you have the link.

## Build pipeline

`make build-blog` runs:

1. `make clear` — wipes `blog/dist/*`
2. `npm run build` — `tsc` compiles `src/` to `dist/`
3. `make build-posts` — for each `blog/content/<category>/*.md`, parse frontmatter, pipe body through pandoc, wrap with `header`/`footer` from `src/build-posts/template.ts`, write to `blog/dist/<category>/<slug>.html`
4. `make build-indexes` — for each category, render a list page to `blog/dist/<category>/index.html`. Also rewrites `comments/possible-response-to.txt` with one slug per line.
5. `make sync-static` — `rsync -r blog/static/ blog/dist` to copy images, fonts, `cv.pdf`, `robots.txt`, etc.
6. `make build-rss` — emits per-category `rss.xml` and a global `blog/dist/rss.xml`

All scripts resolve paths from `process.env.CODE`, so the env var must point at the parent of this repo (i.e. this project lives at `$CODE/nperrin.io`).

## Comment server (not deployed)

`src/server/app.ts` is a plain `http.createServer` with two routes:

- `GET /comment.html` — return the prebuilt comment fragment for a post
- `POST /comment.html` — accept a new comment, append to `comments/comments.json`

It has its own error taxonomy (`HandlerErrors`, `AuthoriseErrors`) covering rate-limiting, foreign-IP filtering, and oversize bodies. `make dev` (`npm run build && node dist/server/app.js`) starts it on port 8080. There is no `make` target that deploys it and the `systemctl/server.service` unit was deleted.

`src/build-comments/build.ts` reads `comments/comments.json` + `comments/possible-response-to.txt` and writes one HTML fragment per post into `comments/`. It is not invoked from the `makefile`.

## Deploying

`make deploy` rebuilds the blog and ships `blog/dist/` to the Cloudflare Pages project `nperrin` via `npx wrangler pages deploy`. Credentials come from a gitignored `.env` at the repo root (`CLOUDFLARE_API_KEY`, `CLOUDFLARE_EMAIL`, `CLOUDFLARE_ACCOUNT_ID`, same as the other projects on casita), so deploys are non-interactive.

## TODO / known gaps

- Comment server is not running anywhere; submissions cannot be received.
- `build-comments` is not part of `make build-blog`, so even if comments existed they would not be rendered into the static output.
- `package.json` has no `name`/`description`/`license` fields filled in beyond the defaults and no real `test` script.
- A stray `documents.zip` and a deleted-but-staged `files/` directory show up in `git status`; the repo state needs a cleanup pass.
