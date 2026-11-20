# True Sandbox Modding Website

The guides and API reference for modders.

```
npm install
npm run dev
```

Then open http://localhost:4321. Pages live in `src/content/docs/`. Write for developers, reference style: what it is in one line, the facts and limits, one example. Short sentences and everyday words; no explaining basic programming, no repeated caveats, no filler. State a limit or something not built yet in one plain sentence on the page; there are no status badges.

## A page for each part of the API

Each function, method, and widget has its own page beside its area's page: `src/content/docs/api/ui/label.mdx` is `UI.label`. Its frontmatter says what it's about:

```yaml
title: UI.label
member: UI.label            # as src/data/api.json names it
covers: [UILabel, UILabelOptions]  # more parts this page documents; a type covers its fields
summary: A line of text.    # its line in the area page's tables
group: Widgets              # which of those tables
related: [UI.fit, UI.font]  # "See also" (each needs a page)
guide: /api/ui/#theme       # where the area page explains the idea
```

Keep it short, for developers: one line on what it does, one example, then `## Parameters`, `## Options`, `## Returns`, and `## Errors` tables (errors as when, and the exact message). Don't write the signature or realms: the page title shows them from `src/data/api.json`, which `tools/check_api.sh` writes from the API's definitions. The sidebar lists the page by its title, and `<Members area="ui" group="Widgets" />` on the area page lists it by its summary. `tools/check_api.sh` fails when a part of a finished area has no page.
