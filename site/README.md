# True Sandbox Modding Website

The guides and API reference for modders.

```
npm install
npm run dev
```

Then open http://localhost:4321. Pages live in `src/content/docs/`.

## How to write

Write the way a person explains something to another developer: short, natural, complete sentences. Get to the point, say it once, and let an example do the rest.

- Use full sentences, even in tables. "Fires when the player closes the window." Not "Close button pressed; already hidden."
- Keep to one idea per sentence. Avoid semicolons, chains of colons, and stacks of parentheses.
- Talk to the reader as "you". Use everyday words: "use" instead of "utilize", "shows" instead of "surfaces".
- Don't open bullets with bold labels, don't restate the title, and don't sum up what you just said.
- Only use an aside box for a real warning.
- Steer clear of words that sound machine-written: "along the way", "here's how", "seamless", "robust", "leverage", "comprehensive", "it's worth noting", "whether you're", em dashes, and lists of three adjectives.
- If a sentence reads like a telegram, rewrite it.

Before and after:

| Before | After |
| --- | --- |
| Options but `remember` are settable fields. | You can change any option later, except `remember`. |
| `title` — Required. | `title`: the text in the title bar. You have to give one. |
| A mod with a card on screen, then a poison cloud on the server and a low-health warning on the client. Along the way: a live reload and a mistake on purpose. | You'll make a mod that shows a card, adds a poison cloud, and warns players when their health is low. You'll also change it while the game runs and fix a mistake. |

Limits and things that aren't built yet get one plain sentence on their page.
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
