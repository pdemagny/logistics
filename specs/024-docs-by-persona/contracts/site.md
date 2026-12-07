# Contract: the site build

What `mise run docs` (`hugo --gc --minify`) builds from, and what the
built site must show. The reasons are in [research.md](../research.md),
R1–R7.

## Files

| File | State |
|---|---|
| `go.mod` | `require github.com/imfing/hextra v0.13.0`; no hugo-book |
| `go.sum` | Hextra's two lines, from `hugo mod get` and `hugo mod tidy`; no hugo-book |
| `hugo.toml` | the settings below |
| `assets/css/custom.css` | new: the colours and the hidden first `h1` |
| `layouts/_markup/render-link.html` | new: Hextra v0.13.0's link hook, plus the home-page `docs/` strip (R3) |
| `.github/workflows/docs.yml` | `assets/**` and `layouts/**` added to both `paths` lists |
| `mise.toml` | unchanged: Hugo 0.171.0 already meets Hextra's 0.146.0 minimum |

## `hugo.toml`

The keys this feature needs. The values are fixed. The layout and the
comments are up to the writer.

- `baseURL`, `title`, `locale` and `disableKinds`: as today.
- `[module]`:
  - `[[module.imports]] path = "github.com/imfing/hextra"`
  - mount `README.md` → `content/_index.md`
  - mount `docs` → `content`, `files = ["! img/**", "! diagrams/**"]`
  - mount `docs/img` → `assets/docs/img`
  - mount `assets` → `assets`
- `[markup]`:
  - `goldmark.renderer.unsafe = true`
  - `goldmark.extensions.passthrough.enable = false`
  - `highlight.noClasses = false`
- `[[menu.main]]`:
  - `Search`: `params.type = "search"`
  - `GitHub`: `url = "https://github.com/pdemagny/logistics"`,
    `params.icon = "github"`
- `[params]`:
  - `navbar.displayTitle = true`, `navbar.displayLogo = false`,
    `navbar.width = "wide"`
  - `page.width = "wide"`
  - `theme.default = "system"`, `theme.displayToggle = true`
  - `editURL.enable = true`,
    `editURL.base = "https://github.com/pdemagny/logistics/edit/main"`
  - `search.flexsearch.version = "0.8.143"`: Hextra fetches this
    FlexSearch build from jsdelivr at build time; the explicit pin keeps a
    Hextra bump from changing it silently (FR-001, research R7). No
    `search.flexsearch.base` or `.js`: vendoring is left for later.
- `[[cascade]]` with `target.kind = "home"`:
  `params.editURL = "https://github.com/pdemagny/logistics/edit/main/README.md"`.
- `[[cascade]]` with no target: `type = "docs"` (every page, the home one
  included, uses the docs layout: the sidebar and one title) and
  `params.sidebar.open = true`.
- Gone: every `Book*` param, and the `renderHooks.link`/`renderHooks.image`
  `useEmbedded` settings.

## `assets/css/custom.css`

```css
:root { --primary-hue: 325deg; --primary-saturation: 75%; --primary-lightness: 50%; --hx-color-dark: #1a1a1a; }
.dark { --primary-hue: 325deg; --primary-saturation: 75%; --primary-lightness: 75%; }
.content > h1:not(:first-child) { display: none; }
```

Each rule gets a one-line comment that says why.

## `layouts/_markup/render-link.html`

A copy of
`github.com/imfing/hextra@v0.13.0/layouts/_markup/render-link.html`.

- It opens with a comment (FR-023) that says:
  - the tag it was copied from (`github.com/imfing/hextra@v0.13.0`);
  - the only change: the three lines after the `$pagePath` join, which
    drop a `docs/` prefix on the home page so the README's GitHub links
    resolve;
  - "when Hextra is bumped, re-copy this file from the new tag and
    re-apply those three lines".
- The change goes right after the `$pagePath` join:
  `{{- if .PageInner.IsHome -}}{{- $pagePath = replaceRE "^/?docs/" "/" $pagePath -}}{{- end -}}`.

## What the built site shows (`public/`)

- **Build**: no `WARN` or `ERROR` line in the build output.
- **Old URLs**: `public/docs/{install,usage,workflow,measure,design}/index.html`
  are each a redirect page. Each `<meta http-equiv=refresh>` points at
  `/logistics/use/start/install/`, `/logistics/use/`,
  `/logistics/develop/workflow/`, `/logistics/use/configure/measure-your-runs/`
  or `/logistics/develop/design-notes/`, in that order.
- **Sidebar**: on the home page and on any page, the sidebar's first level
  is Using logistics, then Developing logistics. Every item has the class
  `open`.
- **Edit links**:
  - A docs page links `…/edit/main/docs/<path>.md`.
  - The home page links `…/edit/main/README.md`.
- **Links**: no `href` in `public/**/*.html` ends in `.md` or holds `.md#`,
  except absolute `https://github.com/…` URLs. Hextra's hook leaves an
  unresolved page link as its `.md` path, so this is the page-link check
  (research R13).
- **Anchors**: every `href` in `public/**/*.html` with a `#fragment`, to
  the same page or another page of the site, has a matching `id="…"` in
  the target page's HTML, `#size--phase-matrix` first.
- **Images**: `/logistics/docs/img/{gates,chain,models}.svg` exist, and
  the architecture page's `<img>` tags point at them.
- **Titles**: on every page except home, the page's own `<h1>` is the
  second child of `.content` and is hidden by the rule above.
- **No stray content**: nothing from `docs/diagrams/` is published.
